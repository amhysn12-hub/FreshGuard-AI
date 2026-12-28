from collections import OrderedDict
import numpy as np
import torch
from torch import nn
from torchvision import models

from .config import CLASSIFIER, CLASSES, WorkerError
from .preprocessing import prepare


class Classifier:
    def __init__(self, device, path=CLASSIFIER):
        if not path.is_file():
            raise WorkerError("classifier_missing")
        self.device = device
        try:
            ck = torch.load(path, map_location="cpu", weights_only=True)
            if sorted(ck["classes"]) != sorted(CLASSES) or ck["image_size"] != 128:
                raise ValueError("incompatible checkpoint")
            self.order = [list(ck["classes"]).index(k) for k in CLASSES]
            net = models.mobilenet_v3_large(weights=None)
            net.classifier = nn.Identity()
            self.model = nn.Sequential(OrderedDict(
                adapter=nn.Conv2d(3, 3, 1), backbone=net, head=nn.Linear(960, 4)))
            self.model.load_state_dict(ck["state"], strict=True)
            self.model.to(device).eval()
            self.mean = torch.tensor(ck["mean"], device=device)[None, :, None, None]
            self.std = torch.tensor(ck["std"], device=device)[None, :, None, None]
        except Exception as exc:
            raise WorkerError("classifier_load_failed") from exc

    @torch.inference_mode()
    def predict(self, image, regions):
        scores = []
        for start in range(0, len(regions), 16):
            batch = regions[start:start+16]
            branches = []
            for size, bg in [(128, 180), (112, 245)]:
                arr = np.stack([prepare(image, r, size, bg) for r in batch])
                x = torch.from_numpy(arr).to(self.device).permute(0, 3, 1, 2).float()/255
                branches.append(self.model((x-self.mean)/self.std).softmax(1))
            scores.append(((branches[0]+branches[1])*.5).cpu().numpy()[:, self.order])
        return np.vstack(scores) if scores else np.empty((0, 4))

