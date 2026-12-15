extends Control
## 角色 / 装备 / 道具 界面：参考《重生二》装备页的三栏布局
## 左：五维属性（图标 + 数值 + 条 + 段位）｜中：人物立绘 + 六个装备槽｜右：道具格
## 点/悬停道具 → 贴着格子弹出「道具卡」，装备 / 卸下 / 使用 / 关闭都在卡里（不再有底部详情条）
## 逻辑全在 RPG（状态）与 RPGData（数据）里，这里只负责画和转发操作。

const C_BG := Color(0.043, 0.047, 0.055)
const C_PANEL := Color(0.075, 0.082, 0.098)
const C_PANEL_HI := Color(0.105, 0.115, 0.135)
const C_BORDER := Color(0.165, 0.185, 0.215)
const C_TEXT := Color(0.91, 0.93, 0.95)
const C_MUTED := Color(0.53, 0.57, 0.62)
const C_DIM := Color(0.35, 0.38, 0.42)
## 格子底色贴近生成图标的背景色，让图标方块和格子融在一起
const C_TILE := Color(0.145, 0.155, 0.175)
## 属性长条统一用这一支柔和的灰绿（不按属性分色）
const C_BAR := Color(0.549, 0.655, 0.616)

const NavBar := preload("res://scripts/nav_bar.gd")

const GRID_COLS := 6
const CELL := 74
const GAP := 8
const MIN_CELLS := 30
## 道具卡固定宽度（含左右 content margin），避免被中文长句撑宽
const CARD_W := 238.0

## 人物立绘
const DOLL_PNG := "res://art/rpg/paperdoll.png"
const DOLL_HEIGHT := 430.0
const SLOT_SIZE := 56

## 槽位锚点：相对立绘矩形（x/y 为像素偏移），按立绘实测的人体比例摆放
const SLOT_OFFSET := {
	"head": Vector2(-58, 4),
	"hand": Vector2(-58, 187),
	"feet": Vector2(-58, 389),
	"vehicle": Vector2(186, 2),
	"body": Vector2(186, 112),
	"acc": Vector2(186, 205),
}

var _slot_filter := ""
var _inventory_summary: Label
var _inventory_scroll: ScrollContainer
var _cat := "all"

var _stat_box: VBoxContainer
var _stat_info_title: Label
var _stat_info_nums: Label
var _grid: GridContainer
var _tabs: HBoxContainer
var _slot_layer: Control
var _doll_rect := Rect2()

var _card: PanelContainer
var _card_icon: Control
var _card_title: Label
var _card_meta: Label
var _card_body: Label
var _card_diff_head: Label
var _card_diff_up: Label
var _card_diff_down: Label
var _card_actions: HBoxContainer
var _card_item := ""
var _card_pinned := false
var _hide_timer: Timer


# ---------------------------------------------------------------- 生命周期

func _ready() -> void:
	RPG.sync_game_state()
	_build_base()
	_build_attrs()
	_build_doll()
	_build_items()
	_build_card()
	RPG.changed.connect(_refresh)
	_refresh()
	if OS.get_environment("TIANSHU_RPG_TEST") == "1":
		_auto_test()
		return
	if OS.get_environment("TIANSHU_SHOT") != "":
		var tip_id := OS.get_environment("TIANSHU_SHOT_TIP")
		if tip_id != "":
			_hover_stat_by_id(tip_id)
		elif OS.get_environment("TIANSHU_SHOT_CARD") != "":
			_preview_card_by_id(OS.get_environment("TIANSHU_SHOT_CARD"))
		else:
			_click_item_by_id(OS.get_environment("TIANSHU_SHOT_ITEM"))
		_shot_and_quit()


func _build_base() -> void:
	var bg := ColorRect.new()
	bg.color = C_BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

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

	var nav := NavBar.new()
	nav.current = "装备"
	nav.tab_pressed.connect(_on_nav)
	add_child(nav)

	var mark := _mk_label(self, "天枢 · TIANSHU", Vector2(940, 636), Vector2(300, 40), 26, Color(1, 1, 1, 0.06))
	mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _on_nav(tab: String, scene: String) -> void:
	if tab == "装备":
		return
	if scene != "":
		SaveSystem.save_game()   # 离开页面时把这一页的改动落盘，自动存档才跟得上
		get_tree().change_scene_to_file(scene)
		return
	Toast.notify("「%s」还没接入这个分支" % tab)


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

	# 面板底部固定一条属性说明：悬停哪一行就显示哪一行的说明与构成，不会盖住别的东西
	var info_rule := ColorRect.new()
	info_rule.color = Color(0.20, 0.215, 0.24)
	info_rule.position = Vector2(22, 472)
	info_rule.size = Vector2(324, 1)
	info_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(info_rule)

	_stat_info_title = _mk_label(panel, "", Vector2(22, 482), Vector2(324, 20), 13, C_TEXT)
	_stat_info_title.clip_text = true
	_stat_info_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_stat_info_nums = _mk_label(panel, "", Vector2(22, 503), Vector2(324, 16), 11, C_MUTED)
	_stat_info_nums.clip_text = true
	_stat_info_nums.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_hide_stat_info()


func _render_stats() -> void:
	for c in _stat_box.get_children():
		_stat_box.remove_child(c)
		c.queue_free()
	for sid in RPGData.stat_order:
		var id := str(sid)
		var row := Control.new()
		row.custom_minimum_size = Vector2(368, 76)
		_stat_box.add_child(row)

		var info: Dictionary = RPGData.stats.get(id, {})

		_icon_block(row, str(info.get("icon", "")), str(info.get("n", id)).substr(0, 1),
			Vector2(18, 14), Vector2(40, 40), Color(str(info.get("color", "#ffffff"))), 16, 1.22)

		_mk_label(row, str(info.get("n", id)), Vector2(66, 16), Vector2(68, 22), 16, C_TEXT)

		# 电量式长条：整段只有一个柔和色，后面跟数字；不分属性色、不显示段位
		var bar := ProgressBar.new()
		bar.position = Vector2(140, 26)
		bar.size = Vector2(156, 10)
		bar.max_value = 1.0
		bar.value = RPG.stat_ratio(id)
		bar.show_percentage = false
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var bar_bg := StyleBoxFlat.new()
		bar_bg.bg_color = Color(0.150, 0.160, 0.180)
		bar_bg.set_corner_radius_all(5)
		bar_bg.set_border_width_all(1)
		bar_bg.border_color = Color(0.205, 0.215, 0.240)

		var bar_fill := StyleBoxFlat.new()
		bar_fill.bg_color = C_BAR
		bar_fill.set_corner_radius_all(5)

		bar.add_theme_stylebox_override("background", bar_bg)
		bar.add_theme_stylebox_override("fill", bar_fill)
		row.add_child(bar)

		_mk_label(row, str(RPG.stat_total(id)), Vector2(304, 8), Vector2(46, 26), 20,
			Color(0.94, 0.95, 0.96), HORIZONTAL_ALIGNMENT_RIGHT)

		var bonus := RPG.stat_bonus(id)
		if bonus != 0:
			_mk_label(row, "%s%d" % ["+" if bonus > 0 else "", bonus], Vector2(304, 38), Vector2(46, 14), 10,
				Color(0.58, 0.63, 0.60), HORIZONTAL_ALIGNMENT_RIGHT)

		row.mouse_entered.connect(_show_stat_info.bind(id))
		row.mouse_exited.connect(_hide_stat_info)


func _show_stat_info(id: String) -> void:
	var info: Dictionary = RPGData.stats.get(id, {})
	var desc := str(info.get("d", ""))
	_stat_info_title.text = str(info.get("n", id)) if desc == "" else "%s — %s" % [str(info.get("n", id)), desc]
	_stat_info_title.add_theme_color_override("font_color", C_TEXT)
	var bonus := RPG.stat_bonus(id)
	_stat_info_nums.text = "基础 %d%s ＝ %d ／ 上限 %d" % [
		RPG.stat_base(id), (" ＋ 装备 %d" % bonus) if bonus != 0 else "", RPG.stat_total(id), RPG.stat_cap(id)]


func _hide_stat_info() -> void:
	_stat_info_title.text = "把鼠标放到属性上查看说明"
	_stat_info_title.add_theme_color_override("font_color", C_DIM)
	_stat_info_nums.text = ""


## 截图用：模拟悬停在某个属性上
func _hover_stat_by_id(id: String) -> void:
	var idx := RPGData.stat_order.find(id)
	if idx >= 0 and idx < _stat_box.get_child_count():
		(_stat_box.get_child(idx) as Control).mouse_entered.emit()


# ---------------------------------------------------------------- 中：人物 + 槽位

func _build_doll() -> void:
	var area := Control.new()
	area.position = Vector2(400, 110)
	area.size = Vector2(320, 480)
	area.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(area)

	var draw_w := DOLL_HEIGHT * 0.42
	var pos := Vector2((area.size.x - draw_w) * 0.5, 24.0)
	_doll_rect = Rect2(pos, Vector2(draw_w, DOLL_HEIGHT))

	if ResourceLoader.exists(DOLL_PNG):
		var tr := TextureRect.new()
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture = load(DOLL_PNG) as Texture2D
		tr.position = pos
		tr.size = _doll_rect.size
		tr.modulate = Color(0.55, 0.58, 0.63, 0.92)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		area.add_child(tr)
	else:
		var doll := Doll.new()
		doll.position = pos
		doll.size = _doll_rect.size
		doll.modulate = Color(1, 1, 1, 0.9)
		doll.mouse_filter = Control.MOUSE_FILTER_IGNORE
		area.add_child(doll)

	_slot_layer = Control.new()
	_slot_layer.size = area.size
	_slot_layer.mouse_filter = Control.MOUSE_FILTER_PASS
	area.add_child(_slot_layer)


func _render_slots() -> void:
	for c in _slot_layer.get_children():
		_slot_layer.remove_child(c)
		c.queue_free()
	for s in RPGData.slots:
		var sid := str(s.get("id", ""))
		var off: Vector2 = SLOT_OFFSET.get(sid, Vector2.ZERO)
		var pos := _doll_rect.position + off
		var equipped := RPG.equipped_in(sid)

		var btn := Button.new()
		btn.flat = true
		btn.position = pos
		btn.size = Vector2(SLOT_SIZE, SLOT_SIZE)
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_slot_layer.add_child(btn)

		var bg := _mk_panel(btn, Vector2.ZERO, Vector2(SLOT_SIZE, SLOT_SIZE), C_TILE, 3,
			Color(0.28, 0.31, 0.36) if equipped == "" else Color(0.45, 0.48, 0.55), 1)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE

		if equipped != "":
			var it: Dictionary = RPGData.item(equipped)
			_icon_block(btn, str(it.get("icon", "")), str(it.get("n", "")).substr(0, 1),
				Vector2(6, 6), Vector2(44, 44), RPGData.rarity_color(int(it.get("rarity", 1))), 16)
		else:
			_mk_label(btn, str(s.get("n", sid)), Vector2(0, 16), Vector2(SLOT_SIZE, 24), 11, C_DIM, HORIZONTAL_ALIGNMENT_CENTER)

		_mk_label(btn, str(s.get("n", sid)) if equipped != "" else "空", Vector2(-10, SLOT_SIZE), Vector2(76, 14), 9,
			C_MUTED if equipped != "" else Color(0.28, 0.30, 0.34), HORIZONTAL_ALIGNMENT_CENTER)

		if equipped == "":
			btn.tooltip_text = "查看可穿戴的%s" % RPGData.slot_name(sid)
		btn.pressed.connect(_on_slot.bind(sid, btn))
		if equipped != "":
			btn.mouse_entered.connect(_hover_item.bind(equipped, btn))
			btn.mouse_exited.connect(_unhover_item)


func _on_slot(sid: String, btn: Button) -> void:
	var id := RPG.equipped_in(sid)
	if id == "":
		_on_cat("all", sid)
		return
	_click_item(id, btn)


# ---------------------------------------------------------------- 右：道具

func _build_items() -> void:
	var panel := _mk_panel(self, Vector2(716, 96), Vector2(524, 540), C_PANEL, 4, C_BORDER)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP

	_mk_label(panel, "道具", Vector2(22, 16), Vector2(120, 26), 18, C_TEXT)

	_inventory_summary = _mk_label(panel, "", Vector2(106, 16), Vector2(394, 26),
		12, C_MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	_tabs = HBoxContainer.new()
	_tabs.position = Vector2(20, 52)
	_tabs.size = Vector2(486, 22)
	_tabs.add_theme_constant_override("separation", 2)
	panel.add_child(_tabs)

	var scroll := ScrollContainer.new()
	_inventory_scroll = scroll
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
		_tabs.remove_child(c)
		c.queue_free()
	for c in RPGData.categories:
		var cid := str(c.get("id", ""))
		var active := cid == _cat and _slot_filter == ""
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


func _on_cat(cid: String, slot_id: String = "") -> void:
	_slot_filter = slot_id
	_inventory_scroll.scroll_vertical = 0
	_cat = cid
	_card_pinned = false
	_card_item = ""
	_hide_card()
	_refresh()


func _render_grid() -> void:
	# 先摘出容器再排队删除：queue_free 只安排帧末释放，旧格子本帧仍会参与网格布局
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	var entries: Array = []
	for e in RPG.entries_in(_cat):
		var id := str(e.get("id", ""))
		if not RPGData.has_item(id) or int(e.get("n", 0)) <= 0:
			continue
		if _slot_filter != "" and str(RPGData.item(id).get("slot", "")) != _slot_filter:
			continue
		entries.append(e)
	if _slot_filter != "":
		var count_text := "%d 件可穿戴" % entries.size() if entries.size() else "暂无可穿戴装备"
		_inventory_summary.text = "%s · %s　点击「全部」返回" % [RPGData.slot_name(_slot_filter), count_text]
	else:
		_inventory_summary.text = "%d 种道具　·　点击空槽筛选装备" % entries.size()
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
	var selected := id == _card_item

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(CELL, CELL)
	btn.size = Vector2(CELL, CELL)
	btn.flat = true
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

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

	btn.pressed.connect(_click_item.bind(id, btn))
	btn.mouse_entered.connect(_hover_item.bind(id, btn))
	btn.mouse_exited.connect(_unhover_item)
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


# ---------------------------------------------------------------- 道具卡（替代原来的底部详情条）

func _build_card() -> void:
	_card = PanelContainer.new()
	_card.visible = false
	_card.z_index = 200
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.072, 0.079, 0.094, 0.985)
	sb.set_corner_radius_all(5)
	sb.set_border_width_all(1)
	sb.border_color = Color(0.27, 0.30, 0.35)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	sb.shadow_color = Color(0, 0, 0, 0.55)
	sb.shadow_size = 10
	_card.add_theme_stylebox_override("panel", sb)
	_card.custom_minimum_size = Vector2(CARD_W, 0)
	add_child(_card)

	# 悬停移出时延迟收起，避免鼠标划过卡片边缘时闪烁
	_hide_timer = Timer.new()
	_hide_timer.one_shot = true
	_hide_timer.wait_time = 0.18
	_hide_timer.timeout.connect(_hide_card)
	add_child(_hide_timer)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_card.add_child(box)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 9)
	box.add_child(head)

	_card_icon = Control.new()
	_card_icon.custom_minimum_size = Vector2(42, 42)
	head.add_child(_card_icon)

	var title_box := VBoxContainer.new()
	title_box.add_theme_constant_override("separation", 2)
	head.add_child(title_box)

	_card_title = Label.new()
	_card_title.add_theme_font_size_override("font_size", 15)
	title_box.add_child(_card_title)

	_card_meta = Label.new()
	_card_meta.add_theme_font_size_override("font_size", 10)
	_card_meta.add_theme_color_override("font_color", C_MUTED)
	title_box.add_child(_card_meta)

	_card_body = Label.new()
	_card_body.add_theme_font_size_override("font_size", 11)
	_card_body.add_theme_color_override("font_color", Color(0.80, 0.84, 0.88))
	_card_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_card_body.custom_minimum_size = Vector2(CARD_W - 26.0, 0)
	box.add_child(_card_body)

	# 换装对比：换成这一件之后各属性的增减（只对未装备的可装备物品显示）
	_card_diff_head = _card_label(box, 10, C_MUTED)
	_card_diff_up = _card_label(box, 11, Color(0.56, 0.80, 0.62))
	_card_diff_down = _card_label(box, 11, Color(0.84, 0.55, 0.53))

	_card_actions = HBoxContainer.new()
	_card_actions.add_theme_constant_override("separation", 6)
	box.add_child(_card_actions)


func _card_label(parent: Control, fs: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(CARD_W - 26.0, 0)
	l.visible = false
	parent.add_child(l)
	return l


## 穿上这件后相对当前同槽装备的属性变化；不可装备或已装备时返回空串
func _equip_diff(id: String, it: Dictionary) -> String:
	var slot := str(it.get("slot", ""))
	if slot == "" or RPG.is_equipped(id):
		return ""
	var cur := RPG.equipped_in(slot)
	var cur_bonus: Dictionary = RPGData.item(cur).get("bonus", {}) if cur != "" else {}
	var new_bonus: Dictionary = it.get("bonus", {})
	var up: Array = []
	var down: Array = []
	for sid in RPGData.stat_order:
		var k := str(sid)
		var d := int(new_bonus.get(k, 0)) - int(cur_bonus.get(k, 0))
		if d > 0:
			up.append("%s +%d" % [RPGData.stat_name(k), d])
		elif d < 0:
			down.append("%s −%d" % [RPGData.stat_name(k), -d])
	var head := "穿上后" if cur == "" else "换上后 · 替换 %s" % str(RPGData.item(cur).get("n", cur))
	if up.is_empty() and down.is_empty():
		return "%s\n属性不变" % head
	return "%s\n%s\n%s" % [head, " · ".join(up), " · ".join(down)]


func _fill_card(id: String) -> void:
	# 同理：旧按钮若还挂在容器里，会被算进卡片的最小高度，卡片会莫名变高
	for c in _card_icon.get_children():
		_card_icon.remove_child(c)
		c.queue_free()
	for c in _card_actions.get_children():
		_card_actions.remove_child(c)
		c.queue_free()
	if id == "" or not RPGData.has_item(id):
		return

	var it: Dictionary = RPGData.item(id)
	var rarity := int(it.get("rarity", 1))
	_icon_block(_card_icon, str(it.get("icon", "")), str(it.get("n", id)).substr(0, 1),
		Vector2.ZERO, Vector2(42, 42), RPGData.rarity_color(rarity), 16)

	_card_title.text = str(it.get("n", id))
	_card_title.add_theme_color_override("font_color", RPGData.rarity_color(maxi(rarity, 2)))

	var cat := str(it.get("cat", "other"))
	var kind := "消耗品"
	if cat != "cons":
		var slot_id := str(it.get("slot", ""))
		kind = RPGData.slot_name(slot_id) if slot_id != "" else RPGData.category_name(cat)
	_card_meta.text = "%s ｜ 持有 %d%s" % [kind, RPG.count_of(id), " ｜ 已装备" if RPG.is_equipped(id) else ""]

	var lines: Array = []
	var desc := str(it.get("d", ""))
	if not desc.is_empty():
		lines.append(desc)
	for b in RPGData.bonus_lines(it.get("bonus", {})):
		lines.append(str(b))
	for u in RPGData.bonus_lines(it.get("use", {})):
		lines.append("使用：" + str(u))
	_card_body.text = "\n".join(lines)

	var diff := _equip_diff(id, it)
	var diff_lines := diff.split("\n") if diff != "" else PackedStringArray()
	_card_diff_head.visible = diff_lines.size() > 0
	_card_diff_up.visible = diff_lines.size() > 1 and diff_lines[1] != "属性不变"
	_card_diff_down.visible = diff_lines.size() > 2
	_card_diff_head.text = diff_lines[0] if diff_lines.size() > 0 else ""
	_card_diff_up.text = diff_lines[1] if _card_diff_up.visible else ""
	_card_diff_down.text = diff_lines[2] if _card_diff_down.visible else ""

	if not _card_pinned:
		return
	if RPG.is_equipped(id):
		_card_actions.add_child(_card_button("同槽", _on_cat.bind("all", RPG.item_slot(id))))
		_card_actions.add_child(_card_button("卸下", func(): RPG.unequip(RPG.item_slot(id))))
	elif str(it.get("slot", "")) != "":
		_card_actions.add_child(_card_button("装备", func(): RPG.equip(id)))
	if not (it.get("use", {}) as Dictionary).is_empty():
		_card_actions.add_child(_card_button("使用", func(): RPG.use_item(id)))
	_card_actions.add_child(_card_button("关闭", func():
		_card_pinned = false
		_card_item = ""
		_hide_card()
		_refresh()
	))


func _card_button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(62, 26)
	b.add_theme_font_size_override("font_size", 12)
	b.add_theme_color_override("font_color", C_TEXT)
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.140, 0.155, 0.180)
	sb.set_corner_radius_all(3)
	sb.set_border_width_all(1)
	sb.border_color = Color(0.26, 0.29, 0.34)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	b.add_theme_stylebox_override("normal", sb)

	var hover := sb.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.195, 0.215, 0.255)
	hover.border_color = Color(0.38, 0.42, 0.48)
	b.add_theme_stylebox_override("hover", hover)

	var press := sb.duplicate() as StyleBoxFlat
	press.bg_color = Color(0.105, 0.115, 0.135)
	b.add_theme_stylebox_override("pressed", press)

	b.pressed.connect(func():
		cb.call()
		_refresh()
	)
	return b


func _show_card(id: String, pinned: bool, anchor: Control) -> void:
	if anchor == null or not is_instance_valid(anchor):
		return
	_show_card_at(id, pinned, anchor.get_global_rect())


func _show_card_at(id: String, pinned: bool, a: Rect2) -> void:
	if id == "" or not RPGData.has_item(id):
		return
	_card_item = id
	_card_pinned = pinned
	_fill_card(id)
	_card.visible = true
	_card.reset_size()

	# 宽度锁死：中文长句会把 Label 的最小宽度撑得很大，卡片就变成一大块黑
	var min_sz := _card.get_combined_minimum_size()
	var sz := Vector2(CARD_W + 24.0, min_sz.y)
	_card.size = sz

	# 位置策略：优先贴在被点格子的左右，绝不压住它；两侧都放不下才上下让位
	var gap := 10.0
	var left_x := a.position.x - sz.x - gap
	var right_x := a.end.x + gap
	var y := clampf(a.position.y + a.size.y * 0.5 - sz.y * 0.5, 188.0, 704.0 - sz.y)
	var place: Vector2
	if left_x >= 724.0:
		place = Vector2(left_x, y)
	elif right_x + sz.x <= 1248.0:
		place = Vector2(right_x, y)
	else:
		var cx := clampf(a.position.x + a.size.x * 0.5 - sz.x * 0.5, 724.0, 1248.0 - sz.x)
		var below := a.end.y + gap
		var above := a.position.y - sz.y - gap
		if below + sz.y <= 704.0:
			place = Vector2(cx, below)
		elif above >= 188.0:
			place = Vector2(cx, above)
		else:
			place = Vector2(clampf(left_x, 724.0, 1248.0 - sz.x), y)
	_card.position = place


func _hide_card() -> void:
	if _card != null:
		_card.visible = false


func _hover_item(id: String, anchor: Control) -> void:
	if _hide_timer != null:
		_hide_timer.stop()
	if _card_pinned:
		return
	_show_card(id, false, anchor)


func _unhover_item() -> void:
	if _card_pinned or _hide_timer == null:
		return
	_hide_timer.start()


## 点一下就直接穿戴（可装备且当前未装备时）；消耗品只弹卡不触发
func _click_item(id: String, anchor: Control) -> void:
	if _hide_timer != null:
		_hide_timer.stop()
	var rect := anchor.get_global_rect()
	var it: Dictionary = RPGData.item(id)
	var slot := str(it.get("slot", ""))
	if slot != "" and not RPG.is_equipped(id):
		if RPG.equip(id):
			Toast.notify("已装备　%s" % str(it.get("n", id)))
	_show_card_at(id, true, rect)
	_render_grid()   # 让选中格的亮边跟着走


# ---------------------------------------------------------------- 刷新

func _refresh() -> void:
	_render_tabs()
	_render_stats()
	_render_slots()
	_render_grid()
	if _card_pinned and _card_item != "":
		if RPG.count_of(_card_item) <= 0 and not RPG.is_equipped(_card_item):
			_card_pinned = false
			_card_item = ""
			_hide_card()
		else:
			_fill_card(_card_item)
	elif not _card_pinned:
		_hide_card()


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
		tint: Color, fs: int = 14, brighten: float = 1.0) -> void:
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
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = sz
		tr.texture = load(icon_path) as Texture2D
		tr.position = pos
		tr.size = sz
		tr.modulate = Color(brighten, brighten, brighten, 1.0)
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


## 立绘缺失时的兜底剪影
class Doll extends Control:
	func _draw() -> void:
		var cx := size.x * 0.5
		var body := Color(0.205, 0.225, 0.26)
		var edge := Color(0.27, 0.30, 0.345)
		draw_circle(Vector2(cx, 24), 22, body)
		draw_arc(Vector2(cx, 24), 22, 0, TAU, 48, edge, 1.5)
		draw_rect(Rect2(cx - 6, 44, 12, 16), body)
		var torso := PackedVector2Array([
			Vector2(cx - 30, 58), Vector2(cx + 30, 58),
			Vector2(cx + 24, 170), Vector2(cx - 24, 170),
		])
		draw_colored_polygon(torso, body)
		draw_polyline(PackedVector2Array([torso[0], torso[1], torso[2], torso[3], torso[0]]), edge, 1.5)
		draw_rect(Rect2(cx - 24, 166, 48, 22), body)
		draw_rect(Rect2(cx - 45, 64, 14, 96), body)
		draw_rect(Rect2(cx + 31, 64, 14, 96), body)
		draw_rect(Rect2(cx - 22, 186, 18, 100), body)
		draw_rect(Rect2(cx + 4, 186, 18, 100), body)
		draw_rect(Rect2(cx - 24, 286, 22, 10), body)
		draw_rect(Rect2(cx + 2, 286, 22, 10), body)


# ---------------------------------------------------------------- 自检 / 截图

func _click_item_by_id(id: String) -> void:
	var entries := RPG.entries_in(_cat)
	var kids := _grid.get_children()
	for i in entries.size():
		if str(entries[i].get("id", "")) == id and i < kids.size() and kids[i] is Button:
			(kids[i] as Button).pressed.emit()
			return


## 只把道具卡钉出来、不触发穿戴（截图与检查卡片内容用）
func _preview_card_by_id(id: String) -> void:
	var entries := RPG.entries_in(_cat)
	var kids := _grid.get_children()
	for i in entries.size():
		if str(entries[i].get("id", "")) == id and i < kids.size() and kids[i] is Button:
			_show_card_at(id, true, (kids[i] as Button).get_global_rect())
			_render_grid()
			return


func _auto_test() -> void:
	await get_tree().process_frame
	var ok := true
	print("[rpg-test] data: stats=", RPGData.stats.size(), " slots=", RPGData.slots.size(),
		" items=", RPGData.items.size(), " tiers=", RPGData.tiers.size())
	if RPGData.stats.size() != 5 or RPGData.slots.size() != 6 or RPGData.items.size() < 20:
		ok = false

	var base_phy := RPG.stat_base("phy")
	var bonus_phy := RPG.stat_bonus("phy")
	var total_phy := RPG.stat_total("phy")
	print("[rpg-test] phy base=", base_phy, " bonus=", bonus_phy, " total=", total_phy,
		" rank=", RPG.stat_rank("phy")["rank"], " ratio=", RPG.stat_ratio("phy"))
	if total_phy != base_phy + bonus_phy:
		ok = false
	if str(RPG.stat_rank("phy")["rank"]) != "SSS":
		ok = false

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

	var phy_before := RPG.stat_base("phy")
	var drank := RPG.use_item("drink_energy")
	print("[rpg-test] use drink: ", drank, " base ", phy_before, " -> ", RPG.stat_base("phy"),
		" left=", RPG.count_of("drink_energy"))
	if not drank or RPG.stat_base("phy") != phy_before + 25:
		ok = false

	var snap := RPG.to_dict()
	var hp := RPG.stat_base("phy")
	RPG.reset()
	RPG.from_dict(snap)
	print("[rpg-test] roundtrip base_phy=", RPG.stat_base("phy"), " expect=", hp,
		" equip=", RPG.equipment, " bag=", RPG.inventory.size())
	if RPG.stat_base("phy") != hp:
		ok = false

	# 堆叠上限：初始档里已有 6 瓶，再给 130 个必须拆成多堆，单堆不许超过 99
	RPG.reset()
	var energy_before := RPG.count_of("drink_energy")
	RPG.add_item("drink_energy", 130)
	var stacks_ok := true
	var total := 0
	for e in RPG.inventory:
		if str(e.get("id", "")) == "drink_energy":
			total += int(e.get("n", 0))
			if int(e.get("n", 0)) > 99:
				stacks_ok = false
	print("[rpg-test] stack 上限: total=", total, " expect=", energy_before + 130, " 单堆均<=99: ", stacks_ok)
	if total != energy_before + 130 or not stacks_ok:
		ok = false

	# 无效数量：不给东西、不发信号、返回 false
	var before := RPG.count_of("cigarette")
	var zero_ok := not RPG.add_item("cigarette", 0)
	var neg_ok := not RPG.remove_item("cigarette", -2)
	print("[rpg-test] add_item(0)=", not zero_ok, " remove_item(-2)=", not neg_ok, " 持有 ", before, " -> ", RPG.count_of("cigarette"))
	if not zero_ok or not neg_ok or RPG.count_of("cigarette") != before:
		ok = false

	# 读档校验：未知槽位 / 槽位与物品不符 / 物品不在背包里的装备，都要被丢掉
	var dirty := RPG.to_dict()
	dirty["equipment"] = {
		"head": "helm_tactical",      # 合法
		"bogus": "watch_brand",       # 槽位没声明过
		"hand": "watch_brand",        # 物品的 slot 是 acc，与键不符
		"acc": "exo_gauntlet",        # 物品不在背包里
	}
	dirty["inventory"] = [
		{ "id": "helm_tactical", "n": 1, "new": false },
		{ "id": "drink_energy", "n": 250, "new": false },  # 超上限，应拆开
		{ "id": "cigarette", "n": 0, "new": false },       # 脏条目，应丢弃
		{ "id": "no_such_item", "n": 3, "new": false },    # 未知物品，应丢弃
	]
	RPG.from_dict(dirty)
	var eq_ok := RPG.equipment.size() == 1 and str(RPG.equipment.get("head", "")) == "helm_tactical"
	var inv_ok := RPG.count_of("drink_energy") == 250 and RPG.count_of("cigarette") == 0
	print("[rpg-test] 读档校验 equipment=", RPG.equipment, " energy=", RPG.count_of("drink_energy"),
		" cigarette=", RPG.count_of("cigarette"), " 条目数=", RPG.inventory.size())
	if not eq_ok or not inv_ok:
		ok = false

	# 换装对比：未装备的可装备物品给出相对同槽的增减；已装备 / 不可装备的不给
	RPG.reset()
	var d1 := _equip_diff("exo_gauntlet", RPGData.item("exo_gauntlet"))
	var d2 := _equip_diff("gloves_work", RPGData.item("gloves_work"))
	var d3 := _equip_diff("drink_energy", RPGData.item("drink_energy"))
	print("[rpg-test] equip_diff 外骨骼=", d1.replace("\n", " | "), " 已装备='", d2, "' 消耗品='", d3, "'")
	if not d1.begins_with("换上后") or not d1.contains("体能 +55") or d2 != "" or d3 != "":
		ok = false
	RPG.unequip("hand")
	var d4 := _equip_diff("exo_gauntlet", RPGData.item("exo_gauntlet"))
	print("[rpg-test] equip_diff 空槽=", d4.replace("\n", " | "))
	if not d4.begins_with("穿上后") or not d4.contains("体能 +60"):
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
