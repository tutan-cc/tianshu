extends Control
## 打斗：回合制，攻 / 守 / 蓄架势 / 重击
## fight  ：敌方 hp 74，节奏快
## fight2 ：敌方 hp 260，伤害与架势收益更高（"2.0"）

var _inter: Dictionary = {}
var _kind := "fight"
var _enemy_max := 74
var _enemy_hp := 74.0
var _hp := 100.0
var _stance := 0.0
var _guard := false
var _round := 1
var _done := false
var _autoplay := false
var _seed := 12345

var _me_sprite: TextureRect
var _foe_sprite: TextureRect
var _hp_bar: ProgressBar
var _enemy_bar: ProgressBar
var _stance_bar: ProgressBar
var _info: Label
var _log: RichTextLabel
var _lines: Array = []


func _ready() -> void:
	_autoplay = OS.get_environment("TIANSHU_AUTOPLAY") == "1"
	var node: Dictionary = GameData.node(GameState.node_id)
	_inter = node.get("inter", {})
	_kind = str(_inter.get("type", "fight"))
	_enemy_max = int(_inter.get("hp", 74))
	if _kind == "fight2" and _enemy_max < 100:
		_enemy_max = 260
	_enemy_hp = float(_enemy_max)
	_hp += GameState.take_buff("hp")
	print("[buff] fight 起始 HP %.0f" % _hp)
	_build()
	_render()
	if OS.get_environment("TIANSHU_SHOT") != "":
		_shot_and_quit()
	if _autoplay:
		_autoplay_loop()


func _tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


func _pose(kind: String) -> void:
	# kind: attack / hurt / ko
	if kind == "attack":
		_me_sprite.texture = _tex("res://art/fight2/puncher_strike.png")
		_foe_sprite.texture = _tex("res://art/fight2/brawler_hit.png")
	elif kind == "hurt":
		_me_sprite.texture = _tex("res://art/fight2/puncher_hit.png")
		_foe_sprite.texture = _tex("res://art/fight2/brawler_strike.png")
	elif kind == "ko":
		_foe_sprite.texture = _tex("res://art/fight2/brawler_ko.png")
	await get_tree().create_timer(0.28).timeout
	if _foe_sprite.texture == _tex("res://art/fight2/brawler_ko.png"):
		return
	_me_sprite.texture = _tex("res://art/fight2/puncher_idle.png")
	_foe_sprite.texture = _tex("res://art/fight2/brawler_idle.png")


func _rnd() -> float:
	_seed = (_seed * 1103515245 + 12345) & 0x7fffffff
	return float(_seed % 1000) / 1000.0


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.05, 0.05)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var title := Label.new()
	title.text = str(_inter.get("title", "一打二"))
	title.position = Vector2(48, 30)
	title.add_theme_font_size_override("font_size", 28)
	add_child(title)

	_enemy_bar = ProgressBar.new()
	_enemy_bar.position = Vector2(48, 96)
	_enemy_bar.size = Vector2(640, 26)
	_enemy_bar.max_value = float(_enemy_max)
	add_child(_enemy_bar)

	_hp_bar = ProgressBar.new()
	_hp_bar.position = Vector2(48, 140)
	_hp_bar.size = Vector2(640, 22)
	_hp_bar.max_value = 100.0
	add_child(_hp_bar)

	_stance_bar = ProgressBar.new()
	_stance_bar.position = Vector2(48, 176)
	_stance_bar.size = Vector2(640, 16)
	_stance_bar.max_value = 100.0
	add_child(_stance_bar)

	_me_sprite = TextureRect.new()
	_me_sprite.texture = _tex("res://art/fight2/puncher_idle.png")
	_me_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_me_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_me_sprite.size = Vector2(240, 240)
	_me_sprite.position = Vector2(20, 470)
	add_child(_me_sprite)
	_foe_sprite = TextureRect.new()
	_foe_sprite.texture = _tex("res://art/fight2/brawler_idle.png")
	_foe_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_foe_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_foe_sprite.size = Vector2(240, 240)
	_foe_sprite.position = Vector2(1020, 470)
	_foe_sprite.flip_h = true
	add_child(_foe_sprite)

	_info = Label.new()
	_info.position = Vector2(48, 204)
	_info.add_theme_font_size_override("font_size", 19)
	add_child(_info)

	var box := VBoxContainer.new()
	box.position = Vector2(48, 280)
	box.add_theme_constant_override("separation", 10)
	add_child(box)
	for pair in [["出拳（伤害 9-13，架势 +10）", "punch"], ["格挡（下次伤害 -60%，架势 +25）", "guard"],
			["重击（需架势 40：伤害 26-34）", "heavy"]]:
		var b := Button.new()
		b.text = str(pair[0])
		b.custom_minimum_size = Vector2(560, 44)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(_act.bind(str(pair[1])))
		box.add_child(b)

	_log = RichTextLabel.new()
	_log.position = Vector2(660, 96)
	_log.size = Vector2(560, 520)
	_log.bbcode_enabled = true
	add_child(_log)


func _render() -> void:
	_enemy_bar.value = maxf(_enemy_hp, 0.0)
	_hp_bar.value = maxf(_hp, 0.0)
	_stance_bar.value = clampf(_stance, 0.0, 100.0)
	_info.text = "第 %d 回合 · 你 %d HP · 架势 %d%s" % [
		_round, int(maxf(_hp, 0.0)), int(_stance), "（格挡中）" if _guard else ""]
	_log.text = "\n".join(PackedStringArray(_lines.slice(maxi(_lines.size() - 9, 0))))


func _act(kind: String) -> void:
	if _done:
		return
	var mult := 2.2 if _kind == "fight2" else 1.0
	match kind:
		"punch":
			_pose("attack")
			var dmg := (12.0 + _rnd() * 6.0) * mult
			_enemy_hp -= dmg
			_stance = minf(_stance + 10.0, 100.0)
			_lines.append("你：出拳 %.0f 伤害" % dmg)
		"guard":
			_guard = true
			_stance = minf(_stance + 25.0, 100.0)
			_lines.append("你：格挡，架势 +25")
		"heavy":
			if _stance < 40.0:
				return
			var dmg2 := (34.0 + _rnd() * 10.0) * mult
			_enemy_hp -= dmg2
			_stance -= 40.0
			_lines.append("你：重击 %.0f 伤害" % dmg2)
	_check_end()
	if _done:
		return
	_enemy_turn()


func _enemy_turn() -> void:
	var heavy := (_round % 3) == 0
	var base := (14.0 if heavy else 6.0) + _rnd() * 4.0
	if _guard:
		base *= 0.3
		_guard = false
	_pose("hurt")
	_hp -= base
	_lines.append("[color=#ff8a8a>对手：%s %.0f 伤害[/color]" % ["重拳" if heavy else "挥拳", base])
	_round += 1
	_check_end()
	if not _done:
		_render()


func _check_end() -> void:
	if _enemy_hp <= 0.0:
		_pose("ko")
		_finish("perfect")
		return
	if _hp <= 0.0:
		var ratio := _enemy_hp / float(_enemy_max)
		_finish("ok" if ratio <= 0.5 else "miss")


func _finish(tier: String) -> void:
	if _done:
		return
	_done = true
	if tier == "perfect":
		GameState.metric("fight_win", true)
	print("[fight] kind=%s enemy=%.0f/%.0f hp=%.0f round=%d tier=%s" % [
		_kind, maxf(_enemy_hp, 0.0), float(_enemy_max), maxf(_hp, 0.0), _round, tier])
	GameState.apply(_inter.get(tier, {}))
	GameState.pending_after = true
	SaveSystem.save_game()
	_lines.append("[color=#ffe08a>%s[/color]" % ("打赢了" if tier == "perfect" else ("两败俱伤" if tier == "ok" else "被打倒了")))
	_render()
	await get_tree().create_timer(0.8 if not _autoplay else 0.2).timeout
	get_tree().change_scene_to_file("res://scenes/story.tscn")


func _autoplay_loop() -> void:
	while not _done:
		await get_tree().create_timer(0.05).timeout
		if _done:
			return
		if _hp < 30.0 and not _guard:
			_act("guard")
		elif _stance >= 40.0:
			_act("heavy")
		else:
			_act("punch")

func _shot_and_quit() -> void:
	await get_tree().create_timer(1.0).timeout
	var img := get_viewport().get_texture().get_image()
	var path := OS.get_environment("TIANSHU_SHOT")
	var err := img.save_png(path)
	print("[shot] ", path, " err=", err)
	get_tree().quit()
