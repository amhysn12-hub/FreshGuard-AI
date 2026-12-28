from collections import deque
from statistics import median

from .config import MAX_UNCERTAIN_PERCENT, MIN_CLASSIFIED, WINDOW
from .schemas import Trend


class TrendAnalyzer:
    def __init__(self):
        self.window = deque(maxlen=5)
        self.velocity = self.maturity = None
        self.samples = deque(maxlen=WINDOW)

    def observe(self, counts):
        keys = {"unripe", "ripe", "overripe", "rotten", "uncertain"}
        if (not isinstance(counts, dict) or counts.keys() != keys or
                any(type(n) is not int or n < 0 for n in counts.values())):
            raise ValueError("invalid class counts")
        self.velocity = self.maturity = None
        self.window.append(None)
        damage = counts["rotten"]
        mature = counts["ripe"] + counts["overripe"]
        valid = mature + counts["unripe"]
        if valid < MIN_CLASSIFIED:
            self.samples.clear()
            return Trend(None, None, "too_few", damage)
        if 100 * counts["uncertain"] > MAX_UNCERTAIN_PERCENT * sum(counts.values()):
            self.samples.clear()
            return Trend(None, None, "uncertain", damage)
        self.window[-1] = (.5*counts["ripe"]+counts["overripe"])/valid
        if len(self.window)==5 and None not in self.window:
            # Least-squares slope at 0, 3, 6, 9 and 12 simulated hours.
            self.velocity=sum((i-2)*v for i,v in enumerate(self.window))/30
        raw = 100 * mature / valid
        self.samples.append(raw)
        if len(self.samples) < WINDOW:
            return Trend(raw, None, "warming_up", damage)
        recent=list(self.window)[-3:]
        if len(recent)<3 or None in recent:
            return Trend(raw,None,"warming_up",damage)
        self.maturity=median(recent)
        return Trend(raw, median(self.samples), "valid", damage)

