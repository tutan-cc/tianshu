extends Control
## 计时 QTE：覆盖 qte（拳击，判定窄）与 dodge（追车，判定宽、次数多）
## 指针在轨道上往返，进入判定区时按空格/点击命中，三局定档

var _node: Dictionary = {}
var _inter: Dictionary = {}
var _kind := "qte"
var _rounds := 3
var _zone_half := 0.10
var _speed := 1.35
var _t := 0.0
var _dir := 1.0
var _hits := 0
var _done := false
var _autoplay := false
var _waiting := false

var _track: Control
var _label: Label
var _hint: Label


func _ready() -> void:
	_autoplay = OS.get_environment("TIANSHU_AUTOPLAY") == "1"
	_node = GameData.node(GameState.node_id)
	_inter = _node.get("inter", {})
	_kind = str(_inter.get("type", "qte"))
	if _kind == "dodge":
		_rounds = 4
		_zone_half = 0.18
		_speed = 1.05
	else:
		_rounds = 3
		_zone_half = 0.10
		_speed = 1.45
	_zone_half *= (1.0 + GameState.take_buff("window"))
	print("[buff] qte 判定半宽 %.3f" % _zone_half)
	_build()


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.06, 0.09)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var title := Label.new()
	title.text = str(_inter.get("title", "一记反击" if _kind == "qte" else "躲避"))
	title.position = Vector2(48, 36)
	title.add_theme_font_size_override("font_size", 30)
	add_child(title)

	_hint = Label.new()
	_hint.text = "指针进入发亮区间时按 空格 / 点击"
	_hint.position = Vector2(48, 78)
	_hint.modulate = Color(0.75, 0.8, 0.85)
	add_child(_hint)

	_track = Control.new()
	_track.position = Vector2(48, 200)
	_track.size = Vector2(880, 90)
	_track.draw.connect(_draw_track)
	add_child(_track)

	_label = Label.new()
	_label.position = Vector2(48, 320)
	_label.add_theme_font_size_override("font_size", 22)
	add_child(_label)
	_refresh()


func _draw_track() -> void:
	var w := _track.size.x
	var h := _track.size.y
	_track.draw_rect(Rect2(0, h * 0.30, w, h * 0.40), Color(0.16, 0.18, 0.22))
	var zone_x := w * 0.5 - w * _zone_half
	var zone_w := w * _zone_half * 2.0
	_track.draw_rect(Rect2(zone_x, h * 0.24, zone_w, h * 0.52), Color(0.25, 0.85, 0.55, 0.55))
	var mx := w * _t
	_track.draw_rect(Rect2(mx - 3, h * 0.12, 6, h * 0.76), Color(1, 0.85, 0.4))


func _refresh() -> void:
	_label.text = "第 %d / %d 次 · 已命中 %d" % [mini(_hits + 1, _rounds), _rounds, _hits]
	_track.queue_redraw()


func _process(delta: float) -> void:
	if _done:
		return
	_t += _dir * _speed * delta
	if _t > 1.0:
		_t = 1.0
		_dir = -1.0
	elif _t < 0.0:
		_t = 0.0
		_dir = 1.0
	_track.queue_redraw()
	if _autoplay and not _waiting and absf(_t - 0.5) < _zone_half * 0.5:
		_waiting = true
		_strike()


func _unhandled_input(event: InputEvent) -> void:
	if _done:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
		_strike()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_strike()


func _strike() -> void:
	if _done:
		return
	var hit := absf(_t - 0.5) <= _zone_half
	if hit:
		_hits += 1
		_hint.text = "命中！"
		_hint.modulate = Color(0.55, 0.95, 0.65)
	else:
		_hint.text = "偏了"
		_hint.modulate = Color(0.95, 0.55, 0.55)
	_waiting = false
	if _hits >= _rounds or _hits + (0 if hit else 1) >= _rounds + 1:
		_finish()
		return
	_refresh()


func _finish() -> void:
	if _done:
		return
	_done = true
	var tier := "miss"
	if _hits >= _rounds:
		tier = "perfect"
	elif _hits * 2 >= _rounds:
		tier = "ok"
	print("[qte] kind=%s hits=%d/%d tier=%s" % [_kind, _hits, _rounds, tier])
	if tier == "perfect":
		if _kind == "qte":
			GameState.metric("qte_perfect", true)
		else:
			GameState.metric("dodge_perfect", true)
	var fx: Dictionary = _inter.get(tier, {})
	GameState.apply(fx)
	if Sfx:
		Sfx.ok() if tier == "perfect" else Sfx.fail()
	GameState.pending_after = true
	SaveSystem.save_game()
	_label.text = "命中 %d/%d · %s" % [_hits, _rounds, tier]
	await get_tree().create_timer(0.7 if not _autoplay else 0.2).timeout
	get_tree().change_scene_to_file("res://scenes/story.tscn")