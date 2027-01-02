"""Deterministic, tileable reflectance, micro-height and ORM sets. Coordinates in metres.
All colours written as sRGB, other outputs linear. Neutral base tints preserve the store palette.
Regenerate with python -X utf8 Tools/materials.py from the PBR project.
"""
from pathlib import Path
import json
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates
from scipy.spatial import cKDTree
root=Path(__file__).resolve().parents[2]
out=root/'songjian/pbr/maps'
out.mkdir(parents=True,exist_ok=True)
stats={}
tau=np.float32(2*np.pi)
def start(n,seed):
    global rng,N,X,Y
    rng=np.random.default_rng(seed)
    N=n
    Y,X=(np.mgrid[:N,:N].astype('f')+.5)/N
def nz(a):return (a-a.mean())/max(1.e-6,a.std())
def blur(a,s):return gaussian_filter(a,s,mode='wrap')
def noise(x=0,y=None):
    if y is None:y=x
    a=rng.standard_normal((N,N),dtype='f')
    if max(x,y)>0:a=blur(a,(y,x))
    return nz(a)
def smooth(x):
    t=np.clip(x,0.,1.)
    return t*t*(3-2*t)
def spray(x,y,a):
    return map_coordinates(a,[y*N-.5,x*N-.5],mode='grid-wrap',order=1)
def vnoise(s): # periodic bands, downsample-friendly
    q=np.zeros_like(X)
    for i in range(7):
        m,n=rng.integers(-s,s+1,size=2)
        q+=np.sin(tau*(m*X+n*Y+rng.random()))
    return nz(q)
def rgb(v,red=1.,green=1.,blue=1.):
    return np.stack([v*red,v*green,v*blue],-1)
def save(name,c,h,ao,rough,metal,meters,amp):
    hx,hy=[(np.roll(h,-1,i)-np.roll(h,1,i))*.5*amp for i in (1,0)]
    normal=np.stack([-hx,-hy,np.ones_like(X)],-1)
    normal/=np.linalg.norm(normal,axis=-1,keepdims=True)
    orm=np.stack([ao+0.*X,rough+0.*X,metal+0.*X],-1)
    if c.ndim==2:c=rgb(c)
    values={}
    for suffix,tex in [('base',c),('normal',normal*.5+.5),('orm',orm)]:
        b=(np.clip(tex,0.,1.)*255+.5).astype(np.uint8)
        Image.fromarray(b).save(out/f'{name}_{suffix}.png',compress_level=4)
        values[suffix]=np.round(b.mean(axis=(0,1))/255,4).tolist()
    stats[name]=dict(resolution=N,metres=meters,**values)
    print(name,stats[name]['orm'])
def wood():
    start(1024,1701)
    # Tangent U across fibres. Crown figure, earlywood/latewood and short vessel pores.
    warp=.022*np.sin(tau*(X*2+.18*np.sin(tau*Y)))+.008*vnoise(2)+.0018*noise(17,72)
    u=X+warp; v=Y+.004*vnoise(3)
    crown=np.sin(tau*(4*u+.06*noise(25,130)))+.68*np.cos(tau*v*2.)
    phase=2.8*crown+63.*u+.21*noise(9,42)
    lines=(.5+.5*np.cos(tau*phase))**8
    fibres=spray(u,v,noise(.51,14.))
    dark=np.clip(spray(u+.0007*noise(4,6),v,noise(.35,3.8))-1.58,0,1)
    row=spray(u,v,noise(7,153))
    a=.782+.037*row+.021*noise(13,56)-.051*lines+.023*fibres-.102*dark+.009*noise()
    rough=.385+.021*fibres+.018*row+.094*dark+.019*lines+.011*noise()
    save('walnut',rgb(a,1.01,1-.015*row,.979-.023*row),.42*fibres-1.42*dark-.35*lines+.28*row+.08*noise(),.987-.118*dark-.019*lines,rough,0,[.88,1.38],.098)
    # Stave widths are locked to the existing 26 divisions of the turned bucket.
    start(768,233)
    stave=np.floor(X*13.)
    shift=rng.uniform(0.,1.,13).astype('f')[stave.astype(int)]
    u=X+.014*shift+.005*noise(28,71)+.002*np.cos(tau*(Y+stave/13.))
    grain=spray(u,Y,noise(.65,42))
    strand=spray(u,Y,noise(.3,13))
    seam=(1.-smooth(np.minimum(X*13%1,1.-X*13%1)*28.))
    pulse=(.5+.5*np.sin(tau*(u*95+.2*np.sin(tau*Y))))**6
    a=.79+(shift-.5)*.096+.038*grain+.017*strand-.044*pulse-.122*seam+.009*noise()
    save('cedar',rgb(a,1.008,1.,.972),.33*grain+.31*strand-.42*pulse-1.74*seam,.99-.17*seam,.332+.018*strand+.026*grain+.047*seam,0,[.879646,.56],.117)
def minerals():
    start(1024,5508)
    # Large mottling across 2.6 m, fine pinholes and sunken mineral grains.
    a,b,c,d=vnoise(4),noise(25),noise(7),noise(2)
    sand=noise(.55)
    chips=np.clip(sand-1.87,0.,1.)
    holes=np.clip(-noise(.8)-2.27,0.,1.)
    fault=np.exp(-np.abs(noise(22)+.17*c+.068*d+.042*sand)*22)
    vein=np.exp(-np.abs(.72*a+.52*b+.105*c+.035*d+.017*sand)*47)
    val=.78+.014*a+.015*b+.009*c+.009*d+.012*sand+.070*chips-.09*holes-.024*fault+.061*vein
    save('limestone',rgb(val,1.0,1+.004*c,1.-.009*a),.38*a+.32*b+.16*c+.12*d+.062*sand-.82*holes+.14*chips+.085*vein,
         .993-.12*holes,.307+.024*b+.021*c+.011*sand+.048*holes-.041*vein,0,[2.56,2.56],.144)
    start(1024,781)
    l=vnoise(4)
    f=noise(1.4)
    a=vnoise(3)+.33*noise(42)+.115*noise(9)+.024*f+.01*noise(.7)
    b=a+.15*np.sin(tau*(4*X-3*Y))+.069*noise(12)
    veins=.05*np.exp(-abs(a)*5)+.145*np.exp(-abs(a)*53)+.059*np.exp(-abs(b)*34)
    gold=np.exp(-abs(vnoise(3)+.28*a+.033*f)*77)
    dust=noise(.5)
    val=.814+.013*l+.009*f+.018*noise(16)+.008*dust-veins
    save('marble',rgb(val,1.02+.026*gold,1.-.068*gold,.982-.133*gold),.15*f-.9*veins+.064*dust,.996-.094*veins,.228+.016*l+.09*veins+.008*dust,0,[2.7,2.1],.092)
    start(512,789)
    p=noise(.66); cl=noise(5); pits=np.maximum(-p-1.67,0.)
    save('plaster',.79+.011*cl+.018*p-.035*pits,.26*cl+.42*p-.47*pits,.987-.083*pits,.79+.031*cl+.032*p,0,[.72,.72],.115)
def upholstery():
    start(512,6)
    # Irregular, flattened grain, minutely darker in the folds.
    tree=cKDTree(rng.random((8650,2)),boxsize=1.)
    xy=np.stack([(X+.0015*noise(4))%1.,(Y+.0014*noise(4))%1.],-1)
    gaps=tree.query(xy,k=2)[0].astype('f')
    creases=np.exp(-295.*(gaps[:,:,1]-gaps[:,:,0]))
    fog=noise(22);printgrain=noise(1.1); dust=noise()
    value=.782+.013*fog+.012*printgrain-.037*creases+.012*dust
    save('hide',rgb(value,1.,.994,.987),-.95*creases+.136*fog+.19*printgrain+.111*dust,.989-.057*creases,
       .47+.062*creases+.021*printgrain+.018*fog+.012*dust,0,[.215,.215],.182)
    start(512,994)
    x=X*68+.036*noise(7); y=Y*62+.03*noise(6)
    warp=.5+.5*np.cos(tau*x); weft=.5+.5*np.cos(tau*y)
    top=.5+.5*np.cos(tau*.5*x)*np.cos(tau*.5*y)
    thread=warp*top+weft*(1.-top)
    fuzz=noise()
    val=.745+.076*thread+.022*fuzz+.017*noise(6)
    save('linen',val,thread+.159*fuzz,.958+.04*thread,.839+.024*fuzz-.037*thread,0,[.128,.116],.37)
def metal():
    start(512,155)
    brushed=noise(19.,.31)+.33*noise(4,.21)
    dull=noise(15); scratch=np.clip(-noise(28.,.26)-2.15,0.,1.)
    a=.821+.023*brushed+.009*noise()-.071*scratch+.012*dull
    save('alloy',rgb(a,1.,.995,.986),.225*brushed-.74*scratch+.065*noise(),.997-.079*scratch,.289+.021*brushed+.019*dull+.08*scratch,.998-.075*scratch,[.235,.174],.118)
    start(256,8501)
    pits=np.clip(-noise(.42)-2.53,0.,1.)
    a=noise(.7)
    save('glaze',.8+.007*a-.066*pits,.17*noise(3)+.085*a-.39*pits,.996-.089*pits,.17+.009*a+.07*pits,0,[.18,.18],.095)
    start(256,505)
    ripple=noise(9,37)
    save('glass',.793+.002*ripple,.53*ripple+.015*noise(.7),1.,.079+.012*ripple+.005*noise(),0,[.85,.91],.054)
if __name__=='__main__':
    wood(); minerals(); upholstery(); metal()
    (out/'manifest.json').write_text(json.dumps(stats,indent=2))
