extends RefCounted

const Painter := preload("res://mountain_city/mesh_painter.gd")
const STONE := Color("#8e826e")
const ROOF := Color("#615b52")
const WOOD := Color("#814339")
const PALETTES := [
	Color("#c3a676"),Color("#b88e69"),Color("#b47857"),Color("#c5b090"),
	Color("#8f9a7d"),Color("#be9573"),Color("#bc9a86"),Color("#899c99"),
]

var _layout: RefCounted
var _mesh := Painter.new()
var _rng := RandomNumberGenerator.new()
var _collision := Painter.new()


func build(parent: Node3D, layout: RefCounted, material: Material) -> void:
	_layout = layout
	for plot: Dictionary in layout.plots:
		if int(plot["kind"]) != 20:
			_build_plot(plot)
	_skyline()
	_mesh.place(parent,"BuildingMesh",material)
	var body := StaticBody3D.new()
	body.name = "BuildingCollision"
	body.collision_layer = 2
	body.collision_mask = 0
	var collider := CollisionShape3D.new()
	var collision_mesh: ArrayMesh = _collision.surface.commit()
	var shape := collision_mesh.create_trimesh_shape()
	shape.backface_collision = true
	collider.shape = shape
	body.add_child(collider)
	parent.add_child(body)


func _build_plot(plot: Dictionary) -> void:
	_rng.seed = int(plot["seed"])
	var center: Vector2 = plot["p"]
	var size: Vector2 = plot["size"]
	var yaw: float = plot["yaw"]
	var h: float = plot["height"]
	var kind: int = plot["kind"]
	if kind >= 6:
		_build_story_district(plot, center, size, yaw, h)
		return
	var tint: Color = PALETTES[_rng.randi_range(0, PALETTES.size()-1)]
	var courtyard := kind == 2 and size.x > 12.5 and size.y > 10.0
	var ring := _footprint(center,size,yaw,5 if courtyard else kind)
	var high := -INF
	var low := INF
	for point in ring:
		var y: float = _layout.height(point)
		high = maxf(high,y)
		low = minf(low,y)
	var base := maxf(high - (high-low)*0.23, float(_layout.height(center))) + 0.08
	_mesh.prism(ring,low-1.0,base,STONE.darkened(_rng.randf_range(0.0,0.18)),ROOF,5.0,0.0,false)
	var seed := _rng.randf_range(0.0,78.0)
	if kind == 4:
		var podium := minf(h*0.24,10.0)
		_mesh.prism(ring,base,base+podium,tint.darkened(0.12),ROOF,2.0,seed)
		var upper := _footprint(center + Vector2(0.7,-0.8),size * Vector2(0.80,0.78),yaw,4)
		var crown := _footprint(center + Vector2(0.7,-0.8),size * Vector2(0.69,0.68),yaw,4)
		var tower_tint := tint.lerp(Color("#7c9098"),0.72)
		_mesh.prism(upper,base+podium,base+h-4.5,tower_tint,ROOF,4.0,seed)
		_mesh.prism(crown,base+h-4.5,base+h,crown_tint(tower_tint),ROOF,4.0,seed)
		_rooftop(center,size * 0.65,yaw,base+h,tower_tint)
	elif courtyard:
		var height := h * 0.72
		_mesh.prism(ring,base,base+height,tint,ROOF,1.0,seed)
		var spine := center + Vector2(0,-size.y*0.29).rotated(yaw)
		_mesh.prism(_rectangle(spine,Vector2(size.x * 0.86,size.y*0.29),yaw),
			base+height,base+h,tint.darkened(0.075),ROOF,1.0,seed)
		var wing := center + Vector2(-size.x*0.33,size.y*0.10).rotated(yaw)
		_rooftop(wing,Vector2(size.x*0.36,size.y*0.59),yaw,base+height,tint)
	elif kind == 3 and h > 11.0:
		var cut := minf(h * 0.50,9.4)
		_mesh.prism(ring,base,base+cut,tint.darkened(0.06),ROOF,2.0,seed)
		var upper_center := center + Vector2(1.6,1.0).rotated(yaw)
		var upper := _footprint(upper_center,size * Vector2(0.75,0.84),yaw,1)
		_mesh.prism(upper,base+cut,base+h,tint,ROOF,1.0,seed)
		_rooftop(upper_center,size * 0.77,yaw,base+h,tint)
	else:
		_mesh.prism(ring,base,base+h,tint,ROOF,1.0,seed)
		if kind == 0:
			_hip(center,size * 1.10,yaw,base+h,minf(2.7,size.y*0.21),
				ROOF.lerp(Color("#8c5944"),_rng.randf_range(0.12,0.68)))
		else:
			_rooftop(center,size,yaw,base+h,tint)
			if kind == 2 or (_rng.randf() > 0.62 and h > 12.0):
				_balconies(center,size,yaw,base,h,tint)
		if h < 18.0 and _rng.randf() < 0.53:
			var front := center + Vector2(0,size.y*0.48).rotated(yaw)
			_mesh.prism(_rectangle(front,Vector2(size.x * 0.69,1.05),yaw),
				base+2.65,base+2.97,tint.darkened(0.39),ROOF)
	_add_collision(ring,low-1.0,base+h)
	if not str(plot["id"]).is_empty():
		var door := center + Vector2(size.x * 0.18,size.y * 0.48).rotated(yaw)
		_mesh.prism(_rectangle(door,Vector2(1.8,0.29),yaw),base,base+2.69,Color("#533f34"),WOOD)
		var sign := door + Vector2(0,0.20).rotated(yaw)
		_mesh.prism(_rectangle(sign,Vector2(2.84,0.16),yaw),base+2.75,base+3.18,Color("#3b5946"),ROOF)


func _build_story_district(plot: Dictionary, p: Vector2, size: Vector2, yaw: float, h: float) -> void:
	var corners := _rectangle(p, size, yaw)
	var low := INF
	var high := -INF
	for corner in corners:
		var y: float = _layout.height(corner)
		low = minf(low,y)
		high = maxf(high,y)
	var base := high + 0.1
	var kind: int = plot["kind"]
	if kind == 6:
		_village_home(p,size,yaw,base,h,not str(plot["id"]).is_empty())
	elif kind == 7:
		_office(p,size,yaw,base,h)
	elif kind == 9:
		_villa(p,size,yaw,base,h)
	else:
		_library(p,size,yaw,base,h)
	_mesh.prism(corners,low-1.0,base,Color("#84786a"),ROOF,5.0,0.0,false)
	_add_collision(corners,low-1.0,base+h)


func _village_home(p: Vector2, size: Vector2, yaw: float, y: float, h: float, rental: bool) -> void:
	var walls := [Color("#c7b49b"),Color("#ad785c"),Color("#9ea49c"),Color("#af9f88"),
		Color("#bc8a72"),Color("#b2aca1")]
	var tint: Color = walls[_rng.randi_range(0,walls.size()-1)]
	if rental:
		tint = Color("#c9ad88")
	var wall_mode := 9.0 if tint.r > 0.64 and tint.g < 0.58 else 1.0
	var floors := roundi(h/2.8)
	var level := h/floors
	var edge := size.y*0.5
	var front := p+Vector2(0,edge).rotated(yaw)
	_mesh.prism(_rectangle(p,size,yaw),y,y+h,tint,Color("#777573"),wall_mode,_rng.randf_range(2,73))
	_mesh.prism(_rectangle(p,size+Vector2(0.32,0.32),yaw),y+h-0.11,y+h+0.11,tint.darkened(0.34),ROOF)
	_rooftop(p,size*0.98,yaw,y+h+0.1,tint)
	var tank := p+Vector2(-size.x*0.20,-size.y*0.18).rotated(yaw)
	_mesh.prism(_round(tank,0.72,14),y+h+0.12,y+h+1.5,Color("#929b99"),Color("#b8bcba"))
	var stairhead := p+Vector2(size.x*0.22,-size.y*0.17).rotated(yaw)
	_mesh.prism(_rectangle(stairhead,Vector2(1.9,2.2),yaw),y+h+0.11,y+h+2.0,tint.darkened(0.17),ROOF)
	for row in range(1,floors):
		var at := y+row*level
		var balcony := front+Vector2(0,0.29).rotated(yaw)
		_mesh.prism(_rectangle(balcony,Vector2(size.x*0.85,0.73),yaw),at-0.10,at+0.05,tint,ROOF)
		var bars := balcony+Vector2(0,0.33).rotated(yaw)
		_mesh.prism(_rectangle(bars,Vector2(size.x*0.84,0.055),yaw),at+0.65,at+0.72,Color("#4d504e"),ROOF)
		for post in range(7):
			var q := bars+Vector2(lerpf(-size.x*0.39,size.x*0.39,post/6.0),0).rotated(yaw)
			_mesh.prism(_rectangle(q,Vector2(0.04,0.05),yaw),at+0.04,at+0.68,Color("#535652"),ROOF)
		if row == 1 or _rng.randf() < 0.52:
			var ac := front+Vector2(size.x*0.36,0.16).rotated(yaw)
			_mesh.prism(_rectangle(ac,Vector2(0.63,0.35),yaw),at+0.13,at+0.57,Color("#b4b0a5"),ROOF)
		if row == 2:
			for i in 3:
				var cloth := bars+Vector2(-0.6+i*0.37,0.05).rotated(yaw)
				var cloth_colors := [Color("#8b4544"),Color("#baad8f"),Color("#5a7881")]
				_mesh.prism(_rectangle(cloth,Vector2(0.25,0.025),yaw),at+0.35,at+0.67,cloth_colors[i],ROOF)
	var door := front+Vector2(0,0.08).rotated(yaw)
	_mesh.prism(_rectangle(door,Vector2(1.72,0.21),yaw),y,y+2.38,Color("#4d5754"),ROOF,0.0 if rental else 10.0)
	_mesh.prism(_rectangle(door+Vector2(0,0.31).rotated(yaw),Vector2(1.9,0.74),yaw),
		y-0.13,y+0.10,Color("#807972"),ROOF,5.0)
	var canopy := front+Vector2(0,0.58).rotated(yaw)
	_mesh.prism(_rectangle(canopy,Vector2(3.3 if rental else size.x*0.70,1.12),yaw),
		y+2.48,y+2.63,Color("#325b55") if rental else tint.darkened(0.40),ROOF)
	if rental:
		var frame := Color("#606d65")
		for rail in range(6):
			var bar := door+Vector2(-0.72+rail*0.28,0.14).rotated(yaw)
			_mesh.prism(_rectangle(bar,Vector2(0.061,0.075),yaw),y+0.25,y+2.04,frame,ROOF)
		var lintel := door+Vector2(0,0.14).rotated(yaw)
		_mesh.prism(_rectangle(lintel,Vector2(1.72,0.07),yaw),y+1.91,y+2.03,frame,ROOF)
		_mesh.prism(_rectangle(front+Vector2(0.83,0.15).rotated(yaw),Vector2(0.56,0.08),yaw),
			y+2.71,y+3.06,Color("#45666b"),ROOF)


func _office(p: Vector2, size: Vector2, yaw: float, y: float, h: float) -> void:
	var glass := Color("#32667f")
	var concrete := Color("#c1ae92")
	var bronze := Color("#b59056")
	_mesh.prism(_footprint(p,size,yaw,4),y,y+5.0,Color("#24434f"),ROOF,12.0,5.0)
	var tower := p+Vector2(0,-1.0).rotated(yaw)
	var rings := [
		_footprint(tower,size*Vector2(0.92,0.87),yaw,4),
		_footprint(tower+Vector2(0.40,-0.42),size*Vector2(0.80,0.72),yaw,4),
		_footprint(tower+Vector2(0.58,-0.90),size*Vector2(0.65,0.59),yaw,4),
	]
	var bands := [5.0,h*0.60,h*0.83,h]
	for tier in rings.size():
		var ring: PackedVector2Array = rings[tier]
		var bottom: float = y + bands[tier]
		var top: float = y + bands[tier+1]
		_mesh.prism(ring,bottom,top-0.28,glass.lightened(tier*0.038),ROOF,11.0,tier*7.0)
		_mesh.prism(ring,top-0.28,top,bronze,ROOF)
		for corner in ring:
			_mesh.prism(_rectangle(corner,Vector2(0.18,0.18),yaw),bottom,top,bronze,bronze)
	var penthouse := _footprint(tower,size*0.43,yaw,4)
	_mesh.prism(penthouse,y+h,y+h+2.55,Color("#244653"),ROOF,11.0)
	_mesh.prism(penthouse,y+h+2.53,y+h+2.84,bronze,bronze)
	var front := p+Vector2(0,size.y*0.48).rotated(yaw)
	var entry := front+Vector2(0,0.52).rotated(yaw)
	_mesh.prism(_rectangle(entry,Vector2(9.15,1.25),yaw),y,y+3.8,Color("#325a6a"),ROOF,12.0)
	var canopy := front+Vector2(0,2.45).rotated(yaw)
	_mesh.prism(_rectangle(canopy,Vector2(13.0,5.0),yaw),y+4.16,y+4.54,concrete,ROOF)
	for side in [-1.0,1.0]:
		var pillar := canopy+Vector2(side*5.6,1.6).rotated(yaw)
		_mesh.prism(_rectangle(pillar,Vector2(0.40,0.52),yaw),y,y+4.16,concrete,ROOF)
	_mesh.prism(_rectangle(canopy+Vector2(0,2.45).rotated(yaw),Vector2(13.2,0.13),yaw),
		y+4.19,y+4.53,bronze,ROOF)


func _villa(p: Vector2, size: Vector2, yaw: float, y: float, h: float) -> void:
	var wall_colors := [Color("#edca99"),Color("#ead4ae"),Color("#daa782"),Color("#e8bc95")]
	var roof_colors := [Color("#a8482e"),Color("#734a3d"),Color("#b2593c"),Color("#5e5e50")]
	var index := _rng.randi_range(0,3)
	var walls: Color = wall_colors[index]
	var roof: Color = roof_colors[index]
	var trim := Color("#e9cba1")
	var iron := Color("#2f5043")
	var main := p+Vector2(-0.48,0).rotated(yaw)
	_mesh.prism(_rectangle(main,size*Vector2(0.87,0.95),yaw),y,y+h,walls,ROOF,1.0,16.0)
	_hip(main,size*Vector2(0.95,1.04),yaw,y+h,1.85,roof)
	var wing := p+Vector2(size.x*0.30,-size.y*0.07).rotated(yaw)
	_mesh.prism(_rectangle(wing,size*Vector2(0.34,0.71),yaw),y,y+h*0.62,walls.darkened(0.08),ROOF,1.0,7.0)
	_hip(wing,size*Vector2(0.38,0.79),yaw,y+h*0.62,0.94,roof.darkened(0.06))
	var front := p+Vector2(-0.42,size.y*0.46).rotated(yaw)
	var porch := front+Vector2(0,0.52).rotated(yaw)
	_mesh.prism(_rectangle(porch,Vector2(4.8,1.34),yaw),y-0.18,y+0.12,trim,trim)
	_mesh.prism(_rectangle(porch,Vector2(5.1,1.68),yaw),y+2.47,y+2.67,trim,ROOF)
	_hip(porch,Vector2(5.35,1.80),yaw,y+2.67,0.57,roof)
	for side in [-1.0,1.0]:
		var column := porch+Vector2(side*2.05,0.49).rotated(yaw)
		_mesh.prism(_rectangle(column,Vector2(0.17,0.18),yaw),y+0.10,y+2.49,trim,trim)
	var door := front+Vector2(0,0.12).rotated(yaw)
	_mesh.prism(_rectangle(door,Vector2(1.37,0.31),yaw),y,y+2.23,Color("#654539"),ROOF)
	for side in [-1.0,1.0]:
		var shutters := front+Vector2(side*2.18,0.12).rotated(yaw)
		_mesh.prism(_rectangle(shutters,Vector2(1.02,0.18),yaw),y+3.57,y+4.87,iron,ROOF)
	var chimney := p+Vector2(-size.x*0.22,-size.y*0.19).rotated(yaw)
	_mesh.prism(_rectangle(chimney,Vector2(0.56,0.51),yaw),y+h,y+h+1.91,Color("#a16d55"),trim)
	var planting := p+Vector2(size.x*0.34,size.y*0.49).rotated(yaw)
	_mesh.prism(_rectangle(planting,Vector2(1.8,0.57),yaw),y-0.12,y+0.33,trim,Color("#557b41"))
	for shift in [-0.56,0.0,0.56]:
		var greenery := planting+Vector2(shift,0).rotated(yaw)
		_mesh.prism(_round(greenery,0.28,7),y+0.31,y+0.52,Color("#4c793c"),Color("#6c984b"))


func _library(p: Vector2, size: Vector2, yaw: float, y: float, h: float) -> void:
	var concrete := Color("#bdbaac")
	var brick := Color("#986b55")
	_mesh.prism(_rectangle(p,size,yaw),y,y+h,concrete,ROOF,1.0,47.0)
	var east := p+Vector2(size.x*0.22,0.24).rotated(yaw)
	_mesh.prism(_rectangle(east,Vector2(size.x*0.48,size.y*0.82),yaw),y+h,y+h+1.4,brick,ROOF)
	var lobby := p+Vector2(-size.x*0.18,size.y*0.48).rotated(yaw)
	_mesh.prism(_rectangle(lobby,Vector2(6.0,0.90),yaw),y,y+4.4,Color("#526d76"),ROOF,4.0)
	var fascia := p+Vector2(0,size.y*0.48+0.26).rotated(yaw)
	_mesh.prism(_rectangle(fascia,Vector2(size.x*0.98,0.92),yaw),y+h-0.38,y+h,brick,ROOF)


func crown_tint(tint: Color) -> Color:
	return tint.lightened(0.13)


func _rooftop(p: Vector2, size: Vector2, yaw: float, y: float, tint: Color) -> void:
	var parapet := tint.darkened(0.08)
	if size.x > 10.0 and size.y > 8.5:
		var width := size.x * 0.73
		var depth := size.y * 0.73
		for side in [-1.0,1.0]:
			var edge := p + Vector2(0,depth*0.5*side).rotated(yaw)
			_mesh.prism(_rectangle(edge,Vector2(width,0.35),yaw),y,y+0.39,parapet,parapet)
		var shed := p+Vector2(size.x*0.12,-size.y*0.10).rotated(yaw)
		_mesh.prism(_rectangle(shed,Vector2(size.x*0.25,size.y*0.28),yaw),
			y,y+_rng.randf_range(0.9,1.75),parapet,ROOF.darkened(0.1))


func _balconies(p: Vector2, size: Vector2, yaw: float, y: float, h: float, tint: Color) -> void:
	var start := Vector2(-size.x * 0.11,size.y * 0.5+0.34)
	for i in range(1, mini(9,floori((h - 0.6)/3.05))):
		var slab := p+start.rotated(yaw)
		var at := y + i*3.05
		_mesh.prism(_rectangle(slab,Vector2(size.x*0.36,1.14),yaw),at,at+0.19,tint,ROOF)
		var rail := slab+Vector2(0,0.49).rotated(yaw)
		_mesh.prism(_rectangle(rail,Vector2(size.x*0.36,0.10),yaw),
			at+0.2,at+0.83,tint.darkened(0.46),ROOF)


func _footprint(p: Vector2, size: Vector2, yaw: float, kind: int) -> PackedVector2Array:
	var outline: PackedVector2Array
	match kind:
		2:
			outline = PackedVector2Array([Vector2(-0.5,-0.5),Vector2(0.5,-0.5),Vector2(0.5,-0.03),
				Vector2(0.06,-0.03),Vector2(0.06,0.5),Vector2(-0.5,0.5)])
		3:
			outline = PackedVector2Array([Vector2(-0.5,-0.5),Vector2(0.50,-0.43),Vector2(0.48,0.29),
				Vector2(0.31,0.5),Vector2(-0.50,0.5)])
		5:
			outline = PackedVector2Array([Vector2(-0.5,-0.5),Vector2(0.5,-0.5),Vector2(0.5,0.5),
				Vector2(0.24,0.5),Vector2(0.24,-0.10),Vector2(-0.18,-0.10),Vector2(-0.18,0.5),Vector2(-0.5,0.5)])
		4:
			outline = PackedVector2Array([Vector2(-0.33,-0.50),Vector2(0.34,-0.50),Vector2(0.50,-0.31),
				Vector2(0.50,0.32),Vector2(0.34,0.50),Vector2(-0.34,0.50),Vector2(-0.50,0.33),Vector2(-0.50,-0.34)])
		_:
			return _rectangle(p,size,yaw)
	for i in outline.size():
		outline[i] = p + (outline[i]*size).rotated(yaw)
	return outline


func _rectangle(p: Vector2, size: Vector2, yaw := 0.0) -> PackedVector2Array:
	var a := Vector2(size.x*0.5,0).rotated(yaw)
	var b := Vector2(0,size.y*0.5).rotated(yaw)
	return PackedVector2Array([p-a-b,p+a-b,p+a+b,p-a+b])


func _hip(p: Vector2, size: Vector2, yaw: float, y: float, rise: float, color: Color) -> void:
	var outside := _rectangle(p,size,yaw)
	var inner := _rectangle(p,size*Vector2(0.48,0.065),yaw)
	for i in 4:
		var j := (i+1)%4
		_mesh.quad(_world(outside[i],y),_world(outside[j],y),_world(inner[j],y+rise),_world(inner[i],y+rise),
			color,outside[i].distance_to(outside[j]),size.y*0.51,6.0)
	_mesh.roof(inner,y+rise,color,6.0)


func _round(p: Vector2, radius: float, count: int, yaw := 0.0, stretch := Vector2.ONE) -> PackedVector2Array:
	var result := PackedVector2Array()
	for i in count:
		result.append(p+Vector2.from_angle(yaw+TAU*i/count)*radius*stretch)
	return result


func _skyline() -> void:
	for row: Array in _layout.TOWERS:
		var p: Vector2 = row[0]
		var size: Vector2 = row[1]
		var h: float = row[2]
		var yaw: float = row[3]
		var y: float = _layout.height(p)
		var body := Color("#86969b")
		var plinth := _footprint(p,size*1.18,yaw,4)
		_mesh.prism(plinth,y-4,y+9,body.darkened(0.12),ROOF,2.0)
		_add_collision(plinth,y-4,y+h)
		_mesh.prism(_footprint(p,size,yaw,4),y+9,y+h*0.67,body,ROOF,4.0,17.0)
		_mesh.prism(_footprint(p+Vector2(0.8,0.9),size*0.80,yaw,4),y+h*0.67,y+h-5.5,body.lightened(0.10),ROOF,4.0,14.0)
		_mesh.prism(_footprint(p+Vector2(0.8,0.9),size*0.63,yaw,4),y+h-5.5,y+h,body.darkened(0.15),ROOF,4.0,12.0)


func _world(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x,y,p.y)


func _add_collision(ring: PackedVector2Array, low: float, high: float) -> void:
	_collision.prism(ring,low,high,Color.WHITE,Color.WHITE)
