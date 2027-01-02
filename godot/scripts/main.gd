extends Control
## 主菜单 + 自检入口（--selftest）

var _status: Label
var _btn_continue: Button
var _new_confirm := false


func _ready() -> void:
	if OS.get_environment("TIANSHU_OPEN_MAP") == "1":
		get_tree().change_scene_to_file.call_deferred("res://scenes/map2d.tscn")
		return
	if OS.get_environment("TIANSHU_AUTOPLAY") == "1" or OS.get_cmdline_user_args().has("--autoplay") or OS.get_cmdline_args().has("--autoplay"):
		GameState.reset()
		GameState.node_id = GameData.start_node()
		GameState.shot_index = 0
		get_tree().change_scene_to_file("res://scenes/story.tscn")
		return
	var seed_b := OS.get_environment("TIANSHU_SEED_BONDS")
	if seed_b != "":
		for k in GameState.bonds.keys():
			GameState.bonds[k] = int(seed_b)
	if _want_selftest():
		_run_selftest()
		return
	_build_ui()
	if OS.get_environment("TIANSHU_SHOT") != "":
		_shot_and_quit()


func _want_selftest() -> bool:
	return OS.get_cmdline_user_args().has("--selftest") or OS.get_cmdline_args().has("--selftest")


func _run_selftest() -> void:
	var ok := true
	print("[selftest] GameData.loaded = ", GameData.loaded)
	print("[selftest] nodes = ", GameData.nodes.size(), " places = ", GameData.places.size(),
		" bonds = ", GameData.bonds.size(), " items = ", GameData.items.size(),
		" quizzes = ", GameData.quizzes.size())
	if GameData.nodes.size() != 21: ok = false
	if GameData.places.size() != 9: ok = false

	GameState.reset()
	GameState.apply({"cash": 15, "cha": 10, "bondAll": 3, "item": "badge", "flags": ["街面情报"]})
	print("[selftest] after apply: cash=", GameState.cash, " cha=", GameState.cha,
		" bonds.fang=", GameState.bonds.get("fang", -1), " items=", GameState.items,
		" flags=", GameState.flags)
	if GameState.cash != 15 or GameState.cha != 10: ok = false
	if not GameState.items.has("badge"): ok = false
	if int(GameState.bonds.get("fang", -1)) != 3: ok = false

	GameState.node_id = "intro"
	GameState.day = 2
	GameState.per = 1
	Contacts.reset()
	var cid := str(Contacts.order[0])
	Contacts.choose_reply(cid, 0)   # 发一条、留两条待送达，验证联系人段也能存读
	var c_msgs := Contacts.messages(cid).size()
	if not SaveSystem.save_game():
		ok = false
	GameState.reset()
	if not SaveSystem.load_game():
		ok = false
	print("[selftest] after reload: cash=", GameState.cash, " node=", GameState.node_id,
		" day=", GameState.day, " per=", GameState.per)
	if GameState.cash != 15 or GameState.node_id != "intro" or GameState.day != 2: ok = false
	print("[selftest] contacts after reload: msgs=", Contacts.messages(cid).size(), " expect=", c_msgs,
		" pending=", Contacts.has_pending(cid))
	if Contacts.messages(cid).size() != c_msgs or not Contacts.has_pending(cid): ok = false
	Contacts.reset()

	# 每个节点必须有镜头与选项
	for id in GameData.nodes.keys():
		var n: Dictionary = GameData.nodes[id]
		if not n.has("shots") or (n["shots"] as Array).size() == 0:
			printerr("[selftest] 节点缺镜头: ", id); ok = false
		if not n.has("inter"):
			printerr("[selftest] 节点缺 inter: ", id); ok = false

	print("[selftest] RESULT = ", "PASS" if ok else "FAIL")
	get_tree().quit(0 if ok else 1)


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.05, 0.07)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 20)
	box.custom_minimum_size = Vector2(420, 0)
	box.position = Vector2(0, 0)
	add_child(box)

	var title := Label.new()
	title.text = "天枢原型 · 重启人生"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	box.add_child(title)

	var sub := Label.new()
	sub.text = "Godot 迁移版 · 主线 + 全部玩法 + 外围系统"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.modulate = Color(0.75, 0.8, 0.85)
	box.add_child(sub)

	var b_new := Button.new()
	b_new.text = "新游戏"
	b_new.pressed.connect(_on_new_game)
	box.add_child(b_new)

	_btn_continue = Button.new()
	_btn_continue.text = "继续游戏"
	var info := SaveSystem.peek_info()
	if not info.is_empty():
		_btn_continue.text = "继续游戏（Day %d · 已完成 %d 节点 · 成就 %d）" % [
			int(info["day"]), int(info["done"]), int(info["achv"])]
	# 以「能不能读」为准：损坏的存档不让点继续，去存档页删除或从备份恢复
	_btn_continue.disabled = info.is_empty()
	_btn_continue.pressed.connect(_on_continue)
	box.add_child(_btn_continue)

	var b_verify := Button.new()
	b_verify.text = "验收清单"
	b_verify.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/verify.tscn"))
	box.add_child(b_verify)

	var b_panel := Button.new()
	b_panel.text = "状态面板"
	b_panel.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/panel.tscn"))
	box.add_child(b_panel)

	var b_rpg := Button.new()
	b_rpg.text = "角色 / 装备"
	b_rpg.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/character.tscn"))
	box.add_child(b_rpg)

	var b_contacts := Button.new()
	b_contacts.text = "联系人"
	b_contacts.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/contacts.tscn"))
	box.add_child(b_contacts)

	var b_romance := Button.new()
	b_romance.text = "恋爱"
	b_romance.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/romance.tscn"))
	box.add_child(b_romance)

	var b_wishes := Button.new()
	b_wishes.text = "心愿"
	b_wishes.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/wishes.tscn"))
	box.add_child(b_wishes)

	var b_save := Button.new()
	b_save.text = "存档"
	b_save.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/save.tscn"))
	box.add_child(b_save)

	var b_set := Button.new()
	b_set.text = "设置"
	b_set.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/settings.tscn"))
	box.add_child(b_set)

	var b_quit := Button.new()
	b_quit.text = "退出"
	b_quit.pressed.connect(func(): get_tree().quit())
	box.add_child(b_quit)

	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.modulate = Color(0.6, 0.68, 0.72)
	_status.text = "数据：%d 节点 / %d 地点 / %d 羁绊" % [
		GameData.nodes.size(), GameData.places.size(), GameData.bonds.size()]
	box.add_child(_status)
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	box.position = (get_viewport_rect().size - box.size) * 0.5


func _on_new_game() -> void:
	# 已有存档时二次确认，避免误覆盖
	if SaveSystem.has_save() and not _new_confirm:
		_new_confirm = true
		_status.text = "已有存档：再点一次「新游戏」将覆盖（继续游戏可保留进度）"
		return
	GameState.reset()
	GameState.node_id = GameData.start_node()
	GameState.shot_index = 0
	RPG.reset()
	Contacts.reset()
	get_tree().change_scene_to_file("res://scenes/story.tscn")


func _on_continue() -> void:
	if SaveSystem.load_game():
		if GameState.node_id == "":
			get_tree().change_scene_to_file("res://scenes/map2d.tscn")
		else:
			get_tree().change_scene_to_file("res://scenes/story.tscn")

func _shot_and_quit() -> void:
	await get_tree().create_timer(1.0).timeout
	var img := get_viewport().get_texture().get_image()
	var path := OS.get_environment("TIANSHU_SHOT")
	var err := img.save_png(path)
	print("[shot] ", path, " err=", err)
	get_tree().quit()
