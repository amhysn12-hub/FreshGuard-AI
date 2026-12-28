"""Private stdin/stdout protocol for the local queue consumer."""
import base64
import json
import sys
from contextlib import redirect_stdout
import cv2
from .config import select, WorkerError
from .dynamic import run
from .video_processor import Worker, samples
from .schemas import aggregate
from .thermal.simulator import Simulation


def fallback(worker, number):
    name, path = select(number)
    sim = Simulation(name)
    for sec, _, image, decode in samples(path):
        regions = worker.segmenter.detect(image)
        data = aggregate(regions, worker.classifier.predict(image, regions.usable))
        data.update(sim.step(data["counts"]))
        data.update(mode="replay",scenario=name,fixed_masks=False,timings_ms={"total":decode*1000})
        yield data, image


def request(line):
    """An integer is the original banana protocol. New callers specify both fields."""
    line = line.strip()
    if line.isascii() and line.isdecimal():
        product, number = "banana", int(line)
    else:
        data = json.loads(line)
        if not isinstance(data, dict) or set(data) != {"product", "shipment_number"}:
            raise WorkerError("invalid_request")
        product, number = data["product"], data["shipment_number"]
    select(number, product)
    return product, number


def banana_frames(worker, number):
    frames = run(worker, number)
    try:
        first = next(frames)
    except (OSError, ValueError, cv2.error, TypeError, AttributeError):
        yield from fallback(worker, number)
        return
    yield first
    yield from frames


def serve():
    worker = None
    for line in sys.stdin:
        try:
            product, number = request(line)
            if product == "apple":
                from .apple_processor import apple_frames
                frames = apple_frames(number)
            else:
                if worker is None:
                    worker = Worker()
                frames = banana_frames(worker, number)
            for row, image in frames:
                ok, jpeg = cv2.imencode(".jpg",image,[cv2.IMWRITE_JPEG_QUALITY,88])
                if not ok:
                    raise ValueError("encode")
                print(json.dumps([row,base64.b64encode(jpeg).decode()],allow_nan=False),
                      file=sys.__stdout__,flush=True)
                if sys.stdin.readline().strip() != "next":
                    return
        except Exception:
            print("null",file=sys.__stdout__,flush=True)


if __name__ == "__main__":
    with redirect_stdout(sys.stderr):
        serve()

