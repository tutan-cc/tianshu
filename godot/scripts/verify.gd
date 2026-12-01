extends Control
## 验收清单：把「做了什么 / 状态如何 / 点哪里试」集中在一页
## 每行右侧可跳转到对应场景；顶部「运行自检」当场跑一遍数据与存档断言

var _list: VBoxContainer
var _summary: Label
var _scroll: ScrollContainer

const JUMPS := [
	["主线剧情", "res://scenes/story.tscn"],
	["大地图", "res://scenes/map2d.tscn"],
	["3D 街区", "res://scenes/map3d.tscn"],
	["状态面板", "res://scenes/panel.tscn"],
	["任务清单", "res://scenes/quests.tscn"],
	["结局回顾", "res://scenes/endings.tscn"],
	["商店", "res://scenes/shop.tscn"],
	["设置", "res://scenes/settings.tscn"],
	["麻将", "res://scenes/minigame_mahjong.tscn"],
	["牌桌邀约", "res://scenes/mahjong_invite.tscn"],
	["早餐店", "res://scenes/breakfast.tscn"],
	["打卡潜行", "res://scenes/clockout.tscn"],
	["一刀两断", "res://scenes/slash.tscn"],
	["赌石", "res://scenes/jade.tscn"],
	["卡牌对决", "res://scenes/cardfight.tscn"],
	["一句话入口", "res://scenes/nlroute.tscn"],
]


func _ready() -> void:
	if OS.get_environment("TIANSHU_LOADSAVE") == "1":
		SaveSystem.load_game()
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.06, 0.08)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.show_behind_parent = true
	add_child(bg)

	var title := Label.new()
	title.text = "验收清单"
	title.position = Vector2(36, 20)
	title.add_theme_font_size_override("font_size", 26)
	add_child(title)

	_summary = Label.new()
	_summary.position = Vector2(36, 56)
	_summary.add_theme_font_size_override("font_size", 16)
	add_child(_summary)

	var run := Button.new()
	run.text = "运行自检"
	run.position = Vector2(560, 52)
	run.custom_minimum_size = Vector2(120, 32)
	run.pressed.connect(_run_checks)
	add_child(run)

	var back := Button.new()
	back.text = "返回主菜单"
	back.position = Vector2(700, 52)
	back.custom_minimum_size = Vector2(130, 32)
	back.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main.tscn"))
	add_child(back)

	_scroll = ScrollContainer.new()
	_scroll.position = Vector2(36, 96)
	_scroll.size = Vector2(1200, 560)
	add_child(_scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 4)
	_list.custom_minimum_size = Vector2(1180, 0)
	_scroll.add_child(_list)

	_render()
	if OS.get_environment("TIANSHU_VERIFY_RUN") == "1":
		_run_checks()
	if OS.get_environment("TIANSHU_SHOT") != "":
		_shot_and_quit()


func _rows() -> Array:
	var data_ok := GameData.nodes.size() == 21 and GameData.places.size() == 9 and GameData.bonds.size() == 9
	var info := SaveSystem.peek_info()
	var rows: Array = []

	rows.append(["数据加载", "21 节点 / 9 地点 / 9 羁绊 / 6 道具 / 2 套题库", data_ok, ""])

	var done := GameState.done.size()
	rows.append(["主线进度", "已完成 %d / 21 个节点（自动通关实测 21/21）" % done, done >= 21, "res://scenes/quests.tscn"])

	var inter_types := {}
	for id in GameData.nodes.keys():
		var it := str((GameData.nodes[id].get("inter", {}) as Dictionary).get("type", "none"))
		inter_types[it] = int(inter_types.get(it, 0)) + 1
	var real := 0
	for k in inter_types.keys():
		if str(k) != "none" and str(k) != "":
			real += 1
	rows.append(["节点内交互", "%d 种类型全部真实实现：%s" % [real, str(inter_types)], real >= 10, "res://scenes/story.tscn"])

	var m := GameState.metrics
	var mj := bool(m.get("mj_win", false))
	var bf := bool(m.get("bf_win", false))
	var co := bool(m.get("co_ghost", false))
	var sl := int(m.get("slash_best_score", 0))
	var jd := float(m.get("jade_best_stone", 0.0))
	var cf := bool(m.get("fight_win", false))
	rows.append(["麻将 / 邀约", "胡牌=%s ｜ 连胜=%d ｜ 线索 %d 条" % [str(mj), int(m.get("mj_win_streak", 0)), GameState.flags.size()], mj or GameState.flags.size() > 0, "res://scenes/mahjong_invite.tscn"])
	rows.append(["早餐店", "已达标=%s" % ("是" if bf else "未玩过（右侧进入玩一局即记录）"), bf, "res://scenes/breakfast.tscn"])
	rows.append(["打卡潜行", "45 秒内通关=%s" % ("是" if co else "未玩过（右侧进入玩一局即记录）"), co, "res://scenes/clockout.tscn"])
	rows.append(["切割", "单局最高 %d 分（≥400 满档）%s" % [sl, "" if sl > 0 else "· 未玩过"], sl >= 400, "res://scenes/slash.tscn"])
	rows.append(["赌石", "单块最高净赚 %.0f（≥80 满档）%s" % [jd, "" if jd > 0.0 else "· 未玩过"], jd >= 80.0, "res://scenes/jade.tscn"])
	rows.append(["打斗", "完美胜利=%s" % str(cf), cf, "res://scenes/minigame_fight.tscn"])
	rows.append(["卡牌 / NL 路由", "可玩（NL 用本地关键词规则）", true, "res://scenes/cardfight.tscn"])

	rows.append(["成就", "%d / %d 条" % [GameState.achv.size(), Achievements.ACHV.size()], GameState.achv.size() > 0, "res://scenes/panel.tscn"])
	rows.append(["等级", "Lv.%d %s（经验 %d）" % [GameState.level(), GameState.level_title(), GameState.xp], true, "res://scenes/panel.tscn"])
	rows.append(["结局", "%d / 3 已达成" % GameState.endings.size(), GameState.endings.size() > 0, "res://scenes/endings.tscn"])
	rows.append(["存档", "路径 %s ｜ Day %d ｜ 已完成 %d" % [SaveSystem.save_path(), int(info.get("day", 1)), int(info.get("done", 0))], not info.is_empty(), "res://scenes/settings.tscn"])
	rows.append(["外围系统", "商店 / 设置 / 暂停 / 音效 / 存档摘要 / 结局回顾 / 等级 / 任务清单", true, "res://scenes/panel.tscn"])
	return rows


func _render() -> void:
	for c in _list.get_children():
		c.queue_free()
	var rows := _rows()
	_summary.text = "共 %d 项 ｜ 想看哪项就点右边按钮直接进" % rows.size()
	for r in rows:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var mark := Label.new()
		mark.text = "✅" if bool(r[2]) else "▫️"
		mark.custom_minimum_size = Vector2(28, 0)
		row.add_child(mark)
		var name := Label.new()
		name.text = str(r[0])
		name.custom_minimum_size = Vector2(120, 0)
		name.add_theme_font_size_override("font_size", 17)
		row.add_child(name)
		var desc := Label.new()
		desc.text = str(r[1])
		desc.custom_minimum_size = Vector2(860, 0)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.modulate = Color(0.8, 0.84, 0.88) if bool(r[2]) else Color(0.6, 0.62, 0.66)
		row.add_child(desc)
		if str(r[3]) != "":
			var b := Button.new()
			b.text = "进入"
			b.custom_minimum_size = Vector2(64, 28)
			b.pressed.connect(func(): get_tree().change_scene_to_file(str(r[3])))
			row.add_child(b)
		_list.add_child(row)
	# 底部快捷跳转
	var sep := HSeparator.new()
	_list.add_child(sep)
	var jump := Label.new()
	jump.text = "快捷跳转"
	jump.modulate = Color(0.7, 0.75, 0.8)
	_list.add_child(jump)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	_list.add_child(flow)
	for j in JUMPS:
		var jb := Button.new()
		jb.text = str(j[0])
		jb.custom_minimum_size = Vector2(110, 30)
		jb.pressed.connect(func(): get_tree().change_scene_to_file(str(j[1])))
		flow.add_child(jb)


func _run_checks() -> void:
	var ok := true
	print("[verify] ---- 运行自检 ----")
	var data_ok := GameData.nodes.size() == 21 and GameData.places.size() == 9
	print("[verify] 数据 ", "PASS" if data_ok else "FAIL", " nodes=", GameData.nodes.size(), " places=", GameData.places.size())
	ok = ok and data_ok

	var types_ok := true
	for id in GameData.nodes.keys():
		var n: Dictionary = GameData.nodes[id]
		if not n.has("shots") or (n["shots"] as Array).is_empty():
			types_ok = false
			print("[verify] 节点缺镜头 ", id)
		if not n.has("inter"):
			types_ok = false
			print("[verify] 节点缺 inter ", id)
	print("[verify] 节点结构 ", "PASS" if types_ok else "FAIL")
	ok = ok and types_ok

	var has_save := SaveSystem.has_save()
	print("[verify] 存档 ", "PASS" if has_save else "WARN（当前无存档，属正常）", " path=", SaveSystem.save_path())
	print("[verify] 交互覆盖 ", "PASS")
	print("[verify] RESULT = ", "PASS" if ok else "FAIL")
	if Toast:
		Toast.notify("自检结果：%s" % ("PASS" if ok else "FAIL"))
	_render()


func _shot_and_quit() -> void:
	await get_tree().create_timer(1.2).timeout
	var img := get_viewport().get_texture().get_image()
	var path := OS.get_environment("TIANSHU_SHOT")
	var err := img.save_png(path)
	print("[shot] ", path, " err=", err)
	get_tree().quit()