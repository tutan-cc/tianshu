extends RefCounted

const Painter := preload("res://mountain_city/mesh_painter.gd")
const ASPHALT := Color("#3b434a")
const WALL := Color("#857d6e")

var _layout: RefCounted


func build(parent: Node3D, layout: RefCounted, material: Material) -> void:
	_layout = layout
	_terrain(parent,material)
	var roads := Painter.new()
	for road: Dictionary in layout.roads:
		_street(roads,road)
	_bridge(roads)
	roads.place(parent,"RoadMesh",material)
	_vegetation(parent,material)
	_neighborhood_details(parent,material)
	_ridges(parent,material)
	var river := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(920,900)
	river.mesh = plane
	river.name = "RiverMesh"
	river.position = Vector3(0,layout.RIVER_Y,-62)
	var water_material := ShaderMaterial.new()
	water_material.shader = preload("res://mountain_city/water.gdshader")
	river.material_override = water_material
	parent.add_child(river)


func _terrain(parent: Node3D, material: Material) -> void:
	const STEP := 4.0
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var min_map: Vector2 = _layout.MIN
	var max_map: Vector2 = _layout.MAX
	var nx := int(ceil((max_map.x-min_map.x)/STEP))+1
	var nz := int(ceil((max_map.y-min_map.y)/STEP))+1
	var vertices := PackedVector3Array()
	vertices.resize(nx*nz)
	for j in nz:
		for i in nx:
			var p := min_map + Vector2(i,j)*STEP
			vertices[j*nx+i] = _point(p)
	for j in nz:
		for i in nx:
			var v := vertices[j*nx+i]
			var p := Vector2(v.x,v.z)
			var left := vertices[j*nx+maxi(i-1,0)]
			var right := vertices[j*nx+mini(i+1,nx-1)]
			var front := vertices[maxi(j-1,0)*nx+i]
			var back := vertices[mini(j+1,nz-1)*nx+i]
			var normal := (back-front).cross(right-left).normalized()
			mesh.set_normal(normal)
			mesh.set_color(_layout.ground_color(p,v.y))
			mesh.set_uv(p * 0.55)
			mesh.set_uv2(Vector2(15.0,0.0))
			mesh.add_vertex(v)
	for j in range(nz-1):
		for i in range(nx-1):
			var a := j*nx+i
			for idx in [a,a+1,a+nx+1,a,a+nx+1,a+nx]:
				mesh.add_index(idx)
	var terrain := MeshInstance3D.new()
	terrain.name = "TerrainMesh"
	terrain.mesh = mesh.commit()
	terrain.material_override = material
	parent.add_child(terrain)
	var body := StaticBody3D.new()
	body.name = "WalkableGround"
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := terrain.mesh.create_trimesh_shape()
	shape.backface_collision = true
	cs.shape = shape
	body.add_child(cs)
	parent.add_child(body)


func _street(out: RefCounted, road: Dictionary) -> void:
	var path: PackedVector2Array = road["points"]
	var pavement: float = road["width"]
	var road_length := 0.0
	var before := Vector2.ZERO
	for i in path.size():
		var a := path[maxi(0,i-1)]
		var b := path[mini(i+1,path.size()-1)]
		var pivot := path[i]
		var side := (b-a).normalized().orthogonal()
		if i > 0:
			var a0 := path[i-1]
			var segment := a0.distance_to(pivot)
			if _layout.landmark_footprint_contains((a0+pivot)*0.5):
				road_length += segment
				before = side
				continue
			_strip(out,a0,pivot,before,side,-pavement*0.50,pavement*0.50,ASPHALT,0.30)
			_strip(out,a0,pivot,before,side,-pavement*0.50-1.36,-pavement*0.50,Color("#ad9b81"),0.23)
			_strip(out,a0,pivot,before,side,pavement*0.50,pavement*0.50+1.36,Color("#ad9b81"),0.23)
			if pavement >= 8.0 and fposmod(road_length,13.0) < 4.4:
				_strip(out,a0,pivot,before,side,-0.052,0.052,Color("#b39b65"),0.326)
			road_length += segment
		before = side


func _strip(out: RefCounted,a: Vector2,b: Vector2,from: Vector2,to: Vector2,
		left: float,right: float,tint: Color, offset: float) -> void:
	var a0 := _point(a+from*left,offset)
	var a1 := _point(a+from*right,offset)
	var b0 := _point(b+to*left,offset)
	var b1 := _point(b+to*right,offset)
	var style := 13.0 if tint == ASPHALT else 14.0 if tint == Color("#ad9b81") else 0.0
	out.quad(a0,b0,b1,a1,tint,a.distance_to(b),right-left,style,0.0,Vector3.UP)


func _bridge(out: RefCounted) -> void:
	var z := -78.0
	var center: float = _layout.river_center(z)
	var start := center - 61.0
	var finish := center + 64.0
	var y := 6.1
	var red := Color("#a44e38")
	var road := PackedVector2Array([Vector2(start,z-4.3),Vector2(finish,z-0.2),
		Vector2(finish,z+8.1),Vector2(start,z+4.1)])
	out.prism(road,y-0.67,y,red,ASPHALT)
	for side in [-3.9,3.9]:
		for i in range(1,16):
			var t := float(i)/16.0
			var lamp := Vector3(lerpf(start,finish,t),y+0.68,z+side+3.9*t)
			_beam(out,lamp-Vector3.RIGHT*0.20,lamp+Vector3.RIGHT*0.20,0.16,Color("#dcb48b"),18.0)
		_beam(out,Vector3(start,y+0.6,z+side),Vector3(finish,y+0.6,z+side+3.9),0.19,red)
		for x in [center-28.0,center+28.0]:
			var zz: float = z + side + (x-start)*4.0/(finish-start)
			_beam(out,Vector3(x,-9.0,zz),Vector3(x,y+18.0,zz),0.86,red)
			for step in [5.0,10.0,15.0,20.0,25.0]:
				for direction in [-1.0,1.0]:
					var far: float = x + step*direction
					_beam(out,Vector3(x,y+17.2,zz),Vector3(far,y+0.42,
						z+side+(far-start)*4.0/(finish-start)),0.065,Color("#b49680"))
		for x in [center-28.0,center+28.0]:
			_beam(out,Vector3(x,y+16.0,z-3.9),Vector3(x,y+16.0,z+7.8),0.49,red)


func _beam(out: RefCounted, a: Vector3,b: Vector3,sz: float,tint: Color,mode := 0.0) -> void:
	var up := (b-a).normalized()
	var u := up.cross(Vector3.BACK)
	if u.length_squared() < 0.01:
		u = up.cross(Vector3.RIGHT)
	u = u.normalized()*sz*0.5
	var v := up.cross(u).normalized()*sz*0.5
	var ring := [u+v,-u+v,-u-v,u-v]
	for i in 4:
		var j := (i+1)%4
		out.quad(a+ring[i],a+ring[j],b+ring[j],b+ring[i],tint,sz,a.distance_to(b),mode)


func _vegetation(parent: Node3D, material: Material) -> void:
	var trees := Painter.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 2933
	var groves := [
		[Vector2(88,119),Vector2(43,31),65],
		[Vector2(-13,107),Vector2(44,33),65],
		[Vector2(-140,-23),Vector2(19,24),54],
		[Vector2(181,25),Vector2(43,60),140],
		[Vector2(171,103),Vector2(32,45),59],
		[Vector2(291,-145),Vector2(97,155),385],
		[Vector2(-288,-78),Vector2(47,166),124],
		[Vector2(270,-372),Vector2(100,61),168],
	]
	for grove in groves:
		for i in int(grove[2]):
			var p: Vector2 = grove[0] + Vector2.from_angle(rng.randf()*TAU)*sqrt(rng.randf())*grove[1]
			var h: float = _layout.height(p)
			if h < _layout.RIVER_Y+1.5 or _layout.street_distance(p) < 1.3 or not _clear_of_plot(p):
				continue
			var park_lawn: Vector2 = p - _layout.PARK
			if (park_lawn / Vector2(8.8,14.5)).length() < 1.15 or _layout.VILLAGE.has_point(p):
				continue
			var size := rng.randf_range(1.0,3.4)
			var color := Color("#32643a").lerp(Color("#80a34a"),rng.randf_range(0,0.78))
			var trunk := _point(p)
			var trunk_top := trunk + Vector3.UP * size
			_beam(trees,trunk,trunk_top,0.13+size*0.045,Color("#62523a"))
			_canopy(trees,trunk_top,size,color,rng.randf()*TAU)
			if size > 1.8:
				_canopy(trees,trunk_top+Vector3(size*0.48,size*0.3,size*0.2),
					size*0.72,color.lightened(0.07),rng.randf()*TAU)
	trees.place(parent,"TreeMesh",material)


func _clear_of_plot(p: Vector2) -> bool:
	for plot: Dictionary in _layout.plots:
		var delta: Vector2 = p - plot["p"]
		if delta.length_squared() > 226.0:
			continue
		var basis: Vector2 = plot["axis"]
		var half: Vector2 = plot["size"] * 0.5 + Vector2.ONE
		if absf(delta.dot(basis)) < half.x and absf(delta.dot(basis.orthogonal())) < half.y:
			return false
	return true


func _canopy(out: RefCounted, p: Vector3, r: float, color: Color, yaw: float) -> void:
	const SIDES := 9
	const RINGS := 5
	var uv := PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.UP])
	var rings: Array[PackedVector3Array] = []
	for j in range(RINGS+1):
		var pitch := -PI*0.5 + PI*float(j)/RINGS
		var ring := PackedVector3Array()
		for i in SIDES:
			var angle := TAU*i/SIDES+yaw
			var ripple := 0.89+0.17*sin(angle*3.0+yaw*j)
			var offset := Vector3(cos(angle)*cos(pitch)*ripple,sin(pitch)*0.78,
				sin(angle)*cos(pitch)*ripple)
			ring.append(p+offset*r)
		rings.append(ring)
	for j in RINGS:
		for i in SIDES:
			var k := (i+1)%SIDES
			var a := rings[j][i]
			var b := rings[j][k]
			var c := rings[j+1][k]
			var d := rings[j+1][i]
			var normal := ((a+b+c+d)*0.25-p).normalized()
			var tint := color.lerp(color.lightened(0.16),float(j)/RINGS)
			out.triangle(a,b,c,tint,uv,Vector2.ZERO,normal)
			out.triangle(a,c,d,tint,uv,Vector2.ZERO,normal)


func _neighborhood_details(parent: Node3D, material: Material) -> void:
	var out := Painter.new()
	_park(out)
	_village_lane(out)
	_villa_gardens(out)
	out.place(parent,"DistrictDetails",material)


func _park(out: RefCounted) -> void:
	var park: Vector2 = _layout.PARK
	var rim := Color("#c0ad91")
	for i in 40:
		var a := Vector2.from_angle(TAU*i/40.0)
		var b := Vector2.from_angle(TAU*(i+1)/40.0)
		var a0 := _point(park+a*Vector2(10.3,19.3),0.27)
		var b0 := _point(park+b*Vector2(10.3,19.3),0.27)
		var a1 := _point(park+a*Vector2(12.25,21.3),0.27)
		var b1 := _point(park+b*Vector2(12.25,21.3),0.27)
		out.quad(a0,b0,b1,a1,rim,a0.distance_to(b0),1.95,0.0,0.0,Vector3.UP)
	for side in [-1.0,1.0]:
		_ground_patch(out,park+Vector2(0,24.4*side),Vector2(3.4,8.4),rim,2,3)
		_bench(out,park+Vector2(8.85*side,9.75))
		_bench(out,park+Vector2(8.85*side,-9.75))
	for z in [-13.0,-5.0,3.0,11.0]:
		var path_lamp := _point(park+Vector2(14.4,z))
		_beam(out,path_lamp,path_lamp+Vector3.UP*2.85,0.09,Color("#535a51"))
		_beam(out,path_lamp+Vector3.UP*2.85,path_lamp+Vector3(-0.56,2.85,0),0.16,Color("#535a51"))
		_beam(out,path_lamp+Vector3(-0.64,2.78,0),path_lamp+Vector3(-0.40,2.78,0),0.12,Color("#e4b78b"),18.0)
	var play := park+Vector2(1.25,5.0)
	_ground_patch(out,play,Vector2(8.4,10.7),Color("#ae705b"),4,4)
	var track := Color("#457675")
	for step in [-2.2,2.2]:
		var x := _point(play+Vector2(step,0),0.18)
		_beam(out,x+Vector3(-0.39,0,0.75),x+Vector3(0,2.14,0),0.11,track)
		_beam(out,x+Vector3(0.39,0,-0.75),x+Vector3(0,2.14,0),0.11,track)
	var center := _point(play,2.34)
	_beam(out,center-Vector3.RIGHT*2.22,center+Vector3.RIGHT*2.22,0.12,track)
	for seat in [-1.05,1.05]:
		for support in [-0.33,0.33]:
			var anchor: Vector3 = center + Vector3.RIGHT*(seat+support)
			_beam(out,anchor,anchor-Vector3.UP*1.70,0.03,Color("#68645a"))
		var board := center + Vector3(seat,-1.70,0)
		_beam(out,board-Vector3.RIGHT*0.42,board+Vector3.RIGHT*0.42,0.17,Color("#b19455"))
	var before := Vector3.ZERO
	for i in range(16):
		var z := -19.2+i*2.55
		var edge := _point(park+Vector2(-15.25+sin(z*0.063)*1.60,z))
		var top := edge+Vector3.UP*0.97
		_beam(out,edge,top,0.079,Color("#54665c"))
		if i > 0:
			_beam(out,before,top,0.097,Color("#54665c"))
		before = top


func _village_lane(out: RefCounted) -> void:
	var z: float = _layout.VILLAGE_LANE_Z + 1.0
	var concrete := Color("#989083")
	_ground_patch(out,Vector2(-71.4,z),Vector2(33.5,3.15),concrete,14,2,0.28,14.0)
	_ground_patch(out,Vector2(-75.6,z+12.0),Vector2(19.0,2.15),concrete,10,2,0.28,14.0)
	_ground_patch(out,Vector2(-69.3,z-13.4),Vector2(2.35,21.5),concrete,2,10,0.28,14.0)
	for x in [-81.0,-70.2,-59.0]:
		var a := _point(Vector2(x,z-1.8),5.0)
		var b := _point(Vector2(x+1.10,z+2.16),4.8)
		var middle := (a+b)*0.5-Vector3.UP*0.32
		_beam(out,a,middle,0.023,Color("#4a443d"))
		_beam(out,middle,b,0.023,Color("#4a443d"))
		var apron := _point(Vector2(x+1.65,z-1.88))
		_beam(out,apron+Vector3.UP*0.12,apron+Vector3.UP*0.67,0.36,Color("#586b59"))


func _villa_gardens(out: RefCounted) -> void:
	for plot: Dictionary in _layout.plots:
		if int(plot["kind"]) != 9:
			continue
		var center: Vector2 = plot["p"]
		var size: Vector2 = plot["size"]
		var axis: Vector2 = plot["axis"]
		var forward := axis.orthogonal()
		var entry := center + forward*(size.y*0.5+0.55)-axis*0.42
		var finish := entry+forward*3.4
		if _layout.street_distance(finish) > 1.7:
			_strip(out,entry,finish,axis,axis,-0.62,0.62,Color("#ba8d60"),0.27)
		for side in [-1.0,1.0]:
			var corner: Vector2 = entry+axis*side*(size.x*0.50)
			for panel in range(4):
				var foot := corner+forward*(panel*0.69)
				if _layout.street_distance(foot) < 2.1:
					continue
				var base := _point(foot)
				_beam(out,base,base+Vector3.UP*0.75,0.12,Color("#b8a589"))
				if panel == 0 or _layout.street_distance(foot-forward*0.69) < 2.1:
					continue
				var prior := _point(foot-forward*0.69,0.51)
				_beam(out,prior,base+Vector3.UP*0.51,0.07,Color("#486453"))


func _bench(out: RefCounted, point: Vector2) -> void:
	var at := _point(point,0.17)
	for side in [-0.73,0.73]:
		_beam(out,at+Vector3(side,0,0),at+Vector3(side,0.45,0),0.11,Color("#57504a"))
	_beam(out,at+Vector3(-0.98,0.48,0),at+Vector3(0.98,0.48,0),0.26,Color("#8d6249"))


func _ground_patch(out: RefCounted, center: Vector2, span: Vector2, tint: Color,
		columns: int, rows: int, offset := 0.28, mode := 0.0) -> void:
	var step := span/Vector2(columns,rows)
	var from := center-span*0.5
	for x in columns:
		for z in rows:
			var p := from+step*Vector2(x,z)
			out.quad(_point(p,offset),_point(p+Vector2(step.x,0),offset),
				_point(p+step,offset),_point(p+Vector2(0,step.y),offset),tint,
				step.x,step.y,mode,0.0,Vector3.UP)


func _ridges(parent: Node3D, material: Material) -> void:
	var painter := Painter.new()
	for ridge in 3:
		var front := -483.0 - ridge*96.0
		var tint := Color("#4c734d").lerp(Color("#78939c"),ridge*0.37)
		for i in range(-15,16):
			var x := i*44.0
			var next_x := x+44.0
			var top := 21.0 + 20.0*absf(sin(x*0.013+ridge*1.78)) + 18.0*absf(cos(x*0.023+ridge*3.05))
			var next_top := 21.0 + 20.0*absf(sin(next_x*0.013+ridge*1.78)) + 18.0*absf(cos(next_x*0.023+ridge*3.05))
			painter.quad(Vector3(x,-18,front+28),Vector3(next_x,-18,front+28),
				Vector3(next_x,next_top,front-73),Vector3(x,top,front-73),tint,44,100,
				0.0,0.0,Vector3(0,0.7,0.7).normalized())
	painter.place(parent,"DistantRidges",material)


func _point(p: Vector2, offset := 0.0) -> Vector3:
	return Vector3(p.x,float(_layout.height(p))+offset,p.y)
