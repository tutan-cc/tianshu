extends Node3D
var avatar=preload("res://shenzhen_city/uboxing/first_person.gd").new()
var cam=Camera3D.new()
var mirror=Camera3D.new()
var vp=SubViewport.new()
var p=Vector2.ZERO
var yaw=0.
var tilt=0.
var mats=[]
var walls=[]
var blocks=[]
var doors=[]
var items=[]
var focus={}
var sitting={}
var back=[]
var dark=false
var ui=Control.new()
var plan=preload("res://NOVA-plan.png")
var chart=false
var hud=true
var popup=""
var timer=0.
var board
var dot
var score=0
var coffee
var positions=[[4.84,.55,-33,-9],[8.25,4.36,-32,-8],[11.2,6.32,90,-6],[14.69,7.38,14,-6],[16.05,9.38,55,-9],[7.83,5.5,-54,-19],[5.04,4.06,-17,-12]]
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
 Engine.max_fps=90
 for c in [cam,mirror]:
  c.keep_aspect=Camera3D.KEEP_WIDTH
  c.fov=84
  c.near=.035
  c.far=35
 add_child(cam)
 add_child(avatar)
 vp.size=Vector2i(512,288)
 vp.render_target_update_mode=SubViewport.UPDATE_ONCE
 add_child(vp)
 vp.add_child(mirror)
 mirror.cull_mask=1
 for sh in [preload("res://world.gdshader"),preload("res://floor.gdshader")]:
  var m=ShaderMaterial.new()
  m.shader=sh
  m.set_shader_parameter("desk",preload("res://04.png"))
  m.set_shader_parameter("menu",preload("res://02.png"))
  m.set_shader_parameter("probes",preload("res://irradiance.png"))
  m.set_shader_parameter("grainmap",preload("res://grain.png"))
  mats.append(m)
 mats[0].set_shader_parameter("metal_map",preload("res://metal.png"))
 mats[1].set_shader_parameter("refl",vp.get_texture())
 var f=FileAccess.open("res://world.rgi",FileAccess.READ)
 for i in f.get_32():
  var tag=f.get_32()
  var count=f.get_32()
  var a=[]
  a.resize(Mesh.ARRAY_MAX)
  a[Mesh.ARRAY_VERTEX]=f.get_buffer(count*12).to_vector3_array()
  a[Mesh.ARRAY_NORMAL]=f.get_buffer(count*12).to_vector3_array()
  a[Mesh.ARRAY_TEX_UV]=f.get_buffer(count*8).to_vector2_array()
  a[Mesh.ARRAY_TEX_UV2]=f.get_buffer(count*8).to_vector2_array()
  var obj=MeshInstance3D.new()
  obj.mesh=ArrayMesh.new()
  obj.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
  obj.material_override=mats[tag]
  obj.layers=tag+1
  add_child(obj)
 layout()
 board=cube(self,Vector3.ZERO,Vector3(.596,.33,.002),"101d30")
 board.material_override=ShaderMaterial.new()
 board.material_override.shader=preload("res://range.gdshader")
 for i in 2:
  var tag=Label3D.new()
  tag.text="NOVA    /    AIM LAB" if i==0 else "TRAINING     01"
  tag.font_size=42
  tag.outline_size=0
  tag.pixel_size=.00047
  tag.modulate=Color("dbe7ff" if i==0 else "8cddf6")
  tag.position=Vector3(-.182 if i==0 else .202,.145,.0018)
  board.add_child(tag)
 board.hide()
 dot=cube(board,Vector3.ZERO,Vector3.ONE,"ffbb22")
 dot.mesh=SphereMesh.new()
 dot.mesh.radius=.022
 dot.mesh.height=.044
 dot.scale.z=.08
 jump(0)
 var layer=CanvasLayer.new()
 add_child(layer)
 var lens=ColorRect.new()
 lens.mouse_filter=Control.MOUSE_FILTER_IGNORE
 lens.material=ShaderMaterial.new()
 lens.material.shader=preload("res://halation.gdshader")
 layer.add_child(lens)
 lens.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 layer.add_child(ui)
 ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 ui.mouse_filter=Control.MOUSE_FILTER_IGNORE
 ui.draw.connect(paint)
func cube(parent,pos,sz,color):
 var b=MeshInstance3D.new()
 b.mesh=BoxMesh.new()
 b.mesh.size=sz
 b.position=pos
 var m=StandardMaterial3D.new()
 m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 m.albedo_color=Color(color)
 if m.albedo_color.a<1:m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 b.material_override=m
 parent.add_child(b)
 return b
func block(x,y,w,h,solid=false):
 var b=Rect2(x-w/2.,y-h/2.,w,h)
 blocks.append(b.grow(.208))
 if solid:walls.append(b)
func target(kind,title,x,y,h,angle=0):
 var t={"kind":kind,"title":title,"point":Vector2(x,y),"h":h,"angle":angle}
 items.append(t)
 return t
func layout():
 block(.3,2,.66,4)
 block(.2,8,.45,8)
 block(2.5,1.84,.87,3.29,true)
 target("drink","水吧  /  领取咖啡",2.97,1.61,1.23)
 target("drink","饮料柜  /  领取咖啡",2.87,3.12,1.34)
 coffee=cube(self,Vector3(2.79,1.22,-1.95),Vector3(.105,.145,.105),"e4aa38")
 coffee.mesh=CylinderMesh.new()
 coffee.mesh.top_radius=.054
 coffee.mesh.bottom_radius=.04
 coffee.mesh.height=.145
 var lid=cube(coffee,Vector3(0,.078,0),Vector3.ONE,"28252a")
 lid.mesh=CylinderMesh.new()
 lid.mesh.top_radius=.056
 lid.mesh.bottom_radius=.058
 lid.mesh.height=.017
 coffee.hide()
 block(8.8,.55,2.17,.86)
 block(10.24,2.35,.84,2.16)
 block(8.8,1.98,1.42,.72)
 target("rest","等候区  /  坐下",8.8,.57,.72,0)
 target("rest","等候区  /  坐下",10.2,2.35,.72,-90)
 for j in 2:
  var y=6.38+4.09*j
  block(4.42,y,4.87,1.36,true)
  for k in 2:
   for i in 5:
    var x=2.54+.94*i
    var yy=y+(-1.11 if k==0 else 1.11)
    block(x,yy,.62,.67)
    target("seat",("B" if j==0 else "A")+"%02d  /  入座"%(i+1+k*5),x,yy,1.11,k*180)
 for room in [[5069,0,0],[5071,0,2],[5072,1,2],[5073,1,1],[5074,1,0]]:
  var z=room[1]*2-1
  var x=10.8+room[1]*4.8
  var y=room[2]*4.2
  var dx=14.7+z*.9
  for v in [0,4.2]:block(x+1.5,y+v,3,.11,true)
  block(x+1.5+z*1.5,y+2.1,.14,4.2,true)
  block(dx,y+.215,.17,.43,true)
  block(dx,y+2.782,.17,2.836,true)
  block(x+1.5,y+3.69,2.16,.82)
  target("rest","包间沙发  /  坐下",x+1.5,y+3.64,.78,180)
  block(x+1.5+z*1.08,y+1.67,.79,2.13,true)
  for i in 2:
   var yy=y+1.14+i*1.06
   block(x+1.5+z*.21,yy,.66,.63)
   target("seat",str(room[0])+" · "+str(i+1)+"  /  入座",x+1.5+z*.21,yy,1.05,z*90)
  var pivot=Node3D.new()
  add_child(pivot)
  pivot.position=Vector3(dx,0,-y-.43)
  var door=target("door",str(room[0]),dx,y+.91,1.43)
  door.node=pivot
  door.z=z
  door.open=room[0]==5072
  door.t=1. if door.open else 0.
  doors.append(door)
  cube(pivot,Vector3(0,1.16,-.46),Vector3(.022,2.29,.92),"101b2bad")
  for off in [.018,.902]:cube(pivot,Vector3(0,1.16,-off),Vector3(.064,2.31,.036),"18191c")
  for h in [.048,2.27]:cube(pivot,Vector3(0,h,-.46),Vector3(.063,.082,.92),"1b1b1d")
  cube(pivot,Vector3(0,1.04,-.46),Vector3(.03,.145,.89),"a5a29c")
  for side in [-1,1]:
   cube(pivot,Vector3(.09*side,1.12,-.806),Vector3(.039,1.03,.035),"131419")
   for h in [.69,1.54]:cube(pivot,Vector3(.05*side,h,-.806),Vector3(.09,.023,.025),"65666b")
   for row in 2:
    var l=Label3D.new()
    l.text=door.title if row==0 else "N O V A"
    l.font_size=80
    l.pixel_size=.0027 if row==0 else .00078
    l.outline_size=0
    l.modulate=Color("ffda71" if row==0 else "272929")
    l.position=Vector3(side*.026,1.69 if row==0 else 1.04,-.46)
    l.rotation.y=side*PI/2
    l.double_sided=false
    pivot.add_child(l)
func jump(id):
 var a=positions[id]
 sitting={}
 board.hide()
 chart=false
 p=Vector2(a[0],a[1])
 yaw=deg_to_rad(a[2])
 tilt=deg_to_rad(a[3])
func free_at(q):
 if q.x<.3 or q.y<.3 or q.x>18.3 or q.y>12.3:return false
 for r in blocks:
  if r.has_point(q):return false
 for d in doors:
  var start=d.point-Vector2(0,.48)
  if d.t>0 and d.t<1 and q.distance_to(start)<1.15 and (q.x-start.x)*d.z>-.22 and q.y>start.y-.22:return false
  if q.distance_to(Geometry2D.get_closest_point_to_segment(q,start,start+Vector2(0,.92).rotated(-d.z*d.t*PI/2)))<.225:return false
 return true
func select_item():
 focus={}
 var best=.78
 var look=-cam.global_basis.z
 for t in items:
  var off=t.point-p
  if off.length()>2.48:continue
  var a=look.dot(Vector3(off.x,t.h-cam.position.y,-off.y).normalized())-.047*off.length()
  if a<=best:continue
  var ok=true
  for r in walls:
   if crosses(r,t.point):ok=false;break
  if t.kind!="door":
   for d in doors:
    if !d.open and crosses(Rect2(d.point-Vector2(.06,.5),Vector2(.12,1)),t.point):ok=false
  if ok:best=a;focus=t
func act():
 if chart:chart=false;return
 if sitting:
  board.hide()
  p=back[0];yaw=back[1];tilt=back[2];sitting={}
  return
 if !focus:return
 match focus.kind:
  "door":
   var a=focus.point-Vector2(0,.48)
   if (p.x-a.x)*focus.z>-.22 and p.y>a.y-.22 and p.distance_to(a)<1.14:
    notice("请后退一步，留出开门空间")
    return
   avatar.reach(Vector3(focus.point.x,1.22,-focus.point.y-.31))
   focus.open=!focus.open
  "drink":
   avatar.reach(coffee.position)
   coffee.visible=!coffee.visible
   notice("咖啡已备好，再按 E 取走" if coffee.visible else "已取走咖啡")
  _:
   back=[p,yaw,tilt]
   sitting=focus
   p=focus.point
   yaw=deg_to_rad(focus.angle)
   tilt=-.16
   if sitting.kind=="seat":
    score=0
    board.material_override.set_shader_parameter("hits",0.)
    var dist=.910 if p.x>10.8 else .860
    board.position=Vector3(p.x+sin(yaw)*dist,1.04,-p.y-cos(yaw)*dist)
    board.rotation.y=-yaw
    board.show()
    next_dot()
func next_dot():
 dot.position=Vector3(randf_range(-.204,.25),randf_range(-.115,.097),.004)
func fire():
 avatar.click=.18
 var v=dot.global_position-cam.global_position
 var ray=-cam.global_basis.z
 if v.dot(ray)>0 and v.cross(ray).length()<.023:
  score+=1
  board.material_override.set_shader_parameter("hits",float(score))
  next_dot()
  if score==10:
   board.hide()
   notice("挑战完成  /  10 次命中     E 起身")
func notice(s):
 popup=s
 timer=2.2
var mirror_cache=[]
var reflected_frames=0
func can_walk():
 return !chart and !sitting and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED and get_window().has_focus()
func reflect_changes():
 var snapshot=[cam.global_transform,cam.fov,dark,coffee.visible,board.visible,score,board.transform,dot.position,avatar.walking,avatar.touch,avatar.click]
 for leaf in doors:snapshot.append(leaf.t)
 if snapshot==mirror_cache:return
 mirror_cache=snapshot
 mirror.fov=cam.fov
 vp.render_target_update_mode=SubViewport.UPDATE_ONCE
 reflected_frames+=1
func _process(dt):
 var was=p
 timer-=dt
 for d in doors:
  d.t=move_toward(d.t,1. if d.open else 0.,dt*1.65)
  d.node.rotation.y=-d.z*PI*.5*d.t
 if can_walk():
  var motion=Vector2(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),int(Input.is_key_pressed(KEY_W))-int(Input.is_key_pressed(KEY_S))).normalized().rotated(-yaw)*min(dt,.05)*(3.25 if Input.is_key_pressed(KEY_SHIFT) else 1.85)
  if free_at(p+Vector2(motion.x,0)):p.x+=motion.x
  if free_at(p+Vector2(0,motion.y)):p.y+=motion.y
 var facing=deg_to_rad(sitting.angle) if sitting else yaw
 avatar.position=Vector3(p.x,0,-p.y)
 avatar.rotation.y=-facing
 var movement=(p-was)/maxf(dt,.0001)
 avatar.pose(dt,avatar.basis.inverse()*Vector3(movement.x,0,-movement.y),not sitting.is_empty(),sitting.get("kind","")=="seat",p.x>10.8,clampf(yaw-facing,-.36,.36)*2.78)
 cam.position=Vector3(p.x,1.18 if sitting else 1.56,-p.y)
 if sitting:
  tilt=maxf(tilt,-1.23)
  var bend=smoothstep(.72,1.23,-tilt)
  cam.position+=avatar.basis*Vector3(0,.035*bend,(-.17 if sitting.kind=="seat" else -.09)-.081*bend)
 cam.rotation=Vector3(tilt,-yaw,0)
 mirror.position=cam.position*Vector3(1,-1,1)
 mirror.rotation=Vector3(-tilt,-yaw,0)
 reflect_changes()
 select_item()
 ui.queue_redraw()
func _input(e):
 if e is InputEventKey and e.pressed and !e.echo and e.keycode==KEY_F8:
  quality_tier=(quality_tier+1)%3
  adjust_quality()
  get_window().title=ProjectSettings.get_setting("application/config/name")+"   /   "+str([720,900,1080][quality_tier])+"p"
  return
 if e is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED and !chart:
  yaw+=e.relative.x*.00215
  if sitting:yaw=clampf(yaw,deg_to_rad(sitting.angle)-1.38,deg_to_rad(sitting.angle)+1.38)
  tilt=clamp(tilt-e.relative.y*.00215,-1.55,1.33)
 if e is InputEventMouseButton and e.pressed and e.button_index==1:
  if Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
  elif board.visible and !chart:fire()
  else:act()
 if e is InputEventKey and e.pressed and !e.echo:
  match e.keycode:
   KEY_ESCAPE:
    if chart:chart=false
    else:Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
   KEY_H:hud=!hud
   KEY_E:act()
   KEY_M:chart=!chart
   KEY_L:
    switch_light()
   KEY_F11:get_window().mode=Window.MODE_WINDOWED if get_window().mode==Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
   _:
    if e.keycode>=KEY_1 and e.keycode<=KEY_7:jump(e.keycode-KEY_1)
func _notification(what):
 if what==NOTIFICATION_APPLICATION_FOCUS_OUT:Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
func band(s,x,y):
 var font=ThemeDB.fallback_font
 var w=font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
 ui.draw_rect(Rect2(x-w/2-17,y-24,w+34,36),Color("0e131de0"))
 ui.draw_rect(Rect2(x-w/2-17,y-24,3,36),Color("ffbc22"))
 ui.draw_string(font,Vector2(x-w/2,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,16)
func paint():
 if chart:
  ui.draw_rect(Rect2(0,0,1280,720),Color("090d14df"))
  ui.draw_texture_rect(plan,Rect2(190,14,900,638),false)
  var loc=Vector2(252+p.x*35,583-p.y*35)
  ui.draw_circle(loc,10,Color.BLACK)
  ui.draw_circle(loc,7,Color.ORANGE)
  ui.draw_line(loc,loc+Vector2(0,-22).rotated(yaw),Color.ORANGE,4)
  band("M    收起平面图      /      橙色为当前位置",640,686)
 elif hud:
  ui.draw_circle(Vector2(640,360),3,Color("00000088"))
  ui.draw_circle(Vector2(640,360),1.7,Color.WHITE)
  band("NOVA    /    鼠标低头    WASD 行走    E 互动    M 地图    1–7 机位    L 灯光    H 隐藏    F11 全屏    Esc 释放鼠标",640,690)
  if timer>0:band(popup,640,611)
  elif Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:band("单击进入漫游",640,612)
  elif board.visible:band("左键击中黄点    %02d / 10      E 起身"%score,640,612)
  elif sitting:band("E    起身",640,612)
  elif focus:band("E    "+focus.title+(("    关门" if focus.open else "    开门") if focus.kind=="door" else "") ,640,612)

func crosses(r,q):
 for i in 42:
  if r.has_point(p.lerp(q,i/42.)):return true
 return false
func switch_light():
 dark=!dark
 for m in mats:m.set_shader_parameter("bright",.15 if dark else 1.)
 for part in avatar.find_children("*","MeshInstance3D",true,false):
  for k in part.mesh.get_surface_count():
   var mat=part.get_active_material(k)
   if mat is ShaderMaterial:mat.set_shader_parameter("evening",dark)
 notice("深夜  /  屏幕光" if dark else "营业  /  暖白顶灯")
