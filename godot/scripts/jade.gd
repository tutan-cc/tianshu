extends Control
## 赌石（jade）：三块原石，可先开窗看种水，再决定「卖」还是「切」
## 售价固定；切开后的实际价值由种子决定。按最终盈亏定档。

const ROUNDS := 3
const STONES_PER_ROUND := 3

var _round := 1
var _cash := 0
var _done := false
var _autoplay := false
var _seed := 4242
var _stones: Array = []
var _log: Array = []

var _info: Label
var _log_label: RichTextLabel
var _box: VBoxContainer


func _ready() -> void:
	_autoplay = OS.get_environment("TIANSHU_AUTOPLAY") == "1"
	var bg := TextureRect.new()
	bg.texture = load("res://art/bg/minigames/jade_bg.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.show_behind_parent = true
	add_child(bg)
	var _shade := ColorRect.new()
	_shade.color = Color(0, 0, 0, 0.42)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_shade)
	_build()
	_deal_round()
	if OS.get_environment("TIANSHU_SHOT") != "":
		_shot_and_quit()


func _rnd() -> float:
	_seed = (_seed * 1103515245 + 12345) & 0x7fffffff
	return float(_seed % 10000) / 10000.0


func _build() -> void:
	var title := Label.new()
	title.text = "赌石 · 一刀穷一刀富"
	title.position = Vector2(36, 24)
	title.add_theme_font_size_override("font_size", 26)
	add_child(title)

	_info = Label.new()
	_info.position = Vector2(36, 64)
	_info.add_theme_font_size_override("font_size", 17)
	add_child(_info)

	_box = VBoxContainer.new()
	_box.position = Vector2(36, 120)
	_box.add_theme_constant_override("separation", 14)
	add_child(_box)

	_log_label = RichTextLabel.new()
	_log_label.position = Vector2(760, 120)
	_log_label.size = Vector2(460, 460)
	_log_label.bbcode_enabled = true
	add_child(_log_label)


func _deal_round() -> void:
	_stones.clear()
	for i in range(STONES_PER_ROUND):
		var base := 20 + int(_rnd() * 40)
		var value := int(float(base) * (0.2 + _rnd() * 2.6))
		_stones.append({
			"price": base, "value": value, "opened": false,
			"hint": _hint_of(value), "settled": false, "action": "", "settle_delta": 0,
		})
	_render()


func _hint_of(v: int) -> String:
	if v >= 90:
		return "开窗：满色·冰种（水头极好）"
	if v >= 55:
		return "开窗：阳绿·糯冰（成色不错）"
	if v >= 25:
		return "开窗：飘花·糯种（一般）"
	return "开窗：灰底·豆种（发干）"


func _render() -> void:
	_info.text = "第 %d / %d 块石头 ｜ 盈亏 %+d ｜ 先开窗，再决定卖或切" % [_round, ROUNDS, _cash]
	for c in _box.get_children():
		c.queue_free()
	var i := 0
	for st in _stones:
		var s: Dictionary = st
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var label := Label.new()
		var opened_txt := "｜" + str(s["hint"]) if bool(s["opened"]) else "｜未开窗"
		label.text = "石头 %d ｜ 售价 %d%s" % [i + 1, int(s["price"]), opened_txt]
		label.custom_minimum_size = Vector2(520, 0)
		row.add_child(label)
		if not bool(s["settled"]):
			var b_open := Button.new()
			b_open.text = "开窗"
			b_open.disabled = bool(s["opened"])
			b_open.pressed.connect(_on_open.bind(i))
			row.add_child(b_open)
			var b_sell := Button.new()
			b_sell.text = "卖（%d）" % int(s["price"])
			b_sell.pressed.connect(_on_settle.bind(i, "sell"))
			row.add_child(b_sell)
			var b_cut := Button.new()
			b_cut.text = "切"
			b_cut.pressed.connect(_on_settle.bind(i, "cut"))
			row.add_child(b_cut)
		else:
			var done := Label.new()
			done.text = "已%s ｜ 盈亏 %+d" % ["卖" if str(s["action"]) == "sell" else "切", int(s["settle_delta"])]
			done.modulate = Color(0.7, 0.9, 0.7) if int(s["settle_delta"]) >= 0 else Color(1.0, 0.7, 0.7)
			row.add_child(done)
		_box.add_child(row)
		i += 1
	_log_label.text = "\n".join(PackedStringArray(_log.slice(maxi(_log.size() - 8, 0))))
	if _autoplay:
		call_deferred("_auto_step")


func _on_open(i: int) -> void:
	_stones[i]["opened"] = true
	_log.append("石头 %d 开窗" % (i + 1))
	_render()


func _on_settle(i: int, action: String) -> void:
	var s: Dictionary = _stones[i]
	if bool(s["settled"]):
		return
	var price := int(s["price"])
	var value := int(s["value"])
	var delta := 0
	if action == "sell":
		delta = int(round(float(price) * 1.12)) - price
	else:
		delta = value - price
	s["settled"] = true
	s["action"] = action
	s["settle_delta"] = delta
	_cash += delta
	_log.append("石头 %d %s：%+d" % [i + 1, "卖" if action == "sell" else "切", delta])
	if _all_settled():
		if _round >= ROUNDS:
			_finish()
			return
		_round += 1
		_deal_round()
		return
	_render()


func _all_settled() -> bool:
	for s in _stones:
		if not bool(s["settled"]):
			return false
	return true


func _auto_step() -> void:
	await get_tree().create_timer(0.05).timeout
	for i in range(_stones.size()):
		if bool(_stones[i]["settled"]):
			continue
		if not bool(_stones[i]["opened"]):
			_on_open(i)
			return
	for i in range(_stones.size()):
		var s2: Dictionary = _stones[i]
		if bool(s2["settled"]):
			continue
		var v := int(s2["value"])
		var price := int(s2["price"])
		_on_settle(i, "cut" if v > int(float(price) * 1.3) else "sell")
		return


func _finish() -> void:
	if _done:
		return
	_done = true
	var tier := "miss"
	if _cash >= 80:
		tier = "perfect"
	elif _cash >= 20:
		tier = "ok"
	print("[jade] profit=%d tier=%s" % [_cash, tier])
	var _best := 0
	for _st in _stones:
		_best = maxi(_best, int(_st.get("settle_delta", 0)))
	GameState.metric("jade_best_stone", float(_best))
	match tier:
		"perfect": GameState.apply({"cash": 30, "int": 6})
		"ok": GameState.apply({"cash": 12, "int": 3})
		_: pass
	SaveSystem.save_game()
	_log.append("[color=#ffe08a]收工：盈亏 %+d（%s）[/color]" % [_cash, tier])
	_render()
	await get_tree().create_timer(1.0 if not _autoplay else 0.2).timeout
	get_tree().change_scene_to_file("res://scenes/map2d.tscn")


func _shot_and_quit() -> void:
	await get_tree().create_timer(2.0).timeout
	var img := get_viewport().get_texture().get_image()
	var path := OS.get_environment("TIANSHU_SHOT")
	var err := img.save_png(path)
	print("[shot] ", path, " err=", err, " ", img.get_width(), "x", img.get_height())
	get_tree().quit()