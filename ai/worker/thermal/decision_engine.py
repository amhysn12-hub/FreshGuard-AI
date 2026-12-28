from .config import (COLD_ENTER, COLD_EXIT, DEADBAND, HOT_ENTER, HOT_EXIT,
                     MAX_TARGET, MIN_TARGET, WEIGHTS)
from .risk_analyzer import evaluate
from .decision_explainer import explain
from .schemas import Decision, Temperatures
from .trend_analyzer import TrendAnalyzer


class Controller:
    """One instance per shipment. Call once per sampling interval."""
    def __init__(self, weights=WEIGHTS, buffer=48., reference=.02):
        self.params = (weights, buffer, reference)
        self.analyzer = TrendAnalyzer()
        self.target = MAX_TARGET
        self.pending = 0
        self.hot = self.cold = False

    def update(self, counts, temps: Temperatures, green_hours=None, hours_left=72):
        trend = self.analyzer.observe(counts)
        air, fruit = round(temps.air, 9), round(temps.fruit, 9)
        self.cold = min(air, fruit) < (COLD_EXIT if self.cold else COLD_ENTER)
        self.hot = air > HOT_EXIT if self.hot else air >= HOT_ENTER
        if not counts["unripe"]:
            green_hours=None
        risk=evaluate(self.analyzer.maturity,self.analyzer.velocity,green_hours,
                      hours_left,temps.fruit,*self.params)
        old = self.target
        direction = 0
        if self.cold:
            self.target, reason = MAX_TARGET, "cold_guard"
        elif self.hot:
            self.target, reason = MIN_TARGET, "heat_emergency"
        elif trend.filtered is None:
            reason = trend.status
        else:
            desired = risk["proposed_target"]
            delta = desired - old
            if abs(delta) < DEADBAND - 1e-10:
                reason = "stable"
            else:
                direction = 1 if delta > 0 else -1
                if direction == self.pending:
                    self.target, reason = desired, "ripeness"
                    direction = 0
                else:
                    reason = "confirming"
        self.pending = direction
        risk.update(explain(reason,risk),green_hours=green_hours,
                    velocity=self.analyzer.velocity,wri=self.analyzer.maturity,
                    raw_wri=self.analyzer.window[-1])
        return Decision(self.target, reason, trend, old != self.target, risk)


