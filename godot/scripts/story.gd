extends Control
## 剧情放映 P1：镜头（视频可缺省）→ 交互 → 收尾镜头 → 下一节点 / 结局
## 交互类型：choice 已实现；quiz/qte/circuit/dodge/fight/fight2/cook/memory/stock/mahjong/talk
## 暂以「三档结果」占位（P3–P5 逐项替换为真实玩法），保证主线可完整走通。

enum Phase { SHOTS, INTER, AFTER, END }

const VIDEO_DIR := "res://assets/video"

var _node: Dictionary = {}
var _shots: Array = []
var _after: Array = []
var _phase: int = Phase.SHOTS
var _idx := 0

var _video: VideoStreamPlayer
var _bg: ColorRect
var _bg_img: TextureRect
var _name_label: Label
var _meta_label: Label
var _text_label: Label
var _who_label: Label
var _hint: Label
var _panel: Control
var _hud: HBoxContainer
var _warned_video := false
var _autoplay := false
var _auto_wait := 0.0
var _auto_steps := 0
var _visited: Array = []


func _ready() -> void:
	_autoplay = OS.get_environment("TIANSHU_AUTOPLAY") == "1" or OS.get_cmdline_user_args().has("--autoplay") or OS.get_cmdline_args().has("--autoplay")
	if _autoplay:
		print("[args] autoplay on (env=", OS.get_environment("TIANSHU_AUTOPLAY"), ")")
	var force_node := OS.get_environment("TIANSHU_NODE")
	if force_node != "":
		GameState.node_id = force_node
		GameState.shot_index = 0
	_node = GameData.node(GameState.node_id)
	if _node.is_empty():
		push_error("Story: 找不到节点 " + GameState.node_id)
		get_tree().change_scene_to_file("res://scenes/main.tscn")
		return
	_shots = _node.get("shots", [])
	_after = _node.get("after", [])
	_idx = clampi(GameState.shot_index, 0, maxi(0, _shots.size() - 1))
	_sync_time_from_node()
	_build_ui()
	_apply_bg_image()
	if OS.get_environment("TIANSHU_INTER") == "1":
		_show_inter()
	if OS.get_environment("TIANSHU_SHOT") != "":
		_shot_and_quit()
	GameState.changed.connect(_update_hud)
	_update_hud()
	if GameState.pending_after:
		GameState.pending_after = false
		_enter_after()
		return
	_show_shot()
	if _autoplay:
		_visited.append(GameState.node_id)
		print("[autoplay] node=", GameState.node_id, " name=", _node.get("name", ""))


func _sync_time_from_node() -> void:
	if _node.has("day"):
		GameState.day = int(_node["day"])
	if _node.has("per"):
		GameState.per = int(_node["per"])


func _build_ui() -> void:
	_bg_img = TextureRect.new()
	_bg_img.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg_img)

	_bg = ColorRect.new()
	_bg.color = Color(0.04, 0.05, 0.07, 0.62)
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_bg)

	_video = VideoStreamPlayer.new()
	_video.set_anchors_preset(Control.PRESET_FULL_RECT)
	_video.expand = true
	_video.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_video)

	# 顶部 HUD
	var hud_bg := ColorRect.new()
	hud_bg.color = Color(0.02, 0.03, 0.05, 0.72)
	hud_bg.set_anchors_preset(Control.PRESET_TOP_WIDE)
	hud_bg.offset_bottom = 44
	add_child(hud_bg)

	_hud = HBoxContainer.new()
	_hud.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_hud.offset_left = 28
	_hud.offset_top = 9
	_hud.offset_right = -28
	_hud.add_theme_constant_override("separation", 28)
	add_child(_hud)

	_name_label = Label.new()
	_name_label.position = Vector2(36, 60)
	_name_label.add_theme_font_size_override("font_size", 26)
	add_child(_name_label)

	_meta_label = Label.new()
	_meta_label.position = Vector2(36, 94)
	_meta_label.modulate = Color(0.7, 0.78, 0.8)
	add_child(_meta_label)

	_who_label = Label.new()
	_who_label.position = Vector2(36, 130)
	_who_label.add_theme_font_size_override("font_size", 20)
	_who_label.modulate = Color(0.95, 0.85, 0.6)
	add_child(_who_label)

	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_panel.offset_left = 36
	_panel.offset_right = -36
	_panel.offset_top = -190
	_panel.offset_bottom = -28
	add_child(_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	_panel.add_child(margin)

	_text_label = Label.new()
	_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_label.add_theme_font_size_override("font_size", 22)
	margin.add_child(_text_label)

	_hint = Label.new()
	_hint.text = "点击 / 空格 继续"
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_hint.offset_left = -230
	_hint.offset_top = -22
	_hint.offset_right = -18
	_hint.modulate = Color(1, 0.9, 0.6)
	add_child(_hint)

	var choices := VBoxContainer.new()
	choices.name = "Choices"
	choices.set_anchors_preset(Control.PRESET_CENTER)
	choices.add_theme_constant_override("separation", 12)
	choices.visible = false
	add_child(choices)


func _stat_text(key: String) -> String:
	var stats: Dictionary = GameData.stats
	if not stats.has(key):
		return ""
	var s: Array = stats[key]
	var field: String = "intel" if key == "int" else key
	return "%s %d" % [str(s[0]), int(GameState.get(field))]


func _update_hud() -> void:
	if _hud == null:
		return
	for c in _hud.get_children():
		c.queue_free()
	var per_name := ""
	if GameState.per >= 0 and GameState.per < GameData.per.size():
		per_name = str(GameData.per[GameState.per])
	var parts := [
		"Day %d · %s" % [GameState.day, per_name],
		_stat_text("cash"), _stat_text("cha"), _stat_text("phy"), _stat_text("int"),
		"羁绊 %d" % GameState.bonds.size(),
		"道具 %d" % GameState.items.size(),
	]
	for t in parts:
		if t == "":
			continue
		var l := Label.new()
		l.text = t
		l.add_theme_font_size_override("font_size", 18)
		_hud.add_child(l)


func _per_name(p: int) -> String:
	if p >= 0 and p < GameData.per.size():
		return str(GameData.per[p])
	return ""


func _bg_color_for(mood: String) -> Color:
	match mood:
		"night": return Color(0.03, 0.05, 0.09)
		"dark": return Color(0.02, 0.03, 0.05)
		"tense": return Color(0.12, 0.06, 0.06)
		_: return Color(0.07, 0.09, 0.11)


## "video/xxx.mp4#t=28" -> res://assets/video/xxx.ogv
func _play_video(src: String) -> bool:
	if src == "":
		return false
	var seek := 0.0
	var parts := src.split("#")
	var path := parts[0]
	if parts.size() > 1 and parts[1].begins_with("t="):
		seek = float(parts[1].substr(2))
	path = path.replace("video/", "").replace(".mp4", ".ogv")
	var res := VIDEO_DIR + "/" + path
	if not ResourceLoader.exists(res):
		if not _warned_video:
			push_warning("Story: 缺少转码视频 " + res)
			_warned_video = true
		return false
	var stream := load(res) as VideoStream
	if stream == null:
		return false
	_video.stream = stream
	_video.visible = true
	_video.play()
	if seek > 0.0:
		_video.stream_position = seek
	return true


func _render_shot(shot: Dictionary, prefix := "") -> void:
	_text_label.text = str(shot.get("t", ""))
	_who_label.text = str(shot.get("who", ""))
	_meta_label.text = "Day %d · %s" % [GameState.day, _per_name(GameState.per)]
	if not _play_video(str(shot.get("v", ""))):
		_video.visible = false
		_bg.color = _bg_color_for(str(_node.get("mood", "")))
	_apply_bg_image()
	if prefix != "":
		_name_label.text = prefix
	else:
		_name_label.text = str(_node.get("name", ""))


func _show_shot() -> void:
	if OS.get_environment("TIANSHU_INTER") == "1":
		_show_inter()
		return
	_phase = Phase.SHOTS
	_hint.visible = true
	_clear_choices()
	if _shots.is_empty():
		_show_inter()
		return
	_render_shot(_shots[_idx])


func _unhandled_input(event: InputEvent) -> void:
	if _phase == Phase.INTER or _phase == Phase.END:
		return
	var advance := false
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		advance = true
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE or event.keycode == KEY_ENTER:
			advance = true
	if advance:
		_advance()


func _advance() -> void:
	match _phase:
		Phase.SHOTS:
			if _idx + 1 < _shots.size():
				_idx += 1
				GameState.shot_index = _idx
				_render_shot(_shots[_idx])
			else:
				_show_inter()
		Phase.AFTER:
			if _idx + 1 < _after.size():
				_idx += 1
				_render_shot(_after[_idx], "收尾")
			else:
				_finish_node()


func _clear_choices() -> void:
	var choices := get_node_or_null("Choices")
	if choices:
		for c in choices.get_children():
			c.queue_free()
		choices.visible = false


func _choices_box() -> VBoxContainer:
	return get_node_or_null("Choices")


func _show_inter() -> void:
	_apply_bg_image()
	_phase = Phase.INTER
	_hint.visible = false
	_video.stop()
	_video.visible = false
	var inter: Dictionary = _node.get("inter", {})
	var t := str(inter.get("type", "choice"))
	if t == "choice":
		_show_choice(inter)
	elif t == "mahjong":
		get_tree().change_scene_to_file("res://scenes/minigame_mahjong.tscn")
	elif t == "quiz":
		get_tree().change_scene_to_file("res://scenes/minigame_quiz.tscn")
	elif t == "talk":
		get_tree().change_scene_to_file("res://scenes/minigame_talk.tscn")
	elif t == "qte" or t == "dodge":
		get_tree().change_scene_to_file("res://scenes/minigame_qte.tscn")
	elif t == "stock":
		get_tree().change_scene_to_file("res://scenes/minigame_stock.tscn")
	elif t == "memory":
		get_tree().change_scene_to_file("res://scenes/minigame_memory.tscn")
	elif t == "circuit":
		get_tree().change_scene_to_file("res://scenes/minigame_circuit.tscn")
	elif t == "fight" or t == "fight2":
		get_tree().change_scene_to_file("res://scenes/minigame_fight.tscn")
	elif t == "cook":
		get_tree().change_scene_to_file("res://scenes/minigame_cook.tscn")
	else:
		_show_placeholder(inter, t)


func _show_choice(inter: Dictionary) -> void:
	_name_label.text = str(inter.get("q", _node.get("name", "")))
	_text_label.text = str(inter.get("sub", ""))
	var box := _choices_box()
	box.visible = true
	for opt in inter.get("opts", []):
		var o: Dictionary = opt
		var b := Button.new()
		var label := str(o.get("t", ""))
		var fx := str(o.get("fx", ""))
		if fx != "":
			label += "\n" + fx
		b.text = label
		b.custom_minimum_size = Vector2(760, 0)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var need := str(o.get("needFlag", ""))
		if need != "" and not GameState.flags.has(need):
			b.disabled = true
			b.tooltip_text = "缺少线索：" + need
			b.text += "\n（缺少线索：%s）" % need
		else:
			b.pressed.connect(_on_choice.bind(o))
		box.add_child(b)
	box.reset_size()
	box.position = (get_viewport_rect().size - box.size) * 0.5


func _on_choice(o: Dictionary) -> void:
	var r: Dictionary = o.get("r", {})
	GameState.apply(r)
	_enter_after()


## 未迁移的玩法：给出三档结果，保证主线可走通（P3–P5 会逐个替换成真实玩法）
func _show_placeholder(inter: Dictionary, t: String) -> void:
	_name_label.text = str(inter.get("title", _node.get("name", "")))
	_text_label.text = "玩法「%s」正在迁移中（P3–P5）。当前可先选择结果继续剧情：" % t
	var box := _choices_box()
	box.visible = true
	var tiers := []
	if inter.has("perfect") or inter.has("ok") or inter.has("miss"):
		tiers = [["完美", "perfect"], ["一般", "ok"], ["失败", "miss"]]
	elif inter.has("win") or inter.has("part") or inter.has("lose"):
		tiers = [["胜利", "win"], ["部分达成", "part"], ["失败", "lose"]]
	else:
		tiers = [["继续", ""]]
	for pair in tiers:
		var b := Button.new()
		b.text = str(pair[0])
		b.custom_minimum_size = Vector2(420, 0)
		b.pressed.connect(_on_placeholder.bind(pair[1], inter))
		box.add_child(b)
	box.reset_size()
	box.position = (get_viewport_rect().size - box.size) * 0.5


func _on_placeholder(key: String, inter: Dictionary) -> void:
	if key != "" and inter.has(key) and inter[key] is Dictionary:
		GameState.apply(inter[key])
	_enter_after()


func _enter_after() -> void:
	_clear_choices()
	if _after.is_empty():
		_finish_node()
		return
	_phase = Phase.AFTER
	_hint.visible = true
	_idx = 0
	GameState.shot_index = 0
	_render_shot(_after[0], "收尾")


func _finish_node() -> void:
	var _n: Dictionary = GameData.node(GameState.node_id)
	if bool(_n.get("end", false)) and not GameState.endings.has(GameState.node_id):
		GameState.endings.append(GameState.node_id)
	GameState.mark_done(GameState.node_id)
	GameState.add_xp(15)
	if Sfx:
		Sfx.next()
	if bool(_node.get("end", false)):
		_show_ending()
		return
	var nxt: Array = _node.get("next", [])
	if nxt.is_empty():
		_show_ending()
		return
	# 网页版是"枢纽"结构：节点结束后回地图，由玩家选择下一个可去地点
	SaveSystem.save_game()
	GameState.node_id = ""
	GameState.shot_index = 0
	_goto_map_with_loading()


func _show_ending() -> void:
	_phase = Phase.END
	_hint.visible = false
	_video.stop()
	_video.visible = false
	_name_label.text = "—— 本次体验结束 ——"
	var teaser := str(_node.get("endTeaser", ""))
	teaser = teaser.replace("<br>", "\n").replace("<b>", "").replace("</b>", "")
	_text_label.text = teaser if teaser != "" else "感谢游玩。"
	SaveSystem.save_game()
	var box := _choices_box()
	box.visible = true
	var rest := GameData.available_ids(GameState.done)
	if rest.size() > 0:
		var b2 := Button.new()
		b2.text = "继续探索（还有 %d 个地点）" % rest.size()
		b2.custom_minimum_size = Vector2(420, 0)
		b2.pressed.connect(func(): get_tree().change_scene_to_file(GameState.map_scene()))
		box.add_child(b2)
	var b := Button.new()
	b.text = "返回主菜单"
	b.custom_minimum_size = Vector2(360, 0)
	b.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main.tscn"))
	box.add_child(b)
	box.reset_size()
	box.position = (get_viewport_rect().size - box.size) * 0.5

# ─── 自动通关（--autoplay，无头端到端验证）───
func _process(delta: float) -> void:
	if not _autoplay:
		return
	_auto_wait += delta
	if _auto_wait < 0.02:
		return
	_auto_wait = 0.0
	_auto_step()


func _auto_step() -> void:
	_auto_steps += 1
	if _auto_steps > 400:
		printerr("[autoplay] 步数超限，疑似卡死于 ", GameState.node_id)
		get_tree().quit(1)
		return
	match _phase:
		Phase.SHOTS, Phase.AFTER:
			_advance()
		Phase.INTER:
			var box := _choices_box()
			var picked := false
			var pick := OS.get_environment("TIANSHU_AUTOPLAY_PICK")
			if box:
				var usable: Array = []
				for c in box.get_children():
					if c is Button and not c.disabled:
						usable.append(c)
				if usable.size() > 0:
					var target: Button = usable[0]
					if pick == "last":
						target = usable[usable.size() - 1]
					elif pick.begins_with("idx:"):
						target = usable[clampi(int(pick.substr(4)), 0, usable.size() - 1)]
					target.emit_signal("pressed")
					picked = true
			if not picked:
				_on_placeholder("", _node.get("inter", {}))
		Phase.END:
			var rest := GameData.available_ids(GameState.done)
			if rest.size() > 0:
				print("[autoplay] 章节结束，继续探索，剩余 ", rest.size())
				get_tree().change_scene_to_file(GameState.map_scene())
				return
			print("[autoplay] 结局节点=", GameState.node_id)
			print("[autoplay] 已完成节点数=", GameState.done.size(), " 本场景记录=", _visited.size())
			print("[autoplay] 最终数值: cash=%d cha=%d phy=%d int=%d 道具=%d 线索=%d" % [
				GameState.cash, GameState.cha, GameState.phy, GameState.intel,
				GameState.items.size(), GameState.flags.size()])
			print("[autoplay] RESULT = PASS")
			get_tree().quit(0)


func _shot_and_quit() -> void:
	await get_tree().create_timer(3.0).timeout
	var img := get_viewport().get_texture().get_image()
	var path := OS.get_environment("TIANSHU_SHOT")
	var err := img.save_png(path)
	print("[shot] ", path, " err=", err, " size=", img.get_width(), "x", img.get_height())
	get_tree().quit()


func _apply_bg_image() -> void:
	var loc := str(_node.get("loc", ""))
	var path := "res://art/maps/district_2k.png"
	match loc:
		"office", "library":
			path = "res://art/clockout/office-open.png"
		"bar", "ktv":
			path = "res://art/bg/minigames/card_bg.png"
		"boxing":
			path = "res://art/bg/endings/end_brawl2.png"
		"alley":
			path = "res://art/bg/endings/end_brawl.png"
		"rent":
			path = "res://art/bg/kitchen2.png"
		"capital":
			path = "res://art/bg/minigames/stock_bg.png"
	if not ResourceLoader.exists(path):
		return
	_bg_img.texture = load(path) as Texture2D
	var mood := str(_node.get("mood", ""))
	match mood:
		"night":
			_bg_img.modulate = Color(0.45, 0.50, 0.62)
		"dark":
			_bg_img.modulate = Color(0.28, 0.30, 0.36)
		"tense":
			_bg_img.modulate = Color(0.78, 0.72, 0.70)
		_:
			_bg_img.modulate = Color(0.85, 0.85, 0.88)


func _goto_map_with_loading() -> void:
	_hint.visible = false
	_clear_choices()
	_text_label.text = "载入街区…"
	_name_label.text = ""
	if _video:
		_video.stop()
		_video.visible = false
	call_deferred("_do_goto_map")


func _do_goto_map() -> void:
	GameState.node_id = ""
	GameState.shot_index = 0
	get_tree().change_scene_to_file(GameState.map_scene())
