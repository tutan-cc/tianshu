extends Control
## 合同谈判（talk）：把对手底线压到 20 以下算谈成
## 规则对齐网页版：底线 60 起、每回合 3 行动力、对手每回合按招式消耗你的筹码

const MOVES := [
	{"n": "抬价", "cost": 3, "say": "「这个数，我不能少。」"},
	{"n": "拖时间", "cost": 2, "say": "「再等等，我再想想。」"},
	{"n": "叫板", "cost": 4, "say": "「不签？那这单给别人。」"},
	{"n": "摊牌", "cost": 5, "say": "「底价给你，签不签一句话。」"},
]

var _inter: Dictionary = {}
var _resolve := 60
var _chips := 12
var _ap := 3
var _turn := 1
var _revealed := 2
var _done := false
var _autoplay := false
var _log: Array = []

var _resolve_bar: ProgressBar
var _chips_bar: ProgressBar
var _num: Label
var _opp: Label
var _log_label: RichTextLabel
var _flag_btn: Button
var _flag2_btn: Button


func _ready() -> void:
	_autoplay = OS.get_environment("TIANSHU_AUTOPLAY") == "1"
	var node: Dictionary = GameData.node(GameState.node_id)
	_inter = node.get("inter", {})
	var b_hong: int = int(GameState.bonds.get("hong", 0))
	var b_man: int = int(GameState.bonds.get("man", 0))
	_resolve = 60 - (8 if b_man >= 20 else 0)
	_chips = 12 + (3 if b_hong >= 20 else 0)
	var sc: Dictionary = _inter.get("startChips", {})
	if not sc.is_empty() and GameState.flags.has(str(sc.get("needFlag", ""))):
		_chips += int(sc.get("chips", 0))
	_build()
	_render()
	if _autoplay:
		_autoplay_loop()


func _build() -> void:
	var bg := TextureRect.new()
	bg.texture = load("res://art/bg/minigames/talk_bg.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.show_behind_parent = true
	add_child(bg)
	var _shade := ColorRect.new()
	_shade.color = Color(0, 0, 0, 0.42)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_shade)

	var title := Label.new()
	title.text = str(_inter.get("title", "合同谈判"))
	title.position = Vector2(44, 28)
	title.add_theme_font_size_override("font_size", 28)
	add_child(title)

	var hint := Label.new()
	hint.text = "把对方底线压到 20 以下即谈成 · 每回合 3 行动力 · 筹码耗尽则谈崩"
	hint.position = Vector2(44, 68)
	hint.modulate = Color(0.72, 0.78, 0.84)
	add_child(hint)

	_resolve_bar = ProgressBar.new()
	_resolve_bar.position = Vector2(44, 104)
	_resolve_bar.size = Vector2(520, 22)
	_resolve_bar.max_value = 60.0
	add_child(_resolve_bar)

	_chips_bar = ProgressBar.new()
	_chips_bar.position = Vector2(44, 136)
	_chips_bar.size = Vector2(520, 18)
	_chips_bar.max_value = 18.0
	add_child(_chips_bar)

	_num = Label.new()
	_num.position = Vector2(44, 162)
	_num.add_theme_font_size_override("font_size", 18)
	add_child(_num)

	_opp = Label.new()
	_opp.position = Vector2(44, 210)
	_opp.size = Vector2(700, 70)
	_opp.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_opp.add_theme_font_size_override("font_size", 20)
	add_child(_opp)

	var box := VBoxContainer.new()
	box.position = Vector2(44, 300)
	box.add_theme_constant_override("separation", 10)
	add_child(box)

	_add_action(box, "施压（2 行动力）· 底线 -14 · 筹码 -2", func(): _act("press"))
	_add_action(box, "让利（1 行动力）· 底线 -4 · 筹码 +1", func(): _act("give"))
	_add_action(box, "试探（1 行动力）· 底线 -2 · 看穿对手两步", func(): _act("probe"))
	_flag_btn = _add_action(box, "摊 牌（牌桌情报）· 底线 -18 · 筹码 +2", func(): _act("flag"))
	_flag2_btn = _add_action(box, "摊 牌（顾曼的那半句）· 底线 -10 · 筹码 +1", func(): _act("flag2"))

	_log_label = RichTextLabel.new()
	_log_label.position = Vector2(760, 104)
	_log_label.size = Vector2(460, 480)
	_log_label.bbcode_enabled = true
	_log_label.scroll_following = true
	add_child(_log_label)


func _add_action(parent: VBoxContainer, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(660, 42)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _flag_opt() -> Dictionary:
	var fo: Dictionary = _inter.get("flagOpt", {})
	if fo.is_empty():
		return {}
	if GameState.flags.has(str(fo.get("needFlag", ""))):
		return fo
	return {}


func _flag2_opt() -> Dictionary:
	var list: Array = _inter.get("flagOpts", [])
	for o in list:
		var d: Dictionary = o
		if GameState.flags.has(str(d.get("needFlag", ""))):
			return d
	return {}


func _move(t: int) -> Dictionary:
	return MOVES[(t - 1) % MOVES.size()]


func _render() -> void:
	_resolve_bar.value = maxf(float(_resolve), 0.0)
	_chips_bar.value = maxf(float(_chips), 0.0)
	_num.text = "底线 %d/60 · 筹码 %d · 第 %d 回合 · 行动力 %s" % [
		maxi(_resolve, 0), maxi(_chips, 0), _turn, "●".repeat(maxi(_ap, 0)) + "○".repeat(maxi(3 - _ap, 0))]
	var mv := _move(_turn)
	var txt := "对手下一步：%s（将消耗你 %d 筹码）" % [str(mv["n"]), int(mv["cost"])]
	if _revealed > 2:
		var nx := _move(_turn + 1)
		txt += "\n预判：再下一步 %s（消耗 %d）" % [str(nx["n"]), int(nx["cost"])]
	_opp.text = txt
	_flag_btn.visible = not _flag_opt().is_empty()
	_flag2_btn.visible = not _flag2_opt().is_empty()
	_log_label.text = "\n".join(_log.slice(maxi(_log.size() - 7, 0)))


func _log_line(s: String) -> void:
	_log.append(s)


func _act(kind: String) -> void:
	if _done:
		return
	if kind == "press":
		if _ap < 2:
			return
		_ap -= 2; _resolve -= 14; _chips -= 2
		_log_line("你：施压「合同条款按我说的改。」底线 -14 筹码 -2")
	elif kind == "give":
		if _ap < 1:
			return
		_ap -= 1; _resolve -= 4; _chips += 1
		_log_line("你：让利「第一批货的账期我给你延。」底线 -4 筹码 +1")
	elif kind == "probe":
		if _ap < 1:
			return
		_ap -= 1; _resolve -= 2; _revealed = 3
		_log_line("你：试探「金老板，你身后那位是什么意思？」底线 -2 预判 2 步")
	elif kind == "flag":
		var fo := _flag_opt()
		if fo.is_empty() or _ap < 1:
			return
		_ap -= 1; _resolve -= 18; _chips += 2
		GameState.apply(fo.get("r", {}))
		_log_line("你：摊牌（牌桌情报）" + str(fo.get("say", "")) + " 底线 -18 筹码 +2")
	elif kind == "flag2":
		var fo2 := _flag2_opt()
		if fo2.is_empty() or _ap < 1:
			return
		_ap -= 1; _resolve -= 10; _chips += 1
		GameState.apply(fo2.get("r", {}))
		_log_line("你：摊牌（顾曼的赏识）" + str(fo2.get("say", "")) + " 底线 -10 筹码 +1")
	_check_or_turn()


func _check_or_turn() -> void:
	if _resolve <= 20 and _chips > 0:
		_finish("perfect")
		return
	if _chips <= 0:
		_finish("miss")
		return
	if _ap <= 0:
		_end_turn()
	else:
		_render()


func _end_turn() -> void:
	var mv := _move(_turn)
	_chips -= int(mv["cost"])
	_log_line("[color=#ff8a9a>对手：%s[/color] %s 筹码 -%d" % [str(mv["n"]), str(mv["say"]), int(mv["cost"])])
	_turn += 1
	_ap = 3
	_revealed = 2
	if _resolve <= 20 and _chips > 0:
		_finish("perfect")
		return
	if _chips <= 0:
		_finish("miss")
		return
	if _turn > 7:
		_finish("ok" if _resolve <= 35 else "miss")
		return
	_render()


func _finish(tier: String) -> void:
	if _done:
		return
	_done = true
	var fx: Dictionary = _inter.get(tier, {})
	print("[talk] resolve=%d chips=%d turn=%d tier=%s" % [_resolve, _chips, _turn, tier])
	if tier != "miss":
		GameState.metric("talk_done", true)
	GameState.apply(fx)
	GameState.pending_after = true
	SaveSystem.save_game()
	_log_line("[color=#ffe08a>%s（底线 %d，筹码 %d）[/color]" % [
		"谈成" if tier != "miss" else "谈崩", maxi(_resolve, 0), maxi(_chips, 0)])
	_render()
	await get_tree().create_timer(0.9 if not _autoplay else 0.2).timeout
	get_tree().change_scene_to_file("res://scenes/story.tscn")


func _autoplay_loop() -> void:
	while not _done:
		await get_tree().create_timer(0.15).timeout
		if _done:
			return
		if not _flag_opt().is_empty() and _ap >= 1:
			_act("flag")
		elif _ap >= 2 and _chips > 3:
			_act("press")
		elif _ap >= 1:
			_act("give")
		else:
			_end_turn()