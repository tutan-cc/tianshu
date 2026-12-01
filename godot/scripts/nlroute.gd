extends Control
## 自然语言入口（nlroute）：网页版是"影子模式"（调外部 TypeSafe 端点，只记录不跳转）。
## Godot 版用本地关键词规则等价替代：识别意图 → 给出候选与置信度 → 玩家确认后才跳转。

const ROUTES := [
	{"id": "mahjong", "name": "麻将", "kw": ["麻将", "牌桌", "打牌", "碰", "杠"], "scene": "res://scenes/minigame_mahjong.tscn"},
	{"id": "breakfast", "name": "早餐店", "kw": ["早餐", "开店", "摊", "煮", "顾客"], "scene": "res://scenes/breakfast.tscn"},
	{"id": "clockout", "name": "打卡潜行", "kw": ["打卡", "潜行", "办公室", "上班", "摸鱼"], "scene": "res://scenes/clockout.tscn"},
	{"id": "slash", "name": "一刀两断", "kw": ["切", "水果", "刀", "划"], "scene": "res://scenes/slash.tscn"},
	{"id": "jade", "name": "赌石", "kw": ["赌石", "石头", "翡翠", "开窗"], "scene": "res://scenes/jade.tscn"},
	{"id": "cardfight", "name": "卡牌对决", "kw": ["卡牌", "对决", "出牌", "抽牌"], "scene": "res://scenes/cardfight.tscn"},
	{"id": "map", "name": "大地图", "kw": ["地图", "去哪", "街区", "逛"], "scene": "res://scenes/map2d.tscn"},
]

var _entry: LineEdit
var _out: RichTextLabel
var _confirm: Button
var _pending := ""
var _autoplay := false


func _ready() -> void:
	_autoplay = OS.get_environment("TIANSHU_AUTOPLAY") == "1"
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.06, 0.08)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.show_behind_parent = true
	add_child(bg)
	_build()
	if _autoplay:
		_auto()


func _build() -> void:
	var title := Label.new()
	title.text = "说一句话，帮你挑玩法"
	title.position = Vector2(36, 28)
	title.add_theme_font_size_override("font_size", 26)
	add_child(title)

	var hint := Label.new()
	hint.text = "例：想打两圈麻将 / 去开早餐店 / 办公室摸鱼 / 切点水果 / 看看赌石"
	hint.position = Vector2(36, 66)
	hint.modulate = Color(0.72, 0.78, 0.84)
	add_child(hint)

	_entry = LineEdit.new()
	_entry.position = Vector2(36, 104)
	_entry.size = Vector2(760, 40)
	_entry.placeholder_text = "输入你想做的事…"
	_entry.text_submitted.connect(func(_t): _route())
	add_child(_entry)

	var btn := Button.new()
	btn.text = "识别"
	btn.position = Vector2(812, 104)
	btn.size = Vector2(100, 40)
	btn.pressed.connect(_route)
	add_child(btn)

	_confirm = Button.new()
	_confirm.text = "确认前往"
	_confirm.position = Vector2(36, 160)
	_confirm.visible = false
	_confirm.pressed.connect(_go)
	add_child(_confirm)

	_out = RichTextLabel.new()
	_out.position = Vector2(36, 220)
	_out.size = Vector2(1180, 420)
	_out.bbcode_enabled = true
	add_child(_out)


func _route() -> void:
	var text := _entry.text.strip_edges()
	if text == "":
		_out.text = "先说一句想做什么。"
		return
	var scored: Array = []
	for r in ROUTES:
		var hit := 0
		var hits: Array = []
		for kw in r["kw"]:
			if text.find(str(kw)) >= 0:
				hit += 1
				hits.append(str(kw))
		if hit > 0:
			scored.append({"r": r, "hit": hit, "kw": hits})
	scored.sort_custom(func(a, b): return int(a["hit"]) > int(b["hit"]))
	if scored.is_empty():
		_out.text = "没听懂：「%s」\n可以试试：麻将 / 早餐店 / 打卡潜行 / 切割 / 赌石 / 卡牌 / 地图。" % text
		_confirm.visible = false
		_pending = ""
		return
	var top: Dictionary = scored[0]
	var conf: float = minf(0.55 + float(top["hit"]) * 0.15, 0.95)
	var txt := "[b]「%s」[/b] → [color=#7de0a0]%s[/color]（置信度 %.0f%%，命中：%s）\n" % [
		text, str(top["r"]["name"]), conf * 100.0, ", ".join(top["kw"])]
	if scored.size() > 1:
		txt += "其它候选：" + ", ".join(scored.slice(1, 4).map(func(x): return str(x["r"]["name"]))) + "\n"
	if conf < 0.7:
		txt += "置信度偏低，建议确认后再前往。\n"
	txt += "\n（网页版此功能只记录不跳转；Godot 版按你的确认才跳）"
	_out.text = txt
	_pending = str(top["r"]["scene"])
	_confirm.visible = true
	_confirm.text = "前往：%s" % str(top["r"]["name"])


func _go() -> void:
	if _pending == "":
		return
	get_tree().change_scene_to_file(_pending)


func _auto() -> void:
	await get_tree().create_timer(0.1).timeout
	_entry.text = "想打两圈麻将"
	_route()
	print("[nlroute] pending=%s" % _pending)
	await get_tree().create_timer(0.3).timeout
	print("[nlroute] RESULT = ", "PASS" if _pending.contains("mahjong") else "FAIL")
	get_tree().quit(0 if _pending.contains("mahjong") else 1)