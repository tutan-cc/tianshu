extends RefCounted

const MIN := Vector2(-405, -465)
const MAX := Vector2(415, 290)
const LIBRARY := Vector2(16, 35)
const PARK := Vector2(-136, -22)
const OFFICE := Vector2(-6, -150)
# Centre, model footprint, sightline reserve, maximum building height.
const HERITAGE_SITES := {
	"park": [Vector2(-139,-25), Vector2(22,30), Vector2(30,38), 12.0],
	"capital": [Vector2(8,-208), Vector2(48,24), Vector2(48,34), 86.0],
	"office": [OFFICE, Vector2(21,19), Vector2(28,22), 63.0],
	"bar": [Vector2(17,-30), Vector2(26,18), Vector2(27,22), 21.0],
	"library": [LIBRARY, Vector2(33,27), Vector2(42,49), 19.0],
	"ktv": [Vector2(91,-39), Vector2(26,17), Vector2(26,24), 18.0],
	"boxing": [Vector2(91,126), Vector2(24,17), Vector2(25,23), 13.0],
	"alley": [Vector2(-48,20), Vector2(20,20), Vector2(24,28), 11.0],
}
const GARDEN_HOMES := Rect2(145, 59, 51, 88)
const VILLA_CANDIDATES := [
	[Vector2(173,109), 0.12], [Vector2(185,113), -0.17], [Vector2(187,129), 0.11],
	[Vector2(148,71), -0.04], [Vector2(160,79), 0.08], [Vector2(158,105), 0.06],
	[Vector2(166,121), -0.07],
]
const VILLAGE := Rect2(-87, 60, 39, 58)
const VILLAGE_LANE_Z := 88.0
const RENT_DOOR := Vector2(-73.8, 87.0)
const VILLAGE_PLOTS := [
	["rent", Vector2(-73.9,81.7), Vector2(8.2,8.5), -0.035, 10.5],
	["", Vector2(-82.4,80.3), Vector2(7.1,10.3), 0.10, 14.3],
	["", Vector2(-65.6,81.2), Vector2(6.8,8.8), 0.13, 12.8],
	["", Vector2(-56.5,78.8), Vector2(7.2,8.8), -0.18, 11.2],
	["", Vector2(-81.9,94.3), Vector2(8.5,6.9), 3.23, 9.4],
	["", Vector2(-72.9,95.3), Vector2(7.8,8.4), 3.13, 13.2],
	["", Vector2(-63.1,95.8), Vector2(9.3,8.3), 3.25, 10.6],
	["", Vector2(-54.1,94.3), Vector2(7.0,7.7), 3.19, 14.5],
	["", Vector2(-86.7,105.2), Vector2(6.5,8.6), -0.19, 11.7],
	["", Vector2(-78.2,107.0), Vector2(8.3,9.6), 0.08, 13.2],
	["", Vector2(-68.9,107.2), Vector2(8.6,8.8), -0.09, 9.2],
	["", Vector2(-58.9,108.8), Vector2(8.0,9.6), 0.18, 12.0],
	["", Vector2(-84.0,68.7), Vector2(7.3,7.4), 0.12, 11.1],
	["", Vector2(-74.7,69.4), Vector2(9.1,7.9), -0.08, 12.9],
]
const RIVER_Y := -5.2
const TOWERS := [
	[Vector2(-72,-245),Vector2(16,14),64.0,-0.21],
	[Vector2(-112,-275),Vector2(17,15),82.0,0.12],
	[Vector2(65,-247),Vector2(17,14),66.0,-0.17],
	[Vector2(102,-286),Vector2(16,15),72.0,0.12],
]
const LANDMARKS := {
	"library": ["社区图书馆", Vector2(16, 51)],
	"rent": ["出租屋", RENT_DOOR],
	"office": ["公司", Vector2(-6, -137)],
	"capital": ["投资大厦", Vector2(8, -191)],
	"boxing": ["拳击馆", Vector2(91, 114)],
	"park": ["滨河公园", Vector2(-139, -7)],
	"alley": ["后巷", Vector2(-48, 32)],
	"bar": ["1978酒吧", Vector2(17, -18)],
	"ktv": ["金色年华", Vector2(91, -28)],
}

# Main roads, hillside access streets, and slanted secondary connections.
# Coordinates are district control points, in metres on the X/Z plane.
const STREETS := [
	[10, [[-144,254],[-142,173],[-135,112],[-149,56],[-160,-6],[-158,-66],[-145,-111],[-120,-160],[-118,-218],[-133,-275],[-141,-345],[-119,-424]]],
	[8, [[-109,237],[-90,181],[-83,126],[-94,69],[-112,27],[-115,-22],[-95,-65],[-82,-111],[-67,-165],[-74,-216],[-91,-271],[-82,-349],[-72,-439]]],
	[7, [[-59,242],[-44,187],[-34,141],[-43,106],[-65,75],[-67,30],[-62,-9],[-42,-44],[-32,-87],[-39,-124],[-25,-168],[-27,-226],[-48,-283],[-27,-357],[-24,-440]]],
	[9, [[56,248],[37,198],[19,146],[8,106],[-18,77],[-23,49],[-18,10],[-26,-18],[-5,-52],[12,-96],[9,-143],[31,-177],[44,-231],[22,-274],[37,-336],[20,-411]]],
	[8, [[102,245],[107,192],[90,149],[71,106],[77,66],[75,35],[68,9],[45,-30],[57,-69],[58,-112],[76,-152],[97,-209],[84,-259],[98,-313],[77,-379],[94,-441]]],
	[10, [[181,249],[155,187],[154,134],[134,91],[132,47],[121,12],[122,-28],[110,-71],[119,-114],[138,-168],[137,-219],[126,-262],[144,-315],[149,-376],[137,-439]]],
	[7, [[237,243],[220,192],[201,151],[197,104],[177,69],[183,20],[169,-14],[174,-58],[171,-98],[187,-150],[181,-202],[179,-253],[196,-296],[185,-353],[201,-431]]],
	[7, [[302,241],[271,200],[262,136],[248,96],[235,48],[239,2],[220,-39],[222,-92],[216,-135],[238,-177],[225,-222],[243,-279],[240,-339],[251,-413]]],
	[6, [[-143,168],[-90,181],[-44,187],[4,177],[64,176],[111,162],[154,134],[201,151],[260,145]]],
	[6, [[-138,122],[-89,121],[-43,106],[8,106],[47,117],[71,106],[134,91],[178,98],[239,105]]],
	[7, [[-151,51],[-104,52],[-66,62],[-24,66],[8,83],[55,86],[82,64],[132,47],[177,69],[235,48]]],
	[7, [[-159,5],[-112,27],[-67,30],[-18,10],[21,-8],[61,-3],[111,0],[169,-14],[220,-39]]],
	[6, [[-157,-66],[-111,-56],[-77,-61],[-42,-44],[-5,-52],[40,-54],[77,-57],[112,-74],[170,-62],[223,-83]]],
	[7, [[-141,-117],[-82,-111],[-39,-124],[9,-143],[55,-126],[92,-122],[141,-128],[180,-124],[222,-131]]],
	[7, [[-120,-164],[-76,-149],[-25,-168],[31,-177],[77,-176],[121,-186],[183,-183],[234,-176]]],
	[8, [[-116,-221],[-73,-219],[-27,-226],[44,-231],[80,-244],[133,-217],[177,-227],[226,-222]]],
	[6, [[-136,-281],[-93,-272],[-48,-283],[22,-274],[84,-259],[126,-262],[171,-283],[232,-273]]],
	[6, [[-138,-338],[-86,-323],[-53,-332],[-15,-329],[37,-336],[103,-322],[144,-315],[191,-316],[235,-326]]],
	[8, [[-337,165],[-317,110],[-305,65],[-305,17],[-291,-31],[-272,-82],[-264,-129],[-260,-180],[-257,-232],[-264,-289],[-277,-347],[-265,-421]]],
	[7, [[-376,192],[-357,135],[-352,78],[-350,21],[-334,-36],[-321,-96],[-306,-155],[-303,-211],[-313,-273],[-320,-325],[-319,-397]]],
	[6, [[-390,95],[-350,78],[-305,65],[-277,57]]],
	[6, [[-389,-19],[-349,-8],[-311,-27],[-277,-37]]],
	[6, [[-387,-133],[-351,-138],[-312,-156],[-265,-144]]],
	[6, [[-387,-233],[-345,-221],[-300,-216],[-253,-206]]],
	[6, [[-389,-319],[-360,-326],[-321,-325],[-268,-310]]],
]

var roads: Array[Dictionary] = []
var plots: Array[Dictionary] = []
var _buckets: Dictionary = {}
var _road_segments: Array[Vector4] = []
var _road_zones: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func build() -> void:
	_rng.seed = 150824
	for spec in STREETS:
		var curve := Curve2D.new()
		curve.bake_interval = 4.2
		var points: Array = spec[1]
		for i in points.size():
			var p := Vector2(points[i][0], points[i][1])
			var previous: Array = points[maxi(0, i - 1)]
			var next: Array = points[mini(points.size() - 1, i + 1)]
			var tangent := (Vector2(next[0], next[1]) - Vector2(previous[0], previous[1])) * 0.16
			curve.add_point(p, -tangent, tangent)
		var width := float(spec[0])
		var baked := curve.get_baked_points()
		roads.append({"curve": curve, "width": width, "points": baked})
		for i in range(1, baked.size()):
			var a := baked[i-1]
			var b := baked[i]
			var index := _road_segments.size()
			_road_segments.append(Vector4(a.x, a.y, b.x, b.y))
			for key in _cells(Rect2(a, b - a).abs().grow(width * 0.5 + 2.0)):
				if not _road_zones.has(key):
					_road_zones[key] = []
				_road_zones[key].append(index)
			_segment_widths.append(width * 0.5)
	_reserve_story_plots()
	_reserve_garden_homes()
	for road in roads:
		for side in [-1.0, 1.0]:
			_frontages(road, side)
	_infill(Vector2(-34,-180), Vector2(152,141), 315)
	_infill(Vector2(87,41), Vector2(158,155), 350)
	_infill(Vector2(3,102), Vector2(105,89), 145)
	_infill(Vector2(2,-295), Vector2(225,135), 330)
	_infill(Vector2(-319,-158), Vector2(63,210), 225)
	_infill(Vector2(268,-41), Vector2(90,198), 210)


var _segment_widths := PackedFloat32Array()


func river_center(z: float) -> float:
	return -205.0 + sin((z + 72.0) * 0.0087) * 37.0 + z * 0.035


func river_width(z: float) -> float:
	return 65.0 + 12.0 * sin((z - 37.0) * 0.010)


func raw_height(p: Vector2) -> float:
	var x := p.x
	var z := p.y
	var east := 24.0 * exp(-Vector2((x - 166.0) / 177.0, (z - 21.0) / 215.0).length_squared())
	var south := 21.0 * exp(-Vector2((x - 67.0) / 109.0, (z - 161.0) / 90.0).length_squared())
	var ridge := 11.0 * exp(-Vector2((x + 1.0) / 112.0, (z + 148.0) / 191.0).length_squared())
	var outer := 17.0 * exp(-Vector2((x - 285.0) / 111.0, (z + 229.0) / 167.0).length_squared())
	var west := 15.0 * exp(-Vector2((x + 338.0) / 98.0, (z + 71.0) / 258.0).length_squared())
	var ripple := sin(x * 0.029 + 1.7) * cos(z * 0.025 - x * 0.009) * 3.1
	ripple += sin(z * 0.057 + x * 0.036) * 0.77
	var land := 4.0 + east + south + ridge + outer + west + ripple
	var bank_distance := absf(x - river_center(z)) - river_width(z) * 0.5
	return lerpf(-11.5, land, smoothstep(-8.0, 29.0, bank_distance))


func height(p: Vector2) -> float:
	var v := raw_height(p)
	var library_blend := smoothstep(0.0, 19.0, p.distance_to(LIBRARY))
	return lerpf(raw_height(LIBRARY), v, library_blend)


func ground_color(p: Vector2, y: float) -> Color:
	var rough := raw_height(p + Vector2(4,0)) - raw_height(p - Vector2(4,0))
	rough += absf(raw_height(p + Vector2(0,4)) - raw_height(p - Vector2(0,4)))
	var patches := sin(p.x * 0.055 + cos(p.y * 0.043)) * cos(p.y * 0.071) + sin(p.y * 0.014 + p.x * 0.022)
	var green := clampf((patches + 0.05) * 0.46 + maxf(absf(p.x) - 240.0, 0.0) * 0.007, 0, 0.94)
	var lawn := (p - PARK).abs() / Vector2(17,26)
	green = maxf(green, 0.92 * (1.0 - smoothstep(0.72, 1.15, lawn.length())))
	if VILLAGE.has_point(p):
		green *= 0.14
	var earth := Color("#a09072").lerp(Color("#77664f"), minf(absf(rough) * 0.07, 0.7))
	var grass := Color("#416b32").lerp(Color("#789343"), clampf(patches * 0.31, 0, 0.9))
	if GARDEN_HOMES.has_point(p):
		green = maxf(green,0.83)
	var result := earth.lerp(grass, green)
	return result.lerp(Color("#a59b7e"), 1.0 - smoothstep(-4.7, 2.2, y))


func _frontages(road: Dictionary, side: float) -> void:
	var curve: Curve2D = road["curve"]
	var width: float = road["width"]
	var at := 10.0 + _rng.randf_range(0.0, 11.0)
	while at < curve.get_baked_length() - 8.0:
		var p := curve.sample_baked(at)
		var forward := (curve.sample_baked(at + 2.0) - curve.sample_baked(at - 2.0)).normalized()
		var across := forward.orthogonal() * side
		var w := _rng.randf_range(7.0, 20.0) if width < 9.0 else _rng.randf_range(9.0, 23.0)
		var d := _rng.randf_range(7.5, 15.5)
		if p.y > -74.0 and _rng.randf() < 0.36:
			w *= 1.22
			d *= 0.93
		var setback := _rng.randf_range(2.1, 5.4)
		var center := p + across * (width * 0.5 + d * 0.5 + setback)
		_try_plot(center, Vector2(w,d), forward.angle() + _rng.randf_range(-0.09,0.09))
		at += w + _rng.randf_range(1.1, 5.1)


func _infill(center: Vector2, radius: Vector2, attempts: int) -> void:
	for i in attempts:
		var offset := Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf()) * radius
		var p := center + offset
		var nearest_direction := Vector2.RIGHT.rotated(_rng.randf_range(-0.8, 0.8))
		var nearby := 51.0 * 51.0
		var key := _cell(p)
		var visited := {}
		for ix in range(-1, 2):
			for iz in range(-1, 2):
				for idx in _road_zones.get(key + Vector2i(ix, iz), []):
					if visited.has(idx):
						continue
					visited[idx] = true
					var segment := _road_segments[idx]
					var a := Vector2(segment.x, segment.y)
					var b := Vector2(segment.z, segment.w)
					var ds := Geometry2D.get_closest_point_to_segment(p,a,b).distance_squared_to(p)
					if ds < nearby:
						nearby = ds
						nearest_direction = (b - a).normalized()
		_try_plot(p, Vector2(_rng.randf_range(7.5,17.0),_rng.randf_range(7.0,15.5)),
			nearest_direction.angle() + _rng.randf_range(-0.30,0.30))


func _reserve_story_plots() -> void:
	for id in HERITAGE_SITES:
		var site: Array = HERITAGE_SITES[id]
		_register(site[0],site[1],0.0,site[3],20,id)
	for row in VILLAGE_PLOTS:
		_register(row[1], row[2], row[3], row[4], 6, row[0])


func _reserve_garden_homes() -> void:
	for i in VILLA_CANDIDATES.size():
		var spec: Array = VILLA_CANDIDATES[i]
		var p: Vector2 = spec[0]
		var yaw: float = spec[1]
		var size := Vector2(9.2+float(i%3)*0.65,8.2+float(i%2)*0.7)
		var open := true
		for x in [-0.5, 0.0, 0.5]:
			for z in [-0.5, 0.0, 0.5]:
				var sample := p+Vector2((size.x+1.4)*x,(size.y+1.4)*z).rotated(yaw)
				if street_distance(sample) < 1.35:
					open = false
		if open:
			_register(p,size,yaw,5.8+float(i%4)*0.37,9)


func _try_plot(p: Vector2, size: Vector2, yaw: float) -> void:
	if p.x < MIN.x + 7 or p.x > 330 or p.y < MIN.y + 8 or p.y > MAX.y - 9:
		return
	if VILLAGE.grow(size.length() * 0.35).has_point(p) or GARDEN_HOMES.grow(size.length()*0.22).has_point(p):
		return
	for site: Array in HERITAGE_SITES.values():
		var center: Vector2 = site[0]
		var clear: Vector2 = site[2] + Vector2.ONE * size.length() * 0.29
		if ((p-center)/clear).length_squared() < 1.0:
			return
	var axis := Vector2.from_angle(yaw)
	var lateral := axis.orthogonal()
	var half := size * 0.5
	for x in [-1.0, 0.0, 1.0]:
		for z in [-1.0, 0.0, 1.0]:
			var sample: Vector2 = p + axis * (half.x + 0.7) * x + lateral * (half.y + 0.7) * z
			if height(sample) < RIVER_Y + 2.2 or street_distance(sample) < 1.05:
				return
	for tower in TOWERS:
		if _overlaps(p,size+Vector2(4,4),axis,{
				"p":tower[0],"size":tower[1]*1.18,"axis":Vector2.from_angle(tower[3])}):
			return
	var zone := Rect2(p - Vector2.ONE * size.length() * 0.5, Vector2.ONE * size.length())
	for key in _cells(zone.grow(3.0)):
		for idx in _buckets.get(key, []):
			var other: Dictionary = plots[idx]
			if _overlaps(p, size + Vector2(2,2), axis, other):
				return
	var behind_landmark := Rect2(-46,-278,91,109).has_point(p)
	var central := exp(-Vector2((p.x + 8.0) / 96.0, (p.y + 220.0) / 125.0).length_squared())
	var roll := _rng.randf()
	var kind := _rng.randi_range(0,3)
	var h := _rng.randf_range(7.0,17.0)
	if roll < central * 0.37 + 0.025 and p.y < -92:
		kind = 4 if _rng.randf() < 0.45 else 3
		h = _rng.randf_range(26.0,48.0) + central * _rng.randf_range(10.0,30.0)
	elif roll < 0.20 + central * 0.48:
		h = _rng.randf_range(16.0,28.0) + 11.0 * central
	elif roll > 0.84:
		kind = 0
		h = _rng.randf_range(5.0,11.0)
	if p.y > -53.0 and size.x > size.y * 1.30 and roll > 0.38:
		kind = 2 if roll < 0.71 else 3
		h *= 0.76
	_register(p,size,yaw,minf(h,18.0) if behind_landmark else h,kind)


func _register(p: Vector2, size: Vector2, yaw: float, h: float, kind: int, id := "") -> void:
	var index := plots.size()
	var axis := Vector2.from_angle(yaw)
	plots.append({"p":p,"size":size,"axis":axis,"yaw":yaw,"height":h,"kind":kind,"seed":_rng.randi(),"id":id})
	var span := Vector2.ONE * size.length()
	for key in _cells(Rect2(p - span * 0.5, span)):
		if not _buckets.has(key):
			_buckets[key] = []
		_buckets[key].append(index)


func landmark_footprint_contains(p: Vector2) -> bool:
	for id in HERITAGE_SITES:
		if id == "alley":
			continue
		var site: Array = HERITAGE_SITES[id]
		var center: Vector2 = site[0]
		var size: Vector2 = site[1]
		if Rect2(center-size*0.44,size*0.88).has_point(p):
			return true
	return false


func street_distance(p: Vector2) -> float:
	var d := 100.0
	for idx in _road_zones.get(_cell(p), []):
		var s := _road_segments[idx]
		var a := Vector2(s.x,s.y)
		var b := Vector2(s.z,s.w)
		d = minf(d, Geometry2D.get_closest_point_to_segment(p,a,b).distance_to(p) - _segment_widths[idx])
	return d


func _overlaps(p: Vector2, size: Vector2, axis: Vector2, other: Dictionary) -> bool:
	var other_axis: Vector2 = other["axis"]
	var delta: Vector2 = other["p"] - p
	var other_size: Vector2 = other["size"]
	if delta.length_squared() > pow((size.length() + other_size.length()) * 0.5, 2.0):
		return false
	var lateral := axis.orthogonal()
	var other_side := other_axis.orthogonal()
	for a: Vector2 in [axis, lateral, other_axis, other_side]:
		var reach := (absf(a.dot(axis)) * size.x + absf(a.dot(lateral)) * size.y
			+ absf(a.dot(other_axis)) * other_size.x + absf(a.dot(other_side)) * other_size.y) * 0.5
		if absf(a.dot(delta)) >= reach:
			return false
	return true


func _cell(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / 26.0), floori(p.y / 26.0))


func _cells(rect: Rect2) -> Array[Vector2i]:
	var start := _cell(rect.position)
	var finish := _cell(rect.end)
	var keys: Array[Vector2i] = []
	for x in range(start.x, finish.x + 1):
		for z in range(start.y, finish.y + 1):
			keys.append(Vector2i(x,z))
	return keys
