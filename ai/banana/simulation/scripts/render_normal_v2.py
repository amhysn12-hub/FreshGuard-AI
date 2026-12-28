"""Continuous mild ripening based on the approved previews."""
from pathlib import Path
import numpy as np, cv2, csv
from PIL import Image
root=Path(__file__).resolve().parents[1]
out=root/'previews'/'mild'
def smooth(x):
    u=np.clip(x,0,1)
    return u*u*(3-2*u)
def frames():
    img=cv2.imread(str(root/'input/banana_original.png'))
    lab=cv2.imread(str(root/'masks/peel_labels.png'),-1)
    h,w=lab.shape
    rng=np.random.default_rng(218)
    def noise(n):
        return cv2.resize(rng.standard_normal((h//n,w//n)).astype('f'),(w,h),interpolation=cv2.INTER_CUBIC)
    # Share timing across strongly overlapping detections without changing original masks
    lab[lab==75]=66
    lab[lab==78]=72
    pos=lab>0
    idx=lab[pos]
    hsv=cv2.cvtColor(img.astype('f')/255,cv2.COLOR_BGR2HSV)
    hue,s,v=hsv[pos].T
    alpha=(cv2.GaussianBlur(pos.astype('f'),(5,5),.78)[pos]*smooth((s-.14)/.26)*smooth((v-.08)/.17))
    mid=rng.uniform(.23,.85,80).astype('f')
    mid[[19,36,60,40,13,56,22,79]]=np.linspace(.77,.89,8)
    early=[6,18,35,4,37,43,42,54,2,70]
    mid[early+[10,17]]=rng.uniform(.22,.36,12)
    onset=np.full(80,2.,dtype='f')
    onset[early]=[.43,.68,.61,.73,.58,.69,.64,.72,.49,.65]
    onset[[10,17]]=.68
    y,x=np.where(pos)
    edge=cv2.distanceTransform(pos.astype('uint8'),cv2.DIST_L2,5)[pos]
    broad=noise(19)[pos]
    small=noise(4)[pos]
    grain=noise(1)[pos]
    freckles=cv2.GaussianBlur((rng.random((h,w))<.0026).astype('f'),(7,7),.92)[pos]*8
    mottled=noise(10)[pos]+.36*small+.22*grain
    tip=np.zeros(len(x),dtype='f')
    for i,cx,cy in [(10,780,345),(17,440,652)]:
        sel=idx==i
        tip[sel]=np.hypot(x[sel]-cx,y[sel]-cy)
    damage=np.isin(idx,[10,17])
    for sec in range(121):
        t=sec/120
        yellow=smooth(.5+(t-mid[idx]+.025*broad+.009*small-.062*np.exp(-edge/6))/.46)
        old=smooth((t-onset[idx])/.34)
        spots=smooth((mottled+.93*np.exp(-edge/6)+old*.68-1.31)*1.25)*old
        brown=np.clip(.75*spots+freckles*(old*.75+yellow*.09),0,1)
        rot=damage*smooth((t-.74)/.2)*smooth((31*smooth((t-.74)/.26)-tip+2*small+grain)/7)
        yellow=yellow+(1-yellow)*smooth((sec-90)/30)
        H=hue+yellow*(47+.24*(hue-72)-hue-3*old)
        H=H*(1-brown)+brown*27
        H=H*(1-rot)+rot*20
        S=np.clip(s+yellow*(.83-s)*.63-.25*brown-.38*rot,0,1)
        V=np.clip((v+.78*yellow*v*(1-v))*(1-.72*brown)*(1-.81*rot),0,1)
        if sec==120:
            print("Tip coverage",[(i,round(float(rot[idx==i].mean()),3)) for i in [10,17]])
        color=cv2.cvtColor(np.stack([H,S,V],1).reshape(-1,1,3).astype('f'),cv2.COLOR_HSV2BGR)[:,0]*255
        frame=img.copy()
        frame[pos]=np.clip(np.rint(img[pos]+alpha[:,None]*(color-img[pos])),0,255).astype('uint8')
        if sec==0:frame=img.copy()
        assert np.array_equal(frame[~pos],img[~pos])
        yield sec,frame


import subprocess
dest=root/'videos/banana_01_normal_ripening_v2.mp4'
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

