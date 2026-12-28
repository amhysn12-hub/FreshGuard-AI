"""Closed loop with one decision every three simulated hours."""
from .green_life import remaining
from .thermal_exposure import Exposure
from .schemas import Temperatures
from .decision_engine import Controller
from .thermal_model import advance
from .ripening_engine import equivalent_hours


class Simulation:
    def __init__(self, name, **parameters):
        start = {"preventive": 15, "adaptive": 16, "emergency": 14}[name]
        self.name = name
        self.controller = Controller(**parameters)
        self.dose = Exposure()
        self.history = [0.]
        self.state = Temperatures(start, start)
        self.age = 0.0
        self.second = 0

    def step(self, counts):
        t = self.second
        if t > 120:
            raise ValueError("simulation complete")
        fault = self.name == "emergency" and t < 40
        d = self.controller.update(counts, self.state, remaining(self.name,self.age),72-t*.6)
        d.science.update(self.dose.snapshot(),equivalent_hours=self.age,version=2)
        result = dict(science=d.science,elapsed_seconds=t, simulated_hours=t*3//5,
                      air_c=self.state.air, target_c=d.target, cooling_available=not fault,
                      thermal_age_hours=self.age, decision=d.reason, changed=d.changed,
                      quality=d.trend.status, ripeness_pct=d.trend.raw,
                      filtered_pct=d.trend.filtered)
        if t < 120:
            heat = (2/6 if 20 <= t < 30 else 1/6) if fault else 0
            for _ in range(12):
                nxt = advance(self.state, d.target, .25, cooling=not fault, heat_per_hour=heat)
                self.age += equivalent_hours((self.state.fruit+nxt.fruit)/2, .25)
                self.history.append(self.age)
                self.dose.add((self.state.air+nxt.air)/2,(self.state.fruit+nxt.fruit)/2,.25)
                self.state = nxt
        self.second += 5
        return result

