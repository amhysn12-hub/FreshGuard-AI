import sys,subprocess
from pathlib import Path
output=Path(__file__).resolve().parent
sys.path.insert(0,str(output.parents[1]/'realism_v2/scripts'))
from analyze_reference import base,root,cv2,np,csv
from scipy.ndimage import find_objects
scenes=['preventive','adaptive','emergency']
folders=['masks','uneven','emergency/v3']
def old(i):return root/'videos/protected'/('0'+str(i+1)+'_'+scenes[i])
def sm(x):
    x=np.clip(x,0,1)
    return x*x*(3-2*x)
def load(i):
    folder=root/folders[i]
    img=cv2.imread(str(folder/'original.png' if i else root/'input/banana_original.png'))
    lab=cv2.imread(str(old(i)/'render_only.png' if i==2 else folder/('labels.png' if i else 'peel_labels.png')),-1)
    if i==0:
        lab[lab==75]=66
        lab[lab==78]=72
    hsv=cv2.cvtColor(img.astype('f')/255,cv2.COLOR_BGR2HSV)
    pos=lab>0
    idx=lab[pos]
    hue,s,v=hsv[pos].T
    rng=np.random.default_rng(653+i)
    area=np.bincount(idx)
    ids=np.where(area>0)[0]
    score=np.bincount(idx,weights=hue)/np.maximum(1,area)+rng.normal(0,1.35,len(area))
    order=ids[np.argsort(score[ids])]
    early=order[:int(.30*len(ids))]
    chosen=early[area[early]>4000][:4]
    order=np.r_[chosen,order[~np.isin(order,chosen)]]
    ranks=np.zeros(len(area),'f')
    ranks[order]=(np.arange(len(ids))+.5)/len(ids)
    times=list(csv.DictReader(open(old(i)/'scenario.csv')))
    return img,lab,ranks,times
def limits(row):
    return (1-float(row['visual_unripe_pct'])/100,(float(row['visual_overripe_pct'])+float(row['visual_rotten_pct']))/100,float(row['visual_rotten_pct'])/100)
def render(i):
    img,lab,ranks,times=load(i)
    dest=base/'previews'/scenes[i]

    refs={r['class']:{k:float(r[k]) for k in ['hue_deg','brightness','saturation','dark_fraction','detail','largest_dark']} for r in csv.DictReader(open(base/'reference_stats/stats.csv')) if r['split']=='train'}
    g,rp,op,dp=[refs[n] for n in ['unripe','ripe','overripe','rotten']]
    pos=lab>0
    rank=ranks[lab[pos]]
    hue,s,v=cv2.cvtColor(img.astype('f')/255,cv2.COLOR_BGR2HSV)[pos].T
    h,w=lab.shape
    rng=np.random.default_rng(448+i)
    def noise(n):
        return cv2.resize(rng.standard_normal((h//n,w//n)).astype('f'),(w,h),interpolation=cv2.INTER_CUBIC)[pos]
    u=np.zeros_like(lab,dtype='f'); side=u.copy()
    for k,box in enumerate(find_objects(lab),1):
        if box is None:continue
        sel=lab[box]==k
        y,x=np.where(sel)
        p=np.stack([x,y],1).astype('f')
        center,axes=cv2.PCACompute(p,mean=None)
        a,b=((p-center)@axes.T).T
        a=(a-a.min())/max(1,np.ptp(a))
        u[box][sel]=a
        trend=np.polyval(np.polyfit(a,b,2),a)
        side[box][sel]=(b-trend)/max(1,np.percentile(abs(b-trend),96))
    u=u[pos];side=side[pos]
    edges=sm((abs(u-.5)-.28)/.22)
    alpha=cv2.GaussianBlur(pos.astype('f'),(5,5),.7)[pos]*sm((s-.16)/.23)*sm((v-.08)/.16)
    broad=noise(16);fine=noise(3);grain=noise(1)
    mottled=.64*noise(8)+.31*fine+.17*grain
    vein=sm(1-abs(side-.5+.08*broad)/.2)+sm(1-abs(side+.6+.06*broad)/.16)
    streak=vein*sm(.45+.5*broad+.15*fine)
    points=cv2.GaussianBlur((rng.random((h,w))<.004).astype('f'),(7,7),.85)[pos]*7
    for t in range(121):
        r,o,d=limits(times[t])
        fade=sm(t/40)
        yellow=sm(.5+(r-rank)/.059+.025*broad-.13*edges)*fade
        aging=sm(.5+(o-rank)/.016)*sm(t/33) if i else 0
        damage=sm(.5+(d-rank)/.006)*sm((t-30)/25) if i else 0
        old=aging*np.where(rank<limits(times[-1])[2],.42,1.).astype("f")
        fleck=sm((mottled+.57*abs(side)+.56*edges+.5*streak+old*op['dark_fraction']-1.10)*1.1)*old
        brown=np.clip(.88*fleck+(.45*old+.14*yellow)*points+.52*old*streak,0,.98)
        dist=u+.038*fine+.018*grain+.085*side**2
        lesion=sm((1.5*dp['largest_dark']*damage-dist)/.09)*damage
        rim=sm((.42*damage-dist)/.21)*damage
        H=hue+fade*.6*(g['hue_deg']-hue)
        H=H*(1-yellow)+yellow*(rp['hue_deg']-2+.13*(hue-75)+1.4*broad+2*edges)
        H+=old*(op['hue_deg']-rp['hue_deg'])+damage*(dp['hue_deg']-rp['hue_deg'])
        H=H*(1-brown)+brown*(27+fine*3)
        H=H*(1-rim)+rim*(20+fine*3)
        S=s+fade*.23*(g['saturation']-s)
        S=S*(1-.7*yellow)+.7*yellow*rp['saturation']
        S=S+old*(op['saturation']-rp['saturation'])-.21*brown-.36*lesion+.03*fine*aging
        V=v+.54*yellow*v*(1-v)
        V*=1-(1-op['brightness']/rp['brightness'])*.50*old
        V*=1-.69*brown
        V*=1-.30*rim
        V*=1-.80*lesion
        V+=grain*(.004*yellow+old*op['detail']/210+damage*dp['detail']/175)+.025*aging*fine
        color=cv2.cvtColor(np.stack([H,np.clip(S,0,1),np.clip(V,0,1)],1).reshape(-1,1,3).astype('f'),cv2.COLOR_HSV2BGR)[:,0]*255
        frame=img.copy()
        if t:frame[pos]=np.clip(np.rint(img[pos]+alpha[:,None]*(color-img[pos])),0,255).astype('uint8')
        assert np.array_equal(frame[~pos],img[~pos])
        if t%30==0:
            assert np.array_equal(frame,cv2.imread(str(dest/f'frame_{t:03}.png')))
            print(scenes[i],t,'matched',flush=True)
        yield frame
ff=r'C:\Program Files\Webots\msys64\mingw64\bin\ffmpeg.exe'
cv2.setNumThreads(3)
def export(i):
    file=output/f'banana_{i+1:02}_{scenes[i]}.mp4'
    assert not file.exists()
    source=render(i)
    prev=next(source)
    cmd=[ff,'-n','-loglevel','error','-f','rawvideo','-pix_fmt','bgr24','-s','1672x941','-r','30','-i','pipe:0','-vf','scale=1920:1080:flags=bicubic:out_color_matrix=bt601,format=yuv420p','-colorspace','smpte170m','-color_primaries','bt709','-color_trc','bt709','-c:v','libx264','-threads','5','-preset','veryfast','-crf','14','-g','60','-movflags','+faststart','-an',str(file)]
    with subprocess.Popen(cmd,stdin=subprocess.PIPE) as proc:
        count=0
        for t,frame in enumerate(source,1):
            for j in range(30):
                a=j/(29 if t==120 else 30)
                buf=cv2.addWeighted(prev,1-a,frame,a,0)
                proc.stdin.write(memoryview(buf).cast('B'))
                count+=1
            prev=frame
    assert proc.returncode==0 and count==3600
    print(file.name,file.stat().st_size,flush=True)
if __name__=='__main__':
    for i in (2,0,1):export(i)
