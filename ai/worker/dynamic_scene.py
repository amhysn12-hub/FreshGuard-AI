"""Peel renderer adapted from realism_v2. Only RGB pixels go to inference."""
import csv
import cv2
import numpy as np
from .config import SIM as root
base = root / "realism_v2"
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
    return img,lab,ranks


def renderer(i):
    img,lab,ranks=load(i)
    with (base/"reference_stats/stats.csv").open() as stream:
        refs={row["class"]:{k:float(row[k]) for k in ("hue_deg","brightness","saturation","dark_fraction","detail","largest_dark")}
              for row in csv.DictReader(stream) if row["split"]=="train"}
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
    # Only onset uses the pre-climacteric exposure. After onset use wall-clock
    # simulated hours. Labels are texture geometry and never enter inference.
    from .thermal.green_life import initial_hours
    onset = initial_hours(scenes[i],ranks)
    ids = lab[pos]
    def draw(exposure, history=None):
        if not np.isfinite(exposure) or exposure < 0:
            raise ValueError("invalid thermal age")
        if history is None:
            history=[0.,exposure]
            hours=exposure
        else:
            hours=(len(history)-1)*.25
        crossed=np.interp(onset,history,np.linspace(0,hours,len(history)))
        elapsed=np.where(onset<=0,hours-onset,np.where(onset<=exposure,hours-crossed,0.))
        post=elapsed[ids].astype('f')
        t=hours*120/72
        fade=sm(t/40)
        early=sm((exposure-onset[ids]+20)/20)
        yellow=sm(.08*early+post/28+.025*broad-.13*edges)*fade
        aging=sm((post-80)/18)*sm(t/33)
        damage=sm((post-97)/14)*sm((t-30)/25)
        old=aging*np.where(rank<(.02 if i==1 else .03),.42,1.).astype("f")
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
        return frame
    return draw
