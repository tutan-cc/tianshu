extends Node3D
const Body=preload("res://shenzhen_city/uboxing/first_person.gd")
var actor
var sc
var cam:Camera3D
var game:int
var previous=Vector3.ZERO
var was_seated=false
var facing=0.
var mood=0.
var evening=false
var grade=ShaderMaterial.new()
var night_parts=[]
var layer
var plate
var enabled=true
var tick=0.
func start(owner_scene,index):
 name="StudioPlayer"
 game=index
 sc=owner_scene
 sc.add_child(self)
 process_priority=85
 layer=CanvasLayer.new()
 layer.layer=0
 add_child(layer)
 var screen=ColorRect.new()
 screen.mouse_filter=Control.MOUSE_FILTER_IGNORE
 screen.material=grade
 grade.shader=preload("res://StudioGrade.gdshader")
 grade.set_shader_parameter("style",index)
 layer.add_child(screen)
 screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 call_deferred("attach")
func attach():
 cam=get_viewport().get_camera_3d()
 if cam==null:return
 previous=cam.global_position
 if game==2:
  var brand=Label3D.new()
  brand.text="A T E L I E R    /    B E S P O K E"
  brand.font_size=78
  brand.pixel_size=.0021
  brand.outline_size=1
  brand.modulate=Color("#f9dfb6")
  brand.position=Vector3(0,2.944,12.26)
  add_child(brand)
 actor=Body.new()
 add_child(actor)
 for mesh in actor.find_children("*","MeshInstance3D",true,false):
  mesh.layers=2
  mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  for k in mesh.mesh.get_surface_count():
   var mat=mesh.get_active_material(k)
   if mat is ShaderMaterial and not mat in night_parts:night_parts.append(mat)
 cam.set_cull_mask_value(2,true)
 if game!=4:
  var quad=QuadMesh.new()
  quad.size=Vector2(2,2)
  plate=MeshInstance3D.new()
  plate.mesh=quad
  plate.layers=2
  plate.position.z=-.32
  plate.extra_cull_margin=200
  plate.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  plate.material_override=ShaderMaterial.new()
  plate.material_override.shader=preload("res://Contact.gdshader")
  plate.material_override.render_priority=8
  cam.add_child(plate)
func toggle():
 evening=!evening
func _input(e):
 if e is InputEventKey and e.pressed and not e.echo:
  if e.keycode==KEY_N:toggle()
  if e.keycode==KEY_F7 and plate:plate.visible=!plate.visible
  if e.keycode==KEY_F6:enabled=!enabled
func touch_at(point):
 if actor and cam and cam.global_position.distance_to(point)<1.18:
  actor.reach(point)
func touch():
 if actor and cam:actor.reach(cam.global_position+cam.global_basis*Vector3(.076,-.245,-.68))
func _process(dt):
 if !actor or !cam:return
 var sitting=false
 var desk=false
 var skip=false
 var dim=evening
 match game:
  0:skip=sc.paused
  1:
   sitting=sc.seat>=0
   skip=sc.mode!=""
   dim=dim or !sc.lights
  2:skip=sc.stage>=0
  3:
   skip=sc.seated or sc.atdesk
   if sc.seatroom>=0:dim=dim or sc.low[sc.seatroom]
  4:
   sitting=sc.sitting
   desk=sitting and cam.position.x<7.31 and cam.position.z>11.7
   dim=dim or sc.dark>.5
 var mag=move_toward(mood,float(evening)*(1.-.74*sc.dark),dt*1.8)
 if mag!=mood:
  mood=mag
  grade.set_shader_parameter("late",mood)
 var now=cam.global_position
 var velocity=(now-previous)/maxf(.001,dt)
 previous=now
 velocity.y=0
 if velocity.length()>6.:velocity=Vector3.ZERO
 var forward=-cam.global_basis.z
 var yaw=atan2(-forward.x,-forward.z)
 if !sitting or !was_seated:facing=yaw
 was_seated=sitting
 var down=-forward.y
 actor.visible=enabled and !skip and (down>.545 or actor.touch>0. or sitting)
 if !actor.visible:
  actor.touch=maxf(0.,actor.touch-dt)
  return
 tick+=dt
 if tick<.022 and velocity.length_squared()<.0001 and actor.touch<=0.:return
 actor.rotation.y=facing
 var setback=.12 if sitting else .027
 if desk:setback=.18
 actor.position=Vector3(now.x,0.,now.z)+actor.basis.z*setback
 if sitting:actor.position.y=clampf(now.y-1.19,-.045,.08)
 if dim!=actor.lounge:
  actor.lounge=dim
  for m in night_parts:m.set_shader_parameter("evening",dim)
 actor.pose(minf(.08,tick),actor.basis.inverse()*velocity,sitting,desk,desk,clampf(wrapf(yaw-facing,-PI,PI),-.3,.3))
 tick=0.
