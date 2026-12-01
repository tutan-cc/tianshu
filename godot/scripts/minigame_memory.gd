extends Control
## 信号复原：先闪亮一段信号序列，再按同样顺序复现；错一次即结束

const SEQ := [0, 2, 3, 1, 2]

var _inter: Dictionary = {}
var _shown := false
var _idx := 0
var _done := false
var _autoplay := false
var _lit := -1

var _status: Label
var _pads: Array = []


func _ready() -> void:
	_autoplay = OS.get_environment("TIANSHU_AUTOPLAY") == "1"
	var node: Dictionary = GameData.node(GameState.node_id)
	_inter = node.get("inter", {})
	_build()
	_play_sequence()


func _build() -> void:
	var bg := TextureRect.new()
	bg.texture = load("res://art/bg/minigames/tech_bg.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.show_behind_parent = true
	add_child(bg)
	var _shade := ColorRect.new()
	_shade.color = Color(0, 0, 0, 0.42)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_shade)

	var title := Label.new()
	title.text = "信号复原"
	title.position = Vector2(48, 34)
	title.add_theme_font_size_override("font_size", 28)
	add_child(title)

	_status = Label.new()
	_status.position = Vector2(48, 82)
	_status.add_theme_font_size_override("font_size", 18)
	add_child(_status)

	var colors := [Color(0.25, 0.75, 0.95), Color(0.35, 0.9, 0.55), Color(0.95, 0.75, 0.3), Color(0.9, 0.4, 0.5)]
	for i in range(4):
		var b := Button.new()
		b.text = str(i + 1)
		b.custom_minimum_size = Vector2(150, 150)
		b.position = Vector2(48 + (i % 2) * 170, 160 + (i / 2) * 170)
		b.add_theme_color_override("font_color", colors[i])
		b.pressed.connect(_on_pad.bind(i))
		add_child(b)
		_pads.append(b)


func _play_sequence() -> void:
	await get_tree().create_timer(0.4).timeout
	for i in SEQ:
		_lit = int(i)
		_status.text = "注意信号 #%d" % (i + 1)
		await get_tree().create_timer(0.42).timeout
		_lit = -1
		_status.text = "…"
		await get_tree().create_timer(0.22).timeout
	_shown = true
	_status.text = "轮到你了：按顺序点 1-4"
	if _autoplay:
		await get_tree().create_timer(0.15).timeout
		for i in SEQ:
			_on_pad(int(i))
			await get_tree().create_timer(0.08).timeout


func _on_pad(i: int) -> void:
	if not _shown or _done:
		return
	if i == int(SEQ[_idx]):
		_idx += 1
		_status.text = "对了 %d/%d" % [_idx, SEQ.size()]
		if _idx >= SEQ.size():
			_finish(true)
	else:
		_status.text = "错了（应为 #%d）" % (int(SEQ[_idx]) + 1)
		_finish(false)


func _finish(ok: bool) -> void:
	if _done:
		return
	_done = true
	var tier := "perfect" if ok else "miss"
	print("[memory] ok=%s tier=%s" % [ok, tier])
	if ok:
		GameState.metric("memory_perfect", true)
	GameState.apply(_inter.get(tier, {}))
	GameState.pending_after = true
	SaveSystem.save_game()
	await get_tree().create_timer(0.6 if not _autoplay else 0.2).timeout
	get_tree().change_scene_to_file("res://scenes/story.tscn")