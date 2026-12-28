from unittest import TestCase
from unittest.mock import Mock, patch
import numpy as np

from worker.config import WorkerError
from worker.dynamic import run
from worker.dynamic_scene import renderer, load
from worker.thermal.simulator import Simulation


def sample(n):
    return dict(unripe=100-n, ripe=n, overripe=0, rotten=0, uncertain=0)


class DynamicTests(TestCase):
    def test_feedback_and_scene(self):
        sim = Simulation("adaptive")
        for _ in range(4):
            row = sim.step(sample(50))
        self.assertTrue(row["changed"])
        self.assertLess(sim.state.air, row["air_c"])
        self.assertGreater(sim.age, row["thermal_age_hours"])
        draw = renderer(1)
        _, lab, _ = load(1)
        before, after = draw(row["thermal_age_hours"]), draw(sim.age)
        self.assertTrue(np.any(before != after))
        np.testing.assert_array_equal(before[lab==0], after[lab==0])
        np.testing.assert_array_equal(after, draw(sim.age))

    def test_cooling_affects_pixels_at_same_time(self):
        sim = Simulation("adaptive")
        for _ in range(3):
            sim.step(sample(50))
        self.assertEqual(sim.second, 15)
        # Perturb just the actuator for one interval and verify thermal coupling.
        from worker.thermal.thermal_model import advance
        from worker.thermal.ripening_engine import equivalent_hours
        state, age = sim.state, sim.age
        sim.step(sample(50))
        for _ in range(12):
            nxt = advance(state, 14, .25)
            age += equivalent_hours((state.fruit+nxt.fruit)/2, .25)
            state = nxt
        self.assertLess(sim.age, age)
        draw = renderer(1)
        self.assertTrue(np.any(draw(sim.age) != draw(age)))

    def test_emergency(self):
        s = Simulation("emergency")
        rows = [s.step(sample(0)) for _ in range(25)]
        self.assertEqual(rows[6]["decision"], "heat_emergency")
        self.assertFalse(rows[6]["cooling_available"])
        self.assertTrue(rows[8]["cooling_available"])
        self.assertAlmostEqual(rows[8]["air_c"], 19)
        self.assertLess(rows[-1]["air_c"], 14.1)
        with self.assertRaises(ValueError):
            s.step(sample(0))

    @patch("worker.dynamic.renderer")
    def test_fresh_and_recovery(self, factory):
        factory.return_value.return_value = np.zeros((941,1672,3), dtype=np.uint8)
        worker = Mock()
        worker.segmenter.detect.side_effect = WorkerError("no_detections")
        rows = [row for row, _ in run(worker, 100001)]
        self.assertEqual(worker.segmenter.detect.call_count, 25)
        self.assertEqual(rows[-1]["simulated_hours"], 72)
        self.assertTrue(all(r["quality"] == "too_few" for r in rows))
        self.assertEqual(rows[6]["decision"], "heat_emergency")
        worker.segmenter.detect.side_effect = WorkerError("other")
        with self.assertRaises(WorkerError):
            next(run(worker, 100001))

