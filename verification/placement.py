"""Map the worst setup path from the routed recheck. Links show connectivity only."""
from pathlib import Path
import re
import matplotlib.pyplot as plt
from matplotlib.patches import FancyBboxPatch, Rectangle
root = Path(__file__).resolve().parents[1]
report = (root/'evidence/recheck150/setup.rpt').read_text()
first=report.split('Slack (MET)')[1]
data=first.split('SLICE_X6Y94          FDRE (Prop_fdre_C_Q)')[1].split('(clock faster.clk_out rise edge)')[0]
sites=[(6,94)]+[(int(x),int(y)) for x,y in re.findall(r'SLICE_X(\d+)Y(\d+)',data)]
assert sites == [(6,94),(6,95)]+[(9,y) for y in range(93,101)]+[(11,100),(10,101)]
assert '5.504ns' in first and '0.284ns' in first
red='#ff5065'; white='#f8f8fa'; gray='#b7b7c2'; bg='#0c0c11'; peach='#ffb688'
fig=plt.figure(figsize=(14,7.1),facecolor=bg)
a=fig.add_axes([0,0,1,1],xlim=(0,1400),ylim=(710,0));a.axis('off')
def label(x,y,msg,size=14,col=white,w='normal',ha='left'):
    a.text(x,y,msg,ha=ha,va='center',fontsize=size,color=col,weight=w)
def bar(x,y,w,h,c):
    a.add_patch(Rectangle((x,y),w,h,color=c,lw=0))
label(42,48,'NAS-Eng1ne   /   Critical data path',25,white,'bold')
label(1358,49,'150 MHz     •     SETUP SLACK   +0.284 ns',14,red,'bold','right')
bar(42,91,1316,1,'#404047')
def xy(x,y):return 141+(x-6)*105,181+(101-y)*51
for y in range(93,102):
    label(43,xy(6,y)[1],f'Y{y}',11,gray)
    for x in range(6,12):
        X,Y=xy(x,y)
        if y==101:label(X,130,f'X{x}',12,gray,'bold','center')
        a.plot(X,Y,'o',ms=4,color='#474753')
for p,q in zip(sites,sites[1:]):
    X,Y=xy(*p); xx,yy=xy(*q)
    a.annotate('',xy=(xx,yy),xytext=(X,Y),arrowprops=dict(arrowstyle='-|>',color=red,lw=2,shrinkA=12 if X==xx else 32,shrinkB=12 if X==xx else 32,mutation_scale=13))
names=['Start','Read']+['Carry '+str(i) for i in range(1,9)]+['Select','Write']
for i,(p,name) in enumerate(zip(sites,names)):
    x,y=xy(*p)
    c=red if p[0]==9 else peach
    a.add_patch(FancyBboxPatch((x-43,y-15),86,30,boxstyle='round,pad=0,rounding_size=5',color='#32151e',ec=c))
    label(x,y,name,11,c,'bold','center')
bar(747,126,1,486,'#404047')
label(802,145,'Where the 5.504 ns goes',19,white,'bold')
bar(802,191,274,34,red);bar(1076,191,278,34,'#9e3849')
label(802,256,'Logic   2.729 ns',14,white,'bold');label(1080,256,'Routing   2.775 ns',14,white,'bold')
for i,(title,detail) in enumerate([('01    Read the order quantity','The address drives 46 loads. One hop takes 0.977 ns.'),('02    Update the quantity','Eight CARRY4 cells occupy consecutive rows in X9.'),('03    Write the result','A LUT selects the value for the quantity memory.')]):
    y=337+i*108
    label(802,y,title,15,white,'bold');label(802,y+37,detail,13,gray)
bar(42,642,1316,1,'#404047')
label(42,673,'Vivado 2026.1   /   Slice coordinates from setup.rpt. Arrows show signal order. Physical wire routes are omitted.',13,gray)
fig.savefig(root/'docs'/'critical-path.png',dpi=150)
