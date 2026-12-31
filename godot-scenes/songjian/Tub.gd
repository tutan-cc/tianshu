extends RefCounted
# Only the occupied tub needs a live 68 x 52 height/normal field.
var engine
var texture:ImageTexture
var age:=Vector2(3,3)
var strength:=Vector2.ONE
var wet:=Vector2.ZERO
var clock:=0.
var delay:=0.
var count:=0
var cost:=0
var current:ShaderMaterial

func _init():
 if ClassDB.class_exists("SpaWave"):
  engine=ClassDB.instantiate("SpaWave")
  print("SpaWave connected / Symplect3D 0.5.0")
 else:print("SpaWave: shader fallback")

func clear():
 if current:current.set_shader_parameter("live_water",false)
 current=null
 wet=Vector2.ZERO
 age=Vector2(3,3)
 delay=0.

func tick(dt:float, mat:ShaderMaterial, center:Vector2):
 if mat!=current:
  clear()
  current=mat
  mat.set_shader_parameter("tub_center",center)
 clock+=dt
 age+=Vector2.ONE*dt
 var contact:Vector2=mat.get_shader_parameter("immersion")
 for i in 2:
  if (contact[i]>=.12)!=(wet[i]>=.12):
   age[i]=0.
   strength[i]=1. if contact[i]>=.12 else -.73
   delay=0.
 wet=contact
 # Shader-only runs still track both contact events and release the seat.
 if not engine:return
 delay-=dt
 if delay>0.:return
 delay=maxf(0.,delay+1./30.)
 var start=Time.get_ticks_usec()
 var pixels:PackedByteArray=engine.surface(clock,age,strength)
 var img=Image.create_from_data(68,52,false,Image.FORMAT_RGBA8,pixels)
 if not texture:texture=ImageTexture.create_from_image(img)
 else:texture.update(img)
 mat.set_shader_parameter("wave_map",texture)
 mat.set_shader_parameter("live_water",true)
 count+=1
 cost+=Time.get_ticks_usec()-start
