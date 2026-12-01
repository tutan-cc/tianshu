extends Control
## 2D 大地图：AI 生成的写实俯视街区图（art/maps/district_2k.png）+ 地点标记
## 地点位置按图中实际区域摆放（公园/楼群/广场）

const MAP_POS := {
	"rent": Vector2(0.20, 0.13), "capital": Vector2(0.10, 0.31), "office": Vector2(0.32, 0.22),
	"library": Vector2(0.62, 0.11), "park": Vector2(0.50, 0.46), "boxing": Vector2(0.86, 0.36),
	"bar": Vector2(0.16, 0.78), "ktv": Vector2(0.55, 0.86), "alley": Vector2(0.80, 0.82),
}
const MAP_NAMES := {
	"rent": "出租屋", "capital": "投资大厦", "office": "公司", "library": "图书馆",
	"park": "滨河公园", "boxing": "拳击馆", "bar": "1978酒吧", "ktv": "金色年华", "alley": "后巷",
}

var _bg_tex: Texture2D
var _avail: Array = []
var _scale := 1.0
var _offset := Vector2.ZERO
var _side := 900.0
var _hover := ""
var _nav: HBoxContainer
var _autoplay := false
var _auto_queued := false


func _ready() -> void:
	_autoplay = OS.get_environment("TIANSHU_AUTOPLAY") == "1" or OS.get_cmdline_args().has("--autoplay")
	GameState.map_pref = "2d"
	_avail = GameData.available_ids(GameState.done)
	if ResourceLoader.exists("res://art/maps/district_2k.png"):
		_bg_tex = load("res://art/maps/district_2k.png") as Texture2D
	_build_chrome()
	call_deferred("_first_layout")
	if OS.get_environment("TIANSHU_SHOT") != "":
		_shot_then_quit()
	if _autoplay and not _auto_queued:
		_auto_queued = true
		call_deferred("_auto_pick")
	queue_redraw()


func _first_layout() -> void:
	_fit()
	_resized_layout()
	queue_redraw()


func _fit() -> void:
	var top := 96.0
	var bottom := 56.0
	var avail_w: float = maxf(size.x - 80.0, 200.0)
	var avail_h: float = maxf(size.y - top - bottom, 200.0)
	_scale = minf(avail_w / _side, avail_h / _side)
	_offset = Vector2((size.x - _side * _scale) * 0.5, top + (avail_h - _side * _scale) * 0.5)


func _screen_of(pid: String) -> Vector2:
	var n: Vector2 = MAP_POS.get(pid, Vector2(0.5, 0.5))
	return _offset + n * (_side * _scale)


func _build_chrome() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.06, 0.08)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.show_behind_parent = true
	add_child(bg)
	move_child(bg, 0)

	var title := Label.new()
	title.text = "滨河街区 · 城市地图"
	title.position = Vector2(36, 24)
	title.add_theme_font_size_override("font_size", 26)
	add_child(title)

	var per_name := ""
	if GameState.per >= 0 and GameState.per < GameData.per.size():
		per_name = str(GameData.per[GameState.per])
	var meta := Label.new()
	meta.text = "Lv.%d %s ｜ Day %d · %s ｜ 财富 %d ｜ 魅力 %d ｜ 体魄 %d ｜ 智慧 %d ｜ 已完成 %d/%d" % [
		GameState.level(), GameState.level_title(), GameState.day, per_name, GameState.cash, GameState.cha, GameState.phy,
		GameState.intel, GameState.done.size(), GameData.nodes.size()]
	meta.position = Vector2(36, 60)
	meta.modulate = Color(0.75, 0.82, 0.85)
	add_child(meta)

	_nav = HBoxContainer.new()
	_nav.position = Vector2(size.x - 470, 20)
	_nav.add_theme_constant_override("separation", 8)
	add_child(_nav)
	for pair in [["写实街区", "res://scenes/map3d.tscn"], ["状态面板", "res://scenes/panel.tscn"], ["任务清单", "res://scenes/quests.tscn"]]:
		var b := Button.new()
		b.text = str(pair[0])
		b.custom_minimum_size = Vector2(140, 34)
		b.pressed.connect(func(): get_tree().change_scene_to_file(str(pair[1])))
		_nav.add_child(b)

	for pid in MAP_POS.keys():
		var btn := Button.new()
		btn.name = "hot_" + str(pid)
		btn.flat = true
		btn.focus_mode = Control.FOCUS_ALL
		btn.tooltip_text = str(MAP_NAMES.get(pid, pid))
		btn.pressed.connect(_on_place.bind(str(pid)))
		add_child(btn)
		btn.mouse_entered.connect(func(): _hover = str(pid); queue_redraw())
		btn.mouse_exited.connect(func(): _hover = ""; queue_redraw())
		btn.set_meta("pid", str(pid))


func _resized_layout() -> void:
	_fit()
	if _nav:
		_nav.position = Vector2(size.x - 470, 20)
	for c in get_children():
		if c is Button and c.has_meta("pid"):
			var pid := str(c.get_meta("pid"))
			var pos := _screen_of(pid)
			var r := 30.0
			c.position = pos - Vector2(r, r)
			c.size = Vector2(r * 2, r * 2)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_resized_layout()
		queue_redraw()


func _draw() -> void:
	if size.x < 50.0:
		return
	# 底图
	var dst := Rect2(_offset, Vector2(_side, _side) * _scale)
	if _bg_tex != null:
		draw_texture_rect(_bg_tex, dst, false)
	else:
		draw_rect(dst, Color(0.12, 0.13, 0.15))
	# 地点标记
	var font := ThemeDB.fallback_font
	var idx := 0
	for pid in MAP_POS.keys():
		idx += 1
		var pos := _screen_of(str(pid))
		var has_avail := _place_has_available(str(pid))
		var done_here := _place_all_done(str(pid))
		var base := Color(0.42, 0.44, 0.48)
		if has_avail:
			base = Color(1.0, 0.80, 0.30)
		elif done_here:
			base = Color(0.36, 0.72, 0.52)
		if str(pid) == _hover:
			base = base.lightened(0.28)
		if has_avail:
			draw_arc(pos, 24.0 * _scale, 0, TAU, 40, Color(1.0, 0.80, 0.30, 0.55), 2.5)
		var label := str(MAP_NAMES.get(str(pid), pid))
		var fs := int(15 * clampf(_scale + 0.25, 0.85, 1.5))
		var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var pill := Rect2(pos + Vector2(-10 * _scale, -12 * _scale), Vector2(tw + 46 * _scale, 24 * _scale))
		draw_rect(pill, Color(0.06, 0.08, 0.11, 0.88))
		draw_rect(pill, base, false, 1.5)
		draw_circle(pill.position + Vector2(11 * _scale, 12 * _scale), 7 * _scale, base)
		draw_string(font, pill.position + Vector2(12 * _scale, 12 * _scale), str(idx), HORIZONTAL_ALIGNMENT_CENTER, 7 * _scale * 2, int(fs * 0.72), Color(0.06, 0.07, 0.09))
		draw_string(font, pill.position + Vector2(24 * _scale, 17 * _scale), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.95, 0.97, 0.99))

	# 底部：可前往
	var avail := GameData.available_ids(GameState.done)
	var by := size.y - 24.0
	draw_string(ThemeDB.fallback_font, Vector2(36, by - 22), "可前往：", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.8, 0.85, 0.9))
	var tx := 120.0
	for id in avail:
		var nm := str(GameData.nodes[id].get("name", id))
		draw_string(ThemeDB.fallback_font, Vector2(tx, by - 22), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.98, 0.9, 0.7))
		tx += float(nm.length()) * 16.0 + 28.0


func _place_has_available(pid: String) -> bool:
	for id in GameData.available_ids(GameState.done):
		if str(GameData.nodes[id].get("loc", "")) == pid:
			return true
	return false


func _place_all_done(pid: String) -> bool:
	var any := false
	for id in GameData.nodes.keys():
		if str(GameData.nodes[id].get("loc", "")) != pid:
			continue
		any = true
		if not GameState.done.has(id):
			return false
	return any


func nodes_at(pid: String) -> Array:
	var out: Array = []
	for id in GameData.available_ids(GameState.done):
		if str(GameData.nodes[id].get("loc", "")) == pid:
			out.append(id)
	return out


func _on_place(pid: String) -> void:
	var ids := nodes_at(pid)
	if ids.is_empty():
		return
	if ids.size() == 1:
		_enter_node(str(ids[0]))
		return
	_show_picker(pid, ids)


func _show_picker(pid: String, ids: Array) -> void:
	var old := get_node_or_null("picker")
	if old != null:
		old.queue_free()
	var panel := PanelContainer.new()
	panel.name = "picker"
	panel.position = Vector2(size.x * 0.5 - 220, size.y * 0.5 - 120)
	panel.custom_minimum_size = Vector2(440, 0)
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var t := Label.new()
	t.text = "%s ｜ 选择要去的剧情" % str(MAP_NAMES.get(pid, pid))
	t.add_theme_font_size_override("font_size", 17)
	box.add_child(t)
	for id in ids:
		var n: Dictionary = GameData.nodes[id]
		var b := Button.new()
		b.text = "%s（Day %d）" % [str(n.get("name", id)), int(n.get("day", 1))]
		b.custom_minimum_size = Vector2(420, 38)
		b.pressed.connect(_enter_node.bind(str(id)))
		box.add_child(b)
	var close := Button.new()
	close.text = "关闭"
	close.custom_minimum_size = Vector2(420, 32)
	close.pressed.connect(func(): panel.queue_free())
	box.add_child(close)


func _enter_node(id: String) -> void:
	GameState.node_id = id
	GameState.shot_index = 0
	get_tree().change_scene_to_file("res://scenes/story.tscn")


func _auto_pick() -> void:
	await get_tree().create_timer(0.2).timeout
	var avail := GameData.available_ids(GameState.done)
	if avail.is_empty():
		get_tree().quit(0)
		return
	_enter_node(str(avail[0]))


func _shot_then_quit() -> void:
	await get_tree().create_timer(1.2).timeout
	var img := get_viewport().get_texture().get_image()
	var path := OS.get_environment("TIANSHU_SHOT")
	var err := img.save_png(path)
	print("[shot] ", path, " err=", err)
	get_tree().quit()