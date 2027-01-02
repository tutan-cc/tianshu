extends RefCounted
# Reflect only layer 4. No recursion, avatars, player arms or transparent floor copies.
const MESH_SHADER=preload("res://pbr/Proxy.gdshader")
const FILTER=preload("res://pbr/Filter.gdshader")
const MASK=8
var vp:SubViewport
var camera:Camera3D
var floor_mat:ShaderMaterial
var room_materials=[]
var proxies=[]
var buffers={}
var changes=0
var quality=1
var last_state=[]
var ready=false
func build_buffers():
 var table=JSON.parse_string(FileAccess.get_file_as_string("res://pbr/light/planar.json"))
 var source=FileAccess.open("res://pbr/light/planar.dat",FileAccess.READ)
 if not source or not table:
  push_error("Missing planar reflection geometry")
  return
 for key in table:
  var d=table[key]
  source.seek(int(d[0]))
  var nv=int(d[1])
  var pos=source.get_buffer(12*nv).to_float32_array()
  var tint=source.get_buffer(16*nv).to_float32_array()
  var positions=PackedVector3Array()
  var colors=PackedColorArray()
  positions.resize(nv)
  colors.resize(nv)
  for i in nv:
   positions[i]=Vector3(pos[3*i],pos[3*i+1],pos[3*i+2])
   colors[i]=Color(tint[4*i],tint[4*i+1],tint[4*i+2])
  var data=[]
  data.resize(Mesh.ARRAY_MAX)
  data[Mesh.ARRAY_VERTEX]=positions
  data[Mesh.ARRAY_COLOR]=colors
  data[Mesh.ARRAY_INDEX]=source.get_buffer(4*int(d[2])).to_int32_array()
  var geometry=ArrayMesh.new()
  geometry.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
  buffers[key]=geometry
 source.close()
func proxy(source,material):
 if not buffers.has(str(source.name)):return
 var mesh=MeshInstance3D.new()
 mesh.name="ReflectionOnly"
 # The actual display is only 270 triangles. Sharing it keeps the current program and its UVs.
 if source.name=="Television":
  mesh.mesh=source.mesh
  material=source.get_surface_override_material(0)
 else:
  mesh.mesh=buffers[str(source.name)]
 mesh.layers=MASK
 mesh.material_override=material
 mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 source.add_child(mesh)
 proxies.append(mesh)

func start(sc,mat):
 floor_mat=mat
 sc.eye.cull_mask&=~MASK
 build_buffers()
 var base=ShaderMaterial.new()
 base.shader=MESH_SHADER
 for obj in sc.site.get_children():proxy(obj,base)
 for room in sc.rooms:
  var m=base.duplicate()
  for obj in room.get_children():proxy(obj,m)
  room_materials.append(m)
 vp=SubViewport.new()
 vp.name="ReflectedRoom"
 vp.world_3d=sc.get_world_3d()
 vp.render_target_update_mode=SubViewport.UPDATE_DISABLED
 vp.disable_3d=false
 vp.handle_input_locally=false
 vp.gui_disable_input=true
 sc.add_child(vp)
 camera=Camera3D.new()
 camera.cull_mask=MASK
 camera.near=.045
 camera.far=27.
 vp.add_child(camera)
 camera.current=true
 var layer=CanvasLayer.new()
 vp.add_child(layer)
 var blur=ColorRect.new()
 blur.mouse_filter=Control.MOUSE_FILTER_IGNORE
 blur.material=ShaderMaterial.new()
 blur.material.shader=FILTER
 layer.add_child(blur)
 blur.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 floor_mat.set_shader_parameter("mirror_tex",vp.get_texture())
 ready=true
 set_quality(1)
 print("PLANAR ready | ",proxies.size()," batches / ",buffers.size()," shared meshes")
func set_quality(value):
 quality=value
 last_state=[]
 if not ready:return
 if quality>0:vp.size=Vector2i(320,180) if quality==1 else Vector2i(512,288)
 floor_mat.set_shader_parameter("pixel",Vector2.ONE/Vector2(vp.size))
 floor_mat.set_shader_parameter("reflection_gain",1. if quality>0 else 0.)
 if quality==0:vp.render_target_update_mode=SubViewport.UPDATE_DISABLED
func update(sc):
 if not ready:return
 var light=Vector3.ONE
 var state=[sc.eye.global_transform,sc.eye.fov,sc.autoslide,sc.selected,sc.shoes]
 for i in 3:
  light[i]=.466 if sc.low[i] else 1.
  state.append(light[i])
  state.append(sc.degrees[i])
  state.append(sc.fittings[i].visible)
  state.append(sc.tv_set[i])
 for lid in sc.lock_btn:state.append(lid.rotation.y)
 # Only the breathing guide is an animated screen. Refresh its soft reflection at 8 Hz nearby.
 var active_room=sc.inroom(sc.eye.global_position)
 if quality>0 && active_room>=0 && sc.tv_set[active_room]==3:
  state.append(int(Time.get_ticks_msec()*.008))
 if last_state==state:return
 last_state=state
 floor_mat.set_shader_parameter("room_lights",light)
 if quality==0:return
 for i in 3:
  room_materials[i].set_shader_parameter("level",light[i])
 var eye=sc.eye
 var flip=Vector3(1,-1,1)
 var b=eye.global_basis
 camera.global_transform=Transform3D(Basis(b.x*flip,-b.y*flip,b.z*flip),eye.global_position*flip)
 camera.fov=eye.fov
 vp.render_target_update_mode=SubViewport.UPDATE_ONCE
 changes+=1
