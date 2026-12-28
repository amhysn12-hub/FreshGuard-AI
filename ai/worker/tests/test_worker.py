import unittest
from unittest.mock import patch, Mock
from pathlib import Path
import numpy as np
from worker.config import select, WorkerError
from worker.preprocessing import filter_masks, Regions, prepare
from worker.video_processor import samples, Worker
from worker.segmentation import Segmenter
from worker.classification import Classifier
from worker.schemas import aggregate


class WorkerTests(unittest.TestCase):
    def test_mapping(self):
        for n, s in [(100001, 'emergency'), (100002, 'preventive'), (100003, 'adaptive')]:
            name,path=select(n)
            self.assertEqual(name,s)
            self.assertTrue(path.is_file())

    def test_invalid_id(self):
        for n in [0,-2,True,None,1.5,2**63,'abc']:
            with self.assertRaisesRegex(WorkerError,'invalid_shipment_number'):
                select(n)

    def test_missing_files(self):
        path=Path(__file__).with_name('missing')
        for fn,code in [(lambda:Classifier('cpu',path),'classifier_missing'),
                        (lambda:Segmenter('cpu',path),'segmenter_missing'),
                        (lambda:next(samples(path)),'video_missing')]:
            with self.assertRaisesRegex(WorkerError,code):
                fn()

    def test_truncated_or_invalid_clip(self):
        for code in ['video_open_failed','video_format_mismatch','video_truncated','video_decode_failed']:
            with patch('worker.video_processor.cv2.VideoCapture') as factory:
                cap=factory.return_value
                cap.isOpened.return_value=code!='video_open_failed'
                cap.get.side_effect=[200 if code=='video_format_mismatch' else 3600,30,1920,1080]
                cap.grab.return_value=code!='video_truncated'
                cap.retrieve.return_value=False,None
                with self.assertRaisesRegex(WorkerError,code):
                    next(samples(Path(__file__)))
                cap.release.assert_called_once()

    def test_duplicate_and_weak(self):
        im=np.zeros((100,100,3),np.uint8)
        im[:,:,1]=155
        im[:,:,2]=120
        m=np.zeros((5,100,100),bool)
        m[0:2,:40,:40]=True
        m[2,50:55,50:55]=True
        m[3,50:, :40]=True
        r=filter_masks(im,m,np.array([.9,.7,.9,.23,.1]))
        self.assertEqual((r.raw,r.duplicates,r.weak,len(r.usable)),(5,1,3,1))
        for size,bg in [(112,245),(128,180)]:
            self.assertEqual(prepare(im,r.usable[0],size,bg).shape,(size,size,3))

    def test_threshold(self):
        result=aggregate(Regions(5,1,1,[None]*3),np.array([[.7,.3,0,0],[.02,.29,0,.69],[0,0,.2,.8]]))
        self.assertEqual(result['counts'],dict(unripe=1,ripe=0,overripe=0,rotten=1,uncertain=2))
        self.assertEqual(result['percentages']['uncertain'],50)

    def test_no_confident_result(self):
        result=aggregate(Regions(2,0,2,[]),np.empty((0,4)))
        self.assertFalse(result['has_confident_result'])
        self.assertIsNone(result['mean_confidence'])
        self.assertEqual(result['counts']['uncertain'],2)

    def test_no_detections(self):
        with self.assertRaisesRegex(WorkerError,'no_detections'):
            aggregate(Regions(0,0,0,[]),np.empty((0,4)))

    def test_bad_score(self):
        for scores in [[.8,.4,0,0],[np.nan,0,0,0],[0,1,0,-.1]]:
            with self.assertRaisesRegex(WorkerError,'invalid_probabilities'):
                aggregate(Regions(1,0,0,[None]),np.array([scores]))

    def test_bad_mask(self):
        with self.assertRaisesRegex(WorkerError,'invalid_mask_shape'):
            filter_masks(np.zeros((3,3,3),np.uint8),np.zeros((1,2,2),bool),np.array([.6]))

    def test_separate_runs(self):
        w=Worker.__new__(Worker)
        w.segmenter=Mock()
        w.segmenter.detect.return_value=Regions(1,0,1,[])
        w.classifier=Mock()
        w.classifier.predict.return_value=np.empty((0,4))
        def stream(path):
            for t in [0,5]:
                yield t,t*30,None,0
        with patch('worker.video_processor.samples',stream):
            for n in (100001,100002):
                self.assertEqual(len(list(w.run(n,fixed=True))),2)
            self.assertEqual(w.segmenter.detect.call_count,2)
            list(w.run(100003))
            self.assertEqual(w.segmenter.detect.call_count,4)

