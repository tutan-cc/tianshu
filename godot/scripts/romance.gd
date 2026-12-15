extends Control
## 恋爱页：可攻略对象的卡片墙 + 好感详情。
## 数据：data/romance.json（候选人 / 阶段 / 互动）。好感直接用 GameState.bonds[id]（0–100），
## 所以联系人里聊出来的羁绊、剧情里给的好感，都会在这里同步。
## 没遇见的对象（好感 0 且没有 met_<id> 标记）只显示剪影，卡片上写“在剧情里遇见她”。

const NavBar := preload("res://scripts/nav_bar.gd")
const DATA_PATH := "res://data/romance.json"

const C_BG := Color(0.043, 0.047, 0.055)
const C_PANEL := Color(0.075, 0.082, 0.098)
const C_BORDER := Color(0.165, 0.185, 0.215)
const C_TEXT := Color(0.91, 0.93, 0.95)
const C_MUTED := Color(0.53, 0.57, 0.62)
const C_DIM := Color(0.35, 0.38, 0.42)
const C_HEART := Color(0.93, 0.33, 0.30)
const C_BAR := Color(0.72, 0.40, 0.46)
const C_LOCK_BG := Color(0.055, 0.060, 0.070)
const C_LOCK_LINE := Color(0.120, 0.130, 0.150)

const CARD_W := 196.0
const CARD_H := 252.0
const CARD_GAP := 22.0
const GRID_X := 70.0
const GRID_Y := 158.0
const PER_ROW := 4

const PANEL_W := 620.0
const PANEL_H := 396.0

var _order: Array = []
var _defs: Dictionary = {}
var _stages: Array = []
var _actions: Array = []

var _grid: Control
var _overlay: Control
var _detail: Control
var _open_id := ""


# ---------------------------------------------------------------- 生命周期

func _ready() -> void:
	_load_data()
	_build_base()
	_build_header()
	_grid = Control.new()
	_grid.set_anchors_preset(Control.PRESET_FULL_RECT)
	_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_grid)
	_refresh()
	if GameState and not GameState.changed.is_connected(_on_state_changed):
		GameState.changed.connect(_on_state_changed)
	if OS.get_environment("TIANSHU_ROMANCE_TEST") == "1":
		_auto_test()
		return
	var shot := OS.get_environment("TIANSHU_SHOT")
	if shot != "":
		var open_id := OS.get_environment("TIANSHU_SHOT_OPEN")
		if open_id != "":
			_open_detail(open_id)
		_shot_and_quit()


func _exit_tree() -> void:
	if GameState and GameState.changed.is_connected(_on_state_changed):
		GameState.changed.disconnect(_on_state_changed)


func _unhandled_input(event: InputEvent) -> void:
	if _open_id != "" and event.is_action_pressed("ui_cancel"):
		_close_detail()
		get_viewport().set_input_as_handled()


func _on_state_changed() -> void:
	_refresh()
	if _open_id != "":
		_fill_detail(_open_id)


# ---------------------------------------------------------------- 数据

func _load_data() -> void:
	var f := FileAccess.open(DATA_PATH, FileAccess.READ)
	if f == null:
		push_error("Romance: 打不开 " + DATA_PATH)
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Romance: JSON 解析失败 " + DATA_PATH)
		return
	var d: Dictionary = parsed
	_stages = d.get("stages", [])
	_actions = d.get("actions", [])
	for c in d.get("candidates", []):
		if c is Dictionary and str(c.get("id", "")) != "":
			var id := str(c["id"])
			if not _defs.has(id):
				_order.append(id)
			_defs[id] = c


func _stage_index(bond: int) -> int:
	var idx := 0
	for i in _stages.size():
		if bond >= int((_stages[i] as Dictionary).get("min", 0)):
			idx = i
	return idx


func _stage(bond: int) -> Dictionary:
	if _stages.is_empty():
		return { "n": "陌生", "c": "#8a9199" }
	return _stages[_stage_index(bond)]


func _bond(id: String) -> int:
	return clampi(int(GameState.bonds.get(id, 0)), 0, 100)


func _unlocked(id: String) -> bool:
	return _bond(id) > 0 or GameState.flags.has("met_" + id)


func _display_name(id: String) -> String:
	var info := Contacts.info(id)
	var n := str(info.get("n", ""))
	if n == "":
		n = str((_defs.get(id, {}) as Dictionary).get("n", id))
	return n


func _role_of(id: String) -> String:
	var info := Contacts.info(id)
	return str(info.get("r", ""))


# ---------------------------------------------------------------- 底图与顶栏

func _build_base() -> void:
	var bg := ColorRect.new()
	bg.color = C_BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var map_bg := MapBackdrop.new()
	map_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	map_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(map_bg)

	var nav := NavBar.new()
	nav.current = "恋爱"
	nav.tab_pressed.connect(_on_nav)
	add_child(nav)

	var mark := _mk_label(self, "天枢 · TIANSHU", Vector2(940, 636), Vector2(300, 40), 26, Color(1, 1, 1, 0.06))
	mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _on_nav(tab: String, scene: String) -> void:
	if tab == "恋爱":
		return
	if scene != "":
		SaveSystem.save_game()   # 离开页面时把这一页的改动落盘，自动存档才跟得上
		get_tree().change_scene_to_file(scene)
		return
	Toast.notify("「%s」还没接入这个分支" % tab)


func _build_header() -> void:
	_mk_label(self, "恋爱", Vector2(GRID_X, 78), Vector2(220, 46), 34, C_TEXT)
	_mk_label(self, "L O V E   L I N E S", Vector2(GRID_X + 2, 122), Vector2(320, 14), 9, C_DIM)


# ---------------------------------------------------------------- 卡片墙

func _refresh() -> void:
	if _grid == null:
		return
	for c in _grid.get_children():
		c.queue_free()
	var known := 0
	for i in _order.size():
		var id := str(_order[i])
		if _unlocked(id):
			known += 1
		var col := i % PER_ROW
		var row := i / PER_ROW
		var pos := Vector2(GRID_X + float(col) * (CARD_W + CARD_GAP),
			GRID_Y + float(row) * (CARD_H + CARD_GAP))
		_mk_card(id, pos)
	# 空出来的那格放汇总卡：认识进度 + 一句话规则
	var col_end := _order.size() % PER_ROW
	var row_end := _order.size() / PER_ROW
	_mk_summary_card(known, _order.size(),
		Vector2(GRID_X + float(col_end) * (CARD_W + CARD_GAP),
			GRID_Y + float(row_end) * (CARD_H + CARD_GAP)))


func _mk_summary_card(known: int, total: int, pos: Vector2) -> void:
	var root := Control.new()
	root.position = pos
	root.size = Vector2(CARD_W, CARD_H)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grid.add_child(root)
	var panel := Panel.new()
	panel.size = Vector2(CARD_W, CARD_H)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.052, 0.056, 0.064)
	sb.set_corner_radius_all(8)
	sb.set_border_width_all(1)
	sb.border_color = Color(0.115, 0.122, 0.138)
	panel.add_theme_stylebox_override("panel", sb)
	root.add_child(panel)
	_mk_label(panel, "已认识 %d / %d" % [known, total], Vector2(16, 96), Vector2(CARD_W - 32, 28), 20,
		C_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	var tip := _mk_label(panel, "在剧情或联系人里遇见她，\n查看详情，了解下一阶段",
		Vector2(18, 132), Vector2(CARD_W - 36, 44), 11, C_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _mk_card(id: String, pos: Vector2) -> void:
	var unlocked := _unlocked(id)
	var bond := _bond(id)
	var stage: Dictionary = _stage(bond)
	var def: Dictionary = _defs.get(id, {})

	var root := Control.new()
	root.position = pos
	root.size = Vector2(CARD_W, CARD_H)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			if unlocked:
				_open_detail(id)
			else:
				Toast.notify("「%s」还没遇见：%s" % [_display_name(id), str(def.get("hint", "在剧情里先遇见她"))]))
	_grid.add_child(root)

	var frame := Panel.new()
	frame.position = Vector2.ZERO
	frame.size = Vector2(CARD_W, CARD_H)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var sb := StyleBoxFlat.new()
	sb.bg_color = C_PANEL if unlocked else C_LOCK_BG
	sb.set_corner_radius_all(8)
	sb.set_border_width_all(1)
	sb.border_color = C_BORDER if unlocked else C_LOCK_LINE
	frame.add_theme_stylebox_override("panel", sb)
	root.add_child(frame)

	# 立绘：未解锁时压成剪影
	var icon := str(Contacts.info(id).get("icon", ""))
	var portrait_h := CARD_H
	if icon != "" and ResourceLoader.exists(icon):
		var tr := TextureRect.new()
		tr.texture = load(icon) as Texture2D
		tr.position = Vector2.ZERO
		tr.size = Vector2(CARD_W, portrait_h)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.modulate = Color(1, 1, 1, 1) if unlocked else Color(0.03, 0.03, 0.04, 1)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(tr)

	# 未解锁：盖一层近全黑的蒙版，压成干净的剪影（只靠 modulate 会偏亮）
	if not unlocked:
		var mask := ColorRect.new()
		mask.color = Color(0, 0, 0, 0.968)
		mask.position = Vector2.ZERO
		mask.size = Vector2(CARD_W, CARD_H)
		mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(mask)

	# 底部压暗，保证名字和百分比读得清
	var fade := TextureRect.new()
	fade.texture = _fade_texture(Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.92))
	fade.position = Vector2(0, CARD_H - 120)
	fade.size = Vector2(CARD_W, 120)
	fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fade.stretch_mode = TextureRect.STRETCH_SCALE
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(fade)

	var name_text := _display_name(id) if unlocked else "？？？"
	_mk_label(frame, name_text, Vector2(12, CARD_H - 52), Vector2(CARD_W - 70, 22), 16,
		C_TEXT if unlocked else C_DIM)
	var sub_text := _role_of(id) if unlocked else "未解锁"
	if unlocked:
		var tag := str(def.get("tag", ""))
		var role := _role_of(id)
		if tag != "" and tag != role:
			sub_text = "%s · %s" % [role, tag]
	_mk_label(frame, sub_text, Vector2(12, CARD_H - 30), Vector2(CARD_W - 30, 16), 10,
		C_MUTED if unlocked else C_DIM)

	# 右下角：心形 + 好感百分比
	if unlocked:
		var heart := HeartIcon.new()
		heart.position = Vector2(CARD_W - 74, CARD_H - 40)
		heart.size = Vector2(16, 16)
		heart.color = C_HEART
		heart.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(heart)
		var pct := _mk_label(frame, "%d%%" % bond, Vector2(CARD_W - 54, CARD_H - 42),
			Vector2(44, 20), 15, C_TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
		pct.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
		pct.add_theme_constant_override("shadow_offset_x", 0)
		pct.add_theme_constant_override("shadow_offset_y", 1)
		# 阶段名，放在百分比下面的小字（未解锁时是提示语）
		_mk_label(frame, str(stage.get("n", "")), Vector2(CARD_W - 84, CARD_H - 22),
			Vector2(74, 14), 10, Color.html(str(stage.get("c", "#8a9199"))), HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		var hint := _mk_label(frame, str(def.get("hint", "")), Vector2(12, CARD_H - 16),
			Vector2(CARD_W - 24, 12), 9, C_DIM)
		hint.clip_text = true

	# 悬停时边框亮一点
	root.mouse_entered.connect(func() -> void:
		sb.border_color = Color(0.32, 0.35, 0.40) if unlocked else Color(0.20, 0.21, 0.24))
	root.mouse_exited.connect(func() -> void:
		sb.border_color = C_BORDER if unlocked else C_LOCK_LINE)


func _fade_texture(top: Color, bottom: Color) -> Texture2D:
	var g := Gradient.new()
	g.colors = PackedColorArray([top, bottom])
	g.offsets = PackedFloat32Array([0.0, 1.0])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 8
	gt.height = 64
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	return gt


# ---------------------------------------------------------------- 详情

func _open_detail(id: String) -> void:
	_open_id = id
	if _overlay == null:
		_overlay = Control.new()
		_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
		_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
		add_child(_overlay)
		var dim := ColorRect.new()
		dim.color = Color(0.01, 0.012, 0.015, 0.78)
		dim.set_anchors_preset(Control.PRESET_FULL_RECT)
		dim.mouse_filter = Control.MOUSE_FILTER_STOP
		_overlay.add_child(dim)
		_detail = Control.new()
		_detail.position = Vector2((1280.0 - PANEL_W) * 0.5, (720.0 - PANEL_H) * 0.5)
		_detail.size = Vector2(PANEL_W, PANEL_H)
		_overlay.add_child(_detail)
	_fill_detail(id)
	_overlay.visible = true


func _close_detail() -> void:
	_open_id = ""
	if _overlay:
		_overlay.visible = false


func _fill_detail(id: String) -> void:
	if _detail == null:
		return
	for c in _detail.get_children():
		c.queue_free()
	var def: Dictionary = _defs.get(id, {})
	var bond := _bond(id)
	var stage: Dictionary = _stage(bond)

	var panel := Panel.new()
	panel.position = Vector2.ZERO
	panel.size = Vector2(PANEL_W, PANEL_H)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.062, 0.068, 0.080)
	sb.set_corner_radius_all(10)
	sb.set_border_width_all(1)
	sb.border_color = C_BORDER
	panel.add_theme_stylebox_override("panel", sb)
	_detail.add_child(panel)

	# 左：立绘
	var frame := Panel.new()
	frame.position = Vector2(24, 24)
	frame.size = Vector2(196, 196)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var fsb := StyleBoxFlat.new()
	fsb.bg_color = C_LOCK_BG
	fsb.set_corner_radius_all(8)
	fsb.set_border_width_all(1)
	fsb.border_color = C_BORDER
	frame.add_theme_stylebox_override("panel", fsb)
	panel.add_child(frame)
	var icon := str(Contacts.info(id).get("icon", ""))
	if icon != "" and ResourceLoader.exists(icon):
		var tr := TextureRect.new()
		tr.texture = load(icon) as Texture2D
		tr.size = Vector2(196, 196)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(tr)

	# 右：名字 / 身份 / 阶段 / 设定
	_mk_label(panel, _display_name(id), Vector2(244, 26), Vector2(300, 34), 26, C_TEXT)
	var role_line := "%s · %s" % [_role_of(id), str(def.get("tag", ""))]
	if str(def.get("tag", "")) == "" or str(def.get("tag", "")) == _role_of(id):
		role_line = _role_of(id)
	_mk_label(panel, role_line, Vector2(244, 62), Vector2(330, 18), 12, C_MUTED)

	var chip := Panel.new()
	chip.position = Vector2(244, 88)
	chip.size = Vector2(96, 26)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var csb := StyleBoxFlat.new()
	csb.bg_color = Color(0.11, 0.12, 0.14)
	csb.set_corner_radius_all(13)
	csb.set_border_width_all(1)
	csb.border_color = Color.html(str(stage.get("c", "#8a9199"))).darkened(0.35)
	chip.add_theme_stylebox_override("panel", csb)
	panel.add_child(chip)
	_mk_label(chip, str(stage.get("n", "")), Vector2(0, 0), Vector2(96, 26), 12,
		Color.html(str(stage.get("c", "#8a9199"))), HORIZONTAL_ALIGNMENT_CENTER)

	var intro := _mk_label(panel, str(def.get("intro", "")), Vector2(244, 124),
		Vector2(352, 62), 12, C_MUTED)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var like := _mk_label(panel, "偏好：" + str(def.get("like", "")), Vector2(244, 190),
		Vector2(352, 34), 11, C_DIM)
	like.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	# 好感条
	_mk_label(panel, "好感 %d / 100" % bond, Vector2(24, 240),
		Vector2(300, 18), 13, C_TEXT)
	var next_index := _stage_index(bond) + 1
	var goal := "好感已满" if bond >= 100 else "已达最高阶段 · 距满好感还差 %d" % (100 - bond)
	if next_index < _stages.size():
		var upcoming: Dictionary = _stages[next_index]
		goal = "距「%s」还差 %d 点好感" % [upcoming["n"], int(upcoming["min"]) - bond]
	_mk_label(panel, goal, Vector2(240, 240), Vector2(356, 18), 12, C_BAR, HORIZONTAL_ALIGNMENT_RIGHT)
	var bar := ProgressBar.new()
	bar.position = Vector2(24, 262)
	bar.size = Vector2(572, 10)
	bar.max_value = 100.0
	bar.value = float(bond)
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
	panel.add_child(bar)

	# 当前阶段的台词
	var lines: Array = def.get("lines", [])
	var line_text := ""
	if not lines.is_empty():
		line_text = str(lines[clampi(_stage_index(bond), 0, lines.size() - 1)])
	var line := _mk_label(panel, "「%s」" % line_text, Vector2(24, 286),
		Vector2(572, 34), 13, Color(0.82, 0.85, 0.88))
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	# 三种互动
	var bx := 24.0
	for a in _actions:
		var act: Dictionary = a
		var cost := int(act.get("cash", 0))
		var gain := mini(100 - bond, int(act.get("bond", 0)))
		var label := "%s  +%d" % [str(act.get("n", "")), gain]
		if cost > 0:
			label += "  ¥%d" % cost
		var btn := _mk_button(panel, label, Vector2(bx, 330), Vector2(184, 38))
		if bond >= 100:
			btn.disabled = true
			btn.tooltip_text = "好感已满"
		elif cost > int(GameState.cash):
			btn.disabled = true
			btn.tooltip_text = "现金不够（需要 ¥%d，现有 ¥%d）" % [cost, int(GameState.cash)]
		btn.pressed.connect(_on_action.bind(id, act))
		bx += 194.0

	_mk_label(panel, "现金 ¥%d" % int(GameState.cash), Vector2(24, 372),
		Vector2(300, 16), 11, C_DIM)
	var close := _mk_button(panel, "×", Vector2(PANEL_W - 46, 14), Vector2(32, 32))
	close.add_theme_font_size_override("font_size", 20)
	close.pressed.connect(_close_detail)


func _on_action(id: String, act: Dictionary) -> void:
	var before := _bond(id)
	if before >= 100:
		return
	var cost := int(act.get("cash", 0))
	if cost > int(GameState.cash):
		Toast.notify("现金不够：%s 需要 ¥%d" % [str(act.get("n", "")), cost])
		return
	var gain := mini(100 - before, int(act.get("bond", 0)))
	GameState.apply({ "cash": -cost, "bond": { id: gain } })
	GameState.romance_bump(id, str(act.get("id", "talk")))
	var after := _bond(id)
	var feedback := "%s · 好感 +%d" % [_display_name(id), after - before]
	if _stage_index(after) > _stage_index(before):
		feedback += "　关系升至「%s」" % _stage(after)["n"]
	Toast.notify(feedback)
	_fill_detail(id)


# ---------------------------------------------------------------- 小工具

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


func _mk_button(parent: Control, text: String, pos: Vector2, sz: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = sz
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_color_override("font_color", C_TEXT)
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_color_override("font_disabled_color", Color(0.33, 0.35, 0.38))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.115, 0.125, 0.145)
	normal.set_corner_radius_all(6)
	normal.set_border_width_all(1)
	normal.border_color = C_BORDER
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.16, 0.175, 0.20)
	hover.border_color = Color(0.30, 0.33, 0.38)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.09, 0.10, 0.115)
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.075, 0.08, 0.09)
	disabled.border_color = Color(0.13, 0.14, 0.16)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("disabled", disabled)
	parent.add_child(b)
	return b


# ---------------------------------------------------------------- 自检 / 截图

## TIANSHU_ROMANCE_TEST=1：跑一遍阶段判定、互动结算、存档往返，打印 PASS/FAIL 后退出
func _auto_test() -> void:
	var fails := 0
	var cases := [[0, 0], [9, 0], [10, 1], [24, 1], [25, 2], [44, 2],
		[45, 3], [64, 3], [65, 4], [84, 4], [85, 5], [100, 5]]
	for c in cases:
		var got := _stage_index(int(c[0]))
		if got != int(c[1]):
			fails += 1
			print("[romance-test] FAIL stage(%d)=%d want %d" % [int(c[0]), got, int(c[1])])

	var id := "su"
	GameState.bonds[id] = 0
	GameState.flags.erase("met_" + id)
	if _unlocked(id):
		fails += 1
		print("[romance-test] FAIL 好感 0 时应为剪影")

	GameState.cash = 500
	var meal: Dictionary = {}
	for a in _actions:
		if str((a as Dictionary).get("id", "")) == "meal":
			meal = a
	_on_action(id, meal)
	if _bond(id) != 6:
		fails += 1
		print("[romance-test] FAIL 约饭后好感=%d want 6" % _bond(id))
	if int(GameState.cash) != 440:
		fails += 1
		print("[romance-test] FAIL 约饭后现金=%d want 440" % int(GameState.cash))
	if not _unlocked(id):
		fails += 1
		print("[romance-test] FAIL 好感>0 应解锁")

	var snap := GameState.to_dict()
	GameState.romance.clear()
	GameState.bonds[id] = 0
	GameState.cash = 0
	GameState.from_dict(snap)
	if int((GameState.romance.get(id, {}) as Dictionary).get("meal", 0)) != 1:
		fails += 1
		print("[romance-test] FAIL 存档往返丢了互动次数")
	if _bond(id) != 6:
		fails += 1
		print("[romance-test] FAIL 存档往返丢了好感")

	# 现金不够时不能扣钱、不能加好感
	GameState.cash = 10
	var before := _bond(id)
	_on_action(id, meal)
	if _bond(id) != before or int(GameState.cash) != 10:
		fails += 1
		print("[romance-test] FAIL 现金不够时仍然结算了")

	print("[romance-test] %s（%d 项失败）" % ["PASS" if fails == 0 else "FAIL", fails])
	get_tree().quit(1 if fails > 0 else 0)


func _shot_and_quit() -> void:
	await get_tree().create_timer(1.2).timeout
	var img := get_viewport().get_texture().get_image()
	var path := OS.get_environment("TIANSHU_SHOT")
	var err := img.save_png(path)
	print("[shot] ", path, " err=", err, " ", img.get_width(), "x", img.get_height())
	get_tree().quit()


# ---------------------------------------------------------------- 画出来的底图 / 心形

## 很淡的城市路网：只做氛围，不抢卡片
class MapBackdrop:
	extends Control

	func _draw() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 20260809
		var w := size.x
		var h := size.y
		for i in 14:
			var y := rng.randf_range(60.0, h - 40.0)
			var x0 := rng.randf_range(-80.0, w * 0.55)
			var x1 := x0 + rng.randf_range(140.0, 460.0)
			draw_line(Vector2(x0, y), Vector2(x1, y + rng.randf_range(-14.0, 14.0)),
				Color(1, 1, 1, 0.022), 1.0)
		for i in 10:
			var x := rng.randf_range(40.0, w - 40.0)
			var y0 := rng.randf_range(-60.0, h * 0.5)
			var y1 := y0 + rng.randf_range(120.0, 380.0)
			draw_line(Vector2(x, y0), Vector2(x + rng.randf_range(-10.0, 10.0), y1),
				Color(1, 1, 1, 0.018), 1.0)
		for i in 7:
			var p := Vector2(rng.randf_range(20.0, w - 140.0), rng.randf_range(30.0, h - 120.0))
			var s := Vector2(rng.randf_range(60.0, 150.0), rng.randf_range(40.0, 110.0))
			draw_rect(Rect2(p, s), Color(1, 1, 1, 0.012), false, 1.0)


## 心形（用参数方程画多边形，不依赖字体里有没有 ♥）
class HeartIcon:
	extends Control
	var color := Color(0.93, 0.33, 0.30)

	func _draw() -> void:
		var pts := PackedVector2Array()
		var s := minf(size.x, size.y) * 0.5
		var cx := size.x * 0.5
		var cy := size.y * 0.5
		for i in 40:
			var t := TAU * float(i) / 40.0
			var x := 16.0 * pow(sin(t), 3.0)
			var y := -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
			pts.append(Vector2(cx + x * s / 17.0, cy + y * s / 17.0))
		draw_colored_polygon(pts, color)

