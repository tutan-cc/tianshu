import bpy as b
from pathlib import Path
from math import *

if not b.app.background:
 raise RuntimeError('Run this generator with blender --background in a separate process')
out=Path(__file__).resolve().parents[1]/'build'
out.mkdir(exist_ok=True)
s=b.context.scene
b.ops.wm.read_factory_settings(use_empty=True)
s=b.context.scene;s.unit_settings.system='METRIC'
def mat(n,c):
 m=b.data.materials.new(n)
 m.diffuse_color=(*c,1)
 return m
duvet=mat('棉被',(.87,.84,.72));mist=mat('柔白',(.85,.842,.80));grey=mat('灰色卫衣',(.26,.26,.28));rib=mat('遮光布',(.185,.18,.19));metal=mat('不锈钢',(.58,.60,.63))
def surf(n,m,nx,ny,fn,wrap=False,thick=0):
 vs=[];fs=[]
 k=nx+int(not wrap)
 for j in range(ny+1):
  for i in range(k):vs.append(fn(i/nx,j/ny))
 for j in range(ny):
  for i in range(nx):
   a=j*k+i;z=j*k+(i+1)%k;fs.append((a,z,z+k,a+k))
 me=b.data.meshes.new(n);me.from_pydata(vs,[],fs);me.materials.append(m)
 o=b.data.objects.new(n,me);s.collection.objects.link(o)
 if n=='Heather jersey':
  uv=me.uv_layers.new()
  for loop in me.loops:
   i=loop.vertex_index
   uv.data[loop.index].uv=(.5+sin(tau*(i%k/nx-.75))*.89, .931*(i//k)/ny if i%k>nx/2 else 0.)
 for p in me.polygons:p.use_smooth=True
 if thick:
  mod=o.modifiers.new('Fabric thickness','SOLIDIFY');mod.thickness=thick;mod.offset=-1
  be=o.modifiers.new('Bound edge','BEVEL');be.width=thick*.42;be.segments=3;be.angle_limit=.74
 return o
def seam(n,m,points,r=.002):
 cu=b.data.curves.new(n,'CURVE');cu.dimensions='3D';cu.bevel_depth=r;cu.bevel_resolution=1;cu.use_fill_caps=True
 sp=cu.splines.new('POLY');sp.points.add(len(points)-1)
 for p,pos in zip(sp.points,points):p.co=(*pos,1)
 cu.materials.append(m);o=b.data.objects.new(n,cu);s.collection.objects.link(o)
def smooth(a):
 a=max(0,min(1,a));return a*a*(3-2*a)
def peak(t,w):return exp(-(t/w)**2)
# A mattress has a straight bearing edge. The foot folds over it and never scallops along the side.
def cover(u,v):
 t=max(0,(.128-u)/.128)
 drape=smooth(t)
 run=max(0,(u-.128)/.872)
 x=1.396+1.754*run-.151*sin(t*pi*.51)+.026*sin(v*6+1)*run**5
 y=4.298+1.516*v+.017*sin(6*u+1.6)+.009*sin(u*12-1.1)+.020*sin(v*7)*t
 corner=peak(v-.043,.105)
 drop=.216+.034*cos(5*v+.9)+.026*corner+.015*peak(v-.66,.19)
 z=.576+.006*sin(5*v+3*u)+.012*peak(v-.62,.27)-drop*(1-cos(t*pi*.5))
 z+=.104*smooth((run-.81)/.19)+.014*sin(10*v)*run**6
 z-=.011*smooth(1-v/.062)+.009*smooth((v-.952)/.048)
 z+=.009*peak(v-.37+.26*u,.026)*peak(u-.41,.35)+.012*peak(v-.78-.11*u,.047)*peak(u-.6,.29)
 z+=.004*sin(24*u+9*v)*sin(17*v-11*u)+.002*sin(45*v+14*u)
 for f,l,w in [(.07,.2,.042),(.272,.3,.026),(.61,.14,.045),(.86,.2,.029)]:
  fold=peak(v-f-.06*u,w)*.023*peak(u,l)
  x-=fold*drape;z+=fold*(1-drape)
 z-=(.0055*abs(cos(pi*(run*4.3+v*3.52+.075*sin(v*6))))**32+.0055*abs(cos(pi*(run*4.2-v*3.5+.06*sin(u*9))))**32)*(1-t)
 z-=.020*peak(u-.97,.027)+.016*peak(u-.45,.21)*peak(v-.43,.22)
 return x,y,z
surf('Cotton coverlet',duvet,136,114,cover,False,.043)
for i in [0,1]:
 seam('Piping',duvet,[cover(j/147,i) for j in range(148)],.0038)
 seam('Foot binding',duvet,[cover(i,j/129) for j in range(130)],.0038)
for k in [0,1]:
 def pillow(u,v):
  a=tau*u;t=pi*v;h=max(.001,sin(t))**.38
  return (3.184+.246*cos(t),4.682+.777*k+.366*(1 if cos(a)>0 else -1)*abs(cos(a))**.51*h,.651+.122*sin(a)*h+.047*cos(t)+.009*sin(7*a+2*t)*h)
 surf('Pillow '+str(k),duvet,56,36,pillow,True)
# Brushed wire hangers, in contact with the original hooks
for x,w in [(1.763,.206),(2.368,.146)]:
 seam('Hanger',metal,[(x,5.894,2.535),(x-w,5.894,2.444),(x-w+.004,5.894,2.432),(x+w-.004,5.894,2.432),(x+w,5.894,2.444),(x,5.894,2.535)],.003)
def torso(u,v):
 a=tau*u
 width=.213-.022*peak(v-.41,.29)-.017*smooth((v-.90)/.10)
 g=1.0-.48*v
 x=1.763+width*cos(a)-.019*v+.009*sin(5*v+1)
 y=5.89+(.062-.019*v)*sin(a)+(.017*sin(7*a+.9*v)+.011*sin(13*a-v*2.3)+.006*cos(4*a+v*3.3))*g
 z=2.508-.71*v-.044*abs(cos(a))**2*exp(-v*19)+.026*cos(a+.47)*v**3+.008*sin(4*a+3*v)
 return x,y,z
surf('Heather jersey',grey,68,53,lambda u,v:torso(u,.931*v),True,.0025)
def hem(u,v):
 x,y,z=torso(u,.93+.072*v);return (x+.0005*cos(tau*u),y+.0005*sin(tau*u),z)
surf('Knitted waistband',rib,68,8,hem,True,.003)
for side in [-1,1]:
 def sleeve(u,v):
  a=tau*u
  radius=.078-.029*v+.003*sin(41*v-2*a)*peak(v-.81,.21)+.004*sin(24*v+a*2)*sin(v*pi)+.005*peak(v-.9,.04)
  x=1.763+side*(.165+.087*(1-exp(-5*v))-.033*v**2)+radius*cos(a)+.029*v*side-.017*v
  y=5.88+.021*sin(6*v+side)-.051*v+radius*.76*sin(a)+.005*sin(5*a+8*v)+.005*sin(28*v-a*3.6)*v
  z=2.448-.786*v+.031*v*side-.042*side*cos(a)*exp(-18*v)+.009*sin(a*2+v*17)*v
  return x,y,z
 surf('Tapered sleeve',grey,36,53,lambda u,v:sleeve(u,.949*v),True,.0025)
 def cuff(u,v):
  x,y,z=sleeve(u,.947);return x+(.001-.005*v)*cos(tau*u),y+(.001-.005*v)*sin(tau*u),z-.075*v
 surf('Wrist rib',rib,36,6,cuff,True,.005)
def hood(u,v):
 a=tau*u
 return (1.763+.121*cos(a)*(.78+.26*sin(v*3))-.023*v,5.796+.053*sin(a)+.016*sin(v*10+2*a)+.046*(1-v)**4,2.507-.213*v+.077*cos(a)**2*v+.011*cos(5*a+v))
surf('Folded hood',grey,60,32,hood,True,.005)
seam('Hood piping',rib,[hood(j/90,1) for j in range(91)],.004)
for i in [0,1]:
 def towel(u,v):
  x=2.244+.239*u+.011*sin(v*3.2+u*3)+.008*v
  y=5.894+(-1 if not i else 1)*(.014+.007*v)+(.008*sin(11*u+v*2)+.005*sin(18*u-3*v))*(.3+.7*v)
  z=2.438-(.686-.064*i)*v+(.012*sin(u*5+.8)+.023*(u-.4))*v
  return x,y,z
 surf('Cotton towel',mist,42,40,towel,False,.004)
 for vv in [.94,.95,.99]:seam('Woven band',mist,[towel(j/48,vv) for j in range(49)],.002)
surf('Fold over wire',mist,42,12,lambda u,v:(2.244+.239*u+.011*sin(u*3),5.894+.014*cos(pi*v)+.002*sin(11*u),2.437+.014*sin(pi*v)),False,.002)
b.ops.object.select_all(action='SELECT')
b.ops.object.convert(target='MESH')
for m in (mist,duvet,metal,grey,rib):
 objs=[o for o in s.objects if o.active_material==m]
 b.ops.object.select_all(action='DESELECT')
 for ob in objs:ob.select_set(True)
 b.context.view_layer.objects.active=objs[0];b.ops.object.join();objs[0].name='Tailored'+m.name
b.ops.wm.save_as_mainfile(filepath=str(out/'Textiles.blend'))
b.ops.export_scene.gltf(filepath=str(out/'SoftGoods.glb'),export_format='GLB',export_apply=True,export_animations=False)
