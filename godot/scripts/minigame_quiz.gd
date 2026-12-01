extends Control
## 题库问答（对应网页版 quiz 类型）：3 题，全对 / 过半 / 不足 三档结算
## 支持节点里的 cold（牌桌结梁子）与 pre（牌桌赏识）两种前置分支

var _node: Dictionary = {}
var _inter: Dictionary = {}
var _questions: Array = []
var _qidx := 0
var _time_left := 30.0
var _correct := 0
var _done := false
var _autoplay := false

var _q_label: Label
var _progress: Label
var _opts_box: VBoxContainer
var _feedback: Label


func _ready() -> void:
	_autoplay = OS.get_environment("TIANSHU_AUTOPLAY") == "1"
	_node = GameData.node(GameState.node_id)
	_inter = _node.get("inter", {})
	var key := str(_inter.get("quiz", "lib"))
	_questions = GameData.quizzes.get(key, [])
	_time_left = 30.0 + GameState.take_buff("time")
	print("[buff] quiz 限时 %.0fs" % _time_left)
	_build()
	if _apply_pre() or _apply_cold():
		return
	_show_question()


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.06, 0.09)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var title := Label.new()
	title.text = "答题 · %s" % str(_inter.get("title", _node.get("name", "")))
	title.position = Vector2(48, 36)
	title.add_theme_font_size_override("font_size", 28)
	add_child(title)

	_progress = Label.new()
	_progress.position = Vector2(48, 76)
	_progress.modulate = Color(0.7, 0.78, 0.85)
	add_child(_progress)

	_q_label = Label.new()
	_q_label.position = Vector2(48, 130)
	_q_label.size = Vector2(980, 120)
	_q_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_q_label.add_theme_font_size_override("font_size", 22)
	add_child(_q_label)

	_opts_box = VBoxContainer.new()
	_opts_box.position = Vector2(48, 270)
	_opts_box.add_theme_constant_override("separation", 12)
	add_child(_opts_box)

	_feedback = Label.new()
	_feedback.position = Vector2(48, 620)
	_feedback.add_theme_font_size_override("font_size", 18)
	_feedback.modulate = Color(0.95, 0.85, 0.6)
	add_child(_feedback)


func _apply_pre() -> bool:
	var pres: Array = _inter.get("pre", [])
	for p in pres:
		var pre: Dictionary = p
		var need := str(pre.get("needFlag", ""))
		if need != "" and GameState.flags.has(need):
			GameState.apply(pre.get("r", {}))
			_feedback.text = str(pre.get("t", ""))
			return false
	return false


func _apply_cold() -> bool:
	var cold: Dictionary = _inter.get("cold", {})
	if cold.is_empty():
		return false
	var need := str(cold.get("needFlag", ""))
	if need != "" and GameState.flags.has(need):
		GameState.apply(cold.get("r", {}))
		_q_label.text = str(cold.get("t", ""))
		_feedback.text = str(cold.get("why", ""))
		for c in _opts_box.get_children():
			c.queue_free()
		_finish("lose")
		return true
	return false


func _show_question() -> void:
	if _qidx >= _questions.size():
		_finish(_tier())
		return
	var q: Dictionary = _questions[_qidx]
	_progress.text = "第 %d / %d 题 · 已答对 %d · 剩余 %d 秒" % [_qidx + 1, _questions.size(), _correct, int(_time_left)]
	_q_label.text = str(q.get("q", ""))
	for c in _opts_box.get_children():
		c.queue_free()
	var opts: Array = q.get("opts", [])
	for i in range(opts.size()):
		var b := Button.new()
		b.text = "%s. %s" % [String.chr(65 + i), str(opts[i])]
		b.custom_minimum_size = Vector2(760, 44)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(_on_answer.bind(i, int(q.get("a", 0))))
		_opts_box.add_child(b)
	if _autoplay:
		await get_tree().create_timer(0.15).timeout
		if not _done:
			_on_answer(int(q.get("a", 0)), int(q.get("a", 0)))


func _process(delta: float) -> void:
	if _done or _questions.is_empty():
		return
	_time_left -= delta
	if int(_time_left) % 5 == 0:
		_progress.text = "第 %d / %d 题 · 已答对 %d · 剩余 %d 秒" % [mini(_qidx + 1, _questions.size()), _questions.size(), _correct, maxi(int(_time_left), 0)]
	if _time_left <= 0.0:
		_finish(_tier())


func _on_answer(picked: int, answer: int) -> void:
	if _done:
		return
	if picked == answer:
		_correct += 1
		_feedback.text = "答对了"
		_feedback.modulate = Color(0.55, 0.9, 0.6)
	else:
		_feedback.text = "答错了（正确：%s）" % String.chr(65 + answer)
		_feedback.modulate = Color(0.95, 0.55, 0.55)
	_qidx += 1
	await get_tree().create_timer(0.25 if _autoplay else 0.9).timeout
	_show_question()


func _tier() -> String:
	var total: int = _questions.size()
	if total == 0:
		return "part"
	if _correct >= total:
		return "win"
	if _correct * 2 >= total:
		return "part"
	return "lose"


func _finish(tier: String) -> void:
	if _done:
		return
	_done = true
	var fx: Dictionary = _inter.get(tier, {})
	print("[quiz] correct=%d/%d tier=%s" % [_correct, _questions.size(), tier])
	if tier == "win" and str(_inter.get("quiz", "")) == "biz":
		GameState.metric("biz_quiz_win", true)
	GameState.apply(fx)
	GameState.pending_after = true
	SaveSystem.save_game()
	_feedback.text = "%s · 答对 %d/%d" % [_tier_name(tier), _correct, _questions.size()]
	await get_tree().create_timer(0.8 if not _autoplay else 0.2).timeout
	get_tree().change_scene_to_file("res://scenes/story.tscn")


func _tier_name(tier: String) -> String:
	match tier:
		"win": return "全对"
		"part": return "过半"
		_: return "没过关"