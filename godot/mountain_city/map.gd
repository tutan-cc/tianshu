extends Node3D

const Layout := preload("res://mountain_city/layout.gd")
const Buildings := preload("res://mountain_city/buildings.gd")
const ChongqingLandmarks := preload("res://mountain_city/landmarks.gd")
const Weather := preload("res://mountain_city/weather.gd")
const Landscape := preload("res://mountain_city/landscape.gd")
const PICK_RADIUS := 10.0
const SPAWN := Vector2(-74,89)
const WALK_STARTS := {"village": SPAWN, "villas": Vector2(177,118)}
const LANDMARK_LABEL_HEIGHTS := {
	"park": 16.0, "capital": 67.0, "office": 46.0, "bar": 15.5,
	"library": 17.0, "ktv": 18.0, "boxing": 14.0, "alley": 5.5,
}
const VIEWS := {
	"city": [Vector3(-25,103,167),Vector3(-53,11,-54),56.0],
	"park": [Vector3(-110,42,22),Vector3(-139,9,-24),55.0],
	"village": [Vector3(-84,0,89.1),Vector3(-62,0,86.8),65.0],
	"office": [Vector3(26,59,-81),Vector3(-6,32,-150),57.0],
	"capital": [Vector3(27,66,-302),Vector3(8,45,-208),60.0],
	"bar": [Vector3(42,28,19),Vector3(17,9,-30),53.0],
	"library": [Vector3(29,29,78),Vector3(16,8,35),52.0],
	"ktv": [Vector3(110,32,7),Vector3(91,9,-39),53.0],
	"boxing": [Vector3(110,29,164),Vector3(91,6,126),52.0],
	"alley": [Vector3(-32,29,57),Vector3(-48,4,20),53.0],
	"villas": [Vector3(207,59,148),Vector3(170,30,102),56.0],
}

var layout := Layout.new()
var _camera: Camera3D
var _player: CharacterBody3D
var _surface: ShaderMaterial
var _sun: DirectionalLight3D
var _env: Environment
var _ui: CanvasLayer
var _mode: Label
var _hint: Label
var _dialog: PanelContainer
var _dialog_title: Label
var _choices: VBoxContainer
var _hud_markers: Dictionary = {}
var _look := Vector3.ZERO
var _yaw := 0.0
var _pitch := 0.0
var _zoom := 1.0
var _view_base := Vector3.ZERO
var _walking := false
var _active_view := "city"
var _weather := Weather.new()
var _weather_status: Label
var _rain_button: Button
var _auto_button: Button
var _pointer_down := Vector2.INF
var _click := Vector2.INF
var _walk_target := Vector3.INF


func _ready() -> void:
	var start := Time.get_ticks_msec()
	layout.build()
	_bake_environment()
	Landscape.new().build(self,layout,_surface)
	Buildings.new().build(self,layout,_surface)
	ChongqingLandmarks.new().build(self,layout,_surface)
	_add_location_signs()
	_add_player()
	_camera = Camera3D.new()
	_camera.far = 1550.0
	_camera.near = 0.12
	add_child(_camera)
	_camera.make_current()
	_weather.name = "DynamicWeather"
	add_child(_weather)
	var river := get_node("RiverMesh") as MeshInstance3D
	_weather.setup(_env,_sun,_surface,river.material_override as ShaderMaterial,_camera,layout)
	_set_view("city")
	_build_hud()
	var state := get_node_or_null("/root/GameState")
	if state != null:
		state.set("map_pref","3d")
	print("[mountain] plots=%d roads=%d generation_ms=%d" %
		[layout.plots.size(),layout.roads.size(),Time.get_ticks_msec()-start])


func _bake_environment() -> void:
	var viewport := get_viewport()
	viewport.scaling_3d_scale = 1.0
	viewport.msaa_3d = Viewport.MSAA_2X
	_surface = ShaderMaterial.new()
	_surface.shader = preload("res://mountain_city/facades.gdshader")
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-37,-64,0)
	_sun.shadow_enabled = true
	_sun.shadow_bias = 0.035
	_sun.shadow_normal_bias = 0.65
	_sun.directional_shadow_max_distance = 512.0
	add_child(_sun)
	_env = Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.ground_bottom_color = Color("#4e6265")
	sky_mat.sky_curve = 0.25
	sky_mat.ground_curve = 0.16
	sky_mat.sun_angle_max = 12.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	_env.sky = sky
	_env.background_mode = Environment.BG_SKY
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color("#bcc9d6")
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.tonemap_exposure = 1.0
	_env.fog_enabled = true
	_env.fog_mode = Environment.FOG_MODE_DEPTH
	_env.fog_depth_begin = 285.0
	_env.fog_depth_end = 1080.0
	_env.fog_depth_curve = 1.45
	_env.fog_light_color = Color("#9aafb9")
	_env.fog_light_energy = 0.85
	_env.fog_sky_affect = 0.0
	_env.ssao_enabled = true
	_env.ssao_radius = 1.7
	_env.ssao_intensity = 1.32
	_env.ssao_power = 1.32
	_env.ssao_light_affect = 0.14
	_env.adjustment_enabled = true
	var world := WorldEnvironment.new()
	world.environment = _env
	add_child(world)


func _add_location_signs() -> void:
	for plot: Dictionary in layout.plots:
		var id: String = plot["id"]
		if id != "rent":
			continue
		var center: Vector2 = plot["p"]
		var size: Vector2 = plot["size"]
		var yaw: float = plot["yaw"]
		var base := -INF
		for x in [-0.5,0.5]:
			for z in [-0.5,0.5]:
				base = maxf(base,layout.height(center+Vector2(size.x*x,size.y*z).rotated(yaw)))
		var front := size.y*0.5 + 1.18
		var location := center + Vector2(0.0,front).rotated(yaw)
		var sign := Label3D.new()
		sign.name = "Sign_" + id
		sign.text = "出租屋 · 18号"
		sign.font_size = 72
		sign.pixel_size = 0.0032
		sign.outline_size = 4
		sign.modulate = Color("#f3e0bc")
		sign.position = Vector3(location.x,base+2.72,location.y)
		sign.rotation.y = -yaw
		add_child(sign)


func _add_player() -> void:
	_player = CharacterBody3D.new()
	_player.name = "Walker"
	_player.collision_layer = 4
	_player.collision_mask = 3
	_player.floor_snap_length = 0.34
	_player.floor_max_angle = deg_to_rad(44.0)
	_player.floor_constant_speed = true
	_player.position = _ground_point(SPAWN,0.23)
	var col := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.34
	shape.height = 1.72
	col.shape = shape
	col.position.y = 0.86
	_player.add_child(col)
	add_child(_player)


func _ground_point(p: Vector2, lift := 0.0) -> Vector3:
	return Vector3(p.x,layout.height(p)+lift,p.y)


func _set_view(key: String) -> void:
	if not VIEWS.has(key):
		return
	if _walking:
		_toggle_walk()
	_active_view = key
	if WALK_STARTS.has(key):
		_player.position = _ground_point(WALK_STARTS[key],0.23)
	elif Layout.HERITAGE_SITES.has(key):
		_player.position = _ground_point(Layout.LANDMARKS[key][1],0.23)
	_player.velocity = Vector3.ZERO
	var preset: Array = VIEWS[key]
	var position: Vector3 = preset[0]
	_look = preset[1]
	if key == "village":
		position = _ground_point(Vector2(position.x,position.z),2.1)
		_look = _ground_point(Vector2(_look.x,_look.z),2.25)
	elif Layout.HERITAGE_SITES.has(key):
		var site: Vector2 = Layout.HERITAGE_SITES[key][0]
		var base := layout.height(site)
		position.y += base
		_look.y += base
	_view_base = position - _look
	_zoom = 1.0
	_yaw = 0.0
	_pitch = 0.0
	_camera.fov = preset[2]
	_update_camera()


func _update_camera() -> void:
	if _walking:
		_camera.position = _player.position + Vector3.UP * 1.65
		_camera.rotation = Vector3(_pitch,_yaw,0)
	else:
		var vertical := _view_base.cross(Vector3.UP).normalized()
		var offset := _view_base.rotated(vertical,_pitch).rotated(Vector3.UP,_yaw)
		_camera.position = _look + offset*_zoom
		_camera.position.y = maxf(_camera.position.y,
			layout.height(Vector2(_camera.position.x,_camera.position.z))+1.9)
		_camera.look_at(_look)


func _toggle_walk() -> void:
	_walking = not _walking
	_walk_target = Vector3.INF
	if _walking:
		var forward := -_camera.global_basis.z
		_yaw = atan2(-forward.x,-forward.z)
		_pitch = 0.0
		_camera.fov = 72.0
	else:
		_yaw = 0.0
		_pitch = 0.0
		_camera.fov = VIEWS["city"][2]
	_update_hud()
	_update_camera()


func _toggle_light() -> void:
	_weather.cycle_phase()
	_auto_button.set_pressed_no_signal(false)


func _set_light_phase(index: int) -> void:
	_weather.set_phase(index)
	_auto_button.set_pressed_no_signal(false)


func _physics_process(delta: float) -> void:
	if _click != Vector2.INF:
		_handle_pick(_click)
		_click = Vector2.INF
	if not _walking:
		return
	var forward := Vector3(-sin(_yaw),0,-cos(_yaw))
	var right := Vector3(cos(_yaw),0,-sin(_yaw))
	var move := Vector3.ZERO
	if not _dialog.visible:
		var z := int(Input.is_physical_key_pressed(KEY_W)) - int(Input.is_physical_key_pressed(KEY_S))
		var x := int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A))
		move = right*x + forward*z
		if move != Vector3.ZERO:
			_walk_target = Vector3.INF
		elif _walk_target != Vector3.INF:
			move = _walk_target - _player.position
			move.y = 0
			if move.length() < 0.55:
				_walk_target = Vector3.INF
				move = Vector3.ZERO
	var speed := 8.2 if Input.is_physical_key_pressed(KEY_SHIFT) else 4.7
	var fall := -0.24 if _player.is_on_floor() else maxf(_player.velocity.y - 17.0*delta,-18.0)
	_player.velocity = move.normalized()*speed+Vector3.UP*fall
	_player.move_and_slide()
	if _player.position.y < Layout.RIVER_Y or not Rect2(Layout.MIN,Layout.MAX-Layout.MIN).has_point(
			Vector2(_player.position.x,_player.position.z)):
		_player.position = _ground_point(SPAWN,0.22)
		_player.velocity = Vector3.ZERO
		_walk_target = Vector3.INF
	if _walk_target != Vector3.INF and _player.is_on_wall():
		_walk_target = Vector3.INF
	_update_camera()


func _process(_delta: float) -> void:
	var conditions := _weather.clock_text() + ("  雨天" if _weather.raining else "  晴天")
	if _weather_status.text != conditions:
		_weather_status.text = conditions
	if _walking:
		var id := _nearest_plot(_player.position,PICK_RADIUS)
		_hint.text = "" if id.is_empty() else "E  " + str(Layout.LANDMARKS[id][0])
	for id in _hud_markers:
		var l: Label = _hud_markers[id]
		var location: Vector2 = Layout.LANDMARKS[id][1]
		if Layout.HERITAGE_SITES.has(id):
			location = Layout.HERITAGE_SITES[id][0]
		var target := _ground_point(location,float(LANDMARK_LABEL_HEIGHTS.get(id,6.0)))
		var focus := "rent" if _active_view == "village" else _active_view
		var relevant: bool = _active_view == "city" or id == focus
		var visible_marker := relevant and not _walking and not _camera.is_position_behind(target)
		l.visible = visible_marker
		if visible_marker:
			l.position = _camera.unproject_position(target) - l.size*0.5


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_TAB: _toggle_walk()
			KEY_1: _set_view("city")
			KEY_2: _set_view("village")
			KEY_3: _set_view("park")
			KEY_4: _set_view("office")
			KEY_5: _set_view("villas")
			KEY_6: _set_view("capital")
			KEY_7: _set_view("bar")
			KEY_8: _set_view("library")
			KEY_9: _set_view("ktv")
			KEY_0: _set_view("boxing")
			KEY_N: _toggle_light()
			KEY_R: _rain_button.button_pressed = not _rain_button.button_pressed
			KEY_E:
				var id := _nearest_plot(_player.position,PICK_RADIUS)
				if _walking and not id.is_empty():
					_open_place(id)
			KEY_ESCAPE: _dialog.hide()
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_pointer_down = event.position
			elif _pointer_down != Vector2.INF and _pointer_down.distance_to(event.position) < 6.0:
				_click = event.position
		elif not _walking and event.pressed:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				_zoom = maxf(0.26,_zoom*0.90)
				_update_camera()
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_zoom = minf(2.35,_zoom*1.11)
				_update_camera()
	elif event is InputEventMouseMotion and event.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT):
		_yaw -= event.relative.x*0.005
		_pitch = clampf(_pitch-event.relative.y*0.005,-0.57,0.71)
		_update_camera()


func _handle_pick(screen: Vector2) -> void:
	if not _walking:
		for id in _hud_markers:
			var marker: Label = _hud_markers[id]
			if marker.visible and marker.get_rect().grow(7.0).has_point(screen):
				_open_place(id)
				return
	var origin := _camera.project_ray_origin(screen)
	var ray_end := origin+_camera.project_ray_normal(screen)*900.0
	var query := PhysicsRayQueryParameters3D.create(origin,ray_end,3)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	if _walking:
		var id := _nearest_plot(_player.position,PICK_RADIUS)
		if not id.is_empty() and _nearest_plot(hit["position"],PICK_RADIUS*0.5) == id:
			_open_place(id)
		elif int(hit["collider"].collision_layer) == 1:
			_walk_target = hit["position"]


func _nearest_plot(p: Vector3, max_distance: float) -> String:
	var best := ""
	var d := max_distance
	for id in Layout.LANDMARKS:
		var at: Vector2 = Layout.LANDMARKS[id][1]
		var candidate := Vector2(p.x,p.z).distance_to(at)
		if candidate < d:
			best = str(id)
			d = candidate
	return best


func _build_hud() -> void:
	_ui = CanvasLayer.new()
	add_child(_ui)
	var title := Label.new()
	title.text = "重生 · 生活街区"
	title.add_theme_font_size_override("font_size",29)
	title.position = Vector2(24,19)
	title.modulate = Color("#f2e7d3")
	_outline(title)
	_ui.add_child(title)
	var buttons := HBoxContainer.new()
	buttons.position = Vector2(24,65)
	_ui.add_child(buttons)
	_button(buttons,"总览",_set_view.bind("city"))
	_button(buttons,"出租屋",_set_view.bind("village"))
	_button(buttons,"公园",_set_view.bind("park"))
	_button(buttons,"公司",_set_view.bind("office"))
	_button(buttons,"小洋楼",_set_view.bind("villas"))
	_button(buttons,"步行 / 总览",_toggle_walk)
	if ResourceLoader.exists("res://scenes/map2d.tscn"):
		_button(buttons,"返回地图",func(): get_tree().change_scene_to_file("res://scenes/map2d.tscn"))
	_mode = Label.new()
	_mode.position = Vector2(26,112)
	_outline(_mode)
	_ui.add_child(_mode)
	_hint = Label.new()
	_ui.add_child(_hint)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.offset_left = -220
	_hint.offset_right = 220
	_hint.offset_top = -100
	_hint.offset_bottom = -58
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size",24)
	_outline(_hint)
	for id in Layout.LANDMARKS:
		var marker := Label.new()
		marker.text = str(Layout.LANDMARKS[id][0])
		marker.modulate = Color("#f1e7d3")
		_outline(marker)
		_ui.add_child(marker)
		_hud_markers[id] = marker
	_build_weather_hud()
	_dialog = PanelContainer.new()
	_ui.add_child(_dialog)
	_dialog.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_dialog.offset_left = -215
	_dialog.offset_right = 215
	_dialog.offset_top = -95
	var content := VBoxContainer.new()
	_dialog.add_child(content)
	_dialog_title = Label.new()
	_dialog_title.add_theme_font_size_override("font_size",21)
	content.add_child(_dialog_title)
	_choices = VBoxContainer.new()
	content.add_child(_choices)
	_button(content,"关闭",_dialog.hide)
	_dialog.hide()
	_update_hud()


func _build_weather_hud() -> void:
	var panel := PanelContainer.new()
	_ui.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	panel.offset_left = 24.0
	panel.offset_top = -76.0
	panel.offset_bottom = -19.0
	var controls := VBoxContainer.new()
	controls.add_theme_constant_override("separation",1)
	panel.add_child(controls)
	_weather_status = Label.new()
	_weather_status.add_theme_font_size_override("font_size",14)
	controls.add_child(_weather_status)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",4)
	controls.add_child(row)
	for index in Weather.PHASE_NAMES.size():
		var phase := _weather_button(row,Weather.PHASE_NAMES[index])
		phase.pressed.connect(_set_light_phase.bind(index))
	_auto_button = _weather_button(row,"自动昼夜")
	_auto_button.toggle_mode = true
	_auto_button.toggled.connect(_weather.set_automatic)
	_rain_button = _weather_button(row,"雨天")
	_rain_button.toggle_mode = true
	_rain_button.toggled.connect(_weather.set_raining)


func _weather_button(row: HBoxContainer, caption: String) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(56,29)
	button.focus_mode = Control.FOCUS_NONE
	row.add_child(button)
	return button


func _update_hud() -> void:
	if _mode != null:
		var controls := "WASD 移动 · 拖动视角 · Tab 总览" if _walking else "拖动旋转 · 滚轮缩放 · Tab 步行"
		_mode.text = controls
		_hint.text = ""


func _outline(l: Label) -> void:
	l.add_theme_color_override("font_outline_color",Color(0.09,0.09,0.08,0.87))
	l.add_theme_constant_override("outline_size",5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _button(parent: Control, name_text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = name_text
	button.custom_minimum_size = Vector2(86,35)
	button.pressed.connect(action)
	parent.add_child(button)


func _open_place(id: String) -> void:
	_walk_target = Vector3.INF
	_dialog_title.text = str(Layout.LANDMARKS[id][0])
	for child in _choices.get_children():
		_choices.remove_child(child)
		child.queue_free()
	var state := get_node_or_null("/root/GameState")
	var data := get_node_or_null("/root/GameData")
	if state != null and data != null and data.has_method("available_ids"):
		var nodes: Dictionary = data.get("nodes")
		for key in data.call("available_ids", state.get("done")):
			var story: Dictionary = nodes.get(key,{})
			if str(story.get("loc","")) == id:
				_button(_choices,str(story.get("name",key)),_open_story.bind(str(key)))
	if _choices.get_child_count() == 0:
		var caption := Label.new()
		caption.text = "暂无可进入的剧情" if state != null else "街区地点"
		_choices.add_child(caption)
	_dialog.show()


func _open_story(id: String) -> void:
	var state := get_node_or_null("/root/GameState")
	if state != null and ResourceLoader.exists("res://scenes/story.tscn"):
		state.set("node_id",id)
		state.set("shot_index",0)
		state.set("map_pref","3d")
		get_tree().change_scene_to_file("res://scenes/story.tscn")
