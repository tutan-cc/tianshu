extends Control
## 任务清单（对应网页版侧栏「任 务」）：21 个节点的日期/时段/地点/状态

var _scroll: ScrollContainer
var _list: VBoxContainer


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.06, 0.08)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.show_behind_parent = true
	add_child(bg)
	var title := Label.new()
	title.text = "任务清单"
	title.position = Vector2(36, 22)
	title.add_theme_font_size_override("font_size", 26)
	add_child(title)
	var done := GameState.done.size()
	var sub := Label.new()
	sub.text = "已完成 %d / %d ｜ Lv.%d %s ｜ Day %d" % [
		done, GameData.nodes.size(), GameState.level(), GameState.level_title(), GameState.day]
	sub.position = Vector2(36, 58)
	sub.modulate = Color(0.75, 0.82, 0.85)
	add_child(sub)

	_scroll = ScrollContainer.new()
	_scroll.position = Vector2(36, 96)
	_scroll.size = Vector2(900, 580)
	add_child(_scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	_list.custom_minimum_size = Vector2(880, 0)
	_scroll.add_child(_list)

	var avail := GameData.available_ids(GameState.done)
	for id in GameData.nodes.keys():
		var n: Dictionary = GameData.nodes[id]
		var loc := str(n.get("loc", ""))
		var pname := ""
		if GameData.places.has(loc):
			pname = str(GameData.places[loc].get("n", ""))
		var per := ""
		var per_i := int(n.get("per", 0))
		if per_i >= 0 and per_i < GameData.per.size():
			per = str(GameData.per[per_i])
		var state := "未解锁"
		var color := Color(0.5, 0.53, 0.58)
		if GameState.done.has(id):
			state = "已完成"
			color = Color(0.45, 0.75, 0.55)
		elif avail.has(id):
			state = "可前往"
			color = Color(0.98, 0.85, 0.45)
		var row := Label.new()
		row.text = "Day %-2d · %s ｜ %-6s ｜ %s ｜ %s" % [
			int(n.get("day", 1)), per, pname, str(n.get("name", id)), state]
		row.modulate = color
		_list.add_child(row)

	if OS.get_environment("TIANSHU_SHOT") != "":
		_shot_and_quit()

	var back := Button.new()
	back.text = "返回地图"
	back.position = Vector2(36, 690)
	back.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/map2d.tscn"))
	add_child(back)

func _shot_and_quit() -> void:
	await get_tree().create_timer(1.2).timeout
	var img := get_viewport().get_texture().get_image()
	var path := OS.get_environment("TIANSHU_SHOT")
	var err := img.save_png(path)
	print("[shot] ", path, " err=", err)
	get_tree().quit()
