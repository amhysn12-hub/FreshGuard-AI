import numpy as np
from .config import CLASSES, THRESHOLD, WorkerError


def aggregate(regions, scores):
    if (scores.shape != (len(regions.usable), 4) or not np.isfinite(scores).all()
            or (scores < 0).any() or not np.allclose(scores.sum(1), 1, atol=1e-5)):
        raise WorkerError("invalid_probabilities")
    if regions.raw != regions.duplicates + regions.weak + len(scores):
        raise WorkerError("inconsistent_masks")
    best = scores.max(1)
    sure = best >= THRESHOLD
    counts = dict(zip(CLASSES, np.bincount(scores[sure].argmax(1), minlength=4).tolist()))
    counts["uncertain"] = regions.weak + int((~sure).sum())
    total = regions.raw - regions.duplicates
    if total <= 0:
        raise WorkerError("no_detections")
    return dict(detected=regions.raw, duplicates=regions.duplicates, regions=total,
                quality_rejected=regions.weak, counts=counts,
                percentages={k: round(100*n/total, 2) for k, n in counts.items()},
                mean_confidence=round(float(best.mean()), 5) if len(best) else None,
                has_confident_result=bool(sure.any()))

