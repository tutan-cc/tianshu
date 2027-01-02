extends Node3D
const ROOM = preload("res://Room.glb")
var player := CharacterBody3D.new()
var eyes := Camera3D.new()
var room: Node3D
var washer: Node3D
var panel: Node3D
var closet: Node3D
var light: OmniLight3D
var last_dim := 0.
var flow: Node3D
var clean_view := false
var led: MeshInstance3D
var opened := [false,false,false,false,false]
var amount := [0.,0.,0.,0.,0.]
var active := -1
var paused := false
var hint: Label
var dot: Label
var guide: Panel
var place: Label
var toast: Label
var delay := 0.
var seen := {}
var celebrated := false
var surfaces := {}
var ui := CanvasLayer.new()
var font := SystemFont.new()
const TITLES = ["洗衣机门","卧室移门","衣柜","卫生间灯","厨房水龙头"]
const KEYS = ["打开","关上","拉开","关掉","打开"]
const OPPOSITE = ["关上","拉开","关上","打开","关闭"]
func attach(parent,node,pos):
 parent.add_child(node)
 node.position=pos
 return node
func solid(parent,p,d,id=-1,block=true):
 var body=StaticBody3D.new()
 attach(parent,body,p)
 body.collision_layer=1 if block else 2
 body.set_meta("action",id)
 var cs=CollisionShape3D.new()
 cs.shape=BoxShape3D.new()
 cs.shape.size=d
 body.add_child(cs)
 return body
func item(parent,p,d,c,round_shape=false):
 var m=MeshInstance3D.new()
 if round_shape:
  m.mesh=CylinderMesh.new()
  m.mesh.top_radius=d.x*.5
  m.mesh.bottom_radius=d.x*.5
  m.mesh.height=d.y
 else:
  m.mesh=BoxMesh.new()
  m.mesh.size=d
 var a=StandardMaterial3D.new()
 a.albedo_color=c
 a.roughness=.42
 m.material_override=a
 return attach(parent,m,p)
func lamp(p,power,radius,c,shadows=false):
 var n=OmniLight3D.new()
 n.light_color=c
 n.light_energy=power*.32
 n.omni_range=radius
 n.omni_attenuation=1.15
 n.shadow_enabled=shadows
 n.shadow_bias=.048
 n.shadow_normal_bias=.42
 return attach(self,n,p)
var mirror_view:SubViewport
var mirror_cam:Camera3D
var mirror_face:MeshInstance3D
func make_mirror(obj):
 mirror_face=obj
 mirror_view=SubViewport.new()
 mirror_view.size=Vector2i(512,416)
 mirror_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
 add_child(mirror_view)
 mirror_cam=Camera3D.new()
 mirror_view.add_child(mirror_cam)
 mirror_cam.cull_mask=1
 mirror_cam.current=true
 obj.layers=2
 var mat=ShaderMaterial.new()
 var sh=Shader.new()
 sh.code="""shader_type spatial;
render_mode unshaded,cull_disabled;
uniform sampler2D reflected:filter_linear,repeat_disable;
varying vec2 coord;
void vertex(){
 vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 coord=vec2(.5+(p.x-2.596)/.851,.5-(p.y-1.539)/.69144);
}
void fragment(){
 ALBEDO=texture(reflected,coord).rgb*vec3(.91,.929,.94)+.019;
}"""
 mat.shader=sh
 mat.set_shader_parameter("reflected",mirror_view.get_texture())
 obj.material_override=mat
# Conservative frustum test against the mirror plus a 4 cm guard.
var mirror_pos=Vector3.INF
var mirror_state=[]
var mirror_updates=0
func tap_in_mirror(p):
 # Bound the running water in the virtual camera projection on z = -0.158.
 var eye=Vector3(p.x,p.y,-.316-p.z)
 var center=Vector3(.312,.963,-.881)
 var q=eye.lerp(center,(-.158-eye.z)/(center.z-eye.z))
 return abs(q.x-2.596)<.50 and abs(q.y-1.539)<.58
func mirror_visible(p):
 if p.z< -2.68 or p.z> -.21:return false
 if p.x<1.70:
  var cross_min=lerpf(p.z,-.158,(1.78-p.x)/(3.065-p.x))
  var cross_max=lerpf(p.z,-.158,(1.78-p.x)/(2.126-p.x))
  if cross_min>-.69 or cross_max< -1.724:return false
 for plane in eyes.get_frustum():
  var safety=.469*absf(plane.normal.x)+.39*absf(plane.normal.y)+.02
  if plane.distance_to(Vector3(2.596,1.539,-.158))>safety:return false
 return true
func _process(_dt):
 if not mirror_cam:return
 var p=eyes.global_position
 if not mirror_visible(p):
  mirror_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
  mirror_pos=Vector3.INF
  return
 # An off-axis planar reflection depends on the eye position, not the look direction.
 var state=[amount[0],amount[1],amount[2],amount[3],opened[4]]
 if p.distance_squared_to(mirror_pos)<.00000004 and mirror_state==state and !(opened[4] and tap_in_mirror(p)):return
 mirror_pos=p
 mirror_state=state
 mirror_cam.position=Vector3(p.x,p.y,-.316-p.z)
 var dist=-.158-p.z
 mirror_cam.set_frustum(.69144,Vector2(2.596-p.x,1.539-p.y),dist+.003,9.)
 mirror_view.render_target_update_mode=SubViewport.UPDATE_ONCE
 mirror_updates+=1
func materialize():
 var glass_shader=Shader.new()
 glass_shader.code=load("res://Interior.gdshader").code.replace("render_mode unshaded, cull_disabled;","render_mode unshaded, cull_back, blend_mix;").replace("vec3 result=pow","ALPHA=.41+.32*f; vec3 result=pow")
 var keys=["哑黑","浅橡木","不锈钢","乳胶漆","地垫绒面","床体","床头灯罩","柔白","棉被","洗护","深灰床单","灯面","灰砖","灰缝","灰色卫衣","灰色石纹","玻璃绿","背板","茶色玻璃","软包","遮光布","酒红","银镜","镜面铬","陶瓷","黑玻璃"]
 var colors=["1d1c20","d6b48c","aaaeb4","e0dedb","bda68e","ad8866","ffbb62","efeee9","f4f1de","192733","464248","fffaff","c2c2c6","626260","8f8e94","b1b1b4","a8c8b4","c4bcae","191c21","b3a58c","797870","941826","a0a1a7","b7babd","fafafa","181c23"]
 for obj in room.find_children("*","MeshInstance3D",true,false):
  var old=obj.mesh.surface_get_material(0)
  var k=keys.find(old.resource_name)
  if k<0:
   print("Unknown ",old.resource_name)
   continue
  var dyn=not obj.name.begins_with("Baked")
  var idx=k+100*int(dyn)
  if not surfaces.has(idx):
   var a=ShaderMaterial.new()
   a.shader=glass_shader if k==18 else preload("res://Interior.gdshader")
   a.set_shader_parameter("kind",k)
   a.set_shader_parameter("timber_orm",preload("res://StudioWood.png"))
   a.set_shader_parameter("tile_orm",preload("res://StudioTile.png"))
   a.set_shader_parameter("stone_orm",preload("res://StudioStone.png"))
   a.set_shader_parameter("brushed",preload("res://metal.png"))
   a.set_shader_parameter("dynamic_part",dyn)
   var c=Color(colors[k])
   a.set_shader_parameter("paint",Vector3(c.r,c.g,c.b))
   a.set_shader_parameter("grain",preload("res://Grain.png"))
   a.set_shader_parameter("baked",preload("res://Bounce.png"))
   a.set_shader_parameter("entry",preload("res://Probe0.png"))
   a.set_shader_parameter("bath",preload("res://Probe1.png"))
   a.set_shader_parameter("bed",preload("res://Probe2.png"))
   surfaces[idx]=a
  obj.material_override=surfaces[idx]
  if k==22:make_mirror(obj)
  obj.lod_bias=(2.4 if k in [14,20] else 1.5) if obj.name.begins_with("Tailored") else (.92 if k==8 else 100.)
  obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func build():
 room=ROOM.instantiate()
 room.add_child(preload("res://SoftGoods.glb").instantiate())
 add_child(room)
 washer=room.find_child("WasherHinge",true,false)
 panel=room.find_child("SlidePanel",true,false)
 closet=room.find_child("ClosetLeaf",true,false)
 materialize()
 var we=WorldEnvironment.new()
 var env=Environment.new()
 we.environment=env
 env.background_mode=Environment.BG_COLOR
 env.background_color=Color("949fa9")
 env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 env.ambient_light_color=Color("ffefe1")
 env.ambient_light_energy=.21
 env.tonemap_mode=Environment.TONE_MAPPER_LINEAR
 env.tonemap_exposure=1.0
 add_child(we)
 lamp(Vector3(1.18,2.39,-1.21),1.22,3.3,Color("fff1db"))
 lamp(Vector3(.415,1.52,-.92),.19,1.29,Color("fff1d9"),false)
 lamp(Vector3(1.8,2.47,-4.23),2.25,4.95,Color("fff9ee"))
 lamp(Vector3(2.74,.83,-3.96),.58,1.23,Color("ffad5a"),false)
 light=lamp(Vector3(2.685,2.47,-1.17),1.88,3.6,Color("f2f8ff"))
 # Simple walkable envelope; dimensions in metres, north is -Z.
 for q in [[1.82,-.08,-3.42,4,.16,7.2],[-.06,1.37,-3.42,.12,2.75,7],[3.65,1.37,-3.42,.1,2.75,7],[1.825,1.37,0,3.7,2.75,.1],[1.83,1.37,-6.45,3.7,2.75,.09],[2.72,1.37,-2.26,1.92,2.75,.14],[1.78,1.37,-.373,.15,2.75,.75],[1.78,1.37,-1.946,.15,2.75,.568],[.445,1.13,-2.314,.85,2.26,.032],[.316,.45,-.86,.63,.9,1.06],[.17,2.1,-.88,.34,.87,1.08],[.33,1.21,-.21,.69,2.42,.42],[.29,1.54,-1.654,.56,.26,.68],[2.605,.65,-.298,.95,1.3,.59],[3.43,1.24,-.55,.48,2.48,.34],[3.4,.81,-1.56,.39,1.62,1.12],[3.4,.59,-.99,.38,1.18,.42],[.274,.43,-3.61,.55,.86,1.47],[.316,1.19,-5.24,.632,2.38,1.8],[.66,1.18,-5.46,.059,2.36,1.31],[2.38,.35,-5.08,2.23,.7,1.67],[3.41,.72,-5.08,.4,1.44,1.69],[2.97,.33,-4,.56,.66,.52],[2.85,.42,-3.066,.85,.84,1.17]]:
  solid(self,Vector3(q[0],q[1],q[2]),Vector3(q[3],q[4],q[5]))
 solid(self,Vector3(.31,.45,-1.667),Vector3(.582,.89,.613),0)
 solid(washer,Vector3(0,0,.209),Vector3(.078,.426,.425),0)
 solid(panel,Vector3(0,0,0),Vector3(.839,2.3,.053),1)
 solid(closet,Vector3(.08,0,0),Vector3(.075,2.34,.44),2)
 solid(self,Vector3(.217,1.082,-.874),Vector3(.456,.417,.383),4,false)
 solid(self,Vector3(1.78,1.32,-1.857),Vector3(.26,.235,.215),3,false)
 solid(self,Vector3(2.61,2.62,-1.188),Vector3(.48,.22,.48),3,false)
 for xx in [1.69,1.87]:
  item(self,Vector3(xx,1.32,-1.857),Vector3(.028,.142,.103),Color("f8f3de"))
  item(self,Vector3(xx,1.32,-1.857),Vector3(.035,.107,.078),Color("d8d6cf"))
 led=item(self,Vector3(1.67,1.348,-1.857),Vector3(.009,.009,.028),Color("83d4ad"))
 var tap_base=item(self,Vector3(.323,.778,-.825),Vector3(.055,.004,.055),Color("353c3e"),true)
 tap_base.material_override.metallic=.58
 flow=attach(self,Node3D.new(),Vector3(.312,.963,-.881))
 var stream=item(flow,Vector3.ZERO,Vector3(.014,.382,.014),Color(.56,.85,1,.85),true)
 stream.material_override.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 flow.hide()
 for i in 10:
  var drop=item(flow,Vector3.ZERO,Vector3(.009,.022,.009),Color("c6edfb"),true)
  drop.position=Vector3(sin(i*13)*.033,-.187,cos(i*13)*.04)
 var drum_lamp=lamp(Vector3(.52,.398,-1.667),.022,.315,Color("d4e0eb"),false)
 drum_lamp.name="DrumLight"
 for j in 2:
  var disk=item(self,Vector3(.285+j*.291,.403,-1.667),Vector3(.32 if j==0 else .36,.018,.35),Color("363941"),true)
  disk.rotation.z=PI/2
  if j==1:
   disk.mesh=TorusMesh.new()
   disk.mesh.inner_radius=.154
   disk.mesh.outer_radius=.19
 for j in 12:
  var a=j*TAU/12
  item(self,Vector3(.426,.403+.154*cos(a),-1.667+.154*sin(a)),Vector3(.25,.012,.012),Color("979ea3"))

func label(text,pos,size,px,align=HORIZONTAL_ALIGNMENT_LEFT,parent=ui):
 var l=Label.new()
 parent.add_child(l)
 l.position=pos
 l.size=size
 l.text=text
 l.horizontal_alignment=align
 l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 l.add_theme_font_override("font",font)
 l.add_theme_font_size_override("font_size",px)
 l.add_theme_color_override("font_shadow_color",Color(0,0,0,.86))
 l.add_theme_constant_override("shadow_outline_size",4)
 l.mouse_filter=Control.MOUSE_FILTER_IGNORE
 return l
func hud():
 add_child(ui)
 font.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","SimHei"])
 place=label("",Vector2(30,22),Vector2(540,50),20)
 dot=label("·",Vector2.ZERO,Vector2(40,40),37,HORIZONTAL_ALIGNMENT_CENTER)
 hint=label("",Vector2.ZERO,Vector2(420,46),20,HORIZONTAL_ALIGNMENT_CENTER)
 toast=label("",Vector2.ZERO,Vector2(640,50),18,HORIZONTAL_ALIGNMENT_CENTER)
 for l in [hint,place,toast]:
  var back=StyleBoxFlat.new()
  back.bg_color=Color(.029,.052,.05,.78)
  back.set_corner_radius_all(10)
  l.add_theme_stylebox_override("normal",back)
 place.size=Vector2(185,41)
 place.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 hint.size=Vector2(252,42)
 guide=Panel.new()
 ui.add_child(guide)
 var style=StyleBoxFlat.new()
 style.bg_color=Color(.038,.075,.079,.93)
 style.set_corner_radius_all(16)
 guide.add_theme_stylebox_override("panel",style)
 guide.size=Vector2(462,316)
 label("归处   /   25 ㎡",Vector2(34,23),Vector2(386,50),26,0,guide).modulate=Color("ffd095")
 label("W A S D       移动      ·      鼠标转向",Vector2(34,83),Vector2(400,36),18,0,guide)
 label("左键或 E     操作准星对准的物品",Vector2(34,120),Vector2(396,36),18,0,guide)
 label("R  入口     H  隐藏界面     F11  全屏     Q  退出",Vector2(34,157),Vector2(420,36),17,0,guide)
 label("可以试试洗衣机、移门、衣柜、水龙头和灯。",Vector2(34,204),Vector2(420,32),16,0,guide).modulate=Color("becdc9")
 label("点击继续    /    Esc",Vector2(34,251),Vector2(390,38),19,0,guide).modulate=Color("ffd095")
 guide.hide()
 get_viewport().size_changed.connect(layout)
 layout()
func layout():
 var mid=get_viewport().get_visible_rect().size*.5
 guide.position=mid-guide.size*.5
 dot.position=mid-dot.size*.5
 hint.position=mid+Vector2(-126,112)
 toast.position=Vector2(mid.x-320,mid.y*2-77)
func say(t):
 toast.text=t
 delay=3.3
func reset():
 player.position=Vector3(1.482,.012,-.385)
 player.rotation.y=deg_to_rad(32)
 eyes.rotation.x=deg_to_rad(-18)
 player.velocity=Vector3.ZERO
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
 studio.start(self,0)
 build()
 add_child(player)
 var cs=CollisionShape3D.new()
 cs.shape=CapsuleShape3D.new()
 cs.shape.radius=.181
 cs.shape.height=1.674
 attach(player,cs,Vector3(0,.84,0))
 attach(player,eyes,Vector3(0,1.488,0))
 eyes.near=.023
 eyes.far=32
 eyes.fov=70
 eyes.current=true
 hud()
 reset()
 Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
 say("点击画面开始    ·    WASD 移动    ·    左键互动    ·    Esc 帮助")
func menu(v):
 paused=v
 guide.visible=v
 dot.visible=not v
 hint.visible=not v and active>=0
 toast.visible=not v
 Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if v or !pointer_active else Input.MOUSE_MODE_CAPTURED
func _notification(what):
 if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
  release_pointer()
  if not DisplayServer.get_name()=="headless":menu(true)
func _input(e):
 if e is InputEventKey and e.pressed and !e.echo and e.keycode==KEY_F8:
  quality_tier=(quality_tier+1)%3
  adjust_quality()
  get_window().title=ProjectSettings.get_setting("application/config/name")+"   /   "+str([720,900,1080][quality_tier])+"p"
  return
 var click=e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT
 if e is InputEventKey and e.pressed and not e.echo:
  match e.keycode:
   KEY_ESCAPE:
    menu(not paused)
    return
   KEY_Q:
    if paused:get_tree().quit()
   KEY_H:
    clean_view=not clean_view
    place.visible=not clean_view
   KEY_F11:
    var full=DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN
    DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
   KEY_1,KEY_2:
    var rail=e.keycode==KEY_1
    var target_point=Vector3(1.93,2.16,-5.894) if rail else Vector3(2.36,.78,-5.076)
    player.position=Vector3(1.46,.01,-3.79) if rail else Vector3(1.20,.01,-3.28)
    player.velocity=Vector3.ZERO
    var direction=(target_point-eyes.global_position).normalized()
    player.rotation.y=atan2(-direction.x,-direction.z)
    eyes.rotation=Vector3(asin(direction.y),0,0)
    eyes.fov=39. if rail else 61.
    menu(false)
    return
   KEY_R:
    eyes.fov=70
    reset()
    menu(false)
   KEY_E:click=true
 if click and e is InputEventMouseButton and not pointer_active:
  capture_pointer()
  menu(false)
  return
 if paused:
  if click:menu(false)
  return
 if e is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
  var motion=e.screen_relative if e.screen_relative!=Vector2.ZERO else e.relative
  player.rotate_y(-motion.x*.0021)
  eyes.rotation.x=clamp(eyes.rotation.x-motion.y*.0021,-1.47,1.36)
 if click:interact()
var last_hit=Vector3.ZERO
func pick():
 var p=eyes.global_position
 var ray=PhysicsRayQueryParameters3D.create(p,p-eyes.global_basis.z*2.24,3,[player.get_rid()])
 var hit=get_world_3d().direct_space_state.intersect_ray(ray)
 if hit.is_empty():return -1
 last_hit=hit.position
 return hit.collider.get_meta("action",-1)
func blocked(id):
 var p=player.position
 if id==1:return abs(p.z+2.23)<.24 and p.x<1.96
 if id==0:return Vector2(p.x-.635,p.z+1.876).length()<.609 and p.z> -2.104
 if id==2:return p.x<.92 and abs(p.z+4.796)<.63
 return false
func interact():
 var id=pick()
 if id<0:return
 if blocked(id):
  say("请后退一步，给门留出空间")
  return
 studio.touch_at(last_hit)
 opened[id]=not opened[id]
 seen[id]=true
 if seen.size()==5 and not celebrated:
  celebrated=true
  say("五处互动都已体验，可以继续自由探索")
func update_parts(dt):
 for i in 5:
  var target=1.0 if opened[i] else 0.0
  if i<3 and amount[i]!=target and blocked(i):continue
  amount[i]=move_toward(amount[i],target,dt/(.13 if i>=3 else .76))
 get_node("DrumLight").light_energy=.006*amount[0]
 washer.rotation.y=1.42*smoothstep(0,1,amount[0])
 panel.position.x=.442+.881*smoothstep(0,1,amount[1])
 closet.position.z=-4.571-.443*smoothstep(0,1,amount[2])
 light.light_energy=.602*(1-amount[3])
 if not is_equal_approx(last_dim,float(amount[3])):
  last_dim=amount[3]
  for a in surfaces.values():a.set_shader_parameter("dim",last_dim)
 led.material_override.albedo_color=Color("ec9653") if opened[3] else Color("83d4ad")
 flow.visible=opened[4]
 if flow.visible:
  for i in range(1,flow.get_child_count()):
   flow.get_child(i).position.y=-.19+.038*abs(sin(Time.get_ticks_msec()*.012+i*5.3))
func _physics_process(dt):
 if paused:return
 var dx=int(Input.is_physical_key_pressed(KEY_D))-int(Input.is_physical_key_pressed(KEY_A))
 var dz=int(Input.is_physical_key_pressed(KEY_S))-int(Input.is_physical_key_pressed(KEY_W))
 if dx!=0 or dz!=0:eyes.fov=70.
 var vec=player.basis*Vector3(dx,0,dz).normalized()*1.42 if pointer_active else Vector3.ZERO
 player.velocity=player.velocity.move_toward(vec,dt*10)
 player.velocity.y=-.4
 player.move_and_slide()
 update_parts(dt)
 active=pick()
 dot.visible=not clean_view
 toast.visible=not clean_view
 hint.visible=active>=0 and not clean_view
 dot.text="•" if active>=0 else "·"
 dot.modulate=Color("ffcb7c") if active>=0 else Color.WHITE
 hint.text="左键    "+(OPPOSITE[active] if opened[active] else KEYS[active])+TITLES[active] if active>=0 else ""
 delay-=dt
 toast.modulate.a=clamp(delay*3,0,1)
 var p=player.position
 var zone="卧室" if p.z< -2.228 else ("独卫" if p.x>1.78 else "玄关厨房")
 place.text=zone+"    /    "+str(min(seen.size(),5))+" · 5"



var pointer_active=false
func capture_pointer():
 if get_window().has_focus() and not OS.get_cmdline_user_args().has("--no-capture"):
  pointer_active=true
  Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
func release_pointer():
 pointer_active=false
 Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
