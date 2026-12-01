extends Control
## 卡牌对决（cardfight）：回合制比牌
## 每回合从 3 张手牌中选 1 张，与对手暗牌结算：伤害 / 护盾 / 蓄力 / 诅咒

const MAXHP := 30
const ROUNDS_MAX := 8

var _php := MAXHP
var _ehp := MAXHP
var _round := 1
var _shield := 0
var _charge := false
var _curse := 0
var _hand: Array = []
var _running := true
var _done := false
var _autoplay := false
var _seed := 99
var _lines: Array = []

var _hp_label: Label
var _log: RichTextLabel
var _box: VBoxContainer


func _ready() -> void:
	_autoplay = OS.get_environment("TIANSHU_AUTOPLAY") == "1"
	var bg := TextureRect.new()
	bg.texture = load("res://art/bg/minigames/card_bg.png")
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
	_deal()


func _rnd() -> float:
	_seed = (_seed * 1103515245 + 12345) & 0x7fffffff
	return float(_seed % 10000) / 10000.0


func _build() -> void:
	var title := Label.new()
	title.text = "卡牌对决 · 一局定输赢"
	title.position = Vector2(36, 24)
	title.add_theme_font_size_override("font_size", 26)
	add_child(title)

	_hp_label = Label.new()
	_hp_label.position = Vector2(36, 64)
	_hp_label.add_theme_font_size_override("font_size", 18)
	add_child(_hp_label)

	_box = VBoxContainer.new()
	_box.position = Vector2(36, 120)
	_box.add_theme_constant_override("separation", 12)
	add_child(_box)

	_log = RichTextLabel.new()
	_log.position = Vector2(700, 120)
	_log.size = Vector2(520, 460)
	_log.bbcode_enabled = true
	add_child(_log)

	var back := Button.new()
	back.text = "认输返回"
	back.position = Vector2(36, 660)
	back.pressed.connect(func(): _finish(false, "认输"))
	add_child(back)


func _card_pool() -> Array:
	return [
		{"n": "直拳", "atk": 6, "kind": "atk", "d": "造成 6 点伤害"},
		{"n": "格挡", "atk": 0, "kind": "shield", "d": "获得 6 点护盾"},
		{"n": "蓄力", "atk": 0, "kind": "charge", "d": "下次伤害翻倍"},
		{"n": "肘击", "atk": 9, "kind": "atk", "d": "造成 9 点伤害"},
		{"n": "暗算", "atk": 4, "kind": "curse", "d": "4 点伤害并使对手减伤 2"},
	]


func _deal() -> void:
	_hand.clear()
	var pool := _card_pool()
	for i in range(3):
		_hand.append(pool[int(_rnd() * float(pool.size())) % pool.size()])
	_render()


func _render() -> void:
	_hp_label.text = "第 %d / %d 回合 ｜ 你 %d HP（护盾 %d）｜ 对手 %d HP" % [
		_round, ROUNDS_MAX, _php, _shield, _ehp]
	for c in _box.get_children():
		c.queue_free()
	var i := 0
	for card in _hand:
		var c: Dictionary = card
		var b := Button.new()
		b.text = "%s — %s" % [str(c["n"]), str(c["d"])]
		b.custom_minimum_size = Vector2(620, 46)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(_play.bind(i))
		_box.add_child(b)
		i += 1
	_log.text = "\n".join(PackedStringArray(_lines.slice(maxi(_lines.size() - 10, 0))))
	if _autoplay:
		call_deferred("_auto_play")


func _play(idx: int) -> void:
	if not _running or idx < 0 or idx >= _hand.size():
		return
	var card: Dictionary = _hand[idx]
	var pool := _card_pool()
	var foe: Dictionary = pool[int(_rnd() * 1000) % pool.size()]
	# 我方效果
	match str(card["kind"]):
		"atk":
			var dmg := int(card["atk"])
			if _charge:
				dmg *= 2
				_charge = false
			_ehp -= dmg
			_lines.append("你出【%s】→ %d 伤害" % [card["n"], dmg])
		"shield":
			_shield += 6
			_lines.append("你出【格挡】→ 护盾 +6")
		"charge":
			_charge = true
			_lines.append("你出【蓄力】→ 下次伤害翻倍")
		"curse":
			_ehp -= int(card["atk"])
			_curse += 2
			_lines.append("你出【暗算】→ %d 伤害，对手减伤" % int(card["atk"]))
	# 对手效果
	var fdmg := 0
	match str(foe["kind"]):
		"atk": fdmg = int(foe["atk"])
		"curse": fdmg = int(foe["atk"])
		"shield": _lines.append("对手出【格挡】")
		"charge": _lines.append("对手【蓄力】")
	if fdmg > 0:
		fdmg = maxi(fdmg - _curse, 0)
		var absorbed := mini(_shield, fdmg)
		_shield -= absorbed
		fdmg -= absorbed
		_php -= fdmg
		_lines.append("对手出【%s】→ 你受到 %d 伤害" % [foe["n"], fdmg])
	_round += 1
	if _check_end():
		return
	if _round > ROUNDS_MAX:
		_finish(_ehp < _php, "回合耗尽比血量")
		return
	_deal()


func _check_end() -> bool:
	if _ehp <= 0:
		_finish(true, "打空对手血量")
		return true
	if _php <= 0:
		_finish(false, "你被打倒")
		return true
	return false


func _auto_play() -> void:
	await get_tree().create_timer(0.05).timeout
	if not _running:
		return
	# 简单策略：血量低优先生存，否则攻势
	var pick := 0
	for i in range(_hand.size()):
		var k := str(_hand[i]["kind"])
		if _php <= 10 and k == "shield":
			pick = i
			break
		if _ehp <= 9 and k == "atk":
			pick = i
			break
	_play(pick)


func _finish(win: bool, why: String) -> void:
	if _done:
		return
	_done = true
	_running = false
	var tier := "miss"
	if win:
		tier = "perfect" if _php >= 12 else "ok"
	print("[cardfight] win=%s php=%d ehp=%d round=%d tier=%s why=%s" % [win, _php, _ehp, _round, tier, why])
	match tier:
		"perfect": GameState.apply({"int": 8, "cha": 4})
		"ok": GameState.apply({"int": 4, "cha": 2})
		_: GameState.apply({"int": 1})
	SaveSystem.save_game()
	_lines.append("[color=#ffe08a]%s（%s）[/color]" % ["赢了" if win else "输了", why])
	_render()
	await get_tree().create_timer(1.0 if not _autoplay else 0.2).timeout
	get_tree().change_scene_to_file("res://scenes/map2d.tscn")