from pathlib import Path

HERE = Path(__file__).resolve().parent
SIM = HERE.parent / "banana/simulation"
SEGMENTER = SIM / "weights/banana_seg_best.pt"


def banana_asset(relative):
    local = HERE.parent / "banana" / relative
    legacy = HERE.parents[2] / "banana" / relative
    return local if local.exists() or not legacy.exists() else legacy


CLASSIFIER = banana_asset("transfer_checkpoints/mobilenet_v3_large_best.pth")
SCENARIOS = ("preventive", "adaptive", "emergency")
SHAPE = (1672, 941)
FPS, DURATION, STEP = 30, 120, 5
THRESHOLD = 0.70
CLASSES = ("unripe", "ripe", "overripe", "rotten")


class WorkerError(Exception):
    """Stable error code safe for the caller."""


APPLE_CLIPS = (
    ("healthy", "healthy/apple_01_healthy.mp4"),
    ("mixed", "mixed/v4/apple_02_mixed.mp4"),
)


def select(number, product="banana"):
    if type(number) is not int or not 0 < number < 2**63:
        raise WorkerError("invalid_shipment_number")
    if product == "apple":
        name, clip = APPLE_CLIPS[number % 2]
        return name, HERE.parent / "apple/simulation" / clip
    if product != "banana":
        raise WorkerError("invalid_product")
    i = number % 3
    name = SCENARIOS[i]
    return name, SIM / "videos/final" / f"banana_{i+1:02}_{name}.mp4"

