extends RefCounted
# Baked irradiance plus per-material microfacet shading. No extra scene lights required.
const FINISH=preload("res://pbr/Finish.gdshader")
const FLOOR=preload("res://pbr/Floor.gdshader")
const ZONES={
 "room":[Vector3(3.022,1.28,-5.95),Vector3(.77,0,-8.08),Vector3(5.11,2.85,-3.94),Vector3(1.934,2.83,-5.688),Vector3(4.038,2.83,-5.688)],
 "tub":[Vector3(3.811,.395,-6.339),Vector3(1.,0,-8.),Vector3(5.04,2.85,-4.),Vector3(1.934,2.83,-5.688),Vector3(4.038,2.83,-5.688)],
 "hall":[Vector3(.03,1.27,-7.3),Vector3(-1.16,0,-12.13),Vector3(1.18,2.85,-3.3),Vector3(.023,2.83,-4.62),Vector3(.023,2.83,-7.489)],
 "desk":[Vector3(1.78,1.54,-1.12),Vector3(-1.7,0,-4.05),Vector3(5.,2.85,.22),Vector3(1.08,2.83,-1.72),Vector3(3.23,2.83,-2.65)],
 "tea":[Vector3(-3.41,1.3,-3.02),Vector3(-5.,0,-5.7),Vector3(-1.8,2.85,.13),Vector3(-3.8,2.83,-4.127),Vector3(-4.26,2.83,-2.018)],
 "front":[Vector3(-.3,1.46,1.35),Vector3(-7.,-.05,-.3),Vector3(7.,5.,11.),Vector3(-1.54,2.6,.27),Vector3(1.76,2.6,.27)],
 "locker":[Vector3(-.6,1.42,-1.84),Vector3(-2.45,0,-3.97),Vector3(1.12,2.85,.25),Vector3(-.51,2.83,-1.23),Vector3(-.445,2.83,-2.688)]
}
const METALS={
 "brass":Vector3(.97,.784,.44),"bronze":Vector3(.814,.553,.29),
 "steel":Vector3(.51,.49,.46),"chrome":Vector3(.89,.877,.842),
 "frame":Vector3(.431,.354,.284),"kettle":Vector3(.817,.566,.358),"logo":Vector3(.987,.81,.473)
}
const SCALES={"walnut":Vector2(.88,1.38),"cedar":Vector2(.879646,.56),"limestone":Vector2(2.56,2.56),
 "marble":Vector2(2.7,2.1),"plaster":Vector2(.72,.72),"hide":Vector2(.215,.215),
 "linen":Vector2(.128,.116),"alloy":Vector2(.235,.174),"glaze":Vector2(.18,.18),"glass":Vector2(.85,.91)}
var maps={}
var floor_material:ShaderMaterial
var all_finishes=[]
func zone(name0:String,room:int)->String:
 if room>=0:return "room"
 if name0 in ["TeaSet","Lounge"]:return "tea"
 if name0 in ["Architecture","Details"]:return "hall"
 if name0 in ["Canopy","Street","Facade"]:return "front"
 if name0.begins_with("Locker") or name0 in ["Shoes","GuestSlides","Screen"]:return "locker"
 return "desk"
func tex(file):
 if not maps.has(file):
  maps[file]=load("res://pbr/"+file+".png")
  assert(maps[file]!=null,"PBR image missing "+file)
 return maps[file]
func set_probe(mat,area,j):
 var info=ZONES[area]
 mat.set_shader_parameter("probe_origin",info[0])
 mat.set_shader_parameter("probe_min",info[1])
 mat.set_shader_parameter("probe_max",info[2])
 mat.set_shader_parameter("lamp_a",info[3])
 mat.set_shader_parameter("lamp_b",info[4])
 mat.set_shader_parameter("prototype",Vector2(-1. if j==2 else 1.,[0.,4.042,1.65][maxi(j,0)]))
 mat.set_shader_parameter("probe_map",tex("light/"+area))
func set_maps(mat,key):
 mat.set_shader_parameter("base_map",tex("maps/"+key+"_base"))
 mat.set_shader_parameter("normal_map",tex("maps/"+key+"_normal"))
 mat.set_shader_parameter("orm_map",tex("maps/"+key+"_orm"))
 mat.set_shader_parameter("metres",SCALES[key])
func emit_surface(mat,area,room,key,kind):
 if kind=="glass":
  set_probe(mat,"locker" if key=="reed" else area,room)
  set_maps(mat,"glass")
  mat.set_shader_parameter("street_map",tex("light/front"))
  return
 if key=="LiRiver":
  set_probe(mat,area,room)
  return
 if kind not in ["wood","matte","hide","linen","stone","metal","gloss","print"]:return
 if key=="tile":
  mat.shader=FLOOR
  set_maps(mat,"limestone")
  floor_material=mat
  return
 var family="plaster"
 var rough_bias=0.
 var normal_depth=1.
 var special=0
 var gain=1.
 var lamp_power=.29
 var tone=Vector3.ONE
 var reflectance=Vector3(.62,.54,.45)
 match kind:
  "wood":
   family="walnut"
   reflectance=Vector3(.56,.32,.21)
   if key=="pine":
    family="cedar"
    special=1
    gain=1.52
   elif key in ["branch","dark"]:
    rough_bias=.19
    gain=.5
   elif key=="oak":tone=Vector3(1.,1.028,1.045)
  "metal","print":
   family="alloy"
   reflectance=METALS.get(key,Vector3(.32,.26,.212))
   rough_bias={"brass":-.05,"bronze":.015,"steel":.13,"chrome":-.105,"frame":.13,"espresso":.21}.get(key,0.)
   gain=.97
   if key=="logo":
    gain=1.74
    lamp_power=.49
    special=7
   if key=="bronze" and room>=0:
    special=6
    gain=1.48
    rough_bias=-.033
  "hide":
   family="hide"
   special=8 if key=="stool" else 5
   lamp_power=.49
   gain=1.56
   rough_bias=-.059
  "linen":
   family="linen"
   special=4
   lamp_power=0.
   gain=.38
  "stone":
   family="limestone"
   rough_bias=.32 if key in ["walk","road","grout"] else .04
   if key=="grout":
    gain=.15
    special=11
   if key=="granite":rough_bias=-.02
  "gloss":
   family="glaze"
   lamp_power=.19
   gain=1.54
   if key=="device":rough_bias=.28
   if key=="tea":
    rough_bias=-.075
    special=9
    gain=1.66
   elif key=="cup":
    gain=1.83
    lamp_power=.44
    special=10
  "matte":
   gain=.23
   lamp_power=0.
   if key=="marble":
    family="marble"
    gain=1.62
    lamp_power=.39
    special=2
   elif key=="pot":
    family="glaze"
    rough_bias=.175
    gain=1.
    lamp_power=.28
   elif key in ["green","wall","plaster","moss","white"]:special=3
   else:normal_depth=.5
 mat.shader=FINISH
 set_probe(mat,area,room)
 set_maps(mat,family)
 mat.set_shader_parameter("special",special)
 mat.set_shader_parameter("rough_bias",rough_bias)
 mat.set_shader_parameter("normal_depth",normal_depth)
 mat.set_shader_parameter("radiance",lamp_power)
 mat.set_shader_parameter("tone",tone)
 mat.set_shader_parameter("reflectance",reflectance)
 mat.set_shader_parameter("reflection_gain",gain)
 all_finishes.append(mat)
