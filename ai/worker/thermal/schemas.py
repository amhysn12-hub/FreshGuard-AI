from dataclasses import dataclass
from math import isfinite


@dataclass(frozen=True)
class Temperatures:
    air: float
    fruit: float  # internal state only
    box: float | None = None

    def __post_init__(self):
        if (self.box is not None and not isfinite(self.box)) or not all(isfinite(t) for t in (self.air, self.fruit)):
            raise ValueError("non-finite temperature")


@dataclass(frozen=True)
class Trend:
    raw: float | None
    filtered: float | None
    status: str
    suspected_damage: int


@dataclass(frozen=True)
class Decision:
    target: float
    reason: str
    trend: Trend
    changed: bool
    science: dict

