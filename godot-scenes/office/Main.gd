extends Node3D
@onready var eye:Camera3D=$Eye
@onready var site=$Site
const surface=preload("res://Surface.gdshader")
const glass=preload("res://Glass.gdshader")
const wood=preload("res://Grain.png")
const stone=preload("res://Verde.png")
const day=preload("res://RiverDay.png")
const dusk=preload("res://RiverNight.png")
const kinds=["","wood","matte","leather","fabric","stone","metal","gloss","jade","silk","rib","emit","sky"]
const names={"chair":"老板椅 · 入座","sofa":"沙发 · 入座","tea":"临江品茶","lounge":"单椅 · 入座","visitorL":"等候区 · 入座","visitorR":"等候区 · 入座","desk":"前台 · 访客指引","door":"董事长办公室门","meet":"会议室门","screen":"会议屏幕","monitor":"显示器","lamp":"台灯","brew":"咖啡机","conference":"会议桌 · 入座"}
var visibility=preload("res://Visibility.gd").new()
var detail_tex:ImageTexture
var env_tex=Texture2DArray.new()
var meter_images:Array[Image]=[]
var lens:ColorRect
var phone=ShaderMaterial.new()
var ev=0.
var ev_target=0.
var meter_time=0.
var balance=0.
var balance_target=0.
var spots=[Vector3(3.31,1.35,11.918),Vector3(1.973,1.04,9.189),Vector3(3.693,1.386,3.611),Vector3(12.585,1.52,10.532),Vector3(14.217,1.42,4.318)]
func read_probes():
 var shadow=Image.create_from_data(2048,2048,false,Image.FORMAT_RG8,FileAccess.get_file_as_bytes("res://Contact.rgi"))
 shadow.generate_mipmaps()
 detail_tex=ImageTexture.create_from_image(shadow)
 var data=FileAccess.get_file_as_bytes("res://Light.rgi")
 var count=384*192*4
 if data.size()!=count*10:
  push_error("Lighting file size mismatch")
  return
 var atlas:Array[Image]=[]
 for i in 10:
  var source=Image.create_from_data(384,192,false,Image.FORMAT_RGBA8,data.slice(i*count,(i+1)*count))
  var meter=source.duplicate()
  meter.resize(64,32,Image.INTERPOLATE_BILINEAR)
  meter_images.append(meter)
  source.generate_mipmaps()
  atlas.append(source)
 var err=env_tex.create_from_images(atlas)
 if err!=OK:push_error("Lighting array creation failed: "+str(err))
func setup_occlusion():
 var quad=QuadMesh.new()
 quad.size=Vector2(2,2)
 var overlay=MeshInstance3D.new()
 overlay.name="ContactShading"
 overlay.mesh=quad
 overlay.position.z=-.3
 overlay.extra_cull_margin=595.
 overlay.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 var darkness=ShaderMaterial.new()
 darkness.shader=preload("res://Occlusion.gdshader")
 darkness.set_shader_parameter("reference_samples","--ao16" in OS.get_cmdline_user_args())
 darkness.render_priority=10
 overlay.material_override=darkness
 eye.add_child(overlay)
func setup_lens():
 var layer=CanvasLayer.new()
 layer.layer=0
 add_child(layer)
 lens=ColorRect.new()
 layer.add_child(lens)
 lens.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 lens.mouse_filter=Control.MOUSE_FILTER_IGNORE
 phone.shader=preload("res://Phone.gdshader")
 lens.material=phone
# Centre-weighted metering from the same five precomputed light fields as the reflections.
# Avoid reading back the full GPU frame every update on integrated graphics.
func measure():
 var p=eye.position
 var weight=smoothstep(6.57,8.03,p.x)
 var interior=Vector2.ZERO
 var shared=Vector2.ZERO
 if weight<1.:
  if p.z<7.03:interior=zone_meter(p,2)
  else:interior=blend_meters(p,1,0,smoothstep(9.93,11.39,p.z))
 if weight>0.:shared=blend_meters(p,4,3,smoothstep(7.52,9.44,p.z))
 var result=interior.lerp(shared,weight)
 ev_target=result.x
 balance_target=result.y
func blend_meters(p,first,second,weight):
 if weight==0.:return zone_meter(p,first)
 if weight==1.:return zone_meter(p,second)
 return zone_meter(p,first).lerp(zone_meter(p,second),weight)
func zone_meter(p,zone):
 var vscale=tan(deg_to_rad(eye.fov)*.5)
 var total=0.
 var light_sum=0.
 var window=0.
 var hot=0.
 for y in range(-3,4):
  for x in range(-6,7):
   var bias=exp(-.050*x*x-.119*y*y)+.193
   var ray=eye.global_basis*Vector3(x*.273*vscale,y*.27*vscale,-1.).normalized()
   var d=(p-spots[zone]+4.7*ray).normalized()
   var px=clampi(int(32.+atan2(d.z,d.x)*64./TAU),0,63)
   var py=clampi(int(16.-asin(d.y)*32./PI),0,31)
   var v=meter_images[zone*2+(1 if dark>=1. else 0)].get_pixel(px,py)
   if dark>0. and dark<1.:v=v.lerp(meter_images[zone*2+1].get_pixel(px,py),dark)
   var lum=4.*(.23*v.r*v.r+.69*v.g*v.g+.08*v.b*v.b)+v.a*lerpf(2.43,.12,dark)
   total+=bias
   light_sum+=log(.05+lum)*bias
   window+=v.a*bias
   hot+=smoothstep(.77,1.96,lum)*bias
 var avg=exp(light_sum/total)
 return Vector2(clampf(.128+.21*log(.45/avg)-.247*hot/total+.103*dark,-.23,.383),clampf(.013*window/total-.004-.002*dark,-.052,.027))
func expose(dt,instant=false):
 meter_time-=dt
 if instant or meter_time<=0.:
  meter_time=.077
  measure()
 if instant:
  ev=ev_target
  balance=balance_target
 else:
  ev=lerpf(ev,ev_target,1.-exp(-dt*(4.38 if ev>ev_target else 2.96)))
  balance=lerpf(balance,balance_target,1.-exp(-dt*1.8))
 phone.set_shader_parameter("ev",ev)
 phone.set_shader_parameter("warmth",balance)
 phone.set_shader_parameter("night",dark)
var spec={}
var mats={}
var walls=[]
var elev=1.56
var zoom=57.
var testing=false
var dark=0.0
var target_dark=0.0
var lamp=1.
var sitting=false
var last=Vector3.ZERO
var yaw=0.
var pitch=0.
var pivots=[Vector3(7.236,0.,9.02),Vector3(7.236,0.,5.944)]
var angles=[-1.541,1.549]
var progress=[1.,1.]
var wants=[1.,1.]
var doors=[]
var panel:Label
var prompt:Label
var dot:Label
var hud=true
var active=""
var reminder=""
var remain=0.
var spot_index=0
var directory:Control
var saved_mouse=Input.MOUSE_MODE_VISIBLE
func guide(enable):
 if enable:
  saved_mouse=Input.mouse_mode
  directory.locate(eye)
  Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
 else:Input.mouse_mode=saved_mouse
 directory.visible=enable
 ui()
func pos(a):
 return Vector3(a[0],a[1],a[2])
func material(name0):
 if mats.has(name0):return mats[name0]
 if not spec.materials.has(name0):
  push_error("Unmatched material "+str(name0))
  return null
 var m=ShaderMaterial.new()
 var kind=spec.materials[name0]
 if kind=="reed":
  m.shader=glass
  m.set_shader_parameter("rib",name0=="Reed")
 else:
  m.shader=surface
  m.set_shader_parameter("timber_orm",preload("res://StudioWood.png"))
  m.set_shader_parameter("tile_orm",preload("res://StudioTile.png"))
  m.set_shader_parameter("stone_orm",preload("res://StudioStone.png"))
  m.set_shader_parameter("brushed",preload("res://metal.png"))
  var p=spec.palette[name0]
  m.set_shader_parameter("pigment",Vector3(pow(p[0],2.16),pow(p[1],2.16),pow(p[2],2.16)))
  m.set_shader_parameter("radiance",env_tex)
  m.set_shader_parameter("contact",detail_tex)
  m.set_shader_parameter("finish",1 if name0=="chalk" else (2 if name0=="linen" else 0))
  if name0.begins_with("brand"):m.set_shader_parameter("finish",3)
  if name0 in ["dataA","dataB","dataC"]:m.set_shader_parameter("finish",4+["dataA","dataB","dataC"].find(name0))
  if spec.desk_tiles.has(name0):
   var tile=spec.desk_tiles[name0]
   m.set_shader_parameter("desk",Vector4(tile.anchor[0],tile.anchor[1],tile.pixel[0],tile.pixel[1]))
   m.set_shader_parameter("desk_axis",-1. if tile.rotate else 1.)
   m.set_shader_parameter("desk_y",tile.top)
  if name0.ends_with("Flute"):m.set_shader_parameter("finish",9)
  if name0=="cloud":m.set_shader_parameter("finish",8)
  if name0=="floor":m.set_shader_parameter("finish",10)
  if name0=="bronze" or name0=="brass":m.set_shader_parameter("finish",11)
  if name0=="walnut":m.set_shader_parameter("finish",7)
  m.set_shader_parameter("grain",wood)
  m.set_shader_parameter("marble",stone)
  m.set_shader_parameter("sky1",day)
  m.set_shader_parameter("sky2",dusk)
  m.set_shader_parameter("mode",13 if name0 in ["lcd","display"] else kinds.find(kind))
 mats[name0]=m
 return m
func adapt_samples():
 var viewport=get_viewport()
 var size=get_window().size
 var wide=size.x*size.y>=1555200 and not "--msaa4" in OS.get_cmdline_user_args()
 var sample_count=Viewport.MSAA_2X if wide else Viewport.MSAA_4X
 if viewport.msaa_3d!=sample_count:viewport.msaa_3d=sample_count
var studio=preload("res://StudioPlayer.gd").new()
var quality_tier=0
func adjust_quality():
 var win=get_window()
 var scale=minf(win.size.x/1280.,win.size.y/720.)
 var target=[720.,900.,1080.][quality_tier]
 var factor=clampf(target/(720.*maxf(scale,1.)),.4,1.)
 win.scaling_3d_scale=factor
func _ready():
 get_window().size_changed.connect(adjust_quality)
 adjust_quality()
 studio.start(self,4)
 adapt_samples()
 get_viewport().size_changed.connect(adapt_samples)
 var benchmarking="--route-bench" in OS.get_cmdline_user_args()
 testing="--check" in OS.get_cmdline_user_args() or benchmarking
 spec=JSON.parse_string(FileAccess.get_file_as_string("res://Design.json"))
 read_probes()
 setup_lens()
 setup_occlusion()
 eye.get_node("ContactShading").visible=not "--no-ao" in OS.get_cmdline_user_args()
 lens.visible=not "--no-lens" in OS.get_cmdline_user_args()
 for ob in spec.collisions:
  walls.append([ob[0],ob[1],ob[2],ob[3],cos(ob[4]),sin(ob[4])])
 for obj in site.get_children():
  if obj is MeshInstance3D:
   for i in obj.mesh.get_surface_count():
    var key=obj.mesh.surface_get_material(i).resource_name
    var mat=material(key)
    if key=="lcd" and obj.name in ["B09_Computer","D02_AV"]:
     var alias="bosslcd" if obj.name=="B09_Computer" else "boardlcd"
     if not mats.has(alias):mats[alias]=mat.duplicate()
     mat=mats[alias]
    obj.set_surface_override_material(i,mat)
 if not "--unculled" in OS.get_cmdline_user_args():visibility.build(site)
 doors=[site.get_node("Pivot"),site.get_node("MeetDoor")]
 update_doors(0.)
 print("Meshes ",site.get_child_count()," / materials ",mats.size()," / collisions ",walls.size())
 make_ui()
 if "--reception" in OS.get_cmdline_user_args():show_reception()
 else:
  preset(4)
  var start=Vector3(12.48,1.62,6.68)
  if clear(start):warp(start,Vector3(13.04,1.065,3.065),70.)
 if benchmarking:
  run_benchmark.call_deferred()
 elif testing:
  hud=false
  test.call_deferred()
 else:
  Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
func light():
 for m in mats.values():m.set_shader_parameter("night",dark)
func warp(p,look,f):
 eye.position=p
 eye.look_at(look)
 yaw=eye.rotation.y
 pitch=eye.rotation.x
 zoom=f
 eye.fov=f
 elev=p.y
func preset(i):
 spot_index=i
 active=""
 remain=0
 var v=spec.views[i]
 sitting=i==2
 if sitting:last=Vector3(4.225,1.56,13.908)
 if i in [2,3,4,5]:
  for j in [0,1]:
   wants[j]=1.
   progress[j]=1.
  update_doors(0.)
 warp(pos(v[0]),pos(v[1]),v[2])
 target_dark=1. if i==6 else 0.
 dark=target_dark
 light()
 expose(0.,true)
func show_reception():
 preset(3)
 warp(Vector3(16.249,1.54,10.486),Vector3(9.53,1.49,10.496),46.2)
 expose(0.,true)
func door_pos(j,a):
 return pivots[j]+(Vector3(0.,1.2,.851) if j==0 else Vector3(0.,1.2,-.785)).rotated(Vector3.UP,a)
func door_block(p,j,ang,r):
 var d=(p-pivots[j]).rotated(Vector3.UP,-ang)
 if j==0:return abs(d.x)<r+.04 and abs(d.z-.851)<.846+r
 return abs(d.x)<r+.03 and abs(d.z+.785)<.786+r
func update_doors(dt):
 for j in [0,1]:
  var u=move_toward(progress[j],wants[j],dt*1.4)
  var a=smoothstep(0.,1.,u)*angles[j]
  if dt>0 and door_block(eye.position,j,a,.202):continue
  progress[j]=u
  doors[j].rotation.y=a
func clear(p,r=.198):
 for b in walls:
  var dx=p.x-b[0]
  var dz=p.z-b[1]
  var x=maxf(0.,abs(dx*b[4]-dz*b[5])-b[2])
  if x>=r:continue
  var z=maxf(0.,abs(dx*b[5]+dz*b[4])-b[3])
  if x*x+z*z<r*r:return false
 for j in [0,1]:
  if door_block(p,j,doors[j].rotation.y,r):return false
 return true
func walk(d):
 var k=maxi(1,ceili(d.length()/.069))
 d/=k
 for j in k:
  var p=eye.position
  p.x+=d.x
  if clear(p):eye.position.x=p.x
  p=eye.position
  p.z+=d.z
  if clear(p):eye.position.z=p.z
func label(layer,size,box):
 var l=Label.new()
 l.add_theme_font_size_override("font_size",size)
 l.add_theme_constant_override("outline_size",2)
 l.add_theme_color_override("font_outline_color",Color(0,0,0,.45))
 if box:
  var bg=StyleBoxFlat.new()
  bg.bg_color=Color(.047,.082,.076,.825)
  bg.set_corner_radius_all(6)
  bg.content_margin_left=16
  bg.content_margin_right=16
  bg.content_margin_top=7
  bg.content_margin_bottom=7
  l.add_theme_stylebox_override("normal",bg)
 l.mouse_filter=Control.MOUSE_FILTER_IGNORE
 layer.add_child(l)
 return l
var team
func make_ui():
 var layer=CanvasLayer.new()
 add_child(layer)
 panel=label(layer,15,true)
 prompt=label(layer,17,true)
 dot=label(layer,14,false)
 dot.text="•"
 directory=preload("res://Directory.gd").new()
 layer.add_child(directory)
 directory.hide()
 team=preload("res://Team.gd").new()
 layer.add_child(team)
 team.setup(self)
func hint(t):
 reminder=t
 remain=3.4
func ui():
 var s=get_viewport().get_visible_rect().size
 if directory.visible or team.opened:
  panel.hide()
  prompt.hide()
  dot.hide()
  return
 panel.visible=hud
 prompt.visible=hud
 dot.visible=hud and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED
 if not hud:return
 panel.text="图坦科技   /   WASD 行走    鼠标 环视    E 互动    M 导览    1–8 机位    L 昼夜    P 镜头    H 隐藏    F11 全屏    Esc 释放鼠标"
 if sitting:panel.text="图坦科技   /   空格 起身    鼠标 环视    L 昼夜    P 镜头    H 隐藏    1–8 机位"
 if Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:panel.text="点击漫游    /    Tab 团队进度    8 员工工位    Esc 释放鼠标"
 panel.reset_size()
 panel.position=Vector2(21,s.y-panel.size.y-19)
 prompt.text=reminder if remain>0 else ("左键 / E    "+names[active] if active!="" else "")
 prompt.visible=prompt.text!=""
 prompt.reset_size()
 prompt.position=Vector2((s.x-prompt.size.x)*.5,s.y*.64)
 dot.reset_size()
 dot.position=(s-dot.size)*.5
func target():
 var best=99.
 var hit=""
 var v=-eye.global_basis.z
 for a in spec.zones+[["meet",[0,0,0],.77]]:
  var key=a[0]
  if sitting and key not in ["screen","monitor","lamp"]:continue
  var p=pos(a[1])
  # Keep each room's interaction prompts on its own side of the partition.
  var at=eye.position
  if key in ["desk","brew"] and (at.x<9.545 or at.z<8.12):continue
  if key in ["screen","conference"] and (at.x>7.34 or at.z>6.92):continue
  if key in ["chair","lamp","monitor","sofa","tea","lounge"] and (at.x>7.34 or at.z<7.065):continue
  if key=="door" and (at.x>9.321 or at.z<7.06 or at.z>11.83):continue
  if key=="meet" and (at.z>7.13 or at.z<3.96 and at.x>7.31):continue
  if key in ["visitorL","visitorR"] and (eye.position.z<6.372 or eye.position.x>12.235 or eye.position.x<9.765):continue
  if key in ["door","meet"]:
   var j=0 if key=="door" else 1
   p=door_pos(j,doors[j].rotation.y)
  var dir=p-eye.position
  var distance=dir.dot(v)
  if distance<0. or distance> (4.84 if key=="screen" and sitting else (3.35 if key=="screen" else 2.55)):continue
  var err=(dir-distance*v).length()/a[2]
  if err<1. and err+.19*distance<best:
   best=err+.19*distance
   hit=key
 return hit
func act(key):
 if key=="" or key==null:return
 if key in ["door","meet","lamp","monitor","screen"]:studio.touch()
 match key:
  "door","meet":
   var j=0 if key=="door" else 1
   wants[j]=1.-wants[j]
  "lamp":
   lamp=1.-lamp
   for m in mats.values():m.set_shader_parameter("lamp",lamp)
  "screen","monitor":
   var m=mats["boardlcd" if key=="screen" else "bosslcd"]
   m.set_shader_parameter("display_on",0. if m.get_shader_parameter("display_on")==1. else 1.)
  "desk":hint("从等候区右侧进入员工区，沿工位走到会议室门口，再左转到董事长办公室。")
  "brew":hint("茶水区   /   现磨咖啡")
  "visitorL","visitorR","chair","tea","sofa","lounge","conference":
   last=eye.position
   sitting=true
   if key=="chair":
    var a=spec.views[2]
    warp(pos(a[0]),pos(a[1]),a[2])
   elif key in ["visitorL","visitorR"]:
    var side=-1. if key=="visitorL" else 1.
    warp(Vector3(10.901+side*.537,1.179,6.816),Vector3(11.286,.998,9.392),60.)
   elif key=="conference":warp(Vector3(3.43,1.213,4.495),Vector3(3.432,1.46,.022),56.)
   elif key=="lounge":warp(Vector3(1.11,1.168,11.30),Vector3(1.889,.688,9.099),63.)
   else:warp(Vector3(1.323,1.173,8.10),Vector3(2.391,.821,11.257),67.)
func stand():
 if not sitting:return
 sitting=false
 eye.position=last
 elev=1.56
 zoom=57.
func _input(e):
 if e is InputEventKey and e.pressed and !e.echo and e.keycode==KEY_F8:
  quality_tier=(quality_tier+1)%3
  adjust_quality()
  get_window().title=ProjectSettings.get_setting("application/config/name")+"   /   "+str([720,900,1080][quality_tier])+"p"
  return
 if testing:return
 if not directory.visible and team.handle(e):return
 if e is InputEventKey and e.pressed and not e.echo and (e.keycode==KEY_M or (directory.visible and e.keycode==KEY_ESCAPE)):
  guide(not directory.visible)
  return
 if directory.visible:return
 if e is InputEventKey and e.pressed and not e.echo:
  if e.keycode>=KEY_1 and e.keycode<=KEY_7:preset(e.keycode-KEY_1)
  if e.keycode==KEY_F11:
   var win=get_window()
   win.mode=Window.MODE_WINDOWED if win.mode==Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
  if e.keycode==KEY_E:act(target())
  if e.keycode==KEY_SPACE:stand()
  if e.keycode==KEY_H:hud=not hud
  if e.keycode==KEY_P:
   lens.visible=not lens.visible
   hint("手机镜头处理已开启" if lens.visible else "手机镜头处理已关闭")
  if e.keycode==KEY_L:target_dark=1.-target_dark
  if e.keycode==KEY_ESCAPE:release_pointer()
 if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
  if Input.mouse_mode==Input.MOUSE_MODE_VISIBLE:capture_pointer()
  else:act(target())
 if e is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
  yaw-=e.relative.x*.0022
  pitch=clamp(pitch-e.relative.y*.0022,-1.37,1.37)
  eye.rotation=Vector3(pitch,yaw,0)
func _process(dt):
 visibility.update(eye.position)
 dt=minf(dt,.068)
 if not testing:team.tick(dt)
 if not testing and not directory.visible and not team.opened:
  update_doors(dt)
  if dark!=target_dark:
   dark=move_toward(dark,target_dark,dt*1.12)
   light()
  if not sitting and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
   var d=Vector3(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),0,int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
   if d.length_squared()>0:
    elev=1.56
    zoom=61.
    walk(d.normalized().rotated(Vector3.UP,yaw)*dt*(2.85 if Input.is_key_pressed(KEY_SHIFT) else 1.73))
   eye.position.y=lerpf(eye.position.y,elev,1.-exp(-6.*dt))
   eye.fov=lerpf(eye.fov,zoom,1.-exp(-6.*dt))
  active=target() if team.focus<0 else ""
  remain-=dt
  expose(dt)
 ui()
func route_test():
 preset(3)
 # Exercise door picking with the same eye ray and state as a walking visitor.
 for j in [0,1]:
  var key="door" if j==0 else "meet"
  warp(Vector3(8.092,1.56,9.875) if j==0 else Vector3(8.177,1.56,5.156),door_pos(j,doors[j].rotation.y),59.)
  if target()!=key:push_error("Door picking failed on open "+key)
  act(target())
  update_doors(1.)
  if progress[j]!=0.:push_error("Door did not close "+key)
  warp(eye.position,door_pos(j,0.),59.)
  if target()!=key:push_error("Door picking failed on closed "+key)
  act(target())
  update_doors(1.)
  if progress[j]!=1.:push_error("Door did not open "+key)
 preset(3)
 for dest in [Vector2(13.52,11.347),Vector2(13.52,8.435),Vector2(11.861,8.435),Vector2(11.861,7.831),Vector2(11.861,8.435),Vector2(13.52,8.435),Vector2(13.52,5.079),Vector2(8.381,5.079),Vector2(8.381,9.891),Vector2(6.47,9.891),Vector2(5.787,9.891),Vector2(5.787,13.847),Vector2(4.122,13.847),Vector2(5.787,13.847),Vector2(5.787,9.891),Vector2(8.415,9.891),Vector2(8.415,5.153),Vector2(6.411,5.153),Vector2(5.486,5.153),Vector2(8.415,5.153),Vector2(17.406,5.153),Vector2(17.406,6.17),Vector2(17.406,5.153),Vector2(18.859,5.153),Vector2(13.52,5.153),Vector2(13.52,11.45),Vector2(13.338,13.317),Vector2(13.338,11.45),Vector2(12.49,11.45),Vector2(12.49,13.26),Vector2(10.154,13.26),Vector2(12.49,13.26),Vector2(12.49,11.45)]:
  var goal=Vector3(dest.x,eye.position.y,dest.y)
  walk(goal-eye.position)
  if eye.position.distance_to(goal)>.017:
   push_error("Blocked "+str(goal)+" stopped at "+str(eye.position))
   return
 print("Meeting threshold, private gallery, booth: PASS")
 print("Walk all zones: PASS")
 for j in [0,1]:
  var key="door" if j==0 else "meet"
  act(key)
  update_doors(1.)
  if not door_block(door_pos(j,0.),j,doors[j].rotation.y,.198):push_error("Door close "+key)
  act(key)
  update_doors(1.)
  if door_block(door_pos(j,0.),j,doors[j].rotation.y,.198):push_error("Door open "+key)
 for k in ["chair","conference","lounge","sofa","tea","visitorL","visitorR"]:
  act(k)
  if not sitting:push_error("Seat "+k)
  stand()
 for k in ["lamp","monitor","screen"]:
  act(k)
  if k!="lamp":
   var a="bosslcd" if k=="monitor" else "boardlcd"
   for n in ["bosslcd","boardlcd","display","lcd"]:
    if (mats[n].get_shader_parameter("display_on")==1.)!=(a==n):push_error("Device conflict "+n)
  act(k)
 # A guest must not be able to interact with the check-in desk through its back wall.
 warp(Vector3(8.451,1.56,10.986),Vector3(11.286,1.101,11.127),57.)
 if target()=="desk":push_error("Reception leaks through private gallery")
 warp(Vector3(12.465,1.56,10.986),Vector3(11.286,1.101,11.127),57.)
 if target()!="desk":push_error("Reception desk not reachable")
 act("conference")
 if target()!="screen":push_error("Boardroom presentation out of reach")
 stand()
 print("Doors, seats, devices: PASS")
func test():
 route_test()
 var lounge_view=spec.views[1]
 var b=spec.views[3]
 preset(1)
 var low=ev
 warp(pos(b[0]),pos(b[1]),b[2])
 for tick in range(75):expose(1./60.)
 var high=ev
 warp(pos(lounge_view[0]),pos(lounge_view[1]),lounge_view[2])
 for tick in range(75):expose(1./60.)
 if high-low<.18 or abs(ev-low)>.035:push_error("Exposure tracking failed")
 else:print("Exposure tracking: PASS ",snapped(low,.01)," -> ",snapped(high,.01)," -> ",snapped(ev,.01))
 lens.visible=false
 await RenderingServer.frame_post_draw
 lens.visible=true
 await RenderingServer.frame_post_draw
 var begin=Time.get_ticks_msec()
 for z in range(16):
  eye.rotate_y(.028)
  expose(.025)
  await RenderingServer.frame_post_draw
 print("View rotation, ms per frame: ", (Time.get_ticks_msec()-begin)/16.)
 var folder=ProjectSettings.globalize_path("user://checks")
 for a in OS.get_cmdline_user_args():
  if a.begins_with("--shots="):folder=a.substr(8)
 DirAccess.make_dir_recursive_absolute(folder)
 for i in 7:
  preset(i)
  print("EV ",snapped(ev,.01))
  print("Pose ",i+1," clear: ",(sitting or clear(eye.position)))
  for t in 4:await RenderingServer.frame_post_draw
  var error=get_viewport().get_texture().get_image().save_png(folder+"/%02d.png"%(i+1))
  if error!=OK:push_error("Screenshot failed")
 show_reception()
 if not clear(eye.position): push_error("Reception camera collision")
 for t in 4:await RenderingServer.frame_post_draw
 if get_viewport().get_texture().get_image().save_png(folder+"/Reception.png")!=OK:push_error("Reception capture failed")
 warp(Vector3(12.62,1.63,11.91),Vector3(9.53,2.208,10.367),33.)
 expose(0.,true)
 for t in 4:await RenderingServer.frame_post_draw
 if get_viewport().get_texture().get_image().save_png(folder+"/Sign.png")!=OK:push_error("Sign capture failed")
 for entry in [
  ["Turn",Vector3(13.664,1.476,10.107),Vector3(12.517,1.196,5.759),60.4],
  ["Wait",Vector3(12.569,1.311,9.623),Vector3(10.879,1.043,6.761),51.],
  ["WindowDesk",Vector3(8.99,1.41,3.637),Vector3(7.723,.904,2.065),64.],
  ["Flute",Vector3(12.48,1.536,8.784),Vector3(10.624,1.218,6.148),56.],
  ["Studio",Vector3(18.937,1.526,4.9),Vector3(9.3,1.161,3.176),58.],
  ["Junction",Vector3(10.485,1.56,4.774),Vector3(7.226,1.427,5.214),41.85],
  ["Gallery",Vector3(8.641,1.523,6.567),Vector3(7.99,1.348,10.673),62.],
  ["Door",Vector3(9.035,1.491,9.52),Vector3(7.226,1.295,9.411),73.],
  ["Inside",Vector3(6.575,1.551,9.996),Vector3(2.681,1.07,12.68),65.],
  ["Lounge",Vector3(12.137,1.476,10.012),Vector3(13.749,1.313,14.438),47.4],
  ["Evening",Vector3(13.21,1.56,6.176),Vector3(7.24,1.31,4.533),60.]]:
  warp(entry[1],entry[2],entry[3])
  if entry[0]=="Evening":
   dark=1.
   light()
  if not clear(eye.position): push_error("Extra pose blocked: "+entry[0])
  expose(0.,true)
  for t in 4:await RenderingServer.frame_post_draw
  if get_viewport().get_texture().get_image().save_png(folder+"/"+entry[0]+".png")!=OK:push_error("Route capture failed")
 preset(3)
 guide(true)
 for t in 4:await RenderingServer.frame_post_draw
 if get_viewport().get_texture().get_image().save_png(folder+"/Guide.png")!=OK:push_error("Guide capture failed")
 guide(false)
 print("FINISH SEVEN VIEWS")
 get_tree().quit()


# Optional, reproducible route. --route-bench -- disables input, not exposure or UI.
func bench_percentile(a:Array,fraction:float):
 return snappedf(a[clampi(ceili(a.size()*fraction)-1,0,a.size()-1)],.001)
func run_benchmark():
 var shots=[
  [0.,16.159,11.347,1.51,73.,-4.],[3.,13.52,11.347,1.56,64.,-6.],
  [5.,13.52,9.28,1.56,41.,-8.],[8.,13.52,5.08,1.56,2.,-4.],
  [10.,13.52,5.08,1.56,77.,-5.],[13.,8.42,5.08,1.56,92.,-4.],
  [15.,6.29,5.08,1.56,72.,-6.],[17.,5.46,5.08,1.56,25.,-6.],
  [19.,5.46,5.08,1.56,-85.,-2.],[21.,8.42,5.08,1.56,-127.,-4.],
  [22.,8.42,5.08,1.56,-178.,-4.],[25.,8.42,9.89,1.56,-211.,-5.],
  [26.,8.42,9.89,1.56,-268.,-6.],[29.,4.66,9.89,1.56,-268.,-8.],
  [32.,4.66,9.89,1.56,-183.,-7.],[34.,4.66,9.89,1.56,-168.,-8.],
  [37.,4.66,9.89,1.56,-321.,-9.],[40.,4.66,9.89,1.56,-447.,-5.],
  [43.,8.42,9.89,1.56,-425.,-5.],[44.,8.42,9.89,1.56,-360.,-2.],
  [47.,8.42,5.08,1.56,-365.,-5.],[49.,8.42,5.08,1.56,-448.,-6.],
  [52.,13.52,5.08,1.56,-476.,-6.],[53.,13.52,5.08,1.56,-538.,-4.],
  [57.,13.52,11.347,1.56,-577.,-6.],[60.,16.159,11.347,1.51,-647.,-4.]]
 var rid=get_viewport().get_viewport_rid()
 var timer=RenderingServer.has_method("viewport_set_measure_render_time") and RenderingServer.has_method("viewport_get_measured_render_time_gpu") and RenderingServer.has_method("viewport_get_measured_render_time_cpu")
 if timer:RenderingServer.call("viewport_set_measure_render_time",rid,true)
 var fast="--quick" in OS.get_cmdline_user_args()
 var rounds=3 if "--repeat" in OS.get_cmdline_user_args() else (1 if fast else 3)
 var duration=14. if fast else 60.
 var preheat=4. if fast else 30.
 var raw=[]
 print("ROUTE ",get_window().size," MSAA ",get_viewport().msaa_3d," timer ",timer," quick ",fast)
 for j in range(-1,rounds):
  var elapsed=0.
  var t0=Time.get_ticks_usec()
  var dt=.016
  var times=[]
  var calls=[]
  var triangles=[]
  var cpu=[]
  var gpu=[]
  var vram=[]
  var severe=0
  while elapsed < (preheat if j<0 else duration):
   var t=elapsed*60./(preheat if j<0 else duration)
   var i=0
   while i<shots.size()-2 and t>shots[i+1][0]:i+=1
   var a=shots[i]
   var b=shots[i+1]
   var f=(t-a[0])/(b[0]-a[0])
   var g=smoothstep(0.,1.,f)
   var goal=Vector3(lerpf(a[1],b[1],f),lerpf(a[3],b[3],f),lerpf(a[2],b[2],f))
   if i==0 and elapsed==0.:eye.position=goal
   walk(goal-eye.position)
   eye.position.y=goal.y
   if eye.position.distance_to(goal)>.03:
    push_error("Route obstructed at "+str(goal))
    get_tree().quit(1)
    return
   eye.rotation=Vector3(deg_to_rad(lerpf(a[5],b[5],g)),deg_to_rad(lerpf(a[4],b[4],g)),0.)
   eye.fov=61.
   update_doors(dt)
   active=target()
   expose(dt)
   await RenderingServer.frame_post_draw
   var t1=Time.get_ticks_usec()
   dt=(t1-t0)*.000001
   t0=t1
   elapsed+=dt
   times.append(dt*1000.)
   if dt>.03333333:severe+=1
   calls.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
   triangles.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
   vram.append(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))
   cpu.append(RenderingServer.call("viewport_get_measured_render_time_cpu",rid) if timer else 0.)
   gpu.append(RenderingServer.call("viewport_get_measured_render_time_gpu",rid) if timer else 0.)
  var row={"round":j+1,"frames":times.size(),"seconds":elapsed,"fps":snappedf(times.size()/elapsed,.01),"slow":severe}
  for pair in [["frame",times],["calls",calls],["tri",triangles],["cpu",cpu],["gpu",gpu],["video",vram]]:
   var data=pair[1]
   data.sort()
   row[pair[0]]=[bench_percentile(data,.5),bench_percentile(data,.95),bench_percentile(data,.99),data.back()]
  print("SAMPLE ",JSON.stringify(row))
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
