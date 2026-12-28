import unittest

from worker.thermal.ripening_engine import equivalent_hours
from worker.thermal.schemas import Temperatures
from worker.thermal.thermal_model import advance


class ThermalTests(unittest.TestCase):
    def test_lag_and_equilibrium(self):
        state = Temperatures(17, 17)
        next_state = advance(state, 13.5, 6)
        self.assertTrue(13.5 < next_state.air < next_state.fruit < 17)
        equilibrium = advance(state, 13.5, 500)
        self.assertAlmostEqual(equilibrium.air,13.5)
        self.assertGreater(equilibrium.fruit,equilibrium.air)
        self.assertAlmostEqual(advance(equilibrium,13.5,50).fruit,equilibrium.fruit,places=6)

    def test_time_partition(self):
        for cooling in (True, False):
            args = dict(cooling=cooling, heat_per_hour=0.2)
            s = Temperatures(15, 14)
            half = advance(s, 14, 3, **args)
            full = advance(s, 14, 6, **args)
            self.assertAlmostEqual(advance(half, 14, 3, **args).fruit, full.fruit)
            self.assertAlmostEqual(advance(half, 14, 3, **args).air, full.air)

    def test_fault(self):
        s = advance(Temperatures(14, 14), 13.5, 24, cooling=False, heat_per_hour=5/24)
        self.assertAlmostEqual(s.air, 19)
        self.assertTrue(14 < s.fruit < 19)

    def test_invalid_inputs(self):
        for target, h in [(15, 3), (13, 3), (14, -1), (14, float("nan"))]:
            with self.assertRaises(ValueError):
                advance(Temperatures(14, 14), target, h)
        with self.assertRaises(ValueError):
            Temperatures(float("inf"), 14)
        with self.assertRaises(ValueError):
            equivalent_hours(14, -1)

    def test_exposure(self):
        self.assertEqual(equivalent_hours(14, 3), 3)
        self.assertTrue(0 < equivalent_hours(13.5, 3) < 3 < equivalent_hours(18, 3))

