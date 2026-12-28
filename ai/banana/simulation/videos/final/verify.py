from pathlib import Path
import sys,numpy as np,cv2,csv
out=Path(__file__).resolve().parent
root=out.parents[1]
sys.path.insert(0,str(root/'dual_evaluation'))
import compare_dual as dual
q=dual.q
cv2.setNumThreads(3)
ref={(r['scene'],int(r['second'])):r for r in csv.DictReader(open(root/'dual_evaluation/counts.csv')) if r['method']=='mean' and r['threshold']=='0.7'}
def save(name,rows):
    with open(out/(name+'.csv'),'w',newline='') as f:
        w=csv.DictWriter(f,fieldnames=rows[0]);w.writeheader();w.writerows(rows)
@q.torch.inference_mode()
def test(i):
    scene=dual.scenes[i]
    f=out/f'banana_{i+1:02}_{scene}.mp4'
    cap=cv2.VideoCapture(str(f))
    assert cap.isOpened()
    codec=int(cap.get(6)).to_bytes(4,'little').decode()
    assert cap.get(5)==30 and cap.get(7)==3600 and codec in ['avc1','h264']
    count=0;frames={}
    while cap.grab():
        if count in [0,900,1800,2700,3599]:
            ok,b=cap.retrieve()
            assert ok and b.shape==(1080,1920,3)
            frames[round(count/30)]=b
        count+=1
    cap.release()
    assert count==3600 and len(frames)==5
    path=root/'realism_v2/previews'/scene
    folder=root/['masks','uneven','emergency/v3'][i]
    with np.load(folder/'instances.npz') as d:m,c=d['masks'],d['confidence']
    boxes,dup,weak=q.profile(m,c,cv2.imread(str(path/'frame_000.png')))
    def classify(im):
        pairs=[]
        for size,bg in [(128,180),(112,245)]:
            x=np.stack([q.prepare(im,box,mask,size,bg) for box,mask in zip(boxes,m)])
            pairs.append(np.vstack([q.infer(x[j:j+16]) for j in range(0,len(m),16)])[:,q.order])
        assert np.isfinite(pairs).all()
        pred=dual.fuse(*pairs,.5,.7)['mean']
        return np.where(weak,4,pred)[~dup]
    names=dual.names+['uncertain']
    rows=[];bar=[]
    for t,b in frames.items():
        image=cv2.imread(str(path/f'frame_{t:03}.png'))
        diff=np.mean(cv2.absdiff(cv2.resize(image,(1920,1080),interpolation=cv2.INTER_CUBIC),b))
        assert diff<6
        mp4=cv2.resize(b,(1672,941),interpolation=cv2.INTER_AREA)
        orig=classify(image)
        pred=classify(mp4)
        png=np.bincount(orig,minlength=5)
        assert list(png)==[int(ref[scene,t][k]) for k in names]
        total=np.bincount(pred,minlength=5)
        assert total.sum()+dup.sum()==len(c)
        rows.append(dict(scene=scene,second=t,decoded_frame=min(3599,t*30),codec=codec,fps=30,frames=count,bytes=f.stat().st_size,mean_abs_difference=round(diff,4),regions=len(c),excluded=int(dup.sum()),changed=int((orig!=pred).sum()),resolved_to_other=int(((orig!=pred)&(orig!=4)&(pred!=4)).sum()),**{'png_'+k:n for k,n in zip(names,png)},**{'mp4_'+k:n for k,n in zip(names,total)}))
        bar.append(cv2.resize(b,(544,306),interpolation=cv2.INTER_AREA))
        print(scene,t,total,'changed',rows[-1]['changed'],flush=True)
    save(scene,rows)
    assert cv2.imwrite(str(out/(scene+'.jpg')),np.vstack(bar),[1,94])
if __name__=='__main__':
    for i in sys.argv[1:]:test(int(i))
    if all((out/(s+'.csv')).exists() for s in dual.scenes):
        rows=[r for s in dual.scenes for r in csv.DictReader(open(out/(s+'.csv')))]
        save('verification',rows)
        assert cv2.imwrite(str(out/'comparison.jpg'),np.hstack([cv2.imread(str(out/(s+'.jpg'))) for s in dual.scenes]),[1,95])
        print('total',sum(int(r['regions'])-int(r['excluded']) for r in rows),'changed',sum(int(r['changed']) for r in rows),'direct',sum(int(r['resolved_to_other']) for r in rows))

