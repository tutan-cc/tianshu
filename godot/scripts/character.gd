extends Control
## 角色 / 装备 / 道具 界面：参考《重生二》装备页的三栏布局
## 左：五维属性（数值 + 条 + 段位）｜中：人形立绘 + 六个装备槽｜右：道具格（分类页签 / 堆叠 / 新 / 已装备）
## 底部：选中道具的详情与操作（装备 / 卸下 / 使用）
## 逻辑全在 RPG（状态）与 RPGData（数据）里，这里只负责画和转发操作。

const C_BG := Color(0.043, 0.047, 0.055)
const C_PANEL := Color(0.075, 0.082, 0.098)
const C_PANEL_HI := Color(0.105, 0.115, 0.135)
const C_BORDER := Color(0.165, 0.185, 0.215)
const C_TEXT := Color(0.91, 0.93, 0.95)
const C_MUTED := Color(0.53, 0.57, 0.62)
const C_DIM := Color(0.35, 0.38, 0.42)
## 格子底色贴近生成图标的背景色（#262a30），让图标方块和格子融在一起
const C_TILE := Color(0.145, 0.155, 0.175)

const NAV := [
	{ "n": "地图", "scene": "res://scenes/map2d.tscn" },
	{ "n": "装备", "scene": "" },
	{ "n": "心愿", "scene": "" },
	{ "n": "恋爱", "scene": "" },
	{ "n": "联系人", "scene": "" },
	{ "n": "存档", "scene": "" },
]

const GRID_COLS := 6
const CELL := 74
const GAP := 8
const MIN_CELLS := 30

var _cat := "all"
var _sel := ""

var _stat_box: VBoxContainer
var _grid: GridContainer
var _tabs: HBoxContainer
var _slot_layer: Control
var _detail_bar: Panel
var _detail_icon: Control
var _detail_name: Label
var _detail_meta: Label
var _detail_bonus: Label
var _detail_actions: HBoxContainer
var _tip: PanelContainer
var _tip_title: Label
var _tip_meta: Label
var _tip_body: Label


# ---------------------------------------------------------------- 人形剪影

class Doll extends Control:
	func _draw() -> void:
		var cx := size.x * 0.5
		var body := Color(0.205, 0.225, 0.26)
		var edge := Color(0.27, 0.30, 0.345)
		# 头
		draw_circle(Vector2(cx, 24), 22, body)
		draw_arc(Vector2(cx, 24), 22, 0, TAU, 48, edge, 1.5)
		# 脖子
		draw_rect(Rect2(cx - 6, 44, 12, 16), body)
		# 躯干
		var torso := PackedVector2Array([
			Vector2(cx - 30, 58), Vector2(cx + 30, 58),
			Vector2(cx + 24, 170), Vector2(cx - 24, 170),
		])
		draw_colored_polygon(torso, body)
		draw_polyline(PackedVector2Array([torso[0], torso[1], torso[2], torso[3], torso[0]]), edge, 1.5)
		# 髋
		draw_rect(Rect2(cx - 24, 166, 48, 22), body)
		# 手臂
		draw_rect(Rect2(cx - 45, 64, 14, 96), body)
		draw_rect(Rect2(cx + 31, 64, 14, 96), body)
		# 腿
		draw_rect(Rect2(cx - 22, 186, 18, 100), body)
		draw_rect(Rect2(cx + 4, 186, 18, 100), body)
		# 脚
		draw_rect(Rect2(cx - 24, 286, 22, 10), body)
		draw_rect(Rect2(cx + 2, 286, 22, 10), body)


# ---------------------------------------------------------------- 生命周期

func _ready() -> void:
	RPG.sync_game_state()
	_build_base()
	_build_attrs()
	_build_doll()
	_build_items()
	_build_detail()
	_build_tooltip()
	RPG.changed.connect(_refresh)
	_refresh()
	if OS.get_environment("TIANSHU_RPG_TEST") == "1":
		_auto_test()
		return
	if OS.get_environment("TIANSHU_SHOT") != "":
		_select("exo_gauntlet")
		_shot_and_quit()


func _build_base() -> void:
	var bg := ColorRect.new()
	bg.color = C_BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	# 背景图（可选，缺失就纯色）
	var bg_path := "res://art/rpg/bg_equip.png"
	if ResourceLoader.exists(bg_path):
		var tex := TextureRect.new()
		tex.texture = load(bg_path) as Texture2D
		tex.set_anchors_preset(Control.PRESET_FULL_RECT)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_SCALE
		tex.modulate = Color(1, 1, 1, 0.20)
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(tex)

	_build_nav()

	var mark := _mk_label(self, "天枢 · TIANSHU", Vector2(940, 636), Vector2(300, 40), 26, Color(1, 1, 1, 0.06))
	mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _build_nav() -> void:
	var strip := ColorRect.new()
	strip.color = Color(0.055, 0.06, 0.07)
	strip.position = Vector2(0, 0)
	strip.size = Vector2(1280, 56)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(strip)

	var line := ColorRect.new()
	line.color = Color(0.13, 0.14, 0.16)
	line.position = Vector2(0, 55)
	line.size = Vector2(1280, 1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(line)

	var x := 96.0
	for item in NAV:
		var active := str(item["n"]) == "装备"
		var btn := Button.new()
		btn.text = str(item["n"])
		btn.flat = true
		btn.position = Vector2(x - 18, 8)
		btn.size = Vector2(110, 40)
		btn.add_theme_font_size_override("font_size", 17)
		btn.add_theme_color_override("font_color", C_TEXT if active else C_MUTED)
		btn.add_theme_color_override("font_hover_color", C_TEXT)
		btn.pressed.connect(_on_nav.bind(str(item["scene"]), str(item["n"])))
		add_child(btn)
		if active:
			var hi := ColorRect.new()
			hi.color = Color(1, 1, 1, 0.055)
			hi.position = Vector2(x - 40, 0)
			hi.size = Vector2(150, 56)
			hi.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hi.show_behind_parent = true
			add_child(hi)
			var under := ColorRect.new()
			under.color = Color(0.95, 0.96, 0.98, 0.9)
			under.position = Vector2(x - 6, 54)
			under.size = Vector2(84, 2)
			under.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(under)
		if x > 96.0:
			var sep := ColorRect.new()
			sep.color = Color(0.16, 0.17, 0.19)
			sep.position = Vector2(x - 52, 20)
			sep.size = Vector2(1, 16)
			sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(sep)
		x += 186.0

	var menu := Button.new()
	menu.text = "≡"
	menu.flat = true
	menu.position = Vector2(1200, 10)
	menu.size = Vector2(40, 36)
	menu.add_theme_font_size_override("font_size", 22)
	menu.add_theme_color_override("font_color", C_MUTED)
	menu.pressed.connect(func(): Toast.notify("菜单：设置 / 返回主菜单"))
	add_child(menu)


func _on_nav(scene: String, name: String) -> void:
	if name == "装备":
		return
	if scene != "":
		get_tree().change_scene_to_file(scene)
		return
	Toast.notify("「%s」还没接入这个分支" % name)


# ---------------------------------------------------------------- 左：属性

func _build_attrs() -> void:
	var panel := _mk_panel(self, Vector2(40, 96), Vector2(368, 540), C_PANEL, 4, C_BORDER)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP

	_mk_label(panel, "角色属性", Vector2(22, 18), Vector2(200, 26), 18, C_TEXT)
	_mk_label(panel, "C H A R A C T E R   S T A T U S", Vector2(22, 46), Vector2(260, 14), 9, C_DIM)

	var rule := ColorRect.new()
	rule.color = Color(0.22, 0.24, 0.27)
	rule.position = Vector2(22, 70)
	rule.size = Vector2(324, 1)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(rule)

	_stat_box = VBoxContainer.new()
	_stat_box.position = Vector2(0, 82)
	_stat_box.size = Vector2(368, 440)
	_stat_box.add_theme_constant_override("separation", 0)
	panel.add_child(_stat_box)


func _render_stats() -> void:
	for c in _stat_box.get_children():
		c.queue_free()
	for sid in RPGData.stat_order:
		var id := str(sid)
		var row := Control.new()
		row.custom_minimum_size = Vector2(368, 76)
		_stat_box.add_child(row)

		var info: Dictionary = RPGData.stats.get(id, {})
		var rank: Dictionary = RPG.stat_rank(id)

		# 图标（有图用图，没图用属性名首字）
		_icon_block(row, str(info.get("icon", "")), str(info.get("n", id)).substr(0, 1),
			Vector2(22, 18), Vector2(34, 34), Color(str(info.get("color", "#ffffff"))), 15)

		_mk_label(row, str(info.get("n", id)), Vector2(66, 14), Vector2(80, 22), 16, C_TEXT)

		var total := RPG.stat_total(id)
		var bonus := RPG.stat_bonus(id)
		var val := _mk_label(row, str(total), Vector2(126, 10), Vector2(76, 26), 20, C_TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
		val.add_theme_color_override("font_color", Color(0.96, 0.97, 0.98))
		if bonus != 0:
			_mk_label(row, "%s%d" % ["+" if bonus > 0 else "", bonus], Vector2(126, 40), Vector2(76, 14), 10,
				Color(0.45, 0.78, 0.5) if bonus > 0 else Color(0.78, 0.45, 0.45), HORIZONTAL_ALIGNMENT_RIGHT)

		# 进度条
		var bar := ProgressBar.new()
		bar.position = Vector2(210, 22)
		bar.size = Vector2(78, 8)
		bar.max_value = 1.0
		bar.value = float(rank["ratio"])
		bar.show_percentage = false
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bar_bg := StyleBoxFlat.new()
		bar_bg.bg_color = Color(0.18, 0.19, 0.22)
		bar_bg.set_corner_radius_all(4)
		var bar_fill := StyleBoxFlat.new()
		bar_fill.bg_color = RPGData.stat_color(id)
		bar_fill.set_corner_radius_all(4)
		bar.add_theme_stylebox_override("background", bar_bg)
		bar.add_theme_stylebox_override("fill", bar_fill)
		row.add_child(bar)

		_mk_label(row, str(rank["rank"]), Vector2(298, 12), Vector2(48, 26), 20, rank["color"], HORIZONTAL_ALIGNMENT_RIGHT)


# ---------------------------------------------------------------- 中：人形 + 槽位

func _build_doll() -> void:
	var area := Control.new()
	area.position = Vector2(400, 110)
	area.size = Vector2(320, 480)
	area.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(area)

	var doll := Doll.new()
	doll.position = Vector2(85, 70)
	doll.size = Vector2(150, 300)
	doll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	doll.modulate = Color(1, 1, 1, 0.9)
	area.add_child(doll)

	_slot_layer = Control.new()
	_slot_layer.size = Vector2(320, 480)
	_slot_layer.mouse_filter = Control.MOUSE_FILTER_PASS
	area.add_child(_slot_layer)


const SLOT_POS := {
	"head": Vector2(120, 24),
	"body": Vector2(196, 130),
	"hand": Vector2(24, 236),
	"acc": Vector2(196, 236),
	"feet": Vector2(120, 360),
	"vehicle": Vector2(24, 24),
}
const SLOT_SIZE := 56


func _render_slots() -> void:
	for c in _slot_layer.get_children():
		c.queue_free()
	for s in RPGData.slots:
		var sid := str(s.get("id", ""))
		var pos: Vector2 = SLOT_POS.get(sid, Vector2.ZERO)
		var equipped := RPG.equipped_in(sid)
		var btn := Button.new()
		btn.flat = true
		btn.position = pos
		btn.size = Vector2(SLOT_SIZE, SLOT_SIZE)
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_slot_layer.add_child(btn)

		var bg := _mk_panel(btn, Vector2.ZERO, Vector2(SLOT_SIZE, SLOT_SIZE),
			C_TILE, 3,
			Color(0.28, 0.31, 0.36) if equipped == "" else Color(0.45, 0.48, 0.55), 1)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE

		if equipped != "":
			var it: Dictionary = RPGData.item(equipped)
			_icon_block(btn, str(it.get("icon", "")), str(it.get("n", "")).substr(0, 1),
				Vector2(6, 6), Vector2(44, 44), RPGData.rarity_color(int(it.get("rarity", 1))), 16)
		else:
			_mk_label(btn, str(s.get("n", sid)), Vector2(0, 16), Vector2(SLOT_SIZE, 24), 11, C_DIM, HORIZONTAL_ALIGNMENT_CENTER)

		var cap := _mk_label(btn, str(s.get("n", sid)) if equipped != "" else "空", Vector2(-10, SLOT_SIZE), Vector2(76, 14), 9,
			C_MUTED if equipped != "" else Color(0.28, 0.30, 0.34), HORIZONTAL_ALIGNMENT_CENTER)

		btn.pressed.connect(_on_slot.bind(sid))
		if equipped != "":
			btn.mouse_entered.connect(_hover_item.bind(equipped))
			btn.mouse_exited.connect(_hide_tip)


func _on_slot(sid: String) -> void:
	var id := RPG.equipped_in(sid)
	if id == "":
		Toast.notify("「%s」还没有装备" % RPGData.slot_name(sid))
		return
	_select(id)


# ---------------------------------------------------------------- 右：道具

func _build_items() -> void:
	var panel := _mk_panel(self, Vector2(716, 96), Vector2(524, 540), C_PANEL, 4, C_BORDER)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP

	_mk_label(panel, "道具", Vector2(22, 16), Vector2(120, 26), 18, C_TEXT)

	_tabs = HBoxContainer.new()
	_tabs.position = Vector2(20, 52)
	_tabs.size = Vector2(486, 22)
	_tabs.add_theme_constant_override("separation", 2)
	panel.add_child(_tabs)

	var scroll := ScrollContainer.new()
	scroll.position = Vector2(20, 88)
	scroll.size = Vector2(488, 436)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)

	_grid = GridContainer.new()
	_grid.columns = GRID_COLS
	_grid.add_theme_constant_override("h_separation", GAP)
	_grid.add_theme_constant_override("v_separation", GAP)
	scroll.add_child(_grid)


func _render_tabs() -> void:
	for c in _tabs.get_children():
		c.queue_free()
	for c in RPGData.categories:
		var cid := str(c.get("id", ""))
		var active := cid == _cat
		var b := Button.new()
		b.text = str(c.get("n", cid))
		b.flat = true
		b.custom_minimum_size = Vector2(48, 22)
		b.add_theme_font_size_override("font_size", 12)
		b.add_theme_color_override("font_color", C_TEXT if active else C_MUTED)
		b.add_theme_color_override("font_hover_color", C_TEXT)
		b.pressed.connect(_on_cat.bind(cid))
		_tabs.add_child(b)
		if active:
			var under := ColorRect.new()
			under.color = Color(0.95, 0.96, 0.98, 0.8)
			under.position = Vector2(6, 21)
			under.size = Vector2(34, 2)
			under.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(under)


func _on_cat(cid: String) -> void:
	_cat = cid
	_sel = ""
	_refresh()


func _render_grid() -> void:
	for c in _grid.get_children():
		c.queue_free()
	var entries := RPG.entries_in(_cat)
	for e in entries:
		_grid.add_child(_make_tile(e))
	var pad := maxi(0, MIN_CELLS - entries.size())
	for _i in pad:
		_grid.add_child(_make_empty_tile())


func _make_tile(entry: Dictionary) -> Button:
	var id := str(entry.get("id", ""))
	var it: Dictionary = RPGData.item(id)
	var rarity := int(it.get("rarity", 1))
	var equipped := RPG.is_equipped(id)
	var selected := id == _sel

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(CELL, CELL)
	btn.size = Vector2(CELL, CELL)
	btn.flat = true
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.mouse_entered.connect(_hover_item.bind(id))
	btn.mouse_exited.connect(_hide_tip)

	var border_col := Color(0.80, 0.84, 0.90) if selected else (RPGData.rarity_color(rarity) if rarity >= 3 else C_BORDER)
	var bg := _mk_panel(btn, Vector2.ZERO, Vector2(CELL, CELL), C_TILE, 3, border_col, 2 if selected else 1)
	(bg.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = C_TILE if not equipped else Color(0.135, 0.165, 0.145)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_icon_block(btn, str(it.get("icon", "")), str(it.get("n", id)).substr(0, 1),
		Vector2(10, 8), Vector2(54, 54), RPGData.rarity_color(rarity), 18)

	var count := int(entry.get("n", 1))
	if count > 1:
		_mk_label(btn, "x%d" % count, Vector2(CELL - 40, CELL - 18), Vector2(34, 14), 10, C_TEXT, HORIZONTAL_ALIGNMENT_RIGHT)

	if bool(entry.get("new", false)):
		_mk_label(btn, "新", Vector2(2, 0), Vector2(16, 14), 10, Color(0.95, 0.35, 0.3))

	if equipped:
		var strip := ColorRect.new()
		strip.color = Color(0.10, 0.16, 0.12, 0.92)
		strip.position = Vector2(0, CELL - 15)
		strip.size = Vector2(CELL, 15)
		strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(strip)
		_mk_label(btn, "已装备", Vector2(0, CELL - 15), Vector2(CELL, 15), 9, Color(0.55, 0.88, 0.62), HORIZONTAL_ALIGNMENT_CENTER)

	btn.pressed.connect(_select.bind(id))
	return btn


func _make_empty_tile() -> Panel:
	var p := Panel.new()
	p.custom_minimum_size = Vector2(CELL, CELL)
	p.size = Vector2(CELL, CELL)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.058, 0.063, 0.072)
	sb.set_corner_radius_all(3)
	sb.set_border_width_all(1)
	sb.border_color = Color(0.11, 0.12, 0.135)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


# ---------------------------------------------------------------- 底部详情

func _build_detail() -> void:
	_detail_bar = _mk_panel(self, Vector2(40, 646), Vector2(1200, 58), C_PANEL, 4, C_BORDER)
	_detail_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	_detail_bar.visible = false

	_detail_icon = Control.new()
	_detail_icon.position = Vector2(12, 9)
	_detail_bar.add_child(_detail_icon)

	_detail_name = _mk_label(_detail_bar, "", Vector2(62, 8), Vector2(280, 22), 16, C_TEXT)
	_detail_meta = _mk_label(_detail_bar, "", Vector2(62, 30), Vector2(420, 18), 11, C_MUTED)
	_detail_bonus = _mk_label(_detail_bar, "", Vector2(500, 18), Vector2(300, 22), 13, Color(0.5, 0.85, 0.55))

	_detail_actions = HBoxContainer.new()
	_detail_actions.position = Vector2(880, 13)
	_detail_actions.size = Vector2(300, 32)
	_detail_actions.add_theme_constant_override("separation", 8)
	_detail_bar.add_child(_detail_actions)


func _select(id: String) -> void:
	_hide_tip()
	_sel = id
	RPG.mark_seen(id)
	_render_grid()
	_render_detail()


func _render_detail() -> void:
	for c in _detail_icon.get_children():
		c.queue_free()
	for c in _detail_actions.get_children():
		c.queue_free()
	if _sel == "" or not RPGData.has_item(_sel):
		_detail_bar.visible = false
		return
	_detail_bar.visible = true

	var it: Dictionary = RPGData.item(_sel)
	var rarity := int(it.get("rarity", 1))
	_icon_block(_detail_icon, str(it.get("icon", "")), str(it.get("n", _sel)).substr(0, 1),
		Vector2.ZERO, Vector2(40, 40), RPGData.rarity_color(rarity), 16)

	_detail_name.text = str(it.get("n", _sel))
	_detail_name.add_theme_color_override("font_color", RPGData.rarity_color(maxi(rarity, 2)))

	var kind := "消耗品" if str(it.get("cat", "")) == "cons" else RPGData.slot_name(str(it.get("slot", "")))
	var count := RPG.count_of(_sel)
	# 用光之后详情条自动收起，不留一个按了没反应的按钮
	if count <= 0 and not RPG.is_equipped(_sel):
		_sel = ""
		_detail_bar.visible = false
		return
	_detail_meta.text = "%s ｜ %s ｜ 持有 %d" % [kind, str(it.get("d", "")), count]

	var bonus: Dictionary = it.get("bonus", {})
	var use: Dictionary = it.get("use", {})
	var lines: Array = []
	if not bonus.is_empty():
		lines = RPGData.bonus_lines(bonus)
	if not use.is_empty():
		for s in RPGData.bonus_lines(use):
			lines.append("使用：" + s)
	_detail_bonus.text = "  ·  ".join(lines)

	if RPG.is_equipped(_sel):
		_detail_actions.add_child(_mk_button("卸下", func(): RPG.unequip(RPG.item_slot(_sel))))
	elif str(it.get("slot", "")) != "":
		_detail_actions.add_child(_mk_button("装备", func(): RPG.equip(_sel)))
	if not use.is_empty():
		_detail_actions.add_child(_mk_button("使用", func(): RPG.use_item(_sel)))
	_detail_actions.add_child(_mk_button("关闭", func():
		_sel = ""
		_render_detail()
	))


func _mk_button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(72, 30)
	b.add_theme_font_size_override("font_size", 13)
	b.pressed.connect(cb)
	return b


# ---------------------------------------------------------------- 自绘提示（替换 Godot 默认浅灰 tooltip）

func _build_tooltip() -> void:
	_tip = PanelContainer.new()
	_tip.visible = false
	_tip.z_index = 200
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.075, 0.082, 0.098, 0.985)
	sb.set_corner_radius_all(4)
	sb.set_border_width_all(1)
	sb.border_color = Color(0.26, 0.28, 0.33)
	sb.content_margin_left = 11
	sb.content_margin_right = 11
	sb.content_margin_top = 9
	sb.content_margin_bottom = 9
	_tip.add_theme_stylebox_override("panel", sb)
	add_child(_tip)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	_tip.add_child(box)

	_tip_title = Label.new()
	_tip_title.add_theme_font_size_override("font_size", 14)
	box.add_child(_tip_title)

	_tip_meta = Label.new()
	_tip_meta.add_theme_font_size_override("font_size", 11)
	_tip_meta.add_theme_color_override("font_color", C_MUTED)
	box.add_child(_tip_meta)

	_tip_body = Label.new()
	_tip_body.add_theme_font_size_override("font_size", 11)
	_tip_body.add_theme_color_override("font_color", Color(0.80, 0.84, 0.88))
	_tip_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_body.custom_minimum_size = Vector2(236, 0)
	box.add_child(_tip_body)


func _hover_item(id: String) -> void:
	if id == "" or not RPGData.has_item(id) or _tip == null:
		return
	var it: Dictionary = RPGData.item(id)
	_tip_title.text = str(it.get("n", id))
	_tip_title.add_theme_color_override("font_color", RPGData.rarity_color(maxi(int(it.get("rarity", 1)), 2)))

	var kind := "消耗品" if str(it.get("cat", "")) == "cons" else RPGData.slot_name(str(it.get("slot", "")))
	_tip_meta.text = "%s ｜ 持有 %d%s" % [kind, RPG.count_of(id), " ｜ 已装备" if RPG.is_equipped(id) else ""]

	var lines: Array = []
	var desc := str(it.get("d", ""))
	if not desc.is_empty():
		lines.append(desc)
	for b in RPGData.bonus_lines(it.get("bonus", {})):
		lines.append(str(b))
	for u in RPGData.bonus_lines(it.get("use", {})):
		lines.append("使用：" + str(u))
	_tip_body.text = "\n".join(lines)

	_tip.visible = true
	_tip.reset_size()
	var m := get_global_mouse_position()
	var sz := _tip.size
	var pos := m + Vector2(18, 20)
	if pos.x + sz.x > 1268.0:
		pos.x = m.x - sz.x - 18.0
	if pos.y + sz.y > 712.0:
		pos.y = m.y - sz.y - 12.0
	_tip.position = pos


func _hide_tip() -> void:
	if _tip != null:
		_tip.visible = false


# ---------------------------------------------------------------- 刷新

func _refresh() -> void:
	_hide_tip()
	_render_tabs()
	_render_stats()
	_render_slots()
	_render_grid()
	_render_detail()


# ---------------------------------------------------------------- 小工具

func _mk_panel(parent: Control, pos: Vector2, sz: Vector2, bg: Color, radius: int = 4,
		border: Color = C_BORDER, bw: int = 1) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = sz
	p.custom_minimum_size = sz
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	if bw > 0:
		sb.set_border_width_all(bw)
		sb.border_color = border
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p


func _mk_label(parent: Control, text: String, pos: Vector2, sz: Vector2, fs: int = 14,
		color: Color = C_TEXT, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.size = sz
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


## 冷色径向光晕：给深色图标垫一层，避免和深色格子糊在一起
static var _glow_tex: Texture2D


static func _glow_texture() -> Texture2D:
	if _glow_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(0.56, 0.67, 0.88, 0.12))
		g.set_color(1, Color(0.56, 0.67, 0.88, 0.0))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 64
		t.height = 64
		_glow_tex = t
	return _glow_tex


## 图标块：优先加载贴图，缺失时回退成“色块 + 首字”，保证没有素材也能看清
func _icon_block(parent: Control, icon_path: String, fallback: String, pos: Vector2, sz: Vector2,
		tint: Color, fs: int = 14) -> void:
	var glow := TextureRect.new()
	glow.texture = _glow_texture()
	glow.position = pos
	glow.size = sz
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.stretch_mode = TextureRect.STRETCH_SCALE
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(glow)

	if icon_path != "" and ResourceLoader.exists(icon_path):
		var tr := TextureRect.new()
		# 顺序很重要：先关掉“按贴图原始尺寸撑开”，否则 1024 的原图会把控件顶大
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = sz
		tr.texture = load(icon_path) as Texture2D
		tr.position = pos
		tr.size = sz
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(tr)
		return
	var p := Panel.new()
	p.position = pos
	p.size = sz
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(tint.r * 0.18, tint.g * 0.18, tint.b * 0.18, 0.85)
	sb.set_corner_radius_all(3)
	sb.set_border_width_all(1)
	sb.border_color = Color(tint.r, tint.g, tint.b, 0.55)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	var l := _mk_label(p, fallback, Vector2.ZERO, sz, fs, tint, HORIZONTAL_ALIGNMENT_CENTER)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


# ---------------------------------------------------------------- 自检 / 截图

func _auto_test() -> void:
	await get_tree().process_frame
	var ok := true
	print("[rpg-test] data: stats=", RPGData.stats.size(), " slots=", RPGData.slots.size(),
		" items=", RPGData.items.size(), " tiers=", RPGData.tiers.size())
	if RPGData.stats.size() != 5 or RPGData.slots.size() != 6 or RPGData.items.size() < 20:
		ok = false

	# 属性 = 基础 + 装备
	var base_phy := RPG.stat_base("phy")
	var bonus_phy := RPG.stat_bonus("phy")
	var total_phy := RPG.stat_total("phy")
	print("[rpg-test] phy base=", base_phy, " bonus=", bonus_phy, " total=", total_phy,
		" rank=", RPG.stat_rank("phy")["rank"], " ratio=", RPG.stat_ratio("phy"))
	if total_phy != base_phy + bonus_phy:
		ok = false
	if str(RPG.stat_rank("phy")["rank"]) != "SSS":
		ok = false

	# 装备 / 卸下：加成与背包数量必须回得来（acc 槽初始为空）
	var cha_bonus_before := RPG.stat_bonus("cha")
	var bag_before := RPG.count_of("watch_brand")
	var equipped_ok := RPG.equip("watch_brand")
	print("[rpg-test] equip watch: ", equipped_ok, " cha_bonus ", cha_bonus_before, " -> ", RPG.stat_bonus("cha"),
		" 持有 ", bag_before, " -> ", RPG.count_of("watch_brand"))
	if not equipped_ok or RPG.stat_bonus("cha") != cha_bonus_before + 50:
		ok = false
	if RPG.count_of("watch_brand") != bag_before:
		ok = false
	var unequip_ok := RPG.unequip("acc")
	print("[rpg-test] unequip acc: ", unequip_ok, " cha_bonus=", RPG.stat_bonus("cha"),
		" 持有=", RPG.count_of("watch_brand"))
	if not unequip_ok or RPG.stat_bonus("cha") != cha_bonus_before or RPG.count_of("watch_brand") != bag_before:
		ok = false

	# 消耗品
	var phy_before := RPG.stat_base("phy")
	var drank := RPG.use_item("drink_energy")
	print("[rpg-test] use drink: ", drank, " base ", phy_before, " -> ", RPG.stat_base("phy"),
		" left=", RPG.count_of("drink_energy"))
	if not drank or RPG.stat_base("phy") != phy_before + 25:
		ok = false

	# 存档往返
	var snap := RPG.to_dict()
	var hp := RPG.stat_base("phy")
	RPG.reset()
	RPG.from_dict(snap)
	print("[rpg-test] roundtrip base_phy=", RPG.stat_base("phy"), " expect=", hp,
		" equip=", RPG.equipment, " bag=", RPG.inventory.size())
	if RPG.stat_base("phy") != hp:
		ok = false

	print("[rpg-test] RESULT = ", "PASS" if ok else "FAIL")
	get_tree().quit(0 if ok else 1)


func _shot_and_quit() -> void:
	await get_tree().create_timer(1.0).timeout
	var img := get_viewport().get_texture().get_image()
	var path := OS.get_environment("TIANSHU_SHOT")
	var err := img.save_png(path)
	print("[shot] ", path, " err=", err, " ", img.get_width(), "x", img.get_height())
	get_tree().quit()
