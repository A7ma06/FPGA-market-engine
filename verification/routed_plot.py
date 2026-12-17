"""Render the routed demo summary from Experiment 02 and the earlier sweep."""
from pathlib import Path
import re
import matplotlib.pyplot as plt
from matplotlib.patches import Rectangle

root = Path(__file__).resolve().parents[1]
data = root / 'evidence' / 'routed150'
timing = (data / 'timing.rpt').read_text()
setup = (data / 'setup.rpt').read_text()
route = (data / 'route.rpt').read_text()
rows = (data / 'utilisation.rpt').read_text().splitlines()
lut = next(line for line in rows if '| fast_top ' in line).split('|')
wns, whs, pulse = [float(x) for x in re.search(r'WNS\(ns\).*\n.*\n(.*)', timing)[1].split()[::4]]
total, logic, wiring = map(float, re.search(r'Data Path Delay:\s+([.\d]+)ns.*logic ([.\d]+)ns.*route ([.\d]+)ns', setup).groups())
nets = re.findall(r'(?:routable nets|fully routed nets)\.+\s+:\s+(\d+)', route)
assert len(nets)==2 and nets[0]==nets[1]
assert abs(total - logic - wiring)<0.001
before = -0.384  # Experiment 01 sweep screenshot, same 150 MHz target
fg, grey, red, bg = '#f7f4f4', '#bab7c1', '#ff475a', '#0c0c11'
fig = plt.figure(figsize=(14,6.35), facecolor=bg)
ax = fig.add_axes((0,0,1,1), xlim=(0,1400), ylim=(635,0))
ax.axis('off')
def label(x,y,text,size=14,c=fg,weight='normal',ha='left'):
    ax.text(x,y,text,size=size,weight=weight,color=c,ha=ha,va='center')
def line(x,y,w,h,c):
    ax.add_patch(Rectangle((x,y),w,h,color=c,lw=0))
label(44,43,'NAS-Eng1ne   /   Routed timing',24,fg,'bold')
label(1356,43,'NEXYS VIDEO     /     16 SLOTS     /     VIVADO 2026.1',13,red,'bold','right')
line(44,83,1312,1,'#48444c')
for x,title,v in [(44,'CLOCK','150 MHz'),(371,'SETUP SLACK',f'{wns:+.3f} ns'),(707,'HOLD SLACK',f'{whs:+.3f} ns'),(1040,'PULSE WIDTH SLACK',f'{pulse:+.3f} ns')]:
    label(x,119,title,12,grey,'bold')
    label(x,165,v,25,fg,'bold')
line(44,207,1312,1,'#48444c')
label(44,253,'Setup slack at 150 MHz',18,fg,'bold')
label(742,253,'Slowest setup path',18,fg,'bold')
label(742,294,'Search address → stored quantity → update',14,grey)
for y,title,v,c in [(333,'Exp. 01',before,'#9c3446'),(410,'Exp. 02',wns,red)]:
    label(44,y,title,14)
    line(375+min(v*385,0),y-16,abs(v*385),32,c)
    label(375+v*385+(11 if v>0 else -11),y,f'{v:+.3f}',14,fg,'bold','left' if v>0 else 'right')
line(375,305,1,142,grey)
label(375,466,'0 ns',12,grey,'normal','center')
label(44,504,f'{wns-before:+.3f} ns across the two implementations',14,fg,'bold')
width=610*logic/total
line(742,333,width,36,red)
line(742+width,333,610-width,36,'#833047')
label(742,402,f'Logic   {logic:.3f} ns',14)
label(742+width,402,f'Routing   {wiring:.3f} ns',14)
label(742,504,f'{total:.3f} ns data delay   /   {wiring/total:.1%} routing',14,fg,'bold')
line(44,548,1312,1,'#48444c')
label(44,591,f'Fixed replay demo    •    {lut[3].strip()} LUTs    •    {lut[7].strip()} FFs    •    {nets[1]} / {nets[0]} nets routed',14,grey)
label(1355,591,'2 warnings under review',14,red,'bold','right')
fig.savefig(root/'docs'/'timing.png',dpi=150)
