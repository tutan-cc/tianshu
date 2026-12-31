"""Build a vertex-lit, view-independent planar-reflection proxy from the actual shop.
Keep node origins so the reflected door, lockers, lights and TVs follow the game.
No edits are made to the game meshes. Output is one triangle list per moving group.
"""
from pathlib import Path
import struct,json
import numpy as np
root=Path(__file__).resolve().parents[2]
base=root/'songjian'
buf=(base/'Songjian.glb').read_bytes()
k=struct.unpack_from('<I',buf,12)[0]+20
g=json.loads(buf[20:k])
def load(i):
    a=g['accessors'][i];v=g['bufferViews'][a['bufferView']]
    width=int(a['type'][-1]) if a['type']!='SCALAR' else 1
    return np.frombuffer(buf,{5126:'<f',5125:'<u4',5123:'<u2'}[a['componentType']],a['count']*width,k+8+v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,width)
def reduce(pos,c,f,size):
    # Preserve sharp material boundaries, using a separate grid per material.
    cell=np.round(pos/size).astype('i8')
    key=cell[:,0]+(cell[:,1]<<18)+(cell[:,2]<<36)
    uniq,idx=np.unique(key,return_inverse=True)
    idx=idx.reshape(-1)
    count=np.bincount(idx)
    faces=idx[f]
    ok=np.all(faces!=np.roll(faces,1,axis=1),axis=1)
    faces=faces[ok]
    if not len(faces):return None
    _,keep=np.unique(np.sort(faces,axis=1),axis=0,return_index=True)
    faces=faces[keep]
    used,ind=np.unique(faces.ravel(),return_inverse=True)
    def avg(arr):return np.stack([(np.bincount(idx,t)/count)[used] for t in arr.T],1)
    return avg(pos),avg(c),ind.reshape(-1,3)
def build(name,node):
    po=[];co=[];fi=[];offset=0
    for q in g['meshes'][node['mesh']]['primitives']:
        mat=g['materials'][q['material']]['name']
        if mat in ('grout','tile','glass','reed','Digits','leaf','leaf2','branch','road','walk'):continue
        pos=load(q['attributes']['POSITION'])
        col=load(q['attributes']['COLOR_0']).copy()
        faces=load(q['indices']).reshape(-1,3)
        # Emissive surfaces are recovered as warm highlights when the mirror is filtered.
        if mat in ('Garden','Pines','Scroll'):col*=np.array([.58,.427,.289])
        if mat in ('LiRiver',):col[:]=[.45,.56,.64]
        if mat in ('lantern','hot','glow','bulb'):col[:]=[1.,.93,.687]
        if mat in ('water','tea'):col[:]=[.26,.16,.095]
        if mat=='logo':col[:]=[1.,.796,.39]
        if mat in ('white','wall','plaster','moss','green','deep','nut','walnut'):size=.153
        elif mat in ('brass','lantern','hot','bronze','frame','bulb','logo','steel','cup','pine'):size=.033
        else:size=.074
        if name.startswith('Locker'):size=.09
        r=reduce(pos,col,faces,size)
        if r is None:continue
        p,c,f=r
        po.append(p);co.append(c);fi.append(f+offset)
        offset+=len(p)
    if not po:return
    return np.concatenate(po).astype('<f4'),np.concatenate(co).astype('<f4'),np.concatenate(fi).astype('<u4')
def write():
    out=base/'pbr/light/planar.dat'
    out.parent.mkdir(parents=True,exist_ok=True)
    desc={}
    # File is read via FileAccess and uploaded to Godot as one ArrayMesh per group.
    with out.open('wb') as stream:
        for node in g['nodes']:
            key=node['name']
            if key in ['Street','Canopy','HandCup','GuestSlides']:continue
            data=build(key,node)
            if not data:continue
            p,c,f=data
            desc[key]=[stream.tell(),len(p),f.size]
            stream.write(p.tobytes())
            stream.write(np.c_[c,np.ones(len(c),'f')].astype('<f4').tobytes())
            stream.write(f.tobytes())
    out.with_suffix('.json').write_text(json.dumps(desc,indent=2))
    print("Reflections only",len(desc),"groups,",sum(n[2]//3 for n in desc.values()),"triangles",out.stat().st_size,"bytes")
if __name__=='__main__':write()
