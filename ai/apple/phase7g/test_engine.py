import unittest
from engine import assess,report
from results import samples,read

def frame(k,n=20,u=0):
    return [('Healthy',.15,.75)]*(n-k)+[('Black Pox',.9,.9)]*k+[('Healthy',.9,.74)]*u
def series(*frames):
    return assess([(5*i,f) for i,f in enumerate(frames)])
class Checks(unittest.TestCase):
    def test_empty(self):
        r=series([])[0]
        self.assertIsNone(r['ratio'])
        self.assertEqual(r['status'],'unknown')
    def test_quality(self):
        self.assertEqual(series(frame(0,19))[0]['status'],'unknown')
        self.assertEqual(series(frame(0,20,6))[0]['status'],'unknown')
        self.assertEqual(series(frame(1,20,5))[0]['ratio'],.05)
    def test_boundaries(self):
        a=series(*(frame(k) for k in (0,1,1,3,3,3)))
        self.assertEqual([r['event'] for r in a],['','watch','review','','priority',''])
    def test_reset(self):
        self.assertEqual(series(frame(4),[],frame(4))[-1]['status'],'watch')
    def test_invalid(self):
        for row in [('wrong',.8,.9),('Healthy',float('nan'),.9),('Healthy',.9,1.1)]:
            with self.assertRaises(ValueError):series([row])
        with self.assertRaises(ValueError):assess([(5,[])])
        with self.assertRaises(ValueError):report(series([]))
    def test_observations(self):
        for name,folder in [('healthy','healthy'),('mixed','mixed/v4')]:
            data=samples(name)
            old=read('../simulation/'+folder+'/video_summary.csv')
            for a,b in zip(assess(data,confidence=.7),old,strict=True):
                for k in ['Healthy','Anthracnose','Black Pox','Powdery Mildew','uncertain','seconds']:
                    self.assertEqual(a[k],int(b[k]))
            rows=assess(data)
            for r in rows:
                self.assertEqual(r['detected'],r['Healthy']+r['suspected']+r['uncertain'])
            self.assertEqual(report(rows)['highest'],'observe' if name=='healthy' else 'priority')
if __name__=='__main__':unittest.main()
