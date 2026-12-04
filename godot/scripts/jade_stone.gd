class_name JadeStone
extends Node3D
## 一块 3D 原石：photogrammetry 皮壳 + 开窗（挖球缺，露出翡翠）+ 切开（沿中轴裁成两半，补剖面）
## 由 jade.gd 创建，数据仍由 jade.gd 管；这里只管"看得见的手术"。

const MESH_PATH := "res://art/models/jade/beryl_stone.fbx"
const MODEL_DIR := "res://art/models/jade"
const SHADER_PATH := "res://art/shaders/jade_stone.gdshader"
const JADE_DIR := "res://art/textures/jade/"

# 开窗尺寸都是“石头最大边的比例”，换多大的模型都不会跑偏：
#   圆口半径 = 0.144 × 最大边，球心埋深 = 0.09 × 最大边
const CAP_EDGE := 0.0005      # 剖面沿法线微移，压住接缝
const FIT_SIZE := 0.112       # 不管原模型多大，最大边统一缩到这么大（再乘 STONE_SCALE）

static var _mesh: Mesh = null
static var _aabb := AABB()
static var _mesh_cache: Dictionary = {}
static var _shader: Shader = null
static var _tex_cache: Dictionary = {}
static var _stone_tex_cache: Dictionary = {}

var quality := "float"
var opened := false
var is_cut := false
var index := 0
var busy := false
var settled := false
var tint := Color(0.66, 0.62, 0.55)
var model_path := ""
var _used_mesh: Mesh = null
var _tex_prefix := "beryl"
# 每块石头的剖面纹理随机变换（旋转/缩放/平移），避免切口长得一模一样
var uv_off := Vector2.ZERO
var uv_rot := 0.0
var uv_scale := 1.4

var _center := Vector3.ZERO
var _size := Vector3.ONE
var _dim := 0.111
var _fit := 1.0
var _mesh_off := Vector3.ZERO
var _root: Node3D
var _shell: MeshInstance3D
var _body: StaticBody3D
var _cut_a: Node3D
var _cut_b: Node3D
var _half_a: MeshInstance3D
var _half_b: MeshInstance3D
var _cap_a: MeshInstance3D
var _cap_b: MeshInstance3D
var _window: Node3D
var _window_light: OmniLight3D
var _ring: MeshInstance3D
var _shell_mat: ShaderMaterial
var _hover := false
var _selected := false
var _spin := 0.0
var _spin_on := true
var _lift := 0.0
var _base_y := 0.0


# ── 静态资产 ──────────────────────────────────────────────
## art/models/jade 下所有三维文件都可以当原石用（丢进来就生效，按文件名排序）
static func model_paths() -> Array:
	var out: Array = []
	var dir := DirAccess.open(MODEL_DIR)
	if dir == null:
		return out
	for f in dir.get_files():
		var low := f.to_lower()
		if low.ends_with(".fbx") or low.ends_with(".glb") or low.ends_with(".gltf") or low.ends_with(".obj"):
			out.append(MODEL_DIR + "/" + f)
	out.sort()
	if out.is_empty() and ResourceLoader.exists(MESH_PATH):
		out.append(MESH_PATH)
	return out


static func mesh_for(path: String) -> Mesh:
	if _mesh_cache.has(path):
		return _mesh_cache[path]
	var m: Mesh = null
	if ResourceLoader.exists(path):
		var ps := load(path) as PackedScene
		if ps != null:
			var n := ps.instantiate()
			var mi := _find_mesh(n)
			if mi != null and mi.mesh != null:
				m = mi.mesh
				if path == MESH_PATH or _aabb.size == Vector3.ZERO:
					_aabb = m.get_aabb()
			n.free()
	_mesh_cache[path] = m
	return m


static func stone_mesh() -> Mesh:
	if _mesh == null:
		_mesh = mesh_for(MESH_PATH)
	return _mesh


static func _find_mesh(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n as MeshInstance3D
	for c in n.get_children():
		var r := _find_mesh(c)
		if r != null:
			return r
	return null


static func stone_aabb() -> AABB:
	if _mesh == null:
		stone_mesh()
	return _aabb


static func tex(file: String) -> Texture2D:
	if _tex_cache.has(file):
		return _tex_cache[file]
	var p := JADE_DIR + file + ".png"
	var t: Texture2D = null
	if ResourceLoader.exists(p):
		t = load(p) as Texture2D
	_tex_cache[file] = t
	return t


## 每块石头自己的皮壳贴图：art/models/jade/<模型名>_albedo/_normal/_orm.png
static func stone_tex(prefix: String, kind: String) -> Texture2D:
	var key := prefix + "|" + kind
	if _stone_tex_cache.has(key):
		return _stone_tex_cache[key]
	var p := "res://art/models/jade/%s_%s.png" % [prefix, kind]
	if not ResourceLoader.exists(p):
		p = "res://art/models/jade/beryl_%s.png" % kind
	var t: Texture2D = null
	if ResourceLoader.exists(p):
		t = load(p) as Texture2D
	_stone_tex_cache[key] = t
	return t


## 种水 → 观感参数
static func look_of(q: String) -> Dictionary:
	match q:
		"glass":
			return {"tex": "jade_glass", "rough": 0.05, "emit": 0.55, "name": "满色·冰种", "tint": Color(0.86, 1.0, 0.92)}
		"apple":
			return {"tex": "jade_apple", "rough": 0.14, "emit": 0.30, "name": "阳绿·糯冰", "tint": Color(0.95, 1.0, 0.86)}
		"float":
			return {"tex": "jade_float", "rough": 0.28, "emit": 0.14, "name": "飘花·糯种", "tint": Color(0.90, 1.0, 0.95)}
		_:
			return {"tex": "jade_bean", "rough": 0.55, "emit": 0.04, "name": "灰底·豆种", "tint": Color(0.95, 0.95, 0.90)}


static func jade_material(q: String, cut_face := false) -> StandardMaterial3D:
	var lk := look_of(q)
	var base := str(lk["tex"])
	var m := StandardMaterial3D.new()
	var alb := tex(base)
	if alb != null:
		m.albedo_texture = alb
		m.albedo_color = lk["tint"] * Color(0.66, 0.88, 0.72) if cut_face else lk["tint"]
	var nrm := tex(base + "_n")
	if nrm != null:
		m.normal_enabled = true
		m.normal_texture = nrm
		m.normal_scale = 0.55 if cut_face else 0.25
	m.roughness = 0.62 if cut_face else float(lk["rough"])
	m.metallic = 0.0
	m.metallic_specular = 0.38 if cut_face else 0.62
	if not cut_face:
		m.clearcoat_enabled = true
		m.clearcoat = 0.30
		m.clearcoat_roughness = 0.10
	if alb != null:
		m.emission_enabled = true
		m.emission_texture = alb
		m.emission = Color(0.34, 1.0, 0.62)
		m.emission_energy_multiplier = float(lk["emit"]) * (0.28 if cut_face else 0.7)
	if cut_face:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.vertex_color_use_as_albedo = true
	return m


# ── 建立 ──────────────────────────────────────────────────
func setup(idx: int, q: String) -> void:
	index = idx
	quality = q
	_build()


func _build() -> void:
	var mesh: Mesh = null
	if model_path != "":
		mesh = mesh_for(model_path)
	if mesh == null:
		mesh = stone_mesh()
	if mesh == null:
		push_warning("[jade] 原石模型缺失，退化为球体")
		var sm := SphereMesh.new()
		sm.radius = 0.055
		sm.height = 0.09
		mesh = sm
	_used_mesh = mesh
	_tex_prefix = "beryl"
	if model_path != "":
		_tex_prefix = model_path.get_file().get_basename().replace("_stone", "")
	_aabb = mesh.get_aabb()
	_center = _aabb.get_center()
	_size = _aabb.size
	_dim = maxf(_size.x, maxf(_size.y, _size.z))
	if _dim < 0.0005:
		_dim = 0.111
	_fit = clampf(FIT_SIZE / _dim, 0.02, 40.0)
	_mesh_off = Vector3(0.0, _size.y * 0.5, 0.0) - _center

	_root = Node3D.new()
	_root.name = "Root"
	_root.scale = Vector3.ONE * _fit
	add_child(_root)

	if _shader == null and ResourceLoader.exists(SHADER_PATH):
		_shader = load(SHADER_PATH) as Shader

	_shell_mat = _make_shell_material(9999.0, -9999.0)
	_shell = MeshInstance3D.new()
	_shell.name = "Shell"
	_shell.mesh = mesh
	_shell.position = _mesh_off
	_shell.material_override = _shell_mat
	_shell.extra_cull_margin = 0.25
	_root.add_child(_shell)

	_body = StaticBody3D.new()
	_body.name = "Pick"
	_body.collision_layer = 1
	_body.collision_mask = 0
	_body.set_meta("stone", self)
	var cs := CollisionShape3D.new()
	cs.shape = mesh.create_trimesh_shape()
	cs.position = _mesh_off
	_body.add_child(cs)
	_root.add_child(_body)

	_cut_a = Node3D.new()
	_cut_a.name = "CutA"
	_cut_b = Node3D.new()
	_cut_b.name = "CutB"
	_root.add_child(_cut_a)
	_root.add_child(_cut_b)

	_half_a = _make_half(mesh, _make_shell_material(_center.x, -9999.0), "HalfA")
	_half_b = _make_half(mesh, _make_shell_material(9999.0, _center.x), "HalfB")
	_half_a.visible = false
	_half_b.visible = false
	_cut_a.add_child(_half_a)
	_cut_b.add_child(_half_b)

	var cap_up := _build_cap_mesh(1.0)
	var cap_dn := _build_cap_mesh(-1.0)
	# 每块石头的玉肉色调也略作区分（偏黄绿 ↔ 偏蓝绿）
	var jt := (uv_off.x - 0.5) * 2.0
	var jade_tint := Color(1.0 + jt * 0.14, 1.0 - absf(jt) * 0.05, 1.0 - jt * 0.22)
	if cap_up != null:
		_cap_a = MeshInstance3D.new()
		_cap_a.mesh = cap_up
		var ma := jade_material(quality, true)
		ma.albedo_color = ma.albedo_color * jade_tint
		_cap_a.material_override = ma
		_cap_a.position = Vector3(CAP_EDGE, 0.0, 0.0)
		_cap_a.visible = false
		_cut_a.add_child(_cap_a)
	if cap_dn != null:
		_cap_b = MeshInstance3D.new()
		_cap_b.mesh = cap_dn
		var mb := jade_material(quality, true)
		mb.albedo_color = mb.albedo_color * jade_tint
		_cap_b.material_override = mb
		_cap_b.position = Vector3(-CAP_EDGE, 0.0, 0.0)
		_cap_b.visible = false
		_cut_b.add_child(_cap_b)

	_window = Node3D.new()
	_window.name = "Window"
	_window.visible = false
	_root.add_child(_window)

	_ring = _make_ring()
	_ring.visible = false
	add_child(_ring)


func _make_half(mesh: Mesh, mat: Material, nm: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = mesh
	mi.position = _mesh_off
	mi.material_override = mat
	mi.extra_cull_margin = 0.25
	return mi


func _make_shell_material(cut_x: float, cut_x2: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	if _shader != null:
		m.shader = _shader
		m.set_shader_parameter("albedo_tex", stone_tex(_tex_prefix, "albedo"))
		m.set_shader_parameter("normal_tex", stone_tex(_tex_prefix, "normal"))
		m.set_shader_parameter("orm_tex", stone_tex(_tex_prefix, "orm"))
		m.set_shader_parameter("cut_x", cut_x)
		m.set_shader_parameter("cut_x2", cut_x2)
		m.set_shader_parameter("hole_radius", 0.0)
		m.set_shader_parameter("hole_center", Vector3(0.0, 9999.0, 0.0))
		m.set_shader_parameter("rough_mul", 1.15)
		m.set_shader_parameter("rough_add", 0.10)
		m.set_shader_parameter("ao_amount", 0.9)
		m.set_shader_parameter("tint", tint)
	return m


# ── 剖面：网格与 X=0 平面求交 → 轮廓 → 三角扇 ────────────
func _build_cap_mesh(nrm_sign: float) -> ArrayMesh:
	var mesh: Mesh = _used_mesh if _used_mesh != null else stone_mesh()
	if mesh == null:
		return null
	var pts := PackedVector2Array()
	for s in range(mesh.get_surface_count()):
		var arr = mesh.surface_get_arrays(s)
		if arr == null or arr.size() < Mesh.ARRAY_MAX:
			continue
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		if verts == null or verts.size() < 3:
			continue
		var idx = arr[Mesh.ARRAY_INDEX]
		var tri_count := 0
		var use_idx: bool = idx != null and idx.size() > 0
		if use_idx:
			tri_count = int((idx as PackedInt32Array).size() / 3)
		else:
			tri_count = int(verts.size() / 3)
		for t in range(tri_count):
			var a: Vector3
			var b: Vector3
			var c: Vector3
			if use_idx:
				var pi: PackedInt32Array = idx
				a = verts[pi[t * 3]]
				b = verts[pi[t * 3 + 1]]
				c = verts[pi[t * 3 + 2]]
			else:
				a = verts[t * 3]
				b = verts[t * 3 + 1]
				c = verts[t * 3 + 2]
			a += _mesh_off
			b += _mesh_off
			c += _mesh_off
			if (a.x > 0.0 and b.x > 0.0 and c.x > 0.0) or (a.x < 0.0 and b.x < 0.0 and c.x < 0.0):
				continue
			_cross_plane(a, b, pts)
			_cross_plane(b, c, pts)
			_cross_plane(c, a, pts)
	if pts.size() < 3:
		return null
	var hull := _contour(pts)
	if hull.size() < 3:
		return null

	var mn := Vector2(1e9, 1e9)
	var mx := Vector2(-1e9, -1e9)
	for p in hull:
		mn = Vector2(minf(mn.x, p.x), minf(mn.y, p.y))
		mx = Vector2(maxf(mx.x, p.x), maxf(mx.y, p.y))
	var span := Vector2(maxf(mx.x - mn.x, 0.0001), maxf(mx.y - mn.y, 0.0001))
	var centroid := Vector2.ZERO
	for p in hull:
		centroid += p
	centroid /= float(hull.size())
	# 轮廓向外放大 2%：保证剖面把切口完全盖住，不留缝
	var grown := PackedVector2Array()
	for p in hull:
		grown.append(centroid + (p - centroid) * 1.02)
	hull = grown

	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var uvs := PackedVector2Array()
	var ids := PackedInt32Array()
	var nrm := Vector3(nrm_sign, 0.0, 0.0)

	# 每块石头的剖面纹理都要不一样：随机旋转/缩放/平移 + 边缘压暗（皮壳过渡）
	var cols := PackedColorArray()
	var uv_c := _cap_uv(centroid, mn, span)
	vs.append(Vector3(0.0, centroid.x, centroid.y))
	ns.append(nrm)
	uvs.append(uv_c)
	cols.append(Color(1.0, 1.0, 1.0))
	for p in hull:
		vs.append(Vector3(0.0, p.x, p.y))
		ns.append(nrm)
		uvs.append(_cap_uv(p, mn, span))
		var d := (p - centroid).length() / maxf(span.length() * 0.5, 0.0001)
		var shade := clampf(0.50 + 0.50 * (1.0 - d), 0.30, 1.0)
		# 边缘往皮壳色偏（玉肉外圈有一道棉/锈），不要只是一圈黑
		cols.append(Color(shade * 0.92, shade * 0.74, shade * 0.56))
	for i in range(hull.size()):
		ids.append(0)
		ids.append(i + 1)
		ids.append((i + 1) % hull.size() + 1)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vs
	arrays[Mesh.ARRAY_NORMAL] = ns
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = ids
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return am


## 剖面 UV：按石头自己的随机种子做旋转/缩放/平移，保证没有两块切口长得一样
func _cap_uv(p: Vector2, mn: Vector2, span: Vector2) -> Vector2:
	var uv := Vector2((p.x - mn.x) / span.x, (p.y - mn.y) / span.y) - Vector2(0.5, 0.5)
	uv = uv.rotated(uv_rot) * uv_scale
	return uv + uv_off + Vector2(0.5, 0.5)


func _cross_plane(p: Vector3, q: Vector3, pts: PackedVector2Array) -> void:
	if (p.x > 0.0 and q.x > 0.0) or (p.x < 0.0 and q.x < 0.0):
		return
	if is_equal_approx(p.x, q.x):
		return
	var t := -p.x / (q.x - p.x)
	if t <= 0.0 or t >= 1.0:
		return
	var m := p.lerp(q, t)
	pts.append(Vector2(m.y, m.z))


## 把截面点按绕质心的角度排成轮廓（不是凸包，能保住原石的凹凸）
func _contour(pts: PackedVector2Array) -> PackedVector2Array:
	var c := Vector2.ZERO
	for p in pts:
		c += p
	c /= float(pts.size())
	var keyed: Array = []
	for p in pts:
		var d := p - c
		if d.length() < 0.0004:
			continue
		keyed.append({"a": atan2(d.y, d.x), "p": p})
	if keyed.size() < 3:
		return Geometry2D.convex_hull(pts)
	keyed.sort_custom(func(x, y) -> bool: return float(x["a"]) < float(y["a"]))
	var out := PackedVector2Array()
	var last_a := -99.0
	for item in keyed:
		var a: float = item["a"]
		if last_a > -90.0 and absf(a - last_a) < 0.06:
			continue
		last_a = a
		out.append(item["p"] as Vector2)
	if out.size() < 3:
		return Geometry2D.convex_hull(pts)
	return out


# ── 行为 ──────────────────────────────────────────────────
func _process(delta: float) -> void:
	if _selected and _spin_on and _root != null and not busy:
		_spin += delta * 0.45
		_root.rotation.y = _spin


func set_hover(on: bool) -> void:
	if _hover == on:
		return
	_hover = on
	if _ring != null:
		_ring.visible = _hover or _selected
	_refresh_lift()


func set_selected(on: bool) -> void:
	if _selected == on:
		return
	if not on and _root != null:
		_spin = _root.rotation.y
	_selected = on
	if _ring != null:
		_ring.visible = _hover or _selected
	_refresh_lift()


func _refresh_lift() -> void:
	if _root == null or settled or busy:
		return
	_lift = 0.024 if _selected else (0.008 if _hover else 0.0)
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_root, "position:y", _lift, 0.3)


## 从空中落到台面
func intro_fall(from_h: float, delay: float) -> void:
	if _root == null:
		return
	_root.position.y = from_h
	_root.rotation.y = randf() * TAU
	_spin = _root.rotation.y
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	var tw := create_tween()
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.tween_property(_root, "position:y", 0.0, 0.55)
	tw.tween_property(_root, "scale", Vector3.ONE * _fit, 0.35).from(Vector3.ONE * _fit * 0.9)
	await tw.finished


func _window_point() -> Array:
	## 从正上方打射线：窗口开在石头朝上的那一面（镜头是俯视，看得见）
	var from := to_global(Vector3(0.0, _size.y * 1.8, 0.0))
	var to := to_global(Vector3(0.0, -_size.y * 0.6, 0.0))
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collision_mask = 1
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return [Vector3(0.0, _size.y * 0.62, 0.0), Vector3.UP]
	var p := to_local(hit["position"] as Vector3)
	var n := (global_transform.basis.inverse() * (hit["normal"] as Vector3)).normalized()
	if n.y < 0.25:
		n = Vector3.UP
	return [p, n]


## 开窗
func play_window() -> void:
	if opened or busy:
		return
	busy = true
	_spin_on = false
	var wp := _window_point()
	var p: Vector3 = wp[0]
	var n: Vector3 = wp[1]
	var r_open := 0.144 * _dim
	var r_depth := 0.09 * _dim
	_build_window(p, n, r_open)
	_shell_mat.set_shader_parameter("hole_center", p - n * r_depth - _mesh_off)
	_shell_mat.set_shader_parameter("hole_radius", 0.0)
	_window.visible = true
	_window.scale = Vector3(0.25, 0.25, 0.25)
	var tw := create_tween().set_parallel(true)
	tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_window, "scale", Vector3.ONE, 0.4)
	tw.tween_method(_set_hole_radius, 0.0, sqrt(r_open * r_open + r_depth * r_depth), 0.4)
	tw.tween_method(_set_window_light, 0.0, 1.0, 0.4)
	opened = true
	await tw.finished
	busy = false


func _set_hole_radius(v: float) -> void:
	_shell_mat.set_shader_parameter("hole_radius", v)


func _set_window_light(v: float) -> void:
	if _window_light != null:
		_window_light.light_energy = v * 0.42


func _build_window(p: Vector3, n: Vector3, r_open: float) -> void:
	for c in _window.get_children():
		c.queue_free()
	_window.transform = Transform3D(_basis_from_up(n), p + n * _dim * 0.005)

	var face_r := r_open * 1.09
	var disc := CylinderMesh.new()
	disc.top_radius = face_r
	disc.bottom_radius = face_r * 1.02
	disc.height = _dim * 0.036
	disc.radial_segments = 56
	disc.rings = 1
	var face := MeshInstance3D.new()
	face.mesh = disc
	face.position = Vector3(0.0, -disc.height * 1.1, 0.0)
	var lk2 := look_of(quality)
	var jm := jade_material(quality, false)
	jm.emission_energy_multiplier = maxf(0.34, float(lk2["emit"]) * 1.7)
	jm.roughness = maxf(0.04, float(lk2["rough"]) * 0.55)
	jm.clearcoat = 0.65
	jm.clearcoat_roughness = 0.05
	jm.uv1_offset = Vector3(uv_off.x, uv_off.y, 0.0)
	jm.uv1_scale = Vector3(uv_scale, uv_scale, 1.0)
	face.material_override = jm
	_window.add_child(face)

	# 窗口的磨痕暗边，让“开窗”在皮壳上读得出来
	var ring := TorusMesh.new()
	ring.inner_radius = r_open * 0.92
	ring.outer_radius = r_open * 1.20
	ring.rings = 44
	ring.ring_segments = 8
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(0.085, 0.072, 0.058)
	rm.roughness = 0.92
	rm.metallic_specular = 0.12
	var rmi := MeshInstance3D.new()
	rmi.mesh = ring
	rmi.material_override = rm
	rmi.position = Vector3(0.0, -_dim * 0.005, 0.0)
	rmi.scale = Vector3(1.0, 0.30, 1.0)
	_window.add_child(rmi)

	# 盘面高光别太散
	jm.metallic_specular = 0.45

	_window_light = OmniLight3D.new()
	_window_light.light_color = Color(0.55, 1.0, 0.78)
	_window_light.light_energy = 0.0
	_window_light.omni_range = _dim * 1.0
	_window_light.position = Vector3(0.0, _dim * 0.18, 0.0)
	_window_light.shadow_enabled = false
	_window.add_child(_window_light)


func _basis_from_up(up: Vector3) -> Basis:
	var y := up.normalized()
	var ref := Vector3(0, 0, 1) if absf(y.z) < 0.9 else Vector3(1, 0, 0)
	var x := ref.cross(y).normalized()
	var z := x.cross(y).normalized()
	return Basis(x, y, z)


## 切：石头一分为二，剖面见绿
func play_cut() -> void:
	if is_cut or busy:
		return
	busy = true
	if _ring != null:
		_ring.visible = false
	if _window != null:
		_window.visible = false
	_shell_mat.set_shader_parameter("hole_radius", 0.0)

	_shell.visible = false
	_half_a.visible = true
	_half_b.visible = true
	if _cap_a != null:
		_cap_a.visible = true
	if _cap_b != null:
		_cap_b.visible = true
	is_cut = true

	# 把切面转到正对镜头：直接在世界里把石头转正（顶层的 rotation.y 就是世界偏航）
	_spin = 0.0
	_root.rotation.y = 0.0
	# 转正到最近的 90°：局部 X 对齐世界 X，切面正对镜头，两半左右分开
	var target: float = round(rotation.y / TAU) * TAU
	var tw0 := create_tween()
	tw0.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw0.tween_property(self, "rotation:y", target, 0.36)
	await tw0.finished

	var tw := create_tween().set_parallel(true)
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_cut_a, "position", Vector3(-_dim * 0.50, -_dim * 0.06, -_dim * 0.07), 0.7)
	tw.tween_property(_cut_a, "rotation_degrees", Vector3(0.0, -40.0, -5.0), 0.7)
	tw.tween_property(_cut_b, "position", Vector3(_dim * 0.52, -_dim * 0.06, -_dim * 0.04), 0.7)
	tw.tween_property(_cut_b, "rotation_degrees", Vector3(0.0, 40.0, 4.0), 0.7)
	tw.tween_property(_root, "position:y", _lift * 0.25, 0.7)
	await tw.finished
	var l := OmniLight3D.new()
	l.light_color = Color(0.55, 1.0, 0.72)
	l.light_energy = 0.9
	l.omni_range = 0.42
	l.position = Vector3(0.0, _size.y * 1.5, 0.06)
	add_child(l)
	var fade := create_tween()
	fade.tween_property(l, "light_energy", 0.0, 0.9)
	fade.tween_callback(l.queue_free)
	busy = false


## 卖：抬高、滑向侧面、缩小消失
func play_sell() -> void:
	if busy:
		return
	busy = true
	if _ring != null:
		_ring.visible = false
	var tw := create_tween().set_parallel(true)
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(_root, "position", Vector3(0.5, 0.26, -0.2), 0.6)
	tw.tween_property(_root, "scale", Vector3.ONE * 0.3, 0.6)
	tw.tween_property(_root, "rotation_degrees", Vector3(0.0, 220.0, 0.0), 0.6)
	await tw.finished
	_root.visible = false
	busy = false


func finish_settled() -> void:
	settled = true
	_selected = false
	_hover = false
	_lift = 0.0
	if _body != null:
		_body.collision_layer = 0
	if _ring != null:
		_ring.visible = false
	if _root != null:
		var tw := create_tween()
		tw.tween_property(_root, "position:y", 0.0, 0.3)


func _make_ring() -> MeshInstance3D:
	var t := TorusMesh.new()
	t.inner_radius = maxf(_size.x, _size.z) * 0.46
	t.outer_radius = maxf(_size.x, _size.z) * 0.50
	t.rings = 40
	t.ring_segments = 6
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.80, 0.45, 0.22)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = Color(1.0, 0.72, 0.35)
	m.emission_energy_multiplier = 0.22
	var mi := MeshInstance3D.new()
	mi.mesh = t
	mi.material_override = m
	mi.position = Vector3(0.0, 0.004, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
