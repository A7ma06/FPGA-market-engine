"""Plot the raw ILA samples, with the trigger at sample 32."""
import matplotlib.pyplot as plt
from matplotlib.patches import Rectangle
from check_capture import decode, compare, simulate, FIELDS, EVIDENCE, ROOT

samples = decode(EVIDENCE / "NAS-replay.csv")
compare(samples, simulate())
s = dict(zip(FIELDS, zip(*samples)))
starts = [n for n, x in enumerate(s["accept"]) if x]
ends = [n for n, x in enumerate(s["done"]) if x]
red, white, grey = "#ff5267", "#faf9fb", "#b7b5be"
fig = plt.figure(figsize=(14, 6.4), facecolor="#0c0c11")
a = fig.add_axes([0,0,1,1], xlim=(0,1400), ylim=(640,0))
a.axis("off")

def label(x, y, msg, size=13, col=white, bold=False, align="left"):
    a.text(x,y,msg,fontsize=size,color=col,weight="bold" if bold else "normal",
           ha=align,va="center")

def box(x, y, w, h, color):
    a.add_patch(Rectangle((x,y),w,h,color=color,lw=0))

def x(n):
    return 166 + (n-24)*5.69

label(40,46,"NAS-Eng1ne   /   Hardware replay",23,white,True)
label(1360,46,"NEXYS VIDEO     •     ILA     /     100 MHz",13,red,True,"right")
label(40,93,"Samples 24–233 of the 1,024-sample capture    /    Trigger at sample 32",13,grey)
for t in range(24,234,10):
    a.plot([x(t)]*2,[183,507],color="#212127",lw=1)
for i, n in enumerate(starts):
    mid = (x(n)+x(ends[i]))/2
    title = ["ADD BUY","ADD BUY","ADD SELL","CANCEL","TRADE","TRADE"][i]
    label(mid,135,title,12,white,True,"center")
    desc = f"ID {s['id'][n]}" + (f"  ×  {s['qty'][n]}" if s["qty"][n] else "")
    label(mid,161,desc,11,grey,False,"center")
    a.plot([x(n)]*2,[180,507],color="#6c3743",ls="--",lw=1)
for i,k in enumerate(["accept","done","bid","ask","pass","error"]):
    y=221+55*i
    label(40,y-12,k.upper(),12,white,True)
    if k in ("bid","ask"):
        v=[val if flag else None for val,flag in zip(s[k],s[k+"_valid"])]
        cuts=[24]+[j for j in range(25,234) if v[j]!=v[j-1]]+[234]
        for l,r in zip(cuts,cuts[1:]):
            box(x(l)+1,y-31,x(r)-x(l)-2,39,"#50212c" if v[l] else "#202028")
            label((x(l)+x(r))/2,y-11,str(v[l]) if v[l] else "—",14,white,True,"center")
    else:
        a.step([x(n) for n in range(24,235)],[y-28*t for t in s[k][24:235]],where="post",color=red,lw=2)
for t in [32]+ends:
    label(x(t),533,str(t),12,grey,False,"center")
label(40,533,"SAMPLE",12,grey,True)
box(40,563,1320,1,"#3b3b46")
label(40,599,"6 / 6 completed     •     PASS at sample 214     •     12,288 field comparisons",14,white,True)
label(1360,599,"0 MISMATCHES",14,red,True,"right")
fig.savefig(ROOT / "docs/hardware.png",dpi=150)
