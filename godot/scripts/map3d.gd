extends Node3D
## 写实街区（按 three.js 版 map3d.js 的 CITY_LAYOUT 复刻）
## 4×3 街区：列 x=-9/-3/3/9，行 z=-6/0/6；街区间道路宽 1.1，人行道抬高 0.10
## 贴图全部运行时生成（沥青 / 铺装 / 砖 / 石 / 屋顶 / 玻璃 / 草地）

# 样板街数据（脚本内 preload，不依赖全局 class_name 缓存，headless 也能跑）
const Street := preload("res://scripts/street_layout.gd")

const COLS := [-32.0, -16.0, 0.0, 16.0, 32.0, 48.0]
const ROWS := [-32.0, -16.0, 0.0, 16.0, 32.0, 48.0]
const BLOCK_HALF := 5.0          # 街区半宽（4.9 见方）
const ROAD_W := 3.0
const SIDEWALK_H := 0.10
const CURB_H := 0.06

# pid: [列, 行, 宽, 深, 高, 风格]
const LAYOUT := {
	# 上排：左=公司(玻璃塔) 中=投资大厦(塔) 右=拳击馆(砖楼群)
	"office": [-16.00, -16.00, 7.20, 6.55, 13.80, "glass"],
	"capital": [0.00, -16.00, 7.54, 6.89, 17.11, "glass"],
	"boxing": [16.00, -16.00, 7.20, 6.22, 6.07, "brick"],
	# 中排：左=出租屋(砖) 正中=滨河公园 右=后巷(窄)
	"rent": [-16.00, 0.00, 6.89, 6.22, 6.62, "brick"],
	"park": [0.00, 0.00, 10.16, 9.83, 0.00, "park"],
	"alley": [16.00, 0.00, 5.57, 6.22, 7.18, "brick"],
	# 下排：左=图书馆(石) 中=1978酒吧 右=金色年华
	"library": [-16.00, 16.00, 7.54, 6.22, 4.97, "stone"],
	"bar": [0.00, 16.00, 6.89, 5.90, 4.42, "brick"],
	"ktv": [16.00, 16.00, 6.55, 6.22, 6.62, "stone"],
}
const PLACE_NAMES := {
	"rent": "出租屋", "capital": "投资大厦", "office": "公司", "library": "图书馆",
	"park": "滨河公园", "boxing": "拳击馆", "bar": "1978酒吧", "ktv": "金色年华", "alley": "后巷",
}

var _mode := "orbit"
var _yaw := deg_to_rad(30.0)
var _pitch := deg_to_rad(52.0)
var _dist := 86.0
var _pan := Vector3.ZERO
var _cam: Camera3D
var _player: CharacterBody3D
var _walk_target := Vector3.INF
var _speed := 4.2
var _place_root: Node3D
var _labels: Dictionary = {}
var _hover := ""
var _autoplay := false

var _ui_hint: Label
var _ui_mode: Label

var _mat_cache: Dictionary = {}
var _press := Vector2.INF
var _overlay: CanvasLayer
var _overlay_title: Label
var _overlay_box: VBoxContainer
var _overlay_panel: PanelContainer
var _cars: Array = []
var _static_cars: Array = []
var _car_dbg := 0
var _car_dbg2 := 0
var _car_probe := false
var _carprobe2 := 0
var _car_cache: Dictionary = {}

const CAR_PAINT := {
	"sedan": Color(0.78, 0.80, 0.84), "sport": Color(0.78, 0.24, 0.22),
	"hatch": Color(0.24, 0.52, 0.58), "muscle": Color(0.20, 0.30, 0.52),
	"police": Color(0.92, 0.93, 0.96), "pickup": Color(0.56, 0.48, 0.34),
	"van": Color(0.30, 0.50, 0.36), "truck": Color(0.72, 0.44, 0.18),
	"military": Color(0.38, 0.40, 0.30),
}

const CAR_FILES := {
	"sedan": "res://art/models/cars2/free_porsche_911_carrera_4s.glb",
	"sport": "res://art/models/cars2/free_1975_porsche_911_930_turbo.glb",
	"hatch": "res://art/models/cars2/free_porsche_911_carrera_4s.glb",
	"muscle": "res://art/models/cars2/free_1972_datsun_240k_gt.glb",
	"police": "res://art/models/cars2/free_porsche_911_carrera_4s.glb",
	"pickup": "res://art/models/cars2/free_gmc_motorhome_reimagined_low_poly.glb",
	"van": "res://art/models/cars2/free_gmc_motorhome_reimagined_low_poly.glb",
	"truck": "res://art/models/cars2/free_gmc_motorhome_reimagined_low_poly.glb",
	"military": "res://art/models/cars2/free_1972_datsun_240k_gt.glb",
}
var _lane_changes := 0
var _left_turns := 0
var _lights_ns := "green"
var _lights_ew := "red"
var _light_t := 0.0
var _light_mats: Array = []
var _walkers: Array = []
var _npc_dump := false
var _npc_templates: Array = []
var _npc_prepared := false
var _ped_waits := 0
var _load_t0 := 0
var _load_ready_ms := 0
var _ped_detours := 0
var _npc_scenes: Array = []
var _npc_protos: Array = []
var _npc_anim: Array = []
var _plant_scene: PackedScene
var _caffe_scene: PackedScene
var _car_mesh_cache: Dictionary = {}
var _reserved_lots: Dictionary = {}
const ROAD_LINES: Array = [-58.0, -40.0, -24.0, -8.0, 8.0, 24.0, 40.0, 58.0]
const UNIQUE_SITES := {
	"u_house1.glb": [-32.0, 16.0],
	"u_urban.glb": [32.0, 16.0],
	"u_police.glb": [-16.0, -32.0],
	"u_gazebo.glb": [16.0, 32.0],
	"new1/u_double_storey_gabled_house_with_timber_deck.glb": [32.0, -32.0],
	"new1/fachada_gohyard.glb": [16.0, -32.0],
	"new1/fachada_rosa.glb": [32.0, -16.0],
	"new1/fachada_hermes_faubourg_saint-honore.glb": [-32.0, -16.0],
	"new3/edificio_parisino.glb": [0.0, -32.0],
	"new3/fachada_y_edificio_historico_en_ladrillo_1920s.glb": [32.0, 32.0],
	"new3/stylized_medieval_fantasy_house_low_poly.glb": [-32.0, 32.0],
	"new2/u_chapel.glb": [-32.0, 0.0],
	"new2/u_warung.glb": [0.0, 32.0],
	"new2/u_cottage.glb": [48.0, 0.0],
}
var _filler_count := 0
var _proc_count := 0
var _bakery_scene: PackedScene
var _police_scene: PackedScene
var _police_ready := false
var _bakery_ready := false
var _bld_pool: Array = []
var _bld_pool_ready := false
var _caffe_ready := false
var _plant_mat: StandardMaterial3D
var _plant_size := 0.78
var _npc_specs: Array = []
var _npc_heights: Array = []
var _npc_offsets: Array = []


func _ready() -> void:
	_load_t0 = Time.get_ticks_msec()
	# 先盖一层载入遮罩并让出一帧，避免进入时看到"还没摆好建筑"的空地图
	_show_loading_cover()
	_autoplay = OS.get_environment("TIANSHU_AUTOPLAY") == "1"
	GameState.map_pref = "3d"
	# A/B 开关必须在任何建楼之前定好：_place_unique_buildings 与 _filler_block 都要读它，
	# 否则 NOSTREET 只能"少盖新楼"，不会"把旧楼还回来"，对比图会上当。
	_street_on = OS.get_environment("TIANSHU_NOSTREET") != "1"
	_build_env()
	_build_city()
	_build_surroundings()
	_build_player()
	_build_camera()
	var dist_env := OS.get_environment("TIANSHU_DIST")
	if dist_env != "":
		_dist = float(dist_env)
	_build_ui()
	_hide_cover_next_frame = true
	_cover_deadline = Time.get_ticks_msec() + 4000
	if OS.get_environment("TIANSHU_NOMOVE") == "1":
		for c in _cars:
			(c["node"] as Node3D).visible = false
	if OS.get_environment("TIANSHU_NOSTATIC") == "1":
		for sc in _static_cars:
			(sc as Node3D).visible = false
	if OS.get_environment("TIANSHU_NOCARS") == "1":
		for c in _cars:
			(c["node"] as Node3D).visible = false
		for sc in _static_cars:
			(sc as Node3D).visible = false
	if OS.get_environment("TIANSHU_FREECAM") == "1":
		_freecam = true
		_place_freecam()
	var pos_env := OS.get_environment("TIANSHU_POS")
	if pos_env != "":
		var pp := pos_env.split(",")
		if pp.size() == 2 and _player != null:
			_player.position = Vector3(float(pp[0]), SIDEWALK_H, float(pp[1]))
	if OS.get_environment("TIANSHU_NPCDUMP") == "1":
		_dump_npcs.call_deferred()
	if OS.get_environment("TIANSHU_CARPROBE") == "1":
		_car_probe = true
		_probe_cars.call_deferred()
	if OS.get_environment("TIANSHU_WALK") == "1":
		_toggle_mode()
	if OS.get_environment("TIANSHU_SHOWPLAYER") == "1":
		_show_player_cam()
	var env_mood := OS.get_environment("TIANSHU_MOOD")
	_apply_mood(env_mood if env_mood != "" else "city")
	# 验收机位：同一组参数在改动前后各拍一次，保证 before/after 相机完全一致
	var view_env := OS.get_environment("TIANSHU_VIEW")
	if view_env != "":
		_apply_shot_view(view_env)
	var cam_env := OS.get_environment("TIANSHU_CAM")
	if cam_env != "":
		_apply_cam_string(cam_env)
	var pick := OS.get_environment("TIANSHU_PICK_TEST")
	if pick != "":
		_open_place(pick)
	if OS.get_environment("TIANSHU_ANIM_TEST") == "1":
		_anim_test()
	if OS.get_environment("TIANSHU_SHOT") != "":
		_shot_and_quit()
	if OS.get_environment("TIANSHU_STREETTEST") == "1":
		_street_test()
	if OS.get_environment("TIANSHU_WALKTEST") == "1":
		_walk_test()
	if OS.get_environment("TIANSHU_CARDUMP") == "1":
		_car_dump()
	if OS.get_environment("TIANSHU_GAP_TEST") == "1":
		_gap_test()
	_load_ready_ms = Time.get_ticks_msec() - _load_t0
	print("[load] _ready 总耗时 ms=", _load_ready_ms)
	if OS.get_environment("TIANSHU_PERF") == "1":
		_perf_probe()
	if _autoplay:
		_auto_check()


# ── 环境 ───────────────────────────────────────────────
func _build_env() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	_env = env
	var sky := ProceduralSkyMaterial.new()
	_sky = sky
	sky.sky_top_color = Color(0.55, 0.68, 0.80)
	sky.sky_horizon_color = Color(0.82, 0.86, 0.88)
	sky.ground_bottom_color = Color(0.55, 0.55, 0.52)
	sky.ground_horizon_color = Color(0.78, 0.78, 0.74)
	var s := Sky.new()
	s.sky_material = sky
	env.background_mode = Environment.BG_SKY
	env.sky = s
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.32
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.72
	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.76, 0.78)
	env.fog_light_energy = 0.6
	env.fog_density = 0.0018
	env.fog_sky_affect = 0.6
	env.ssao_enabled = true
	env.ssao_radius = 1.8
	env.ssao_intensity = 2.4
	env.ssao_power = 1.6
	env.glow_enabled = true
	env.glow_intensity = 0.22
	env.glow_bloom = 0.04
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	_sun = sun
	sun.rotation_degrees = Vector3(-54, -38, 0)
	sun.light_energy = 0.95
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 160.0
	add_child(sun)


# ── 贴图生成 ───────────────────────────────────────────
const TEX_DIR := "res://art/textures"
const TEX_FILES := {
	"road": "asphalt", "paving": "paving", "grass": "grass", "roof": "roof",
	"brick": "brick", "stone": "stone", "glass": "glass", "concrete": "concrete",
}
var _tex_cache: Dictionary = {}
var _env: Environment
var _sun: DirectionalLight3D
var _sky: ProceduralSkyMaterial
var _lamp_mat: StandardMaterial3D
var _lamp_lights: Array = []
var _minimap: Panel
var _look_override := Vector3.ZERO
var _has_look_override := false
var _minimap_dot: ColorRect
var _player_rig: Node3D
var _hero_anim: AnimationPlayer
var _hero_skel: Skeleton3D
var _hero_bind: Dictionary = {}
var _hero_model: Node3D
var _freecam := false
var _player_arms: Array = []
var _player_legs: Array = []
var _walk_phase := 0.0
var _lamps_on := true
var _head_mat: StandardMaterial3D
var _mood := "city"
const MOODS := ["calm", "city", "tense", "night", "dark"]


func _file_tex(kind: String) -> Texture2D:
	if _tex_cache.has(kind):
		return _tex_cache[kind]
	var nm := str(TEX_FILES.get(kind, kind))
	var path := "%s/%s.png" % [TEX_DIR, nm]
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path) as Texture2D
	_tex_cache[kind] = t
	return t


## 立面：真实砖石贴图上叠窗格；玻璃直接用幕墙贴图
func _file_normal(kind: String) -> Texture2D:
	var key := "n_" + kind
	if _tex_cache.has(key):
		return _tex_cache[key]
	var nm := str(TEX_FILES.get(kind, kind))
	var path := "%s/%s_n.png" % [TEX_DIR, nm]
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path) as Texture2D
	_tex_cache[key] = t
	return t


func _facade_from_file(style: String) -> Texture2D:
	var key := "facade_" + style
	if _tex_cache.has(key):
		return _tex_cache[key]
	var base := _file_tex(style)
	if base == null:
		var fb := _facade_tex(style)
		_tex_cache[key] = fb
		return fb
	var img: Image = base.get_image()
	if img == null:
		_tex_cache[key] = _facade_tex(style)
		return _tex_cache[key]
	img = img.duplicate()
	if img.get_width() != 512:
		img.resize(512, 512, Image.INTERPOLATE_BILINEAR)
	if style == "glass":
		var gt := ImageTexture.create_from_image(img)
		_tex_cache[key] = gt
		_tex_cache["emis_glass"] = gt
		return gt
	var w := img.get_width()
	var h := img.get_height()
	var floors := 5
	var cols := 6
	var fh := float(h) / float(floors)
	var cw := float(w) / float(cols)
	var win_col := Color(0.14, 0.19, 0.23)
	var frame_col := Color(0.88, 0.86, 0.80)
	for fy in range(floors):
		for cx in range(cols):
			var pad_x := int(cw * 0.20)
			var pad_y := int(fh * 0.22)
			var x0 := int(float(cx) * cw) + pad_x
			var y0 := int(float(fy) * fh) + pad_y
			var ww := int(cw) - pad_x * 2
			var hh := int(fh) - pad_y * 2
			img.fill_rect(Rect2i(x0 - 2, y0 - 2, ww + 4, hh + 4), frame_col)
			img.fill_rect(Rect2i(x0, y0, ww, hh), win_col)
			img.fill_rect(Rect2i(x0 + int(ww * 0.5), y0, 2, hh), frame_col.darkened(0.15))
			img.fill_rect(Rect2i(x0, y0, ww, 3), win_col.lightened(0.35))
		img.fill_rect(Rect2i(0, int(float(fy) * fh), w, 2), Color(0.55, 0.53, 0.48))
	var tex2 := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex2
	# 窗光遮罩：窗洞为亮，墙为黑
	var mask := Image.create(w, h, false, Image.FORMAT_RGB8)
	mask.fill(Color(0, 0, 0))
	for fy in range(floors):
		for cx in range(cols):
			var pad_x2 := int(cw * 0.20)
			var pad_y2 := int(fh * 0.22)
			var mx := int(float(cx) * cw) + pad_x2
			var my := int(float(fy) * fh) + pad_y2
			var mw := int(cw) - pad_x2 * 2
			var mh := int(fh) - pad_y2 * 2
			mask.fill_rect(Rect2i(mx, my, mw, mh), Color(1, 1, 1))
	_tex_cache["emis_" + style] = ImageTexture.create_from_image(mask)
	return tex2


func _noise_tex(kind: String, size := 256) -> Texture2D:
	var file := _file_tex(kind)
	if file != null:
		return file
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var base := Color(0.78, 0.76, 0.70)
	match kind:
		"road": base = Color(0.26, 0.27, 0.28)
		"sidewalk_light": base = Color(0.93, 0.90, 0.74)
		"paving": base = Color(0.84, 0.80, 0.70)
		"brick": base = Color(0.58, 0.38, 0.30)
		"stone": base = Color(0.80, 0.77, 0.70)
		"roof": base = Color(0.32, 0.32, 0.31)
		"grass": base = Color(0.34, 0.46, 0.26)
		"glass": base = Color(0.42, 0.55, 0.62)
		"leaf": base = Color(0.22, 0.40, 0.22)
	for y in range(size):
		for x in range(size):
			var n := (float((x * 13 + y * 7) % 23) / 23.0 - 0.5) * 0.10
			var c := base.darkened(maxf(0.0, -n)).lightened(maxf(0.0, n))
			c.a = 1.0
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


## 程序化立面（没有贴图文件时的兜底）
func _facade_tex(style: String, size := 192) -> Texture2D:
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var wall := Color(0.58, 0.38, 0.30)
	var win := Color(0.17, 0.22, 0.26)
	var sill := Color(0.92, 0.90, 0.84)
	if style == "stone":
		wall = Color(0.80, 0.77, 0.70)
		win = Color(0.20, 0.26, 0.30)
	elif style == "glass":
		wall = Color(0.38, 0.50, 0.56)
		win = Color(0.30, 0.44, 0.52)
		sill = Color(0.62, 0.72, 0.76)
	var floors := 5
	var cols := 6
	var fh := float(size) / float(floors)
	var cw := float(size) / float(cols)
	for y in range(size):
		for x in range(size):
			var c := wall
			var cx := int(fmod(float(x), cw))
			var cy := int(fmod(float(y), fh))
			var pad_x := int(cw * 0.18)
			var pad_y := int(fh * 0.20)
			if cx > pad_x and cx < int(cw) - pad_x and cy > pad_y and cy < int(fh) - pad_y:
				c = win
			elif cy >= int(fh) - pad_y and cy <= int(fh) - pad_y + 2:
				c = sill
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


func _mat(kind: String, uv := 1.0, rough := 0.9) -> StandardMaterial3D:
	var key := "%s_%.2f_%.2f" % [kind, uv, rough]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	if kind == "color":
		m.albedo_color = Color(0.8, 0.8, 0.8)
	elif kind.begins_with("facade_"):
		var st := kind.substr(7)
		m.albedo_texture = _facade_from_file(st)
		m.uv1_scale = Vector3(uv, uv, 1.0)
		m.albedo_color = Color(1, 1, 1)
		var nt2 := _file_normal(st)
		if nt2 != null:
			m.normal_enabled = true
			m.normal_texture = nt2
	else:
		m.albedo_texture = _noise_tex(kind)
		m.uv1_scale = Vector3(uv, uv, 1.0)
		m.albedo_color = Color(1, 1, 1)
		var nt := _file_normal(kind)
		if nt != null:
			m.normal_enabled = true
			m.normal_texture = nt
			m.normal_scale = 1.0
			m.normal_texture = nt
	m.roughness = rough
	_mat_cache[key] = m
	return m


func _box(size: Vector3, pos: Vector3, mat: Material, parent: Node = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	if parent != null:
		parent.add_child(mi)
	else:
		add_child(mi)
	return mi


func _cyl(r: float, h: float, pos: Vector3, mat: Material, parent: Node = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	if parent != null:
		parent.add_child(mi)
	else:
		add_child(mi)
	return mi


func _sphere(r: float, pos: Vector3, mat: Material, parent: Node = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	if parent != null:
		parent.add_child(mi)
	else:
		add_child(mi)
	return mi


# ── 城市 ───────────────────────────────────────────────
func _build_city() -> void:
	_place_root = Node3D.new()
	add_child(_place_root)

# 地面（沥青底）
	var base_mat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://art/textures/paving.png"):
		base_mat.albedo_texture = load("res://art/textures/paving.png") as Texture2D
		base_mat.uv1_scale = Vector3(24, 24, 1)
	base_mat.albedo_color = Color(1.0, 1.0, 0.98)
	base_mat.roughness = 0.95
	_box(Vector3(560, 0.2, 560), Vector3(0, -0.10, 0), base_mat, null)

	# 人行道平台（每个街区一块，抬高 0.10）
	for cx in COLS:
		for cz in ROWS:
			var p := Vector3(cx, SIDEWALK_H * 0.5, cz)
			_box(Vector3(BLOCK_HALF * 2.0 + 0.18, SIDEWALK_H + 0.02, BLOCK_HALF * 2.0 + 0.18),
				Vector3(cx, SIDEWALK_H * 0.5, cz), _mat("stone", 2.0), null)
			_box(Vector3(BLOCK_HALF * 2.0, SIDEWALK_H, BLOCK_HALF * 2.0), p, _mat("sidewalk_light", 4.0), null)

	# 道路：纵向 x=-6/0/6，横向 z=-3/3
	# 道路网：街区之间每条缝铺一条 6m 双车道
	var xs: Array = [-40.0, -24.0, -8.0, 8.0, 24.0, 40.0]
	var zs: Array = [-40.0, -24.0, -8.0, 8.0, 24.0, 40.0]
	var road_len := 116.0
	for rx in xs:
		_box(Vector3(ROAD_W, 0.012, road_len), Vector3(rx, 0.006, 8.0), _mat("road", 8.0), null)
		for k in range(-7, 8):
			_box(Vector3(0.14, 0.014, 1.2), Vector3(rx, 0.013, 8.0 + float(k) * 7.0), _mat("color"), null)
	for rz in zs:
		_box(Vector3(road_len, 0.012, ROAD_W), Vector3(8.0, 0.007, rz), _mat("road", 8.0), null)
		for k in range(-7, 8):
			_box(Vector3(1.2, 0.014, 0.14), Vector3(8.0 + float(k) * 7.0, 0.014, rz), _mat("color"), null)
	for rx in xs:
		for rz in zs:
			for k in range(5):
				_box(Vector3(0.12, 0.016, 0.6), Vector3(rx - 2.4 + float(k) * 0.26, 0.016, rz + 2.6), _mat("color"), null)
				_box(Vector3(0.6, 0.016, 0.12), Vector3(rx + 2.6, 0.016, rz - 2.4 + float(k) * 0.26), _mat("color"), null)

	for pid in LAYOUT.keys():
		var L: Array = LAYOUT[pid]
		var cx: float = float(L[0])
		var cz: float = float(L[1])
		var w: float = float(L[2])
		var d: float = float(L[3])
		var h: float = float(L[4])
		var style: String = str(L[5])
		if style == "park":
			_build_park(cx, cz, w, d)
		elif pid == "capital":
			_build_tower(cx, cz, w, d, h)
		else:
			_build_building(cx, cz, w, d, h, style)
		_add_label(pid, Vector3(cx, 0.6, cz))

	# 街区绿化
		_plant_street(Vector3(cx, SIDEWALK_H, cz), w, d)

	# 外围路树与路灯
	for x in range(-11, 12, 8):
		_tree(Vector3(float(x), SIDEWALK_H, -8.6))
		_tree(Vector3(float(x), SIDEWALK_H, 8.6))
	for z in range(-7, 8, 8):
		_tree(Vector3(-11.6, SIDEWALK_H, float(z)))
		_tree(Vector3(11.6, SIDEWALK_H, float(z)))
	for x in [-8.0, -2.0, 4.0, 10.0]:
		_lamp(Vector3(x, SIDEWALK_H, -4.6))
		_lamp(Vector3(x, SIDEWALK_H, 4.6))

	# 街边花坛与护栏
	_planters()
	_railings()

	_street_props()

	# 车流（沿车道循环行驶）
	# 纵向车道（核心 + 外围，贯穿全城 ±42）
	# 车流：12 辆（少而分散，避免扎堆）
	# （桥上路线车已移除：它们会在桥头卡住并横着停）
	# 公园四周（x=±8 / z=±8）为慢行区：只走行人与自行车，机动车禁行
	# 汽车全部在外围 ±24 道路上
	_moving_car("z", -25.50, 1, 4.2, Color(0.85, 0.15, 0.15), -26.0)
	_moving_car("z", -22.50, -1, 4.0, Color(0.95, 0.75, 0.15), 6.0)
	_moving_car("z", 22.50, 1, 4.4, Color(0.15, 0.35, 0.75), 22.0)
	_moving_car("z", 25.50, -1, 4.6, Color(0.20, 0.60, 0.30), -10.0)
	_moving_car("x", -25.50, 1, 4.4, Color(0.90, 0.20, 0.15), -30.0)
	_moving_car("x", -22.50, -1, 4.2, Color(0.15, 0.40, 0.80), 24.0)
	_moving_car("x", 25.50, 1, 4.3, Color(0.98, 0.80, 0.10), -20.0)
	_moving_car("x", 22.50, -1, 4.5, Color(0.25, 0.65, 0.35), 16.0)
	# 公交 / 货车各一辆
	_big_vehicle("z", 25.50, 1, 3.6, Color(0.20, 0.55, 0.42), 24.0, 6.4, 2.0, "bus")
	_big_vehicle("x", -22.50, -1, 3.2, Color(0.62, 0.62, 0.60), -18.0, 5.4, 2.4, "truck")
	_resolve_spawn_overlaps()
	_city_boundary()
	_place_unique_buildings()
	# 样板街：出租屋正对面那一段街，6 栋 Blender 立面（见 scripts/street_layout.gd）
	if _street_on:
		_build_sample_street()
	_spawn_npcs.call_deferred()
	_spawn_bikes.call_deferred()
	_normalize_walkers.call_deferred()

	# 左转待转区（四个路口各一个黄色待转格）
	_turn_box(-4.9, -2.6)
	_turn_box(4.9, -2.6)
	_turn_box(-4.9, 2.6)
	_turn_box(4.9, 2.6)

	# 左转车：进入路口前在待转区等 2.5 秒，再左转出城

	# 静态停车

	# 带转向的车：沿主干道右转进入横路


func _dashes_v(rx: float) -> void:
	var z := -11.0
	while z < 11.0:
		_box(Vector3(0.07, 0.012, 0.42), Vector3(rx, 0.012, z), _mat("color"), null)
		z += 0.9


func _dashes_h(rz: float) -> void:
	var x := -14.0
	while x < 14.0:
		_box(Vector3(0.42, 0.012, 0.07), Vector3(x, 0.012, rz), _mat("color"), null)
		x += 0.9


func _build_building(cx: float, cz: float, w: float, d: float, h: float, style: String) -> void:
	var pid := str(_place_of(cx, cz))
	var accent := _awning_color(pid)
	h = h * 1.25
	var wall := _mat("facade_" + style, 1.0)
	var roof := _mat("roof", 2.0)
	var conc := _mat("concrete", 2.0)
	var h1 := h * 0.60
	var h2 := h - h1
	# 裙房（略宽、稍低）
	_box(Vector3(w * 1.10, h1, d * 1.10), Vector3(cx, SIDEWALK_H + h1 * 0.5, cz), wall, null)
	_box(Vector3(w * 1.10 + 0.18, 0.12, d * 1.10 + 0.18), Vector3(cx, SIDEWALK_H + h1 + 0.06, cz), conc, null)
	# 退台上部
	_box(Vector3(w * 0.78, h2, d * 0.80), Vector3(cx, SIDEWALK_H + h1 + h2 * 0.5, cz), wall, null)
	# 屋顶压边与设备
	_box(Vector3(w * 0.78 + 0.16, 0.10, d * 0.80 + 0.16), Vector3(cx, SIDEWALK_H + h + 0.05, cz), roof, null)
	_box(Vector3(w * 0.20, 0.24, d * 0.20), Vector3(cx - w * 0.20, SIDEWALK_H + h + 0.24, cz - d * 0.16), roof, null)
	_box(Vector3(w * 0.14, 0.18, d * 0.14), Vector3(cx + w * 0.22, SIDEWALK_H + h + 0.20, cz + d * 0.16), roof, null)
	# 地标地面色环（人行道上）
	var ring := StandardMaterial3D.new()
	ring.albedo_color = accent
	ring.roughness = 0.6
	_box(Vector3(w * 1.10 + 0.5, 0.03, 0.16), Vector3(cx, SIDEWALK_H + 0.015, cz + d * 0.55 + 0.55), ring)
	_box(Vector3(w * 1.10 + 0.5, 0.03, 0.16), Vector3(cx, SIDEWALK_H + 0.015, cz - d * 0.55 - 0.55), ring)
	_box(Vector3(0.16, 0.03, d * 1.10 + 0.5), Vector3(cx + w * 0.55 + 0.55, SIDEWALK_H + 0.015, cz), ring)
	_box(Vector3(0.16, 0.03, d * 1.10 + 0.5), Vector3(cx - w * 0.55 - 0.55, SIDEWALK_H + 0.015, cz), ring)
	# 女儿墙
	var pw := 0.10
	var para := StandardMaterial3D.new()
	para.albedo_color = accent
	para.roughness = 0.55
	_box(Vector3(w * 0.78 + 0.16, 0.22, pw), Vector3(cx, SIDEWALK_H + h + 0.11, cz - d * 0.40), para, null)
	_box(Vector3(w * 0.78 + 0.16, 0.22, pw), Vector3(cx, SIDEWALK_H + h + 0.11, cz + d * 0.40), para, null)
	_box(Vector3(pw, 0.22, d * 0.80 + 0.16), Vector3(cx - w * 0.39, SIDEWALK_H + h + 0.11, cz), para, null)
	_box(Vector3(pw, 0.22, d * 0.80 + 0.16), Vector3(cx + w * 0.39, SIDEWALK_H + h + 0.11, cz), para, null)
	# 勒脚
	_box(Vector3(w * 1.10 + 0.12, 0.24, d * 1.10 + 0.12), Vector3(cx, SIDEWALK_H + 0.12, cz), conc, null)
	# 阳台（上部退台外侧，每层一个）
	var bal_floors := maxi(1, int(h2 / 1.2))
	for bf in range(bal_floors):
		var by := SIDEWALK_H + h1 + 0.55 + float(bf) * 1.2
		if by > SIDEWALK_H + h - 0.4:
			break
		_box(Vector3(w * 0.30, 0.06, 0.38), Vector3(cx - w * 0.16, by, cz + d * 0.40 + 0.19), conc)
		_box(Vector3(w * 0.30, 0.22, 0.04), Vector3(cx - w * 0.16, by + 0.14, cz + d * 0.40 + 0.37), conc)
	# 空调外机
	for ac in range(2):
		var ax := cx + w * (0.28 - 0.5 * float(ac))
		_box(Vector3(0.34, 0.26, 0.20), Vector3(ax, SIDEWALK_H + h1 * 0.72, cz + d * 0.56), _mat("concrete", 2.0))
	# 门前台阶
	for st in range(2):
		_box(Vector3(w * 0.56 - float(st) * 0.3, 0.09, 0.34),
			Vector3(cx, SIDEWALK_H + 0.045 + float(st) * 0.09, cz + d * 0.55 + 0.34 + float(st) * 0.3),
			_mat("concrete", 2.0))
	# 一层门面 + 雨棚 + 店招
	_box(Vector3(w * 0.50, 0.66, 0.10), Vector3(cx, SIDEWALK_H + 0.33, cz + d * 0.55 + 0.05), _mat("glass", 1.4), null)
	var awn_col: Color = _awning_color(str(_place_of(cx, cz)))
	var aw := StandardMaterial3D.new()
	aw.albedo_color = awn_col
	aw.roughness = 0.7
	var awn := _box(Vector3(w * 0.60, 0.06, 0.66), Vector3(cx, SIDEWALK_H + 0.92, cz + d * 0.55 + 0.34), aw, null)
	awn.rotation_degrees.x = -12.0
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.10, 0.11, 0.13)
	_box(Vector3(w * 0.54, 0.28, 0.07), Vector3(cx, SIDEWALK_H + 1.18, cz + d * 0.55 + 0.16), sm, null)
	var lt := Label3D.new()
	lt.text = str(PLACE_NAMES.get(_place_of(cx, cz), ""))
	lt.font_size = 48
	lt.pixel_size = 0.0035
	lt.modulate = awn_col.lightened(0.35)
	lt.outline_size = 10
	lt.outline_modulate = Color(0, 0, 0, 0.85)
	lt.position = Vector3(cx, SIDEWALK_H + 1.18, cz + d * 0.55 + 0.21)
	add_child(lt)


func _place_of(cx: float, cz: float) -> String:
	for pid in LAYOUT.keys():
		var L: Array = LAYOUT[pid]
		if absf(float(L[0]) - cx) < 0.01 and absf(float(L[1]) - cz) < 0.01:
			return str(pid)
	return ""


func _awning_color(pid: String) -> Color:
	match pid:
		"rent": return Color(0.86, 0.72, 0.34)
		"capital": return Color(0.32, 0.52, 0.66)
		"office": return Color(0.30, 0.46, 0.58)
		"library": return Color(0.52, 0.44, 0.66)
		"boxing": return Color(0.72, 0.30, 0.32)
		"bar": return Color(0.78, 0.36, 0.44)
		"ktv": return Color(0.56, 0.44, 0.72)
		"alley": return Color(0.40, 0.42, 0.40)
		_: return Color(0.60, 0.60, 0.58)


func _build_park(cx: float, cz: float, w: float, d: float) -> void:
	# 草坪
	_box(Vector3(w, 0.06, d), Vector3(cx, SIDEWALK_H + 0.03, cz), _mat("grass", 5.0), null)
	# 池塘
	_cyl(1.55, 0.05, Vector3(cx + 1.0, SIDEWALK_H + 0.07, cz + 0.7), _mat("glass", 1.0))
	_cyl(1.70, 0.03, Vector3(cx + 1.0, SIDEWALK_H + 0.055, cz + 0.7), _mat("stone", 1.0))
	# 小径（几段拼）
	var path := _mat("paving", 2.0)
	_box(Vector3(0.5, 0.02, 3.6), Vector3(cx - 0.6, SIDEWALK_H + 0.075, cz), path)
	_box(Vector3(3.2, 0.02, 0.5), Vector3(cx + 0.4, SIDEWALK_H + 0.075, cz - 0.9), path)
	_box(Vector3(0.5, 0.02, 2.2), Vector3(cx + 1.6, SIDEWALK_H + 0.075, cz + 0.6), path)
	# 第二个小湖
	_cyl(0.95, 0.05, Vector3(cx - 1.9, SIDEWALK_H + 0.07, cz + 1.4), _mat("glass", 1.0))
	_cyl(1.05, 0.03, Vector3(cx - 1.9, SIDEWALK_H + 0.055, cz + 1.4), _mat("stone", 1.0))
	# 环形广场 + 雕塑
	_cyl(1.7, 0.06, Vector3(cx + 0.3, SIDEWALK_H + 0.08, cz + 2.0), _mat("paving", 3.0))
	_cyl(0.95, 0.34, Vector3(cx + 0.3, SIDEWALK_H + 0.25, cz + 2.0), _mat("stone", 1.0))
	_cyl(0.80, 0.05, Vector3(cx + 0.3, SIDEWALK_H + 0.43, cz + 2.0), _mat("glass", 1.0))
	for bp in [Vector3(cx - 2.0, SIDEWALK_H, cz - 1.6), Vector3(cx + 2.2, SIDEWALK_H, cz - 1.2),
			Vector3(cx - 1.2, SIDEWALK_H, cz + 1.9), Vector3(cx + 1.6, SIDEWALK_H, cz + 2.1)]:
		_bush(bp, 0.85)
	# 长椅
	for b in [Vector3(cx - 1.5, SIDEWALK_H + 0.12, cz + 0.2), Vector3(cx + 1.2, SIDEWALK_H + 0.12, cz - 1.4)]:
		_box(Vector3(0.7, 0.06, 0.22), b, _mat("brick", 1.0))
	# 公园里的树
	for t in [Vector3(cx - 1.6, SIDEWALK_H, cz - 1.4), Vector3(cx + 1.8, SIDEWALK_H, cz - 1.2),
			Vector3(cx - 1.2, SIDEWALK_H, cz + 1.6), Vector3(cx + 2.0, SIDEWALK_H, cz + 1.6)]:
		_tree(t)


func _plant_street(center: Vector3, w: float, d: float) -> void:
	var off := 0.35
	_tree(Vector3(center.x - w * 0.5 - off, SIDEWALK_H, center.z))


var _tree_tex: Array = []


func _tree_texture(i: int) -> Texture2D:
	if _tree_tex.is_empty():
		for n in ["tree1", "tree2", "tree3"]:
			var path := "res://art/textures/%s.png" % n
			var t: Texture2D = null
			if ResourceLoader.exists(path):
				t = load(path) as Texture2D
			_tree_tex.append(t)
	var t2: Texture2D = _tree_tex[i % _tree_tex.size()]
	return t2


func _tree(p: Vector3) -> void:
	var hv := 2.1 + float(absi(int(p.x * 13.0 + p.z * 7.0)) % 100) / 100.0 * 0.9
	# 树干
	_cyl(0.075, hv * 0.45, p + Vector3(0, hv * 0.22, 0), _mat("brick", 1.0))
	# 树池（深色土）
	_box(Vector3(0.52, 0.05, 0.52), p + Vector3(0, 0.07, 0), _mat("concrete", 1.0))
	# 3D 树冠
	if _plant_scene == null:
		_plant_scene = load("res://art/models/plants/oak.glb") as PackedScene
	if _plant_scene == null:
		return
	var canopy := _plant_scene.instantiate() as Node3D
	var sc := (hv * 0.95) / maxf(_plant_size, 0.01)
	canopy.scale = Vector3(sc, sc, sc)
	canopy.rotation_degrees.y = float(absi(int(p.x * 31.0 + p.z * 17.0)) % 360)
	canopy.position = p + Vector3(0, hv * 0.42, 0)
	for m in canopy.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if _plant_mat == null:
			var base := mi.get_active_material(0) as StandardMaterial3D
			var mat := StandardMaterial3D.new()
			if base != null:
				mat.albedo_color = base.albedo_color
			else:
				mat.albedo_color = Color(0.33, 0.43, 0.16)
			mat.roughness = 0.85
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			_plant_mat = mat
		mi.material_override = _plant_mat
	add_child(canopy)


func _bush(p: Vector3, size: float = 0.75) -> void:
	if _plant_scene == null:
		_plant_scene = load("res://art/models/plants/oak.glb") as PackedScene
	if _plant_scene == null:
		return
	var bush := _plant_scene.instantiate() as Node3D
	var sc := size / maxf(_plant_size, 0.01)
	bush.scale = Vector3(sc, sc, sc)
	bush.rotation_degrees.y = float(absi(int(p.x * 29.0 + p.z * 11.0)) % 360)
	bush.position = p + Vector3(0, size * 0.35, 0)
	for m in bush.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).material_override = _plant_mat if _plant_mat != null else null
	add_child(bush)

func _lamp(p: Vector3) -> void:
	_cyl(0.035, 1.6, p + Vector3(0, 0.8, 0), _mat("roof", 2.0))
	_sphere(0.09, p + Vector3(0, 1.62, 0), _mat("color", 1.0))


func _car(p: Vector3, body: Color, rot_deg: float) -> void:
	var root := Node3D.new()
	root.position = p
	root.rotation_degrees.y = rot_deg
	add_child(root)
	_static_cars.append(root)
	var kind := _pick_car_kind(absi(int(p.x * 7.0 + p.z * 13.0)))
	var vis := _car_visual(kind, 4.3)
	root.add_child(vis)
	# 车灯（夜间）
	if _head_mat == null:
		_head_mat = StandardMaterial3D.new()
		_head_mat.albedo_color = Color(1.0, 0.95, 0.75)
		_head_mat.emission_enabled = true
		_head_mat.emission = Color(1.0, 0.92, 0.62)
		_head_mat.emission_energy_multiplier = 1.2
	_box(Vector3(0.14, 0.10, 0.10), Vector3(1.9, 0.55, 0.55), _head_mat, root)
	_box(Vector3(0.14, 0.10, 0.10), Vector3(1.9, 0.55, -0.55), _head_mat, root)


func _person_node() -> Node3D:
	var root := Node3D.new()
	add_child(root)
	var idx := randi() % 2
	var path := "res://art/icons/npc/npc_male.png" if idx == 0 else "res://art/icons/npc/npc_female.png"
	if ResourceLoader.exists(path):
		var sp := Sprite3D.new()
		sp.texture = load(path) as Texture2D
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp.pixel_size = 0.0042
		sp.position = Vector3(0, 0.82, 0)
		sp.shaded = true
		root.add_child(sp)
	else:
		var cloth := StandardMaterial3D.new()
		cloth.albedo_color = Color(0.35, 0.48, 0.62)
		var body := MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.radius = 0.13
		cap.height = 0.62
		body.mesh = cap
		body.material_override = cloth
		body.position.y = 0.5
		root.add_child(body)
	return root


func _person(p: Vector3) -> void:
	var n := _person_node()
	n.position = Vector3(p.x, SIDEWALK_H, p.z)


func _add_label(pid: String, pos: Vector3) -> void:
	var l := Label3D.new()
	l.text = str(PLACE_NAMES.get(pid, pid))
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = 64
	l.pixel_size = 0.0055
	l.outline_size = 16
	l.modulate = Color(1, 1, 1)
	l.outline_modulate = Color(0.05, 0.07, 0.10, 0.9)
	l.position = pos + Vector3(0, 1.1, 0)
	add_child(l)
	_labels[pid] = l


# ── 相机 / 玩家 / UI ───────────────────────────────────
func _build_camera() -> void:
	_cam = Camera3D.new()
	_cam.fov = 42.0
	add_child(_cam)
	_update_camera()


func _update_camera() -> void:
	var target := Vector3(0, 0.6, 0) + _pan
	var offset := Vector3(
		sin(_yaw) * cos(_pitch) * _dist,
		sin(_pitch) * _dist,
		cos(_yaw) * cos(_pitch) * _dist
	)
	_cam.position = target + offset
	_cam.look_at(target, Vector3.UP)


func _build_player() -> void:
	_player = CharacterBody3D.new()
	_player.position = Vector3(4.0, SIDEWALK_H, 0.0)
	var col := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.28
	shape.height = 1.5
	col.shape = shape
	col.position.y = 0.75
	_player.add_child(col)

	_player_rig = Node3D.new()
	_player.add_child(_player_rig)

	if ResourceLoader.exists("res://art/models/player/hero.fbx"):
		_build_hero_model()
	else:
		_build_primitive_hero()

	add_child(_player)


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var title := Label.new()
	title.text = "滨河街区"
	title.position = Vector2(24, 18)
	title.add_theme_font_size_override("font_size", 24)
	layer.add_child(title)
	_ui_hint = Label.new()
	_ui_hint.text = "拖拽旋转 · 滚轮缩放 · 右键切换步行"
	_ui_hint.position = Vector2(24, 52)
	_ui_hint.modulate = Color(0.8, 0.85, 0.9)
	layer.add_child(_ui_hint)
	_ui_mode = Label.new()
	_ui_mode.position = Vector2(24, 76)
	_ui_mode.modulate = Color(0.95, 0.85, 0.5)
	layer.add_child(_ui_mode)
	var btn := Button.new()
	btn.text = "返回 2D 地图"
	btn.position = Vector2(24, 106)
	btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/map2d.tscn"))
	layer.add_child(btn)
	var btn_quests := Button.new()
	btn_quests.text = "任务清单"
	btn_quests.position = Vector2(24, 226)
	btn_quests.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/quests.tscn"))
	layer.add_child(btn_quests)
	var btn_panel := Button.new()
	btn_panel.text = "状态面板"
	btn_panel.position = Vector2(24, 266)
	btn_panel.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/panel.tscn"))
	layer.add_child(btn_panel)
	# 小地图（右下角，用大地图俯视图）
	var mm := Panel.new()
	mm.position = Vector2(1030, 520)
	mm.size = Vector2(220, 220)
	mm.modulate = Color(1, 1, 1, 0.92)
	layer.add_child(mm)
	if ResourceLoader.exists("res://art/maps/district_2k.png"):
		var mmimg := TextureRect.new()
		mmimg.texture = load("res://art/maps/district_2k.png") as Texture2D
		mmimg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mmimg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		mmimg.size = Vector2(220, 220)
		mm.add_child(mmimg)
		_minimap_dot = ColorRect.new()
		_minimap_dot.color = Color(0.2, 0.95, 0.8)
		_minimap_dot.size = Vector2(8, 8)
		mm.add_child(_minimap_dot)
		_minimap = mm

	var btn_walk := Button.new()
	btn_walk.text = "步行 / 总览"
	btn_walk.position = Vector2(24, 146)
	btn_walk.pressed.connect(_toggle_mode)
	layer.add_child(btn_walk)
	var btn_mood := Button.new()
	btn_mood.text = "氛围"
	btn_mood.position = Vector2(24, 186)
	btn_mood.pressed.connect(_cycle_mood)
	layer.add_child(btn_mood)
	_update_mode_ui()


func _update_mode_ui() -> void:
	_ui_mode.text = "模式：%s ｜ 氛围：%s" % ["步行" if _mode == "walk" else "总览", _mood_label()]


func _toggle_mode() -> void:
	_mode = "walk" if _mode == "orbit" else "orbit"
	if _freecam:
		pass
	elif _mode == "walk":
		_cam.fov = 62.0
	else:
		_cam.fov = 42.0
	_update_mode_ui()


# ── 输入 ───────────────────────────────────────────────
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_dist = clampf(_dist - 6.0, 25.0, 260.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_dist = clampf(_dist + 6.0, 25.0, 260.0)
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			_toggle_mode()
		elif mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_press = mb.position
			if _mode == "walk":
				_walk_target = _ray_ground(mb.position)
		elif mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed and _mode == "orbit":
			if _press != Vector2.INF and _press.distance_to(mb.position) < 6.0:
				_pick_at(mb.position)
			_press = Vector2.INF
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		var panning: bool = (mm.button_mask & MOUSE_BUTTON_MASK_MIDDLE) != 0 or ((mm.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0 and Input.is_key_pressed(KEY_SHIFT))
		if panning and _mode == "orbit":
			var right := Vector3(cos(_yaw), 0.0, -sin(_yaw))
			var fwd := Vector3(-sin(_yaw), 0.0, -cos(_yaw))
			var k := _dist * 0.0018
			_pan += (-right * mm.relative.x + fwd * mm.relative.y) * k
			_pan.x = clampf(_pan.x, -70.0, 70.0)
			_pan.z = clampf(_pan.z, -70.0, 70.0)
			_update_camera()
		elif (mm.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0 and _mode == "orbit":
			_yaw -= mm.relative.x * 0.006
			_pitch = clampf(_pitch + mm.relative.y * 0.004, 0.25, 1.35)


func _ray_ground(screen: Vector2) -> Vector3:
	var from := _cam.project_ray_origin(screen)
	var dir := _cam.project_ray_normal(screen)
	if absf(dir.y) < 0.001:
		return Vector3.INF
	var t := -from.y / dir.y
	if t < 0.0:
		return Vector3.INF
	return from + dir * t


func _physics_process(delta: float) -> void:
	if _mode != "walk":
		return
	var mv := Vector3.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		mv.z -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		mv.z += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		mv.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		mv.x += 1.0
	if mv == Vector3.ZERO and _walk_target != Vector3.INF:
		var to := _walk_target - _player.position
		to.y = 0.0
		if to.length() < 0.3:
			_walk_target = Vector3.INF
		else:
			mv = to.normalized()
	if OS.get_environment("TIANSHU_FORCEMOVE") == "1":
		mv = Vector3(0.0, 0.0, -1.0)
	if OS.get_environment("TIANSHU_BACKMOVE") == "1":
		mv = Vector3(0.0, 0.0, 1.0)
	if mv != Vector3.ZERO:
		_player.velocity = mv * _speed
		_player.move_and_slide()
		_player.position.y = SIDEWALK_H
		var yaw := atan2(mv.x, mv.z) + PI
		_player_rig.rotation.y = lerp_angle(_player_rig.rotation.y, yaw, 0.22)
	else:
		_walk_phase = lerpf(_walk_phase, 0.0, 0.2)
	_update_hero_pose(delta)
	var swing := sin(_walk_phase) * 0.6
	for i in range(_player_arms.size()):
		var a: Node3D = _player_arms[i]
		a.rotation.x = -swing if i == 0 else swing
	for i in range(_player_legs.size()):
		var l: Node3D = _player_legs[i]
		l.rotation.x = swing if i == 0 else -swing


func _process(delta: float) -> void:
	var timeout_hit: bool = _cover_deadline > 0 and Time.get_ticks_msec() >= _cover_deadline
	if _hide_cover_next_frame and (_pending_fits <= 0 or timeout_hit):
		_hide_cover_next_frame = false
		_hide_loading_cover()
		print("[load] 遮罩撤下（模型定位完成）")
	_update_lights(delta)
	if _minimap != null and _minimap_dot != null:
		var wp := _player.position
		var nx := clampf((wp.x + 16.0) / 32.0, 0.0, 1.0)
		var nz := clampf((wp.z + 15.0) / 30.0, 0.0, 1.0)
		_minimap_dot.position = Vector2(nx * 212.0, nz * 212.0)
	_move_cars(delta)
	_move_walkers(delta)
	if _mode == "walk":
		_cam.position = _player.position + Vector3(0, 3.4, 4.2)
		_cam.look_at(_player.position + Vector3(0, 0.9, -1.6), Vector3.UP)
	else:
		if not _cam_override:
			_update_camera()


# ── 自检 / 截图 ────────────────────────────────────────
func _anim_test() -> void:
	await get_tree().create_timer(0.5).timeout
	var c0: Array = []
	for c in _cars:
		c0.append((c["node"] as Node3D).position)
	var w0: Array = []
	for w in _walkers:
		w0.append((w["node"] as Node3D).position)
	await get_tree().create_timer(1.5).timeout
	var moved_c := 0.0
	var moved_w := 0.0
	for i in range(_cars.size()):
		moved_c = maxf(moved_c, ((_cars[i]["node"] as Node3D).position - (c0[i] as Vector3)).length())
	for i in range(_walkers.size()):
		moved_w = maxf(moved_w, ((_walkers[i]["node"] as Node3D).position - (w0[i] as Vector3)).length())
	print("[anim] cars=%d moved=%.2f walkers=%d 主角=%s" % [_cars.size(), moved_c, _walkers.size(), "3D人物"])
	print("[ped] 等灯帧=%d 绕车帧=%d" % [_ped_waits, _ped_detours])
	print("[anim] RESULT = ", "PASS" if moved_c > 0.5 else "FAIL")
	get_tree().quit(0 if moved_c > 0.5 else 1)


func _street_test() -> void:
	# 样板街自动验收：脚底高度 / 沿街通行 / 建筑碰撞 / 行人穿模
	await get_tree().create_timer(0.4).timeout
	var fails: Array = []
	_mode = "walk"
	_walk_target = Vector3.INF

	# 1) 站在西侧人行道，脚底应停在人行道面
	_player.position = Vector3(Street.WALK_X, SIDEWALK_H, -19.0)
	_player.velocity = Vector3.ZERO
	await get_tree().physics_frame
	var foot_y := _player.position.y
	if absf(foot_y - SIDEWALK_H) > 0.02:
		fails.append("脚底高度 y=%.3f，应=%.2f" % [foot_y, SIDEWALK_H])

	# 2) 沿人行道向北走 3 秒：应能一路通过路口，且不会走进楼里
	var start := _player.position
	var t := 0.0
	while t < 3.0:
		_player.velocity = Vector3(0.0, 0.0, -1.0) * _speed
		_player.move_and_slide()
		_player.position.y = SIDEWALK_H
		t += get_physics_process_delta_time()
		await get_tree().physics_frame
	var walked := start.distance_to(_player.position)
	if walked < 8.0:
		fails.append("沿街只走了 %.2f m（应 >= 8，可能被新碰撞体挡住）" % walked)
	if _player.position.x < Street.FRONT_X + 0.20:
		fails.append("沿街行走时穿进了立面 x=%.2f" % _player.position.x)

	# 3) 正对店面走 2 秒：应被碰撞挡住，且确实向前推进过
	_player.position = Vector3(Street.WALK_X, SIDEWALK_H, 0.0)
	_player.velocity = Vector3.ZERO
	await get_tree().physics_frame
	var x0 := _player.position.x
	t = 0.0
	while t < 2.0:
		_player.velocity = Vector3(-1.0, 0.0, 0.0) * _speed
		_player.move_and_slide()
		_player.position.y = SIDEWALK_H
		t += get_physics_process_delta_time()
		await get_tree().physics_frame
	var x1 := _player.position.x
	var wall_limit := Street.FRONT_X + 0.15
	if x1 < wall_limit:
		fails.append("穿墙：x=%.2f，墙面 %.2f" % [x1, Street.FRONT_X])
	if x0 - x1 < 0.15:
		fails.append("朝墙走却没动：%.2f -> %.2f" % [x0, x1])

	# 4) 行人不能立在楼里
	var bad_ped := 0
	for w in _walkers:
		var p: Vector3 = (w["node"] as Node3D).position
		if p.x < Street.FRONT_X + 0.25 and absf(p.z) <= 40.0:
			bad_ped += 1
	if bad_ped > 0:
		fails.append("有 %d 个行人站在/走进样板街立面里" % bad_ped)

	# 5) 真实拾取：把出租屋坐标投到屏幕，走 _pick_at 的射线路径，应打开原有剧情列表
	#    先把相机摆回总览位姿（await process_frame 在 _process 之前触发，不能靠它复位）
	_mode = "orbit"
	_cam_override = false
	_update_camera()
	await get_tree().process_frame
	var rp := Vector3(-16.0, 0.6, 0.0)
	if _cam.is_position_behind(rp):
		fails.append("出租屋在相机背后，无法验证拾取")
	else:
		var sp2 := _cam.unproject_position(rp)
		print("[street-test] 相机=", _cam.position, " 出租屋屏幕=", sp2,
			" 地面命中=", _ray_ground(sp2))
		_pick_at(sp2)
		var title := "" if _overlay_title == null else str(_overlay_title.text)
		if not title.contains("出租屋"):
			fails.append("点击出租屋没打开剧情列表（标题=「%s」）" % title)
		else:
			print("[street-test] 点击出租屋 -> ", title)

	print("[street-test] 沿街行走=%.2fm  撞墙停在 x=%.2f（墙 %.2f）  行人穿模=%d"
		% [walked, x1, Street.FRONT_X, bad_ped])
	if fails.is_empty():
		print("[street-test] RESULT = PASS")
		get_tree().quit(0)
	else:
		for f in fails:
			print("[street-test] FAIL: ", f)
		print("[street-test] RESULT = FAIL")
		get_tree().quit(1)


func _perf_probe() -> void:
	# 关垂直同步再测，否则 60Hz 会把所有帧时间压成 16.7ms，看不出差别
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	# 只测渲染主循环：先让场景稳定 1.2s，再取 180 帧的帧时间
	await get_tree().create_timer(1.2).timeout
	var n := 180
	var total := 0.0
	var samples: Array = []
	for i in range(n):
		await get_tree().process_frame
		var dt := get_process_delta_time()
		total += dt
		samples.append(dt)
	samples.sort()
	var avg := total / float(n)
	var p95: float = float(samples[int(float(n) * 0.95)]) if n > 0 else 0.0
	print("[perf] frames=%d avg_ms=%.2f p95_ms=%.2f fps=%.1f" % [
		n, avg * 1000.0, p95 * 1000.0, 1.0 / maxf(avg, 0.0001)])
	print("[perf] load_ready_ms=", _load_ready_ms, " street_buildings=", _street_built)
	get_tree().quit(0)


func _shot_and_quit() -> void:
	await get_tree().create_timer(1.5).timeout
	var img := get_viewport().get_texture().get_image()
	var path := OS.get_environment("TIANSHU_SHOT")
	var err := img.save_png(path)
	print("[shot] ", path, " err=", err, " ", img.get_width(), "x", img.get_height())
	get_tree().quit()


func _walk_test() -> void:
	_mode = "walk"
	await get_tree().create_timer(0.5).timeout
	var start := _player.position
	var t := 0.0
	while t < 2.0:
		_player.velocity = Vector3(1, 0, 0) * _speed
		_player.move_and_slide()
		t += get_process_delta_time()
		await get_tree().process_frame
	var moved := _player.position.distance_to(start)
	print("[walk] moved=%.1f" % moved)
	get_tree().quit(0 if moved > 1.0 else 1)


func _auto_check() -> void:
	await get_tree().create_timer(0.35).timeout
	if GameState.done.size() >= GameData.nodes.size():
		print("[autoplay] 已完成节点数=", GameState.done.size())
		print("[autoplay] RESULT = PASS")
		get_tree().quit(0)
		return
	var avail := GameData.available_ids(GameState.done)
	if avail.is_empty():
		print("[autoplay] 无可前往节点 size=", GameState.done.size())
		print("[autoplay] RESULT = FAIL")
		get_tree().quit(1)
		return
	_enter_node(str(avail[0]))

# ── 地点拾取 / 剧情选择 ─────────────────────────────────
func _pick_at(screen: Vector2) -> void:
	var hit := _ray_ground(screen)
	if hit == Vector3.INF:
		return
	var best := ""
	var best_d := 3.4
	for pid in LAYOUT.keys():
		var L: Array = LAYOUT[pid]
		var d := Vector2(hit.x - float(L[0]), hit.z - float(L[1])).length()
		if d < best_d:
			best_d = d
			best = str(pid)
	if best == "":
		return
	_open_place(best)


func _open_place(pid: String) -> void:
	if _overlay == null:
		_build_overlay()
	var nodes := _available_at(pid)
	_overlay_title.text = "%s ｜ %s" % [str(PLACE_NAMES.get(pid, pid)),
		"%d 个可前往" % nodes.size() if nodes.size() > 0 else "暂无可进行的剧情"]
	for c in _overlay_box.get_children():
		c.queue_free()
	if nodes.is_empty():
		var hint := Label.new()
		hint.text = "这里已经走完了，换个地方看看。"
		hint.modulate = Color(0.7, 0.72, 0.76)
		_overlay_box.add_child(hint)
		for id in _done_at(pid):
			var l := Label.new()
			l.text = "· 已完成：%s" % str(GameData.nodes[id].get("name", id))
			l.modulate = Color(0.55, 0.62, 0.58)
			_overlay_box.add_child(l)
	else:
		for id in nodes:
			var n: Dictionary = GameData.nodes[id]
			var b := Button.new()
			b.text = "%s（Day %d · %s）" % [str(n.get("name", id)), int(n.get("day", 1)),
				str(GameData.per[clampi(int(n.get("per", 0)), 0, GameData.per.size() - 1)] if GameData.per.size() > 0 else "")]
			b.custom_minimum_size = Vector2(420, 40)
			b.pressed.connect(_enter_node.bind(str(id)))
			_overlay_box.add_child(b)
	var close := Button.new()
	close.text = "关闭"
	close.custom_minimum_size = Vector2(420, 34)
	close.pressed.connect(func(): _overlay_panel.visible = false)
	_overlay_box.add_child(close)
	_overlay_panel.visible = true


func _build_overlay() -> void:
	_overlay = CanvasLayer.new()
	_overlay.layer = 30
	add_child(_overlay)
	_overlay_panel = PanelContainer.new()
	_overlay_panel.position = Vector2(560, 180)
	_overlay_panel.custom_minimum_size = Vector2(460, 0)
	_overlay_panel.visible = false
	_overlay.add_child(_overlay_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_overlay_panel.add_child(box)
	_overlay_title = Label.new()
	_overlay_title.add_theme_font_size_override("font_size", 18)
	box.add_child(_overlay_title)
	_overlay_box = VBoxContainer.new()
	_overlay_box.add_theme_constant_override("separation", 6)
	box.add_child(_overlay_box)


func _available_at(pid: String) -> Array:
	var out: Array = []
	for id in GameData.available_ids(GameState.done):
		if str(GameData.nodes[id].get("loc", "")) == pid:
			out.append(id)
	return out


func _done_at(pid: String) -> Array:
	var out: Array = []
	for id in GameState.done:
		if GameData.nodes.has(id) and str(GameData.nodes[id].get("loc", "")) == pid:
			out.append(id)
	return out


func _enter_node(id: String) -> void:
	GameState.node_id = id
	GameState.shot_index = 0
	GameState.map_pref = "3d"
	get_tree().change_scene_to_file("res://scenes/story.tscn")


# ── 街边设施 ───────────────────────────────────────────
func _planter(p: Vector3, w := 0.9) -> void:
	_box(Vector3(w, 0.22, 0.42), p + Vector3(0, 0.11, 0), _mat("stone", 1.6), null)
	_box(Vector3(w - 0.12, 0.04, 0.30), p + Vector3(0, 0.23, 0), _mat("grass", 2.0), null)
	for i in range(3):
		_sphere(0.13, p + Vector3(-w * 0.3 + float(i) * w * 0.3, 0.30, 0.0), _mat("grass", 1.4), null)


func _planters() -> void:
	for x in [-11.0, -7.6, -4.4, -1.2, 2.0, 5.2, 8.4, 11.2]:
		_planter(Vector3(x, SIDEWALK_H, -8.3))
		_planter(Vector3(x, SIDEWALK_H, 8.3))
	for z in [-6.6, -3.4, 0.0, 3.4, 6.6]:
		_planter(Vector3(-11.4, SIDEWALK_H, z), 0.9)
		_planter(Vector3(11.4, SIDEWALK_H, z), 0.9)


func _rail_line(a: Vector3, b: Vector3) -> void:
	var dir := (b - a)
	var length := dir.length()
	if length < 0.2:
		return
	dir = dir / length
	var n := int(length / 0.9)
	var post := StandardMaterial3D.new()
	post.albedo_color = Color(0.72, 0.74, 0.72)
	post.roughness = 0.5
	post.metallic = 0.4
	for i in range(n + 1):
		var p := a + dir * (float(i) * 0.9)
		_box(Vector3(0.05, 0.42, 0.05), p + Vector3(0, 0.21, 0), post, null)
	# 两道横杆
	var mid := (a + b) * 0.5
	var sz := Vector3(absf(b.x - a.x), 0.04, absf(b.z - a.z))
	sz.x = maxf(sz.x, 0.05)
	sz.z = maxf(sz.z, 0.05)
	_box(sz + Vector3(0, 0, 0), Vector3(mid.x, SIDEWALK_H + 0.36, mid.z), post, null)
	_box(sz, Vector3(mid.x, SIDEWALK_H + 0.20, mid.z), post, null)


func _railings() -> void:
	# 沿两条主干道两侧的人行道边缘装护栏
	for x0 in [-11.6, 11.6]:
		_rail_line(Vector3(x0, SIDEWALK_H, -8.6), Vector3(x0, SIDEWALK_H, 8.6))
	for z0 in [-8.6, 8.6]:
		_rail_line(Vector3(-11.6, SIDEWALK_H, z0), Vector3(11.6, SIDEWALK_H, z0))


# ── 车流 ───────────────────────────────────────────────
func _moving_car(axis: String, lane: float, dir: int, speed: float, body: Color, start: float) -> void:
	var root := Node3D.new()
	add_child(root)
	var kind := _pick_car_kind(absi(int(lane * 17.0 + start * 3.0)))
	var vis := _car_visual(kind, 4.3)
	root.add_child(vis)
	root.position = Vector3(lane, 0.0, start) if axis == "z" else Vector3(start, 0.0, lane)
	# 车头灯
	if _head_mat == null:
		_head_mat = StandardMaterial3D.new()
		_head_mat.albedo_color = Color(1.0, 0.95, 0.75)
		_head_mat.emission_enabled = true
		_head_mat.emission = Color(1.0, 0.92, 0.62)
		_head_mat.emission_energy_multiplier = 1.2
	if axis == "z":
		root.rotation_degrees.y = -90.0 if dir > 0 else 90.0
	else:
		root.rotation_degrees.y = 0.0 if dir > 0 else 180.0
	_cars.append({"node": root, "axis": axis, "lane": lane, "base_lane": lane, "lane_target": lane,
		"dir": dir, "speed": speed, "wheels": _collect_wheels(vis), "cooldown": 0.0})


func _move_cars(delta: float) -> void:
	for c in _cars:
		var n: Node3D = c["node"]
		if str(c.get("axis", "")) == "route":
			var pts: Array = c["pts"]
			var i := int(c["i"])
			var target: Vector3 = pts[i]
			var to: Vector3 = target - n.position
			to.y = 0.0
			var d := to.length()
			if int(c.get("hold_idx", -1)) == i and float(c.get("hold_left", 0.0)) > 0.0:
				c["hold_left"] = float(c["hold_left"]) - delta
				continue
			if _route_blocked(n, target):
				continue
			var spd2 := float(c["speed"]) * delta
			if d <= spd2:
				n.position = target
				c["i"] = (i + 1) % pts.size()
				if int(c["i"]) == 3 and int(c.get("hold_idx", -1)) >= 0:
					_left_turns += 1
			else:
				n.position += to.normalized() * spd2
				n.rotation.y = atan2(-to.z, to.x)
			_clamp_car_road(n)
			for wl in (c.get("wheels", []) as Array):
				(wl as Node3D).rotate_object_local(Vector3.RIGHT, spd2 / 0.33)
			continue
		var p := n.position
		var dirv := Vector3(0, 0, float(c["dir"])) if str(c["axis"]) == "z" else Vector3(float(c["dir"]), 0, 0)
		# 前车礼让：同向同道、前方 5m 内有车就停等
		var blocked := false
		for o in _cars:
			if o == c:
				continue
			if str(o.get("axis", "")) != str(c.get("axis", "")):
				continue
			if signf(float(o["dir"])) != signf(float(c["dir"])):
				continue
			var op: Vector3 = (o["node"] as Node3D).position
			var gap := (op - p).dot(dirv)
			var lateral := absf((op - p).cross(dirv).length())
			if gap > 0.3 and gap < 5.0 and lateral < 1.2:
				blocked = true
				break
		if blocked:
			continue
		var spd := float(c["speed"]) * float(c["dir"]) * delta
		var spin: float = spd / 0.33
		for wl2 in (c.get("wheels", []) as Array):
			(wl2 as Node3D).rotate_object_local(Vector3.RIGHT, spin)
		if str(c["axis"]) == "z":
			p.z += spd
			if p.z > 42.0:
				p.z = -42.0
			elif p.z < -42.0:
				p.z = 42.0
		else:
			p.x += spd
			if p.x > 46.0:
				p.x = -46.0
			elif p.x < -46.0:
				p.x = 46.0
		n.position = p
		_clamp_car_road(n)
		for wl in (c.get("wheels", []) as Array):
			(wl as Node3D).rotate_object_local(Vector3(0, 1, 0), -spd / 0.11)


# ── 行人走动 ───────────────────────────────────────────
func _walker(points: Array, speed: float, variant: int = 0, cross: bool = false) -> void:
	if variant != 2:
		speed = minf(speed, 0.95)
	else:
		# 自行车速度固定为汽车的约 1/7
		speed = 0.6
	var node := _npc_node(variant)
	if node == null:
		return
	add_child(node)
	var rot := variant % points.size()
	var pts_rot: Array = []
	for k in range(points.size()):
		pts_rot.append(points[(k + rot) % points.size()])
	var p0: Vector3 = pts_rot[0]
	node.position = Vector3(p0.x, SIDEWALK_H, p0.z)
	_walkers.append({"node": node, "pts": pts_rot, "i": 1, "speed": speed, "t": float(variant) * 0.7,
		"cross": cross, "bike": variant == 2, "pause": 0.0})


func _car_route(points: Array, speed: float, body: Color, hold_idx: int = -1, hold_time: float = 0.0) -> void:
	var node := Node3D.new()
	add_child(node)
	var kind := _pick_car_kind(absi(int(speed * 31.0)))
	var vis := _car_visual(kind, 4.3)
	node.add_child(vis)
	node.position = points[0]
	_cars.append({"node": node, "pts": points, "i": 1, "speed": speed, "t": 0.0, "axis": "route", "dir": 1,
		"hold_idx": hold_idx, "hold_left": hold_time, "wheels": _collect_wheels(vis)})


func _move_walkers(delta: float) -> void:
	for w in _walkers:
		var node: Node3D = w["node"]
		var pts: Array = w["pts"]
		var i := int(w["i"])
		var target: Vector3 = pts[i]
		var to: Vector3 = target - node.position
		to.y = 0.0
		var d := to.length()
		# 走走停停：随机进入停顿
		if float(w.get("pause", 0.0)) > 0.0:
			w["pause"] = float(w["pause"]) - delta
			continue
		if randf() < 0.004:
			w["pause"] = randf_range(0.8, 2.2)
			continue
		var spd := float(w["speed"]) * delta
		var is_cross := bool(w.get("cross", false))
		# 过马路行人：东西向车流是绿灯时在路缘等
		if is_cross and _lights_ew == "green" and d > 0.35:
			var near_curb := node.position.distance_to(pts[(i - 1 + pts.size()) % pts.size()]) < 0.8
			if near_curb:
				w["t"] = float(w["t"]) + delta
				node.position.y = SIDEWALK_H + 0.01 * sin(float(w["t"]) * 2.0)
				_ped_waits += 1
				continue
		var dirv := to.normalized() if d > 0.001 else Vector3.FORWARD
		# 前方有车 → 侧向绕开
		if _car_near(node.position, dirv, 2.0):
			_ped_detours += 1
			var side := dirv.cross(Vector3.UP).normalized()
			node.position += side * float(w["speed"]) * delta
			node.rotation.y = lerp_angle(node.rotation.y, atan2(side.x, side.z), 0.15)
		elif d <= spd:
			node.position = target
			w["i"] = (i + 1) % pts.size()
		else:
			node.position += dirv * spd
		if bool(w.get("bike", false)):
			# 自行车模型前向为 +X：按运动方向严格对齐，不允许横移
			node.rotation.y = lerp_angle(node.rotation.y, atan2(dirv.z, dirv.x), 0.5)
		else:
			node.rotation.y = lerp_angle(node.rotation.y, atan2(dirv.x, dirv.z), 0.18)
		w["t"] = float(w["t"]) + delta
		var t := float(w["t"])
		node.position.y = SIDEWALK_H + 0.035 * absf(sin(t * 4.2))
		node.rotation.z = sin(t * 4.2) * 0.035


func _car_near(pos: Vector3, dirv: Vector3, radius: float) -> bool:
	for c in _cars:
		var cn: Node3D = c["node"]
		var rel: Vector3 = cn.position - pos
		rel.y = 0.0
		var d := rel.length()
		if d < 0.6 or d > radius:
			continue
		if rel.normalized().dot(dirv) > 0.6:
			return true
	return false

func _manhole(p: Vector3) -> void:
	_cyl(0.26, 0.02, p + Vector3(0, 0.012, 0), _mat("roof", 1.0))


func _bin(p: Vector3) -> void:
	_cyl(0.14, 0.42, p + Vector3(0, 0.21, 0), _mat("concrete", 2.0))
	_cyl(0.16, 0.04, p + Vector3(0, 0.44, 0), _mat("roof", 1.0))


func _hydrant(p: Vector3) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.72, 0.22, 0.20)
	m.roughness = 0.5
	_cyl(0.07, 0.34, p + Vector3(0, 0.17, 0), m)
	_cyl(0.10, 0.05, p + Vector3(0, 0.36, 0), m)


func _bench_side(p: Vector3) -> void:
	_box(Vector3(0.9, 0.07, 0.32), p + Vector3(0, 0.28, 0), _mat("brick", 1.0))
	_box(Vector3(0.9, 0.20, 0.06), p + Vector3(0, 0.38, -0.15), _mat("brick", 1.0))
	for sx in [-0.34, 0.34]:
		_box(Vector3(0.06, 0.28, 0.28), p + Vector3(sx, 0.14, 0), _mat("roof", 1.0))


func _street_props() -> void:
	# 井盖（车道中心线上）
	for p in [Vector3(-6.0, 0.0, 1.2), Vector3(0.0, 0.0, -2.2), Vector3(6.0, 0.0, 4.6), Vector3(-3.4, 0.02, 3.0)]:
		_manhole(p)
	# 垃圾桶 / 消防栓 / 长椅 沿街
	for p in [Vector3(-10.6, SIDEWALK_H, -7.9), Vector3(10.6, SIDEWALK_H, 7.9), Vector3(-0.4, SIDEWALK_H, 8.0)]:
		_bin(p)
	for p in [Vector3(-6.6, SIDEWALK_H, 7.7), Vector3(6.6, SIDEWALK_H, -7.7), Vector3(10.7, SIDEWALK_H, -4.0)]:
		_hydrant(p)
	for p in [Vector3(-8.4, SIDEWALK_H, 7.6), Vector3(4.6, SIDEWALK_H, -7.6), Vector3(-10.7, SIDEWALK_H, 1.6)]:
		_bench_side(p)


# ── 氛围 ───────────────────────────────────────────────
func _apply_mood(name: String) -> void:
	if not MOODS.has(name):
		name = "city"
	_mood = name
	if _env == null or _sun == null or _sky == null:
		return
	match name:
		"calm":
			_sky.sky_top_color = Color(0.52, 0.66, 0.78)
			_sky.sky_horizon_color = Color(0.94, 0.86, 0.72)
			_env.ambient_light_energy = 0.40
			_env.tonemap_exposure = 0.80
			_env.glow_intensity = 0.20
			_sun.light_energy = 0.95
			_sun.light_color = Color(1.0, 0.94, 0.82)
			_set_lights(0.0, 0.0)
		"city":
			_sky.sky_top_color = Color(0.55, 0.68, 0.80)
			_sky.sky_horizon_color = Color(0.82, 0.86, 0.88)
			_env.ambient_light_energy = 0.32
			_env.tonemap_exposure = 0.72
			_env.glow_intensity = 0.22
			_sun.light_energy = 0.95
			_sun.light_color = Color(1, 1, 1)
			_set_lights(0.0, 0.0)
		"tense":
			_sky.sky_top_color = Color(0.36, 0.40, 0.46)
			_sky.sky_horizon_color = Color(0.66, 0.64, 0.60)
			_env.ambient_light_energy = 0.24
			_env.tonemap_exposure = 0.64
			_env.glow_intensity = 0.16
			_sun.light_energy = 0.72
			_sun.light_color = Color(1.0, 0.90, 0.86)
			_set_lights(0.4, 0.5)
		"night":
			_sky.sky_top_color = Color(0.05, 0.07, 0.13)
			_sky.sky_horizon_color = Color(0.14, 0.17, 0.24)
			_env.ambient_light_energy = 0.16
			_env.tonemap_exposure = 0.95
			_env.glow_intensity = 0.30
			_sun.light_energy = 0.10
			_sun.light_color = Color(0.62, 0.72, 1.0)
			_set_lights(0.55, 1.0)
		"dark":
			_sky.sky_top_color = Color(0.02, 0.03, 0.05)
			_sky.sky_horizon_color = Color(0.05, 0.06, 0.09)
			_env.ambient_light_energy = 0.05
			_env.tonemap_exposure = 0.85
			_env.glow_intensity = 0.38
			_sun.light_energy = 0.03
			_sun.light_color = Color(0.5, 0.6, 0.9)
			_set_lights(0.75, 1.3)
	if _ui_mode != null:
		_update_mode_ui()


func _set_lights(window_energy: float, lamp_energy: float) -> void:
	# 窗光：所有立面材质
	for key in _mat_cache.keys():
		var m: Material = _mat_cache[key]
		if m is StandardMaterial3D and str(key).begins_with("facade_"):
			var sm := m as StandardMaterial3D
			sm.emission_enabled = window_energy > 0.01
			if sm.emission_enabled:
				var st2 := str(key).substr(7).split("_")[0]
				if _tex_cache.has("emis_" + st2):
					sm.emission_texture = _tex_cache["emis_" + st2]
				sm.emission = Color(1.0, 0.84, 0.58)
				sm.emission_energy_multiplier = window_energy
	if _lamp_mat != null:
		_lamp_mat.emission_energy_multiplier = lamp_energy
	for ol in _lamp_lights:
		(ol as OmniLight3D).light_energy = 1.6 if lamp_energy > 0.5 else 0.0
	if _head_mat != null:
		_head_mat.emission_energy_multiplier = 3.2 if lamp_energy > 0.5 else 1.2


func _cycle_mood() -> void:
	var i := MOODS.find(_mood)
	_apply_mood(str(MOODS[(i + 1) % MOODS.size()]))


func _mood_label() -> String:
	match _mood:
		"calm": return "晴天"
		"city": return "白天"
		"tense": return "阴沉"
		"night": return "夜晚"
		"dark": return "深夜"
	return _mood


# ── 外围街区（让城市不像沙盘）─────────────────────────
func _build_surroundings() -> void:
	var land := []
	for pid in LAYOUT.keys():
		var L: Array = LAYOUT[pid]
		land.append(Vector2(float(L[0]), float(L[1])))
	# 外围 7.2 间距的填充街区
	for gx in range(COLS.size()):
		for gz in range(ROWS.size()):
			var cx: float = COLS[gx]
			var cz: float = ROWS[gz]
			# 内圈 3x3 已经由 LAYOUT 地标占用
			if absf(cx) < 32.0 and absf(cz) < 32.0:
				continue
			_filler_block(cx, cz, gx - 2, gz - 2)
	# 外围道路（延伸网格）
	for gx in range(-7, 8):
		var rx := float(gx) * 7.2 + 3.6
		if absf(rx) > 44.0:
			continue
		_box(Vector3(4.0, 0.012, 84.0), Vector3(rx, 0.007, 0), _mat("road", 6.0), null)
	for gz in range(-6, 7):
		var rz := float(gz) * 7.2 + 3.6
		if absf(rz) > 44.0:
			continue
		_box(Vector3(96.0, 0.012, 4.0), Vector3(0, 0.007, rz), _mat("road", 6.0), null)



func _filler_block(cx: float, cz: float, gx: int, gz: int) -> void:
	_filler_count += 1
	var half := 4.6
	_box(Vector3(half * 2.0, SIDEWALK_H, half * 2.0), Vector3(cx, SIDEWALK_H * 0.5, cz), _mat("sidewalk_light", 3.0), null)
	# 样板街占用的地块：既不填程序化楼，也不放唯一模型（见 _place_unique_buildings）
	if _street_on and Street.is_reserved(cx, cz):
		return
	# 唯一模型专用地块：只放那一栋
	for mn in UNIQUE_SITES.keys():
		var site: Array = UNIQUE_SITES[mn]
		if absf(cx - float(site[0])) < 0.5 and absf(cz - float(site[1])) < 0.5:
			return
	var seed := absi(gx * 31 + gz * 17)
	# 特殊建筑：整块替换，绝不与程序化楼叠加
	_filler_procedural(cx, cz, seed)
	if seed % 5 == 0:
		_tree(Vector3(cx + 6.4, SIDEWALK_H, cz + 6.4))



func _filler_procedural(cx: float, cz: float, seed: int) -> void:
	# 6 种体型 + 按 seed 变化的配色/层数，避免"千楼一面"
	var styles: int = 6
	var style := seed % styles
	var tints := [
		Color(0.97, 0.97, 0.95), Color(0.70, 0.81, 0.95), Color(0.97, 0.93, 0.66),
		Color(0.84, 0.84, 0.83), Color(0.93, 0.88, 0.78), Color(0.76, 0.90, 0.80),
		Color(0.95, 0.84, 0.80), Color(0.74, 0.78, 0.85), Color(0.90, 0.86, 0.68),
		Color(0.88, 0.80, 0.88),
	]
	var tint: Color = tints[seed % tints.size()]
	var facade_options: Array = ["brick", "stone", "concrete", "brick", "stone", "concrete"]
	var facade_kind: String = str(facade_options[style])
	var body_mat := _mat("facade_%s" % facade_kind, 1.0, 0.85).duplicate() as StandardMaterial3D
	body_mat.albedo_color = tint
	var band_mat := _mat("concrete", 2.0, 0.9).duplicate() as StandardMaterial3D
	band_mat.albedo_color = tint.darkened(0.18)
	var roof_col := Color(0.26, 0.27, 0.28)
	var h := 6.0
	var w := 6.4
	var d := 6.4
	match style:
		0:  # 低层砖楼 + 坡顶
			h = 6.0 + float(seed % 3) * 1.6
			w = 7.4 + float(seed % 2) * 0.8
			d = 7.0
			_box(Vector3(w, h, d), Vector3(cx, SIDEWALK_H + h * 0.5, cz), body_mat, null)
			_box(Vector3(w + 0.3, 0.35, d + 0.3), Vector3(cx, SIDEWALK_H + h + 0.15, cz), _mat("roof", 2.0), null)
			_box(Vector3(w * 0.66, 0.9, d * 0.66), Vector3(cx, SIDEWALK_H + h + 0.8, cz), _mat("roof", 2.0), null)
		1:  # 中层公寓 + 每层腰线
			h = 9.0 + float(seed % 5) * 1.8
			w = 6.6
			d = 6.0
			_box(Vector3(w, h, d), Vector3(cx, SIDEWALK_H + h * 0.5, cz), body_mat, null)
			for k in range(1, int(h / 3.0) + 1):
				_box(Vector3(w + 0.16, 0.22, d + 0.16), Vector3(cx, SIDEWALK_H + 3.0 * float(k), cz), band_mat, null)
			_cyl(0.7, 1.6, Vector3(cx + 1.4, SIDEWALK_H + h + 0.8, cz - 1.4), _mat("roof", 1.0))
		2:  # 玻璃塔 + 收分
			h = 14.0 + float(seed % 4) * 2.2
			w = 6.2
			d = 6.2
			_box(Vector3(w, h * 0.78, d), Vector3(cx, SIDEWALK_H + h * 0.39, cz), _mat("facade_glass", 1.0), null)
			_box(Vector3(w * 0.72, h * 0.22, d * 0.72), Vector3(cx, SIDEWALK_H + h * 0.89, cz), _mat("facade_glass", 1.0), null)
			_cyl(0.08, 2.4, Vector3(cx, SIDEWALK_H + h + 1.2, cz), _mat("roof", 1.0))
		3:  # 商铺 + 雨棚
			h = 4.6
			w = 8.0
			d = 6.4
			_box(Vector3(w, h, d), Vector3(cx, SIDEWALK_H + h * 0.5, cz), body_mat, null)
			_box(Vector3(w + 0.5, 0.16, 1.6), Vector3(cx, SIDEWALK_H + h * 0.55, cz + d * 0.5 + 0.7), _mat("stone", 1.0), null)
			_box(Vector3(w * 0.86, 0.5, 0.16), Vector3(cx, SIDEWALK_H + h - 0.35, cz + d * 0.5 + 0.06), _mat("roof", 1.0), null)
		4:  # 阶梯双子塔
			h = 12.0 + float(seed % 3) * 1.5
			w = 7.2
			d = 6.4
			_box(Vector3(w * 0.46, h, d), Vector3(cx - w * 0.25, SIDEWALK_H + h * 0.5, cz), body_mat, null)
			_box(Vector3(w * 0.46, h * 0.72, d), Vector3(cx + w * 0.25, SIDEWALK_H + h * 0.36, cz), body_mat, null)
			_box(Vector3(w, 0.5, d), Vector3(cx, SIDEWALK_H + h + 0.2, cz), _mat("roof", 2.0), null)
		5:  # 带露台的矮楼
			h = 7.5
			w = 7.6
			d = 6.6
			_box(Vector3(w, h, d), Vector3(cx, SIDEWALK_H + h * 0.5, cz), body_mat, null)
			_box(Vector3(w * 0.5, 0.2, d * 0.5), Vector3(cx - w * 0.2, SIDEWALK_H + h + 0.1, cz + d * 0.2), _mat("stone", 1.0), null)
			for k in range(3):
				_box(Vector3(0.12, 0.6, 0.12), Vector3(cx - w * 0.42 + float(k) * w * 0.42, SIDEWALK_H + h + 0.5, cz + d * 0.42), _mat("roof", 1.0), null)
	# 树（少量街区）
	if seed % 6 == 0:
		_tree(Vector3(cx + 6.4, SIDEWALK_H, cz + 6.4))

func _caffe_building(x: float, z: float, target_h: float) -> void:
	if not _caffe_ready:
		_caffe_ready = true
		_caffe_scene = load("res://art/models/city/caffe_clean.glb") as PackedScene
	if _caffe_scene == null:
		return
	var inst := _caffe_scene.instantiate() as Node3D
	inst.rotation_degrees.y = float(absi(int(x * 13.0 + z * 7.0)) % 360)
	add_child(inst)
	_fit_caffe.call_deferred(inst, x, z, target_h)


func _fit_caffe(inst: Node3D, x: float, z: float, target_h: float) -> void:
	if not is_instance_valid(inst):
		return
	await get_tree().process_frame
	var bb := AABB()
	var first := true
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if not mi.visible:
			continue
		var b: AABB = mi.global_transform * mi.get_aabb()
		bb = b if first else bb.merge(b)
		first = false
	if first or bb.size.y < 0.001:
		inst.queue_free()
		return
	var foot := maxf(bb.size.x, bb.size.z)
	var sc: float = maxf(9.6 / maxf(maxf(bb.size.x, bb.size.z), 0.01), minf(target_h, 6.5) / bb.size.y)
	inst.scale = Vector3(sc, sc, sc)
	await get_tree().process_frame
	var bb2 := AABB()
	var second := true
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if not mi.visible:
			continue
		var b: AABB = mi.global_transform * mi.get_aabb()
		bb2 = b if second else bb2.merge(b)
		second = false
	var c := bb2.get_center()
	inst.position += Vector3(x - c.x, SIDEWALK_H - bb2.position.y, z - c.z)
	print("[fit] ", inst.name, " 尺寸=", bb2.size, " 高=", snappedf(bb2.size.y, 0.01), " 底=", snappedf(bb2.position.y, 0.01), " at=", Vector2(x, z))
	print("[caffe] 放置于 ", Vector2(x, z), " 高=", snappedf(bb2.size.y, 0.01))

func _show_player_cam() -> void:
	await get_tree().create_timer(1.0).timeout
	var p := _player.position
	_cam.position = p + Vector3(2.2, 1.5, 2.2)
	_cam.look_at(p + Vector3(0, 0.6, 0), Vector3.UP)


# ── 红绿灯 ────────────────────────────────────────────
func _traffic_light(x: float, z: float) -> void:
	_cyl(0.06, 2.4, Vector3(x, 1.2, z), _mat("roof", 1.0))
	var ns_mat := StandardMaterial3D.new()
	ns_mat.albedo_color = Color(0.2, 0.9, 0.35)
	ns_mat.emission_enabled = true
	ns_mat.emission = Color(0.2, 1.0, 0.4)
	ns_mat.emission_energy_multiplier = 2.0
	var ew_mat := StandardMaterial3D.new()
	ew_mat.albedo_color = Color(0.9, 0.25, 0.25)
	ew_mat.emission_enabled = true
	ew_mat.emission = Color(1.0, 0.3, 0.3)
	ew_mat.emission_energy_multiplier = 2.0
	var s_ns := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.11
	sm.height = 0.22
	s_ns.mesh = sm
	s_ns.material_override = ns_mat
	s_ns.position = Vector3(x, 2.5, z)
	add_child(s_ns)
	var s_ew := MeshInstance3D.new()
	var sm2 := SphereMesh.new()
	sm2.radius = 0.11
	sm2.height = 0.22
	s_ew.mesh = sm2
	s_ew.material_override = ew_mat
	s_ew.position = Vector3(x, 2.28, z)
	add_child(s_ew)
	_light_mats.append({"ns": ns_mat, "ew": ew_mat})


func _update_lights(delta: float) -> void:
	_light_t += delta
	if _light_t >= 5.0:
		_light_t = 0.0
		if _lights_ns == "green":
			_lights_ns = "red"
			_lights_ew = "green"
		else:
			_lights_ns = "green"
			_lights_ew = "red"
		for lm in _light_mats:
			var ns_m: StandardMaterial3D = lm["ns"]
			var ew_m: StandardMaterial3D = lm["ew"]
			ns_m.emission = Color(0.2, 1.0, 0.4) if _lights_ns == "green" else Color(1.0, 0.3, 0.3)
			ew_m.emission = Color(0.2, 1.0, 0.4) if _lights_ew == "green" else Color(1.0, 0.3, 0.3)


func _must_stop(_pos: Vector3, _axis: String) -> bool:
	# 车辆不再等红绿灯（只保留信号灯作为街景），靠车距/让行规则保持秩序
	return false


func _bump_headlights(night: bool) -> void:
	if _head_mat != null:
		_head_mat.emission_energy_multiplier = 3.2 if night else 1.2


func _follow_factor(n: Node3D, axis: String, dir: int, pos: Vector3) -> float:
	var factor := 1.0
	for o in _cars:
		var on: Node3D = o["node"]
		if on == n:
			continue
		if str(o.get("axis", "")) != axis:
			continue
		var other := on.position
		var gap := 3.6 + 0.55 * float(o.get("len", 1.5))
		if axis == "z":
			if absf(other.x - pos.x) > 0.75:
				continue
			var ahead: float = (other.z - pos.z) * float(dir)
			if ahead > 0.1 and ahead < gap + 4.0:
				factor = minf(factor, clampf((ahead - gap) / 4.0, 0.0, 1.0))
		else:
			if absf(other.z - pos.z) > 0.75:
				continue
			var ahead2: float = (other.x - pos.x) * float(dir)
			if ahead2 > 0.1 and ahead2 < gap + 4.0:
				factor = minf(factor, clampf((ahead2 - gap) / 4.0, 0.0, 1.0))
	return factor


func _big_vehicle(axis: String, lane: float, dir: int, speed: float, body: Color, start: float, length: float, height: float, kind: String) -> void:
	var root := Node3D.new()
	add_child(root)
	var model_kind := "van" if length > 5.0 else "van"
	var vis := _car_visual(model_kind, length * 0.55, body)
	root.add_child(vis)
	root.position = Vector3(lane, 0.0, start) if axis == "z" else Vector3(start, 0.0, lane)
	if _head_mat == null:
		_head_mat = StandardMaterial3D.new()
		_head_mat.albedo_color = Color(1.0, 0.95, 0.75)
		_head_mat.emission_enabled = true
		_head_mat.emission = Color(1.0, 0.92, 0.62)
		_head_mat.emission_energy_multiplier = 1.2
	if axis == "z":
		root.rotation_degrees.y = -90.0 if dir > 0 else 90.0
	else:
		root.rotation_degrees.y = 0.0 if dir > 0 else 180.0
	_cars.append({"node": root, "axis": axis, "lane": lane, "base_lane": lane, "lane_target": lane,
		"dir": dir, "speed": speed, "len": length, "cooldown": 0.0})


func _gap_test() -> void:
	await get_tree().create_timer(20.0).timeout
	var worst := 99.0
	var worst_pair := ""
	for a in _cars:
		for b in _cars:
			if a == b:
				continue
			var na: Node3D = a["node"]
			var nb: Node3D = b["node"]
			if str(a.get("axis", "")) != str(b.get("axis", "")) or str(a.get("axis", "")) == "route":
				continue
			var pa := na.position
			var pb := nb.position
			var along := absf(pb.x - pa.x) if str(a["axis"]) == "x" else absf(pb.z - pa.z)
			var cross := absf(pb.z - pa.z) if str(a["axis"]) == "x" else absf(pb.x - pa.x)
			if cross < 0.8 and along < worst and along > 0.01:
				worst = along
				worst_pair = "%s/%s" % [str(a.get("len", 1.5)), str(b.get("len", 1.5))]
	for c in _cars:
		if float(c.get("len", 1.5)) > 4.0:
			print("[bigcar] ", c.get("axis"), " pos=", (c["node"] as Node3D).position, " len=", c.get("len"))
	for c in _cars:
		if int(c.get("hold_idx", -1)) >= 0:
			print("[leftturn] i=", c["i"], " hold_left=", c.get("hold_left"), " pos=", (c["node"] as Node3D).position)
	print("[ped] 等灯帧=%d 绕车帧=%d" % [_ped_waits, _ped_detours])
	print("[lane] changes=%d left_turns=%d" % [_lane_changes, _left_turns])
	print("[gap] min_same_lane_gap=%.2f pair=%s cars=%d" % [worst, worst_pair, _cars.size()])
	print("[gap] RESULT = ", "PASS" if worst > 1.4 else "FAIL")
	get_tree().quit(0 if worst > 1.4 else 1)


func _route_blocked(n: Node3D, target: Vector3) -> bool:
	var to := target - n.position
	to.y = 0.0
	if to.length() < 0.01:
		return false
	var dirv := to.normalized()
	for o in _cars:
		var on: Node3D = o["node"]
		if on == n:
			continue
		var rel := on.position - n.position
		rel.y = 0.0
		var d := rel.length()
		if d < 0.01 or d > 4.5:
			continue
		if rel.normalized().dot(dirv) > 0.86:
			return true
	return false


func _lane_free(c: Dictionary, new_lane: float) -> bool:
	var axis := str(c.get("axis", ""))
	var pos: Vector3 = (c["node"] as Node3D).position
	for o in _cars:
		if o == c:
			continue
		if str(o.get("axis", "")) != axis:
			continue
		var op: Vector3 = (o["node"] as Node3D).position
		var od := absf(op.x - new_lane) if axis == "z" else absf(op.z - new_lane)
		var ad := absf(op.z - pos.z) if axis == "z" else absf(op.x - pos.x)
		if od < 1.0 and ad < 6.5:
			return false
	return true


func _try_lane_change(c: Dictionary, blocked: bool, delta: float) -> void:
	c["cooldown"] = maxf(0.0, float(c.get("cooldown", 0.0)) - delta)
	var axis := str(c.get("axis", ""))
	var pos: Vector3 = (c["node"] as Node3D).position
	var lane := float(c.get("lane", 0.0))
	var base := float(c.get("base_lane", lane))
	if blocked and float(c.get("cooldown", 0.0)) <= 0.0:
		# 尝试换到邻近车道（左右各 0.9m）
		for off in [-0.9, 0.9]:
			var cand := base + float(off)
			if _lane_free(c, cand):
				c["lane_target"] = cand
				c["cooldown"] = 2.2
				_lane_changes += 1
				break
	elif not blocked and absf(lane - base) > 0.05 and float(c.get("cooldown", 0.0)) <= 0.0:
		if _lane_free(c, base):
			c["lane_target"] = base
			c["cooldown"] = 2.0
	# 横向平滑移动
	var tgt := float(c.get("lane_target", lane))
	if absf(tgt - lane) > 0.02:
		var step := clampf(tgt - lane, -2.2 * delta, 2.2 * delta)
		lane += step
		c["lane"] = lane
		if axis == "z":
			pos.x = lane
		else:
			pos.z = lane
		(c["node"] as Node3D).position = pos


func _turn_box(x: float, z: float) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.86, 0.74, 0.26)
	m.emission_enabled = true
	m.emission = Color(0.95, 0.82, 0.30)
	m.emission_energy_multiplier = 0.12
	# 待转区：虚线边框样式（两条平行细条）
	_box(Vector3(1.8, 0.02, 0.10), Vector3(x, 0.015, z - 0.40), m, null)
	_box(Vector3(1.8, 0.02, 0.10), Vector3(x, 0.015, z + 0.40), m, null)
	_box(Vector3(0.10, 0.02, 0.90), Vector3(x - 0.85, 0.015, z), m, null)
	_box(Vector3(0.10, 0.02, 0.90), Vector3(x + 0.85, 0.015, z), m, null)


func _build_hero_model() -> void:
	var ps := load("res://art/models/player/hero.fbx") as PackedScene
	if ps == null:
		_build_primitive_hero()
		return
	var hero := ps.instantiate() as Node3D
	hero.rotation_degrees = Vector3(0, 180, 0)
	var s := 1.6
	hero.scale = Vector3(s, s, s)
	_player_rig.add_child(hero)
	await get_tree().process_frame
	_hero_model = hero
	_tint_hero(hero)
	var sk := hero.find_children("*", "Skeleton3D", true, false)
	if sk.size() > 0:
		_hero_skel = sk[0] as Skeleton3D
		_hero_bind = {}
		for bn in ["L_Thigh", "R_Thigh", "L_Calf", "R_Calf", "L_Upperarm", "R_Upperarm", "L_Forearm", "R_Forearm", "Spine02", "Head"]:
			var idx := _hero_skel.find_bone(bn)
			if idx >= 0:
				_hero_bind[bn] = {"idx": idx, "rest": _hero_skel.get_bone_pose_rotation(idx)}
	# 手臂从 T-pose 放下（绕 Z 轴内收）
	for bn2 in ["L_Upperarm", "R_Upperarm"]:
		if _hero_bind.has(bn2):
			var r2: Dictionary = _hero_bind[bn2]
			var q0: Quaternion = r2["rest"]
			var sign := 1.0 if bn2 == "L_Upperarm" else -1.0
			r2["rest"] = q0 * Quaternion(Vector3.BACK, -1.55 * sign)
			_hero_skel.set_bone_pose_rotation(int(r2["idx"]), r2["rest"])
		print("[hero] bones bound=", _hero_bind.size())


func _tint_hero(hero: Node3D) -> void:
	var palette := {
		"Body": Color(0.86, 0.71, 0.60), "Scalp_Male": Color(0.86, 0.71, 0.60),
		"Hair_Shape": Color(0.10, 0.09, 0.09), "Space_bun_B": Color(0.10, 0.09, 0.09),
		"topcloth": Color(0.86, 0.88, 0.92), "pants": Color(0.24, 0.28, 0.38),
		"sandals": Color(0.16, 0.14, 0.13), "Eye": Color(0.92, 0.92, 0.95),
		"Teeth": Color(0.95, 0.95, 0.93), "Tongue": Color(0.85, 0.55, 0.58),
	}
	for m in hero.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var mat := StandardMaterial3D.new()
		var key := str(mi.name)
		mat.albedo_color = palette.get(key, Color(0.78, 0.78, 0.80))
		mat.roughness = 0.62 if key != "Hair_Shape" else 0.45
		mi.material_override = mat


func _update_hero_pose(delta: float) -> void:
	if _hero_skel == null or _hero_bind.is_empty():
		return
	var moving := _player.velocity.length() > 0.3
	if moving:
		_walk_phase += delta * 7.5
	else:
		_walk_phase = lerpf(_walk_phase, 0.0, 0.15)
	var sw := sin(_walk_phase) * 0.55
	var sw2 := sin(_walk_phase + PI) * 0.55
	var amp := 0.55 if moving else 0.0
	_pose_bone("L_Thigh", sw * amp)
	_pose_bone("R_Thigh", sw2 * amp)
	_pose_bone("L_Calf", maxf(0.0, -sw) * amp * 0.9)
	_pose_bone("R_Calf", maxf(0.0, -sw2) * amp * 0.9)
	_pose_bone("L_Upperarm", sw2 * amp * 0.7)
	_pose_bone("R_Upperarm", sw * amp * 0.7)


func _pose_bone(bname: String, angle: float) -> void:
	var rec: Dictionary = _hero_bind[bname]
	var idx := int(rec["idx"])
	var rest: Quaternion = rec["rest"]
	var q := rest * Quaternion(Vector3.RIGHT, angle)
	_hero_skel.set_bone_pose_rotation(idx, q)


func _model_aabb(n: Node3D) -> AABB:
	var bb := AABB()
	var first := true
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var b := mi.global_transform * mi.get_aabb()
		if first:
			bb = b
			first = false
		else:
			bb = bb.merge(b)
	return bb


func _build_primitive_hero() -> void:
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.86, 0.70, 0.58)
	skin.roughness = 0.75
	var shirt := StandardMaterial3D.new()
	shirt.albedo_color = Color(0.30, 0.50, 0.72)
	shirt.roughness = 0.8
	var pants := StandardMaterial3D.new()
	pants.albedo_color = Color(0.20, 0.22, 0.28)
	pants.roughness = 0.85
	var shoe := StandardMaterial3D.new()
	shoe.albedo_color = Color(0.12, 0.12, 0.14)

	var torso := MeshInstance3D.new()
	var tbox := BoxMesh.new()
	tbox.size = Vector3(0.46, 0.62, 0.26)
	torso.mesh = tbox
	torso.material_override = shirt
	torso.position = Vector3(0, 1.05, 0)
	_player_rig.add_child(torso)

	var head := MeshInstance3D.new()
	var hs := SphereMesh.new()
	hs.radius = 0.17
	hs.height = 0.34
	head.mesh = hs
	head.material_override = skin
	head.position = Vector3(0, 1.55, 0)
	_player_rig.add_child(head)

	for i in range(2):
		var arm := MeshInstance3D.new()
		var ab := CapsuleMesh.new()
		ab.radius = 0.075
		ab.height = 0.56
		arm.mesh = ab
		arm.material_override = shirt
		arm.position = Vector3(-0.30 + 0.60 * float(i), 1.05, 0)
		_player_rig.add_child(arm)
		_player_arms.append(arm)
	for i in range(2):
		var leg := MeshInstance3D.new()
		var lb := CapsuleMesh.new()
		lb.radius = 0.095
		lb.height = 0.72
		leg.mesh = lb
		leg.material_override = pants
		leg.position = Vector3(-0.12 + 0.24 * float(i), 0.40, 0)
		_player_rig.add_child(leg)
		_player_legs.append(leg)
	for i in range(2):
		var s2 := MeshInstance3D.new()
		var sb := BoxMesh.new()
		sb.size = Vector3(0.16, 0.08, 0.28)
		s2.mesh = sb
		s2.material_override = shoe
		s2.position = Vector3(-0.12 + 0.24 * float(i), 0.04, 0.04)
		_player_rig.add_child(s2)


func _place_freecam() -> void:
	await get_tree().create_timer(1.0).timeout
	var p := _player.global_position
	_cam.position = p + Vector3(7.0, 6.0, 7.0)
	_cam.look_at(p + Vector3(0, 0.6, 0), Vector3.UP)
	print("[freecam] player=", p, " cam=", _cam.position)


func _car_scene(kind: String) -> PackedScene:
	if _car_cache.has(kind):
		return _car_cache[kind] as PackedScene
	var fname := str(CAR_FILES.get(kind, CAR_FILES["sedan"]))
	var path := fname if fname.begins_with("res://") else ("res://art/models/cars/%s.fbx" % fname)
	var ps: PackedScene = load(path) as PackedScene
	_car_cache[kind] = ps
	return ps


func _pick_car_kind(seed_val: int) -> String:
	var kinds := ["sedan", "sport", "hatch", "muscle", "police", "van"]
	return str(kinds[absi(seed_val) % kinds.size()])


func _car_visual(kind: String, target_len: float, tint: Color = Color(1, 1, 1)) -> Node3D:
	var holder := Node3D.new()
	var key := str(CAR_FILES.get(kind, CAR_FILES["sedan"]))
	var merged_path := key.get_basename() + "_merged.res"
	var model: Node3D = null
	var bb := AABB()
	if ResourceLoader.exists(merged_path):
		var mesh := load(merged_path) as ArrayMesh
		if mesh != null:
			# 按颜色复制一份网格材质（预烘网格里车漆已固定，这里按本次颜色重刷）
			var tint_key := str(tint)
			var cache_key := merged_path + tint_key
			if _car_mesh_cache.has(cache_key):
				mesh = _car_mesh_cache[cache_key] as ArrayMesh
			elif tint != Color(1, 1, 1):
				var painted := mesh.duplicate() as ArrayMesh
				for s in range(mesh.get_surface_count()):
					var m0 := mesh.surface_get_material(s) as StandardMaterial3D
					if m0 == null:
						continue
					var nm0 := str(m0.resource_name).to_lower()
					if nm0.contains("paint") and not nm0.contains("black"):
						var mc := m0.duplicate() as StandardMaterial3D
						mc.albedo_color = tint
						mc.metallic = 0.2
						mc.roughness = 0.35
						painted.surface_set_material(s, mc)
				_car_mesh_cache[cache_key] = painted
				mesh = painted
			var body := MeshInstance3D.new()
			body.mesh = mesh
			holder.add_child(body)
			model = body
			bb = mesh.get_aabb()
	if model == null:
		var ps := load(key) as PackedScene
		if ps == null:
			return holder
		var inst := ps.instantiate() as Node3D
		holder.add_child(inst)
		model = inst
		var first := true
		for m in inst.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			var b: AABB = mi.global_transform * mi.get_aabb()
			bb = b if first else bb.merge(b)
			first = false
		if first:
			return holder
		# 原始模型才需要刷车漆
		var paints := [
			Color(0.72, 0.16, 0.14), Color(0.55, 0.56, 0.58), Color(0.86, 0.68, 0.20),
			Color(0.88, 0.88, 0.86), Color(0.22, 0.36, 0.60), Color(0.30, 0.34, 0.30),
		]
		var body_col: Color = tint if tint != Color(1, 1, 1) else paints[absi(int(hash(kind))) % paints.size()]
		for m in inst.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			var mat := mi.get_active_material(0) as StandardMaterial3D
			if mat == null:
				continue
			var nm := str(mat.resource_name).to_lower()
			var is_body: bool = (nm.contains("paint") and not nm.contains("black")) or nm.contains("clay") or nm.contains("body") or nm.contains("tex_shiny")
			var keep: bool = nm.contains("glass") or nm.contains("window") or nm.contains("light") or nm.contains("tire") or nm.contains("rubber") or nm.contains("alloy") or nm.contains("chrome") or nm.contains("license") or nm.contains("interior") or nm.contains("plastic")
			if is_body and not keep:
				var pm := mat.duplicate() as StandardMaterial3D
				pm.albedo_color = body_col
				pm.metallic = 0.15
				pm.roughness = 0.32
				mi.material_override = pm
			elif mat.metallic > 0.5 and not nm.contains("glass"):
				var mm := mat.duplicate() as StandardMaterial3D
				mm.metallic = 0.35
				mm.roughness = maxf(mm.roughness, 0.45)
				mi.material_override = mm
	# 缩放/落地
	var long_is_z: bool = bb.size.z >= bb.size.x
	var len_val: float = bb.size.z if long_is_z else bb.size.x
	var wide_val: float = bb.size.x if long_is_z else bb.size.z
	var sc_by_width: float = 1.85 / maxf(wide_val, 0.01)
	var sc_by_len: float = minf(target_len, 4.8) / maxf(len_val, 0.01)
	var scale_f: float = minf(sc_by_width, sc_by_len)
	model.scale = Vector3(scale_f, scale_f, scale_f)
	model.rotation_degrees.y = 90.0 if long_is_z else 0.0
	model.position = Vector3(-bb.get_center().x * scale_f, -bb.position.y * scale_f, -bb.get_center().z * scale_f)
	# 关键：把 holder 从场景树上摘下来，交给调用方挂到车辆根节点
	var par := holder.get_parent()
	if par != null:
		par.remove_child(holder)
	return holder

func _collect_wheels(vis: Node3D) -> Array:
	var out: Array = []
	for m in vis.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var n := str(mi.name).to_lower()
		if n.contains("tire") or n.contains("wheel"):
			out.append(mi)
	return out


func _prepare_npc_models() -> void:
	if _npc_prepared:
		return
	_npc_prepared = true
	var dir := DirAccess.open("res://art/models/npc")
	if dir == null:
		print("[npc] 目录不可读")
		return
	var names: Array = []
	for f in dir.get_files():
		if f.begins_with("proto_") and f.ends_with(".tscn"):
			names.append(f)
	names.sort()
	for f in names:
		var ps := load("res://art/models/npc/" + str(f)) as PackedScene
		if ps != null:
			_npc_protos.append(ps)
	print("[npc] 原型加载=", _npc_protos.size())



func _collect_persons(root: Node) -> Array:
	# 人物 = 拥有直接 MeshInstance3D 子节点的那些节点
	var seen := {}
	var out: Array = []
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var par := (m as Node).get_parent()
		if par == null or par == root:
			continue
		if seen.has(par):
			continue
		seen[par] = true
		out.append(par)
	return out


func _node_meshes_aabb(n: Node) -> AABB:
	var bb := AABB()
	var first := true
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var b: AABB = mi.global_transform * mi.get_aabb()
		bb = b if first else bb.merge(b)
		first = false
	return bb


func _load_npc_anim() -> void:
	if not _npc_anim.is_empty():
		return
	for f in ["walk_a", "walk_b", "bike"]:
		var ps := load("res://art/models/npc2/%s.glb" % f) as PackedScene
		if ps != null:
			_npc_anim.append(ps)


func _npc_node(variant: int) -> Node3D:
	_load_npc_anim()
	if not _npc_anim.is_empty():
		# 只有 variant==2 才用自行车，其余行人在 walk_a/walk_b 之间轮换
		var idx: int = 2 if variant == 2 else (variant % 2)
		var ps2: PackedScene = _npc_anim[idx % _npc_anim.size()]
		var n2 := ps2.instantiate() as Node3D
		for a in n2.find_children("*", "AnimationPlayer", true, false):
			var ap := a as AnimationPlayer
			for nm in ap.get_animation_list():
				var anim := ap.get_animation(nm)
				if anim != null:
					anim.loop_mode = Animation.LOOP_LINEAR
				ap.play(nm)
				break
			break
		return n2
	if _npc_protos.is_empty():
		return null
	var proto: PackedScene = _npc_protos[variant % _npc_protos.size()]
	return proto.instantiate() as Node3D



func _block_loop(cx: float, cz: float, r: float) -> Array:
	return [
		Vector3(cx - r, SIDEWALK_H, cz - r), Vector3(cx + r, SIDEWALK_H, cz - r),
		Vector3(cx + r, SIDEWALK_H, cz + r), Vector3(cx - r, SIDEWALK_H, cz + r),
	]


func _spawn_npcs() -> void:
	_prepare_npc_models()
	if _npc_protos.is_empty():
		print("[npc] 无可用模板，跳过")
		return
	# 核心 8 个街区：固定分配
	var plan: Array = [
		[-16.0, -16.0, 4.68, 0, 1.15,],
		[0.0, -16.0, 4.80, 3, 1.20,],
		[16.0, -16.0, 4.68, 5, 1.30,],
		[-16.0, 0.0, 4.80, 2, 1.10,],
		[16.0, 0.0, 4.68, 7, 1.25,],
		[-16.0, 16.0, 4.68, 4, 1.35,],
		[0.0, 16.0, 4.80, 6, 1.18,],
		[16.0, 16.0, 4.68, 8, 1.22,],
	]
	var idx := 0
	for sp in plan:
		_walker(_block_loop(float(sp[0]), float(sp[1]), float(sp[2])), float(sp[4]), int(sp[3]))
		idx += 1
	# 过马路行人
	# 公园内不再安排行人
	idx += 2
	# 外围街区：按 7.2 网格铺开，覆盖全城
	var core := [[-8.0, -8.0], [0.0, -8.0], [8.0, -8.0], [-8.0, 0.0], [0.0, 0.0], [8.0, 0.0], [-8.0, 8.0], [0.0, 8.0], [8.0, 8.0]]
	var outer := 0
	for gx in range(-3, 4):
		for gz in range(-3, 4):
			if outer >= 4:
				break
			var cx := float(gx) * 16.0
			var cz := float(gz) * 16.0
			if absf(cx) > 34.0 or absf(cz) > 30.0:
				continue
			if absf(cx) < 30.0 and absf(cz) < 26.0:
				continue
			# 自然过渡带：城市只到 ±32 / ±26，外面是林地与海岸
			if absf(cx) > 34.0 or absf(cz) > 30.0:
				continue
			# 样板街地块已被 6 栋楼占满：原来绕这个街区转圈的行人会穿进楼里，必须跳过
			if _street_on and Street.is_reserved(cx, cz):
				continue
			# 西侧这一整列（x=-32）都是整块建满的楼（u_house1 + 样板街 6 栋），
			# 绕街区的外圈行人在这里没有落脚点，整列跳过；样板街另起 3 个沿人行道的行人
			if _street_on and absf(cx + 32.0) < 0.5:
				continue
			var too_near := false
			for c in core:
				if Vector2(cx, cz).distance_to(Vector2(float(c[0]), float(c[1]))) < 6.5:
					too_near = true
					break
			if too_near:
				continue
			var v := (absi(gx * 7 + gz * 13)) % 15
			var spd := 1.0 + 0.15 * float(absi(gx + gz) % 4)
			_walker(_block_loop(cx, cz, 3.5), spd, v)
			outer += 1
			idx += 1
	# 样板街：西侧人行道 3 个人。原计划用 MPFB2 做「通勤者 / 店员 / 居民」，
	# 当前环境装不上 MPFB2（无 addon、无离线资产包），先用现有 walk_a / walk_b 占位，
	# 位次与速度各自不同，保证在样板街走起来不像复制粘贴。
	if _street_on:
		_walker([Vector3(Street.WALK_X - 0.35, SIDEWALK_H, -19.0),
			Vector3(Street.WALK_X - 0.35, SIDEWALK_H, 12.0)], 0.92, 0)
		_walker([Vector3(Street.WALK_X, SIDEWALK_H, 30.0),
			Vector3(Street.WALK_X, SIDEWALK_H, -6.0)], 1.05, 1)
		_walker([Vector3(Street.WALK_X + 0.35, SIDEWALK_H, -2.0),
			Vector3(Street.WALK_X + 0.35, SIDEWALK_H, 24.0)], 0.88, 4)
		_street_peds = 3
		print("[street] 样板街行人=", _street_peds, "（MPFB2 未接入，用 walk_a/walk_b 占位）")
	print("[load] 到行人完成 ms=", Time.get_ticks_msec() - _load_t0)
	print("[fill] 填充街区=", _filler_count, " 程序化楼=", _proc_count)
	print("[npc] 已生成行人=", idx, "（核心+过街=", idx - outer, " 外围=", outer, "）")

func _ped_ahead(pos: Vector3, dirv: Vector3) -> bool:
	for w in _walkers:
		var wn: Node3D = w["node"]
		var rel: Vector3 = wn.position - pos
		rel.y = 0.0
		var d := rel.length()
		if d < 0.4 or d > 5.0:
			continue
		if rel.normalized().dot(dirv) > 0.75:
			return true
	return false


func _car_dump() -> void:
	await get_tree().create_timer(8.0).timeout
	var overlaps := 0
	for i in range(_cars.size()):
		for j in range(i + 1, _cars.size()):
			var a: Node3D = _cars[i]["node"]
			var b: Node3D = _cars[j]["node"]
			var d := a.position.distance_to(b.position)
			if d < 3.2:
				overlaps += 1
				print("[cars] 重叠 d=", snappedf(d, 0.01), " A=", a.position, " axis=", _cars[i].get("axis"), " lane=", _cars[i].get("lane"), " B=", b.position, " axisB=", _cars[j].get("axis"), " laneB=", _cars[j].get("lane"))
	print("[cars] 总车=", _cars.size(), " 重叠对=", overlaps)
	get_tree().quit(0)


func _cross_traffic_near(pos: Vector3, axis: String) -> bool:
	# 路口互斥：横轴来车 3.6 m 内时让行，避免十字口穿插
	for c in _cars:
		var oa := str(c.get("axis", ""))
		if oa == axis or oa == "":
			continue
		var op: Vector3 = (c["node"] as Node3D).position
		if absf(op.x - pos.x) < 4.6 and absf(op.z - pos.z) < 4.6:
			return true
	return false


func _resolve_spawn_overlaps() -> void:
	# 出生点若与他车重叠，沿自身行驶轴错开，避免一出生就叠在一起
	for pass_i in range(3):
		var moved := 0
		for i in range(_cars.size()):
			var a: Node3D = _cars[i]["node"]
			for j in range(i + 1, _cars.size()):
				var b: Node3D = _cars[j]["node"]
				if a.position.distance_to(b.position) > 3.4:
					continue
				var axis := str(_cars[j].get("axis", ""))
				var dir := int(_cars[j].get("dir", 1))
				if axis == "z":
					b.position.z += 6.0 * float(dir)
				elif axis == "x":
					b.position.x += 6.0 * float(dir)
				moved += 1
		if moved == 0:
			break
	print("[cars] 出生重叠已错开")


func _city_boundary() -> void:
	# 水（城市外围）
	var water: Material = StandardMaterial3D.new()
	var water_shader := load("res://art/shaders/water.gdshader") as Shader
	if water_shader != null:
		water = ShaderMaterial.new()
		(water as ShaderMaterial).shader = water_shader
	else:
		var wm := StandardMaterial3D.new()
		wm.albedo_color = Color(0.32, 0.48, 0.62)
		wm.roughness = 0.15
		water = wm
	for side in [-1.0, 1.0]:
		_box(Vector3(900, 0.08, 260), Vector3(0, 0.02, side * 190.0), water, null)
		_box(Vector3(260, 0.08, 900), Vector3(side * 190.0, 0.02, 0), water, null)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(Vector3(260, 0.08, 260), Vector3(sx * 190.0, 0.02, sz * 190.0), water, null)
	# 沙岸
	var sand := StandardMaterial3D.new()
	sand.albedo_color = Color(0.78, 0.72, 0.55)
	sand.roughness = 0.95
	for side in [-1.0, 1.0]:
		_box(Vector3(150, 0.10, 4.5), Vector3(0, 0.05, side * 62.0), sand, null)
		_box(Vector3(4.5, 0.10, 150), Vector3(side * 62.0, 0.05, 0), sand, null)
	# 树林带（边界）
	# 城郊草地
	var grass := StandardMaterial3D.new()
	grass.albedo_texture = load("res://art/textures/grass.png") as Texture2D if ResourceLoader.exists("res://art/textures/grass.png") else null
	grass.albedo_color = Color(0.42, 0.55, 0.34)
	grass.uv1_scale = Vector3(8, 8, 1)
	grass.roughness = 0.95
	for side in [-1.0, 1.0]:
		_box(Vector3(144, 0.10, 3.5), Vector3(0, 0.03, side * 55.0), grass, null)
		_box(Vector3(3.5, 0.10, 144), Vector3(side * 57.0, 0.03, 0), grass, null)
	_coast_road()
	_parking_bays()
	# 树林带（城郊）
	for gx in range(-9, 10):
		for gz in range(-8, 9):
			var tx := float(gx) * 4.4
			var tz := float(gz) * 4.4
			var outside := (absf(tx) > 29.0 and absf(tx) < 35.0) or (absf(tz) > 23.0 and absf(tz) < 29.0)
			if not outside:
				continue
			# 环路/停车带不长树
			if (absf(tx) > 30.0 and absf(tx) < 33.2) or (absf(tz) > 30.0 and absf(tz) < 33.2):
				continue
			if absf(tx) > 38.0 or absf(tz) > 38.0:
				continue
			if absi(gx * 5 + gz * 3) % 2 == 0:
				_tree(Vector3(tx, SIDEWALK_H, tz))
	for gx in range(-8, 9):
		for gz in [-8, 8]:
			var px := float(gx) * 5.4
			var pz := float(gz) * 5.4
			if absf(px) > 40.0 or absf(pz) > 40.0:
				continue
			if absi(gx * 7 + gz * 3) % 3 == 0:
				_tree(Vector3(px, SIDEWALK_H, pz))
	# 吊桥（北侧跨度）
	# 跨海桥：从北岸环路引出，桥墩落在水里（不再悬空）
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.62, 0.24, 0.24)
	steel.roughness = 0.5
	var deck_mat := _mat("concrete", 2.0)
	var road_mat2 := _mat("road", 6.0)
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.92, 0.92, 0.9)
	white.roughness = 0.7
	_box(Vector3(8.0, 0.10, 14.0), Vector3(0, 0.05, -43.0), road_mat2, null)
	# 桥头门房（衔接建筑）
	for gx in [-5.6, 5.6]:
		_box(Vector3(3.6, 3.6, 4.2), Vector3(gx, 1.9, -43.0), _mat("facade_stone", 1.0), null)
		_box(Vector3(4.0, 0.25, 4.6), Vector3(gx, 3.85, -43.0), _mat("roof", 2.0), null)
		_box(Vector3(1.2, 1.8, 0.16), Vector3(gx, 1.0, -40.9), _mat("glass", 1.0), null)
	_box(Vector3(7.0, 0.18, 3.0), Vector3(0, 0.12, -45.0), deck_mat, null)
	_box(Vector3(6.2, 0.04, 3.0), Vector3(0, 0.23, -45.0), road_mat2, null)
	var z0 := -46.0
	_box(Vector3(7.0, 0.30, 20.0), Vector3(0, 0.35, z0 - 10.0), deck_mat, null)
	_box(Vector3(6.2, 0.04, 19.6), Vector3(0, 0.52, z0 - 10.0), road_mat2, null)
	for k in range(8):
		_box(Vector3(0.16, 0.02, 1.1), Vector3(0, 0.51, z0 - 1.2 - float(k) * 2.4), white, null)
	for side in [-3.4, 3.4]:
		_box(Vector3(0.12, 0.55, 20.0), Vector3(side, 0.75, z0 - 10.0), steel, null)
	for pz in [z0 - 4.0, z0 - 10.0, z0 - 16.0]:
		for px in [-3.0, 3.0]:
			_cyl(0.42, 2.2, Vector3(px, -0.4, pz), deck_mat)
		_box(Vector3(7.4, 0.35, 1.0), Vector3(0, 0.35, pz), deck_mat, null)
	for tz in [z0 - 5.0, z0 - 15.0]:
		for tx in [-3.6, 3.6]:
			_box(Vector3(0.7, 9.0, 0.7), Vector3(tx, 4.7, tz), steel, null)
		_box(Vector3(8.2, 0.45, 0.7), Vector3(0, 9.1, tz), steel, null)
	for side in [-3.5, 3.5]:
		for seg in range(8):
			var zz := z0 - 0.6 - float(seg) * 2.6
			var sag := 0.55 * sin(PI * float(seg) / 7.0)
			_box(Vector3(0.10, 0.10, 2.7), Vector3(side, 8.9 - sag, zz - 1.3), steel, null)
			_box(Vector3(0.07, 1.0, 0.07), Vector3(side, 8.4 - sag * 0.5, zz), steel, null)
	_box(Vector3(11.0, 0.2, 8.0), Vector3(0, 0.12, z0 - 22.0), _mat("sidewalk_light", 2.0), null)




func _building_pool() -> void:
	if _bld_pool_ready:
		return
	_bld_pool_ready = true
	var dir := DirAccess.open("res://art/models/city/pool")
	if dir == null:
		return
	var names: Array = []
	for f in dir.get_files():
		if f.ends_with(".glb"):
			names.append(f)
	names.sort()
	for f in names:
		var ps := load("res://art/models/city/pool/" + str(f)) as PackedScene
		if ps != null:
			_bld_pool.append(ps)
	print("[bld] 建筑模型池=", _bld_pool.size())


func _pool_building(cx: float, cz: float, seed: int) -> bool:
	_building_pool()
	if _bld_pool.is_empty():
		return false
	var ps: PackedScene = _bld_pool[seed % _bld_pool.size()]
	var inst := ps.instantiate() as Node3D
	add_child(inst)
	_fit_building.call_deferred(inst, cx, cz, seed)
	return true


func _fit_building(inst: Node3D, cx: float, cz: float, seed: int) -> void:
	if not is_instance_valid(inst):
		return
	await get_tree().process_frame
	var bb := AABB()
	var first := true
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var b: AABB = mi.global_transform * mi.get_aabb()
		bb = b if first else bb.merge(b)
		first = false
	if first:
		inst.queue_free()
		return
	# 过滤扁平体块（像黄土块），改用程序化楼
	if bb.size.y < 0.8 * maxf(bb.size.x, bb.size.z):
		inst.queue_free()
		_filler_procedural(cx, cz, seed)
		return
	# 目标：占地不超过 3.4m，高度 1.6~3.2m
	var footprint := maxf(bb.size.x, bb.size.z)
	var sc_foot := 3.3 / maxf(footprint, 0.01)
	var target_h := 1.7 + float(seed % 4) * 0.45
	var sc_h := target_h / maxf(bb.size.y, 0.01)
	var sc: float = minf(sc_foot, sc_h)
	inst.scale = Vector3(sc, sc, sc)
	inst.rotation_degrees.y = float(seed % 4) * 90.0
	await get_tree().process_frame
	var bb2 := AABB()
	var second := true
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var b: AABB = mi.global_transform * mi.get_aabb()
		bb2 = b if second else bb2.merge(b)
		second = false
	var c := bb2.get_center()
	inst.position += Vector3(cx - c.x, SIDEWALK_H - bb2.position.y, cz - c.z)
	# 源模型多为白墙：按高度/种子给一版配色
	var palette := [
		Color(0.78, 0.74, 0.70), Color(0.72, 0.40, 0.36), Color(0.60, 0.64, 0.70),
		Color(0.40, 0.53, 0.66), Color(0.52, 0.58, 0.52), Color(0.68, 0.50, 0.62),
		Color(0.84, 0.82, 0.78), Color(0.56, 0.50, 0.48),
	]
	var body: Color = palette[seed % palette.size()]
	var roof_col := Color(0.24, 0.25, 0.27)
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var mat := StandardMaterial3D.new()
		mat.albedo_color = body
		mat.roughness = 0.82
		mi.material_override = mat
	# 顶部压深一点，视觉上像屋顶
	var top := MeshInstance3D.new()
	var tb := BoxMesh.new()
	tb.size = Vector3(bb2.size.x * 0.96, 0.08, bb2.size.z * 0.96)
	top.mesh = tb
	var tm := StandardMaterial3D.new()
	tm.albedo_color = roof_col
	tm.roughness = 0.9
	top.material_override = tm
	top.position = Vector3(cx, SIDEWALK_H + bb2.size.y + 0.03, cz)
	add_child(top)


func _coast_road() -> void:
	# 沿海环路（贴着沙岸内侧）
	var road_mat := _mat("road", 6.0)
	for side in [-1.0, 1.0]:
		_box(Vector3(140, 0.02, 6.0), Vector3(0, 0.04, side * 58.0), road_mat, null)
		_box(Vector3(6.0, 0.02, 140), Vector3(side * 58.0, 0.04, 0), road_mat, null)
	# 礁石（沿岸散落）
	var rock_mat := StandardMaterial3D.new()
	rock_mat.albedo_color = Color(0.46, 0.46, 0.44)
	rock_mat.roughness = 0.95
	for k in range(26):
		var ang := float(k) * 0.2416
		var rad := 33.0 + float(absi(k * 13) % 4) * 0.8
		var px := cos(ang) * rad
		var pz := sin(ang) * rad * 0.82
		var sc := 0.35 + float(absi(k * 7) % 5) * 0.12
		var rock := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = sc
		sm.height = sc * 1.1
		rock.mesh = sm
		rock.material_override = rock_mat
		rock.position = Vector3(px, 0.10 + sc * 0.35, pz)
		rock.rotation_degrees = Vector3(float(absi(k * 17) % 40), float(absi(k * 29) % 360), 0)
		add_child(rock)
	# 沙滩灌木
	for k in range(14):
		var ang2 := float(k) * 0.4488
		var px2 := cos(ang2) * 30.2
		var pz2 := sin(ang2) * 26.2
		_bush(Vector3(px2, SIDEWALK_H, pz2), 0.55 + float(absi(k * 11) % 3) * 0.12)


func _build_tower(cx: float, cz: float, w: float, d: float, h: float) -> void:
	# 基座
	_box(Vector3(w * 1.02, 1.1, d * 1.02), Vector3(cx, SIDEWALK_H + 0.55, cz), _mat("stone", 1.0), null)
	# 主塔身
	var shaft_h := h * 1.1
	_box(Vector3(w * 0.78, shaft_h, d * 0.78), Vector3(cx, SIDEWALK_H + 1.1 + shaft_h * 0.5, cz), _mat("facade_glass", 1.0), null)
	# 竖向窗格条
	for i in range(4):
		var ox := -w * 0.3 + float(i) * (w * 0.2)
		_box(Vector3(0.12, shaft_h * 0.92, 0.12), Vector3(cx + ox, SIDEWALK_H + 1.1 + shaft_h * 0.5, cz + d * 0.4), _mat("concrete", 1.0), null)
	# 收分塔冠
	var crown_y := SIDEWALK_H + 1.1 + shaft_h
	for k in range(3):
		var cw := w * (0.62 - 0.12 * float(k))
		var cd := d * (0.62 - 0.12 * float(k))
		var ch := 0.5
		_box(Vector3(cw, ch, cd), Vector3(cx, crown_y + 0.25 + float(k) * 0.55, cz), _mat("facade_stone", 1.0), null)
	# 尖顶 + 天线
	var cone := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = w * 0.26
	cm.height = 1.1
	cone.mesh = cm
	cone.material_override = _mat("roof", 1.0)
	cone.position = Vector3(cx, crown_y + 1.9, cz)
	add_child(cone)
	_cyl(0.05, 1.6, Vector3(cx, crown_y + 3.2, cz), _mat("roof", 1.0))
	_sphere(0.09, Vector3(cx, crown_y + 4.0, cz), _mat("glass", 1.0))


func _parking_bays() -> void:
	var line := StandardMaterial3D.new()
	line.albedo_color = Color(0.92, 0.92, 0.88)
	line.roughness = 0.8
	# 每个车位：2.4 x 4.6 的两条白线，中间停一辆车
	var spots: Array = [
		[Vector3(58.0, 0.05, -18.0), 90.0], [Vector3(58.0, 0.05, 18.0), 90.0],
		[Vector3(-58.0, 0.05, -13.0), 90.0], [Vector3(-18.0, 0.05, -58.0), 0.0],
	]

	var colors := [
		Color(0.80, 0.30, 0.28), Color(0.30, 0.45, 0.66), Color(0.86, 0.86, 0.84),
		Color(0.34, 0.55, 0.42), Color(0.75, 0.66, 0.35), Color(0.42, 0.40, 0.46),
		Color(0.62, 0.36, 0.56), Color(0.28, 0.30, 0.34),
	]
	var i := 0
	for sp in spots:
		var pos: Vector3 = sp[0]
		var rot := float(sp[1])
		# 车位线（两条长边）
		var along := Vector3(0, 0, 1) if absf(rot) > 45.0 else Vector3(1, 0, 0)
		var side := Vector3(1, 0, 0) if absf(rot) > 45.0 else Vector3(0, 0, 1)
		for s in [-1.0, 1.0]:
			var line_pos := pos + side * (1.2 * float(s))
			_box(Vector3(0.1, 0.02, 4.4) if absf(rot) > 45.0 else Vector3(4.4, 0.02, 0.1),
				line_pos, line, null)
		# 车位里的车
		_car(pos + Vector3(0, 0, 0), colors[i % colors.size()], rot)
		i += 1


func _bakery_building(x: float, z: float, target_h: float) -> void:
	if not _bakery_ready:
		_bakery_ready = true
		_bakery_scene = load("res://art/models/city/bakery_clean.glb") as PackedScene
	if _bakery_scene == null:
		return
	var inst := _bakery_scene.instantiate() as Node3D
	inst.rotation_degrees.y = float(absi(int(x * 17.0 + z * 11.0)) % 360)
	add_child(inst)
	_fit_special.call_deferred(inst, x, z, target_h)


func _fit_special(inst: Node3D, x: float, z: float, target_h: float) -> void:
	if not is_instance_valid(inst):
		return
	inst.position = Vector3.ZERO
	await get_tree().process_frame
	# 隐藏模型自带的扁平台/地面
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		var b: AABB = mi.global_transform * mi.get_aabb()
		var flat_ratio: float = b.size.y / maxf(maxf(b.size.x, b.size.z), 0.01)
		if flat_ratio < 0.12:
			mi.visible = false
	await get_tree().process_frame
	var bb := AABB()
	var first := true
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if not mi.visible:
			continue
		var b: AABB = mi.global_transform * mi.get_aabb()
		bb = b if first else bb.merge(b)
		first = false
	if first or bb.size.y < 0.001:
		inst.queue_free()
		return
	# 占地填满街区（<=9.6m），高度不超过目标
	# 水平按 9.2m 占地缩放；竖直不足时单独拉伸，保证"看起来和程序化楼一样高"
	# 等比缩放：占地 <=9.2m、高度 <=12m，避免贴图被拉伸
	var sc: float = minf(9.2 / maxf(maxf(bb.size.x, bb.size.z), 0.01), 12.0 / maxf(bb.size.y, 0.01))
	inst.scale = Vector3(sc, sc, sc)
	await get_tree().process_frame
	var bb2 := AABB()
	var second := true
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if not mi.visible:
			continue
		var b: AABB = mi.global_transform * mi.get_aabb()
		bb2 = b if second else bb2.merge(b)
		second = false
	if second:
		return
	var c := bb2.get_center()
	# 绝对定位：底部贴地、中心对齐街区
	inst.position = Vector3(x - c.x, SIDEWALK_H - bb2.position.y, z - c.z)
	# 贴图过滤：各向异性 + 三线性，斜视角更清晰（不改素材）
	for m2 in inst.find_children("*", "MeshInstance3D", true, false):
		var mi2 := m2 as MeshInstance3D
		var base_mat := mi2.get_active_material(0) as StandardMaterial3D
		if base_mat == null or base_mat.albedo_texture == null:
			continue
		if mi2.material_override != null:
			continue
		var mat2 := base_mat.duplicate() as StandardMaterial3D
		mat2.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mat2.anisotropy = 16
		mi2.material_override = mat2
	_pending_fits = maxi(0, _pending_fits - 1)
	print("[fit] ", inst.name, " 尺寸=", bb2.size, " 高=", snappedf(bb2.size.y, 0.01), " 底=", snappedf(bb2.position.y, 0.01), " at=", Vector2(x, z))

func _car_merged_mesh(kind: String) -> ArrayMesh:
	var key := str(CAR_FILES.get(kind, CAR_FILES["sedan"]))
	if _car_mesh_cache.has(key):
		return _car_mesh_cache[key] as ArrayMesh
	# 优先读离线预烘的合并网格（秒级载入的关键）
	var merged_path := key.get_basename() + "_merged.res"
	if ResourceLoader.exists(merged_path):
		var baked := load(merged_path) as ArrayMesh
		if baked != null:
			_car_mesh_cache[key] = baked
			return baked
	var ps := load(key) as PackedScene
	if ps == null:
		return null
	var model := ps.instantiate() as Node3D
	add_child(model)
	var out := ArrayMesh.new()
	var mats: Array = []
	var body_col: Color = CAR_PAINT.get(kind, Color(0.72, 0.74, 0.78))
	for m in model.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var mesh := mi.mesh
		if mesh == null:
			continue
		var xf := mi.global_transform
		for s in range(mesh.get_surface_count()):
			var arrays := mesh.surface_get_arrays(s)
			if arrays.is_empty():
				continue
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			for i in range(verts.size()):
				verts[i] = xf * verts[i]
			for i in range(norms.size()):
				norms[i] = (xf.basis * norms[i]).normalized()
			arrays[Mesh.ARRAY_VERTEX] = verts
			arrays[Mesh.ARRAY_NORMAL] = norms
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			var mat := mesh.surface_get_material(s) as StandardMaterial3D
			var use: StandardMaterial3D = null
			if mat != null:
				use = mat.duplicate() as StandardMaterial3D
				var nm := str(mat.resource_name).to_lower()
				var is_body: bool = (nm.contains("paint") and not nm.contains("black")) or nm.contains("clay") or nm.contains("body")
				var keep: bool = nm.contains("glass") or nm.contains("window") or nm.contains("light") or nm.contains("tire") or nm.contains("rubber") or nm.contains("alloy") or nm.contains("chrome") or nm.contains("license") or nm.contains("interior") or nm.contains("plastic")
				if is_body and not keep:
					use.albedo_color = body_col
					use.metallic = 0.15
					use.roughness = 0.32
				elif use.metallic > 0.5 and not nm.contains("glass"):
					use.metallic = 0.35
					use.roughness = maxf(use.roughness, 0.45)
			out.surface_set_material(out.get_surface_count() - 1, use)
			mats.append(use)
	model.queue_free()
	_car_mesh_cache[key] = out
	return out


func _car_body_node(kind: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = _car_merged_mesh(kind)
	node.name = "CarBody"
	return node


func dirv0(c: Dictionary) -> Vector3:
	if str(c.get("axis", "")) == "z":
		return Vector3(0, 0, float(c["dir"]))
	return Vector3(float(c["dir"]), 0, 0)


func _probe_cars() -> void:
	await get_tree().create_timer(2.0).timeout
	var a: Array = []
	for c in _cars:
		a.append((c["node"] as Node3D).position)
	await get_tree().create_timer(5.0).timeout
	var i := 0
	for c in _cars:
		var p0: Vector3 = a[i]
		var p1: Vector3 = (c["node"] as Node3D).position
		print("[probe] car", i, " axis=", c.get("axis", ""), " from=", p0, " to=", p1, " 位移=", snappedf(p0.distance_to(p1), 0.01))
		i += 1


func _dump_npcs() -> void:
	await get_tree().create_timer(3.0).timeout
	var i := 0
	for w in _walkers:
		var n: Node3D = w["node"]
		print("[npcdump] ", i, " pos=", n.position, " visible=", n.visible, " scale=", n.scale)
		i += 1


func _normalize_walkers() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	for w in _walkers:
		var n: Node3D = w["node"]
		if not is_instance_valid(n):
			continue
		var bb := AABB()
		var first := true
		for m in n.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			if mi.mesh == null:
				continue
			var b: AABB = mi.global_transform * mi.get_aabb()
			bb = b if first else bb.merge(b)
			first = false
		if first or bb.size.y < 0.05:
			continue
		var k: float = 1.72 / bb.size.y
		n.scale *= k


func _police_station(x: float, z: float) -> void:
	if not _police_ready:
		_police_ready = true
		_police_scene = load("res://art/models/city/police.glb") as PackedScene
	if _police_scene == null:
		return
	var inst := _police_scene.instantiate() as Node3D
	inst.rotation_degrees.y = float(absi(int(x * 7.0 + z * 3.0)) % 360)
	add_child(inst)
	_fit_special.call_deferred(inst, x, z, 11.0)


func _clamp_car_road(n: Node3D) -> void:
	# 车必须在某条道路中心线 ±3m 内；不在就吸到最近的道路
	var p := n.position
	# 桥面（北侧 z<-50、|x|<6）不参与吸附，否则会被拽离桥
	if p.z < -50.0 and absf(p.x) < 6.0:
		return
	var best_dx := 999.0
	var best_x := p.x
	for rx in ROAD_LINES:
		if absf(absf(float(rx)) - 8.0) < 0.01:
			continue
		for off in [-1.5, 1.5]:
			var d: float = absf(p.x - (float(rx) + float(off)))
			if d < best_dx:
				best_dx = d
				best_x = float(rx) + float(off)
	var best_dz := 999.0
	var best_z := p.z
	for rz in ROAD_LINES:
		if absf(absf(float(rz)) - 8.0) < 0.01:
			continue
		for off2 in [-1.5, 1.5]:
			var d2: float = absf(p.z - (float(rz) + float(off2)))
			if d2 < best_dz:
				best_dz = d2
				best_z = float(rz) + float(off2)
	if best_dx <= 3.0 or best_dz <= 3.0:
		return
	# 两个方向都不在路上：吸到更近的那条路
	if best_dx <= best_dz:
		n.position.x = best_x
	else:
		n.position.z = best_z


# ── 样板街：出租屋旁一段街（6 栋 Blender 立面）──────────────
# 模型在 tools/blender/gen_street_facades.py 里生成：
#   朝向统一（正面 +Z，即 glTF 的朝向约定）、原点统一（地面 + 占地中心）、
#   UV 统一（1 单位 = 2m）；所以这里不缩放，只按「墙面贴到 FRONT_X、底面落到人行道」摆位。
const STREET_MAT_MAP := {
	"wall_brick": ["brick", 0.92],
	"wall_plaster": ["stone", 0.92],
	"wall_stone": ["stone", 0.92],
	"wall_concrete": ["concrete", 0.90],
	"trim": ["stone", 0.72],
	"roof": ["roof", 0.92],
	"glass": ["glass", 0.30],
	"shop_glass": ["glass", 0.26],
}
var _cam_override := false
var _street_on := true
var _street_built := 0
var _street_colliders := 0
var _street_peds := 0


func _build_sample_street() -> void:
	for spec in Street.BUILDINGS:
		if _place_street_building(spec) != null:
			_street_built += 1
	print("[street] 样板街建筑=", _street_built, " 碰撞体=", _street_colliders)


func _place_street_building(spec: Dictionary) -> Node3D:
	var path := str(Street.MODEL_DIR) + str(spec["model"]) + ".glb"
	if not ResourceLoader.exists(path):
		print("[street] 缺少模型 ", path)
		return null
	var ps := load(path) as PackedScene
	if ps == null:
		return null
	var inst := ps.instantiate() as Node3D
	inst.name = "street_" + str(spec["id"])
	inst.rotation_degrees.y = Street.FACE_YAW
	add_child(inst)
	var local := _node_local_aabb(inst)
	if local.size.y < 0.5:
		print("[street] 模型尺寸异常 ", path, " size=", local.size)
		inst.queue_free()
		return null
	# 旋转后的世界轴包围盒：用来定高度、宽度和碰撞盒
	var rot := _aabb_rotated(local, inst.transform.basis)
	var depth := float(spec.get("depth", rot.size.x))
	# x 用「墙面」对齐（不能用包围盒最外点：雨棚/檐口会外挑，会把楼整体推后）
	inst.position = Vector3(
		Street.FRONT_X - depth * 0.5,
		Street.BASE_Y - rot.position.y,
		float(spec["z"]) - rot.get_center().z
	)
	_apply_street_materials(inst)
	# 碰撞只包实体墙身：x 用 depth，z 用真实宽度，雨棚底下仍然能走人
	_add_street_collider(
		"street_" + str(spec["id"]) + "_col",
		Vector3(Street.FRONT_X - depth * 0.5,
			Street.BASE_Y + rot.size.y * 0.5,
			float(spec["z"])),
		Vector3(depth, rot.size.y, rot.size.z)
	)
	print("[street] %-9s %-17s 宽=%.2f 高=%.2f 进深=%.2f z=%.1f" % [
		str(spec["id"]), str(spec["model"]), rot.size.z, rot.size.y, depth, float(spec["z"])])
	return inst


func _node_local_aabb(root: Node3D) -> AABB:
	# 不依赖场景树（不 await），用逐级局部变换累乘，_ready 里同步完成
	var bb := AABB()
	var first := true
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null or not mi.visible:
			continue
		var b: AABB = _rel_transform(mi, root) * mi.get_aabb()
		bb = b if first else bb.merge(b)
		first = false
	return bb


func _rel_transform(node: Node, root: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = node
	var guard := 0
	while n != null and n != root and guard < 128:
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
		guard += 1
	return t


func _aabb_rotated(bb: AABB, basis: Basis) -> AABB:
	var out := AABB()
	var first := true
	for i in range(8):
		var c := bb.position + Vector3(
			bb.size.x if (i & 1) != 0 else 0.0,
			bb.size.y if (i & 2) != 0 else 0.0,
			bb.size.z if (i & 4) != 0 else 0.0)
		var p := basis * c
		if first:
			out = AABB(p, Vector3.ZERO)
			first = false
		else:
			out = out.expand(p)
	return out


func _apply_street_materials(root: Node3D) -> void:
	# GLB 只带语义材质名，贴图沿用 art/textures 里已有的那套，保证和旧城同色系
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in range(mi.mesh.get_surface_count()):
			var mat := mi.mesh.surface_get_material(s) as StandardMaterial3D
			if mat == null:
				continue
			var nm := str(mat.resource_name).to_lower()
			if nm == "":
				continue
			for key in STREET_MAT_MAP.keys():
				if nm.contains(key):
					var spec: Array = STREET_MAT_MAP[key]
					mi.set_surface_override_material(s, _mat(str(spec[0]), 1.0, float(spec[1])))
					break


func _add_street_collider(nm: String, center: Vector3, size: Vector3) -> void:
	# 独立于旋转过的楼体，用世界轴盒，避免子节点再被旋转一次
	var body := StaticBody3D.new()
	body.name = nm
	body.position = center
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
	_street_colliders += 1


func _apply_shot_view(name: String) -> void:
	var s: Dictionary = Street.SHOTS.get(name, {})
	if s.is_empty():
		print("[view] 未知机位 ", name, " 可选=", Street.SHOTS.keys())
		return
	_cam.position = s["pos"]
	_cam.fov = float(s["fov"])
	_cam.look_at(s["look"], Vector3.UP)
	_cam.make_current()
	_cam_override = true
	print("[view] ", name, " pos=", _cam.position, " look=", s["look"])


func _apply_cam_string(spec: String) -> void:
	var v := spec.split(",")
	if v.size() != 6:
		print("[view] TIANSHU_CAM 需要 6 个数字 x,y,z,tx,ty,tz")
		return
	_cam.position = Vector3(float(v[0]), float(v[1]), float(v[2]))
	_cam.look_at(Vector3(float(v[3]), float(v[4]), float(v[5])), Vector3.UP)
	_cam.make_current()
	_cam_override = true
	print("[view] TIANSHU_CAM pos=", _cam.position)


func _place_unique_buildings() -> void:
	for mn in UNIQUE_SITES.keys():
		var site: Array = UNIQUE_SITES[mn]
		var x: float = float(site[0])
		var z: float = float(site[1])
		# 样板街占用的地块交给 StreetLayout，避免同一位置叠两栋楼
		if _street_on and Street.is_reserved(x, z):
			print("[unique] 让位样板街 ", mn, " @ ", Vector2(x, z))
			continue
		var path := "res://art/models/city/" + str(mn)
		var ps := load(path) as PackedScene
		if ps == null:
			print("[unique] 加载失败 ", mn)
			continue
		var inst := ps.instantiate() as Node3D
		# 统一正放，不旋转（避免出现歪斜观感）
		inst.rotation_degrees.y = 0.0
		add_child(inst)
		_pending_fits += 1
		_fit_special.call_deferred(inst, x, z, 14.0)
		print("[unique] ", mn, " -> ", Vector2(x, z))


var _bike_peds := 0


func _spawn_bikes() -> void:
	# 两辆自行车沿主路骑行
	# 慢行区四条路：x=±8 纵向、z=±8 横向，各一辆自行车
	_walker([Vector3(6.5, SIDEWALK_H, -30.0), Vector3(6.5, SIDEWALK_H, 30.0),
		Vector3(9.5, SIDEWALK_H, 30.0), Vector3(9.5, SIDEWALK_H, -30.0)], 0.6, 2)
	_walker([Vector3(-30.0, SIDEWALK_H, 6.5), Vector3(30.0, SIDEWALK_H, 6.5),
		Vector3(30.0, SIDEWALK_H, 9.5), Vector3(-30.0, SIDEWALK_H, 9.5)], 0.6, 2)
	_bike_peds = 2
	print("[npc] 自行车=", _bike_peds)


var _loading_layer: CanvasLayer = null
var _hide_cover_next_frame := false
var _pending_fits := 0
var _cover_deadline := 0


func _show_loading_cover() -> void:
	_loading_layer = CanvasLayer.new()
	_loading_layer.layer = 200
	add_child(_loading_layer)
	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.09, 0.13)
	bg.anchor_right = 1.0
	bg.anchor_bottom = 1.0
	_loading_layer.add_child(bg)
	var lab := Label.new()
	lab.text = "载入滨河街区…"
	lab.add_theme_font_size_override("font_size", 34)
	lab.add_theme_color_override("font_color", Color(0.95, 0.92, 0.82))
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lab.anchor_right = 1.0
	lab.anchor_bottom = 1.0
	_loading_layer.add_child(lab)


func _hide_loading_cover() -> void:
	if _loading_layer != null and is_instance_valid(_loading_layer):
		_loading_layer.queue_free()
	_loading_layer = null
