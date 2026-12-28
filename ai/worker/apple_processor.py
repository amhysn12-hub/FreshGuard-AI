"""Serial apple pipeline. Cache weights only. Each trip builds fresh evidence."""
from contextlib import closing
from time import perf_counter

import cv2
from PIL import Image
from apple.phase7g.engine import LABELS, assess, report
from .config import DURATION, WorkerError, select
from .video_processor import samples

# These rectangles locate the six crates, never individual fruit.
TILES = {
    "healthy": ((23,20,562,445),(562,20,1098,445),(1098,20,1651,445),
                (6,445,555,917),(555,445,1103,917),(1103,445,1664,917)),
    "mixed": ((72,0,579,454),(579,0,1088,454),(1088,0,1595,454),
              (65,454,575,925),(575,454,1097,925),(1097,454,1603,925)),
}


def apple_frames(number):
    scenario, path = select(number, "apple")
    from apple.phase7g import inference as model
    if tuple(model.labels) != LABELS:
        raise WorkerError("invalid_apple_labels")
    history = []
    with closing(samples(path, native_size=(1672, 940))) as stream:
        for sec, index, frame, decode in stream:
            start = perf_counter()
            rgb = Image.fromarray(cv2.cvtColor(frame, cv2.COLOR_BGR2RGB))
            masks = model.detect(rgb, TILES[scenario])
            split = perf_counter()
            predictions = []
            # Match the reference batch boundaries before filtering.
            for i in range(0, len(masks), 16):
                predictions.extend(model.classify([r[1] for r in masks[i:i+16]]))
            items = [(label, region[6], score)
                     for region, (label, score) in zip(masks, predictions, strict=True)
                     if region[3] == "ok"]
            history.append((sec, items))
            # Replay only the small list of scores, never prior frames or masks.
            rows = assess(history)
            current = rows[-1]
            if current["detected"] != len(items):
                raise WorkerError("inconsistent_apple_counts")
            counts = {name: current[name] for name in (*LABELS, "uncertain")}
            assessment = {k: current[k] for k in
                          ("known","suspected","ratio","quality","status","event","action")}
            end = perf_counter()
            result = dict(product="apple", shipment_number=number, scenario=scenario,
                          mode="replay", fixed_masks=False, elapsed_seconds=sec,
                          simulated_hours=sec*3//5, frame_index=index,
                          detected=len(masks), regions=len(items), counts=counts,
                          duplicates=sum(r[3]=="dup" for r in masks),
                          quality_rejected=sum(r[3] in ("small","shape") for r in masks),
                          mean_confidence=round(sum(i[2] for i in items)/len(items),5) if items else None,
                          has_confident_result=bool(current["known"]),
                          apple_assessment=dict(version=1, **assessment),
                          timings_ms=dict(decode=round(decode*1000,2),
                                          segmentation_filter=round((split-start)*1000,2),
                                          classification_assessment=round((end-split)*1000,2),
                                          total=round((decode+end-start)*1000,2)))
            if sec == DURATION:
                result["apple_report"] = report(rows)
            yield result, frame
