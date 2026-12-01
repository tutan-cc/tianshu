extends Control
## 线路取证：把左侧三个端口按「颜色提示顺序」接到右侧对应端口

const ORDER := [2, 0, 1]

var _inter: Dictionary = {}
var _pick := -1
var _connected := 0
var _done := false
var _autoplay := false

var _status: Label
var _left: Array = []
var _right: Array = []


func _ready() -> void:
	_autoplay = OS.get_environment("TIANSHU_AUTOPLAY") == "1"
	var node: Dictionary = GameData.node(GameState.node_id)
	_inter = node.get("inter", {})
	_build()
	if _autoplay:
		_auto()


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
	title.text = "线路取证"
	title.position = Vector2(48, 34)
	title.add_theme_font_size_override("font_size", 28)
	add_child(title)

	_status = Label.new()
	_status.position = Vector2(48, 82)
	_status.add_theme_font_size_override("font_size", 18)
	add_child(_status)

	var colors := [Color(0.3, 0.8, 0.95), Color(0.95, 0.8, 0.35), Color(0.9, 0.45, 0.55)]
	for i in range(3):
		var lb := Button.new()
		lb.text = "端口 %d" % (i + 1)
		lb.custom_minimum_size = Vector2(170, 70)
		lb.position = Vector2(48, 150 + i * 96)
		lb.add_theme_color_override("font_color", colors[i])
		lb.pressed.connect(_on_left.bind(i))
		add_child(lb)
		_left.append(lb)
	for i in range(3):
		var j: int = int(ORDER[i])
		var rb := Button.new()
		rb.text = "接口 %s" % String.chr(65 + j)
		rb.custom_minimum_size = Vector2(170, 70)
		rb.position = Vector2(620, 150 + i * 96)
		rb.add_theme_color_override("font_color", colors[j])
		rb.pressed.connect(_on_right.bind(j))
		add_child(rb)
		_right.append(rb)


func _on_left(i: int) -> void:
	if _done:
		return
	_pick = i
	_status.text = "已选端口 %d，请选择对应接口" % (i + 1)


func _on_right(j: int) -> void:
	if _done or _pick < 0:
		return
	if j == _pick:
		_connected += 1
		_left[_pick].disabled = true
		_status.text = "接通 %d/3" % _connected
		_pick = -1
		if _connected >= 3:
			_finish(true)
	else:
		_status.text = "接错线了"
		_finish(false)


func _auto() -> void:
	await get_tree().create_timer(0.15).timeout
	for i in range(3):
		_on_left(i)
		_on_right(i)
		await get_tree().create_timer(0.05).timeout


func _finish(ok: bool) -> void:
	if _done:
		return
	_done = true
	var tier := "perfect" if ok else "miss"
	print("[circuit] ok=%s tier=%s" % [ok, tier])
	if ok:
		GameState.metric("circuit_perfect", true)
	GameState.apply(_inter.get(tier, {}))
	GameState.pending_after = true
	SaveSystem.save_game()
	await get_tree().create_timer(0.6 if not _autoplay else 0.2).timeout
	get_tree().change_scene_to_file("res://scenes/story.tscn")