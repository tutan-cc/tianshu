extends Control
## 枢纽：对应网页版"大地图"。列出已解锁的剧情节点，点击进入剧情。

var _autoplay := false
var _auto_done := false

func _ready() -> void:
	_autoplay = OS.get_environment("TIANSHU_AUTOPLAY") == "1" or OS.get_cmdline_args().has("--autoplay")
	_build()

func available_ids() -> Array:
	return GameData.available_ids(GameState.done)

func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.06, 0.08)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var title := Label.new()
	title.text = "天枢原型 · 城市枢纽"
	title.add_theme_font_size_override("font_size", 30)
	title.position = Vector2(40, 28)
	add_child(title)

	var per_name := ""
	if GameState.per >= 0 and GameState.per < GameData.per.size():
		per_name = str(GameData.per[GameState.per])
	var meta := Label.new()
	meta.text = "Day %d · %s ｜ 财富 %d · 魅力 %d · 体魄 %d · 智慧 %d ｜ 已完成 %d" % [
		GameState.day, per_name, GameState.cash, GameState.cha, GameState.phy,
		GameState.intel, GameState.done.size()]
	meta.position = Vector2(40, 70)
	meta.modulate = Color(0.75, 0.82, 0.85)
	add_child(meta)

	var list := VBoxContainer.new()
	list.position = Vector2(40, 120)
	list.add_theme_constant_override("separation", 10)
	add_child(list)

	var avail := available_ids()
	if avail.is_empty():
		var l := Label.new()
		l.text = "当前没有可前往的地点（全部完成或前置未满足）"
		list.add_child(l)
	for id in avail:
		var n: Dictionary = GameData.nodes[id]
		var loc := str(n.get("loc", ""))
		var pname := ""
		if GameData.places.has(loc):
			pname = str(GameData.places[loc].get("n", ""))
		var b := Button.new()
		b.text = "%s ｜ %s · Day %d" % [pname, str(n.get("name", id)), int(n.get("day", 1))]
		b.custom_minimum_size = Vector2(560, 0)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(_on_pick.bind(id))
		list.add_child(b)

	if _autoplay and not _auto_done:
		_auto_done = true
		call_deferred("_auto_pick")

func _auto_pick() -> void:
	var avail := available_ids()
	if avail.is_empty():
		print("[autoplay] 枢纽没有可前往节点，结束")
		print("[autoplay] RESULT = PASS")
		get_tree().quit(0)
		return
	var pick := OS.get_environment("TIANSHU_AUTOPLAY_PICK")
	var id: String = str(avail[0])
	if pick == "last":
		id = str(avail[avail.size() - 1])
	print("[autoplay] hub -> ", id)
	_on_pick(id)

func _on_pick(id: String) -> void:
	GameState.node_id = id
	GameState.shot_index = 0
	get_tree().change_scene_to_file("res://scenes/story.tscn")