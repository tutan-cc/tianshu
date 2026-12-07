extends RefCounted

# Godot adaptations of the landmarks in mawwalker/3d_city. Each site is scaled
# to the Rebirth street plan. Plot interaction stays at the street entrance.
const Painter := preload("res://mountain_city/mesh_painter.gd")
const STONE := Color("#c7b79c")
const SILVER := Color("#b6ccce")
const TEAL := Color("#237a62")
const DARK := Color("#303b39")
const BRONZE := Color("#a4824f")
const RED := Color("#9f3c31")
const TIMBER := Color("#573328")
const TILE := Color("#343c42")

var _terrain: RefCounted
var _model: RefCounted
var _solid: RefCounted
var _center := Vector2.ZERO
var _floor := 0.0


func build(parent: Node3D, layout: RefCounted, mat: ShaderMaterial) -> void:
	_terrain = layout
	var group := Node3D.new()
	group.name = "ChongqingLandmarks"
	parent.add_child(group)
	for id: String in layout.HERITAGE_SITES:
		var site: Array = layout.HERITAGE_SITES[id]
		var scope := Node3D.new()
		scope.name = id
		group.add_child(scope)
		_center = site[0]
		_floor = layout.height(_center) + 0.22
		_model = Painter.new()
		_solid = Painter.new()
		match id:
			"park": _grand_theatre()
			"capital": _raffles()
			"office": _wfc()
			"bar": _hongyadong()
			"library": _great_hall()
			"ktv": _guotai()
			"boxing": _science_museum()
			"alley": _shibati()
		_model.place(scope,"Visible",mat)
		var collider := CollisionShape3D.new()
		var collision_mesh: ArrayMesh = _solid.surface.commit()
		var shape := collision_mesh.create_trimesh_shape()
		shape.backface_collision = true
		collider.shape = shape
		var body := StaticBody3D.new()
		body.name = "BuildingCollision"
		body.collision_layer = 2
		body.collision_mask = 0
		body.add_child(collider)
		scope.add_child(body)


func _grand_theatre() -> void:
	# civic.js: angular two-layer emerald envelope above riverfront terraces.
	_plaza(_oct(14.5,19.4,3),Color("#d1b99d"))
	_box(Vector2.ZERO,Vector2(23,29),-1.7,0.34,STONE,STONE,5.0,2.0,true)
	var outer := PackedVector2Array([
		Vector2(-11,-11),Vector2(-5,-15),Vector2(6,-12),Vector2(11,-5),
		Vector2(10,9),Vector2(4,14),Vector2(-8,12),Vector2(-11,4)])
	var crown := PackedVector2Array([
		Vector2(-10,-8),Vector2(-5,-14),Vector2(6,-10),Vector2(12,-1),
		Vector2(8,10),Vector2(1,12),Vector2(-9,8),Vector2(-12,0)])
	var top := PackedFloat32Array([9.7,13.8,11.5,7.1,7.6,10.8,7.0,6.3])
	_loft(outer,crown,1.1,top,Color("#3a9182"),16.0,true)
	_tri_cap(crown,top,Vector3(-0.4,13.0,-3.0),Color("#6ca68b"),16.0)
	var inner := _oct(7.8,10.3,2.0)
	_box(Vector2(0,6.2),Vector2(16.4,12),0.29,5.3,Color("#254f4e"),DARK,12.0,2.0)
	_hit(inner,-1.2,5.9)
	for i in outer.size():
		_beam(_vec(outer[i],1.13),_vec(crown[i],top[i]),0.15,SILVER)
		_beam(_vec(crown[i],top[i]),_vec(crown[(i+1)%crown.size()],top[(i+1)%crown.size()]),0.18,SILVER)


func _raffles() -> void:
	# raffles.js: curved lenticular sails and the elliptical Crystal skybridge.
	_plaza(_oct(30.5,16.5,3),Color("#beb4a2"))
	_box(Vector2.ZERO,Vector2(47.8,22),-1.1,2.9,Color("#426269"),STONE,12.0,3.0,true)
	for i in range(3):
		var x := -16.0+i*16.0
		var h := [66.0,84.0,73.0][i] as float
		var lower := _sail(x,0.0)
		_hit(lower,-0.5,h-3.0)
		for span in 6:
			var t0 := float(span)/6.0
			var t1 := float(span+1)/6.0
			var ring_a := _sail(x,t0)
			var ring_b := _sail(x,t1)
			var ay := lerpf(2.9,h,t0)
			var by := lerpf(2.9,h,t1)
			var heights := _flat_heights(ring_b.size(),by)
			if span == 5:
				for j in ring_b.size():
					heights[j] += (ring_b[j].x-x)*0.32
			_loft(ring_a,ring_b,ay,heights,Color("#375c77"),11.0)
			for j in range(0,ring_a.size(),3):
				_beam(_vec(ring_a[j],ay),_vec(ring_b[j],heights[j]),0.11,SILVER)
			if span == 5:
				_tri_cap(ring_b,heights,Vector3(x+2.8,h,0),Color("#81a7b2"),16.0)
	for i in range(12):
		var a := -25.2+i*4.2
		var b := a+4.2
		var ring_a := _bridge_ring(a)
		var ring_b := _bridge_ring(b)
		for j in ring_a.size():
			var k := (j+1)%ring_a.size()
			_model.quad(ring_a[j],ring_a[k],ring_b[k],ring_b[j],
				Color("#79b6c2") if j < 6 else Color("#486e7c"),1.1,4.2,16.0)
			if i%2 == 0:
				_beam(ring_a[j],ring_a[k],0.09,SILVER)
	for x in [-25.2,25.2]:
		var end_ring := _bridge_ring(x)
		_cap_vertical(end_ring,Color("#6c9eaa"))


func _sail(x: float, t: float) -> PackedVector2Array:
	var ring := PackedVector2Array()
	for j in range(16):
		var a := j*TAU/16.0
		var s := sin(a)
		ring.append(Vector2(x+cos(a)*6.1*(1.0-0.27*t)+2.8*t*t,s*5.5*(1.0-0.29*t)*(1.0-0.32*absf(cos(a)))+4.8*sin(t*PI)))
	return ring


func _bridge_ring(x: float) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for j in range(12):
		var a := j*TAU/12
		ring.append(_vec(Vector2(x,6.05+cos(a)*2.9),45.0+sin(a)*2.65+(1.0-pow(x/26.0,2.0))*1.4))
	return ring


func _cap_vertical(ring: PackedVector3Array, tint: Color) -> void:
	var middle := Vector3.ZERO
	for v in ring:
		middle += v
	middle /= ring.size()
	for i in range(ring.size()):
		_model.triangle(middle,ring[i],ring[(i+1)%ring.size()],tint,
			PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.UP]),Vector2(16,0))


func _wfc() -> void:
	# jiefangbei.js: crystalline setbacks, vertical fins, lit lantern crown.
	_plaza(_oct(14.3,15.4,2.3),Color("#d0c5b2"))
	_box(Vector2.ZERO,Vector2(20.7,18.5),-1.4,4.15,Color("#375a6d"),STONE,12.0,2.4,true)
	var levels := [4.15,26.0,43.5,57.0,62.5]
	var widths := [10.0,9.15,8.05,6.2,5.35]
	for i in range(4):
		var lower := _oct(widths[i],widths[i]*0.76,2.5)
		var upper := _oct(widths[i+1],widths[i+1]*0.76,1.9)
		var base: float = levels[i]
		var height: float = levels[i+1]
		var top := _flat_heights(upper.size(),height)
		var fade := Color("#2d5673").lerp(Color("#80b6c2"),i/4.4)
		_loft(lower,upper,base,top,fade,11.0)
		for edge in lower.size():
			var next := (edge+1)%lower.size()
			for part in range(4):
				var step := part/4.0
				var bottom := lower[edge].lerp(lower[next],step)
				var end := upper[edge].lerp(upper[next],step)
				_beam(_vec(bottom,base),_vec(end,height),0.09 if part > 0 else 0.19,SILVER)
		if i == 3:
			_tri_cap(upper,top,Vector3(0,height+0.85,0),Color("#a3c8cf"),16.0)
	_hit(_oct(9.75,7.4,2.5),3.8,59.0)
	_box(Vector2(0,9.6),Vector2(12.2,4.5),4.0,4.45,BRONZE,STONE,0.0,0.3)


func _hongyadong() -> void:
	# hongyadong.js: rising stilt wings, projecting eaves and lantern galleries.
	_plaza(_oct(16.3,12,2.1),Color("#bcab95"))
	_box(Vector2(0,-0.5),Vector2(25.5,15.2),-2.0,1.0,Color("#837568"),STONE,5.0,1.9,true)
	for wing in range(3):
		var x := -7.8+wing*7.6
		var floors := 5 if wing == 1 else 4
		var width := 9.0 if wing == 1 else 7.7
		var y := 0.85+float(wing%2)*1.45
		for tier in range(floors):
			var z := 2.75-tier*1.45+(0.5 if wing == 0 else -0.25)
			var middle := Vector2(x,z)
			var d := 8.5-tier*0.31
			var w := width-tier*0.45
			var top := y+2.52
			_box(middle,Vector2(w,d),y,top,TIMBER,STONE,17.0,0.0,true)
			_box(middle+Vector2(0,0.64),Vector2(w+0.51,d+1.17),y+0.11,y+0.32,TIMBER,DARK)
			var start := x-w*0.5
			for bay in range(5):
				var px := start+bay*w/4.0
				var front := z+d*0.5+0.62
				var pillar := Vector2(px,front)
				_box(pillar,Vector2(0.17,0.18),y-0.22,top,TIMBER,TIMBER)
				if bay < 4:
					var lamp := pillar+Vector2(w/8.0,0.13)
					_prism(_ellipse(lamp,0.23,0.23,8),top-0.72,top-0.28,Color("#c94127"),Color("#e17434"),17.0)
			_hip(middle,Vector2(w+1.50,d+1.86),top-0.04,1.1,TILE)
			y += 2.91


func _great_hall() -> void:
	# civic.js: a rotunda with three green eaves, red columns and marble steps.
	_plaza(_oct(20,17.6,2.2),Color("#d1c1a3"))
	_plaza(_shift(_oct(9.4,8.0,1.7),Vector2(0,23.0)),Color("#c0ab91"))
	for side in [-1.0,1.0]:
		for row in range(3):
			var p := Vector2(side*(12.2+row*2.2),19.0+row*4.3)
			var grade: float = _terrain.height(_center+p)-_floor
			_prism(_ellipse(p,1.4,1.15,11),grade-0.14,grade+0.41,STONE,STONE,5.0)
			_prism(_ellipse(p,1.22,0.98,11),grade+0.35,grade+0.63,Color("#527345"),Color("#677d48"))

	_box(Vector2(0,-0.1),Vector2(31.6,23.2),-1.8,0.82,STONE,STONE,5.0,2.3,true)
	for i in range(3):
		_box(Vector2(0,11.1+i*0.62),Vector2(12.5,1.68),-0.23,0.66-i*0.18,STONE,STONE,5.0,0.3)
	_prism(_ellipse(Vector2.ZERO,9.7,9.3,28),0.82,1.48,STONE,STONE,5.0)
	for wing in [-1.0,1.0]:
		var p := Vector2(12.15*wing,-0.9)
		_box(p,Vector2(6.7,9.9),0.82,4.21,Color("#b47a51"),STONE,17.0,0.0,true)
		_hip(p,Vector2(7.8,11.32),4.21,2.03,TEAL)
	for tier in range(3):
		var r := [8.35,6.4,4.65][tier] as float
		var y := [1.48,5.65,9.15][tier] as float
		var h := [3.20,2.66,2.22][tier] as float
		_prism(_ellipse(Vector2.ZERO,r*0.86,r*0.86,24),y,y+h,TIMBER,STONE,17.0)
		for n in range(24):
			var p := Vector2.from_angle(n*TAU/24.0)*r*0.97
			_prism(_ellipse(p,0.132,0.132,7),y,y+h,RED,RED)
		var eave := _ellipse(Vector2.ZERO,r+0.84,r+0.84,32)
		var belly := _ellipse(Vector2.ZERO,r*0.78,r*0.78,32)
		var crown := _ellipse(Vector2.ZERO,r*0.60,r*0.60,32)
		_loft(eave,belly,y+h-0.08,_flat_heights(32,y+h+0.50),TEAL.darkened(0.04),6.0)
		_loft(belly,crown,y+h+0.50,_flat_heights(32,y+h+1.53),TEAL,6.0)
		_model.roof(_world_ring(crown),_floor+y+h+1.53,TEAL)
	_hit(_ellipse(Vector2.ZERO,7.1,7.1,20),1.15,11.42)
	_prism(_ellipse(Vector2.ZERO,0.42,0.42,10),12.64,13.69,Color("#c89d47"),BRONZE)


func _guotai() -> void:
	# jiefangbei.js: deep red and charcoal projecting, crossed beam tiers.
	_plaza(_oct(16.5,12.5,1.6),Color("#b7ada4"))
	_box(Vector2.ZERO,Vector2(19.8,12.5),-1.0,11.5,DARK,DARK,12.0,1.2,true)
	for tier in range(7):
		var y := 3.4+tier*1.50
		var span := 9.2+tier*0.64
		for i in range(4):
			var q := -5.8+i*3.7+sin(tier*0.94)*0.84
			var ink := RED if (tier+i)%3 != 0 else Color("#463839")
			_beam(_vec(Vector2(-span,q),y),_vec(Vector2(span,q),y),0.74,ink)
			_beam(_vec(Vector2(q,-span*0.66),y+0.43),_vec(Vector2(q,span*0.66),y+0.43),0.61,ink)
	_box(Vector2(0,6.1),Vector2(10.2,1.72),0,3.38,Color("#527078"),DARK,12.0,0.4)


func _science_museum() -> void:
	# civic.js: offset, cantilevered stone wings over dark atrium glazing.
	_plaza(_oct(15,11.5,2.0),Color("#c8bcaa"))
	_box(Vector2.ZERO,Vector2(17,11.7),-0.8,3.6,Color("#365b66"),DARK,12.0,1.0,true)
	for side in [-1.0,1.0]:
		var low := _shift(_oct(7.6,6.0,2.1),Vector2(side*4,-0.7))
		var high := _shift(_oct(7.9,5.8,2.0),Vector2(side*5.3,side*2.1))
		var slopes := PackedFloat32Array([8.2,10.2,10.6,9.1,7.9,8.1,8.9,9.7])
		_loft(low,high,2.9,slopes,Color("#b2a491") if side < 0 else Color("#a3b0a6"),5.0,true)
		_tri_cap(high,slopes,Vector3(side*5.3,10.7,side*2.1),Color("#b1afa0"),5.0)


func _shibati() -> void:
	# civic.js: narrower blue-stone stair lanes flanked by small Bayu roof rows.
	_plaza(_oct(10.3,12,1.7),Color("#9d9784"))
	for row in range(4):
		var z := 7.8-row*5.15
		for side in [-1.0,1.0]:
			var local := Vector2(side*(5.3+0.45*sin(row*1.7)),z)
			var y: float = _terrain.height(_center+local)-_floor
			var roof_base := y+3.3+float(row%2)*0.6
			_box(local,Vector2(5.0,4.60),y-0.70,roof_base,TIMBER,STONE,17.0,0.0,true)
			_hip(local,Vector2(5.75,5.45),roof_base,1.5,TILE)
		for tread in range(4):
			var step := Vector2(0.16*sin(row),z-tread*0.9)
			var grade: float = _terrain.height(_center+step)-_floor
			_box(step,Vector2(4.9,0.92),grade-0.38,grade+0.14,Color("#85877b"),STONE,5.0)


func _plaza(ring: PackedVector2Array, tint: Color) -> void:
	var tris := Geometry2D.triangulate_polygon(ring)
	for i in range(0,tris.size(),3):
		var a := ring[tris[i]]
		var b := ring[tris[i+1]]
		var c := ring[tris[i+2]]
		_grade_triangle(a,b,c,tint,2)


func _grade_triangle(a: Vector2,b: Vector2,c: Vector2,tint: Color,depth: int) -> void:
	if depth > 0:
		var ab := (a+b)*0.5
		var ac := (a+c)*0.5
		var bc := (b+c)*0.5
		_grade_triangle(a,ab,ac,tint,depth-1)
		_grade_triangle(ab,b,bc,tint,depth-1)
		_grade_triangle(ac,bc,c,tint,depth-1)
		_grade_triangle(ab,bc,ac,tint,depth-1)
		return
	_model.triangle(_surface_point(a),_surface_point(b),_surface_point(c),tint,
		PackedVector2Array([a,b,c]),Vector2(14,0),Vector3.UP)


func _surface_point(p: Vector2) -> Vector3:
	var world := _center+p
	return Vector3(world.x,_terrain.height(world)+0.34,world.y)


func _hip(p: Vector2, size: Vector2, base: float, rise: float, tint: Color) -> void:
	var rim := _shift(_oct(size.x*0.5,size.y*0.5,0.34),p)
	var shoulder := _shift(_oct(size.x*0.41,size.y*0.40,0.27),p)
	var ridge := _shift(_oct(size.x*0.31,maxf(size.y*0.071,0.31),0.09),p)
	_loft(rim,shoulder,base,_flat_heights(8,base+rise*0.38),tint.darkened(0.09),6.0)
	_loft(shoulder,ridge,base+rise*0.38,_flat_heights(8,base+rise),tint,6.0)
	_model.roof(_world_ring(ridge),_floor+base+rise,tint)


func _loft(low: PackedVector2Array,high: PackedVector2Array,base: float, heights: PackedFloat32Array,
		tint: Color, mode: float, facets := false) -> void:
	for i in range(low.size()):
		var j := (i+1)%low.size()
		var a := _vec(low[i],base)
		var b := _vec(low[j],base)
		var c := _vec(high[j],heights[j])
		var d := _vec(high[i],heights[i])
		var width := a.distance_to(b)
		var height := base*-1.0+(heights[i]+heights[j])*0.5
		var color := tint.lightened(0.06*float(i%3)) if facets else tint
		_model.quad(a,b,c,d,color,width,height,mode,float(i)*1.6)


func _tri_cap(ring: PackedVector2Array,height: PackedFloat32Array, peak: Vector3,tint: Color,mode: float) -> void:
	for i in range(ring.size()):
		var j := (i+1)%ring.size()
		var a := _vec(ring[i],height[i])
		var b := _vec(ring[j],height[j])
		var c := _vec(Vector2(peak.x,peak.z),peak.y)
		var n := (c-a).cross(b-a).normalized()
		if n.y < 0.0:
			n = -n
		_model.triangle(a,b,c,tint.lightened(float(i%3)*0.038),
			PackedVector2Array([ring[i],ring[j],Vector2(peak.x,peak.z)]),Vector2(mode,0),n)


func _beam(a: Vector3,b: Vector3,width: float,tint: Color) -> void:
	var longitudinal := (b-a).normalized()
	var u := longitudinal.cross(Vector3.UP)
	if u.length_squared() < 0.01:
		u = longitudinal.cross(Vector3.RIGHT)
	u = u.normalized()*width*0.5
	var v := longitudinal.cross(u).normalized()*width*0.5
	var ring := PackedVector3Array([u+v,-u+v,-u-v,u-v])
	for i in range(4):
		var j := (i+1)%4
		_model.quad(a+ring[i],a+ring[j],b+ring[j],b+ring[i],tint,width,a.distance_to(b))


func _box(p: Vector2,size: Vector2,low: float,high: float,tint: Color,roof: Color,mode := 0.0,
		chamfer := 0.0, collide := false) -> void:
	var ring := _shift(_oct(size.x*0.5,size.y*0.5,chamfer),p)
	_prism(ring,low,high,tint,roof,mode)
	if collide:
		_hit(ring,low,high)


func _prism(ring: PackedVector2Array,lo: float,hi: float,tint: Color,roof: Color,mode := 0.0) -> void:
	_model.prism(_world_ring(ring),_floor+lo,_floor+hi,tint,roof,mode)


func _hit(ring: PackedVector2Array,lo: float,hi: float) -> void:
	_solid.prism(_world_ring(ring),_floor+lo,_floor+hi,Color.WHITE,Color.WHITE)


func _shift(ring: PackedVector2Array,by: Vector2) -> PackedVector2Array:
	for i in range(ring.size()):
		ring[i] += by
	return ring


func _world_ring(ring: PackedVector2Array) -> PackedVector2Array:
	return _shift(ring.duplicate(),_center)


func _vec(p: Vector2,y: float) -> Vector3:
	return Vector3(_center.x+p.x,_floor+y,_center.y+p.y)


func _flat_heights(count: int,y: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(count)
	out.fill(y)
	return out


func _ellipse(center: Vector2,rx: float,rz: float,segments: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(segments):
		out.append(center+Vector2.from_angle(TAU*i/segments)*Vector2(rx,rz))
	return out


func _oct(x: float,z: float,c: float) -> PackedVector2Array:
	if c <= 0.0:
		return PackedVector2Array([Vector2(-x,-z),Vector2(x,-z),Vector2(x,z),Vector2(-x,z)])
	return PackedVector2Array([Vector2(-x+c,-z),Vector2(x-c,-z),Vector2(x,-z+c),Vector2(x,z-c),
		Vector2(x-c,z),Vector2(-x+c,z),Vector2(-x,z-c),Vector2(-x,-z+c)])
