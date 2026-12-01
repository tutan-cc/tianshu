extends Control
## 煮面（cook）：三段火候，每段指针进入区间时按空格/点击
## 全中 perfect；中 2 段 miss（按节点数据只有 perfect / miss / skip 三档）

const STEPS := ["下料", "火候", "起锅"]

var _inter: Dictionary = {}
var _step := 0
var _hits := 0
var _t := 0.0
var _dir := 1.0
var _done := false
var _autoplay := false
var _waiting := false

var _track: Control
var _label: Label
var _hint: Label


func _ready() -> void:
	_autoplay = OS.get_environment("TIANSHU_AUTOPLAY") == "1"
	var node: Dictionary = GameData.node(GameState.node_id)
	_inter = node.get("inter", {})
	_build()


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.09, 0.06, 0.05)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var title := Label.new()
	title.text = str(_inter.get("title", "给陈果煮一碗面"))
	title.position = Vector2(48, 34)
	title.add_theme_font_size_override("font_size", 26)
	add_child(title)

	_hint = Label.new()
	_hint.text = "按 空格 / 点击：在指针进入发亮区间时操作"
	_hint.position = Vector2(48, 78)
	_hint.modulate = Color(0.75, 0.8, 0.85)
	add_child(_hint)

	_track = Control.new()
	_track.position = Vector2(48, 190)
	_track.size = Vector2(820, 90)
	_track.draw.connect(_draw_track)
	add_child(_track)

	_label = Label.new()
	_label.position = Vector2(48, 306)
	_label.add_theme_font_size_override("font_size", 22)
	add_child(_label)
	_refresh()


func _draw_track() -> void:
	var w := _track.size.x
	var h := _track.size.y
	_track.draw_rect(Rect2(0, h * 0.32, w, h * 0.36), Color(0.18, 0.14, 0.12))
	var zone_x := w * 0.5 - w * 0.09
	_track.draw_rect(Rect2(zone_x, h * 0.26, w * 0.18, h * 0.48), Color(0.95, 0.62, 0.30, 0.6))
	_track.draw_rect(Rect2(w * _t - 3, h * 0.14, 6, h * 0.72), Color(0.95, 0.92, 0.8))


func _refresh() -> void:
	_label.text = "第 %d / 3 步 · %s · 已成功 %d" % [mini(_step + 1, 3), STEPS[mini(_step, 2)], _hits]
	_track.queue_redraw()


func _process(delta: float) -> void:
	if _done:
		return
	_t += _dir * 1.25 * delta
	if _t > 1.0:
		_t = 1.0; _dir = -1.0
	elif _t < 0.0:
		_t = 0.0; _dir = 1.0
	_track.queue_redraw()
	if _autoplay and not _waiting and absf(_t - 0.5) < 0.05:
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
	if absf(_t - 0.5) <= 0.09:
		_hits += 1
		_hint.text = "「%s」正好" % STEPS[mini(_step, 2)]
	else:
		_hint.text = "「%s」有点过" % STEPS[mini(_step, 2)]
	_step += 1
	_waiting = false
	if _step >= 3:
		_finish(_hits >= 3)
		return
	_refresh()


func _finish(ok: bool) -> void:
	if _done:
		return
	_done = true
	var tier := "perfect" if ok else "miss"
	print("[cook] hits=%d/3 tier=%s" % [_hits, tier])
	GameState.apply(_inter.get(tier, {}))
	GameState.pending_after = true
	SaveSystem.save_game()
	await get_tree().create_timer(0.7 if not _autoplay else 0.2).timeout
	get_tree().change_scene_to_file("res://scenes/story.tscn")