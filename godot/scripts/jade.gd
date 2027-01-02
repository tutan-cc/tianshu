extends Control
## 赌石（jade）：3D 原石 + 开窗看种水 + 一刀切开
## 售价固定；切开后的实际价值由种子决定。按最终盈亏定档。
## 玩法契约（不要删）：GameState.metric / GameState.apply / SaveSystem.save_game / 回 map2d。

const JadeStone = preload("res://scripts/jade_stone.gd")
const JadeStage = preload("res://scripts/jade_stage.gd")
const JadeAudio = preload("res://scripts/jade_audio.gd")

const ROUNDS := 3
const STONES_PER_ROUND := 3
const STONE_SCALE := 1.9
const SLOT_X: Array[float] = [-0.35, 0.0, 0.35]
const GOLD := Color(0.98, 0.83, 0.55)
const DIM := Color(0.72, 0.68, 0.58)
const GOOD := Color(0.62, 0.95, 0.70)
const BAD := Color(1.0, 0.62, 0.55)

const PITS := ["莫西沙", "大马坎", "会卡", "后江", "南齐", "木那", "帕敢"]
const STONE_TINTS := [
	Color(0.58, 0.80, 0.62),   # 青绿皮
	Color(0.90, 0.70, 0.46),   # 黄砂皮
	Color(0.58, 0.72, 0.88),   # 灰青皮
	Color(0.48, 0.48, 0.46),   # 黑乌砂
	Color(0.84, 0.54, 0.44),   # 红褐皮
	Color(0.70, 0.74, 0.60),   # 浅灰绿
]
const SKIN_GOOD := [
	"细砂皮·翻砂均匀，隐约见松花",
	"皮壳紧实，似有蟒带缠身",
	"黄砂皮·砂粒挺立，水头外透",
	"黑乌砂·皮薄，压灯有雾",
]
const SKIN_BAD := [
	"粗砂皮·皮松，多见癣",
	"灰白皮·砂粒松散，发干",
	"皮壳裂多，看不出表现",
	"老象皮·翻砂乱，色根不明",
]

const PROFIT_OK := 20
const PROFIT_PERFECT := 80

var _round := 1
var _cash := 0
var _best_delta := 0
var _settled_total := 0
var _choices: Array[Button] = []
var _target: Label
var _progress: ProgressBar
var _done := false
var _autoplay := false
var _seed := 4242
var _stones: Array = []
var _nodes: Array = []
var _sel := -1
var _hover := -1
var _phase := "intro"
var _busy := false
var _log: Array = []

var _stage: JadeStage
var _cash_label: Label
var _card_body: VBoxContainer
var _log_label: RichTextLabel
var _hint: Label
var _btn_open: Button
var _btn_cut: Button
var _btn_sell: Button
var _overlay: Control
var _overlay_box: VBoxContainer
var _auto_running := false
var _audio: JadeAudio


func _ready() -> void:
	_autoplay = OS.get_environment("TIANSHU_AUTOPLAY") == "1"
	# 普通游戏每局换料，演示与回归测试仍使用固定种子。
	if not _autoplay and OS.get_environment("TIANSHU_JADE_DEMO").is_empty() and OS.get_environment("TIANSHU_SHOT").is_empty():
		_seed = RandomNumberGenerator.new().randi() & 0x7fffffff
	_stage = JadeStage.new()
	_stage.name = "Stage"
	add_child(_stage)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_audio = JadeAudio.new()
	_audio.name = "Audio"
	add_child(_audio)
	_build_ui()
	_deal_round()
	_audio.start_bgm()
	_audio.play("enter_table")
	if _autoplay:
		call_deferred("_auto_loop")
	var demo := OS.get_environment("TIANSHU_JADE_DEMO")
	if demo != "":
		call_deferred("_run_demo", demo)
	if OS.get_environment("TIANSHU_SHOT") != "":
		_shot_and_quit()


# ── 随机 ──────────────────────────────────────────────────
func _rnd() -> float:
	_seed = (_seed * 1103515245 + 12345) & 0x7fffffff
	return float(_seed % 10000) / 10000.0


func _pick(arr: Array) -> Variant:
	return arr[int(_rnd() * float(arr.size())) % arr.size()]


# ── 数据 ──────────────────────────────────────────────────
func _quality_of(v: int) -> String:
	if v >= 90:
		return "glass"
	if v >= 55:
		return "apple"
	if v >= 25:
		return "float"
	return "bean"


func _deal_round() -> void:
	_clear_stones()
	_stones.clear()
	_nodes.clear()
	_sel = -1
	_hover = -1
	# 这一轮用哪几块料：先把模型池洗一次，一轮内三块不重样
	var models := JadeStone.model_paths()
	var model_start := 0
	if not models.is_empty():
		model_start = int(_rnd() * float(models.size())) % models.size()
	for i in range(STONES_PER_ROUND):
		var base := 20 + int(_rnd() * 40)
		# 一刀穷一刀富：多数料子切亏，偶尔大涨（切的平均期望略高于卖，但方差大）
		var value := int(float(base) * (0.25 + pow(_rnd(), 1.6) * 2.4))
		var q := _quality_of(value)
		var strong := value >= 45
		var skin: String = str(_pick(SKIN_GOOD if (strong and _rnd() < 0.72) or (not strong and _rnd() < 0.3) else SKIN_BAD))
		var pit: String = str(_pick(PITS))
		_stones.append({
			"price": base, "value": value, "opened": false, "quality": q,
			"pit": pit, "skin": skin, "settled": false, "action": "", "settle_delta": 0,
		})
		var st := JadeStone.new()
		st.name = "Stone%d" % i
		add_child(st)
		st.tint = STONE_TINTS[int(_rnd() * float(STONE_TINTS.size())) % STONE_TINTS.size()]
		st.uv_off = Vector2(_rnd(), _rnd())
		st.uv_rot = _rnd() * TAU
		st.uv_scale = 1.1 + _rnd() * 1.6
		if not models.is_empty():
			st.model_path = str(models[(model_start + i) % models.size()])
		st.setup(i, q)
		st.scale = Vector3.ONE * STONE_SCALE
		st.position = Vector3(SLOT_X[i], 0.0, 0.02)
		st.rotation.y = _rnd() * TAU
		st.rotation.z = (_rnd() - 0.5) * 0.10
		_nodes.append(st)
		st.intro_fall(0.34 if i != 1 else 0.46, 0.16 * float(i))
		_seed = (_seed * 1103515245 + 7919) & 0x7fffffff
	_phase = "pick"
	_busy = false
	_refresh_ui()
	_show_banner("第 %d 轮 · 三块新料" % _round, 1.1)


func _clear_stones() -> void:
	for n in _nodes:
		if is_instance_valid(n):
			n.queue_free()
	_nodes.clear()


# ── 交互 ──────────────────────────────────────────────────
func _unhandled_input(event: InputEvent) -> void:
	if _phase != "pick" or _busy:
		return
	if event is InputEventMouseMotion:
		_update_hover()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var hit := _pick_stone()
			if hit >= 0:
				_select(hit)
	elif event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			match k.keycode:
				KEY_1: _select(0)
				KEY_2: _select(1)
				KEY_3: _select(2)
				KEY_O:
					if _sel >= 0:
						_on_open()
				KEY_S:
					if _sel >= 0:
						_on_sell()
				KEY_K:
					if _sel >= 0:
						_on_cut()


func _pick_stone() -> int:
	var cam := _stage.camera
	if cam == null:
		return -1
	var mp := get_viewport().get_mouse_position()
	var from := cam.project_ray_origin(mp)
	var to := from + cam.project_ray_normal(mp) * 12.0
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collision_mask = 1
	var hit := get_viewport().get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return -1
	var col = hit.get("collider")
	if col == null:
		return -1
	var st = col.get_meta("stone", null)
	if st is JadeStone:
		return (st as JadeStone).index
	return -1


func _update_hover() -> void:
	if _phase != "pick":
		return
	var h := _pick_stone()
	if h == _hover:
		return
	_hover = h
	for i in range(_nodes.size()):
		var n: JadeStone = _nodes[i]
		if is_instance_valid(n) and not n.settled:
			n.set_hover(i == _hover and i != _sel)
	if _hover >= 0 and _hover != _sel:
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND)
	else:
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)


func _select(i: int) -> void:
	if _phase != "pick" or _busy:
		return
	if i < 0 or i >= _nodes.size():
		return
	var n: JadeStone = _nodes[i]
	if not is_instance_valid(n) or n.settled:
		return
	_sel = i
	_hover = -1
	for k in range(_nodes.size()):
		var s: JadeStone = _nodes[k]
		if is_instance_valid(s):
			s.set_selected(k == i)
			if k != i:
				s.set_hover(false)
	_stage.focus(SLOT_X[i] * 0.55, true)
	_refresh_ui()
	_audio.play("select")


func _on_open() -> void:
	if _sel < 0 or _busy or _phase != "pick":
		return
	var d: Dictionary = _stones[_sel]
	if bool(d["opened"]) or bool(d["settled"]):
		return
	var n: JadeStone = _nodes[_sel]
	_busy = true
	_phase = "busy"
	_refresh_ui()
	_audio.play("window")
	n.play_window()
	await get_tree().create_timer(0.62).timeout
	d["opened"] = true
	_log.append("[color=#9fe3b0]R%d 石头 %d 开窗：%s[/color]" % [_round, _sel + 1, str(JadeStone.look_of(str(d["quality"]))["name"])])
	_busy = false
	_phase = "pick"
	_refresh_ui()
	_update_hover()


func _on_cut() -> void:
	if _sel < 0 or _busy or _phase != "pick":
		return
	var d: Dictionary = _stones[_sel]
	if bool(d["settled"]):
		return
	var n: JadeStone = _nodes[_sel]
	_busy = true
	_phase = "busy"
	_refresh_ui()
	var at := n.global_position
	var h := 0.075 * STONE_SCALE
	_stage.saw_anim(at, h)
	_audio.play("cut")
	await get_tree().create_timer(0.62).timeout
	n.play_cut()
	await get_tree().create_timer(0.62).timeout
	_settle(_sel, "cut")


func _on_sell() -> void:
	if _sel < 0 or _busy or _phase != "pick":
		return
	var d: Dictionary = _stones[_sel]
	if bool(d["settled"]):
		return
	var n: JadeStone = _nodes[_sel]
	_busy = true
	_phase = "busy"
	_refresh_ui()
	n.play_sell()
	_audio.play("select", 0.85, -2.0)
	await get_tree().create_timer(0.5).timeout
	_settle(_sel, "sell")


func _settle(i: int, action: String) -> void:
	var s: Dictionary = _stones[i]
	if bool(s["settled"]):
		return
	var price := int(s["price"])
	var value := int(s["value"])
	var delta := 0
	if action == "sell":
		delta = _sell_price(price) - price
	else:
		delta = value - price
	s["settled"] = true
	s["action"] = action
	s["settle_delta"] = delta
	_cash += delta
	_best_delta = maxi(_best_delta, delta)
	_settled_total += 1
	_stage.reset_focus()
	var qn: String = str(JadeStone.look_of(str(s["quality"]))["name"])
	if action == "sell":
		_log.append("R%d 石头 %d 卖了：%+d" % [_round, i + 1, delta])
	else:
		_log.append("R%d 石头 %d 切开（%s）：%+d" % [_round, i + 1, qn, delta])
	var n: JadeStone = _nodes[i]
	if is_instance_valid(n):
		n.finish_settled()
	_flash_delta(i, delta)
	if delta > 0:
		_audio.play("win")
	else:
		_audio.play("lose")
	_sel = -1
	_busy = false
	_phase = "round" if _all_settled() else "pick"
	_refresh_ui()
	if _phase == "round":
		_end_round()


func _all_settled() -> bool:
	for s in _stones:
		if not bool(s["settled"]):
			return false
	return true


func _end_round() -> void:
	_phase = "round"
	if _round >= ROUNDS:
		_finish()
		return
	await get_tree().create_timer(0.9).timeout
	_round += 1
	_deal_round()


func _finish() -> void:
	if _done:
		return
	_done = true
	_phase = "done"
	var tier := "miss"
	if _cash >= PROFIT_PERFECT:
		tier = "perfect"
	elif _cash >= PROFIT_OK:
		tier = "ok"
	print("[jade] profit=%d tier=%s" % [_cash, tier])
	GameState.metric("jade_best_stone", float(_best_delta))
	match tier:
		"perfect": GameState.apply({"cash": 30, "int": 6})
		"ok": GameState.apply({"cash": 12, "int": 3})
		_: pass
	SaveSystem.save_game()
	_log.append("[color=#ffe08a]收工：盈亏 %+d（%s）[/color]" % [_cash, tier])
	_refresh_ui()
	_play_ending(tier)


func _play_ending(tier: String) -> void:
	var title := "交学费了"
	var sub := "一刀穷 · 下回再看"
	var reward := "无奖励"
	match tier:
		"perfect":
			title = "一刀富"
			sub = "眼光毒辣 · 满色开涨"
			reward = "现金 +30 ｜ 智力 +6"
		"ok":
			title = "小赚一笔"
			sub = "看得准 · 稳着来"
			reward = "现金 +12 ｜ 智力 +3"
	_show_big_card(title, sub, "本局盈亏 %+d　·　单石最高盈利 +%d\n%s" % [_cash, _best_delta, reward], GOOD if tier != "miss" else BAD)
	_audio.duck_bgm()
	_audio.play("result")
	await get_tree().create_timer(3.6 if not _autoplay else 0.6).timeout
	get_tree().change_scene_to_file("res://scenes/map2d.tscn")


# ── 自动局 / 演示 ─────────────────────────────────────────
func _auto_loop() -> void:
	if _auto_running:
		return
	_auto_running = true
	await get_tree().create_timer(0.5).timeout
	var guard := 0
	while not _done and guard < 400:
		guard += 1
		if _phase != "pick" or _busy:
			await get_tree().create_timer(0.15).timeout
			continue
		var idx := -1
		for i in range(_stones.size()):
			if not bool(_stones[i]["settled"]):
				idx = i
				break
		if idx < 0:
			await get_tree().create_timer(0.2).timeout
			continue
		_select(idx)
		await get_tree().create_timer(0.3).timeout
		if not _busy and _phase == "pick":
			_on_open()
			await get_tree().create_timer(0.8).timeout
		if not _busy and _phase == "pick":
			var v := int(_stones[idx]["value"])
			var p := int(_stones[idx]["price"])
			if v > int(float(p) * 1.3):
				_on_cut()
			else:
				_on_sell()
			await get_tree().create_timer(1.6).timeout
	_auto_running = false


func _run_demo(mode: String) -> void:
	await get_tree().create_timer(1.1).timeout
	match mode:
		"window":
			_select(1)
			await get_tree().create_timer(0.5).timeout
			_on_open()
		"cut":
			_select(1)
			await get_tree().create_timer(0.4).timeout
			_on_cut()
		"cut0", "cut1", "cut2":
			var idx := int(mode.substr(3))
			_select(idx)
			await get_tree().create_timer(0.4).timeout
			_on_cut()
		"cutwindow":
			_select(1)
			await get_tree().create_timer(0.4).timeout
			_on_open()
			await get_tree().create_timer(0.9).timeout
			_on_cut()
		"cutall":
			for i in range(_nodes.size()):
				if _phase != "pick" or _busy:
					await get_tree().create_timer(0.3).timeout
				_select(i)
				await get_tree().create_timer(0.35).timeout
				_on_cut()
				await get_tree().create_timer(1.9).timeout
			_stage.reset_focus()
			await get_tree().create_timer(1.2).timeout
		"end":
			_cash = 86
			_finish()


# ── UI ────────────────────────────────────────────────────
func _build_ui() -> void:
	var title := _label("赌石 · 一刀穷一刀富", 26, GOLD)
	title.position = Vector2(34, 18)
	add_child(title)

	var sub := _label("按 1 / 2 / 3 选料　·　免费开窗后再决定", 15, DIM)
	sub.position = Vector2(34, 56)
	add_child(sub)

	_cash_label = _label("", 22, GOLD)
	_cash_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_anchor(_cash_label, Control.PRESET_TOP_RIGHT, -320.0, 20.0, -34.0, 54.0)
	add_child(_cash_label)

	_target = _label("", 15, GOLD)
	_target.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_anchor(_target, Control.PRESET_TOP_WIDE, 0, 21, 0, 48)
	add_child(_target)
	_progress = ProgressBar.new()
	_progress.show_percentage = false
	_progress.max_value = ROUNDS * STONES_PER_ROUND
	_anchor(_progress, Control.PRESET_CENTER_TOP, -150, 58, 150, 65)
	for part in ["background", "fill"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#25382f") if part == "background" else GOOD
		style.set_corner_radius_all(4)
		_progress.add_theme_stylebox_override(part, style)
	_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_progress)

	for i in STONES_PER_ROUND:
		var choice := _mk_button("")
		choice.custom_minimum_size = Vector2(178, 36)
		choice.add_theme_font_size_override("font_size", 15)
		var x := (i - 1) * 194.0
		_anchor(choice, Control.PRESET_CENTER_TOP, x - 89, 104, x + 89, 144)
		choice.pressed.connect(_select.bind(i))
		add_child(choice)
		_choices.append(choice)

	_build_card()
	_build_log()
	_build_actions()

	_hint = _label("", 16, Color("#fff0ca"))
	_hint.add_theme_color_override("font_outline_color", Color("#1b110b"))
	_hint.add_theme_constant_override("outline_size", 5)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_anchor(_hint, Control.PRESET_BOTTOM_WIDE, 0.0, -122.0, 0.0, -96.0)
	add_child(_hint)

	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.visible = false
	add_child(_overlay)
	_overlay_box = VBoxContainer.new()
	_overlay_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_overlay_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(_overlay_box)


func _build_card() -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel_style(0.62))
	_anchor(panel, Control.PRESET_TOP_LEFT, 26.0, 104.0, 266.0, 354.0)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	panel.add_child(margin)
	_card_body = VBoxContainer.new()
	_card_body.add_theme_constant_override("separation", 7)
	_card_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(_card_body)


func _build_log() -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel_style(0.55))
	_anchor(panel, Control.PRESET_TOP_RIGHT, -266.0, 104.0, -26.0, 324.0)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 8)
	panel.add_child(margin)
	var vb := VBoxContainer.new()
	margin.add_child(vb)
	var cap := _label("交易账本", 17, GOLD)
	vb.add_child(cap)
	_log_label = RichTextLabel.new()
	_log_label.bbcode_enabled = true
	_log_label.scroll_following = true
	_log_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log_label.add_theme_font_size_override("normal_font_size", 14)
	_log_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_log_label)


func _build_actions() -> void:
	var bar := HBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 16)
	_anchor(bar, Control.PRESET_BOTTOM_WIDE, 0.0, -92.0, 0.0, -38.0)
	add_child(bar)

	_btn_open = _mk_button("开窗（免费）")
	_btn_open.pressed.connect(_on_open)
	bar.add_child(_btn_open)

	_btn_cut = _mk_button("切（一刀定生死）")
	_btn_cut.pressed.connect(_on_cut)
	_btn_cut.add_theme_stylebox_override("normal", _btn_style(Color("#15594b"), GOOD))
	bar.add_child(_btn_cut)

	_btn_sell = _mk_button("卖")
	_btn_sell.pressed.connect(_on_sell)
	bar.add_child(_btn_sell)


func _refresh_ui() -> void:
	_cash_label.text = "盈亏 %+d    已结 %d/%d" % [_cash, _settled_total, ROUNDS * STONES_PER_ROUND]
	_progress.value = _settled_total
	var goal := "已达一刀富"
	if _cash < PROFIT_OK:
		goal = "距小赚还差 %d" % (PROFIT_OK - _cash)
	elif _cash < PROFIT_PERFECT:
		goal = "距一刀富还差 %d" % (PROFIT_PERFECT - _cash)
	_target.text = "第 %d / %d 轮　·　%s" % [_round, ROUNDS, goal]
	for i in _choices.size():
		var choice := _choices[i]
		var stone: Dictionary = _stones[i]
		choice.disabled = _busy or _phase != "pick" or stone.settled
		var detail := "底价 %d" % int(stone.price)
		if stone.settled:
			detail = "%s %+d" % ["已售" if stone.action == "sell" else "已切", int(stone.settle_delta)]
		elif stone.opened:
			detail = str(JadeStone.look_of(stone.quality)["name"])
		choice.text = "%02d　%s" % [i + 1, detail]
		choice.add_theme_stylebox_override("normal", _btn_style(Color("#15594b") if i == _sel else Color("#101b1bea"), GOLD if i == _sel else Color("#83704f")))
		if stone.settled:
			choice.add_theme_color_override("font_disabled_color", GOOD if stone.settle_delta >= 0 else BAD)
	_cash_label.add_theme_color_override("font_color", GOOD if _cash >= 0 else BAD)
	_info_text()
	var can_act := _phase == "pick" and not _busy and _sel >= 0
	_btn_open.disabled = not can_act or (_sel >= 0 and bool(_stones[_sel]["opened"]))
	_btn_cut.disabled = not can_act
	_btn_sell.disabled = not can_act
	_btn_open.text = "[O]  免费开窗"
	_btn_sell.text = "[S]  转卖"
	_btn_cut.text = "[K]  切开"
	if _sel >= 0 and _sel < _stones.size():
		var d: Dictionary = _stones[_sel]
		_btn_open.text = "已开窗" if bool(d["opened"]) else "[O]  免费开窗"
		_btn_sell.text = "[S]  转卖  +%d" % (_sell_price(int(d.price)) - int(d.price))
	if _phase == "done":
		_hint.text = ""
	elif _sel < 0:
		_hint.text = "点一块原石 · 先开窗，再决定卖还是切" if _phase == "pick" else ""
	elif bool(_stones[_sel]["opened"]):
		_hint.text = "窗口已开：看好就切，没底就卖"
	else:
		_hint.text = "皮壳只是参考 · 开窗才见真章"
	_log_label.text = "\n".join(PackedStringArray(_log.slice(maxi(_log.size() - 8, 0))))


func _sell_price(p: int) -> int:
	return int(round(float(p) * 1.12))


func _info_text() -> void:
	for c in _card_body.get_children():
		_card_body.remove_child(c)
		c.queue_free()
	if _sel < 0:
		_card_body.add_child(_label("选料指南\n\n开窗　免费查看种水\n转卖　赚取约 12%% 差价\n切开　按实际价值结算\n\n盈利 %d / %d 解锁两档奖励" % [PROFIT_OK, PROFIT_PERFECT], 15, DIM))
		return
	var d: Dictionary = _stones[_sel]
	_card_body.add_child(_label("石头 %d ｜ 第 %d 轮" % [_sel + 1, _round], 13, DIM))
	_card_body.add_child(_label("场口：%s" % str(d["pit"]), 17, GOLD))
	var skin := _label("皮壳：%s" % str(d["skin"]), 14, Color(0.82, 0.78, 0.68))
	skin.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	skin.custom_minimum_size = Vector2(200, 0)
	_card_body.add_child(skin)
	_card_body.add_child(_label("底价：%d" % int(d["price"]), 17, GOLD))
	if bool(d["opened"]):
		var lk := JadeStone.look_of(str(d["quality"]))
		var col := GOOD if int(d["value"]) >= int(d["price"]) else BAD
		_card_body.add_child(_label("开窗：%s" % str(lk["name"]), 17, col))
		var v := int(d["value"])
		var comment := "水头足，色根活"
		if v < 25:
			comment = "发干，别切"
		elif v < 55:
			comment = "一般料子，见好就收"
		elif v < 90:
			comment = "成色不错，可以赌一刀"
		var c2 := _label(comment, 13, DIM)
		c2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		c2.custom_minimum_size = Vector2(200, 0)
		_card_body.add_child(c2)
	else:
		_card_body.add_child(_label("开窗：未开", 16, Color(0.62, 0.60, 0.55)))
	if bool(d["settled"]):
		var delta := int(d["settle_delta"])
		_card_body.add_child(_label("已%s ｜ 盈亏 %+d" % ["卖" if str(d["action"]) == "sell" else "切", delta],
			17, GOOD if delta >= 0 else BAD))


# ── 小工具 ────────────────────────────────────────────────
func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _anchor(n: Control, preset: int, l: float, t: float, r: float, b: float) -> void:
	n.set_anchors_preset(preset)
	n.offset_left = l
	n.offset_top = t
	n.offset_right = r
	n.offset_bottom = b


func _panel_style(alpha: float) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.025, 0.085, 0.078, maxf(0.84, alpha))
	s.border_color = Color(0.75, 0.62, 0.40, 0.35)
	s.set_border_width_all(1)
	s.set_corner_radius_all(8)
	s.content_margin_left = 2
	s.content_margin_right = 2
	s.content_margin_top = 2
	s.content_margin_bottom = 2
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 8
	return s


func _mk_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(190, 46)
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_color_override("font_color", Color(0.98, 0.94, 0.86))
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.95, 0.78))
	b.add_theme_color_override("font_disabled_color", Color(0.55, 0.52, 0.46))
	b.add_theme_stylebox_override("normal", _btn_style(Color(0.07, 0.06, 0.05, 0.86), Color(0.62, 0.50, 0.32, 0.55)))
	b.add_theme_stylebox_override("hover", _btn_style(Color(0.16, 0.13, 0.09, 0.92), Color(0.95, 0.78, 0.46, 0.9)))
	b.add_theme_stylebox_override("pressed", _btn_style(Color(0.22, 0.17, 0.10, 0.95), Color(1.0, 0.86, 0.55, 1.0)))
	b.add_theme_stylebox_override("disabled", _btn_style(Color(0.05, 0.05, 0.05, 0.55), Color(0.35, 0.33, 0.30, 0.4)))
	return b


func _btn_style(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(6)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s


func _flash_delta(i: int, delta: int) -> void:
	var l := _label("%+d" % delta, 30, GOOD if delta >= 0 else BAD)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var screen := _screen_of_stone(i)
	l.position = screen - Vector2(40, 30)
	l.size = Vector2(80, 40)
	add_child(l)
	var tw := create_tween().set_parallel(true)
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "position:y", l.position.y - 60.0, 1.0)
	tw.tween_property(l, "modulate:a", 0.0, 1.0).set_delay(0.35)
	tw.chain().tween_callback(l.queue_free)


func _screen_of_stone(i: int) -> Vector2:
	if i < 0 or i >= _nodes.size():
		return get_viewport_rect().size * 0.5
	var n: JadeStone = _nodes[i]
	if not is_instance_valid(n) or _stage.camera == null:
		return get_viewport_rect().size * 0.5
	var wp := n.global_position + Vector3(0, 0.115, 0)
	var screen := _stage.camera.unproject_position(wp)
	return get_global_transform_with_canvas().affine_inverse() * screen


func _show_banner(text: String, sec: float) -> void:
	var l := _label(text, 34, GOLD)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.offset_top = 150.0
	l.offset_bottom = 210.0
	l.modulate.a = 0.0
	add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "modulate:a", 1.0, 0.35)
	tw.tween_interval(sec)
	tw.tween_property(l, "modulate:a", 0.0, 0.5)
	tw.tween_callback(l.queue_free)


func _show_big_card(title: String, sub: String, body: String, color: Color) -> void:
	_overlay.visible = true
	for c in _overlay_box.get_children():
		_overlay_box.remove_child(c)
		c.queue_free()
	var scrim := ColorRect.new()
	scrim.color = Color(0.02, 0.016, 0.012, 0.62)
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(scrim)
	_overlay.move_child(scrim, 0)
	_hint.text = ""
	for b in _choices + [_btn_open, _btn_cut, _btn_sell]:
		b.visible = false
	_overlay_box.add_child(_spacer(150))
	var t := _label(title, 54, color)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overlay_box.add_child(t)
	var s := _label(sub, 20, DIM)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overlay_box.add_child(s)
	_overlay_box.add_child(_spacer(18))
	var b := _label(body, 18, Color(0.92, 0.88, 0.80))
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overlay_box.add_child(b)
	_overlay.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_overlay, "modulate:a", 1.0, 0.5)


func _spacer(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c


# ── 截图 ──────────────────────────────────────────────────
func _shot_and_quit() -> void:
	var delay := 2.4
	var d := OS.get_environment("TIANSHU_SHOT_DELAY")
	if d != "":
		delay = float(d)
	await get_tree().create_timer(delay).timeout
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := OS.get_environment("TIANSHU_SHOT")
	var err := img.save_png(path)
	print("[shot] ", path, " err=", err, " ", img.get_width(), "x", img.get_height())
	print("[fps] ", Performance.get_monitor(Performance.TIME_FPS))
	get_tree().quit()
