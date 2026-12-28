"""Small tests without loading model weights or opening shipment videos."""
import unittest
import sys
from types import SimpleNamespace
from unittest.mock import patch
import numpy as np
from apple.phase7g.engine import LABELS
from worker.apple_processor import apple_frames
from worker.config import select, WorkerError
from worker.bridge import request


class AppleWorkerTests(unittest.TestCase):
    def test_dispatch(self):
        self.assertEqual(request("100\n"), ("banana",100))
        self.assertEqual(request('{"shipment_number":100,"product":"apple"}'), ("apple",100))
        for i in range(1,121):
            self.assertEqual(select(i,"apple")[0], ("healthy","mixed")[i%2])
            self.assertEqual(select(i)[0], ("preventive","adaptive","emergency")[i%3])

    def test_invalid(self):
        for value in (-1,0,True,None,1.5,2**63,"100"):
            with self.assertRaises(WorkerError):
                select(value,"apple")
        for text in ('{}','[]','-1','{"shipment_number":2,"product":"apple","path":"bad"}'):
            with self.assertRaises(WorkerError):
                request(text)

    def test_no_masks(self):
        def stream(*args,**kwargs):
            for i in range(25):
                yield 5*i,min(3599,i*150),np.zeros((2,2,3),dtype=np.uint8),0
        fake=SimpleNamespace(labels=LABELS,detect=lambda *args:[])
        with patch.dict(sys.modules,{"apple.phase7g.inference":fake}),patch("worker.apple_processor.samples",stream):
            rows=[r for r,_ in apple_frames(102)]
        self.assertTrue(all(r["apple_assessment"]["status"]=="unknown" for r in rows))
        self.assertIsNone(rows[-1]["apple_report"]["peak"])
        self.assertEqual(rows[-1]["apple_report"]["usable_frames"],0)
        self.assertEqual(rows[-1]["apple_report"]["events"],[(0,"unknown")])


if __name__=="__main__":
    unittest.main()
