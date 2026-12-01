extends Control
## 消耗品商店（对应网页版 CONSUM / 商店）：买 → 进背包；使用 → 下一局一次性 buff

const ITEMS := [
	{"id": "coffee", "n": "手冲咖啡", "price": 30, "d": "下一场答题 +6 秒", "e": {"time": 6.0}},
	{"id": "wrap", "n": "拳击护腕", "price": 40, "d": "下一场判定窗口 +10%", "e": {"window": 0.10}},
	{"id": "coin", "n": "幸运币", "price": 60, "d": "下一场股市本金 +80", "e": {"capital": 80.0}},
	{"id": "energy", "n": "能量饮", "price": 50, "d": "下一场打斗 +20 HP", "e": {"hp": 20.0}},
]

var _box: VBoxContainer
var _info: Label


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.06, 0.05)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.show_behind_parent = true
	add_child(bg)

	var title := Label.new()
	title.text = "街角小店"
	title.position = Vector2(36, 24)
	title.add_theme_font_size_override("font_size", 26)
	add_child(title)

	_info = Label.new()
	_info.position = Vector2(36, 64)
	_info.add_theme_font_size_override("font_size", 17)
	add_child(_info)

	_box = VBoxContainer.new()
	_box.position = Vector2(36, 112)
	_box.add_theme_constant_override("separation", 12)
	add_child(_box)

	var back := Button.new()
	back.text = "返回地图"
	back.position = Vector2(36, 660)
	back.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/map2d.tscn"))
	add_child(back)
	_render()
	if OS.get_environment("TIANSHU_SHOT") != "":
		_shot_and_quit()
	if OS.get_environment("TIANSHU_SHOP_TEST") == "1":
		_auto_test()


func _render() -> void:
	var b := GameState.take_buffs()  # 展示用（立刻归还，避免误耗）
	for k in b.keys():
		GameState.buffs[k] = float(GameState.buffs.get(k, 0.0)) + float(b[k])
	_info.text = "现金 %d ｜ 待生效 buff：时间 +%.0fs · 判定 +%.0f%% · 本金 +%.0f · 生命 +%.0f" % [
		GameState.cash, float(b["time"]), float(b["window"]) * 100.0, float(b["capital"]), float(b["hp"])]
	for c in _box.get_children():
		c.queue_free()
	for it in ITEMS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var label := Label.new()
		label.text = "%s（%d）— %s ｜ 持有 %d" % [
			str(it["n"]), int(it["price"]), str(it["d"]), int(GameState.bag.get(str(it["id"]), 0))]
		label.custom_minimum_size = Vector2(620, 0)
		row.add_child(label)
		var buy := Button.new()
		buy.text = "购买"
		buy.disabled = GameState.cash < int(it["price"])
		buy.pressed.connect(_buy.bind(it))
		row.add_child(buy)
		var use := Button.new()
		use.text = "使用"
		use.disabled = int(GameState.bag.get(str(it["id"]), 0)) <= 0
		use.pressed.connect(_use.bind(it))
		row.add_child(use)
		_box.add_child(row)


func _buy(it: Dictionary) -> void:
	if GameState.buy_consum(str(it["id"]), int(it["price"])):
		print("[shop] 购买 ", it["n"], " 余额 ", GameState.cash)
	SaveSystem.save_game()
	_render()


func _use(it: Dictionary) -> void:
	if GameState.use_consum(str(it["id"]), it["e"]):
		print("[shop] 使用 ", it["n"], " 生效 buff ", GameState.buffs)
	SaveSystem.save_game()
	_render()


func _auto_test() -> void:
	await get_tree().create_timer(0.1).timeout
	for it in ITEMS:
		var ok := GameState.buy_consum(str(it["id"]), int(it["price"]))
		print("[shop-test] 买 ", it["n"], " -> ", ok, " 余额 ", GameState.cash)
	for it2 in ITEMS:
		var ok2 := GameState.use_consum(str(it2["id"]), it2["e"])
		print("[shop-test] 用 ", it2["n"], " -> ", ok2)
	print("[shop-test] buffs=", GameState.buffs, " bag=", GameState.bag)
	var good := float(GameState.buffs.get("capital", 0.0)) > 0.0 and float(GameState.buffs.get("hp", 0.0)) > 0.0
	print("[shop-test] RESULT = ", "PASS" if good else "FAIL")
	get_tree().quit(0 if good else 1)


func _shot_and_quit() -> void:
	await get_tree().create_timer(1.2).timeout
	var img := get_viewport().get_texture().get_image()
	var path := OS.get_environment("TIANSHU_SHOT")
	var err := img.save_png(path)
	print("[shot] ", path, " err=", err)
	get_tree().quit()
