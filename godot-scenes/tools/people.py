"""Songjian: parametric character meshes in metres, Y up, looking along +Z."""
from pathlib import Path
from collections import defaultdict
import math,json,struct
import numpy as np
from scipy.interpolate import PchipInterpolator as Pchip
D=Path(__file__).resolve().parent
out=D.parent/'songjian'
A=np.array
sin,cos,pi=np.sin,np.cos,np.pi
db=defaultdict(lambda:defaultdict(list))
def norm(p):return p/np.maximum(1e-12,np.linalg.norm(p,axis=-1,keepdims=True))
def arr(*v):return np.stack(np.broadcast_arrays(*v),-1)
def rgb(s):return A(list(bytes.fromhex(s)))/255. if isinstance(s,str) else A(s)
def setgroup(name):
 global grp
 grp=name
def put(p,rad,color,mode='plain',uv=None,shade=1.):
 p=A(p);rows,cols=p.shape[:2]
 n=norm(np.cross(np.gradient(p,axis=1),np.gradient(p,axis=0)))
 flip=1 if (rad*n).sum()>0 else -1
 n*=flip
 if np.max(np.abs(p[:,0]-p[:,-1]))<.00001:n[:,0]=n[:,-1]=norm(n[:,0]+n[:,-1])
 f=(np.arange(rows*cols).reshape(rows,cols)[:-1,:-1].reshape(-1,1)+[0,1,cols+1,0,cols+1,cols]).reshape(-1,3)[:,::flip]
 if uv is None:uv=p[...,[0,2]]+p[...,[1,1]]*[.12,1.14]
 c=np.ones_like(p)*rgb(color)*np.asarray(shade)[...,None]
 db[grp][mode].append((p.reshape(-1,3),n.reshape(-1,3),uv.reshape(-1,2),c.reshape(-1,3),f))
def polar(rows=19,cols=32):
 return np.meshgrid(np.linspace(-pi,pi,cols+1),np.linspace(0,1,rows))
def interp(knots,v):
 return np.moveaxis(Pchip(np.linspace(0,1,len(knots)),knots)(v),-1,0)
def sph(center,r,color,mode='plain',rot=0,seg=24):
 u,v=polar(seg//2+1,seg);v=pi*(v-.5)*.9997
 x=r[0]*cos(v)*sin(u);z=r[2]*cos(v)*cos(u)
 d=arr(x*cos(rot)+z*sin(rot),r[1]*sin(v),z*cos(rot)-x*sin(rot))
 put(d+center,d,color,mode)
def pipe(line,r,color,mode='plain',seg=10):
 line=np.asarray(line)
 d=norm(np.gradient(line,axis=0))
 b=np.eye(3)[np.argmin(abs(d).max(axis=0))]
 h=norm(np.cross(d,b));v=norm(np.cross(d,h))
 t=np.linspace(0,2*pi,seg+1)[None,:,None]
 a=(h[:,None,:]*sin(t)+v[:,None,:]*cos(t))*np.asarray(r).reshape(-1,1,1)
 put(line[:,None,:]+a,a,color,mode)
def column(knots,col,mode='plain',steps=32,seg=36):
 u,v=polar(steps,seg)
 x,y,z,rx,rz=interp(knots,v)
 d=arr(rx*sin(u),0,rz*cos(u));p=d+arr(x,y,z)
 put(p,d,col,mode)
def save():
 gl={'asset':{'version':'2.0','generator':'Songjian atelier'},'scene':0,'scenes':[{'nodes':[]}],'nodes':[],'meshes':[],'materials':[],'accessors':[],'bufferViews':[]}
 buf=bytearray()
 def attr(data,idx=False,pos=False):
  a=np.ascontiguousarray(data,dtype='<u4' if idx else '<f4')
  assert np.all(np.isfinite(a))
  it={'bufferView':len(gl['bufferViews']),'componentType':5125 if idx else 5126,'count':len(a),'type':'SCALAR' if idx else 'VEC'+str(a.shape[1])}
  if pos:it.update(min=a.min(0).tolist(),max=a.max(0).tolist())
  gl['bufferViews'].append(dict(buffer=0,byteOffset=len(buf),byteLength=a.nbytes,target=34963 if idx else 34962));buf.extend(a.tobytes());gl['accessors'].append(it);return len(gl['accessors'])-1
 modes=[]
 for i,(g,ms) in enumerate(db.items()):
  gl['nodes'].append({'name':g,'mesh':i});gl['scenes'][0]['nodes'].append(i)
  mesh={'name':g,'primitives':[]};gl['meshes'].append(mesh)
  for m,items in ms.items():
   if m not in modes:
    gl['materials'].append({'name':m,'pbrMetallicRoughness':{'baseColorFactor':[1.,1.,1.,1.],'metallicFactor':0.,'roughnessFactor':.78},'doubleSided':True});modes.append(m)
   off=np.cumsum([0]+[len(it[0]) for it in items])
   att={n:attr(np.vstack([it[j] for it in items]),pos=j==0) for j,n in enumerate(['POSITION','NORMAL','TEXCOORD_0','COLOR_0'])}
   mesh['primitives'].append({'attributes':att,'indices':attr(np.concatenate([it[-1]+k for it,k in zip(items,off)]).ravel(),True),'material':modes.index(m)})
 gl['buffers']=[{'byteLength':len(buf)}]
 t=json.dumps(gl,separators=(',',':')).encode();t+=b' '*((-len(t))%4)
 (out/'People.glb').write_bytes(struct.pack('<4sIII4s',b'glTF',2,len(t)+len(buf)+28,len(t),b'JSON')+t+struct.pack('<I4s',len(buf),b'BIN\0')+buf)
 print('Generated',list(db),len(buf))
for src in ('guest.py','welcome.py'):exec((D/src).read_text(encoding='utf8'))
save()
