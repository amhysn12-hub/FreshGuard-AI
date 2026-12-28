"""Run all three shipments and retain only aggregate readings and preview frames."""
import json
from pathlib import Path
import cv2
import numpy as np
from worker.video_processor import Worker
from worker.dynamic import run


def report():
    root = Path(__file__).parent / "thermal_reports"
    root.mkdir(exist_ok=True)
    worker = Worker()
    print(worker.device, flush=True)
    overview = []
    for number in (100002, 100000, 100001):
        rows, frames = [], []
        for row, frame in run(worker, number):
            rows.append(row)
            name = row["scenario"]
            t = row["elapsed_seconds"]
            if t % 30 == 0:
                print(name, t, row["counts"], row["decision"], flush=True)
                if not cv2.imwrite(str(root/f"{name}_{t:03}.png"), frame):
                    raise IOError(name)
                small = cv2.resize(frame, (480,270), interpolation=cv2.INTER_AREA)
                label = f"{name.title()}   {t:3}s   Air {row['air_c']:.2f} C   Target {row['target_c']:.2f} C"
                tile = cv2.copyMakeBorder(small, 36,0,0,0,cv2.BORDER_CONSTANT,value=(51,43,9))
                cv2.putText(tile,label,(10,24),cv2.FONT_HERSHEY_SIMPLEX,.53,(255,255,255),1,cv2.LINE_AA)
                frames.append(tile)
        (root/f"{name}.json").write_text(json.dumps(rows, indent=2, allow_nan=False))
        overview.append(np.hstack(frames[::2]))
    if not cv2.imwrite(str(root/"overview.png"), np.vstack(overview)):
        raise IOError("overview")


if __name__ == "__main__":
    report()

