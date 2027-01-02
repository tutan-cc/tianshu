extends Node3D
func V(x,y,z):return Vector3(x,y,z)
const blue="#17478c"
const dark="#262937"
const white="#f7f5f2"
var mats={}
var textures={}
var cam=Camera3D.new()
var hud=Control.new()
var sound=AudioStreamPlayer.new()
var font=SystemFont.new()
var zones=[]
var walls=[]
var chair=[]
var tv
var channel=0
var lights=true
var door=Node3D.new()
var opened=false
var seat=-1
var oldpos
var mode=""
var target=""
var chart=0
var page=0
var card=-1
var symbols=[]
var foil
var mask
var points=0
var result=""
var last=Vector2.ZERO
var drag=false
var progress=0
var arrival=0.
var notice=""
var ttl=0.
var hide_ui=false
var titles=["幸运星","海之梦","金橘季","福","年年有余","财富","大吉大利","好运来","幸运七"]
func tex(s):
 if s.begins_with("#"):s="#ffffff"
 if !textures.has(s):
  if s.begins_with("#"):
   var im=Image.create(2,2,false,Image.FORMAT_RGBA8)
   im.fill(Color.WHITE)
   textures[s]=ImageTexture.create_from_image(im)
  else:textures[s]=load("res://"+s+".png")
 return textures[s]
func mat(s,m=0):
 var k=s+str(m)
 if !mats.has(k):
  var a=ShaderMaterial.new()
  a.shader=preload("res://Store.gdshader")
  a.set_shader_parameter("tex",tex(s))
  a.set_shader_parameter("col",Color(s) if s.begins_with("#") else Color.WHITE)
  a.set_shader_parameter("mode",m)
  a.set_shader_parameter("timber_orm",preload("res://StudioWood.png"))
  a.set_shader_parameter("tile_orm",preload("res://StudioTile.png"))
  a.set_shader_parameter("stone_orm",preload("res://StudioStone.png"))
  a.set_shader_parameter("brushed",preload("res://metal.png"))
  a.set_shader_parameter("lighting",float(lights))
  mats[k]=a
 return mats[k]
var round_cache={}
func soft_edges(dim,r):
 var id=str(dim,r)
 if round_cache.has(id):return round_cache[id]
 var shape=BoxMesh.new()
 shape.size=dim
 shape.subdivide_width=5
 shape.subdivide_height=5
 shape.subdivide_depth=5
 var data=shape.get_mesh_arrays()
 var pts=data[Mesh.ARRAY_VERTEX]
 var normals=data[Mesh.ARRAY_NORMAL]
 var inner=dim*.5-Vector3.ONE*r
 for j in pts.size():
  var v=pts[j]
  for k in 3:
   var val=abs(v[k])/dim[k]
   if val<.45:
    v[k]=sign(v[k])*inner[k]*(1.0 if val>.28 else .48)
  var c=v.clamp(-inner,inner)
  normals[j]=(v-c).normalized()
  pts[j]=c+normals[j]*r
 data[Mesh.ARRAY_VERTEX]=pts
 data[Mesh.ARRAY_NORMAL]=normals
 var out=ArrayMesh.new()
 out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
 round_cache[id]=out
 return out
func box(p,d,s,m=0,parent=self,roundness=false):
 var a=MeshInstance3D.new()
 if roundness:
  var cyl=CylinderMesh.new()
  cyl.top_radius=d.x/2.
  cyl.bottom_radius=d.x/2.
  cyl.height=d.y
  a.mesh=cyl
 else:
  a.mesh=BoxMesh.new()
  a.mesh.size=d
  if d[d.min_axis_index()]>.034 and d[d.max_axis_index()]<1.3 and (m==2 or s==dark or s==white or s=="#6e645b"):
   a.mesh=soft_edges(d,minf(.019,d[d.min_axis_index()]*.38))
 a.material_override=mat(s,m)
 parent.add_child(a)
 a.position=p
 return a
func drum(x,y,z,w,h,c):
 return box(V(x,y,z),V(w,h,w),c,7 if c in ["#838792","#747780","#999999"] else 0,self,true)
func panel(x,y,z,w,h,s,angle=0,m=0):
 var a=box(V(x,y,z),V(w,h,.012),s,m)
 a.mesh=QuadMesh.new()
 a.mesh.size=Vector2(w,h)
 a.rotation_degrees.y=angle
 return a
func hit(p,d,key):
 zones.append([AABB(p-d/2,d),key])
func block(x,z,w,h):
 walls.append(Rect2(x-w/2-.21,z-h/2-.21,w+.42,h+.42))
var taskbar_preview=false
var studio=preload("res://StudioPlayer.gd").new()
var quality_tier=1
func adjust_quality():
 var win=get_window()
 var scale=minf(win.size.x/1280.,win.size.y/720.)
 var target=[720.,900.,1080.][quality_tier]
 var factor=clampf(target/(720.*maxf(scale,1.)),.4,1.)
 win.scaling_3d_scale=factor
func _ready():
 get_window().size_changed.connect(adjust_quality)
 adjust_quality()
 studio.start(self,1)
 taskbar_preview=OS.get_cmdline_user_args().has("--taskbar")
 if taskbar_preview:
  get_window().mode=Window.MODE_MINIMIZED
  Engine.max_fps=5
 font.font_names=["Microsoft YaHei","SimHei","Arial"]
 add_child(cam)
 cam.fov=62
 cam.near=.025
 cam.position=V(.08,1.56,3.03)
 cam.rotation.x=-.075
 add_child(sound)
 sound.stream=preload("res://rub.wav")
 var blur=ColorRect.new()
 blur.name="FocusLayer"
 blur.size=Vector2(1280,720)
 blur.mouse_filter=Control.MOUSE_FILTER_IGNORE
 blur.material=ShaderMaterial.new()
 blur.material.shader=preload("res://Focus.gdshader")
 add_child(blur)
 blur.hide()
 var finish=ColorRect.new()
 finish.size=Vector2(1280,720)
 finish.mouse_filter=Control.MOUSE_FILTER_IGNORE
 finish.material=ShaderMaterial.new()
 finish.material.shader=preload("res://Lens.gdshader")
 add_child(finish)
 move_child(finish,blur.get_index())
 add_child(hud)
 hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 hud.mouse_filter=Control.MOUSE_FILTER_IGNORE
 hud.draw.connect(paint)
 hud.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
 prepare_cards()
 build()
 batch_fixtures(self)
 shots(0)
 clerk_pose()
 if "--model" in OS.get_cmdline_user_args() and not OS.has_feature("template"):
  var scene=PackedScene.new()
  for node in find_children("*","Node3D",true,false):
   if node!=cam:node.owner=self
  var clone=Node3D.new()
  clone.name="StarShop"
  for node in get_children():
   if node is Node3D and node!=cam:
    var item=node.duplicate()
    clone.add_child(item,true)
    item.owner=clone
    for subnode in item.find_children("*","",true,false):subnode.owner=clone
  scene.pack(clone)
  print("model capture ",ResourceSaver.save(scene,"res://Interior.tscn"))
  clone.free()
 if "--test" in OS.get_cmdline_user_args():test.call_deferred()
func build():
 box(V(0,-.05,.65),V(5.2,.1,8.5),"tile",1)
 box(V(0,3,0),V(5.2,.12,7.2),"paint",2)
 box(V(0,1.48,-3.56),V(5.2,3,.12),"wood",2)
 for side in [-1,1]:
  box(V(side*2.56,1.48,0),V(.12,3,7),"paint",2)
  box(V(side*2.49,.52,0),V(.03,1.04,7),"wood",2)
  box(V(side*2.47,1,0),V(.03,.06,7),blue)
  box(V(side*2.47,.05,0),V(.03,.1,7),"#79746f")
  for z in [-2.3,0,2.3]:
   box(V(side*1.2,2.918,z),V(.67,.05,.66),"#999999")
   box(V(side*1.2,2.886,z),V(.62,.024,.61),"#ffffff",4)
 for i in range(-4,5):
  box(V(i*.6,2.936,0),V(.006,.008,7),"#bcbab5")
  box(V(0,2.936,i*.6),V(5,.008,.006),"#bcbab5")
 rear()
 table()
 front()
 box(V(-.24,.48,-2.31),V(4.12,.96,.66),"wood",2)
 box(V(-.24,.51,-1.968),V(4.12,.067,.02),blue)
 box(V(-.24,.063,-1.967),V(4.12,.124,.02),"#666262")
 box(V(-.24,.97,-2.31),V(4.16,.055,.7),"#e7e4df")
 block(-.245,-2.31,4.11,.706)
 block(-1.98,-2.8,.54,.354)
 hit(V(.85,.76,-2.31),V(2.08,1.52,.71),"talk")
 hit(V(.23,1.57,-2.92),V(.62,.46,.29),"talk")
 box(V(.91,1.32,-2.26),V(.55,.32,.075),dark)
 box(V(.91,1.1,-2.26),V(.07,.2,.07),dark)
 box(V(.91,1.01,-2.26),V(.27,.04,.19),dark)
 box(V(1.43,1.1,-2.27),V(.22,.21,.24),"#44464d")
 box(V(1.43,1.215,-2.26),V(.17,.04,.12),white)
 drum(.107,1.07,-2.078,.053,.16,"#bb3022")
 var knob=drum(.107,1.143,-2.078,.061,.063,"#b62524")
 knob.mesh=SphereMesh.new()
 knob.scale=V(.067,.036,.067)
 var person=panel(.23,1.25,-2.95,.61,1.02,"people")
 var atlas=AtlasTexture.new()
 atlas.atlas=tex("people")
 atlas.region=Rect2(0,0,530,887)
 var geo=SurfaceTool.new()
 geo.begin(Mesh.PRIMITIVE_TRIANGLES)
 for y in 24:
  for x in 20:
   for off in [Vector2.ZERO,Vector2.DOWN,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.RIGHT]:
    var uv=(Vector2(x,y)+off)/Vector2(20.,24.)
    var side=absf(uv.x-.5)
    var depth=.071*(1.-smoothstep(.08,.53,side))+.047*exp(-pow(side*6.,2.)-pow((uv.y-.179)*9.,2.))
    geo.set_uv(uv)
    geo.add_vertex(V(.61*(uv.x-.5),1.02*(.5-uv.y),depth-.045))
 geo.index()
 geo.generate_normals()
 person.mesh=geo.commit()
 var sm=StandardMaterial3D.new()
 sm.billboard_mode=BaseMaterial3D.BILLBOARD_DISABLED
 sm.cull_mode=BaseMaterial3D.CULL_DISABLED
 sm.albedo_texture=atlas.atlas
 sm.uv1_scale=V(.298,1,1)
 sm.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 sm.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
 person.material_override=sm
 person.name="Clerk"
 person.hide()
 display_case()
 hit(V(-1.24,.495,-2.31),V(1.97,.99,.70),"pick")
 box(V(2.445,2.28,-.155),V(.105,.84,1.46),dark)
 tv=panel(2.38,2.28,-.155,1.411,.79,"tv0",-90,3)
 hit(V(2.37,2.28,-.155),V(.1,.87,1.51),"tv")
 box(V(2.39,1.13,-.155),V(.19,1.26,1.84),"#e5e6ea")
 patch(panel(2.277,1.635,-.155,1.8,.217,"01",-90),"01",Vector4(1295,258,1528,204),Vector4(1295,282,1528,230))
 for row in range(3):
  for i in range(9):
   var z=.65-i*.201
   box(V(2.28,.69+row*.331,z),V(.052,.299,.019+.162),"#d3cfc2")
   var face=panel(2.249,.69+row*.331,z,.181,.298,"prints",-90)
   print_art(face,(i*5+row*2+int(i/4))%6)
   face.rotate_object_local(Vector3.BACK,.019*sin(i+row))
  pane(panel(2.215,.655+row*.331,-.155,1.815,.229,white,-90))
  box(V(2.238,.548+row*.331,-.155),V(.067,.029,1.81),"#9398a4")
 hit(V(2.28,1.12,-.155),V(.15,1.29,1.84),"pick")
 block(2.39,-.155,.26,1.84)
 box(V(2.21,.495,1.679),V(.4,.99,.42),white)
 box(V(1.999,.758,1.679),V(.022,.26,.33),"#aeb7c6")
 drum(2.21,1.205,1.679,.35,.44,"#649ad3")
 patch(panel(2.21,.488,1.894,.393,.962,"01",180),"01",Vector4(1518,528,1634,532),Vector4(1518,806,1633,844))

 for i in range(4):drum(2.21,1.03+i*.11,1.679,.363,.019,"#518aca")
 for i in range(2):drum(1.953,.79,1.609+i*.14,.047,.12,[blue,"#cd4037"][i])
 block(2.21,1.679,.41,.42)
func patch(obj,img,u,v):
 var key=str(img,u,v)
 if !mats.has(key):
  var a=mat(img,8).duplicate()
  a.set_shader_parameter("top",u/1672.0)
  a.set_shader_parameter("bottom",v/1672.0)
  mats[key]=a
 obj.material_override=mats[key]
 return obj
func pane(obj):
 obj.material_override=ShaderMaterial.new()
 obj.material_override.shader=preload("res://Glass.gdshader")
 return obj
func rod(a,b,w,c=steel):
 var bar=box((a+b)*.5,V(w,a.distance_to(b),w),c,7 if c==steel else 0,self,true)
 bar.rotation=Vector3.UP.signed_angle_to((b-a).normalized(),Vector3.FORWARD)*Vector3.FORWARD if abs(a.z-b.z)<.0001 else Quaternion(Vector3.UP,(b-a).normalized()).get_euler()
 return bar
const steel="#a8a7a5"
func rear():
 box(V(0,1.46,-3.478),V(5.,2.92,.03),"wood",2)
 patch(panel(-.385,2.163,-3.45,2.668,.938,"01"),"01",Vector4(422,161,781,189),Vector4(422,301,781,304))
 box(V(-.52,1.599,-3.441),V(3.96,.175,.026),blue)
 box(V(1.959,1.08,-3.414),V(.89,2.16,.08),"#6b503b")
 patch(panel(1.959,1.051,-3.365,.795,2.1,"01"),"01",Vector4(984,259,1050,231),Vector4(984,598,1050,618))
 for i in range(2):
  var y=2.14-.32*i
  box(V(1.166,y,-3.395),V(.478,.29,.069),"#5f4534")
  patch(panel(1.166,y,-3.354,.448,.262,"04"),"04",Vector4(1464,285,1542,281),Vector4(1464,318,1542,314))
 box(V(1.49,2.641,-3.286),V(1.23,.376,.34),"#d1c9bf")
 patch(panel(1.49,2.641,-3.11,1.239,.388,"01"),"01",Vector4(787,155,903,165),Vector4(787,201,903,210))
 for i in range(2):
  patch(panel(2.445,1.74,-1.83-.47*i,.38,.655,"01",-90),"01",Vector4(1127,253,1215,205),Vector4(1127,389,1215,393))
 box(V(.858,.962,-2.531),V(.494,.044,.202),dark)
 patch(panel(.91,1.319,-2.301,.529,.293,"03",180),"03",Vector4(1,568,286,564),Vector4(1,807,291,789))
 for j in range(4):
  for k in range(13):
   box(V(.644+k*.035,1.013,-2.61+j*.031),V(.031,.018,.025),"#333236")
 box(V(.855,1,-2.56),V(.498,.011,.14),dark)
 rod(V(.91,1.06,-2.31),V(.61,1.012,-2.505),.01,dark)
 rod(V(1.43,1.04,-2.38),V(1.14,1.005,-2.54),.009,dark)
 drum(.26,1.065,-2.526,.09,.136,"#25211f")
 for j in range(6):rod(V(.26,1.053,-2.52),V(.26+.05*sin(j*2),1.23+.017*cos(j),-2.52+.04*cos(j)),.011,[blue,dark,"#95231c"][j%3])
 for i in range(3):
  var z=-1.18+i*1.23
  box(V(-2.456,1.88,z),V(.057,1.22,1.218),steel,7)
  panel(-2.423,1.88,z,1.19,1.188,"chart"+str(i),90)
  pane(panel(-2.419,1.88,z,1.19,1.188,white,90))
  hit(V(-2.41,1.88,z),V(.08,1.23,1.21),"chart"+str(i))
 box(V(-2.233,.888,-.038),V(.501,.05,3.702),"wood",2)
 block(-2.23,-.038,.5,3.7)
 for i in range(3):
  var z=-1.243+i*1.132
  var x=-1.685 if i!=2 else -1.574
  chair.append(z)
  drum(x,.595,z,.381,.068,"#173773")
  drum(x,.55,z,.374,.027,steel).material_override=mat(steel,7)
  var pad=drum(x,.617,z,.377,.032,"#204789")
  pad.mesh.top_radius=.175
  pad.material_override=mat("#183c7d",9)
  for j in [-1,1]:
   for k in [-1,1]:
    rod(V(x+j*.146,.022,z+k*.146),V(x+j*.105,.548,z+k*.105),.026)
    drum(x+j*.146,.017,z+k*.146,.034,.034,"#251f19")
  var ring=MeshInstance3D.new()
  ring.mesh=TorusMesh.new()
  ring.mesh.outer_radius=.188
  ring.mesh.inner_radius=.169
  ring.material_override=mat(steel,7)
  add_child(ring)
  ring.position=V(x,.194,z)
  hit(V(x,.34,z),V(.432,.68,.43),"sit"+str(i))
  block(x,z,.355,.35)
  drum(-2.28,.93,z-.184,.081,.032,dark)
  rod(V(-2.28,.93,z-.184),V(-2.286,1.108,z-.176),.012,dark)
  for j in range(8):
   var p=V(-2.286,1.108,z-.176)
   rod(p+V(.006*j,.054*sin(j*.43)-.017*j,.024*j),p+V(.006*(j+1),.054*sin((j+1)*.43)-.017*(j+1),.024*(j+1)),.003,dark)
  var slip=panel(-2.29,1.022,z+.205,.17,.217,"slip",90)
  slip.rotate_object_local(Vector3.RIGHT,-.245)
  pane(panel(-2.251,1.01,z+.205,.189,.19,white,90)).rotate_object_local(Vector3.RIGHT,-.245)
func table():
 box(V(-1.886,.755,2.262),V(1.153,.048,.704),"wood",2)
 block(-1.886,2.262,1.153,.704)
 for i in [-1,1]:
  for j in [-1,1]:
   box(V(-1.886+.505*i,.367,2.262+.283*j),V(.042,.736,.042),"#302929")
  box(V(-1.886,.691,2.262+.283*i),V(1.06,.081,.039),"#352e29")
 var slip=panel(-1.611,.781,2.083,.146,.208,"slip")
 slip.rotation=V(-PI/2,.215,0)
 rod(V(-1.526,.789,2.154),V(-1.448,.789,2.037),.014,dark)
 rod(V(-1.448,.789,2.037),V(-1.438,.789,2.024),.009)
 for j in range(2):
  var x=-1.697+.53*j
  var z=2.89-.77*j
  var d=V(j,0,1-j)
  var r=V(1-j,0,j)
  box(V(x,.45,z),V(.422,.049,.426),"wood",2)
  box(V(x,.49,z),V(.398,.048,.399),"#6e645b")
  for k in [-1,1]:
   for l in [-1,1]:
    rod(V(x,.01,z)+r*k*.186+d*l*.196,V(x,.431,z)+r*k*.157+d*l*.158,.041,"#bd9269")
   rod(V(x,.44,z)+r*k*.174+d*.171,V(x,.87,z)+r*k*.174+d*.245,.042,"#bd9269")
  var back=box(V(x,.818,z)+d*.232,V(.426,.216,.043),"wood",2)
  back.rotation=V(.117,PI*.5*j,0)
  hit(V(x,.445,z),V(.455,.91,.452),"sit"+str(j+3))
  block(x,z,.418,.413)
 for q in [V(-1.937,.778,2.055),V(2.227,.579,1.366),V(-1.98,1.4,-2.77)]:
  var pot=panel(q.x,q.y+.143,q.z,.389,.389,"plant")
  pot.material_override=mat("plant",6)
 box(V(-1.98,.716,-2.8),V(.54,1.432,.354),"wood",2)
 box(V(2.227,.55,1.366),V(.35,.034,.344),white)
 for j in [-1,1]:
  for k in [-1,1]:rod(V(2.227+.15*j,0,1.366+.15*k),V(2.227+.15*j,.546,1.366+.15*k),.019,white)
 drum(1.934,.17,1.266,.244,.336,"#302c2a")
 drum(1.934,.339,1.266,.228,.007,"#181612")
 block(2.101,1.325,.599,.342)
func front():
 for side in [-1,1]:
  var x=side*1.58
  pane(panel(x,1.452,3.47,1.821,2.86,white,180))
  for j in [.67,2.453]:
   box(V(side*j,1.46,3.47),V(.057,2.92,.078),"#44413f")
  block(x,3.52,1.84,.1)
  box(V(x,.041,3.47),V(1.82,.082,.073),dark)
 box(V(0,2.877,3.47),V(5,.141,.096),"#4a4743")
 box(V(0,2.291,3.47),V(1.36,.048,.091),dark)
 pane(panel(0,2.566,3.47,1.336,.503,white,180))
 box(V(0,.006,2.895),V(1.73,.012,.811),"#55514e")
 add_child(door)
 for i in [-1,1]:
  box(V(i*.632,1.135,0),V(.051,2.27,.066),dark,0,door)
  box(V(0,1.135+i*1.107,0),V(1.263,.054,.066),dark,0,door)
 var glass=pane(panel(0,1.13,0,1.214,2.211,white,180))
 glass.reparent(door)
 box(V(-.51,1.09,-.099),V(.036,.573,.038),steel,7,door)
 for j in [-1,1]:box(V(-.51,1.09+j*.26,-.05),V(.029,.028,.1),steel,7,door)
 door.position.z=3.362
 hit(V(0,1.15,3.36),V(1.32,2.3,.13),"door")
 box(V(-2.396,1.254,3.015),V(.079,.162,.151),white)
 box(V(-2.348,1.254,3.015),V(.021,.114,.101),"#aaa8a5")
 hit(V(-2.343,1.26,3.015),V(.24,.42,.395),"light")
 box(V(0,-.068,7.405),V(43,.121,7.81),"tile",1)
 for i in range(-2,3):
  panel(1.25+i*16.,1.992,10.97,16.01,6.4,"street",180,3)
 for j in [-1,1]:
  panel(j*5.32,2.71,6.96,8.,6.8,"street",-90*j,3)
 box(V(0,6.07,7.),V(32,.044,10),"#eaf2ff",3)
func shots(id):
 stand()
 cam.fov=[60.,63.,50.,60.,56.][id]
 cam.position=[V(.05,1.53,3.015),V(-1.712,1.219,3.061),V(.402,1.436,-1.648),V(.031,1.664,-3.166),V(.343,1.405,2.972)][id]
 cam.look_at([V(-.1,1.273,-2.23),V(.763,.816,-1.98),V(-.519,1.167,-2.308),V(0,1.151,2.94),V(-1.02,1.216,-1.31)][id])
 if id==1:
  seat=3
  oldpos=V(-.665,1.56,2.661)

func print_art(a,t):
 var l=1672.*t/6.+1.
 var r=l+276.
 patch(a,"prints",Vector4(l,2,r,2),Vector4(l,939,r,939))
func display_case():
 for i in range(6):
  box(V(-2.28+i*.686,.51,-1.976),V(.003,.86,.005),"#6d5a49")
 box(V(-1.235,1.014,-2.34),V(1.986,.035,.566),"#575860")
 box(V(-1.235,1.23,-2.49),V(1.982,.47,.029),"#76716a")
 for side in [-1,1]:
  var x=-1.235+side*.996
  var cap=MeshInstance3D.new()
  var st=SurfaceTool.new()
  st.begin(Mesh.PRIMITIVE_TRIANGLES)
  for yz in [Vector2(1.,-2.5),Vector2(1.489,-2.5),Vector2(1.489,-2.359),Vector2(1.,-2.5),Vector2(1.489,-2.359),Vector2(1.,-2.118)]:
   st.set_normal(V(side,0,0))
   st.add_vertex(V(x,yz.x,yz.y))
  cap.mesh=st.commit()
  cap.material_override=mat("#8e8a83",2)
  add_child(cap)
  for z in [-2.43,-2.26]:
   var bolt=drum(x+.003*side,1.122,z,.018,.008,steel)
   bolt.rotation.z=PI*.5

 var pivot=Node3D.new()
 add_child(pivot)
 pivot.position=V(-1.235,1.208,-2.306)
 pivot.rotation.x=-.455
 box(V(0,0,0),V(1.99,.598,.048),"#4f5155",0,pivot)
 for row in range(2):
  for i in range(10):
   var x=-.873+i*.194
   var y=-.137+row*.279
   box(V(x,y,.038),V(.18,.259,.026),"#d2c7ac",0,pivot)
   var a=box(V(x,y,.052),V(.16,.253,.002),"prints",0,pivot)
   a.mesh=QuadMesh.new()
   a.mesh.size=Vector2(.18,.259)
   a.rotation.z=.028*sin(i*42+row)
   var t=[4,0,5,3,2,4,0,1,3,2,2,5,1,4,3,0,5,1,4,0][i+10*row]
   print_art(a,t)
   box(V(x+.092,y,.055),V(.002,.264,.014),"#bdbeba",7,pivot)
   box(V(x,y-.118,.063),V(.184,.006,.01),"#e6e7e7",7,pivot)
 for k in [-1,0,1]:box(V(0,k*.284,.062),V(1.98,.013,.023),steel,7,pivot)
 for k in [-1,1]:box(V(.983*k,0,.04),V(.024,.59,.085),steel,7,pivot)
 var glass=box(V(0,0,.083),V(1.948,.56,.004),white,0,pivot)
 glass.mesh=QuadMesh.new()
 glass.mesh.size=Vector2(1.948,.56)
 glass.material_override=ShaderMaterial.new()
 glass.material_override.shader=preload("res://Glass.gdshader")
 batch_fixtures(pivot)
 box(V(1.315,1.007,-2.064),V(.303,.019,.129),"#878684")
 panel(1.315,1.15,-2.034,.214,.293,"notice").rotation.x=-.13
 box(V(1.315,1.15,-2.041),V(.216,.292,.009),"#dfdcd5").rotation.x=-.13
 box(V(.107,1.013,-2.078),V(.106,.022,.09),dark)
 drum(.107,1.05,-2.078,.079,.064,"#961621")
 for i in range(15):
  box(V(.91+(i-7)*.021,1.405,-2.218),V(.007,.056,.006),"#111118")
 box(V(.91,1.32,-2.218),V(.119,.039,.004),"#63646a")
 box(V(1.43,1.142,-2.14),V(.157,.016,.017),dark)
 box(V(1.43,1.112,-2.119),V(.137,.081,.003),white).rotation.x=-.44
 drum(1.68,1.11,-2.27,.092,.225,"#75848f")
 drum(1.68,1.231,-2.27,.099,.023,"#303846")
 for i in range(4):
  var slip=panel(.33,1.001+i*.001,-2.182,.147,.188,"slip")
  slip.rotation=V(-PI/2,.12*i,0)
func V2(a,b):return Vector2(a,b)
func focus():
 var best=3.85
 var key=""
 # Test the sloped display face in rack space, then allow closer obstacles.
 var local_origin=(cam.position-V(-1.235,1.208,-2.306)).rotated(Vector3.RIGHT,.455)
 var ray=(-cam.basis.z).rotated(Vector3.RIGHT,.455)
 if ray.z<-.0001:
  var distance=(.054-local_origin.z)/ray.z
  var at=local_origin+distance*ray
  if distance>0. and distance<best and abs(at.x)<.995 and abs(at.y)<.299:
   best=distance
   key="pick"
 for z in zones:
  if key=="pick" and z[1]=="talk":continue
  var bounds=z[0]
  if z[1]=="door" and opened:
   bounds.position.x+=door.position.x if cam.position.z<3.45 else 0.
   bounds.position.z+=.0
  var point=bounds.intersects_ray(cam.position,-cam.basis.z)
  if point!=null and point.distance_to(cam.position)<best:
   best=point.distance_to(cam.position)
   key=z[1]
 return key
func valid(p):
 if abs(p.x)>2.26 or p.z>4.4 or p.z< -3.186:return false
 if p.z>3.075 and (abs(p.x)>.41 or (p.z<3.7 and (door.position.x<1.22 or !opened))):return false
 for w in walls:
  if w.has_point(Vector2(p.x,p.z)):return false
 return true
func batch_fixtures(parent):
 var sets={}
 for n in parent.get_children():
  if not n is MeshInstance3D or n==tv or n==get_node_or_null("Clerk"):continue
  var m=n.material_override
  if not m is ShaderMaterial or m.shader!=preload("res://Store.gdshader"):continue
  if m.get_shader_parameter("mode")==6 or n.mesh.get_surface_count()!=1:continue
  var zone=0 if parent!=self else floori((n.position.z+3.6)/2.4)
  var key=str(m.get_instance_id(),"/",n.mesh.get_class(),"/",zone)
  if !sets.has(key):sets[key]=[]
  sets[key].append(n)
 for group in sets.values():
  if group.size()<3:continue
  var st=SurfaceTool.new()
  for n in group:st.append_from(n.mesh,0,n.transform)
  var joined=MeshInstance3D.new()
  joined.mesh=st.commit()
  joined.material_override=group[0].material_override
  parent.add_child(joined)
  for n in group:n.free()
var cached_hud=[]
func clerk_pose():
 var n=$Clerk
 var d=cam.position-n.position
 var angle=atan2(d.x,d.z)
 var fade=smoothstep(.40,.90,d.z)*(1.-smoothstep(1.,1.38,absf(angle)))
 n.visible=fade>.001
 if !n.visible:return
 n.rotation.y=clampf(angle,-.33,.33)
 var color=Color.WHITE if lights else Color(.32,.36,.48)
 color.a=fade
 n.material_override.albedo_color=color
var redraws=0
func _process(dt):
 if taskbar_preview:
  var rate=60 if get_window().has_focus() and get_window().mode!=Window.MODE_MINIMIZED else 5
  if rate!=Engine.max_fps:Engine.max_fps=rate
 ttl-=dt
 arrival=max(0.,arrival-dt*3.4)
 door.position.x=move_toward(door.position.x,1.36 if opened else 0.,dt*2.2)
 if mode=="" and seat<0 and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
  var dir=Vector3(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),0,int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W))).normalized().rotated(Vector3.UP,cam.rotation.y)*min(dt,.05)*2.
  for v in [V(dir.x,0,0),V(0,0,dir.z)]:
   if valid(cam.position+v):cam.position+=v
 target=focus()
 clerk_pose()
 if pending_upload:
  mask.update(foil)
  pending_upload=false
 var state=[mode,hide_ui,target,seat,card,points,lights,opened,ttl>0,notice,Input.mouse_mode,chart,page]
 if mode in ["scratch","pick"]:
  state.append_array([progress,result,arrival,hud.get_local_mouse_position(),chips.size(),drag])
 if cached_hud!=state:
  redraws+=1
  cached_hud=state
  hud.queue_redraw()
func msg(s):
 notice=s
 ttl=2.1
func menu(s):
 mode=s
 clerk_pose()
 $FocusLayer.visible=s in ["pick","scratch"]
 drag=false
 Input.mouse_mode=Input.MOUSE_MODE_CAPTURED if s=="" and pointer_active and get_window().has_focus() else Input.MOUSE_MODE_VISIBLE
 if s=="scratch":arrival=1.
func stand():
 if seat>=0:
  seat=-1
  cam.position=oldpos
  cam.rotation.x=-.1
  cam.fov=61.
func act(key):
 if key in ["light","door","tv"]:studio.touch()
 if key.begins_with("chart"):
  chart=int(key.right(1))
  menu("chart")
 elif key.begins_with("sit"):
  if seat>=0:stand()
  else:
   seat=int(key.right(1))
   oldpos=cam.position
   if seat<3:
    cam.position=V(-1.685 if seat!=2 else -1.574,1.312,chair[seat])
    cam.rotation=V(-.16,PI/2,0)
   elif seat==3:
    cam.position=V(-1.712,1.219,3.061)
    cam.look_at(V(.763,.816,-1.98))
   else:
    cam.position=V(-1.167,1.174,2.12)
    cam.look_at(V(-2.3,.912,2.33))
 elif key=="tv":
  channel=(channel+1)%3
  tv.material_override=mat("tv"+str(channel),3)
  msg(["绿茵现场","城市天气","体育资讯"][channel])
 elif key=="light":
  lights=!lights
  for a in mats.values():a.set_shader_parameter("lighting",float(lights))
  $Clerk.material_override.albedo_color=Color.WHITE if lights else Color(.32,.36,.48)
 elif key=="door":
  if opened and abs(cam.position.z-3.385)<.30:msg("请离开门轨，再关门")
  else:opened=!opened
 elif key=="pick":menu("scratch" if card>=0 else "pick")
 elif key=="talk":
  page=0
  menu("talk")
 elif seat>=0:stand()
var prizes=[]
var serial=""
var chips=[]
var silver_stock=[]
var remaining=[]
var pending_upload=false
var span_l=PackedInt32Array()
var span_r=PackedInt32Array()
func prepare_cards():
 span_l.resize(343)
 span_r.resize(343)
 for i in range(3):
  var stock=tex("silver"+str(i)).get_image()
  stock.clear_mipmaps()
  stock.convert(Image.FORMAT_RGBA8)
  silver_stock.append(stock)
  tex("card"+str(i))
 tex("header")
func draw_ticket(id,x,y,w,h,preview):
 var dest=Rect2(x,y,w,h)
 if preview and id>=3:
  hud.draw_texture_rect_region(tex("prints"),dest,Rect2(362*(id-3),0,362,724))
  return
 var base=id if id<3 else [0,1,0,2,0,1][id-3]
 photo("card"+str(base),x,y,w,h)
 var area=Rect2(x,y+h*48./1280.,w,h*264./1280.)
 if id<3:
  hud.draw_texture_rect_region(tex("header"),area,Rect2(0,id*418,1254,418))
 else:
  # Keep the painting upright with two matching foil-printed end panels.
  var side=.295*w
  var shade=["#841212","#113468","#93370b","#15502e","#921828","#4e1650"][id-3]
  var gold=Color("#ebcd84")
  hud.draw_rect(area,Color(shade))
  for j in range(2):
   var origin=area.position+Vector2(j*(w-side),0)
   hud.draw_rect(Rect2(origin+Vector2(5,5),Vector2(side-10,area.size.y-10)),gold,false,1.)
   hud.draw_rect(Rect2(origin+Vector2(8,8),Vector2(side-16,area.size.y-16)),gold,false,.55)
   var cx=origin.x+side*.5
   line("星 光 站" if j==0 else "模 拟 票",cx,origin.y+48,15,"#efda9e")
   line("★" if j==0 else "%02d"%(id+1),cx,origin.y+82,22,"#ffe7af")
   line("S T A R" if j==0 else "D E M O",cx,origin.y+105,11,"#eed499")
  hud.draw_texture_rect_region(tex("prints"),Rect2(area.position+Vector2(side,0),Vector2(w-2.*side,area.size.y)),Rect2((id-3)*362,0,362,375))
 if preview:photo("silver"+str(id),x+.05*w,y+h*414./1280.,w*.90,h*686./1280.)
func take(i):
 card=i
 serial="DEMO  %02d   •   %06d   -   %03d"%[card+1,randi_range(100000,999999),randi_range(1,150)]
 result=""
 progress=0
 symbols=[]
 prizes=[]
 chips=[]
 var bag=range(1,37)
 bag.shuffle()
 symbols=[bag[0],bag[1]]
 bag.shuffle()
 for j in range(12):
  symbols.append(bag[j])
  prizes.append([5,10,20,50,100].pick_random())
 foil=silver_stock[i%3].duplicate()
 if mask==null:mask=ImageTexture.create_from_image(foil)
 else:mask.update(foil)
 pending_upload=false
 # The three original masks contain only full-width bands and clear gutters.
 remaining.clear()
 for y in range(343):
  remaining.append([Vector2i(0,360)] if foil.get_pixel(0,y).a>.5 else [])
 menu("scratch")
func rub(p):
 if result!="" or arrival>0:return
 var end=p-Vector2(460,247)
 var start=last if drag else end
 last=end
 drag=true
 var y0=maxi(0,floori(minf(start.y,end.y))-23)
 var y1=mini(343,ceili(maxf(start.y,end.y))+24)
 if y0>=y1 or minf(start.x,end.x)>387 or maxf(start.x,end.x)< -27:return
 span_l.fill(360)
 span_r.fill(0)
 var count=ceili(start.distance_to(end)*.1)
 var old=progress
 for i in range(count+1):
  var v=start.lerp(end,float(i)/maxi(1,count))
  for y in range(maxi(0,int(v.y)-23),mini(343,int(v.y)+24)):
   var dy=y-v.y
   var w=int(sqrt(maxf(0,576-dy*dy)))+randi_range(-2,2)
   span_l[y]=mini(span_l[y],int(v.x)-w)
   span_r[y]=maxi(span_r[y],int(v.x)+w)
 for y in range(y0,y1):
  var row=remaining[y]
  if row.is_empty():continue
  for k in range(row.size()-1,-1,-1):
   var a=row[k].x
   var b=row[k].y
   var l=maxi(span_l[y],a)
   var r=mini(span_r[y],b)
   if l>=r:continue
   foil.fill_rect(Rect2i(l,y,r-l,1),Color.TRANSPARENT)
   progress+=r-l
   if randf()*165<r-l:chips.append(Vector2(randf_range(l-3,r+3),y+randf_range(2,12)))
   row.remove_at(k)
   if a<l:row.append(Vector2i(a,l))
   if r<b:row.append(Vector2i(r,b))
 if progress>old:
  pending_upload=true
  if !sound.playing:sound.play()
 if progress>92500:
  foil.fill(Color.TRANSPARENT)
  var amount=0
  for j in range(12):
   if symbols[j+2] in [symbols[0],symbols[1]]:amount+=prizes[j]
  points+=amount
  result="获得 %d 积分"%amount if amount>0 else "本张未中奖"
func close_menu():
 if mode=="scratch" and result!="":card=-1
 menu("")
func click(p):
 if mode=="scratch":
  if p.y<65 and p.x>1050:close_menu()
  else:rub(p)
 elif mode=="pick":
  for i in range(9):
   if Rect2(118+(i%5)*215+int(i/5)*105,97+int(i/5)*274,175,253).has_point(p):
    take((i+3)%9)
    return
  close_menu()
 elif mode=="talk":
  if page==0 and p.y>566 and p.y<635:
   if p.x<510:page=1
   elif p.x<790:page=2
   else:close_menu()
  elif page>0:page=0
  else:close_menu()
 else:close_menu()
func _input(e):
 if e is InputEventKey and e.pressed and !e.echo and e.keycode==KEY_F8:
  quality_tier=(quality_tier+1)%3
  adjust_quality()
  get_window().title=ProjectSettings.get_setting("application/config/name")+"   /   "+str([720,900,1080][quality_tier])+"p"
  return
 if e is InputEventKey and e.pressed and !e.echo:
  if mode=="" and e.keycode>=KEY_0 and e.keycode<=KEY_4:
   shots(e.keycode-KEY_0)
   return
  if e.keycode==KEY_F11:DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)
  if e.keycode==KEY_ESCAPE:
   if mode!="":close_menu()
   elif seat>=0:stand()
   else:release_pointer()
  elif mode=="":
   match e.keycode:
    KEY_E:act(target)
    KEY_SPACE:stand()
    KEY_B:
     if card>=0:menu("scratch")
    KEY_H:hide_ui=!hide_ui
    KEY_L:act("light")
 if e is InputEventMouseMotion:
  if mode=="" and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
   cam.rotation.y-=e.relative.x*.0023
   cam.rotation.x=clamp(cam.rotation.x-e.relative.y*.0023,-1.38,1.35)
  elif mode=="scratch" and e.button_mask&MOUSE_BUTTON_MASK_LEFT:rub(e.position)
 if e is InputEventMouseButton:
  if !e.pressed:
   drag=false
   return
  if e.button_index==MOUSE_BUTTON_RIGHT and mode!="":close_menu()
  if e.button_index==MOUSE_BUTTON_LEFT:
   if mode!="":click(e.position)
   elif Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:capture_pointer()
   else:act(focus())
func rect(x,y,w,h,c="#0b1c35ed"):
 hud.draw_rect(Rect2(x,y,w,h),Color(c))
func line(s,x,y,n=19,c="#ffffff"):
 var width=font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,n).x
 hud.draw_string(font,Vector2(x-width/2,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,n,Color(c))
func photo(s,x,y,w,h):
 hud.draw_texture_rect(tex(s),Rect2(x,y,w,h),false)
func paint():
 if mode=="":
  if hide_ui:return
  hud.draw_circle(Vector2(640,360),4,Color("#19223999"))
  hud.draw_circle(Vector2(640,360),2.4,Color.WHITE)
  var tip={"light":"关闭灯光" if lights else "打开灯光","door":"关门" if opened else "开门","pick":"拿出彩票" if card>=0 else "挑选即开票","tv":"切换频道","talk":"与店员交谈"}.get(target,"")
  if target.begins_with("chart"):tip="查看走势图"
  if target.begins_with("sit"):tip="坐下" if seat<0 else "起身"
  if tip!="":
   rect(526,396,228,42)
   line("左键   /   E     "+tip,640,424,17)
  rect(18,18,213,42)
  line("星光站     /     积分   "+str(points),124,46,17)
  var note="WASD  走动     左键  互动     1–4  机位     0  入口     L  灯光     H  隐藏提示"
  if seat>=0:note="空格或点击空处起身"
  if card>=0:note+="       B  取出彩票"
  if Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:note="点击画面继续"
  if ttl>0:note=notice
  rect(316,656,648,42)
  line(note,640,684,16)
  return
 rect(0,0,1280,720,"#04112688" if mode!="scratch" else "#04112633")
 if mode=="chart":
  photo("chart"+str(chart),240,18,800,640)
  line("模拟数据     ·     点击返回",640,694)
 elif mode=="pick":
  rect(68,22,1144,676)
  line("选一张即开票",640,71,28)
  for i in range(9):
   var id=(i+3)%9
   var x=118+(i%5)*215+int(i/5)*105
   var y=97+int(i/5)*274
   if Rect2(x,y,175,253).has_point(hud.get_local_mouse_position()):rect(x+15,y-5,145,233,"#ffcf72")
   draw_ticket(id,x+20,y,135,223,true)
   line(titles[id],x+87,y+249,18)
  line("号码相同即得下方积分，多个奖项可累加   ·   仅供游戏体验",640,667,16,"#bbd2eb")
 elif mode=="talk":
  rect(196,436,888,220)
  line("店员   /   小周",327,482,22,"#ffd487")
  line(["欢迎光临！想了解点什么？","右边票架和玻璃柜都能选票。按住左键刮开，对中任一中奖号码就得积分。","左边有座位和走势图。收起票后，坐下按 B 就能接着刮。"][page],640,536,21)
  if page==0:
   for i in range(3):
    rect(237+i*275,566,254,66,"#265692")
    line(["怎么玩？","哪里可以坐？","谢谢，再见"][i],364+i*275,607)
  else:line("点击继续",640,609)
 elif mode=="scratch":
  var p=hud.get_local_mouse_position() if not "--test" in OS.get_cmdline_user_args() else Vector2(685,408)
  hud.draw_set_transform(Vector2(0,700*arrival*arrival))
  hud.draw_texture_rect_region(tex("people"),Rect2(265,309,232,456),Rect2(534,146,280,741))
  for k in range(7):rect(442-k,45-k,401+2*k,642+2*k,"#0000000e")
  draw_ticket(card,440,40,400,640,false)
  line(serial,544,669,13,"#23232e")
  for j in range(2):
   line("%02d"%symbols[j],550+180*j,289,32,"#252334")
  for j in range(12):
   var x=505+j%4*90
   var y=338+int(j/4)*84
   var match_num=result!="" and symbols[j+2] in [symbols[0],symbols[1]]
   if match_num:hud.draw_arc(Vector2(x,y+42),39,0,TAU,64,Color("#bd2328"),2,true)
   line("%02d"%symbols[j+2],x,y+36,28,"#242130")
   line("%d 积分"%prizes[j],x,y+62,16,"#37313b")
  hud.draw_texture(mask,Vector2(460,247))
  for k in range(chips.size()):
   var pos=chips[k]+Vector2(460,247)
   hud.draw_line(pos,pos+Vector2(1+k%3,k%4-2),Color("#57596199") if k%2==0 else Color("#c7c7c7aa"),1.25)
  var pts=PackedVector2Array([Vector2(398,305),Vector2(480,305),Vector2(480,361),Vector2(461,413),Vector2(439,443),Vector2(398,443)])
  var uv=PackedVector2Array()
  for v in pts:uv.append((Vector2(534,146)+(v-Vector2(265,309))*Vector2(280,741)/Vector2(232,456))/Vector2(1774,887))
  hud.draw_colored_polygon(pts,Color.WHITE,uv,tex("people"))
  hud.draw_set_transform(Vector2.ZERO)
  rect(20,20,345,86)
  line(result if result!="" else "按住左键来回刮开涂层",192,56,22,"#ffdb87")
  line("对中号码得分   /   积分 %d"%points,192,88,16)
  rect(1060,15,201,50)
  line("收好   /   Esc" if result=="" else "完成   /   Esc",1160,47)
  if result=="" and Rect2(440,210,400,435).has_point(p):
   hud.draw_texture_rect_region(tex("people"),Rect2(p.x-12,p.y-55,430,560),Rect2(1200,111,574,776))
func snap(label):
 await RenderingServer.frame_post_draw
 get_viewport().get_texture().get_image().save_png(screenshot_folder()+"/"+label+".png")
func test():
 hide_ui=true
 await get_tree().process_frame
 await snap("v3view")
 for i in range(1,5):
  shots(i)
  await snap("v3angle"+str(i))
 shots(0)
 var route_ok=true
 for i in range(121):
  var t=i/120.
  for pt in [V(0,1.55,3.015-4.545*t),V(2.143*t,1.55,-1.53),V(2.143,1.55,-1.53-1.553*t),V(2.143*(1.-t),1.55,-3.083)]:
   if !valid(pt):route_ok=false;print("blocked ",pt)
 print("aisle route ",route_ok)
 print("side aisle ",valid(V(2.098,1.55,-2.37))," behind ",valid(V(0,1.55,-3.045)))
 for a in zones:
  if a[1].begins_with("sit"):cam.position=V(-.61,1.56,a[0].get_center().z)
  elif a[1] in ["door","light"]:cam.position=V(0,1.56,1.9)
  else:cam.position=V(0,1.56,0)
  cam.look_at(a[0].get_center())
  print(a[1]," ray ",focus())
  act(focus())
  if seat>=0:stand()
  if mode=="talk":
   click(Vector2(340,592))
   print("answer ",page)
  if mode!="":menu("")
 act("light")
 await get_tree().create_timer(.75).timeout
 print("walk outside ",valid(V(0,1.56,3.43)))
 cam.position=V(0,1.56,4.02)
 cam.look_at(V(0,1,3.36))
 print("outside ",focus())
 act(focus())
 await get_tree().create_timer(.76).timeout
 print("closed blocks ",!valid(V(0,1.56,3.43)))
 act(focus())
 await get_tree().create_timer(.76).timeout
 print("reopen ",valid(V(0,1.56,3.43)))
 print("channel ",channel," opened ",opened," lights ",lights)
 cam.position=V(-.78,1.53,-.78)
 cam.look_at(V(-.59,1.28,-2.4))
 await snap("v3counter")
 act("pick")
 await snap("v3pick")
 click(Vector2(251,202))
 arrival=0
 rub(Vector2(449,290))
 rub(Vector2(680,301))
 rub(Vector2(473,336))
 rub(Vector2(637,327))
 rub(Vector2(500,382))
 rub(Vector2(645,393))
 await snap("v3card")
 var before=progress
 close_menu()
 act("sit2")
 menu("scratch")
 arrival=0
 print("resume ",before==progress and card==3 and seat==2)
 for y in range(252,601,23):
  rub(Vector2(441,y))
  rub(Vector2(846,y))
 print("scratched ",progress," ",result)
 await snap("v3result")
 var saved=points
 rub(Vector2(600,421))
 close_menu()
 stand()
 print("score locked ",saved==points and card==-1 and seat==-1)
 for kind in [1,2,0,4,5,6,7,8]:
  take(kind)
  arrival=0
  symbols=[1,2,1,2,3,4,5,6,7,8,9,10,11,12]
  if kind!=1:symbols[0]=19;symbols[1]=20
  var expected=points+(prizes[0]+prizes[1] if kind==1 else 0)
  for y in range(252,601,23):
   rub(Vector2(447,y))
   rub(Vector2(842,y))
  print("ticket test ",kind," ",points==expected and result!="")
  close_menu()
 sound.stop()
 await get_tree().create_timer(.32).timeout
 get_tree().quit()
func _notification(what):
 if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
  release_pointer()

var pointer_active=false
func capture_pointer():
 if get_window().has_focus() and not OS.get_cmdline_user_args().has("--no-capture"):
  pointer_active=true
  Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
func release_pointer():
 pointer_active=false
 Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func screenshot_folder() -> String:
 var folder = ProjectSettings.globalize_path("user://screenshots")
 var err = DirAccess.make_dir_recursive_absolute(folder)
 if err != OK:
  push_error("Failed to create screenshot directory: " + folder)
 return folder
