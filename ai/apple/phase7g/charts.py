import os
os.environ['MPLCONFIGDIR']=os.path.abspath('runtime')
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from results import read
from matplotlib.ticker import PercentFormatter

ink,teal,rose,orange,gray,blue='#0b304a','#00866e','#b73e51','#cd7005','#748394','#1976b6'
plt.rcParams.update({'text.color':ink,'axes.labelcolor':ink,'xtick.color':ink,'ytick.color':ink,'axes.spines.top':False,'axes.spines.right':False,'axes.spines.left':False,'axes.edgecolor':'#ccdadd','font.size':10})
h,m=[read(n+'_readings.csv') for n in ['healthy','mixed']]
def vals(rows,k):return [float(r[k]) for r in rows]
x=vals(h,'hours')
def line(ax,rows,k,color,label,marker='o'):
    ax.plot(x,vals(rows,k),marker=marker,ms=3,lw=2,c=color,label=label)
def timeaxis(a):
    a.set_xticks(range(0,73,12))
    a.set_xlabel('Simulated hours')
    a.set_xlim(-1,73)
    a.grid(axis='y',alpha=.2)
    a.legend(frameon=False,loc='upper left',fontsize=9)
def title(a,s):a.set_title(s,loc='left',color=ink,weight='bold',pad=11,fontsize=12)
fig,((a,b),(c,d))=plt.subplots(2,2,figsize=(12,7.6))
fig.subplots_adjust(left=.065,right=.96,top=.84,bottom=.115,hspace=.55,wspace=.2)
fig.text(.045,.935,'Fresh Guard    /    Apple monitoring',fontsize=19,weight='bold')
fig.text(.045,.897,'Two simulated journeys     |     25 frames each     |     Detection 0.15     /     Classification 0.75',color=gray)
title(a,'Visible signs among classified apples')
line(a,h,'ratio',teal,'Healthy scenario')
line(a,m,'ratio',rose,'Mixed scenario')
for t in [.05,.15]:a.axhline(t,color=orange,ls='--',lw=1)
a.set_ylim(-.01,.205)
a.yaxis.set_major_formatter(PercentFormatter(1,0))
timeaxis(a)
title(b,'Mixed scenario   /   Final frame')
keys=['Healthy','Black Pox','Anthracnose','Powdery Mildew','uncertain']
colors=[teal,blue,rose,orange,gray]
numbers=[int(m[-1][k]) for k in keys]
b.pie(numbers,colors=colors,radius=1.1,wedgeprops=dict(width=.31,edgecolor='white'),startangle=90)
b.text(0,0,str(sum(numbers)),ha='center',va='center',weight='bold',fontsize=21)
b.set_xlim(-1.2,3)
for i,(key,v,col) in enumerate(zip(keys,numbers,colors)):
    b.text(1.38,.76-.38*i,f'{v:2}   {key}',color=col,weight='bold')
title(c,'Mixed scenario   /   Model predictions')
for j in (1,2,3):line(c,m,keys[j],colors[j],keys[j])
timeaxis(c)
title(d,'Visible detections per frame')
for rows,col,offset,label in [(h,teal,-.62,'Healthy scenario'),(m,blue,.62,'Mixed scenario')]:
    d.bar([v+offset for v in x],vals(rows,'detected'),width=1.17,color=col,label=label)
timeaxis(d)
d.set_xlim(-2,74)
d.set_ylim(0,145)
d.legend(ncols=2,frameon=False,loc='upper left',fontsize=9)
fig.text(.045,.025,'Dashed lines show demo review thresholds. Predictions are visual flags only. Repeated frames do not count unique fruit.',color=gray)
fig.savefig('journeys.png',dpi=145)
fig,(a,b)=plt.subplots(1,2,figsize=(11,4.2))
fig.subplots_adjust(top=.75,bottom=.21,wspace=.26,left=.07,right=.97)
fig.text(.055,.9,'Fresh Guard    /    Threshold sensitivity',fontsize=17,weight='bold')
title(a,'Validation images   /   86 total')
g=read('validation_grid.csv')[:6]
for k,col in [('accepted',blue),('correct',teal)]:
    a.plot(vals(g,'confidence'),vals(g,k),marker='o',color=col,label=k)
a.set_xlabel('Classification threshold')
a.legend(frameon=False)
title(b,'Mixed final frame   /   15 flagged at each setting')
g=[r for r in read('thresholds.csv') if r['clip']=='mixed' and r['confidence']=='0.75']
b.plot(vals(g,'seg'),vals(g,'last_ratio'),marker='o',color=rose)
b.yaxis.set_major_formatter(PercentFormatter(1,1))
b.set_xlabel('Detection threshold')
for ax in [a,b]:ax.grid(axis='y',alpha=.2)
fig.text(.06,.04,'Raising the detection threshold removes other detections and shrinks the denominator. No new symptoms were added.',color=gray)
fig.savefig('sensitivity.png',dpi=130)
