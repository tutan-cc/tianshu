extends Control
## 状态面板：玩法入口 / 羁绊 / 成就 三栏（对应网页版侧栏）

const BOND_FACE := {
	"fang": "fang", "su": "stud", "lin": "office", "wen": "stud", "lei": "office",
	"hong": "fang", "guo": "stud", "lu": "lu", "man": "office",
}

const ICON_MAP := {
	"麻将": "mahjong", "牌桌邀约": "mahjong", "早餐店": "breakfast", "打卡潜行": "clockout",
	"一刀两断": "slash", "赌石": "lottery", "卡牌对决": "fight", "一句话入口": "talk",
	"街角小店": "stock", "验收清单": "memory", "结局回顾": "stars", "设置": "tools", "大地图": "city",
}

const GAMES := [
	{"n": "麻将", "s": "res://scenes/minigame_mahjong.tscn"},
	{"n": "牌桌邀约", "s": "res://scenes/mahjong_invite.tscn"},
	{"n": "早餐店", "s": "res://scenes/breakfast.tscn"},
	{"n": "打卡潜行", "s": "res://scenes/clockout.tscn"},
	{"n": "一刀两断", "s": "res://scenes/slash.tscn"},
	{"n": "赌石", "s": "res://scenes/jade.tscn"},
	{"n": "卡牌对决", "s": "res://scenes/cardfight.tscn"},
	{"n": "一句话入口", "s": "res://scenes/nlroute.tscn"},
	{"n": "街角小店", "s": "res://scenes/shop.tscn"},
	{"n": "角色装备", "s": "res://scenes/character.tscn"},
	{"n": "联系人", "s": "res://scenes/contacts.tscn"},
	{"n": "验收清单", "s": "res://scenes/verify.tscn"},
	{"n": "结局回顾", "s": "res://scenes/endings.tscn"},
	{"n": "设置", "s": "res://scenes/settings.tscn"},
	{"n": "大地图", "s": "res://scenes/map2d.tscn"},
]

var _autoplay := false


func _ready() -> void:
	_autoplay = OS.get_environment("TIANSHU_AUTOPLAY") == "1"
	if OS.get_environment("TIANSHU_PANEL_LOADSAVE") == "1":
		SaveSystem.load_game()
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.06, 0.08)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.show_behind_parent = true
	add_child(bg)
	_build()
	if OS.get_environment("TIANSHU_SHOT") != "":
		_shot_and_quit()


func _build() -> void:
	var title := Label.new()
	title.text = "状态面板"
	title.position = Vector2(36, 22)
	title.add_theme_font_size_override("font_size", 26)
	add_child(title)

	var per_name := ""
	if GameState.per >= 0 and GameState.per < GameData.per.size():
		per_name = str(GameData.per[GameState.per])
	var sub := Label.new()
	sub.text = "Lv.%d %s（经验 %d）｜ Day %d · %s ｜ 财富 %d · 魅力 %d · 体魄 %d · 智慧 %d ｜ 线索 %d ｜ 成就 %s" % [
		GameState.level(), GameState.level_title(), GameState.xp, GameState.day, per_name, GameState.cash, GameState.cha, GameState.phy,
		GameState.intel, GameState.flags.size(), Achievements.progress_text()]
	sub.position = Vector2(36, 58)
	sub.modulate = Color(0.75, 0.82, 0.85)
	add_child(sub)

	# 左栏：玩法
	var sc1 := ScrollContainer.new()
	sc1.position = Vector2(36, 104)
	sc1.size = Vector2(210, 540)
	add_child(sc1)
	var col1 := VBoxContainer.new()
	col1.custom_minimum_size = Vector2(200, 0)
	col1.add_theme_constant_override("separation", 6)
	sc1.add_child(col1)
	var h1 := Label.new()
	h1.text = "玩 法"
	h1.add_theme_font_size_override("font_size", 18)
	col1.add_child(h1)
	for g in GAMES:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var key := str(ICON_MAP.get(str(g["n"]), ""))
		if key != "":
			var ip := "res://art/icons/game/%s.png" % key
			if ResourceLoader.exists(ip):
				var ic := TextureRect.new()
				ic.texture = load(ip) as Texture2D
				ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				ic.custom_minimum_size = Vector2(28, 28)
				ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				row.add_child(ic)
		var b := Button.new()
		b.text = str(g["n"])
		b.custom_minimum_size = Vector2(160, 38)
		b.pressed.connect(_enter.bind(str(g["s"])))
		row.add_child(b)
		col1.add_child(row)

	# 中栏：羁绊
	var col2 := VBoxContainer.new()
	col2.position = Vector2(260, 104)
	col2.add_theme_constant_override("separation", 6)
	add_child(col2)
	var h2 := Label.new()
	h2.text = "羁 绊"
	h2.add_theme_font_size_override("font_size", 18)
	col2.add_child(h2)
	for k in GameData.bonds.keys():
		var bd: Dictionary = GameData.bonds[k]
		var v := int(GameState.bonds.get(k, 0))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		# 头像与联系人页共用同一套（art/icons/avatars/<羁绊 id>.png），没有就退回旧表情图
		var fp := "res://art/icons/avatars/%s.png" % str(k)
		if not ResourceLoader.exists(fp):
			var face_key := str(BOND_FACE.get(str(k), ""))
			fp = "res://art/icons/faces/%s_calm.png" % face_key if face_key != "" else ""
		if fp != "" and ResourceLoader.exists(fp):
			var fc := TextureRect.new()
			fc.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			fc.custom_minimum_size = Vector2(26, 26)
			fc.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			fc.texture = load(fp) as Texture2D
			row.add_child(fc)
		var nm := Label.new()
		nm.text = "%s（%s）" % [str(bd.get("n", k)), str(bd.get("r", ""))]
		nm.custom_minimum_size = Vector2(150, 0)
		row.add_child(nm)
		var bar := ProgressBar.new()
		bar.max_value = 100.0
		bar.value = clampf(float(v), 0.0, 100.0)
		bar.custom_minimum_size = Vector2(150, 18)
		row.add_child(bar)
		var val := Label.new()
		val.text = str(v)
		val.custom_minimum_size = Vector2(34, 0)
		row.add_child(val)
		col2.add_child(row)

	# 右栏：成就
	var col3 := VBoxContainer.new()
	col3.position = Vector2(760, 104)
	col3.add_theme_constant_override("separation", 4)
	add_child(col3)
	var h3 := Label.new()
	h3.text = "成 就（%s）" % Achievements.progress_text()
	h3.add_theme_font_size_override("font_size", 18)
	col3.add_child(h3)
	var grouped := {}
	for cat in Achievements.ACHV_CATEGORY.keys():
		grouped[cat] = []
	for id in Achievements.ACHV.keys():
		var placed := false
		for cat2 in Achievements.ACHV_CATEGORY.keys():
			if (Achievements.ACHV_CATEGORY[cat2] as Array).has(id):
				grouped[cat2].append(id)
				placed = true
				break
		if not placed:
			grouped["剧情"].append(id)
	for cat3 in grouped.keys():
		var head := Label.new()
		head.text = "— %s —" % str(cat3)
		head.modulate = Color(0.6, 0.7, 0.78)
		head.add_theme_font_size_override("font_size", 14)
		col3.add_child(head)
		for id in grouped[cat3]:
			var a: Dictionary = Achievements.ACHV[id]
			var got := GameState.achv.has(id)
			var l := Label.new()
			l.text = "%s %s — %s" % ["🏆" if got else "·", str(a["n"]), str(a["d"])]
			l.modulate = Color(0.95, 0.85, 0.5) if got else Color(0.55, 0.58, 0.62)
			col3.add_child(l)

	var back := Button.new()
	back.text = "返回地图"
	back.position = Vector2(36, 660)
	back.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/map2d.tscn"))
	add_child(back)


func _enter(scene: String) -> void:
	get_tree().change_scene_to_file(scene)


func _shot_and_quit() -> void:
	await get_tree().create_timer(1.6).timeout
	var img := get_viewport().get_texture().get_image()
	var path := OS.get_environment("TIANSHU_SHOT")
	var err := img.save_png(path)
	print("[shot] ", path, " err=", err, " ", img.get_width(), "x", img.get_height())
	get_tree().quit()