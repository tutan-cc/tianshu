extends Control
## 股票：六个交易日，买入/卖出/观望，按期末资产定档
## 初始 100，日内波动确定性序列（避免随机导致测试不稳）

const DAYS := 6
const MOVES := [12.0, -7.0, 22.0, -14.0, 9.0, 18.0]

var _inter: Dictionary = {}
var _price := 100.0
var _cash := 100.0
var _shares := 0
var _day := 1
var _done := false
var _autoplay := false
var _log: Array = []

var _info: Label
var _price_label: Label
var _log_label: RichTextLabel


func _ready() -> void:
	_autoplay = OS.get_environment("TIANSHU_AUTOPLAY") == "1"
	var node: Dictionary = GameData.node(GameState.node_id)
	_inter = node.get("inter", {})
	_cash += GameState.take_buff("capital")
	print("[buff] stock 本金 %.0f" % _cash)
	_build()
	_render()
	if _autoplay:
		_autoplay_loop()


func _build() -> void:
	var bg := TextureRect.new()
	bg.texture = load("res://art/bg/minigames/stock_bg.png")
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
	title.text = "投资大厦 · 六个交易日"
	title.position = Vector2(48, 34)
	title.add_theme_font_size_override("font_size", 28)
	add_child(title)

	_info = Label.new()
	_info.position = Vector2(48, 92)
	_info.add_theme_font_size_override("font_size", 20)
	add_child(_info)

	_price_label = Label.new()
	_price_label.position = Vector2(48, 140)
	_price_label.add_theme_font_size_override("font_size", 34)
	add_child(_price_label)

	var box := VBoxContainer.new()
	box.position = Vector2(48, 240)
	box.add_theme_constant_override("separation", 12)
	add_child(box)
	for pair in [["买入 25% 仓位", "buy"], ["全部买入", "buyall"], ["卖出一半", "sellhalf"], ["全部卖出", "sellall"], ["观望", "hold"]]:
		var b := Button.new()
		b.text = str(pair[0])
		b.custom_minimum_size = Vector2(420, 44)
		b.pressed.connect(_on_action.bind(str(pair[1])))
		box.add_child(b)

	_log_label = RichTextLabel.new()
	_log_label.position = Vector2(620, 92)
	_log_label.size = Vector2(600, 540)
	_log_label.bbcode_enabled = true
	add_child(_log_label)


func _equity() -> float:
	return _cash + float(_shares) * _price


func _render() -> void:
	_info.text = "第 %d / %d 交易日 ｜ 现金 %.0f ｜ 持股 %d ｜ 总资产 %.0f" % [
		mini(_day, DAYS), DAYS, _cash, _shares, _equity()]
	_price_label.text = "股价 %.1f" % _price
	_log_label.text = "\n".join(PackedStringArray(_log.slice(maxi(_log.size() - 8, 0))))


func _on_action(kind: String) -> void:
	if _done:
		return
	match kind:
		"buy":
			var b := _cash * 0.25 / _price
			var n := int(b)
			if n > 0:
				_shares += n
				_cash -= float(n) * _price
				_log.append("[color=#7de0a0>买入 %d 股 @%.1f[/color]" % [n, _price])
		"buyall":
			var n2 := int(_cash / _price)
			if n2 > 0:
				_shares += n2
				_cash -= float(n2) * _price
				_log.append("[color=#7de0a0>全仓买入 %d 股 @%.1f[/color]" % [n2, _price])
		"sellhalf":
			var s := _shares / 2
			if s > 0:
				_shares -= s
				_cash += float(s) * _price
				_log.append("[color=#ffcc70>卖出一半 %d 股 @%.1f[/color]" % [s, _price])
		"sellall":
			if _shares > 0:
				_cash += float(_shares) * _price
				_log.append("[color=#ffcc70>清仓 %d 股 @%.1f[/color]" % [_shares, _price])
				_shares = 0
		"hold":
			_log.append("观望")
	_advance_day()


func _advance_day() -> void:
	if _day >= DAYS:
		_finish()
		return
	var pct: float = MOVES[(_day - 1) % MOVES.size()]
	_price = maxf(5.0, _price * (1.0 + pct / 100.0))
	_log.append("第 %d 日收 %.1f（%+.0f%%）" % [_day, _price, pct])
	_day += 1
	_render()


func _autoplay_loop() -> void:
	# 简单策略：第 1 日全仓，最后一日清仓
	while not _done:
		await get_tree().create_timer(0.15).timeout
		if _done:
			return
		if _day == 1 and _shares == 0:
			_on_action("buyall")
		elif _day == DAYS:
			_on_action("sellall")
			_finish()
		else:
			_advance_day()


func _finish() -> void:
	if _done:
		return
	_done = true
	var eq := _equity()
	var tier := "miss"
	if eq >= 150.0:
		tier = "perfect"
	elif eq >= 110.0:
		tier = "ok"
	print("[stock] equity=%.1f tier=%s" % [eq, tier])
	GameState.metric("stock_gain", (eq - 100.0) / 100.0)
	var fx: Dictionary = _inter.get(tier, {})
	GameState.apply(fx)
	GameState.pending_after = true
	SaveSystem.save_game()
	_log.append("[color=#ffe08a>期末总资产 %.0f · %s[/color]" % [eq, tier])
	_render()
	await get_tree().create_timer(0.6 if not _autoplay else 0.2).timeout
	get_tree().change_scene_to_file("res://scenes/story.tscn")