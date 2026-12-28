import json
from pathlib import Path
import unittest

from worker.thermal.decision_engine import Controller
from worker.thermal.schemas import Temperatures
from worker.thermal.thermal_model import advance
from worker.thermal.ripening_engine import equivalent_hours


def counts(n=20, unknown=0):
    return dict(unripe=100-n-unknown, ripe=n, overripe=0, rotten=0, uncertain=unknown)


def replay(name, initial):
    data = json.loads(Path(__file__).with_name(name + "_fresh.json").read_text())
    controller = Controller()
    state = Temperatures(initial, initial)
    exposure = 0
    for i, sample in enumerate(data):
        t = sample["elapsed_seconds"]
        if (sample["fixed_masks"] or sample["scenario"] != name or t != i*5
                or sample["simulated_hours"] != i*3):
            raise ValueError("unexpected benchmark input")
        decision = controller.update(sample["counts"], state)
        yield t, state.air, decision, exposure
        if t == 120:
            break
        # Demonstration fault: cooling unavailable through simulated hour 24.
        fault = name == "emergency" and t < 40
        load = (2/6 if 20 <= t < 30 else 1/6) if fault else 0
        for _ in range(12):
            nxt = advance(state, decision.target, 0.25, cooling=not fault, heat_per_hour=load)
            exposure += equivalent_hours((state.fruit + nxt.fruit)/2, 0.25)
            state = nxt


NORMAL = Temperatures(14, 14)


class Decisions(unittest.TestCase):
    def setUp(self):
        self.c = Controller()

    def test_continuous(self):
        for n in (0, 10, 20, 30, 40, 90):
            c = Controller()
            series = [c.update(counts(n), NORMAL) for _ in range(4)]
            self.assertTrue(all(d.target == 14 for d in series[:3]))
            self.assertAlmostEqual(series[-1].target, 14 if n<11 else 14 - n/550)

    def test_outlier(self):
        for n in (0, 0, 90, 0, 0):
            self.assertEqual(self.c.update(counts(n), NORMAL).target, 14)

    def test_deadband(self):
        for _ in range(8):
            self.assertEqual(self.c.update(counts(1), NORMAL).target, 14)

    def test_quality(self):
        for _ in range(3):
            d = self.c.update(counts(20, 30), NORMAL)
        self.assertEqual(d.reason, "confirming")
        self.assertEqual(self.c.update(counts(20, 31), NORMAL).reason, "uncertain")
        for _ in range(3):
            self.assertFalse(self.c.update(counts(20), NORMAL).changed)
        self.assertTrue(self.c.update(counts(20), NORMAL).changed)

    def test_damage(self):
        d = self.c.update(dict(counts(20), rotten=100, overripe=20), NORMAL)
        self.assertAlmostEqual(d.trend.raw, 100/3)
        self.assertEqual(d.trend.suspected_damage, 100)

    def test_insufficient(self):
        for n in (0, 9):
            d = self.c.update(dict(counts(0), unripe=n), NORMAL)
            self.assertEqual(d.reason, "too_few")

    def test_bad_counts(self):
        for value in (-1, 1.5, True, None):
            with self.assertRaises(ValueError):
                self.c.update(dict(counts(), ripe=value), NORMAL)

    def test_override(self):
        for air, target in [(18, 13.5), (17, 13.5), (12, 14), (13.4, 14)]:
            d = self.c.update(counts(10, 60), Temperatures(air, 14))
            self.assertEqual(d.target, target)
        self.assertEqual(self.c.update(counts(), Temperatures(19, 12)).reason, "cold_guard")

    def test_heat_boundary(self):
        for air, hot in [(17.999, False), (18-1e-12, True), (16.001, True), (16, False)]:
            d = self.c.update(counts(10, 60), Temperatures(air, 14))
            self.assertEqual(d.reason == "heat_emergency", hot)

    def test_scenarios(self):
        for name, start, peak, invalid in (("preventive",15,15,0), ("adaptive",16,16,0),
                                           ("emergency",14,19,2)):
            with self.subTest(name=name):
                rows = list(replay(name, start))
                self.assertEqual(len(rows), 25)
                self.assertAlmostEqual(max(r[1] for r in rows), peak)
                self.assertEqual(sum(r[2].reason == "uncertain" for r in rows), invalid)
                self.assertTrue(all(13.5 <= r[2].target <= 14 for r in rows))
                self.assertTrue(all(b[3] > a[3] for a,b in zip(rows, rows[1:])))
                self.assertLess(abs(rows[-1][1] - rows[-1][2].target), 0.04)
                if name == "emergency":
                    self.assertEqual(rows[6][2].reason, "heat_emergency")
                    self.assertNotEqual(rows[-1][2].reason, "heat_emergency")


