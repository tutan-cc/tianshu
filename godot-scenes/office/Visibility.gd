extends RefCounted
# The partition at x=7.23 is opaque except for the two openings. Test the entire
# footprint, never a pivot, and keep jambs, moving leaves and glass independent.
const PRIVATE=1
const BOARD=2
const COMMON=3
const GATE=7.23
const PAD=.19
var entries=[]
var last=Vector3(200.,0.,200.)
func build(site):
 for obj in site.get_children():
  if not obj is MeshInstance3D:continue
  var key=String(obj.name)
  if key.begins_with("B01") or key.begins_with("F03") or key.begins_with("E01") or key.begins_with("F10"):continue
  var kind=0
  if key.begins_with("B"):kind=PRIVATE
  if key.begins_with("D"):kind=BOARD
  if key.begins_with("F") or key.begins_with("E"):kind=COMMON
  if kind==0:continue
  var box:AABB=obj.global_transform*obj.get_aabb()
  if kind==COMMON and box.position.x<7.35:continue
  if kind!=COMMON and box.end.x>7.21:continue
  entries.append([obj,kind,box.position.x,box.end.x,box.position.z,box.end.z])
func update(p):
 if last.distance_squared_to(p)<.0025:return
 last=p
 var inside=p.x<6.93
 var outside=p.x>7.55
 var office=p.z>7.04
 for e in entries:
  var kind=e[1]
  var show=true
  if inside and kind!=COMMON:
   show=(kind==PRIVATE)==office
  elif (outside and kind!=COMMON) or (inside and kind==COMMON):
   var private_room=(kind==PRIVATE if outside else office)
   var low=(9.0 if private_room else 4.32)-PAD
   var high=(10.77 if private_room else 5.99)+PAD
   # Crossing of the sight cone with the full-height reception wall.
   if outside and p.x>9.68 and minf(p.z,lerpf(p.z,low,(p.x-9.45)/(p.x-GATE)))>6.53:
    show=false
   else:
    var t0=(GATE-p.x)/(e[2]-p.x)
    var t1=(GATE-p.x)/(e[3]-p.x)
    var z0=minf(lerpf(p.z,e[4],t0),lerpf(p.z,e[4],t1))
    var z1=maxf(lerpf(p.z,e[5],t0),lerpf(p.z,e[5],t1))
    show=z0<high and z1>low
  if e[0].visible!=show:e[0].visible=show
