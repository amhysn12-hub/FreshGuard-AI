"""Dynamic banana inference. Reuse a loaded Worker for sequential shipments."""
from time import perf_counter, sleep

from .config import select, SCENARIOS, WorkerError, CLASSES, DURATION, STEP, SHAPE
from .dynamic_scene import renderer
from .thermal.simulator import Simulation
from .schemas import aggregate


def run(worker, number, *, realtime=False):
    name, _ = select(number)
    sim = Simulation(name)
    draw = renderer(SCENARIOS.index(name))
    clock = None
    for sec in range(0, DURATION+1, STEP):
        start = perf_counter()
        image = draw(sim.age,sim.history)
        if image.shape != (SHAPE[1], SHAPE[0], 3):
            raise WorkerError("dynamic_image_shape")
        rendered = perf_counter()
        try:
            regions = worker.segmenter.detect(image)
            scores = worker.classifier.predict(image, regions.usable)
            row = aggregate(regions, scores)
        except WorkerError as exc:
            if str(exc) != "no_detections":
                raise
            row = dict(detected=0, regions=0, duplicates=0, quality_rejected=0,
                       counts=dict.fromkeys((*CLASSES, "uncertain"), 0),
                       percentages=None, mean_confidence=None, has_confident_result=False)
        row.update(sim.step(row["counts"]))
        now = perf_counter()
        row.update(scenario=name, shipment_number=number, product="banana",
                   mode="dynamic", fixed_masks=False,
                   timings_ms=dict(render=round(1000*(rendered-start), 2),
                                   total=round(1000*(now-start), 2)))
        if realtime:
            if clock is None:
                clock = now
            sleep(max(0, clock+sec-now))
        yield row, image


def main():
    """python -B -m worker.dynamic 100002 [--realtime]"""
    import argparse
    from contextlib import redirect_stdout
    import json
    import sys
    parser = argparse.ArgumentParser(description="Dynamic banana monitoring")
    parser.add_argument("number", type=int)
    parser.add_argument("--realtime", action="store_true")
    args = parser.parse_args()
    try:
        select(args.number)
        with redirect_stdout(sys.stderr):
            from .video_processor import Worker
            for row, _ in run(Worker(), args.number, realtime=args.realtime):
                print(json.dumps(row, allow_nan=False), file=sys.__stdout__, flush=True)
    except WorkerError as exc:
        print(json.dumps({"error": str(exc)}), file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
