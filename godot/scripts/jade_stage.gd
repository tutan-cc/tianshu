class_name JadeStage
extends Node3D
## 赌石 3D 台面：环境光/桌子/背景板/相机/锯片/火花/浮尘

const BG_TEX := "res://art/bg/minigames/jade_bg_3d.png"
const WOOD := "res://art/textures/jade/wood_table.png"
const WOOD_N := "res://art/textures/jade/wood_table_n.png"

var camera: Camera3D

var _rig: Node3D
var _cam_x := 0.0
var _cam_y := 0.50
var _cam_z := 1.14
var _zoom_z := 1.14
var _focus_tween: Tween
var _mouse := Vector2.ZERO
var _shake := 0.0
var _saw: Node3D
var _saw_blade: MeshInstance3D
var _sparks: CPUParticles3D
var _dust: CPUParticles3D
var _key: SpotLight3D
var _dot: Texture2D


func _ready() -> void:
	_build_env()
	_build_table()
	_build_lights()
	_build_camera()
	_build_saw()
	_build_dust()


func _process(delta: float) -> void:
	if camera == null:
		return
	_mouse = _mouse.lerp(get_viewport().get_mouse_position(), clampf(delta * 6.0, 0.0, 1.0))
	var vp := get_viewport().get_visible_rect().size
	var m := Vector2(0.5, 0.5)
	if vp.x > 1.0 and vp.y > 1.0:
		m = (_mouse / vp).clamp(Vector2.ZERO, Vector2.ONE)
	var px := (m.x - 0.5) * 0.045
	var py := (m.y - 0.5) * -0.03
	camera.position = Vector3(_cam_x + px, _cam_y + py, _cam_z)
	var yaw := (m.x - 0.5) * -2.2
	var pitch := -23.0 + (m.y - 0.5) * 1.8
	if _shake > 0.001:
		var s := _shake
		camera.position += Vector3(randf_range(-s, s), randf_range(-s, s), 0.0) * 0.5
		_shake = maxf(0.0, _shake - delta * 2.2)
	camera.rotation_degrees = Vector3(pitch, yaw, 0.0)
	_cam_z = lerpf(_cam_z, _zoom_z, clampf(delta * 3.4, 0.0, 1.0))


func _build_env() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.016, 0.013, 0.011)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.33, 0.26)
	env.ambient_light_energy = 0.15
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.tonemap_white = 6.0
	env.ssao_enabled = true
	env.ssao_radius = 0.5
	env.ssao_intensity = 2.0
	env.ssao_power = 1.4
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.12
	env.glow_hdr_threshold = 0.85
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.fog_enabled = true
	env.fog_light_color = Color(0.10, 0.073, 0.052)
	env.fog_density = 0.035
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.06
	we.environment = env
	add_child(we)


func _build_table() -> void:
	var top := BoxMesh.new()
	top.size = Vector3(2.0, 0.08, 1.15)
	var mi := MeshInstance3D.new()
	mi.name = "Table"
	mi.mesh = top
	mi.position = Vector3(0.0, -0.04, -0.1)
	var m := StandardMaterial3D.new()
	var t: Texture2D = load(WOOD) if ResourceLoader.exists(WOOD) else null
	if t != null:
		m.albedo_texture = t
	var n: Texture2D = load(WOOD_N) if ResourceLoader.exists(WOOD_N) else null
	if n != null:
		m.normal_enabled = true
		m.normal_texture = n
		m.normal_scale = 0.65
	m.uv1_scale = Vector3(7.0, 5.0, 1.0)
	m.albedo_color = Color(0.58, 0.53, 0.48)
	m.roughness = 0.74
	m.metallic = 0.0
	m.metallic_specular = 0.30
	mi.material_override = m
	add_child(mi)

	# 桌沿挡板，让台面有厚度
	var apron := BoxMesh.new()
	apron.size = Vector3(2.02, 0.14, 1.17)
	var mi2 := MeshInstance3D.new()
	mi2.mesh = apron
	mi2.position = Vector3(0.0, -0.15, -0.1)
	var m2 := StandardMaterial3D.new()
	m2.albedo_color = Color(0.04, 0.028, 0.022)
	m2.roughness = 0.82
	mi2.material_override = m2
	add_child(mi2)

	# 背景：店里那面墙（已裁掉原图里的平面石头，避免和 3D 冲突）
	var plane := PlaneMesh.new()
	plane.size = Vector2(5.4, 3.4)
	var bg := MeshInstance3D.new()
	bg.name = "Backdrop"
	bg.mesh = plane
	bg.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	bg.position = Vector3(0.0, 0.72, -2.7)
	var bm := StandardMaterial3D.new()
	if ResourceLoader.exists(BG_TEX):
		bm.albedo_texture = load(BG_TEX)
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.albedo_color = Color(1.0, 1.0, 1.02)
	bm.roughness = 1.0
	bm.metallic_specular = 0.0
	bm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	bg.material_override = bm
	bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bg)

	# 墙脚的一点点暖光，别让背景死黑
	var wall := OmniLight3D.new()
	wall.position = Vector3(0.0, 0.55, -1.5)
	wall.light_color = Color(1.0, 0.70, 0.42)
	wall.light_energy = 0.6
	wall.omni_range = 1.8
	wall.omni_attenuation = 1.6
	wall.shadow_enabled = false
	add_child(wall)

	# 台面上散落的碎料，填前景
	var rng := RandomNumberGenerator.new()
	rng.seed = 20240611
	var chip_mat := StandardMaterial3D.new()
	var bt2: Texture2D = load("res://art/models/jade/beryl_albedo.png") if ResourceLoader.exists("res://art/models/jade/beryl_albedo.png") else null
	if bt2 != null:
		chip_mat.albedo_texture = bt2
	chip_mat.albedo_color = Color(0.40, 0.38, 0.33)
	chip_mat.roughness = 0.8
	chip_mat.metallic_specular = 0.25
	for i in range(9):
		var s := SphereMesh.new()
		var r := rng.randf_range(0.012, 0.032)
		s.radius = r
		s.height = r * 1.5
		s.radial_segments = 8
		s.rings = 4
		var chip := MeshInstance3D.new()
		chip.mesh = s
		var x := rng.randf_range(-0.85, 0.85)
		var z := rng.randf_range(0.16, 0.5)
		if absf(x) < 0.2:
			z = rng.randf_range(0.3, 0.55)
		chip.position = Vector3(x, r * 0.45, z)
		chip.rotation = Vector3(rng.randf() * 3.0, rng.randf() * 6.0, rng.randf() * 3.0)
		chip.scale = Vector3(1.0, rng.randf_range(0.5, 0.8), rng.randf_range(0.8, 1.3))
		chip.material_override = chip_mat
		add_child(chip)


func _build_lights() -> void:
	var key := SpotLight3D.new()
	_key = key
	key.position = Vector3(0.16, 1.02, 0.72)
	key.rotation_degrees = Vector3(-52.0, 8.0, 0.0)
	key.light_color = Color(1.0, 0.89, 0.76)
	key.light_energy = 4.4
	key.spot_range = 4.5
	key.spot_angle = 42.0
	key.spot_angle_attenuation = 1.3
	key.spot_attenuation = 0.85
	key.shadow_enabled = true
	key.shadow_bias = 0.015
	key.shadow_normal_bias = 1.4
	key.shadow_blur = 1.4
	key.light_specular = 0.9
	add_child(key)

	var fill := OmniLight3D.new()
	fill.position = Vector3(-0.95, 0.62, 0.85)
	fill.light_color = Color(1.0, 0.72, 0.50)
	fill.light_energy = 0.45
	fill.omni_range = 3.2
	fill.omni_attenuation = 1.3
	fill.shadow_enabled = false
	add_child(fill)

	var rim := OmniLight3D.new()
	rim.position = Vector3(0.72, 0.78, -0.95)
	rim.light_color = Color(0.60, 0.76, 1.0)
	rim.light_energy = 1.0
	rim.omni_range = 2.6
	rim.omni_attenuation = 1.15
	rim.shadow_enabled = false
	add_child(rim)

	var back := OmniLight3D.new()
	back.position = Vector3(-0.4, 0.35, -1.9)
	back.light_color = Color(0.42, 0.40, 0.55)
	back.light_energy = 0.8
	back.omni_range = 4.0
	back.shadow_enabled = false
	add_child(back)


func _build_camera() -> void:
	_rig = Node3D.new()
	_rig.name = "CamRig"
	_rig.position = Vector3(0.0, 0.04, -0.02)
	add_child(_rig)
	camera = Camera3D.new()
	camera.name = "Cam"
	camera.fov = 40.0
	camera.near = 0.02
	camera.far = 40.0
	camera.position = Vector3(0.0, _cam_y, _cam_z)
	camera.rotation_degrees = Vector3(-23.0, 0.0, 0.0)
	_rig.add_child(camera)
	camera.current = true


func _build_saw() -> void:
	_saw = Node3D.new()
	_saw.name = "Saw"
	_saw.visible = false
	add_child(_saw)

	var pivot := Node3D.new()
	pivot.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	_saw.add_child(pivot)

	var blade := CylinderMesh.new()
	blade.top_radius = 0.085
	blade.bottom_radius = 0.085
	blade.height = 0.0035
	blade.radial_segments = 40
	blade.rings = 1
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.62, 0.64, 0.66)
	bm.metallic = 1.0
	bm.roughness = 0.28
	bm.metallic_specular = 0.9
	_saw_blade = MeshInstance3D.new()
	_saw_blade.mesh = blade
	_saw_blade.material_override = bm
	pivot.add_child(_saw_blade)

	# 锯齿：一圈小方块（跟随锯片自转）
	var tooth := BoxMesh.new()
	tooth.size = Vector3(0.014, 0.004, 0.007)
	for i in range(24):
		var a := TAU * float(i) / 24.0
		var tm := MeshInstance3D.new()
		tm.mesh = tooth
		tm.material_override = bm
		tm.position = Vector3(cos(a) * 0.085, 0.0, sin(a) * 0.085)
		tm.rotation_degrees = Vector3(0.0, -rad_to_deg(a), 0.0)
		_saw_blade.add_child(tm)

	var motor := BoxMesh.new()
	motor.size = Vector3(0.07, 0.1, 0.07)
	var mm := MeshInstance3D.new()
	mm.mesh = motor
	mm.position = Vector3(0.0, 0.12, 0.0)
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.10, 0.10, 0.11)
	dm.metallic = 0.6
	dm.roughness = 0.45
	mm.material_override = dm
	_saw.add_child(mm)

	_sparks = CPUParticles3D.new()
	_sparks.amount = 42
	_sparks.lifetime = 0.9
	_sparks.one_shot = true
	_sparks.explosiveness = 0.92
	_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_sparks.emission_sphere_radius = 0.02
	_sparks.direction = Vector3(0, 1, 0)
	_sparks.spread = 72.0
	_sparks.initial_velocity_min = 0.55
	_sparks.initial_velocity_max = 1.7
	_sparks.gravity = Vector3(0, -3.6, 0)
	_sparks.scale_amount_min = 0.4
	_sparks.scale_amount_max = 1.0
	var q := QuadMesh.new()
	q.size = Vector2(0.007, 0.007)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_texture = _soft_dot()
	sm.albedo_color = Color(1.0, 0.72, 0.32)
	sm.emission_enabled = true
	sm.emission = Color(1.0, 0.62, 0.25)
	sm.emission_energy_multiplier = 4.0
	sm.vertex_color_use_as_albedo = true
	q.material = sm
	_sparks.mesh = q
	_sparks.emitting = false
	add_child(_sparks)


func _build_dust() -> void:
	_dust = CPUParticles3D.new()
	_dust.amount = 26
	_dust.lifetime = 9.0
	_dust.preprocess = 9.0
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_dust.emission_box_extents = Vector3(0.75, 0.22, 0.4)
	_dust.position = Vector3(0.0, 0.32, 0.0)
	_dust.direction = Vector3(0, 1, 0)
	_dust.spread = 40.0
	_dust.initial_velocity_min = 0.008
	_dust.initial_velocity_max = 0.03
	_dust.gravity = Vector3(0, 0.004, 0)
	_dust.scale_amount_min = 0.4
	_dust.scale_amount_max = 1.2
	var q := QuadMesh.new()
	q.size = Vector2(0.007, 0.007)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_texture = _soft_dot()
	sm.albedo_color = Color(1.0, 0.88, 0.68, 0.22)
	sm.emission_enabled = true
	sm.emission = Color(1.0, 0.85, 0.62)
	sm.emission_energy_multiplier = 0.45
	q.material = sm
	_dust.mesh = q
	_dust.emitting = true
	add_child(_dust)


func _soft_dot() -> Texture2D:
	if _dot != null:
		return _dot
	var n := 48
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := (float(n) - 1.0) * 0.5
	for y in range(n):
		for x in range(n):
			var d := Vector2(float(x) - c, float(y) - c).length() / c
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a * (3.0 - 2.0 * a)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	_dot = ImageTexture.create_from_image(img)
	return _dot


# ── 相机 ──────────────────────────────────────────────────
func focus(x: float, zoom_in: bool) -> void:
	if _focus_tween != null and _focus_tween.is_valid():
		_focus_tween.kill()
	_focus_tween = create_tween()
	var tw := _focus_tween
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_rig, "position:x", x, 0.5)
	tw.tween_property(camera, "fov", 33.0 if zoom_in else 40.0, 0.5)
	_zoom_z = 1.02 if zoom_in else 1.14


func reset_focus() -> void:
	focus(0.0, false)


# ── 锯切 ──────────────────────────────────────────────────
var _bite_at := Vector3.ZERO

func saw_anim(at: Vector3, cut_height: float) -> void:
	_saw.visible = true
	_saw.position = Vector3(at.x, at.y + 0.34, at.z + 0.03)
	_saw.rotation_degrees = Vector3(0.0, 0.0, 0.0)
	_bite_at = Vector3(at.x, at.y + cut_height * 0.55, at.z)
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_property(_saw, "position:y", at.y + cut_height - 0.035, 0.55)
	tw.tween_callback(_on_saw_bite)
	tw.tween_property(_saw, "rotation_degrees:z", -18.0, 0.2)
	tw.tween_property(_saw, "position:y", at.y + 0.32, 0.45).set_delay(0.15)
	tw.tween_callback(_hide_saw)

	# 锯片自转（绕自身轴）
	_saw_blade.rotation_degrees = Vector3.ZERO
	var spin := create_tween()
	spin.tween_property(_saw_blade, "rotation_degrees:y", 2880.0, 1.4)


func _on_saw_bite() -> void:
	_sparks.position = _bite_at
	_sparks.restart()
	_shake = 0.014


func _hide_saw() -> void:
	_saw.visible = false


func dust_puff(at: Vector3) -> void:
	_sparks.position = at
	_sparks.restart()
