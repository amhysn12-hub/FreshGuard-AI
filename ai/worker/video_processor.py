from time import perf_counter, sleep
import cv2
import torch
from .config import select, WorkerError, FPS, DURATION, STEP, SHAPE
from .classification import Classifier
from .segmentation import Segmenter
from .schemas import aggregate


def samples(path, *, native_size=None):
    if not path.is_file():
        raise WorkerError("video_missing")
    cap = cv2.VideoCapture(str(path))
    try:
        if not cap.isOpened():
            raise WorkerError("video_open_failed")
        if (cap.get(cv2.CAP_PROP_FRAME_COUNT) != FPS*DURATION or
                abs(cap.get(cv2.CAP_PROP_FPS)-FPS) > .01 or
                (cap.get(3), cap.get(4)) != (native_size or (1920, 1080))):
            raise WorkerError("video_format_mismatch")
        index = -1
        for second in range(0, DURATION+1, STEP):
            start = perf_counter()
            target = min(FPS*second, FPS*DURATION-1)
            while index < target:
                if not cap.grab():
                    raise WorkerError("video_truncated")
                index += 1
            ok, frame = cap.retrieve()
            if not ok or frame is None:
                raise WorkerError("video_decode_failed")
            image = frame if native_size else cv2.resize(frame, SHAPE, interpolation=cv2.INTER_AREA)
            yield second, target, image, perf_counter()-start
    finally:
        cap.release()


class Worker:
    """One instance per process, serial calls. Never share masks between runs."""
    def __init__(self):
        self.device = "cuda:0" if torch.cuda.is_available() else "cpu"
        self.segmenter = Segmenter(self.device)
        self.classifier = Classifier(self.device)

    def run(self, number, *, fixed=False, realtime=False):
        scene, path = select(number)
        regions = None
        clock = None
        stream = samples(path)
        try:
            for sec, frame_index, image, decode in stream:
                begin = perf_counter()
                if regions is None or not fixed:
                    regions = self.segmenter.detect(image)
                split = perf_counter()
                scores = self.classifier.predict(image, regions.usable)
                result = aggregate(regions, scores)
                now = perf_counter()
                result.update(shipment_number=number, scenario=scene, product="banana",
                              elapsed_seconds=sec, simulated_hours=sec*3//5,
                              frame_index=frame_index, fixed_masks=fixed,
                              timings_ms=dict(decode=round(decode*1000,2),
                                              segmentation_filter=round((split-begin)*1000,2),
                                              classification=round((now-split)*1000,2),
                                              total=round((decode+now-begin)*1000,2)))
                if realtime:
                    if clock is None:
                        clock = now
                    sleep(max(0, clock+sec-now))
                yield result
        except WorkerError:
            raise
        except torch.cuda.OutOfMemoryError as exc:
            raise WorkerError("gpu_memory_exhausted") from exc
        except Exception as exc:
            raise WorkerError("processing_failed") from exc
        finally:
            stream.close()

