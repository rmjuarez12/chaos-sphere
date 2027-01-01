"""Draws chibi faces as SVG. Feet at y=0, up is negative, about 2 heads tall (~370 with hair)."""
from math import sin, cos, radians
OUT='#2a1f3d'; _n=[0]
def uid():
    _n[0]+=1; return f'c{_n[0]}'
def f(v): return ('%.1f'%v).rstrip('0').rstrip('.')
def shp(d,base,shade=None,w=5,dx=-7,dy=-8,inner='',out=OUT):
    """Cel shading: the shade shows where the shape, moved up left, doesn't cover it."""
    i=uid(); s=f'<clipPath id="{i}"><path d="{d}"/></clipPath><path d="{d}" fill="{shade or base}"/><g clip-path="url(#{i})">'
    if shade: s+=f'<path d="{d}" fill="{base}" transform="translate({dx} {dy})"/>'
    s+=inner+'</g>'
    if w: s+=f'<path d="{d}" fill="none" stroke="{out}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round"/>'
    return s
def line(d,c=OUT,w=4): return f'<path d="{d}" fill="none" stroke="{c}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"/>'
def fill(d,c,o=1): return f'<path d="{d}" fill="{c}" opacity="{o}"/>'
def ell(x,y,rx,ry): return f'M{f(x-rx)},{f(y)}a{f(rx)},{f(ry)} 0 1 0 {f(2*rx)},0a{f(rx)},{f(ry)} 0 1 0 {f(-2*rx)},0Z'
def rrect(x,y,w,h,r): return f'M{f(x+r)},{f(y)}h{f(w-2*r)}a{r},{r} 0 0 1 {r},{r}v{f(h-2*r)}a{r},{r} 0 0 1 {-r},{r}h{f(-(w-2*r))}a{r},{r} 0 0 1 {-r},{-r}v{f(-(h-2*r))}a{r},{r} 0 0 1 {r},{-r}Z'
def g(s,x=0,y=0,rot=0,sx=1,sy=None,o=None):
    return f'<g transform="translate({f(x)} {f(y)}) rotate({f(rot)}) scale({sx} {sy if sy is not None else sx})"'+(f' opacity="{o}"' if o else '')+f'>{s}</g>'
def limb(pts,w,base,shade,cap='round'):
    (a,b),(c,d),(e,h)=pts
    p=f'M{f(a)},{f(b)}Q{f(c)},{f(d)} {f(e)},{f(h)}'
    st=lambda col,ww,t='':f'<path d="{p}" fill="none" stroke="{col}" stroke-width="{f(ww)}" stroke-linecap="{cap}"{t}/>'
    return st(OUT,w+10)+st(shade,w)+st(base,w*.62,' transform="translate(-2 -2)"')
def bolt(x,y,s,c='#ffd94d',w=4,rot=0):
    return g(shp('M6,-30L-16,4L-2,4L-8,30L16,-6L3,-6Z',c,'#f0a820',w/s if s else w,-3,-3),x,y,rot,s)
def leaf(x,y,rot,l=46,wd=17,c='#8ee05a',s='#55b04a',w=5):
    d=f'M0,0C{f(-wd*1.25)},{f(-l*.3)} {f(-wd)},{f(-l*.85)} 0,{-l}C{f(wd)},{f(-l*.85)} {f(wd*1.25)},{f(-l*.3)} 0,0Z'
    return g(shp(d,c,s,w,-4,-3)+line(f'M0,-5L0,{f(-l*.68)}',s if s!=c else OUT,3),x,y,rot)
def star(x,y,r,c): return fill(f'M{x},{y-r}Q{x},{y} {x+r},{y}Q{x},{y} {x},{y+r}Q{x},{y} {x-r},{y}Q{x},{y} {x},{y-r}Z',c)

# ---------- face
SKIN=('#ffe6d3','#f8bfa6'); 
FACE='M-79,-262C-83,-214 -54,-181 -10,-172Q0,-170 10,-172C54,-181 83,-214 79,-262C79,-338 -79,-338 -79,-262Z'
def eye(x,y,side,c,kind='open',girl=False):
    d,l=c; k='<g transform="translate(%s %s) scale(%s 1)">'%(f(x),f(y),side)  # +x = outwards
    lash=5.5 if girl else 5
    if kind in('happy',):  s=line('M-17,7Q0,-17 17,7',OUT,6.5)+(line('M15,4L23,-1',OUT,4) if girl else '')
    elif kind=='closed': s=line('M-17,-3Q0,13 17,-3',OUT,6)+(line('M14,2L22,6M8,6L13,13',OUT,3.5) if girl else '')
    elif kind=='hurt': s=line('M15,-15L-13,0L15,14',OUT,6.5)
    elif kind=='dizzy': s=line('M1,1C5,-3 9,3 3,8C-7,13 -14,1 -8,-8C0,-19 18,-13 17,3C16,19 -4,24 -14,15',OUT,4.5)
    else:
        h={'open':22,'wide':24,'focus':18,'sad':20}[kind]; i=uid(); gr=uid(); ir=.72 if kind=='wide' else 1
        s=f'<linearGradient id="{gr}" x1="0" y1="0" x2="0" y2="1"><stop offset="0.12" stop-color="{d}"/><stop offset="1" stop-color="{l}"/></linearGradient><clipPath id="{i}"><path d="{ell(0,0,18,h)}"/></clipPath>'
        s+=fill(ell(0,0,18,h),'#fff')+f'<g clip-path="url(#{i})">'+f'<path d="{ell(-1.5,1,15*ir,21*ir)}" fill="url(#{gr})"/>'+fill(ell(-1.5,-1,7*ir,10*ir),OUT)+fill('M-20,-30H20V%s Q0,%s -20,%s Z'%(f(-h+9),f(-h+4),f(-h+9)),OUT,.28)+'</g>'
        # Highlights on the same side in both eyes.
        s+=fill(ell(-6*side-1,-9,5.5,6.5),'#fff')+fill(ell(5*side,10,3,3.5),'#fff',.9)
        top={'open':'M-19,-9C-12,-29 11,-31 20,-8','wide':'M-19,-11C-12,-32 11,-33 20,-10','focus':'M-19,-4C-8,-20 9,-25 21,-15','sad':'M-19,-13C-9,-27 10,-25 20,-5'}[kind]
        s+=line(top,OUT,lash+2)+(line('M18,-12L27,-17M20,-5L28,-7',OUT,4) if girl else line('M18,-10L23,-7',OUT,4.5))
        s+=line('M-8,%s Q1,%s 10,%s'%(f(h),f(h+2),f(h-2)),OUT,2.5)
    return k+s+'</g>'
def face(exp=('open','flat','smile'),c=('#1c6f9e','#6ff0ff'),girl=False,brow='#b4541a',skin=SKIN):
    """exp: eyes, brows, mouth"""
    E=exp
    s=''
    for sd in(-1,1):
        k=E[0]
        if k=='wink': k='happy' if sd==1 else 'open'
        s+=fill(ell(sd*45,-199,11,6),'#ff8f94',.55)
        s+=eye(sd*37,-227,sd,c,k,girl)
        b={'flat':'M-12,2Q0,-5 13,1','up':'M-12,-3Q0,-11 13,-3','angry':'M-15,8L13,-4','sad':'M-13,-6Q2,-3 14,6'}[E[1]]
        s+=f'<g transform="translate({sd*38} -264) scale({sd} 1)">'+line(b,brow,4.5 if not girl else 3.5)+'</g>'
    R='#a8324a'; T='#ff8a8f'
    m={'smile':line('M-9,-193Q0,-184 9,-193',OUT,4),'smirk':line('M-10,-190Q2,-186 11,-195',OUT,4),'small':line('M-5,-191Q0,-188 5,-191',OUT,4),
       'cat':line('M-11,-194Q-5,-185 0,-193Q5,-185 11,-194',OUT,4),'frown':line('M-9,-186Q0,-195 9,-186',OUT,4),
       'wavy':line('M-13,-188Q-8,-196 -3,-189T7,-189T14,-192',OUT,4),
       'o':shp(ell(0,-189,6,8),R,None,4),'open':shp('M-14,-197Q0,-193 14,-197Q13,-177 0,-176Q-13,-177 -14,-197Z',R,None,4,inner=fill(ell(0,-177,9,7),T))}[E[2]]
    return s+m
