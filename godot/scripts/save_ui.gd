extends Control
## 存档页：一个自动存档 + 一个手动槽。
## 读写、校验、备份都在 SaveSystem 里；这里只负责画和转发操作。
## 覆盖、读取、删除都要点两次（第一次只是把按钮改成「再点一次…」）。

const NavBar := preload("res://scripts/nav_bar.gd")
const WISHES_PATH := "res://data/wishes.json"

const C_PANEL := Color("#0d1d2af5")
const C_BORDER := Color("#375063")
const C_TEXT := Color(0.91, 0.93, 0.95)
const C_MUTED := Color("#b5c8d5")
const C_DIM := Color("#91aaba")
const C_GOLD := Color(0.85, 0.72, 0.42)
const C_OK := Color(0.62, 0.80, 0.62)
const C_WARN := Color(0.90, 0.55, 0.45)

const CARD_W := 500.0
const CARD_H := 322.0
const CARD_GAP := 24.0
const GRID_X := 128.0
const GRID_Y := 196.0
const LINE_Y := 58.0
const LINE_H := 27.0
const LINE_N := 6
const BTN_Y := CARD_H - 46.0

var _cards: Array = []        # [{index, status, lines: Array, meta, save, load, del}]
var _confirm_timer: Timer
var _warning: Label
var _cancel_button: Button
var _pending := ""            # 等待第二次点击的按钮 key（空 = 没有）
var _pending_label := ""
var _path_label: Label
var _nodes_total := 0
var _achv_total := 0
var _wishes_total := 0
var _testing := false


# ---------------------------------------------------------------- 生命周期

func _ready() -> void:
	_testing = OS.get_environment("TIANSHU_SAVE_TEST") == "1"
	_nodes_total = GameData.nodes.size()
	_achv_total = Achievements.ACHV.size()
	_wishes_total = _count_wishes()
	_build_base()
	_build_header()
	for i in SaveSystem.SLOT_COUNT + 1:
		_cards.append(_mk_card(i))
	_build_path()
	_warning = _mk_label(self, "", Vector2(GRID_X, 574), Vector2(880, 32), 14, C_WARN)
	_cancel_button = _mk_button(self, "取消  Esc", Vector2(GRID_X + 900, 574), Vector2(124, 32))
	_cancel_button.pressed.connect(_cancel_pending)
	_confirm_timer = Timer.new()
	_confirm_timer.one_shot = true
	_confirm_timer.timeout.connect(_cancel_pending)
	add_child(_confirm_timer)
	_refresh()
	if _testing:
		_auto_test()
		return
	if OS.get_environment("TIANSHU_SHOT") != "":
		_shot_and_quit()


func _build_base() -> void:
	add_child(preload("res://scripts/panel_sky.gd").new(Color("#7eade3")))

	var nav := NavBar.new()
	nav.current = "存档"
	nav.tab_pressed.connect(_on_nav)
	add_child(nav)

	var mark := _mk_label(self, "天枢 · TIANSHU", Vector2(940, 636), Vector2(300, 40), 26, Color(1, 1, 1, 0.06))
	mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _on_nav(tab: String, scene: String) -> void:
	if tab == "存档":
		return
	if scene != "":
		get_tree().change_scene_to_file(scene)
		return
	Toast.notify("「%s」还没接入这个分支" % tab)


func _build_header() -> void:
	_mk_label(self, "存档", Vector2(GRID_X, 72), Vector2(220, 46), 34, C_TEXT)
	_mk_label(self, "S A V E   ·   进度与快照", Vector2(GRID_X + 2, 116), Vector2(420, 14), 9, C_DIM)
	_mk_label(self, "自动存档跟着游戏走；手动槽是你自己留的快照。读取前会先把当前进度备份一份。",
		Vector2(GRID_X + 2, 138), Vector2(900, 16), 11, C_MUTED)


# ---------------------------------------------------------------- 卡片

func _slot_name(index: int) -> String:
	return "自动存档" if index == 0 else "手动槽 %d" % index


func _mk_card(index: int) -> Dictionary:
	var panel := Panel.new()
	panel.position = Vector2(GRID_X + float(index) * (CARD_W + CARD_GAP), GRID_Y)
	panel.size = Vector2(CARD_W, CARD_H)
	var sb := StyleBoxFlat.new()
	sb.bg_color = C_PANEL
	sb.set_corner_radius_all(8)
	sb.set_border_width_all(1)
	sb.border_color = C_GOLD.darkened(0.35) if index == 0 else C_BORDER
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)

	_mk_label(panel, _slot_name(index), Vector2(18, 13), Vector2(180, 24), 19, C_GOLD if index == 0 else Color("#83dcca"))
	var status := _mk_label(panel, "", Vector2(CARD_W - 110, 17), Vector2(92, 16), 13, C_DIM, HORIZONTAL_ALIGNMENT_RIGHT)

	var rule := ColorRect.new()
	rule.color = Color(0.20, 0.215, 0.24)
	rule.position = Vector2(18, 46)
	rule.size = Vector2(CARD_W - 36, 1)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(rule)

	var emblem := _mk_label(panel, "A" if index == 0 else "%02d" % index,
		Vector2(CARD_W - 210, 54), Vector2(180, 173), 114, Color(0.47, 0.77, 0.92, 0.10), HORIZONTAL_ALIGNMENT_RIGHT)
	emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lines: Array = []
	for i in LINE_N:
		var l := _mk_label(panel, "", Vector2(18, LINE_Y + float(i) * LINE_H), Vector2(CARD_W - 36, 22), 14, C_MUTED)
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		lines.append(l)

	var meta := _mk_label(panel, "", Vector2(18, CARD_H - 78), Vector2(CARD_W - 36, 16), 10, C_DIM)
	meta.clip_text = true
	meta.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

	var bw := (CARD_W - 36.0 - 16.0) / 3.0
	var save := _mk_button(panel, "立即保存" if index == 0 else "保存", Vector2(18, BTN_Y), Vector2(bw, 30))
	var load := _mk_button(panel, "读取", Vector2(18 + bw + 8, BTN_Y), Vector2(bw, 30))
	var del := _mk_button(panel, "删除", Vector2(18 + (bw + 8) * 2, BTN_Y), Vector2(bw, 30))
	save.add_theme_color_override("font_color", Color("#8ce5c6"))
	del.add_theme_color_override("font_color", C_WARN)
	save.pressed.connect(_on_save.bind(index))
	load.pressed.connect(_on_load.bind(index))
	del.pressed.connect(_on_delete.bind(index))
	return { "emblem": emblem, "index": index, "status": status, "lines": lines, "meta": meta, "save": save, "load": load, "del": del }


func _build_path() -> void:
	_path_label = _mk_label(self, "", Vector2(GRID_X, 540), Vector2(1000, 16), 11, C_DIM)
	_path_label.clip_text = true
	_path_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


func _info_for(index: int) -> Dictionary:
	if index == 0:
		return SaveSystem.file_info(SaveSystem.save_path())
	return SaveSystem.slot_info(index)


func _refresh() -> void:
	for c in _cards:
		var index: int = c["index"]
		var info := _info_for(index)
		var has := not info.is_empty()
		(c["emblem"] as Label).visible = not has
		var usable := has and str(info.get("error", "")) == ""
		var status: Label = c["status"]
		status.text = "空" if not has else ("有存档" if usable else "读不了")
		status.add_theme_color_override("font_color", C_DIM if not has else (C_OK if usable else C_WARN))
		var texts := _lines(index, info)
		var lines: Array = c["lines"]
		for i in LINE_N:
			var l: Label = lines[i]
			l.text = str(texts[i]) if i < texts.size() else ""
			l.add_theme_color_override("font_color", C_TEXT if (i == 0 and usable) else (C_WARN if (i == 0 and has) else C_MUTED))
		var meta: Label = c["meta"]
		meta.text = "%.1f KB  ·  存档版本 v%d" % [float(info.get("size", 0)) / 1024.0, int(info.get("version", 0))] if has else ""
		(c["save"] as Button).disabled = SaveSystem.save_dir() == ""
		(c["load"] as Button).disabled = not usable
		(c["del"] as Button).disabled = not has
	_path_label.text = "存档位置  %s" % SaveSystem.save_dir()
	_apply_pending()


func _lines(index: int, info: Dictionary) -> Array:
	if info.is_empty():
		return ["还没有存档", "游戏会自动写这里" if index == 0 else "点「保存」把当前进度存到这里"]
	if str(info.get("error", "")) != "":
		return ["这个存档读不了", str(info["error"]), "可以删除，或等下一次自动存档"]
	var per := clampi(int(info.get("per", 0)), 0, GameData.per.size() - 1)
	var best := "—"
	if str(info.get("best_bond_id", "")) != "":
		var bd: Dictionary = GameData.bonds.get(str(info["best_bond_id"]), {})
		best = "%s %d" % [str(bd.get("n", info["best_bond_id"])), int(info.get("best_bond", 0))]
	return [
		"Day %d · %s　Lv.%d %s" % [int(info["day"]), str(GameData.per[per]), int(info["level"]), str(info["title"])],
		"现金 %s" % _fmt(int(info["cash"])),
		"节点 %d / %d　成就 %d / %d" % [int(info["done"]), _nodes_total, int(info["achv"]), _achv_total],
		"心愿 %d / %d　结局 %d" % [int(info["wishes"]), _wishes_total, int(info["endings"])],
		"最高羁绊　%s" % best,
		"保存于 %s" % _time_text(int(info["saved_at"])),
	]


# ---------------------------------------------------------------- 二次确认

func _unhandled_input(event: InputEvent) -> void:
	if _pending != "" and event.is_action_pressed("ui_cancel"):
		_cancel_pending()
		get_viewport().set_input_as_handled()


func _cancel_pending() -> void:
	_confirm_timer.stop()
	_pending = ""
	_apply_pending()


func _arm(key: String, label: String) -> void:
	_confirm_timer.start(8.0)
	_pending = key
	_pending_label = label
	_apply_pending()


func _apply_pending() -> void:
	_cancel_button.visible = _pending != ""
	_warning.text = ""
	if _pending != "":
		var action := _pending_label.trim_prefix("再点一次")
		var slot := _slot_name(_pending.to_int())
		var risk := "现有存档将被覆盖"
		if _pending == "del0":
			risk = "将同时重置当前游戏进度"
		elif _pending.begins_with("del"):
			risk = "此操作无法撤销"
		elif _pending.begins_with("load"):
			risk = "当前进度将被替换"
		_warning.text = "%s「%s」？%s。请在 8 秒内再次点击确认。" % [action, slot, risk]
	for c in _cards:
		var index: int = c["index"]
		(c["save"] as Button).text = _pending_label if _pending == "save%d" % index else ("立即保存" if index == 0 else "保存")
		(c["load"] as Button).text = _pending_label if _pending == "load%d" % index else "读取"
		(c["del"] as Button).text = _pending_label if _pending == "del%d" % index else "删除"


## 返回 true 表示这次点击已经生效（要么不需要确认，要么是第二次点击）
func _confirmed(key: String, label: String) -> bool:
	if _pending == key:
		_cancel_pending()
		return true
	_arm(key, label)
	return false


# ---------------------------------------------------------------- 操作

func _on_save(index: int) -> void:
	# 自动存档与空槽直接写（没有旧进度可覆盖）；覆盖手动槽才要两次点击
	if index != 0 and not _info_for(index).is_empty() and not _confirmed("save%d" % index, "再点一次覆盖"):
		return
	_cancel_pending()
	var ok := SaveSystem.save_game() if index == 0 else SaveSystem.save_slot(index)
	Toast.notify("已保存到%s" % _slot_name(index) if ok else "保存失败：没有可写的位置")
	_refresh()


func _on_load(index: int) -> void:
	if _info_for(index).is_empty():
		return
	if not _confirmed("load%d" % index, "再点一次读取"):
		return
	var ok := SaveSystem.load_game() if index == 0 else SaveSystem.load_slot(index)
	if not ok:
		Toast.notify("读取失败：这个存档不可用")
		_refresh()
		return
	Toast.notify("已读取%s%s" % [_slot_name(index), "（读取前的进度已备份）" if SaveSystem.has_backup() else ""])
	_refresh()
	_leave_after_load()


func _on_delete(index: int) -> void:
	if _info_for(index).is_empty():
		return
	if not _confirmed("del%d" % index, "再点一次删除"):
		return
	if index == 0:
		SaveSystem.delete_save()
		GameState.reset()   # 内存里的进度也一起清掉，免得下一次自动存档又把它写回来
		RPG.reset()
		Contacts.reset()
	else:
		SaveSystem.delete_slot(index)
	Toast.notify("已删除%s" % _slot_name(index))
	_refresh()


## 读完进度后回到游戏里：正在剧情中就回剧情，否则回地图。
## 只有本页是当前场景时才跳（点测把本页当子节点用，不能把点测场景顶掉）
func _leave_after_load() -> void:
	if _testing or get_tree().current_scene != self:
		return
	await get_tree().create_timer(0.6).timeout
	if not is_inside_tree():
		return
	get_tree().change_scene_to_file("res://scenes/story.tscn" if GameState.node_id != "" else "res://scenes/map2d.tscn")


# ---------------------------------------------------------------- 小工具

func _mk_label(parent: Control, text: String, pos: Vector2, sz: Vector2, fs: int = 14,
		color: Color = C_TEXT, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.clip_text = true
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
	b.clip_text = true
	b.add_theme_font_size_override("font_size", 12)
	b.add_theme_color_override("font_color", C_TEXT)
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_color_override("font_disabled_color", Color(0.32, 0.34, 0.38))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.118, 0.128, 0.150)
	sb.set_corner_radius_all(4)
	sb.set_border_width_all(1)
	sb.border_color = Color(0.215, 0.235, 0.270)
	var hover := sb.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.160, 0.175, 0.205)
	hover.border_color = Color(0.36, 0.40, 0.46)
	var press := sb.duplicate() as StyleBoxFlat
	press.bg_color = Color(0.090, 0.098, 0.115)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", press)
	b.add_theme_stylebox_override("disabled", sb)
	parent.add_child(b)
	return b


func _fmt(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	var cnt := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		cnt += 1
		if cnt % 3 == 0 and i > 0:
			out = "," + out
	return ("-" + out) if n < 0 else out


func _time_text(ts: int) -> String:
	if ts <= 0:
		return "未知"
	# saved_at 存的是 UTC 秒；显示时换成本机时区，否则会比真实时间差一个时差
	var bias := int(Time.get_time_zone_from_system().get("bias", 0))
	var t := Time.get_datetime_dict_from_unix_time(ts + bias * 60)
	return "%04d-%02d-%02d %02d:%02d" % [int(t["year"]), int(t["month"]), int(t["day"]), int(t["hour"]), int(t["minute"])]


## 心愿总数只用于显示「x / N」，读不到就当 0
func _count_wishes() -> int:
	var f := FileAccess.open(WISHES_PATH, FileAccess.READ)
	if f == null:
		return 0
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return 0
	var list: Variant = (parsed as Dictionary).get("wishes", [])
	return (list as Array).size() if list is Array else 0


# ---------------------------------------------------------------- 自检 / 截图

func _press(b: Button) -> void:
	b.pressed.emit()


func _wipe(dir: String) -> void:
	for name in ["save.json", "save.json.bak", "save.json.swap", "slot_1.json", "slot_2.json", "slot_3.json"]:
		var p := dir.path_join(name)
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	var ex := dir.path_join(SaveSystem.EXPORT_DIR)
	if DirAccess.dir_exists_absolute(ex):
		for name in DirAccess.get_files_at(ex):
			DirAccess.remove_absolute(ex.path_join(name))


func _write_text(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(text)
		f.close()


func _seed_state() -> void:
	GameState.reset()
	RPG.reset()
	Contacts.reset()
	GameState.cash = 12345
	GameState.day = 3
	GameState.per = 2
	GameState.xp = 250
	GameState.done = ["intro"]
	GameState.apply({ "flags": ["街面情报"] })
	GameState.bonds["su"] = 42
	RPG.equip("watch_brand")
	Contacts.choose_reply("fang", 0)   # 发一条、留两条待送达，存档里应当带着 pending


func _fail(msg: String) -> void:
	print("[save-test] FAIL ", msg)


## TIANSHU_SAVE_TEST=1：必须配合 TIANSHU_SAVE_DIR 指向一个临时目录，绝不碰真实存档
func _auto_test() -> void:
	await get_tree().process_frame
	var dir := SaveSystem.save_dir()
	print("[save-test] dir=", dir)
	if dir == "" or OS.get_environment("TIANSHU_SAVE_DIR") == "":
		print("[save-test] FAIL 必须设置 TIANSHU_SAVE_DIR 指向测试目录")
		get_tree().quit(1)
		return
	var fails := 0
	_wipe(dir)
	_refresh()

	# 1) 空状态：没有摘要，读取 / 删除不可点
	if not _info_for(0).is_empty() or not _info_for(1).is_empty():
		fails += 1
		_fail("开局应当没有任何存档")
	if not (_cards[1]["load"] as Button).disabled or not (_cards[1]["del"] as Button).disabled \
			or (_cards[1]["save"] as Button).disabled:
		fails += 1
		_fail("空槽的按钮状态不对")
	if (SaveSystem.peek_info() as Dictionary).size() != 0:
		fails += 1
		_fail("没有存档时 peek_info 应为空")

	# 2) 存到自动存档和空槽：各一次点击即存
	_seed_state()
	_press(_cards[0]["save"])
	_press(_cards[1]["save"])
	var i1 := _info_for(1)
	if int(i1.get("cash", -1)) != 12345 or int(i1.get("day", 0)) != 3 or int(i1.get("level", 0)) != 3 \
			or str(i1.get("best_bond_id", "")) != "su" or int(i1.get("saved_at", 0)) <= 0 \
			or str(i1.get("error", "x")) != "":
		fails += 1
		_fail("手动槽的摘要不对：%s" % str(i1))
	if (_cards[1]["load"] as Button).disabled or (cards_text(1).find("12,345") < 0):
		fails += 1
		_fail("手动槽的卡片没有显示 12,345：%s" % cards_text(1))

	# 3) 改状态后读取：第一次点击只武装，第二次才真读；读完主存档也跟着换成槽里的内容
	GameState.cash = 999
	GameState.day = 9
	RPG.unequip("acc")
	_press(_cards[1]["load"])
	if GameState.cash != 999:
		fails += 1
		_fail("读取不应一次点击就生效")
	_press(_cards[1]["load"])
	if GameState.cash != 12345 or GameState.day != 3 or RPG.equipped_in("acc") != "watch_brand" \
			or not Contacts.has_pending("fang") or not GameState.flags.has("街面情报"):
		fails += 1
		_fail("读取后状态没有恢复：cash=%d day=%d acc=%s" % [GameState.cash, GameState.day, RPG.equipped_in("acc")])
	if int(SaveSystem.peek_info().get("cash", -1)) != 12345 or not SaveSystem.has_backup():
		fails += 1
		_fail("读取手动槽后主存档应换成槽里的内容，并留有备份")

	# 4) 覆盖保存要两次点击
	GameState.cash = 777
	_press(_cards[1]["save"])
	if int(_info_for(1).get("cash", -1)) != 12345:
		fails += 1
		_fail("覆盖保存不应一次点击就生效")
	_press(_cards[1]["save"])
	if int(_info_for(1).get("cash", -1)) != 777:
		fails += 1
		_fail("第二次点击后应完成覆盖")

	# 5) 旧档（没有 meta / 没有 rpg / contacts 段）能读，时间退回文件修改时间
	var old := GameState.to_dict()
	old["cash"] = 2468
	_write_text(SaveSystem.slot_path(1), JSON.stringify(old))
	var i2 := _info_for(1)
	if str(i2.get("error", "x")) != "" or int(i2.get("cash", 0)) != 2468 or int(i2.get("saved_at", 0)) <= 0:
		fails += 1
		_fail("旧档摘要不对：%s" % str(i2))
	if not SaveSystem.load_slot(1) or GameState.cash != 2468 or RPG.count_of("watch_brand") <= 0:
		fails += 1
		_fail("旧档应当能读，且缺省段落回落到初始档")

	# 6) 删除要两次点击
	_press(_cards[1]["del"])
	if _info_for(1).is_empty():
		fails += 1
		_fail("删除不应一次点击就生效")
	_press(_cards[1]["del"])
	if not _info_for(1).is_empty() or (cards_text(1).find("还没有存档") < 0):
		fails += 1
		_fail("删除后卡片应为空")

	# 7) 坏掉的主存档：主菜单拿不到摘要（不显示「继续游戏」），存档页显示读不了且读取置灰
	_write_text(SaveSystem.save_path(), '{"done":["no_such_node"]}')
	_refresh()
	if not (SaveSystem.peek_info() as Dictionary).is_empty() or str(_info_for(0).get("error", "")) == "" \
			or not (_cards[0]["load"] as Button).disabled or SaveSystem.load_game():
		fails += 1
		_fail("坏存档应被识别：%s" % str(_info_for(0)))

	# 8) 删除主存档：卡片变空，内存进度也清掉
	_press(_cards[0]["del"])
	_press(_cards[0]["del"])
	if not _info_for(0).is_empty() or GameState.cash != 0 or RPG.count_of("watch_brand") != 1:
		fails += 1
		_fail("删除主存档后应为空且内存进度已清：cash=%d" % GameState.cash)

	_wipe(dir)
	print("[save-test] %s（%d 项失败）" % ["PASS" if fails == 0 else "FAIL", fails])
	get_tree().quit(1 if fails > 0 else 0)


func cards_text(index: int) -> String:
	var out := ""
	for l in _cards[index]["lines"]:
		out += (l as Label).text + " | "
	return out


func _shot_and_quit() -> void:
	await get_tree().create_timer(1.2).timeout
	var img := get_viewport().get_texture().get_image()
	var path := OS.get_environment("TIANSHU_SHOT")
	var err := img.save_png(path)
	print("[shot] ", path, " err=", err, " ", img.get_width(), "x", img.get_height())
	get_tree().quit()
