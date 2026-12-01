extends Control
## 一刀两断（slash）：水果抛起 → 拖拽切割（需滑动速度阈值）→ 连击 / 炸弹
## 经典模式：45 秒，掉果扣命 3 次结束

const DURATION := 45.0
const LIVES := 3
const MIN_SPEED := 900.0
const GRAVITY := 900.0

var _fruits: Array = []
var _spawn_t := 0.0
var _elapsed := 0.0
var _score := 0
var _combo := 0
var _best_combo := 0
var _lives := LIVES
var _cuts := 0
var _bombs_hit := 0
var _done := false
var _autoplay := false
var _seed := 2026

var _drag_last := Vector2.INF
var _drag_t := 0.0
var _slash_fx: Array = []


func _ready() -> void:
	_autoplay = OS.get_environment("TIANSHU_AUTOPLAY") == "1"
	var bg := TextureRect.new()
	bg.texture = load("res://art/bg/minigames/slash_bg.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.show_behind_parent = true
	add_child(bg)
	var _shade := ColorRect.new()
	_shade.color = Color(0, 0, 0, 0.42)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_shade)
	if OS.get_environment("TIANSHU_SHOT") != "":
		_shot_and_quit()


func _rnd() -> float:
	_seed = (_seed * 1103515245 + 12345) & 0x7fffffff
	return float(_seed % 10000) / 10000.0


func _process(delta: float) -> void:
	if _done:
		return
	_elapsed += delta
	_spawn_t -= delta
	if _spawn_t <= 0.0:
		_spawn()
		_spawn_t = 0.62
	# 物理
	for i in range(_fruits.size() - 1, -1, -1):
		var f: Dictionary = _fruits[i]
		var p: Vector2 = f["pos"]
		var v: Vector2 = f["vel"]
		v.y += GRAVITY * delta
		p += v * delta
		f["pos"] = p
		f["vel"] = v
		if p.y > size.y + 80.0:
			if not bool(f["boom"]) and not bool(f["cut"]):
				_lives -= 1
				_combo = 0
			_fruits.remove_at(i)
	# 拖尾淡出
	for i in range(_slash_fx.size() - 1, -1, -1):
		var fx: Dictionary = _slash_fx[i]
		fx["life"] = float(fx["life"]) - delta
		if float(fx["life"]) <= 0.0:
			_slash_fx.remove_at(i)
	if _lives <= 0 or _elapsed >= DURATION:
		_finish()
		return
	if _autoplay:
		_autoplay_swipe()
	queue_redraw()


func _spawn() -> void:
	var boom := _rnd() < 0.14
	var x := 120.0 + _rnd() * maxf(size.x - 240.0, 200.0)
	var vy := -760.0 - _rnd() * 180.0
	var vx := (0.5 - _rnd()) * 220.0
	_fruits.append({
		"pos": Vector2(x, size.y + 40.0),
		"vel": Vector2(vx, vy),
		"r": 26.0 if boom else 30.0,
		"boom": boom,
		"cut": false,
	})


func _draw() -> void:
	for f in _fruits:
		var p: Vector2 = f["pos"]
		var r: float = f["r"]
		if bool(f["boom"]):
			draw_circle(p, r, Color(0.20, 0.20, 0.22))
			draw_circle(p, r * 0.6, Color(0.85, 0.30, 0.25))
		else:
			draw_circle(p, r, Color(0.95, 0.55, 0.25))
			draw_circle(p - Vector2(r * 0.3, r * 0.3), r * 0.35, Color(1.0, 0.82, 0.45))
	for fx in _slash_fx:
		var a: Vector2 = fx["a"]
		var b: Vector2 = fx["b"]
		var alpha := clampf(float(fx["life"]) / 0.25, 0.0, 1.0)
		draw_line(a, b, Color(1, 1, 1, alpha), 4.0)
	# HUD
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(28, 40), "得分 %d ｜ 连击 %d ｜ 命 %d ｜ 时间 %d" % [
		_score, _combo, _lives, int(maxf(DURATION - _elapsed, 0.0))], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.95, 0.95, 0.9))
	draw_string(font, Vector2(28, 72), "按住左键划过水果（要快），别切到炸弹", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.7, 0.75, 0.8))


func _gui_input(event: InputEvent) -> void:
	if _done:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			_drag_last = mb.position
			_drag_t = 0.0
		else:
			_drag_last = Vector2.INF
	elif event is InputEventMouseMotion and _drag_last != Vector2.INF:
		var ev := event as InputEventMouseMotion
		var now: Vector2 = ev.position
		var dist: float = now.distance_to(_drag_last)
		var speed: float = dist / maxf(get_process_delta_time(), 0.0001)
		if speed >= MIN_SPEED and dist > 6.0:
			_try_cut(_drag_last, now)
			_slash_fx.append({"a": _drag_last, "b": now, "life": 0.25})
		_drag_last = now


func _autoplay_swipe() -> void:
	for f in _fruits:
		if bool(f["cut"]):
			continue
		var p: Vector2 = f["pos"]
		if bool(f["boom"]):
			continue
		# 模拟一次快速划过
		_try_cut(p - Vector2(60, 0), p + Vector2(60, 0))
		_slash_fx.append({"a": p - Vector2(60, 0), "b": p + Vector2(60, 0), "life": 0.25})


func _try_cut(a: Vector2, b: Vector2) -> void:
	for f in _fruits:
		if bool(f["cut"]):
			continue
		var p: Vector2 = f["pos"]
		var r: float = f["r"]
		if _dist_point_seg(p, a, b) <= r:
			f["cut"] = true
			if bool(f["boom"]):
				_bombs_hit += 1
				_combo = 0
				_score = maxi(_score - 30, 0)
			else:
				_combo += 1
				_best_combo = maxi(_best_combo, _combo)
				_cuts += 1
				_score += 10 + _combo * 2


func _dist_point_seg(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var len2 := ab.length_squared()
	if len2 < 0.0001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / len2, 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _finish() -> void:
	if _done:
		return
	_done = true
	var tier := "miss"
	if _score >= 260:
		tier = "perfect"
	elif _score >= 120:
		tier = "ok"
	GameState.metric("slash_best_score", maxi(int(GameState.metrics.get("slash_best_score", 0)), _score))
	GameState.metric("slash_best_combo", maxi(int(GameState.metrics.get("slash_best_combo", 0)), _best_combo))
	print("[slash] score=%d cuts=%d best_combo=%d bombs=%d lives=%d tier=%s" % [
		_score, _cuts, _best_combo, _bombs_hit, _lives, tier])
	match tier:
		"perfect": GameState.apply({"phy": 8, "cha": 4})
		"ok": GameState.apply({"phy": 4, "cha": 2})
		_: GameState.apply({"phy": 1})
	SaveSystem.save_game()
	await get_tree().create_timer(1.0 if not _autoplay else 0.2).timeout
	get_tree().change_scene_to_file("res://scenes/map2d.tscn")


func _shot_and_quit() -> void:
	await get_tree().create_timer(2.2).timeout
	var img := get_viewport().get_texture().get_image()
	var path := OS.get_environment("TIANSHU_SHOT")
	var err := img.save_png(path)
	print("[shot] ", path, " err=", err, " ", img.get_width(), "x", img.get_height())
	get_tree().quit()