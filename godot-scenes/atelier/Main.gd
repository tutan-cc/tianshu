extends Node3D
@onready var eye:Camera3D=$Eye
var views=[
 [Vector3(0,1.5,8.43),Vector3(0,1.54,0),65],
 [Vector3(-.45,1.47,7.46),Vector3(-1.48,1.4,6.18),66],
 [Vector3(-1.28,1.31,9.72),Vector3(4,.87,9.25),61],
 [Vector3(2.25,1.49,2.16),Vector3(4.5,1.38,3.97),59],
 [Vector3(-2.45,1.53,8.25),Vector3(-3.72,1.26,3.45),64],
 [Vector3(.58,1.52,6.38),Vector3(2.95,1.36,4.12),70],
 [Vector3(0,1.53,15.48),Vector3(0,1.48,9),59],
 [Vector3(3.22,1.55,6.51),Vector3(4.02,1.04,5.41),56],
 [Vector3(1.02,1.18,6.87),Vector3(3.92,.911,6.19),39],
 [Vector3(3.09,1.62,6.39),Vector3(3.92,1.62,6.19),32],
 [Vector3(3.64,1.64,7.02),Vector3(3.92,1.62,6.19),33],
 [Vector3(3.68,1.28,8.21),Vector3(3.92,.98,6.19),60]]
var door=0.0
@onready var left_leaf=$Salon/DoorL
@onready var right_leaf=$Salon/DoorR
var blocks=[Vector4(3.68,5.88,4.16,6.5),
 Vector4(-2.04,2.66,-1.26,5.46),Vector4(-1.74,5.36,-1.35,8.17),
 Vector4(1.25,.1,2.04,2.89),Vector4(1.55,5.32,1.76,5.53),Vector4(-4.85,0,-3.77,12),Vector4(-4.8,0,-1.75,.56),Vector4(-3.49,8.43,-2.83,10.21),Vector4(1.56,7.97,3.19,8.78),
 Vector4(.85,8.20,1.42,8.84),Vector4(1.54,11,1.8,12),
 Vector4(3.14,4.51,4.84,5.74),Vector4(2.67,.77,4.52,2.34),
 Vector4(4.32,2.27,4.84,3.8),Vector4(3.95,3.76,4.55,4.26),
 Vector4(4.26,7.72,4.84,11.02),Vector4(2.84,9.93,3.71,11.56)]
var ui=Label.new()
func goto_view(i):
 eye.position=views[i][0]
 eye.look_at(views[i][1])
 eye.fov=views[i][2]
var taskbar_preview=false
var studio=preload("res://StudioPlayer.gd").new()
var quality_tier=2
func adjust_quality():
 var win=get_window()
 var scale=minf(win.size.x/1280.,win.size.y/720.)
 var target=[720.,900.,1080.][quality_tier]
 var factor=clampf(target/(720.*maxf(scale,1.)),.4,1.)
 win.scaling_3d_scale=factor
func _ready():
 get_window().size_changed.connect(adjust_quality)
 adjust_quality()
 studio.start(self,2)
 taskbar_preview=OS.get_cmdline_user_args().has("--taskbar")
 if taskbar_preview:
  get_window().mode=Window.MODE_MINIMIZED
  Engine.max_fps=5
 for obj in $Salon.find_children("*","MeshInstance3D",true,false):
  for i in obj.mesh.get_surface_count():
   var m=obj.mesh.surface_get_material(i)
   m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
   m.vertex_color_use_as_albedo=true
   m.vertex_color_is_srgb=false
   m.cull_mode=BaseMaterial3D.CULL_DISABLED
   m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
 goto_view(8)
 add_child(ui)
 ui.text="   点击画面开始    WASD 行走    鼠标 环视    1–9 视角    F11 全屏    H 隐藏    Esc 释放鼠标   "
 ui.add_theme_font_size_override("font_size",14)
 var bg=StyleBoxFlat.new()
 bg.bg_color=Color(.07,.06,.05,.74)
 bg.content_margin_top=8
 bg.content_margin_bottom=8
 ui.add_theme_stylebox_override("normal",bg)
 setup_guide()
 ui.position=Vector2(22,659)
 if "--test" in OS.get_cmdline_user_args():
  set_process(false)
  var path=[Vector3(0,1.5,8.43),Vector3(0,1.5,6.25),Vector3(2.55,1.5,6.25),Vector3(2.55,1.5,3.65),Vector3(0,1.5,3.65),Vector3(0,1.5,1.55),Vector3(-2.47,1.5,1.55),Vector3(-2.47,1.5,10.87),Vector3(0,1.5,10.87)]
  for i in range(1,path.size()):
   for j in 201:
    if not valid(path[i-1].lerp(path[i],j/200.0)): push_error("Blocked segment "+str(i))
  for i in 401:
   eye.position=Vector3(0,1.52,10.0+abs(200-i)*.027)
   slide(.015)
   if not valid(eye.position):push_error("Entrance blocked")
  door=0
  left_leaf.position.x=0
  right_leaf.position.x=0
  print("Route test complete")
  ui.hide()
  for i in 15:
   if i<12:goto_view(i)
   else:
    $Salon.hide()
    $Guide.rotation.y=(i-12)*-PI/2
    eye.position=$Guide.position+Vector3(0,.925,3)
    eye.rotation=Vector3.ZERO
    eye.projection=Camera3D.PROJECTION_ORTHOGONAL
    eye.size=1.96
   if i>=12:
    pivot.rotation=Vector3.ZERO
    for m in head_pieces:m.set_shader_parameter("turn",Basis.IDENTITY)
   elif i>=8:
    animate_guide(.2)
    speech.hide()
   await RenderingServer.frame_post_draw
   await RenderingServer.frame_post_draw
   var dest=screenshot_folder()
   get_viewport().get_texture().get_image().save_png(dest+"/View%d.png"%(i+1))
  $Salon.show()
  $Guide.rotation.y=-1.34
  eye.projection=Camera3D.PROJECTION_PERSPECTIVE
  goto_view(8)
  animate_guide(.02)
  for choice in [KEY_1,KEY_2]:
   var event=InputEventKey.new()
   event.pressed=true
   event.keycode=KEY_E
   talk(event)
   event.keycode=choice
   talk(event)
   if stage!=choice-KEY_1+1:push_error("dialog failed")
   stage=-1
  print("Conversation tested")
  animate_guide(.1)
  speech.text=lines[0]
  speech.position=Vector2(140,530)
  speech.size=Vector2(1000,84)
  speech.show()
  await RenderingServer.frame_post_draw
  await RenderingServer.frame_post_draw
  var folder_name=screenshot_folder()
  get_viewport().get_texture().get_image().save_png(folder_name+"/Dialogue.png")
  goto_view(8)
  pivot.rotation=Vector3.ZERO
  animate_guide(.25)
  speech.hide()
  ui.hide()
  await RenderingServer.frame_post_draw
  await RenderingServer.frame_post_draw
  var capture_dir=screenshot_folder()
  get_viewport().get_texture().get_image().save_png(capture_dir+"/InStore.png")
  ui.show()
  animate_guide(.02)
  await RenderingServer.frame_post_draw
  get_viewport().get_texture().get_image().save_png(capture_dir+"/Default.png")
  ui.hide()
  speech.hide()
  eyes_mat.set_shader_parameter("shut",1.0)
  goto_view(9)
  await RenderingServer.frame_post_draw
  await RenderingServer.frame_post_draw
  get_viewport().get_texture().get_image().save_png(capture_dir+"/Blink.png")
  get_tree().quit()
 else: Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
func _input(e):
 if e is InputEventKey and e.pressed and !e.echo and e.keycode==KEY_F8:
  quality_tier=(quality_tier+1)%3
  adjust_quality()
  get_window().title=ProjectSettings.get_setting("application/config/name")+"   /   "+str([720,900,1080][quality_tier])+"p"
  return
 if talk(e):return
 if e is InputEventKey and e.pressed and not e.echo:
  if e.keycode>=KEY_1 and e.keycode<=KEY_9: goto_view(e.keycode-KEY_1)
  if e.keycode==KEY_ESCAPE:release_pointer()
  if e.keycode==KEY_H:ui.visible=not ui.visible
  if e.keycode==KEY_F11:DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)
 if e is InputEventMouseButton and e.pressed:
  if e.button_index==MOUSE_BUTTON_LEFT:capture_pointer()
  if e.button_index==MOUSE_BUTTON_WHEEL_UP:eye.fov=max(30,eye.fov-3)
  if e.button_index==MOUSE_BUTTON_WHEEL_DOWN:eye.fov=min(78,eye.fov+3)
 if e is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
  eye.rotation.y-=e.relative.x*.002
  eye.rotation.x=clamp(eye.rotation.x-e.relative.y*.002,-1.44,1.44)
func valid(p):
 if abs(p.x)>4.49 or p.z<.31 or p.z>16.05:return false
 if abs(p.z-12.045)<.31 and abs(p.x)+.18>door:return false
 for b in blocks:
  if p.x>b.x-.15 and p.x<b.z+.15 and p.z>b.y-.15 and p.z<b.w+.15:return false
 return true
func slide(dt):
 var p=eye.position
 door=move_toward(door,1.055 if abs(p.z-12.05)<2.15 and abs(p.x)<1.76 else 0.0,dt*1.53)
 left_leaf.position.x=-door
 right_leaf.position.x=door
func _process(dt):
 if taskbar_preview:
  var rate=60 if get_window().has_focus() and get_window().mode!=Window.MODE_MINIMIZED else 5
  if rate!=Engine.max_fps:Engine.max_fps=rate
 if "--test" in OS.get_cmdline_user_args():return
 slide(dt)
 animate_guide(dt)
 if Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:return
 var v=Vector3(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),0,int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W))).normalized().rotated(Vector3.UP,eye.rotation.y)*min(dt,.05)*1.75
 if valid(eye.position+Vector3(v.x,0,0)):eye.position.x+=v.x
 if valid(eye.position+Vector3(0,0,v.z)):eye.position.z+=v.z

var speech=Label.new()
var stage=-1
var near=false
var clock=0.0
var pivot=Node3D.new()
var lines=["林越   /   您好，想看通勤西装，还是出席婚礼的礼服？\n1   日常通勤       2   婚礼       Esc   离开","林越   /   通勤建议先试藏青色精纺羊毛。身后色卡里有两种蓝，您可以对比一下。\nE   返回       Esc   离开","林越   /   晚宴可以试黑色礼服配白衬衫。隔墙另一边还有一件象牙白礼服。\nE   返回       Esc   离开"]
var eyes_mat=ShaderMaterial.new()
var head_pieces:Array[ShaderMaterial]=[]
var tailoring:Array[ShaderMaterial]=[]
var palette={"oxblood":Vector3(0.037000,0.014000,0.009000),"navy":Vector3(0.012000,0.016000,0.034000),"shadow":Vector3(0.003000,0.003000,0.006000),"welt":Vector3(0.041000,0.021000,0.014000),"edge":Vector3(0.023000,0.025000,0.041000),"lace":Vector3(0.013000,0.005000,0.003000),"wine":Vector3(0.102000,0.014000,0.022000),"linen":Vector3(0.600000,0.595000,0.607000),"lapel":Vector3(0.015000,0.019000,0.038000),"skin":Vector3(0.590000,0.319000,0.209000),"sole":Vector3(0.011000,0.007000,0.006000),"heel":Vector3(0.006000,0.006000,0.006000),"horn":Vector3(0.021000,0.014000,0.011000),"hole":Vector3(0.002000,0.001000,0.001000),"thread":Vector3(0.078000,0.052000,0.041000),"nail":Vector3(0.690000,0.375000,0.296000),"leatheredge":Vector3(0.015000,0.005000,0.003000),"cotton":Vector3(0.650000,0.650000,0.650000),"sock":Vector3(0.012000,0.011000,0.016000),"burnish":Vector3(0.065000,0.026000,0.017000),"trousers":Vector3(0.012000,0.015000,0.032000)}
func setup_guide():
 var face_shader=load("res://Portrait.gdshader")
 var wool_shader=load("res://Wool.gdshader")
 $Guide.add_child(pivot)
 pivot.name="Attention"
 pivot.position=Vector3(0,1.672,0)
 for c in $Guide.find_children("*","MeshInstance3D",true,false):
  var name_key=str(c.name)
  var m=ShaderMaterial.new()
  if name_key.begins_with("Cloth_"):
   var k=name_key.trim_prefix("Cloth_")
   assert(palette.has(k))
   m.shader=wool_shader
   m.set_shader_parameter("timber_orm",preload("res://StudioWood.png"))
   m.set_shader_parameter("tile_orm",preload("res://StudioTile.png"))
   m.set_shader_parameter("stone_orm",preload("res://StudioStone.png"))
   m.set_shader_parameter("brushed",preload("res://metal.png"))
   m.set_shader_parameter("collar",1.0 if k in ["linen","cotton","lapel","wine"] else .0)
   c.lod_bias=.35 if k in ["welt","sole","thread","lace","nail","leatheredge","sock","horn","burnish","heel","hole"] else .75
   suit_parts.append([c,c.lod_bias])
   m.set_shader_parameter("dye",palette.get(k,Vector3(.015,.018,.038)))
   var spec=.0037
   var power=13.
   if k in ["oxblood","horn","welt","sole"]:
    spec=.18 if k=="oxblood" else .06
    power=58.
   elif k in ["skin","nail"]:
    spec=.025
    power=23.
   elif k=="wine":spec=.012
   elif k=="lapel":spec=.0066
   m.set_shader_parameter("shine",spec)
   m.set_shader_parameter("exponent",power)
   m.set_shader_parameter("textile",1. if k in ["navy","trousers","lapel","wine"] else .0)
   tailoring.append(m)
  elif name_key=="Portrait" or name_key=="Groom" or name_key.begins_with("Auricle"):
   c.lod_bias=100.
   m.shader=face_shader
   if name_key=="Portrait":eyes_mat=m
   m.set_shader_parameter("detail",0 if name_key=="Portrait" else (2 if name_key=="Groom" else 1))
   if name_key!="Groom":
    var mat=c.mesh.surface_get_material(0)
    if mat==null or mat.albedo_texture==null:
     push_error("Missing portrait atlas "+name_key)
    else:
     var tex=mat.albedo_texture
     var image:Image=null if mat.get_meta("has_prepared_mips",false) else tex.get_image()
     if image==null:mip_ready+=1
     if image!=null and not image.has_mipmaps():
      if image.is_compressed():image.decompress()
      image.generate_mipmaps()
      tex=ImageTexture.create_from_image(image)
     m.set_shader_parameter("atlas",tex)
   m.set_shader_parameter("turn",Basis.IDENTITY)
   head_pieces.append(m)
  else:
   push_error("Unmapped part "+name_key)
   continue
  c.material_override=m
 print("Lin Yue | head meshes ",head_pieces.size()," | garment surfaces ",tailoring.size())
 if head_pieces.size()!=4 or tailoring.size()!=21:push_error("Incomplete fit")
 var contact=MeshInstance3D.new()
 contact.name="Contact"
 contact.mesh=PlaneMesh.new()
 contact.mesh.size=Vector2(.96,.70)
 contact.position=Vector3(0,.006,.045)
 var fx=Shader.new()
 fx.code="""shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
void fragment(){
 vec2 p=(UV-vec2(.5))*vec2(.96,.70);
 float f=abs(p.x)-.129;
 float shoes=exp(-pow(abs(f)/.061,2.)-pow(abs(p.y+.003)/.141,4.));
 float base=exp(-dot(p*vec2(4.5,6.),p*vec2(4.5,6.)));
 ALBEDO=vec3(.021,.014,.009);
 ALPHA=clamp(.44*shoes+.31*base,.0,.75);
}"""
 var shade=ShaderMaterial.new()
 shade.shader=fx
 contact.material_override=shade
 $Guide.add_child(contact)
 add_child(speech)
 speech.add_theme_stylebox_override("normal",ui.get_theme_stylebox("normal"))
 speech.add_theme_font_size_override("font_size",19)
 speech.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 speech.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 speech.position=Vector2(14,530)
 speech.size=Vector2(1000,84)
 speech.hide()
func talk(e):
 if e.is_action_pressed("ui_cancel") and stage>=0:
  stage=-1
  return true
 if not near:return false
 if e is InputEventKey and e.pressed and not e.echo and stage==0 and e.keycode in [KEY_1,KEY_2]:
  stage=e.keycode-KEY_1+1
  return true
 if (e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_E) or (e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED):
  stage=0 if stage!=0 else -1
  return true
 return false
# Adapted from Humanoit src/posing/gaze-target.js, MIT
func gaze_at(p):
 if p.z<=0.000001:return Vector2.ZERO
 var h=rad_to_deg(atan2(-p.x,p.z))
 var v=rad_to_deg(atan2(p.y,Vector2(p.x,p.z).length()))
 return Vector2(clampf(h/40,-1,1),clampf(v/(40 if v<0 else 30),-1,1))
var suit_parts=[]
var full_detail=true
var glance=Vector2.ZERO
var blink_at=3.35
var blink_index=0
func guide_in_sight():
 # Only tall walls, shelving and rails block eye contact. Ignore the low counter.
 for i in [1,2,3,4,5,6,8,10,13,14,15]:
  var box=blocks[i]
  var wall=AABB(Vector3(box.x,0.,box.y),Vector3(box.z-box.x,2.15,box.w-box.y))
  if wall.intersects_segment(eye.position,pivot.global_position)!=null:return false
 return true
var mip_ready=0
var far_elapsed=0.
var guide_updates=0
func animate_guide(dt):
 clock+=dt
 var t=$Guide.to_local(eye.global_position)-Vector3(0,1.672,0)
 var dist=t.length()
 if (full_detail and dist>3.7) or (!full_detail and dist<3.4) or clock==dt:
  full_detail=dist<3.55
  for pair in suit_parts:pair[0].lod_bias=100. if full_detail else pair[1]
 var in_frame=dist<4. and (-eye.global_basis.z).dot((pivot.global_position-eye.global_position).normalized())>.45
 far_elapsed+=dt
 if !in_frame and far_elapsed<.16:
  near=false
  stage=-1
  speech.hide()
  return
 dt=far_elapsed
 far_elapsed=0.
 guide_updates+=1
 var active=in_frame and t.z>0. and guide_in_sight()
 var aim=gaze_at(t)*smoothstep(0.,.38,t.z)*(1.-smoothstep(3.35,4.,dist)) if active else Vector2.ZERO
 var preview="--test" in OS.get_cmdline_user_args()
 if clock>blink_at+.29:
  blink_at+=[4.7,3.55,5.1,3.82][blink_index%4]
  blink_index+=1
 var age=clock-blink_at
 var blink=smoothstep(.0,.088,age)*(1.-smoothstep(.133,.27,age))
 eyes_mat.set_shader_parameter("shut",0.0 if preview else blink)
 glance=glance.lerp(aim,1.-exp(-12.*dt))
 eyes_mat.set_shader_parameter("glance",-glance*.66)
 var breath=sin(clock*1.82+.18*sin(clock*.55))*.00164
 pivot.position.y=1.672+breath
 pivot.rotation.y=lerp(pivot.rotation.y,-aim.x*.455,1.-exp(-5.2*dt))
 pivot.rotation.x=lerp(pivot.rotation.x,-aim.y*.20,1.-exp(-4.8*dt))
 for m in head_pieces:
  m.set_shader_parameter("turn",pivot.basis)
  m.set_shader_parameter("lift",breath)
 for m in tailoring:
  m.set_shader_parameter("lift",breath)
 near=t.length()<3.25 and active and (-eye.global_basis.z).dot((pivot.global_position-eye.global_position).normalized())>.83
 if not near:stage=-1
 speech.position=Vector2(140,530) if stage>=0 else Vector2(22,600)
 speech.size=Vector2(1000,84) if stage>=0 else Vector2(354,44)
 speech.visible=near and (stage>=0 or ui.visible)
 speech.text=lines[stage] if stage>=0 else "林越  ·  量体顾问     /     左键或 E 交谈"

func _notification(what):
 if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
  release_pointer()

var pointer_active=false
func capture_pointer():
 if get_window().has_focus() and not OS.get_cmdline_user_args().has("--no-capture"):
  pointer_active=true
  ui.text=ui.text.replace("点击画面开始    ","")
  Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
func release_pointer():
 pointer_active=false
 if not ui.text.contains("点击画面开始"):ui.text=ui.text.replace("WASD","点击画面开始    WASD")
 Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func screenshot_folder() -> String:
 var folder = ProjectSettings.globalize_path("user://screenshots")
 var err = DirAccess.make_dir_recursive_absolute(folder)
 if err != OK:
  push_error("Failed to create screenshot directory: " + folder)
 return folder
