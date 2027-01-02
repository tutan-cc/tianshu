extends Node3D

# Every target below is in player space (metres), forward is -Z.
const SIZE:=1.61
const FLIP:=Basis(Vector3.UP,PI)
var rig:Skeleton3D
var model:Node3D
var bones:Dictionary={}
var bind_pose:Array[Transform3D]=[]
var cuffs:Array[MeshInstance3D]=[]
var lounge:=false
var mix_time:=0.
var clock:=0.
var walking:=0.
var touch:=0.
var touch_at:=Vector3.ZERO
var wrists:=[Vector3.ZERO,Vector3.ZERO]
var ankles:=[Vector3.ZERO,Vector3.ZERO]


func _ready()->void:
 model=preload("res://FirstPerson.scn").instantiate()
 add_child(model)
 model.rotation.y=PI
 model.scale=Vector3.ONE*SIZE
 rig=model.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
 for anim in model.find_children("*","AnimationPlayer",true,false):
  anim.active=false
 rig.reset_bone_poses()
 for side in 2:
  var band:=MeshInstance3D.new()
  var weave:=CylinderMesh.new()
  weave.top_radius=.032
  weave.bottom_radius=.034
  weave.height=.039
  weave.radial_segments=28
  var fabric:=ShaderMaterial.new()
  fabric.shader=preload("res://shenzhen_city/uboxing/athlete.gdshader")
  fabric.set_shader_parameter("evening",lounge)
  fabric.set_shader_parameter("dye",Vector3(.115,.144,.166))
  band.mesh=weave
  band.material_override=fabric
  add_child(band)
  cuffs.append(band)
 for i in rig.get_bone_count():
  bones[String(rig.get_bone_name(i))]=i
  bind_pose.append(rig.get_bone_global_rest(i))
 var hidden:=StandardMaterial3D.new()
 hidden.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
 hidden.albedo_color=Color(0,0,0,0)
 hidden.alpha_scissor_threshold=.5
 for node in model.find_children("*","MeshInstance3D",true,false):
  var item:=node as MeshInstance3D
  if item.name not in ["Body","pants","sandals","topcloth"]:
   _prepare_head(item)
   item.hide()
   continue
  item.extra_cull_margin=2.
  for k in item.mesh.get_surface_count():
   var mat:=item.mesh.surface_get_material(k) as StandardMaterial3D
   if mat==null:continue
   if mat.resource_name in ["Std_Skin_Head","Std_Eyelash"]:
    var head:=ShaderMaterial.new()
    head.shader=preload("res://shenzhen_city/uboxing/athlete.gdshader")
    head.set_shader_parameter("evening",lounge)
    head.set_shader_parameter("skin",true)
    head.set_shader_parameter("dye",Vector3(.79,.59,.475) if mat.resource_name=="Std_Skin_Head" else Vector3(.1,.06,.04))
    face_slots.append([item,k,head,hidden])
    item.set_surface_override_material(k,hidden)
    continue
   var cloth:=ShaderMaterial.new()
   cloth.shader=preload("res://shenzhen_city/uboxing/athlete.gdshader")
   var tones:={"pants":Vector3(.166,.196,.255),"topcloth":Vector3(.226,.402,.49),"sandals":Vector3(.12,.131,.142)}
   cloth.set_shader_parameter("evening",lounge)
   cloth.set_shader_parameter("skin",item.name=="Body")
   cloth.set_shader_parameter("dye",tones.get(String(item.name),Vector3(.79,.59,.475)))
   item.set_surface_override_material(k,cloth)

func _point(id:int)->Vector3:
 return model.position+FLIP*rig.get_bone_global_pose(id).origin*SIZE

func _orient(id:int,rotation:Basis)->void:
 var parent:=rig.get_bone_parent(id)
 var parent_basis:=rig.get_bone_global_pose(parent).basis.orthonormalized()
 var relative:=parent_basis.inverse()*FLIP.inverse()*rotation*FLIP*bind_pose[id].basis.orthonormalized()
 rig.set_bone_pose_rotation(id,relative.get_rotation_quaternion())

func _aim(a:int,b:int,axis:Vector3)->void:
 var rest_axis:=FLIP*(bind_pose[b].origin-bind_pose[a].origin)
 _orient(a,Basis(Quaternion(rest_axis.normalized(),axis.normalized())))

func _chain(a:int,b:int,c:int,goal:Vector3,pole:Vector3)->Vector3:
 var root:=_point(a)
 var upper:=SIZE*bind_pose[b].origin.distance_to(bind_pose[a].origin)
 var lower:=SIZE*bind_pose[c].origin.distance_to(bind_pose[b].origin)
 var axis:=(goal-root).normalized()
 var length_m:=clampf(root.distance_to(goal),absf(upper-lower)+.005,upper+lower-.001)
 var projection:=(upper*upper-lower*lower+length_m*length_m)/(2.*length_m)
 var bend:=sqrt(maxf(0.,upper*upper-projection*projection))
 var elbow:=root+axis*projection+pole.slide(axis).normalized()*bend
 _aim(a,b,elbow-root)
 _aim(b,c,root+axis*length_m-elbow)
 return _point(c)

func _curl(prefix:String,amount:float,side:float,pointing:bool)->void:
 for finger in ["Index","Mid","Ring","Pinky","Thumb"]:
  var angle:=amount*(.44 if finger=="Thumb" else 1.)
  if pointing and finger=="Index":angle=.04
  for k in range(1,4):
   var id:int=bones.get(prefix+finger+str(k),-1)
   if id<0:continue
   var rest:=rig.get_bone_rest(id).basis.orthonormalized()
   var axis:=bind_pose[id].basis.orthonormalized().inverse()*Vector3.BACK
   rig.set_bone_pose_rotation(id,(rest*Basis(axis,side*angle*(1.1 if k==2 else .82))).get_rotation_quaternion())

func reach(target:Vector3)->void:
 touch=.56
 touch_at=target

# Adapted from tutan-cc/building-map small-place 98a17dd, UBoxing.
var phase:=0.
var click:=0.
func pose(dt:float,velocity:Vector3,sitting:bool,desk:bool,private_room:bool,mouse:float)->void:
 clock+=dt
 touch=maxf(0.,touch-dt)
 click=maxf(0.,click-dt)
 var weight:=smoothstep(0.,.25,.56-touch)*smoothstep(0.,.26,touch)
 var motion:=clampf(velocity.length()/1.85,0.,1.)
 walking=move_toward(walking,motion,dt*8.) if !sitting else 0.
 phase+=dt*minf(velocity.length()*3.88,10.6)
 var bob:=walking*sin(phase*2.)*.011
 model.position=Vector3(.012*sin(phase)*walking,-.034+bob,.117)
 var lean:=.07+.012*sin(clock*2.8)+.12*weight
 if sitting:
  model.position=Vector3(0,-.398,-.052 if desk else .034)
  lean=.315 if desk else .07
 _orient(bones["Waist"],Basis(Vector3.RIGHT,-lean))
 _orient(bones["Spine02"],Basis(Vector3.UP,.12*walking*sin(phase))*Basis(Vector3.RIGHT,-lean))
 for j in 2:
  var prefix:="L_" if j==0 else "R_"
  var side:=float(j*2-1)
  var swing:=sin(phase+PI*j)
  var lift:=maxf(0.,-cos(phase+PI*j))
  var foot:=Vector3(side*.118,.064,.108)
  if sitting:foot=Vector3(side*.147,.064,-.408)
  else:
   foot-=velocity.normalized()*swing*.217*walking
   foot.y+=lift*.074*walking
  var ankle:int=bones[prefix+"Foot"]
  ankles[j]=_chain(bones[prefix+"Thigh"],bones[prefix+"Calf"],ankle,foot,Vector3(side*.12,.43 if sitting else 0.,-1))
  _orient(ankle,Basis(Vector3.RIGHT,-.31*walking*lift))
  var wrist:=Vector3(side*.245,.97+.07*absf(swing)*walking,-.095-swing*.175*walking)
  var direction:=Vector3(-side*.13,-.91,-.39).normalized()
  var curl:=.32
  var pointing:=false
  if desk:
   var travel:=.05 if private_room else 0.
   var tap:=sin(click*PI/.18)
   wrist=Vector3(-.15 if j==0 else .279+mouse*.021,.859-(tap*.009 if j==1 else 0.),-.52-travel)
   direction=Vector3(.09,-.08,-1.).normalized()
   curl=.23 if j==0 else .26+.075*tap
  elif sitting:
   wrist=Vector3(side*.132,.585,-.229)
   direction=Vector3(-side*.19,-.32,-1.).normalized()
   curl=.14
  elif j==1 and weight>0.:
   var local:=to_local(touch_at)
   var line:=(local-Vector3(.16,1.4,0)).normalized()
   wrist=wrist.lerp(local-line*.16,weight)
   direction=direction.lerp(line,weight).normalized()
   pointing=true
   curl=.74
  var hand:int=bones[prefix+"Hand"]
  wrists[j]=_chain(bones[prefix+"Upperarm"],bones[prefix+"Forearm"],hand,wrist,Vector3(side*.5,-1.,.64))
  var palm_up:=(Vector3.UP if sitting else Vector3(side,.12,0)).slide(direction).normalized()
  var x:=direction*side
  _orient(hand,Basis(x,palm_up,x.cross(palm_up)))
  var along:Vector3=(wrists[j]-_point(bones[prefix+"Forearm"])).normalized()
  cuffs[j].position=wrists[j]-along*.018
  cuffs[j].basis=Basis(Quaternion(Vector3.UP,along))
  _curl(prefix,curl,side,pointing)
var head_parts:Array[MeshInstance3D]=[]
var face_slots:Array=[]

func show_head(enabled:bool)->void:
 for part in head_parts:part.visible=enabled
 for slot in face_slots:
  slot[0].set_surface_override_material(slot[1],slot[2] if enabled else slot[3])

func _prepare_head(item:MeshInstance3D)->void:
 if item.name in ["TearLine","EyeOcclusion"]:return
 head_parts.append(item)
 item.extra_cull_margin=2.
 for k in item.mesh.get_surface_count():
  var src:=item.mesh.surface_get_material(k) as StandardMaterial3D
  if not src:continue
  var mat:=src.duplicate() as StandardMaterial3D
  mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
  if item.name=="Eye":
   mat.albedo_color=Color("#b7a8a0")
   if "Cornea" in src.resource_name:
    mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
    mat.albedo_color=Color(1,1,1,.07)
  elif item.name in ["Hair_Shape","Space_bun_B","Scalp_Male"]:
   mat.albedo_color=Color("#31221d")
   mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
   mat.alpha_scissor_threshold=.29
   mat.cull_mode=BaseMaterial3D.CULL_DISABLED
  else:mat.albedo_color=Color("#684e42")
  item.set_surface_override_material(k,mat)
