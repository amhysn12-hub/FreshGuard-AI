import os
from .config import SEGMENTER, HERE, WorkerError
from .preprocessing import filter_masks


class Segmenter:
    def __init__(self, device, path=SEGMENTER):
        if not path.is_file():
            raise WorkerError("segmenter_missing")
        self.device = device
        os.environ.update(YOLO_CONFIG_DIR=str(HERE / ".runtime"),
                          YOLO_AUTOINSTALL="false", YOLO_OFFLINE="true")
        try:
            from ultralytics import YOLO
            self.model = YOLO(str(path), task="segment")
            if self.model.task != "segment" or self.model.names != {0: "banana"}:
                raise ValueError("incompatible checkpoint")
        except Exception as exc:
            raise WorkerError("segmenter_load_failed") from exc

    def detect(self, frame):
        result = self.model.predict(frame, imgsz=1024, conf=.22, retina_masks=True,
                                    device=self.device, save=False, verbose=False)[0]
        if result.masks is None:
            raise WorkerError("no_detections")
        return filter_masks(frame, result.masks.data.bool().cpu().numpy(),
                            result.boxes.conf.cpu().numpy())

