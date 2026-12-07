extends Node3D

const PHASE_NAMES := ["白昼", "黄昏", "蓝调", "夜晚"]
const PHASE_HOURS := [14.0, 18.0, 19.3, 22.0]
const CYCLE_MINUTES_PER_SECOND := 6.0
# Sky zenith, horizon, sun, ambient, sun energy, fill energy, lamp level, sun pitch.
const PROFILES := [
	[Color("#427ea9"), Color("#9bb9ce"), Color("#ffeedb"), Color("#bcc9d6"), 0.91, 0.22, 0.0, -37.0],
	[Color("#4f6893"), Color("#e9ad82"), Color("#ffc286"), Color("#c2bfd2"), 0.71, 0.23, 0.20, -12.0],
	[Color("#253959"), Color("#777f9c"), Color("#a0b8ed"), Color("#aebdde"), 0.25, 0.23, 0.72, -24.0],
	[Color("#101e37"), Color("#3d506a"), Color("#809ed4"), Color("#a8bddf"), 0.11, 0.17, 1.0, -53.0],
]
const SUNRISE_HOUR := 5.4
const MORNING_HOUR := 8.0
const TRANSITION_SPEED := 0.78

var minutes := 14.0 * 60.0
var automatic := false
var raining := false
var _minute_target := minutes
var _rain_amount := 0.0
var _env: Environment
var _sky: ProceduralSkyMaterial
var _sun: DirectionalLight3D
var _surface: ShaderMaterial
var _river: ShaderMaterial
var _camera: Camera3D
var _precipitation: GPUParticles3D
var _drops: ShaderMaterial
var _lamps: Array[OmniLight3D] = []


func setup(env: Environment, sun: DirectionalLight3D, surface: ShaderMaterial,
		river: ShaderMaterial, camera: Camera3D, layout: RefCounted) -> void:
	_env = env
	_sky = env.sky.sky_material as ProceduralSkyMaterial
	_sun = sun
	_surface = surface
	_river = river
	_camera = camera
	_build_rain()
	_build_lamps(layout)
	_apply_profile()


func set_phase(index: int) -> void:
	if index >= 0 and index < PHASE_HOURS.size():
		automatic = false
		_minute_target = PHASE_HOURS[index] * 60.0


func cycle_phase() -> void:
	var next := 0
	for i in PHASE_HOURS.size():
		if PHASE_HOURS[i] * 60.0 > _minute_target + 1.0:
			next = i
			break
	set_phase(next)


func set_automatic(enabled: bool) -> void:
	automatic = enabled
	_minute_target = minutes


func set_raining(enabled: bool) -> void:
	raining = enabled


func clock_text() -> String:
	var whole := int(minutes)
	return "%02d:%02d" % [int(minutes / 60.0), whole % 60]


func _process(delta: float) -> void:
	if _env == null:
		return
	var previous_time := minutes
	var previous_rain := _rain_amount
	if automatic:
		minutes = fposmod(minutes + delta * CYCLE_MINUTES_PER_SECOND, 1440.0)
		_minute_target = minutes
	else:
		var difference := wrapf(_minute_target - minutes, -720.0, 720.0)
		if absf(difference) < 0.35:
			minutes = _minute_target
		else:
			minutes = fposmod(minutes + difference * (1.0 - exp(-2.8 * delta)), 1440.0)
	_rain_amount = move_toward(_rain_amount, 1.0 if raining else 0.0, delta * TRANSITION_SPEED)
	if previous_time != minutes or previous_rain != _rain_amount:
		_apply_profile()
	if _precipitation.visible:
		_precipitation.global_position = _camera.global_position - _camera.global_basis.z * 12.0 + Vector3.UP * 16.0


func _apply_profile() -> void:
	var hour := minutes / 60.0
	var from := 0
	var to := 1
	var start: float = PHASE_HOURS[0]
	var finish: float = PHASE_HOURS[1]
	if hour < SUNRISE_HOUR or hour >= PHASE_HOURS[3]:
		from = 3
		to = 3
	elif hour < MORNING_HOUR:
		from = 3
		to = 0
		start = SUNRISE_HOUR
		finish = MORNING_HOUR
	elif hour < PHASE_HOURS[0]:
		to = 0
	else:
		for i in range(1,PHASE_HOURS.size()-1):
			if hour >= PHASE_HOURS[i]:
				from = i
				to = i + 1
				start = PHASE_HOURS[i]
				finish = PHASE_HOURS[i+1]
	var t := smoothstep(start,finish,hour)
	var a: Array = PROFILES[from]
	var b: Array = PROFILES[to]
	var zenith: Color = a[0].lerp(b[0],t)
	var horizon: Color = a[1].lerp(b[1],t)
	var sunlight: Color = a[2].lerp(b[2],t)
	var ambient: Color = a[3].lerp(b[3],t)
	var natural_lamps := lerpf(a[6],b[6],t)
	var lamps := maxf(natural_lamps,_rain_amount * 0.42)
	_sky.sky_top_color = zenith.lerp(zenith.lerp(Color("#465869"),0.82).darkened(natural_lamps*0.50),_rain_amount)
	_sky.sky_horizon_color = horizon.lerp(Color("#a1afb6").darkened(natural_lamps*0.53),_rain_amount)
	_sky.ground_horizon_color = _sky.sky_horizon_color
	_sky.sun_angle_max = lerpf(12.0,0.0,maxf(natural_lamps,_rain_amount))
	var bearing := lerpf(-64.0,-112.0,clampf((hour-14.0)/5.3,0.0,1.0))
	if from == 3:
		bearing = lerpf(-112.0,-64.0,t) if to == 0 else -112.0
	_sun.rotation_degrees = Vector3(lerpf(a[7],b[7],t),bearing,0.0)
	_sun.light_energy = lerpf(a[4],b[4],t) * lerpf(1.0,0.40,_rain_amount)
	_sun.light_color = sunlight.lerp(Color("#d0dcf0"),_rain_amount*0.75)
	_env.ambient_light_color = ambient.lerp(Color("#b8c8d7"),_rain_amount*0.66)
	_env.ambient_light_energy = lerpf(a[5],b[5],t) + _rain_amount*0.03
	_env.fog_depth_begin = lerpf(285.0,98.0,_rain_amount)
	_env.fog_depth_end = lerpf(1080.0,580.0,_rain_amount)
	_env.fog_density = 0.18 + natural_lamps*0.045 + _rain_amount*0.21
	_env.fog_light_color = horizon.lerp(zenith,natural_lamps*0.62).lerp(Color("#8399a8").darkened(natural_lamps*0.55),_rain_amount)
	_env.adjustment_contrast = lerpf(1.085,1.015,maxf(natural_lamps,_rain_amount))
	_env.adjustment_saturation = lerpf(1.105,0.89,_rain_amount)
	_surface.set_shader_parameter("after_dark",lamps)
	_surface.set_shader_parameter("rain_wetness",_rain_amount)
	_river.set_shader_parameter("rain_amount",_rain_amount)
	_river.set_shader_parameter("night_amount",natural_lamps)
	_river.set_shader_parameter("sky_tint",_sky.sky_horizon_color)
	_precipitation.visible = _rain_amount > 0.01
	if _precipitation.emitting != raining:
		_precipitation.emitting = raining
	_drops.set_shader_parameter("intensity",_rain_amount * lerpf(0.64,0.84,natural_lamps))
	for lamp in _lamps:
		lamp.visible = lamps > 0.02
		lamp.light_energy = lamps * float(lamp.get_meta("energy"))


func _build_rain() -> void:
	_precipitation = GPUParticles3D.new()
	_precipitation.name = "RainStreaks"
	_precipitation.emitting = false
	_precipitation.amount = 2700
	_precipitation.local_coords = true
	_precipitation.lifetime = 1.55
	_precipitation.preprocess = 1.55
	_precipitation.visibility_aabb = AABB(Vector3(-44,-45,-44),Vector3(88,80,88))
	_precipitation.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents = Vector3(27.0,10.0,27.0)
	motion.direction = Vector3(0.15,-1.0,0.06)
	motion.spread = 5.0
	motion.initial_velocity_min = 20.0
	motion.initial_velocity_max = 27.0
	motion.gravity = Vector3(0.0,-7.0,0.0)
	motion.scale_min = 0.65
	motion.scale_max = 1.0
	_precipitation.process_material = motion
	_drops = ShaderMaterial.new()
	_drops.shader = preload("res://mountain_city/rain.gdshader")
	var streak := QuadMesh.new()
	streak.size = Vector2(0.036,0.72)
	streak.material = _drops
	_precipitation.draw_pass_1 = streak
	add_child(_precipitation)


func _build_lamps(layout: RefCounted) -> void:
	var points := [
		["park",Vector2(-7.0,15.0),6.0,24.0], ["park",Vector2(8.0,13.0),5.0,20.0],
		["library",Vector2(-12.0,8.0),5.0,20.0], ["library",Vector2(12.0,8.0),5.0,20.0],
		["bar",Vector2(0.0,12.0),6.0,24.0], ["ktv",Vector2(0.0,11.0),6.0,20.0],
		["office",Vector2(0.0,11.0),4.5,18.0], ["capital",Vector2(0.0,14.0),5.0,25.0],
		["rent",Vector2(-1.5,1.4),3.5,10.0],
		["boxing",Vector2(0.0,-10.0),6.0,19.0], ["alley",Vector2(0.0,5.0),5.0,13.0],
	]
	for spec in points:
		var site: Vector2 = layout.RENT_DOOR if spec[0] == "rent" else layout.HERITAGE_SITES[spec[0]][0]
		var p: Vector2 = site + spec[1]
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(p.x,layout.height(p)+spec[2],p.y)
		lamp.light_color = Color("#ffba79")
		lamp.omni_range = spec[3]
		lamp.omni_attenuation = 1.1
		lamp.set_meta("energy",1.35)
		_lamps.append(lamp)
		add_child(lamp)
