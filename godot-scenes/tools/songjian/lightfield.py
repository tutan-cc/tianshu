"""Build reflection radiance from six Godot cube faces per location, before color grading.
Direction convention +Z in the middle of the longitude map. Mips preserve the seam.
"""
from pathlib import Path
import numpy as np
from scipy.ndimage import map_coordinates, gaussian_filter
from PIL import Image
root=Path(__file__).resolve().parents[2]
out=root/'songjian/pbr/light'
cache=root/'build/songjian-probes'
out.mkdir(parents=True,exist_ok=True)
def unit(v):return np.array(v,dtype='f')
def latlong(height):
    w=height*2
    y,x=np.mgrid[:height,:w].astype('f')
    phi=((x+.5)/w-.5)*np.float32(np.pi*2); theta=(.5-(y+.5)/height)*np.float32(np.pi)
    return np.stack([np.sin(phi)*np.cos(theta),np.sin(theta),np.cos(phi)*np.cos(theta)],axis=-1)
def cube(name,dirs):
    dim=len(dirs)
    dirs=dirs.reshape(-1,3)
    a=np.zeros_like(dirs)
    side=np.argmax(np.abs(dirs),axis=1)
    for i,d in enumerate([[1,0,0],[-1,0,0],[0,1,0],[0,-1,0],[0,0,1],[0,0,-1]]):
        direction=unit(d)
        up=unit([0,0,-1] if i==2 else [0,0,1] if i==3 else [0,1,0])
        right=np.cross(direction,up)
        ix=(side==i//2)&(dirs[:,i//2]*d[i//2]>0)
        r=dirs[ix]
        st=(r@np.stack([-up,right],1))/(r@direction)[:,None]
        rgb=np.fromfile(cache/(name+str(i)+'.rgb'),np.uint8).reshape(384,384,3)
        coords=((st.T+1)*192-.5)
        for j in range(3): a[ix,j]=map_coordinates(rgb[:,:,j],coords,mode="nearest",order=1)/255.
    return a.reshape(dim,2*dim,3)
def bake(name):
    a=cube(name,latlong(512))
    # Recover the direct radiance of visible practicals from their warm, clipped cores.
    white=np.clip((a[:,:,0]-.90)*10,0,1)*np.clip((a[:,:,1]-.62)*5,0,1)
    radiance=(np.maximum(0.,a)**2.2)*(1+white[:,:,None]**2*7.)
    radiance=gaussian_filter(radiance,(1.15,1.15,0),mode=('nearest','wrap','nearest'))
    # sqrt radiance / sqrt(8), stored as non-colour data. Hardware supports linear mip filtering.
    b=np.sqrt(np.clip(radiance*(1./8.),0,1))
    Image.fromarray(np.round(b*255).astype('uint8')).save(out/(name+'.png'),compress_level=4)
    print('env',name,a.shape,'peak radiance',float(np.max(radiance)))
if __name__=='__main__':
    for name in 'desk tea hall room tub front locker'.split():bake(name)
