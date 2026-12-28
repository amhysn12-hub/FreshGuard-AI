from ultralytics import YOLO
import cv2,numpy as np,torch
a=cv2.imread('uneven/original.png')
r=YOLO('weights/banana_seg_best.pt',task='segment').predict(a,imgsz=1024,conf=.22,device=0 if torch.cuda.is_available() else 'cpu',retina_masks=True,save=False,verbose=False)[0]
m=r.masks.data.cpu().numpy().astype(bool)
np.savez_compressed('uneven/instances.npz',masks=m,confidence=r.boxes.conf.cpu().numpy())
print(len(m),m.sum((1,2)))
