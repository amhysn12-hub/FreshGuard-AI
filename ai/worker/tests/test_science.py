import unittest
from worker.thermal.green_life import remaining, REFERENCE_HOURS, initial_hours
from worker.thermal.risk_analyzer import evaluate
from worker.thermal.simulator import Simulation
from worker.thermal.thermal_exposure import Exposure
from worker.thermal.trend_analyzer import TrendAnalyzer


def sample(ripe=0,over=0):
    return dict(unripe=100-ripe-over,ripe=ripe,overripe=over,rotten=0,uncertain=0)


class ScientificChecks(unittest.TestCase):
    def test_manual(self):
        r=evaluate(.278,.0148,72,48,16)
        self.assertAlmostEqual(r["score"],.4212)
        self.assertAlmostEqual(r["proposed_target"],13.7894)
        self.assertAlmostEqual(sum(r["contributions"].values()),r["score"])

    def test_missing(self):
        r=evaluate(.4,None,None,0,14)
        self.assertAlmostEqual(r["weights"]["M"],.4/.55)
        self.assertIsNone(r["factors"]["G"])
        self.assertIsNone(evaluate(None,None,None,0,14)["score"])

    def test_overripe(self):
        a,b=TrendAnalyzer(),TrendAnalyzer()
        for _ in range(3):
            a.observe(sample(50))
            b.observe(sample(10,40))
        self.assertEqual(a.maturity,.25)
        self.assertEqual(b.maturity,.45)

    def test_rate_and_gap(self):
        a=TrendAnalyzer()
        for n in range(0,25,5):
            a.observe(sample(n))
        self.assertAlmostEqual(a.velocity,.025/3)
        a.observe(dict(sample(),uncertain=150))
        a.observe(sample(25))
        self.assertIsNone(a.velocity)
        self.assertIsNone(a.maturity)

    def test_life(self):
        self.assertAlmostEqual(REFERENCE_HOURS/24,28.17115,places=4)
        self.assertEqual(initial_hours("adaptive",.5),58)
        self.assertEqual(remaining("emergency",40),40)
        self.assertIsNone(remaining("emergency",120))

    def test_dose(self):
        e=Exposure()
        e.add(19,16,2)
        e.add(12,13,1)
        self.assertEqual((e.hot,e.cold,e.warm_dose,e.cold_dose),(2,1,10,1))

    def test_fault_override(self):
        s=Simulation("emergency")
        rows=[s.step(sample()) for _ in range(25)]
        self.assertTrue(rows[6]["science"]["override"])
        self.assertEqual(rows[6]["target_c"],13.5)
        self.assertGreater(rows[-1]["science"]["hot_hours"],6)
        self.assertGreater(rows[-1]["science"]["warm_degree_hours"],24)

    def test_invalid(self):
        for w in [(0,0,0,0),(-1,1,1,0),(1,0,0,float("nan"))]:
            with self.assertRaises(ValueError):
                evaluate(.5,.02,20,1,17,w)

