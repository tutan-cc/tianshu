extends CanvasLayer
## 全局暂停菜单：ESC 打开（继续 / 设置 / 返回主菜单）

var _root: Control
var _open := false

const ALLOWED := ["story", "map2d", "map3d", "minigame_", "breakfast", "clockout", "slash", "jade", "cardfight", "mahjong"]


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	box.add_theme_constant_override("separation", 14)
	box.custom_minimum_size = Vector2(260, 0)
	_root.add_child(box)

	var title := Label.new()
	title.text = "暂 停"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	box.add_child(title)

	for pair in [["继续", "resume"], ["设置", "settings"], ["返回主菜单", "menu"]]:
		var b := Button.new()
		b.text = str(pair[0])
		b.custom_minimum_size = Vector2(240, 42)
		b.pressed.connect(_on_action.bind(str(pair[1])))
		box.add_child(b)

	if OS.get_environment("TIANSHU_PAUSE_TEST") == "1":
		_test()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if _in_game():
			_toggle()


func _in_game() -> bool:
	var cs := get_tree().current_scene
	if cs == null:
		return false
	var base := cs.scene_file_path.get_file().get_basename()
	for k in ALLOWED:
		if base.begins_with(str(k)):
			return true
	return false


func _toggle() -> void:
	_open = not _open
	_root.visible = _open
	get_tree().paused = _open


func _on_action(what: String) -> void:
	match what:
		"resume":
			_toggle()
		"settings":
			_open = false
			_root.visible = false
			get_tree().paused = false
			get_tree().change_scene_to_file("res://scenes/settings.tscn")
		"menu":
			_open = false
			_root.visible = false
			get_tree().paused = false
			get_tree().change_scene_to_file("res://scenes/main.tscn")


func _test() -> void:
	await get_tree().create_timer(0.6).timeout
	print("[pause-test] in_game=", _in_game())
	_toggle()
	print("[pause-test] open=", _open, " paused=", get_tree().paused)
	await get_tree().create_timer(0.3).timeout
	_toggle()
	print("[pause-test] 关闭后 paused=", get_tree().paused)
	print("[pause-test] RESULT = ", "PASS" if not get_tree().paused else "FAIL")
	get_tree().quit(0)