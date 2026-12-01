extends Control
## 早餐店（使用 art/ 下的食材 / 厨具 / 顾客头像 / 厨房背景）
## 9 列：食材 → 锅 → 盘；点食材下锅，熟了在窗口内点锅起锅落盘，点盘送给要这道菜的顾客

const FOODS := [
	{"id": "bacon", "n": "培根"}, {"id": "bun", "n": "包子"}, {"id": "congee", "n": "白粥"},
	{"id": "egg", "n": "煎蛋"}, {"id": "juice", "n": "果汁"}, {"id": "milk", "n": "牛奶"},
	{"id": "salad", "n": "沙拉"}, {"id": "sandwich", "n": "三明治"}, {"id": "soup", "n": "汤"},
]
const GEARS := ["griddle", "steamer", "pot", "griddle", "juice_jug", "pot", "tray", "tools", "pot"]
const FACES := ["stud", "office", "uncle", "fang", "lu"]

const COOK_SECS := {
	"bacon": 2.8, "bun": 3.0, "congee": 3.4, "egg": 2.2, "juice": 1.2,
	"milk": 2.0, "salad": 1.5, "sandwich": 3.2, "soup": 2.6,
}
const SERVE_WINDOW := 5.0
const DURATION := 75.0
const GOAL := 8
const COLS := 9

var _running := false
var _elapsed := 0.0
var _served := 0
var _perfect := 0
var _burnt := 0
var _score := 0
var _done := false
var _autoplay := false
var _spawn_timer := 1.2
var _last_tick := -1
var _duration := DURATION
var _goal := GOAL

var _station: Array = []
var _station_t: Array = []
var _plate: Array = []
var _plate_food: Array = []
var _customers: Array = []

var _hud: Label
var _time_bar: ProgressBar
var _customer_row: HBoxContainer
var _gear_rects: Array = []
var _plate_rects: Array = []
var _gear_bars: Array = []
var _food_buttons: Array = []
var _log: RichTextLabel
var _lines: Array = []


func _ready() -> void:
	_autoplay = OS.get_environment("TIANSHU_AUTOPLAY") == "1"
	var d := OS.get_environment("TIANSHU_BF_DURATION")
	if d != "":
		_duration = float(d)
	var g := OS.get_environment("TIANSHU_BF_GOAL")
	if g != "":
		_goal = int(g)
	for i in range(COLS):
		_station.append("idle")
		_station_t.append(0.0)
		_plate.append(false)
		_plate_food.append(-1)
	_build()
	_running = true
	if OS.get_environment("TIANSHU_BF_FORCE_END") == "1":
		_finish_soon()
	if OS.get_environment("TIANSHU_SHOT") != "":
		_shot_and_quit()


func _tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


func _icon_rect(tex: Texture2D, size: Vector2, pos: Vector2) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.size = size
	r.position = pos
	add_child(r)
	return r


func _build() -> void:
	# 背景
	var bg := TextureRect.new()
	bg.texture = _tex("res://art/bg/kitchen.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.size = Vector2(1280, 760)
	bg.position = Vector2.ZERO
	bg.modulate = Color(0.92, 0.90, 0.88)
	add_child(bg)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.28)
	shade.size = Vector2(1280, 760)
	add_child(shade)

	var title := Label.new()
	title.text = "早餐店 · 摊手速"
	title.position = Vector2(28, 14)
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(1, 0.96, 0.88))
	add_child(title)

	_time_bar = ProgressBar.new()
	_time_bar.position = Vector2(28, 52)
	_time_bar.size = Vector2(360, 16)
	_time_bar.max_value = _duration
	_time_bar.show_percentage = false
	add_child(_time_bar)

	_hud = Label.new()
	_hud.position = Vector2(400, 46)
	_hud.add_theme_font_size_override("font_size", 17)
	_hud.add_theme_color_override("font_color", Color(1, 0.96, 0.86))
	add_child(_hud)

	# 顾客区
	_customer_row = HBoxContainer.new()
	_customer_row.position = Vector2(700, 92)
	_customer_row.add_theme_constant_override("separation", 10)
	add_child(_customer_row)

	# 9 列
	for i in range(COLS):
		var x := 42.0 + float(i) * 132.0
		var gear := TextureButton.new()
		gear.texture_normal = _tex("res://art/icons/gear/%s.png" % GEARS[i])
		gear.ignore_texture_size = true
		gear.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		gear.size = Vector2(96, 96)
		gear.position = Vector2(x, 300)
		gear.pressed.connect(_tap_station.bind(i))
		add_child(gear)
		_gear_rects.append(gear)
		var bar := ProgressBar.new()
		bar.position = Vector2(x + 8, 402)
		bar.size = Vector2(80, 8)
		bar.max_value = 1.0
		bar.show_percentage = false
		add_child(bar)
		_gear_bars.append(bar)
		var plate := TextureButton.new()
		plate.texture_normal = _tex("res://art/icons/gear/plate_empty.png")
		plate.ignore_texture_size = true
		plate.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		plate.size = Vector2(84, 84)
		plate.position = Vector2(x + 6, 420)
		plate.pressed.connect(_tap_plate.bind(i))
		add_child(plate)
		_plate_rects.append(plate)
		var btn := TextureButton.new()
		btn.texture_normal = _tex("res://art/icons/%s.png" % str(FOODS[i]["id"]))
		btn.ignore_texture_size = true
		btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		btn.size = Vector2(88, 88)
		btn.position = Vector2(x + 4, 520)
		btn.pressed.connect(_tap_food.bind(i))
		add_child(btn)
		_food_buttons.append(btn)
		var nm := Label.new()
		nm.text = str(FOODS[i]["n"])
		nm.position = Vector2(x + 4, 612)
		nm.size = Vector2(88, 22)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.add_theme_font_size_override("font_size", 15)
		nm.add_theme_color_override("font_color", Color(1, 0.97, 0.9))
		add_child(nm)

	_log = RichTextLabel.new()
	_log.position = Vector2(28, 640)
	_log.size = Vector2(520, 100)
	_log.bbcode_enabled = true
	_log.add_theme_font_size_override("font_size", 14)
	add_child(_log)

	var hint := Label.new()
	hint.text = "点食材下锅 → 熟了在窗口内点锅起锅（落盘）→ 点盘点给要这道菜的顾客"
	hint.position = Vector2(28, 726)
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_color", Color(1, 0.94, 0.8, 0.9))
	add_child(hint)


func _process(delta: float) -> void:
	if not _running or _done:
		return
	_elapsed += delta
	for i in range(COLS):
		var st: String = _station[i]
		if st == "cooking":
			_station_t[i] += delta
			if _station_t[i] >= _cook_sec(i):
				_station[i] = "ready"
				_station_t[i] = 0.0
				Sfx.file("sfx-bf-ready.mp3", 0.5)
		elif st == "ready":
			_station_t[i] += delta
			if _station_t[i] >= SERVE_WINDOW:
				_station[i] = "burnt"
				_station_t[i] = 0.0
				_burnt += 1
				Sfx.file("sfx-bf-burnt.mp3", 0.55)
				_lines.append("[color=#ff9a5a]%s 糊了[/color]" % FOODS[i]["n"])
	for k in range(_customers.size() - 1, -1, -1):
		var c: Dictionary = _customers[k]
		c["patience"] = float(c["patience"]) - delta
		if float(c["patience"]) <= 0.0:
			_customers.remove_at(k)
			_score = maxi(_score - 6, 0)
			Sfx.file("slow.mp3", 0.55)
			_lines.append("[color=#ff6a6a]顾客走了[/color]")
	_spawn_timer -= delta
	if _spawn_timer <= 0.0 and _customers.size() < 4:
		_spawn_customer()
		_spawn_timer = 3.2
	var remain := int(ceil(_duration - _elapsed))
	if remain <= 10 and remain != _last_tick:
		_last_tick = remain
		Sfx.file("tick.mp3", 0.4)
	if _elapsed >= _duration:
		_finish()
		return
	_render()
	if _autoplay:
		_auto_step()


func _happy_voice() -> String:
	var pool := ["happy_v1.mp3", "happy_v3.mp3", "happy_finally2.mp3", "happy_i45.mp3"]
	return str(pool[randi() % pool.size()])


func _pick_order() -> int:
	var used: Array = []
	for c in _customers:
		used.append(int(c["food"]))
	for _try in range(12):
		var f := randi() % COLS
		if not used.has(f):
			return f
	return randi() % COLS


func _spawn_customer() -> void:
	var food := _pick_order()
	_customers.append({
		"food": food,
		"patience": 22.0,
		"max": 22.0,
		"face": FACES[(_served + _customers.size()) % FACES.size()],
	})
	Sfx.file("sfx-co-liftding.mp3", 0.45)
	_lines.append("顾客进门：%s" % FOODS[food]["n"])


func _render() -> void:
	_time_bar.value = _elapsed
	_hud.text = "已上菜 %d / %d ｜ 得分 %d ｜ 糊了 %d ｜ 顾客 %d" % [_served, _goal, _score, _burnt, _customers.size()]
	# 顾客卡片
	for c in _customer_row.get_children():
		c.queue_free()
	for cu in _customers:
		var card := VBoxContainer.new()
		card.custom_minimum_size = Vector2(132, 178)
		var face_state := "calm"
		if float(cu["patience"]) < float(cu["max"]) * 0.35:
			face_state = "urgent"
		var fr := TextureRect.new()
		fr.texture = _tex("res://art/icons/faces/%s_%s.png" % [str(cu["face"]), face_state])
		fr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		fr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		fr.custom_minimum_size = Vector2(104, 104)
		card.add_child(fr)
		var bar := TextureProgressBar.new()
		bar.max_value = 1.0
		bar.value = clampf(float(cu["patience"]) / float(cu["max"]), 0.0, 1.0)
		bar.custom_minimum_size = Vector2(84, 10)
		card.add_child(bar)
		var want := HBoxContainer.new()
		want.alignment = BoxContainer.ALIGNMENT_CENTER
		var wi := TextureRect.new()
		wi.texture = _tex("res://art/icons/%s.png" % str(FOODS[int(cu["food"])]["id"]))
		wi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		wi.custom_minimum_size = Vector2(44, 44)
		wi.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		want.add_child(wi)
		card.add_child(want)
		var nm := Label.new()
		nm.text = str(FOODS[int(cu["food"])]["n"])
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.add_theme_font_size_override("font_size", 20)
		nm.add_theme_color_override("font_color", Color(1, 0.92, 0.72))
		card.add_child(nm)
		_customer_row.add_child(card)
	# 9 列状态
	for i in range(COLS):
		var st: String = _station[i]
		var gr: TextureButton = _gear_rects[i]
		var bar: ProgressBar = _gear_bars[i]
		match st:
			"cooking":
				bar.value = _station_t[i] / _cook_sec(i)
				gr.modulate = Color(0.85, 0.85, 0.85)
			"ready":
				bar.value = 1.0 - _station_t[i] / SERVE_WINDOW
				gr.modulate = Color(1.15, 1.1, 0.9)
			"burnt":
				bar.value = 0.0
				gr.modulate = Color(0.6, 0.35, 0.3)
			_:
				bar.value = 0.0
				gr.modulate = Color(1, 1, 1)
		var pr: TextureButton = _plate_rects[i]
		if _plate[i]:
			pr.texture_normal = _tex("res://art/icons/%s.png" % str(FOODS[int(_plate_food[i])]["id"]))
			pr.modulate = Color(1, 1, 1)
		else:
			pr.texture_normal = _tex("res://art/icons/gear/plate_empty.png")
			pr.modulate = Color(0.95, 0.95, 0.95, 0.85)
	_log.text = "\n".join(PackedStringArray(_lines.slice(maxi(_lines.size() - 4, 0))))


func _cook_sec(i: int) -> float:
	var fid := str(FOODS[i]["id"])
	return float(COOK_SECS.get(fid, 3.0))


func _tap_food(i: int) -> void:
	if not _running or _done:
		return
	if _station[i] != "idle":
		_lines.append("这口锅还占着")
		return
	_station[i] = "cooking"
	_station_t[i] = 0.0
	Sfx.file("cook_%s.mp3" % str(FOODS[i]["id"]), 0.55)
	_lines.append("下锅：%s" % FOODS[i]["n"])


func _tap_station(i: int) -> void:
	if not _running or _done:
		return
	var st: String = _station[i]
	if st == "burnt":
		_station[i] = "idle"
		_lines.append("倒掉糊的 %s" % FOODS[i]["n"])
		return
	if st != "ready":
		return
	if _plate[i]:
		_lines.append("盘里还有一份，先送出去")
		return
	_station[i] = "idle"
	_plate[i] = true
	_plate_food[i] = i
	_perfect += 1
	Sfx.file("sfx-bf-plate.mp3", 0.5)
	_lines.append("起锅落盘：%s" % FOODS[i]["n"])


func _tap_plate(i: int) -> void:
	if not _running or _done or not _plate[i]:
		return
	var food := int(_plate_food[i])
	for k in range(_customers.size()):
		if int(_customers[k]["food"]) == food:
			_customers.remove_at(k)
			_plate[i] = false
			_plate_food[i] = -1
			_served += 1
			_score += 4
			Sfx.file("sfx-bf-serve.mp3", 0.55)
			Sfx.file(_happy_voice(), 0.55)
			_lines.append("上菜：%s（+4）" % FOODS[food]["n"])
			if _served >= _goal:
				_finish()
			return
	_lines.append("现在没人要 %s" % FOODS[food]["n"])


func _auto_step() -> void:
	for i in range(COLS):
		if _station[i] == "ready":
			_tap_station(i)
	for i in range(COLS):
		if _plate[i]:
			_tap_plate(i)
	for c in _customers:
		var f := int(c["food"])
		if _station[f] == "idle" and not _plate[f]:
			_tap_food(f)


func _finish() -> void:
	if _done:
		return
	_done = true
	_running = false
	var tier := "miss"
	if _served >= _goal and _burnt == 0:
		tier = "perfect"
	elif _served >= _goal - 2:
		tier = "ok"
	print("[breakfast] served=%d goal=%d perfect=%d burnt=%d score=%d tier=%s" % [
		_served, _goal, _perfect, _burnt, _score, tier])
	if _served >= _goal:
		GameState.metric("bf_win", true)
	match tier:
		"perfect": GameState.apply({"cha": 4, "phy": 2})
		"ok": GameState.apply({"cha": 2, "phy": 1})
		_: pass
	SaveSystem.save_game()
	if _autoplay:
		await get_tree().create_timer(0.2).timeout
		get_tree().change_scene_to_file(GameState.map_scene())
		return
	_show_result(tier)


func _show_result(tier: String) -> void:
	var overlay := Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(overlay)
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.05, 0.07, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(dim)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(560, 420)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.10, 0.09, 0.96)
	sb.border_color = Color(0.85, 0.68, 0.35)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(18)
	panel.add_theme_stylebox_override("panel", sb)
	panel.position = Vector2(320, 150)
	overlay.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(vb)
	var title := Label.new()
	title.text = "早餐店打烊了"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 38)
	title.add_theme_color_override("font_color", Color(1, 0.88, 0.55))
	vb.add_child(title)
	var tier_text := "没赶上"
	match tier:
		"perfect": tier_text = "完美出摊 · 全部恰到好处"
		"ok": tier_text = "还算顺利 · 顾客都吃上了"
		_: tier_text = "有点乱 · 还有顾客没吃上"
	var tier_label := Label.new()
	tier_label.text = tier_text
	tier_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tier_label.add_theme_font_size_override("font_size", 22)
	tier_label.add_theme_color_override("font_color", Color(0.85, 0.92, 1.0))
	vb.add_child(tier_label)
	var detail := Label.new()
	detail.text = "上菜 %d / %d      恰到好处 %d      糊了 %d\n得分 %d" % [_served, _goal, _perfect, _burnt, _score]
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail.add_theme_font_size_override("font_size", 24)
	vb.add_child(detail)
	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 24)
	vb.add_child(btns)
	var again := Button.new()
	again.text = "再来一局"
	again.custom_minimum_size = Vector2(170, 54)
	again.add_theme_font_size_override("font_size", 22)
	again.pressed.connect(func() -> void: get_tree().reload_current_scene())
	btns.add_child(again)
	var back := Button.new()
	back.text = "返回地图"
	back.custom_minimum_size = Vector2(170, 54)
	back.add_theme_font_size_override("font_size", 22)
	back.pressed.connect(func() -> void: get_tree().change_scene_to_file(GameState.map_scene()))
	btns.add_child(back)


func _shot_and_quit() -> void:
	var delay := 1.4
	var de := OS.get_environment("TIANSHU_SHOT_DELAY")
	if de != "":
		delay = float(de)
	await get_tree().create_timer(delay).timeout
	var img := get_viewport().get_texture().get_image()
	var path := OS.get_environment("TIANSHU_SHOT")
	var err := img.save_png(path)
	print("[shot] ", path, " err=", err)
	get_tree().quit()

func _finish_soon() -> void:
	await get_tree().create_timer(2.0).timeout
	_finish()
