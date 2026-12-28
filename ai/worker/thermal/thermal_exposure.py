"""Accumulate simulated exposure at the thermal integration interval."""
class Exposure:
    def __init__(self):
        self.hot = self.cold = self.warm_dose = self.cold_dose = 0.

    def add(self, air, fruit, dt):
        if air >= 18:
            self.hot += dt
        if min(air,fruit) < 13:
            self.cold += dt
        self.warm_dose += max(0, air-14)*dt
        self.cold_dose += max(0, 13-min(air, fruit))*dt

    def snapshot(self):
        return dict(hot_hours=self.hot, cold_hours=self.cold,
                    warm_degree_hours=self.warm_dose, cold_degree_hours=self.cold_dose)

