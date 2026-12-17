from matplotlib import pyplot as plt
import pandas as pd
from matplotlib.patches import FancyBboxPatch
red='#ff455a'
grey='#b7b5c1'
bg='#0c0c11'
def base(h,title,tag):
    fig=plt.figure(figsize=(14,h/100),facecolor=bg)
    a=fig.add_axes([0,0,1,1],xlim=(0,1400),ylim=(h,0))
    a.axis('off')
    a.text(40,57,title,color='white',size=24,weight='bold')
    a.text(1355,55,tag,color=red,ha='right',size=13,family='monospace')
    return a
a=base(735,'NAS-Eng1ne   /   System architecture','ARTIX-7    •    NEXYS VIDEO')
def row(y,title,items,active):
    col=red if active else grey
    a.text(40,y,title,color=col,weight='bold',size=13)
    for i,(name,detail) in enumerate(items):
        x=40+i*337
        a.add_patch(FancyBboxPatch((x,y+20),307,90,boxstyle='round,pad=0,rounding_size=9',facecolor='#221317' if active else '#17171e',edgecolor=col,lw=1,linestyle='-' if active else '--'))
        a.text(x+16,y+57,name,color='white',size=15,weight='bold')
        a.text(x+16,y+87,detail,color=grey,size=12)
        if i<3:a.annotate('',(x+336,y+65),(x+308,y+65),arrowprops=dict(arrowstyle='->',color=col,lw=2))
row(112,'01    /    IMPLEMENTED     •     150 MHz routed demo', [('Board replay','6 commands  ·  128 bits'),('Message parser','ID, side, price, quantity'),('Order manager','16 slots  ·  one symbol'),('Best bid and offer','Scan, publish, check LEDs')],True)
row(276,'02    /    VERIFIED IN SIMULATION     •     20,000 commands', [('Python generator','Valid and mixed streams'),('cocotb driver','Ready / valid handshake'),('RTL and Python model','Compare orders and quotes'),('Latency analysis','Cycles, p50, p99 and rate')],True)
row(440,'03    /    PLANNED INPUT     •     Start with custom UDP packets, then decode exchange messages', [('Rust replay','Sequence and timestamp'),('1 GbE receiver','Ethernet, IPv4, UDP, FIFO'),('MoldUDP64','Framing and gap detection'),('ITCH 5.0 decoder','Normalise 64-bit order IDs')],False)
row(604,'04    /    PLANNED PROCESSING     •     Later migrate the receiver to a 10 GbE SFP+ board', [('Wider event format','Adds, fills, cancels, replaces'),('Scaled order book','Indexed lookup and BRAM'),('Quote analytics','Spread and paper signals'),('Host validation','UDP return and comparison')],False)
plt.savefig('docs/architecture.png',dpi=140)
a=base(500,'Six orders on the Nexys Video model','RTL SIMULATION    /    100 MHz')
d=pd.read_csv('evidence/replay.csv').iloc[:202]
x=lambda i: 166+i*5.8
for i,idx in enumerate(d.index[d.accept==1]):
    a.text(x(idx),109,['ADD 1','ADD 2','ADD 3','CANCEL 2','FILL 10','FILL 20'][i],size=11,weight='bold',color=grey)
    a.plot([x(idx)]*2,[123,433],color='#38323b',ls=':')
for i,k in enumerate(['accept','done','bid','ask','pass','error']):
    y=165+i*53
    a.text(40,y-4,k.upper(),color='white',family='monospace',size=13)
    if k in ['bid','ask']:
        v=d[k].where(d[k+'_valid']==1,-1)
        cuts=list(v.index[v.diff()!=0])+[len(v)]
        for j,t in zip(cuts,cuts[1:]):
            a.fill_between([x(j)+1,x(t)-1],y-27,y+4,color='#451722' if v[j]>=0 else '#24232c')
            a.text((x(j)+x(t))/2,y-5,str(v[j]) if v[j]>=0 else '—',ha='center',color='white',size=12)
    else:a.step(x(d.index),y-25*d[k],where='post',color=red,lw=1.8)
a.text(40,474,'Rising-edge samples     /     First acceptance at 0     •     First done sampled at 36     •     Replay passes at 182',color=grey,size=13)
assert d.index[d['pass']==1][0]==182
plt.savefig('docs/replay.png',dpi=140)
