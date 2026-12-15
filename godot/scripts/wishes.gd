extends Control
## 心愿页：重生清单。每条心愿只有一个能量化的目标，进度直接从 GameState 现算，不单独存进度；
## 达成后按 reward 发一次奖励（记录在 GameState.wishes），再点开看的是「为什么想要」和达成时间线。
## 数据在 data/wishes.json。

const NavBar := preload("res://scripts/nav_bar.gd")
const DATA_PATH := "res://data/wishes.json"
const ROMANCE_PATH := "res://data/romance.json"

const C_BG := Color(0.043, 0.047, 0.055)
const C_PANEL := Color(0.075, 0.082, 0.098)
const C_BORDER := Color(0.165, 0.185, 0.215)
const C_TEXT := Color(0.91, 0.93, 0.95)
const C_MUTED := Color(0.53, 0.57, 0.62)
const C_DIM := Color(0.35, 0.38, 0.42)
const C_GOLD := Color(0.85, 0.72, 0.42)
const C_BAR := Color(0.55, 0.70, 0.62)
const C_DONE := Color(0.62, 0.80, 0.62)

const CARD_W := 260.0
const CARD_H := 152.0
const CARD_GAP := 18.0
const GRID_X := 70.0
const GRID_Y := 196.0
const PER_ROW := 4
## 卡片墙是一块可滚动区域：上沿在分类按钮之下，下沿在总进度条之上
const SCROLL_TOP := 192.0
const SCROLL_BOTTOM := 632.0
const GRID_PAD := 4.0

const PANEL_W := 620.0
const PANEL_H := 400.0

const CAT_COLOR := {
	"family": Color(0.88, 0.66, 0.50),
	"career": Color(0.56, 0.72, 0.85),
	"love": Color(0.88, 0.56, 0.70),
	"self": Color(0.62, 0.78, 0.62),
}

var _cats: Array = []          # [{id, n}]
var _order: Array = []         # 心愿 id，按数据顺序
var _defs: Dictionary = {}     # id -> 心愿
var _romance_ids: Array = []   # 可攻略对象 id（来自 romance.json）
var _chip_btns: Dictionary = {}  # cat id -> Button
var _unfinished_only := false
var _status_chip: Button
var _filter := "all"
var _in_refresh := false

var _scroll: ScrollContainer
var _grid: Control
var _chip_row: Control
var _overall_fill: Panel
var _overall_label: Label
var _overlay: Control
var _detail: Control
var _open_id := ""


# ---------------------------------------------------------------- 生命周期

func _ready() -> void:
	_load_data()
	_build_base()
	_build_header()
	_chip_row = Control.new()
	_chip_row.set_anchors_preset(Control.PRESET_FULL_RECT)
	_chip_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_chip_row)
	_build_chips()
	_scroll = ScrollContainer.new()
	_scroll.position = Vector2(0, SCROLL_TOP)
	_scroll.size = Vector2(1280, SCROLL_BOTTOM - SCROLL_TOP)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_style_scrollbar(_scroll.get_v_scroll_bar())
	add_child(_scroll)
	_grid = Control.new()
	_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll.add_child(_grid)
	_build_footer()
	RPG.sync_game_state()   # 把剧情里涨的属性并进角色属性，心愿读到的才是最新值
	_refresh()
	if GameState and not GameState.changed.is_connected(_on_state_changed):
		GameState.changed.connect(_on_state_changed)
	if OS.get_environment("TIANSHU_WISHES_TEST") == "1":
		_auto_test()
		return
	if OS.get_environment("TIANSHU_SHOT") != "":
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
	# 领奖会再触发一次 changed：刷新过程中直接忽略，避免递归
	if _in_refresh:
		return
	_refresh()
	if _open_id != "":
		_fill_detail(_open_id)


# ---------------------------------------------------------------- 数据

func _load_data() -> void:
	var f := FileAccess.open(DATA_PATH, FileAccess.READ)
	if f == null:
		push_error("Wishes: 打不开 " + DATA_PATH)
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Wishes: JSON 解析失败 " + DATA_PATH)
		return
	var d: Dictionary = parsed
	_cats = d.get("categories", [])
	if _cats.is_empty():
		_cats = [{ "id": "all", "n": "全部" }]
	for w in d.get("wishes", []):
		if w is Dictionary and str(w.get("id", "")) != "":
			var id := str(w["id"])
			if not _defs.has(id):
				_order.append(id)
			_defs[id] = w
	_load_romance_ids()


## 可攻略对象名单来自恋爱页数据；读不到就退回「全部羁绊」（旧行为）并提示
func _load_romance_ids() -> void:
	_romance_ids = []
	var f := FileAccess.open(ROMANCE_PATH, FileAccess.READ)
	if f == null:
		push_warning("Wishes: 打不开 " + ROMANCE_PATH + "，「追到手」暂按全部羁绊计算")
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("Wishes: " + ROMANCE_PATH + " 解析失败")
		return
	var list: Variant = (parsed as Dictionary).get("candidates", [])
	if list is Array:
		for c in list:
			if c is Dictionary and str(c.get("id", "")) != "":
				_romance_ids.append(str(c["id"]))


func _cat_name(cat: String) -> String:
	for c in _cats:
		if str((c as Dictionary).get("id", "")) == cat:
			return str((c as Dictionary).get("n", cat))
	return cat


func _cat_color(cat: String) -> Color:
	return CAT_COLOR.get(cat, Color(0.6, 0.65, 0.7))


## 目标的当前值：全部从 GameState / RPG 现算，所以心愿不会和数值脱节
func _metric_value(m: Dictionary) -> float:
	var kind := str(m.get("kind", ""))
	if RPGData.stats.has(kind):
		return float(RPG.stat_total(kind))   # 体能 / 智慧 / 魅力 / 酒量 / 道德：与角色属性页同一套
	match kind:
		"cash":
			return float(GameState.cash)
		"level":
			return float(GameState.level())
		"day":
			return float(GameState.day)
		"xp":
			return float(GameState.xp)
		"done":
			return float(GameState.done.size())
		"items":
			return float(GameState.items.size())
		"achv":
			return float(GameState.achv.size())
		"endings":
			return float(GameState.endings.size())
		"bond":
			return float(int(GameState.bonds.get(str(m.get("id", "")), 0)))
		"romance":
			# 只算可攻略对象：妹妹、房东这类羁绊刷满也不算「追到手」
			var best := 0
			var ids: Array = _romance_ids if not _romance_ids.is_empty() else GameState.bonds.keys()
			for k in ids:
				best = maxi(best, int(GameState.bonds.get(str(k), 0)))
			return float(best)
		"item":
			var item_id := str(m.get("id", ""))
			return 1.0 if (GameState.items.has(item_id) or RPG.count_of(item_id) > 0) else 0.0
		"slot":
			# 装备槽里有东西 = 1。「买下第一辆车」用它：开局载具槽是空的
			return 1.0 if RPG.equipped_in(str(m.get("id", ""))) != "" else 0.0
	return 0.0


func _progress(w: Dictionary) -> float:
	var m: Dictionary = w.get("metric", {})
	var target := float(m.get("target", 1))
	if target <= 0.0:
		return 1.0
	return clampf(_metric_value(m) / target, 0.0, 1.0)


func _fmt(v: float) -> String:
	var n := int(round(v))
	if n < 0:
		return str(n)
	var s := str(n)
	var out := ""
	var cnt := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		cnt += 1
		if cnt % 3 == 0 and i > 0:
			out = "," + out
	return out


# ---------------------------------------------------------------- 底图与标题

func _build_base() -> void:
	var bg := ColorRect.new()
	bg.color = C_BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var glow := GlowBackdrop.new()
	glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(glow)

	var nav := NavBar.new()
	nav.current = "心愿"
	nav.tab_pressed.connect(_on_nav)
	add_child(nav)

	var mark := _mk_label(self, "天枢 · TIANSHU", Vector2(940, 636), Vector2(300, 40), 26, Color(1, 1, 1, 0.06))
	mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _on_nav(tab: String, scene: String) -> void:
	if tab == "心愿":
		return
	if scene != "":
		SaveSystem.save_game()   # 离开页面时把这一页的改动落盘，自动存档才跟得上
		get_tree().change_scene_to_file(scene)
		return
	Toast.notify("「%s」还没接入这个分支" % tab)


func _build_header() -> void:
	_mk_label(self, "心愿", Vector2(GRID_X, 72), Vector2(220, 46), 34, C_TEXT)
	_mk_label(self, "W I S H   L I S T   ·   重生清单", Vector2(GRID_X + 2, 116), Vector2(420, 14), 9, C_DIM)
	_mk_label(self, "上一世没做成的事，这一世一件一件划掉",
		Vector2(GRID_X + 2, 138), Vector2(520, 16), 11, C_MUTED)


func _build_chips() -> void:
	var x := GRID_X
	for c in _cats:
		var id := str((c as Dictionary).get("id", ""))
		var btn := _mk_chip(_cat_name(id), Vector2(x, 160), 92)
		btn.pressed.connect(_on_chip.bind(id))
		_chip_btns[id] = btn
		x += 100.0
	_status_chip = _mk_chip("只看未达成", Vector2(GRID_X + 888, 160), 164)
	_status_chip.pressed.connect(func():
		_unfinished_only = not _unfinished_only
		_on_chip(_filter)
	)


func _on_chip(id: String) -> void:
	_filter = id
	_scroll.scroll_vertical = 0
	_refresh()


func _build_footer() -> void:
	_mk_label(self, "总进度", Vector2(GRID_X, 648), Vector2(80, 16), 11, C_DIM)
	_overall_fill = _mk_bar(self, Vector2(GRID_X + 58, 650), Vector2(560, 8), 0.0, C_GOLD)
	_overall_label = _mk_label(self, "", Vector2(GRID_X + 632, 646), Vector2(420, 18), 11, C_MUTED)


# ---------------------------------------------------------------- 卡片墙

func _refresh() -> void:
	if _grid == null:
		return
	_in_refresh = true
	# 先结算：达成的心愿在这里领奖（只领一次），领完再画，数字才是新的
	for id in _order:
		_claim_if_done(_defs[id])
	_in_refresh = false

	for c in _grid.get_children():
		c.queue_free()
	_refresh_chips()

	var shown := 0
	var remaining := 0
	var sum := 0.0
	for id in _order:
		var w: Dictionary = _defs[id]
		sum += _progress(w)
		if _filter != "all" and str(w.get("cat", "")) != _filter:
			continue
		if not GameState.wish_claimed(str(id)):
			remaining += 1
		elif _unfinished_only:
			continue
		var col := shown % PER_ROW
		var row := shown / PER_ROW
		_mk_card(str(id), w, Vector2(GRID_X + float(col) * (CARD_W + CARD_GAP),
			GRID_PAD + float(row) * (CARD_H + CARD_GAP)))
		shown += 1

	# 卡片墙内容高度：超过可视区就出现滚动条，不会压住底部总进度。
	# 要同时改 custom_minimum_size：只改 size 的话滚动容器不会重新计算滚动范围。
	var rows := int(ceil(float(shown) / float(PER_ROW)))
	var content_h := maxf(GRID_PAD * 2.0 + float(rows) * (CARD_H + CARD_GAP) - CARD_GAP, 80.0)
	_grid.custom_minimum_size = Vector2(1280.0, content_h)
	_grid.size = Vector2(1280.0, content_h)

	var done_n := 0
	for id in _order:
		if GameState.wish_claimed(str(id)):
			done_n += 1
	var avg := 0.0 if _order.is_empty() else sum / float(_order.size())
	if _overall_fill and _overall_fill.is_inside_tree():
		_overall_fill.size = Vector2(maxf(2.0, 560.0 * clampf(avg, 0.0, 1.0)), 8.0)
	if _overall_label:
		_overall_label.text = "已达成 %d / %d · 平均完成 %d%%" % [done_n, _order.size(), int(round(avg * 100.0))]
	_status_chip.text = "显示全部状态" if _unfinished_only else "只看未达成 · %d" % remaining
	_status_chip.add_theme_color_override("font_color", C_GOLD if _unfinished_only else C_MUTED)
	if shown == 0:
		var message := "当前分类的心愿已全部达成" if _unfinished_only else "这个分类还没有心愿"
		_mk_label(_grid, message, Vector2(GRID_X, 40), Vector2(400, 24), 14, C_DIM)


func _refresh_chips() -> void:
	for id in _chip_btns.keys():
		var b: Button = _chip_btns[id]
		var active := str(id) == _filter
		b.add_theme_color_override("font_color", C_TEXT if active else C_MUTED)
		var sb := b.get_theme_stylebox("normal") as StyleBoxFlat
		if sb:
			sb.bg_color = Color(0.16, 0.175, 0.20) if active else Color(0.075, 0.082, 0.098)
			sb.border_color = C_GOLD.darkened(0.35) if active else C_BORDER


func _mk_card(id: String, w: Dictionary, pos: Vector2) -> void:
	var cat := str(w.get("cat", ""))
	var p := _progress(w)
	var done := GameState.wish_claimed(id)
	var c := _cat_color(cat)

	var root := Control.new()
	root.position = pos
	root.size = Vector2(CARD_W, CARD_H)
	root.mouse_filter = Control.MOUSE_FILTER_PASS   # 滚轮要能穿过卡片，滚到下面的列表
	root.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_open_detail(id))
	_grid.add_child(root)

	var frame := Panel.new()
	frame.size = Vector2(CARD_W, CARD_H)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = C_PANEL
	sb.set_corner_radius_all(8)
	sb.set_border_width_all(1)
	sb.border_color = C_GOLD.darkened(0.25) if done else C_BORDER
	frame.add_theme_stylebox_override("panel", sb)
	root.add_child(frame)

	# 左侧一条分类色带
	var strip := ColorRect.new()
	strip.color = Color(c.r, c.g, c.b, 0.85 if done else 0.55)
	strip.position = Vector2(0, 10)
	strip.size = Vector2(3, CARD_H - 20)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(strip)

	_mk_label(frame, _cat_name(cat), Vector2(16, 12), Vector2(80, 14), 9, c)
	var status := "已达成" if done else "进行中"
	_mk_label(frame, status, Vector2(CARD_W - 76, 12), Vector2(64, 14), 9,
		C_DONE if done else C_DIM, HORIZONTAL_ALIGNMENT_RIGHT)

	var title := _mk_label(frame, str(w.get("n", "")), Vector2(16, 32), Vector2(CARD_W - 32, 40), 16,
		C_TEXT if not done else C_GOLD)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.clip_text = true

	var desc := _mk_label(frame, str(w.get("desc", "")), Vector2(16, 74), Vector2(CARD_W - 32, 34), 10,
		C_MUTED)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.clip_text = true

	_mk_bar(frame, Vector2(16, 114), Vector2(CARD_W - 32, 7), p, C_GOLD if done else C_BAR)

	var m: Dictionary = w.get("metric", {})
	var unit := str(w.get("unit", ""))
	var cur := minf(_metric_value(m), float(m.get("target", 1)))
	var nums := "%s / %s%s" % [_fmt(cur), _fmt(float(m.get("target", 1))), unit]
	_mk_label(frame, nums, Vector2(16, 124), Vector2(CARD_W - 96, 16), 10, C_DIM)
	_mk_label(frame, "%d%%" % int(round(p * 100.0)), Vector2(CARD_W - 76, 122), Vector2(60, 18), 12,
		C_GOLD if done else C_TEXT, HORIZONTAL_ALIGNMENT_RIGHT)

	root.mouse_entered.connect(func() -> void:
		sb.border_color = C_GOLD.darkened(0.1) if done else Color(0.30, 0.33, 0.38))
	root.mouse_exited.connect(func() -> void:
		sb.border_color = C_GOLD.darkened(0.25) if done else C_BORDER)


## 达成即领：只发一次，发完 Toast 提示。返回是否刚领过
func _claim_if_done(w: Dictionary) -> bool:
	var id := str(w.get("id", ""))
	if id == "" or _progress(w) < 1.0:
		return false
	if GameState.wish_claimed(id):
		return false
	GameState.mark_wish(id)
	var r = w.get("reward", {})
	if r is Dictionary and not (r as Dictionary).is_empty():
		_grant_reward(r)
	Toast.notify("心愿达成：%s" % str(w.get("n", "")))
	return true


## 奖励分流：五维属性直接加到角色属性（心愿读的就是它），其余（现金 / 道具 / 标记 / 羁绊）走剧情数值。
## 不能两边都加——角色属性会把剧情数值的增量再并一次，就重复了。
func _grant_reward(r: Dictionary) -> void:
	var story := {}
	for k in r.keys():
		var key := str(k)
		if RPGData.stats.has(key):
			RPG.add_stat(key, int(r[k]))
		else:
			story[key] = r[k]
	if not story.is_empty():
		GameState.apply(story)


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
	if _detail == null or not _defs.has(id):
		return
	for c in _detail.get_children():
		c.queue_free()
	var w: Dictionary = _defs[id]
	var cat := str(w.get("cat", ""))
	var c := _cat_color(cat)
	var p := _progress(w)
	var done := GameState.wish_claimed(id)
	var m: Dictionary = w.get("metric", {})

	var panel := Panel.new()
	panel.size = Vector2(PANEL_W, PANEL_H)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.062, 0.068, 0.080)
	sb.set_corner_radius_all(10)
	sb.set_border_width_all(1)
	sb.border_color = C_GOLD.darkened(0.35) if done else C_BORDER
	panel.add_theme_stylebox_override("panel", sb)
	_detail.add_child(panel)

	var strip := ColorRect.new()
	strip.color = Color(c.r, c.g, c.b, 0.8)
	strip.position = Vector2(0, 18)
	strip.size = Vector2(3, PANEL_H - 36)
	panel.add_child(strip)

	_mk_label(panel, _cat_name(cat), Vector2(24, 22), Vector2(120, 16), 10, c)
	_mk_label(panel, "已达成" if done else "进行中", Vector2(112, 22), Vector2(80, 16), 10,
		C_DONE if done else C_DIM)
	var title := _mk_label(panel, str(w.get("n", "")), Vector2(24, 44), Vector2(PANEL_W - 60, 36), 24,
		C_GOLD if done else C_TEXT)
	title.clip_text = true

	var desc := _mk_label(panel, str(w.get("desc", "")), Vector2(24, 90), Vector2(PANEL_W - 60, 40), 12, C_MUTED)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var why := _mk_label(panel, "「%s」" % str(w.get("why", "")), Vector2(24, 134),
		Vector2(PANEL_W - 60, 34), 12, Color(0.79, 0.82, 0.86))
	why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	_mk_label(panel, "进度", Vector2(24, 186), Vector2(60, 16), 11, C_DIM)
	_mk_label(panel, str(w.get("hint", "")), Vector2(24 + 40, 186), Vector2(PANEL_W - 200, 16), 11, C_DIM)
	_mk_bar(panel, Vector2(24, 208), Vector2(PANEL_W - 60, 8), p, C_GOLD if done else C_BAR)

	var unit := str(w.get("unit", ""))
	var cur_d := minf(_metric_value(m), float(m.get("target", 1)))
	_mk_label(panel, "%s / %s%s  ·  %d%%" % [_fmt(cur_d), _fmt(float(m.get("target", 1))),
		unit, int(round(p * 100.0))], Vector2(24, 226), Vector2(PANEL_W - 60, 16), 11, C_MUTED)

	_mk_label(panel, "达成奖励", Vector2(24, 258), Vector2(80, 16), 10, C_DIM)
	_mk_label(panel, _reward_text(w), Vector2(110, 258), Vector2(PANEL_W - 150, 16), 11,
		C_GOLD if not done else C_MUTED)
	_mk_label(panel, "已领取" if done else ("达成后自动领取" if p >= 1.0 else "达成时自动领取"),
		Vector2(24, 280), Vector2(300, 16), 10, C_DONE if done else C_DIM)

	_mk_label(panel, "小提示：进度是实时算的，钱花掉、羁绊掉了都会退回去。" ,
		Vector2(24, 316), Vector2(PANEL_W - 60, 18), 10, C_DIM)

	var close := _mk_button(panel, "×", Vector2(PANEL_W - 48, 14), Vector2(32, 32))
	close.add_theme_font_size_override("font_size", 20)
	close.pressed.connect(_close_detail)


func _reward_text(w: Dictionary) -> String:
	var r = w.get("reward", {})
	if not (r is Dictionary) or (r as Dictionary).is_empty():
		return "无"
	var parts: Array[String] = []
	var rd: Dictionary = r
	if rd.has("cash"):
		parts.append("现金 +%s" % _fmt(float(rd["cash"])))
	for sid in RPGData.stat_order:
		var key := str(sid)
		if rd.has(key):
			parts.append("%s +%d" % [RPGData.stat_name(key), int(rd[key])])
	if rd.has("item"):
		parts.append("道具 %s" % str(rd["item"]))
	if rd.has("flags") and rd["flags"] is Array:
		parts.append("标记 %d 个" % (rd["flags"] as Array).size())
	return " · ".join(parts) if not parts.is_empty() else "无"


# ---------------------------------------------------------------- 小工具

## 滚动条换成暗色细条（Godot 默认的浅灰条在暗色界面里太跳）
func _style_scrollbar(bar: VScrollBar) -> void:
	if bar == null:
		return
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0, 0, 0, 0)
	track.content_margin_left = 3
	track.content_margin_right = 3
	bar.add_theme_stylebox_override("scroll", track)
	var grab := StyleBoxFlat.new()
	grab.bg_color = Color(0.32, 0.34, 0.38, 0.55)
	grab.set_corner_radius_all(3)
	grab.content_margin_left = 3
	grab.content_margin_right = 3
	bar.add_theme_stylebox_override("grabber", grab)
	var grab_hi := grab.duplicate() as StyleBoxFlat
	grab_hi.bg_color = Color(0.45, 0.48, 0.53, 0.75)
	bar.add_theme_stylebox_override("grabber_highlight", grab_hi)
	bar.add_theme_stylebox_override("grabber_pressed", grab_hi)


## 细进度条：用 Panel + StyleBoxFlat 画。ProgressBar 会按主题最小高度把 8px 的条撑高，压住下面的数字。
func _mk_bar(parent: Control, pos: Vector2, sz: Vector2, ratio: float, color: Color) -> Panel:
	var bg := Panel.new()
	bg.position = pos
	bg.size = sz
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s1 := StyleBoxFlat.new()
	s1.bg_color = Color(0.145, 0.155, 0.175)
	s1.set_corner_radius_all(4)
	s1.set_border_width_all(1)
	s1.border_color = Color(0.20, 0.21, 0.24)
	bg.add_theme_stylebox_override("panel", s1)
	parent.add_child(bg)
	var fill := Panel.new()
	fill.position = pos
	fill.size = Vector2(maxf(2.0, sz.x * clampf(ratio, 0.0, 1.0)), sz.y)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s2 := StyleBoxFlat.new()
	s2.bg_color = color
	s2.set_corner_radius_all(4)
	fill.add_theme_stylebox_override("panel", s2)
	parent.add_child(fill)
	return fill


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
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.115, 0.125, 0.145)
	normal.set_corner_radius_all(6)
	normal.set_border_width_all(1)
	normal.border_color = C_BORDER
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.16, 0.175, 0.20)
	hover.border_color = Color(0.30, 0.33, 0.38)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	parent.add_child(b)
	return b


func _mk_chip(text: String, pos: Vector2, w: float) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = Vector2(w, 28)
	b.add_theme_font_size_override("font_size", 12)
	b.add_theme_color_override("font_color", C_MUTED)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.075, 0.082, 0.098)
	sb.set_corner_radius_all(14)
	sb.set_border_width_all(1)
	sb.border_color = C_BORDER
	var hov := sb.duplicate() as StyleBoxFlat
	hov.bg_color = Color(0.13, 0.14, 0.16)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", hov)
	_chip_row.add_child(b)
	return b


# ---------------------------------------------------------------- 自检 / 截图

## TIANSHU_WISHES_TEST=1：验指标换算、进度封顶、达成领奖只领一次、筛选、存档往返
func _auto_test() -> void:
	var fails := 0

	# 指标换算：现金
	GameState.cash = 25000
	var house: Dictionary = _defs["house"]
	if absf(_progress(house) - 0.5) > 0.001:
		fails += 1
		print("[wishes-test] FAIL 现金 25000/50000 进度=%f" % _progress(house))

	# 羁绊 / 等级 / 道具
	GameState.bonds["guo"] = 30
	if _progress(_defs["sister"]) < 1.0:
		fails += 1
		print("[wishes-test] FAIL 羁绊 30 应达成")
	GameState.xp = 500
	if GameState.level() < 6:
		fails += 1
		print("[wishes-test] FAIL xp500 应到 6 级，实际 %d" % GameState.level())

	# 达成领奖：只领一次（先把别的可完成项清掉，隔离出 house 这一条）
	GameState.xp = 0
	GameState.bonds["guo"] = 0
	GameState.cash = 50000
	var before := int(GameState.cash)
	var claimed := _claim_if_done(house)
	if not claimed:
		fails += 1
		print("[wishes-test] FAIL 现金 50000 时 house 应可领取")
	var after := int(GameState.cash)
	if after != before + 3000:
		fails += 1
		print("[wishes-test] FAIL 领奖后现金=%d want %d" % [after, before + 3000])
	if _claim_if_done(house):
		fails += 1
		print("[wishes-test] FAIL 同一条心愿领了两次")
	if int(GameState.cash) != after:
		fails += 1
		print("[wishes-test] FAIL 重复领取仍然加了钱")

	# 未达成不许领
	GameState.cash = 0
	if _claim_if_done(_defs["first_cash"]):
		fails += 1
		print("[wishes-test] FAIL 未达成的心愿被领取了")

	# 存档往返
	var snap := GameState.to_dict()
	GameState.wishes.clear()
	GameState.from_dict(snap)
	if not GameState.wish_claimed("house"):
		fails += 1
		print("[wishes-test] FAIL 存档往返丢了领取记录")

	# 分类筛选计数
	_filter = "family"
	var shown := 0
	for id in _order:
		if str((_defs[id] as Dictionary).get("cat", "")) == "family":
			shown += 1
	if shown != 2:
		fails += 1
		print("[wishes-test] FAIL 亲情分类应有 2 条，实际 %d" % shown)
	_filter = "all"

	# 进度封顶在 1.0
	GameState.cash = 999999
	if _progress(_defs["first_cash"]) != 1.0:
		fails += 1
		print("[wishes-test] FAIL 超目标时进度应封顶 1.0")

	# ---- 全新存档下不应有心愿已经达成（否则一进页面就白领奖）----
	RPG.reset()
	GameState.reset()
	for id in _order:
		if _progress(_defs[str(id)]) >= 1.0:
			fails += 1
			print("[wishes-test] FAIL 开局就达成：%s" % str(id))

	# ---- 五维心愿读角色属性（RPG），不是剧情数值 ----
	var fit: Dictionary = _defs["fit"]
	var want := float(RPG.stat_total("phy")) / float((fit["metric"] as Dictionary)["target"])
	GameState.phy = 999   # 剧情数值再高也不该影响
	if absf(_progress(fit) - want) > 0.001 or want <= 0.0 or want >= 1.0:
		fails += 1
		print("[wishes-test] FAIL 五维心愿应读角色属性：%f vs %f" % [_progress(fit), want])
	GameState.phy = 0

	# ---- 「追到手」只算可攻略对象 ----
	if _romance_ids.is_empty() or _romance_ids.has("guo") or _romance_ids.has("fang"):
		fails += 1
		print("[wishes-test] FAIL 可攻略名单异常：", _romance_ids)
	GameState.bonds["guo"] = 100
	GameState.bonds["fang"] = 100
	if _progress(_defs["love"]) != 0.0:
		fails += 1
		print("[wishes-test] FAIL 妹妹/房东的羁绊不应算进「追到手」")
	GameState.bonds["su"] = 100
	if _progress(_defs["love"]) < 1.0:
		fails += 1
		print("[wishes-test] FAIL 可攻略对象满好感应达成")
	GameState.reset()

	# ---- item 判据：剧情道具与装备背包都认 ----
	if _metric_value({ "kind": "item", "id": "moto_used" }) != 1.0 \
			or _metric_value({ "kind": "item", "id": "no_such_item" }) != 0.0:
		fails += 1
		print("[wishes-test] FAIL item 判据没认出装备背包")
	GameState.apply({ "item": "badge" })
	if _metric_value({ "kind": "item", "id": "badge" }) != 1.0:
		fails += 1
		print("[wishes-test] FAIL item 判据没认出剧情道具")
	GameState.reset()

	# ---- 「买车」= 装备任意载具；开局载具槽是空的 ----
	if _progress(_defs["car"]) != 0.0:
		fails += 1
		print("[wishes-test] FAIL 开局载具槽应为空")
	if not RPG.equip("moto_used") or _progress(_defs["car"]) < 1.0:
		fails += 1
		print("[wishes-test] FAIL 装上载具后「买车」应达成")
	RPG.reset()

	# ---- 奖励分流：五维加到角色属性，不动剧情数值 ----
	GameState.reset()
	var base_before := RPG.stat_base("phy")
	var gs_phy := GameState.phy
	var gs_cash := GameState.cash
	_grant_reward({ "cash": 100, "phy": 5, "int": 3 })
	if RPG.stat_base("phy") != base_before + 5 or GameState.phy != gs_phy or GameState.cash != gs_cash + 100:
		fails += 1
		print("[wishes-test] FAIL 奖励分流不对：角色体能=%d 剧情体魄=%d 现金=%d" % [
			RPG.stat_base("phy"), GameState.phy, GameState.cash])
	RPG.reset()
	GameState.reset()

	# ---- 卡片墙可滚动：临时加到 9 条，第 3 行在滚动内容里，不压住底部 ----
	var keep_defs := _defs.duplicate()
	var keep_order := _order.duplicate()
	_defs["tmp9"] = keep_defs["house"]
	_order.append("tmp9")
	_filter = "all"
	_refresh()
	var third_row_bottom := GRID_PAD + 2.0 * (CARD_H + CARD_GAP) + CARD_H
	var last_card := _grid.get_child(_grid.get_child_count() - 1) as Control
	if _grid.size.y < third_row_bottom or _grid.size.y <= _scroll.size.y \
			or last_card.position.y + CARD_H > _grid.size.y \
			or _scroll.position.y + _scroll.size.y > 648.0:
		fails += 1
		print("[wishes-test] FAIL 卡片墙没有正确滚动：content=%s viewport=%s last=%s" % [
			_grid.size, _scroll.size, last_card.position])
	_defs = keep_defs
	_order = keep_order
	_refresh()

	RPG.reset()
	GameState.reset()
	print("[wishes-test] %s（%d 项失败）" % ["PASS" if fails == 0 else "FAIL", fails])
	get_tree().quit(1 if fails > 0 else 0)


func _shot_and_quit() -> void:
	await get_tree().create_timer(1.2).timeout
	var img := get_viewport().get_texture().get_image()
	var path := OS.get_environment("TIANSHU_SHOT")
	var err := img.save_png(path)
	print("[shot] ", path, " err=", err, " ", img.get_width(), "x", img.get_height())
	get_tree().quit()


## 底图：几束很淡的暖光，像台灯照在旧本子上
class GlowBackdrop:
	extends Control

	func _draw() -> void:
		for i in 3:
			var c := Vector2(size.x * 0.22 + float(i) * size.x * 0.28, size.y * 0.30 + float(i) * 90.0)
			var r := 260.0 + float(i) * 70.0
			for k in 5:
				var rr := r * (1.0 - float(k) * 0.18)
				var a := 0.006 + float(k) * 0.004
				draw_circle(c, rr, Color(0.95, 0.82, 0.60, a))
