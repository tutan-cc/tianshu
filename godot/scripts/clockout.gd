extends Control
## 准点下班（clockout）：用 art/clockout 的办公室插画 + 角色立绘
## 俯视插画关卡：WASD 移动、Shift 蹲行，避开主管/老板/同事的视野锥，走到右下电梯

const ART_W := 1536.0
const ART_H := 1024.0
const TIME_LIMIT := 90.0
const SPEED := 300.0
const CROUCH_SPEED := 150.0
const CONE_RANGE := 250.0
const CONE_HALF := deg_to_rad(30.0)
const ELEVATOR := Vector2(1440, 800)
const START := Vector2(90, 860)

var _scale := 1.0
var _offset := Vector2.ZERO
var _player := START
var _crouch := false
var _elapsed := 0.0
var _done := false
var _autoplay := false
var _time_limit := TIME_LIMIT

var _guards: Array = []
var _bg: TextureRect
var _player_sprite: TextureRect
var _guard_sprites: Array = []
var _hud: Label
var _status: Label
var _waypoints: Array[Vector2] = [
	Vector2(80, 720), Vector2(80, 120), Vector2(700, 110),
	Vector2(1160, 120), Vector2(1260, 620), Vector2(1400, 790), Vector2(1440, 800),
]
var _wp := 0


func _ready() -> void:
	_autoplay = OS.get_environment("TIANSHU_AUTOPLAY") == "1"
	var tl := OS.get_environment("TIANSHU_CO_TIME")
	if tl != "":
		_time_limit = float(tl)
	_build()
	_init_guards()
	_layout()
	if OS.get_environment("TIANSHU_SHOT") != "":
		_shot_and_quit()


func _tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


func _build() -> void:
	_bg = TextureRect.new()
	_bg.texture = _tex("res://art/clockout/office-open.png")
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg.position = Vector2.ZERO
	add_child(_bg)

	_player_sprite = TextureRect.new()
	_player_sprite.texture = _tex("res://art/clockout/player.png")
	_player_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_player_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(_player_sprite)

	_hud = Label.new()
	_hud.position = Vector2(24, 16)
	_hud.add_theme_font_size_override("font_size", 18)
	_hud.add_theme_color_override("font_color", Color(1, 0.96, 0.9))
	add_child(_hud)
	_status = Label.new()
	_status.position = Vector2(24, 46)
	_status.add_theme_font_size_override("font_size", 16)
	_status.add_theme_color_override("font_color", Color(1, 0.85, 0.5))
	add_child(_status)


func _init_guards() -> void:
	var defs := [
		{"tex": "supervisor", "path": [Vector2(430, 620), Vector2(940, 620)], "speed": 130.0, "i": 1},
		{"tex": "boss", "path": [Vector2(1180, 430), Vector2(1180, 780)], "speed": 115.0, "i": 1},
		{"tex": "coworker", "path": [Vector2(560, 800), Vector2(900, 800)], "speed": 145.0, "i": 1},
	]
	for d in defs:
		var sp := TextureRect.new()
		sp.texture = _tex("res://art/clockout/%s.png" % str(d["tex"]))
		sp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sp.modulate = Color(1, 1, 1, 0.96)
		add_child(sp)
		_guard_sprites.append(sp)
		_guards.append({
			"pos": (d["path"] as Array)[0], "path": d["path"], "i": 1,
			"speed": d["speed"], "dir": Vector2.ZERO, "sprite": sp,
		})


func _layout() -> void:
	_scale = minf(size.x / ART_W, size.y / ART_H)
	_offset = Vector2((size.x - ART_W * _scale) * 0.5, (size.y - ART_H * _scale) * 0.5)
	if _bg != null:
		_bg.position = _offset
		_bg.size = Vector2(ART_W, ART_H) * _scale
	queue_redraw()


func _to_screen(p: Vector2) -> Vector2:
	return _offset + p * _scale


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout()


func _draw() -> void:
	if size.x < 50.0:
		return
	# 视野锥
	for g in _guards:
		var pos: Vector2 = g["pos"]
		var dir: Vector2 = g["dir"]
		if dir.length() < 0.01:
			continue
		var pts := PackedVector2Array()
		pts.append(_to_screen(pos))
		var a0 := dir.angle() - CONE_HALF
		var a1 := dir.angle() + CONE_HALF
		var rng := CONE_RANGE * (0.75 if _crouch else 1.0)
		for k in range(13):
			var a := a0 + (a1 - a0) * float(k) / 12.0
			pts.append(_to_screen(pos + Vector2(cos(a), sin(a)) * rng))
		draw_colored_polygon(pts, Color(1.0, 0.42, 0.32, 0.30))
	# 电梯提示
	var elev := _to_screen(ELEVATOR)
	draw_arc(elev, 54.0 * _scale, 0, TAU, 40, Color(0.35, 1.0, 0.7, 0.75), 3.0)
	draw_string(ThemeDB.fallback_font, elev + Vector2(-30, -64), "电梯", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.6, 1.0, 0.8))


func _process(delta: float) -> void:
	if _done:
		return
	_elapsed += delta
	_move_guards(delta)
	if _autoplay:
		_auto_move(delta)
	else:
		_manual_move(delta)
	_check_seen()
	_hud.text = "时间 %.1f / %.0fs ｜ %s ｜ 距电梯 %.0f" % [
		_elapsed, _time_limit, "蹲行" if _crouch else "站立",
		_player.distance_to(ELEVATOR)]
	_update_sprites()
	queue_redraw()
	if _elapsed >= _time_limit:
		_finish(false, "超时被保安发现")
	elif _player.distance_to(ELEVATOR) < 62.0:
		_finish(true, "")


func _update_sprites() -> void:
	var ph := 150.0 * _scale
	_player_sprite.size = Vector2(ph, ph)
	_player_sprite.position = _to_screen(_player) - Vector2(ph * 0.5, ph * 0.72)
	_player_sprite.modulate = Color(1, 1, 1, 1)
	for i in range(_guards.size()):
		var g: Dictionary = _guards[i]
		var sp: TextureRect = g["sprite"]
		var gh := 160.0 * _scale
		sp.size = Vector2(gh, gh)
		sp.position = _to_screen(g["pos"]) - Vector2(gh * 0.5, gh * 0.72)


func _move_guards(delta: float) -> void:
	for g in _guards:
		var path: Array = g["path"]
		var target: Vector2 = path[int(g["i"])]
		var pos: Vector2 = g["pos"]
		var to := target - pos
		var d := to.length()
		g["dir"] = to.normalized() if d > 0.01 else g["dir"]
		var step: float = float(g["speed"]) * delta
		if d <= step:
			g["pos"] = target
			g["i"] = (int(g["i"]) + 1) % path.size()
		else:
			g["pos"] = pos + to.normalized() * step


func _manual_move(delta: float) -> void:
	var dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		dir.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		dir.y += 1
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		dir.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		dir.x += 1
	_crouch = Input.is_key_pressed(KEY_SHIFT)
	if dir.length() > 0.01:
		var spd := CROUCH_SPEED if _crouch else SPEED
		_player += dir.normalized() * spd * delta
	_player.x = clampf(_player.x, 40.0, ART_W - 40.0)
	_player.y = clampf(_player.y, 60.0, ART_H - 40.0)


func _auto_move(delta: float) -> void:
	if _wp >= _waypoints.size():
		return
	var target := _waypoints[_wp]
	if _player.distance_to(target) < 40.0:
		_wp += 1
		return
	if _is_seen(_player):
		_crouch = true
		# 朝最近的守卫反方向退开
		var near := Vector2.ZERO
		var nd := 1e9
		for g in _guards:
			var d: float = _player.distance_to(g["pos"])
			if d < nd:
				nd = d
				near = g["pos"]
		var away := (_player - near).normalized()
		_player += away * CROUCH_SPEED * delta
		_player.x = clampf(_player.x, 40.0, ART_W - 40.0)
		_player.y = clampf(_player.y, 60.0, ART_H - 40.0)
		return
	_crouch = false
	var to := (target - _player).normalized()
	_player += to * SPEED * delta


func _is_seen(p: Vector2) -> bool:
	for g in _guards:
		var pos: Vector2 = g["pos"]
		var dir: Vector2 = g["dir"]
		if dir.length() < 0.01:
			continue
		var to := p - pos
		var d := to.length()
		var rng := CONE_RANGE * (0.6 if _crouch else 1.0)
		if d > rng:
			continue
		if absf(dir.angle_to(to)) > CONE_HALF:
			continue
		return true
	return false


func _check_seen() -> void:
	if _is_seen(_player):
		_status.text = "被看见了！"
		_finish(false, "被同事看见")


func _finish(win: bool, why: String) -> void:
	if _done:
		return
	_done = true
	var tier := "miss"
	if win:
		tier = "perfect" if _elapsed <= 45.0 else "ok"
	print("[clockout] win=%s elapsed=%.1f tier=%s why=%s" % [win, _elapsed, tier, why])
	if win and _elapsed <= 45.0:
		GameState.metric("co_ghost", true)
	match tier:
		"perfect": GameState.apply({"phy": 6, "int": 8})
		"ok": GameState.apply({"phy": 3, "int": 4})
		_: GameState.apply({"phy": 1})
	SaveSystem.save_game()
	_status.text = ("潜行成功 · 用时 %.1fs" % _elapsed) if win else why
	await get_tree().create_timer(1.0 if not _autoplay else 0.2).timeout
	if OS.get_environment("TIANSHU_CO_QUIT") == "1":
		get_tree().quit(0 if win else 1)
		return
	get_tree().change_scene_to_file(GameState.map_scene())


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_tree().change_scene_to_file(GameState.map_scene())


func _shot_and_quit() -> void:
	await get_tree().create_timer(1.5).timeout
	var img := get_viewport().get_texture().get_image()
	var path := OS.get_environment("TIANSHU_SHOT")
	var err := img.save_png(path)
	print("[shot] ", path, " err=", err)
	get_tree().quit()