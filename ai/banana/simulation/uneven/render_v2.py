from pathlib import Path
import cv2, numpy as np, csv
root=Path(__file__).resolve().parents[1]
out=root/'uneven'
def smooth(x):
    u=np.clip(x,0,1)
    return u*u*(3-2*u)
def frames():
    img=cv2.imread(str(out/'original.png'))
    masks=np.load(out/'instances.npz')['masks']
    hsv=cv2.cvtColor(img.astype('f')/255,cv2.COLOR_BGR2HSV)
    H,S,V=cv2.split(hsv)
    green=(H>45)&(H<115)&(S>.28)&(V>.14)
    lab=np.zeros(H.shape,'uint16')
    best=np.zeros_like(H)
    for i,m in enumerate(masks,1):
        x,y,w,h=cv2.boundingRect(m.astype('uint8'))
        b=np.s_[y:y+h,x:x+w]
        d=cv2.distanceTransform(m[b].astype('uint8'),cv2.DIST_L2,5)
        take=(d>best[b])&green[b]
        lab[b][take]=i
        best[b][take]=d[take]
    _,ix=cv2.distanceTransformWithLabels((lab==0).astype('uint8'),cv2.DIST_L2,5,labelType=cv2.DIST_LABEL_PIXEL)
    table=np.zeros(ix.max()+1,dtype='uint16')
    table[ix[lab>0]]=lab[lab>0]
    lab[green]=table[ix[green]]
    assert np.array_equal(lab,cv2.imread(str(out/'labels.png'),-1))
    pos=lab>0
    y,x=np.where(pos)
    idx=lab[pos]
    hue,s,v=hsv[pos].T
    rng=np.random.default_rng(327)
    h,w=lab.shape
    def noise(n):
        return cv2.resize(rng.standard_normal((h//n,w//n)).astype('f'),(w,h),interpolation=cv2.INTER_CUBIC)[pos]
    n=len(masks)
    area=np.bincount(idx,minlength=n+1)
    print('tiny',np.where(area<400),flush=True)
    mean=np.bincount(idx,weights=hue,minlength=n+1)/np.maximum(1,area)
    tips=[3,67,20,19,9,35,38,86,2,14]
    order=np.argsort(mean[1:]+rng.normal(0,.85,n))+1
    order=np.array(tips+[i for i in order if i not in tips])
    # Interpolate transition times from the desired cumulative stage shares
    rank=np.zeros(n+1)
    rank[order]=(np.arange(n)+.5)/n
    def timeline(shares):
        return np.interp(rank,shares,[0,30,60,90,120,170]).astype('f')[idx]
    ripe=np.interp(rank,[0,.25,.40,.65,.90,1],[0,0,30,60,90,106]).astype("f")[idx]
    old=timeline([0,.05,.15,.25,.35,1])
    rot=timeline([0,.0001,.01,.03,.05,1])
    tipdist=np.full(len(idx),500,dtype='f')
    for i in tips:
        sel=idx==i
        coords=np.stack((x[sel],y[sel]),1).astype('f')
        center,axes=cv2.PCACompute(coords,mean=None)
        axis=(coords-center)@axes[0]
        end=coords[axis>=np.percentile(axis,98)].mean(0)
        tipdist[sel]=np.linalg.norm(coords-end,axis=1)
    broad=noise(17)
    small=noise(4)
    grain=noise(1)
    patches=noise(10)+.36*small+.16*grain
    edge=np.exp(-best[pos]/5)
    freckles=cv2.GaussianBlur((rng.random((h,w))<.0025).astype('f'),(7,7),.92)[pos]*8
    alpha=cv2.GaussianBlur(pos.astype('f'),(5,5),.72)[pos]*smooth((s-.22)/.25)*smooth((v-.12)/.19)
    for sec in range(121):
        yellow=smooth(.5+(sec-ripe)/44+.035*broad-.06*edge)*smooth(sec/36)
        aged=smooth(.5+(sec-old)/24)*smooth(sec/38)
        decay=smooth(.5+(sec-rot)/17)
        spots=smooth((patches+1.05*edge+.8*aged-1.31)*1.18)*aged
        brown=np.clip(.77*spots+freckles*(aged*.85+yellow*.08),0,1)
        dark=smooth((32*decay-tipdist+2*small+grain)/8)*decay
        yellow=yellow+(1-yellow)*smooth((sec-90)/30)
        H=hue+yellow*(47+.19*(hue-75)-hue-2*aged)
        H=H*(1-brown)+brown*27
        H=H*(1-dark)+dark*19
        S=np.clip(s+yellow*(.84-s)*.72-.23*brown-.35*dark,0,1)
        V=np.clip((v+.74*yellow*v*(1-v))*(1-.73*brown)*(1-.83*dark),0,1)
        color=cv2.cvtColor(np.stack([H,S,V],1).reshape(-1,1,3).astype('f'),cv2.COLOR_HSV2BGR)[:,0]*255
        frame=img.copy()
        frame[pos]=np.clip(np.rint(img[pos]+alpha[:,None]*(color-img[pos])),0,255).astype('uint8')
        if sec==0:frame=img.copy()
        assert np.array_equal(frame[~pos],img[~pos])
        yield sec,frame
import subprocess
dest=root/'videos/banana_02_uneven_ripening_v2.mp4'
ff=r'C:\Program Files\Webots\msys64\mingw64\bin\ffmpeg.exe'
assert not dest.exists()
cv2.setNumThreads(3)
stream=subprocess.Popen([ff,'-n','-loglevel','error','-f','rawvideo','-pix_fmt','bgr24','-s','1672x941','-r','30','-i','pipe:0','-vf','scale=1920:1080:flags=bicubic:out_color_matrix=bt709,format=yuv420p','-colorspace','bt709','-color_primaries','bt709','-color_trc','bt709','-c:v','libx264','-threads','5','-preset','veryfast','-crf','15','-g','60','-movflags','+faststart','-an',str(dest)],stdin=subprocess.PIPE)
try:
    refs={}
    count=0
    for sec,frame in frames():
        if sec%30==0:
            refs[sec]=frame.copy()
            if sec==0:assert np.array_equal(frame,cv2.imread(str(out/'frame_000.png')))
            if sec==120:
                assert cv2.imwrite(str(dest.with_suffix('.png')),frame)
            print('rendered',sec,flush=True)
        if sec:
            for j in range(30):
                a=j/(29 if sec==120 else 30)
                buffer=cv2.addWeighted(prev,1-a,frame,a,0)
                stream.stdin.write(memoryview(buffer).cast('B'))
                count+=1
        prev=frame
        if sec%15==0:print('frames',count,flush=True)
finally:
    stream.stdin.close()
    status=stream.wait()
assert status==0 and count==3600
cap=cv2.VideoCapture(str(dest))
assert cap.isOpened() and cap.get(5)==30 and cap.get(7)==3600
n=0
while cap.grab():
    if n in [0,900,1800,2700,3599]:
        ok,b=cap.retrieve()
        assert ok and b.shape==(1080,1920,3)
        ref=cv2.resize(refs[round(n/30)],(1920,1080),interpolation=cv2.INTER_CUBIC)
        print('decoded',n,'mean abs error',np.mean(cv2.absdiff(ref,b)),flush=True)
    n+=1
cap.release()
assert n==3600
print('verified',n,dest.stat().st_size)

