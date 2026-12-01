extends Control
## 结局回顾：列出所有 end 节点，显示达成状态与首句描述


const END_IMG := {
	"brawl": "brawl", "brawl2": "brawl2", "ktv": "ktv",
}


func _ready() -> void:
	if OS.get_environment("TIANSHU_LOADSAVE") == "1":
		SaveSystem.load_game()
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.05, 0.07)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.show_behind_parent = true
	add_child(bg)

	var title := Label.new()
	title.text = "结局回顾"
	title.position = Vector2(36, 22)
	title.add_theme_font_size_override("font_size", 26)
	add_child(title)

	var sub := Label.new()
	sub.text = "已达成 %d / %d 个结局" % [GameState.endings.size(), _ending_ids().size()]
	sub.position = Vector2(36, 58)
	sub.modulate = Color(0.75, 0.82, 0.85)
	add_child(sub)

	var y := 104.0
	for id in _ending_ids():
		var n: Dictionary = GameData.nodes[id]
		var got := GameState.endings.has(id)
		var card := PanelContainer.new()
		card.position = Vector2(36, y)
		card.custom_minimum_size = Vector2(1180, 168)
		add_child(card)
		var rowc := HBoxContainer.new()
		rowc.add_theme_constant_override("separation", 14)
		card.add_child(rowc)
		var img_key := str(END_IMG.get(id, ""))
		var ip := "res://art/bg/endings/end_%s.png" % img_key
		var thumb := TextureRect.new()
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		thumb.custom_minimum_size = Vector2(280, 150)
		if ResourceLoader.exists(ip):
			thumb.texture = load(ip) as Texture2D
			thumb.modulate = Color(1, 1, 1) if got else Color(0.35, 0.35, 0.38)
		rowc.add_child(thumb)
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 6)
		rowc.add_child(box)
		var head := Label.new()
		head.text = "%s ｜ %s ｜ %s" % ["✅" if got else "🔒", str(n.get("name", id)),
			str(GameData.places.get(str(n.get("loc", "")), {}).get("n", ""))]
		head.add_theme_font_size_override("font_size", 19)
		head.modulate = Color(0.95, 0.85, 0.5) if got else Color(0.55, 0.58, 0.62)
		box.add_child(head)
		var desc := Label.new()
		var shots: Array = n.get("shots", [])
		var first := ""
		if shots.size() > 0 and shots[0] is Dictionary:
			first = str((shots[0] as Dictionary).get("t", ""))
		desc.text = first if got else "尚未达成 —— 走到这条分支才能解锁"
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.custom_minimum_size = Vector2(1140, 0)
		desc.modulate = Color(0.82, 0.85, 0.88) if got else Color(0.45, 0.47, 0.5)
		box.add_child(desc)
		y += 184.0

	var back := Button.new()
	back.text = "返回面板"
	back.position = Vector2(36, 660)
	back.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/panel.tscn"))
	add_child(back)

	if OS.get_environment("TIANSHU_SHOT") != "":
		_shot_and_quit()


func _ending_ids() -> Array:
	var out: Array = []
	for id in GameData.nodes.keys():
		if bool(GameData.nodes[id].get("end", false)):
			out.append(id)
	return out


func _shot_and_quit() -> void:
	await get_tree().create_timer(1.2).timeout
	var img := get_viewport().get_texture().get_image()
	var path := OS.get_environment("TIANSHU_SHOT")
	var err := img.save_png(path)
	print("[shot] ", path, " err=", err)
	get_tree().quit()