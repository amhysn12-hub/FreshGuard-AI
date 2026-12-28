from dataclasses import dataclass
import cv2
import numpy as np
from PIL import Image

from .config import WorkerError


@dataclass
class Region:
    x: int
    y: int
    mask: np.ndarray
    area: int

    @property
    def box(self):
        h, w = self.mask.shape
        return np.s_[self.y:self.y+h, self.x:self.x+w]

    def overlaps(self, other):
        x, y = max(self.x, other.x), max(self.y, other.y)
        w = min(self.x+self.mask.shape[1], other.x+other.mask.shape[1]) - x
        h = min(self.y+self.mask.shape[0], other.y+other.mask.shape[0]) - y
        if w <= 0 or h <= 0:
            return False

        def view(r):
            return r.mask[y-r.y:y-r.y+h, x-r.x:x-r.x+w]

        return np.count_nonzero(view(self) & view(other)) > .55 * min(self.area, other.area)


@dataclass
class Regions:
    raw: int
    duplicates: int
    weak: int
    usable: list[Region]


def filter_masks(image, masks, confidence):
    if len(masks) != len(confidence) or not np.isfinite(confidence).all():
        raise WorkerError("invalid_detections")
    h, s, v = cv2.split(cv2.cvtColor(image, cv2.COLOR_BGR2HSV))
    peel = (h >= 21) & (h <= 60) & (s >= 65) & (v >= 40)
    accepted, usable = [], []
    duplicates = weak = 0
    for j in np.argsort(-np.asarray(confidence)):
        b = masks[j]
        if b.shape != image.shape[:2]:
            raise WorkerError("invalid_mask_shape")
        x, y, w, height = cv2.boundingRect(b.astype("uint8"))
        if not w or not height:
            weak += 1
            continue
        mask = b[y:y+height, x:x+w].astype(bool, copy=True)
        region = Region(x, y, mask, int(mask.sum()))
        if any(region.overlaps(prev) for prev in accepted):
            duplicates += 1
            continue
        accepted.append(region)
        if (region.area < 1000 or confidence[j] < .35 or
                peel[region.box][mask].mean() < .55 or
                cv2.connectedComponentsWithStats(mask.astype("uint8"))[2][1:, 4].max() < .85 * region.area):
            weak += 1
        else:
            usable.append(region)
    return Regions(len(masks), duplicates, weak, usable)


def prepare(image, region, size, background):
    patch = image[region.box].copy()
    patch[~region.mask] = background
    pic = Image.fromarray(patch[:, :, ::-1])
    w, h = [max(1, round(d*size/max(pic.size))) for d in pic.size]
    canvas = Image.new("RGB", (size, size), (128,)*3)
    canvas.paste(pic.resize((w, h), Image.Resampling.LANCZOS), ((size-w)//2, (size-h)//2))
    return np.asarray(canvas)

