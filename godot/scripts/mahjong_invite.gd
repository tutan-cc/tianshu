extends Control
## 麻将邀请局：bond ≥ 20 的角色可邀；赢一局 → 得到该角色的牌桌情报（线索）
## 对应网页版 mahjong.js 的 INVITE_DEF / intel 机制

const FACE_MAP := {
	"hong": "fang", "man": "office", "guo": "stud", "lin": "office",
	"su": "stud", "wen": "stud", "lei": "uncle", "lu": "lu",
}

var _invites: Array = []
var _box: VBoxContainer
var _info: Label
var _autoplay := false
var _quit_after := false


func _ready() -> void:
	_autoplay = OS.get_environment("TIANSHU_AUTOPLAY") == "1"
	_quit_after = OS.get_environment("TIANSHU_INV_QUIT") == "1"
	var f := FileAccess.open("res://data/invites.json", FileAccess.READ)
	if f != null:
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		f.close()
		if typeof(parsed) == TYPE_DICTIONARY:
			_invites = (parsed as Dictionary).get("invites", [])
	_build()
	_render()
	if OS.get_environment("TIANSHU_SHOT") != "":
		_shot_and_quit()
	if _autoplay:
		call_deferred("_auto_next")


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.07, 0.07)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.show_behind_parent = true
	add_child(bg)

	var title := Label.new()
	title.text = "牌桌邀约 · 情报局"
	title.position = Vector2(36, 24)
	title.add_theme_font_size_override("font_size", 26)
	add_child(title)

	_info = Label.new()
	_info.position = Vector2(36, 64)
	_info.add_theme_font_size_override("font_size", 16)
	add_child(_info)

	_box = VBoxContainer.new()
	_box.position = Vector2(36, 110)
	_box.add_theme_constant_override("separation", 10)
	add_child(_box)

	var back := Button.new()
	back.text = "返回地图"
	back.position = Vector2(36, 660)
	back.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/map2d.tscn"))
	add_child(back)


func _eligible() -> Array:
	var out: Array = []
	for inv in _invites:
		var d: Dictionary = inv
		if int(GameState.bonds.get(str(d["bond"]), 0)) >= int(d["min"]):
			out.append(d)
	return out


func _render() -> void:
	_info.text = "已获情报 %d 条 ｜ 可邀约 %d / %d 位 ｜ 赢一局得该角色线索" % [
		GameState.flags.size(), _eligible().size(), _invites.size()]
	for c in _box.get_children():
		c.queue_free()
	for inv in _invites:
		var d: Dictionary = inv
		var bond_val := int(GameState.bonds.get(str(d["bond"]), 0))
		var minv := int(d["min"])
		var raw_i: Variant = d.get("intel", null)
		var intel: String = str(raw_i) if typeof(raw_i) == TYPE_STRING else ""
		var got := intel != "" and GameState.flags.has(intel)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var face := str(FACE_MAP.get(str(d["id"]), "office"))
		var fp := "res://art/icons/faces/%s_calm.png" % face
		if ResourceLoader.exists(fp):
			var pr := TextureRect.new()
			pr.texture = load(fp) as Texture2D
			pr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pr.custom_minimum_size = Vector2(44, 44)
			pr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			row.add_child(pr)
		var label := Label.new()
		var state := ""
		if got:
			state = "｜已获得该情报"
		elif bond_val < minv:
			state = "｜羁绊不足（%d/%d）" % [bond_val, minv]
		label.text = "%s ｜ %s ｜ 线索：%s%s" % [
			str(d["name"]), str(d.get("where", "")), intel if intel != "" else "无", state]
		label.custom_minimum_size = Vector2(760, 0)
		row.add_child(label)
		var b := Button.new()
		b.text = "邀请开局"
		b.disabled = bond_val < minv or got
		b.pressed.connect(_invite.bind(str(d["id"])))
		row.add_child(b)
		_box.add_child(row)


func _invite(id: String) -> void:
	GameState.mj_invite_id = id
	get_tree().change_scene_to_file("res://scenes/minigame_mahjong.tscn")


func _auto_next() -> void:
	await get_tree().create_timer(0.1).timeout
	var pending: Array = []
	for inv in _eligible():
		var d: Dictionary = inv
		var raw_i: Variant = d.get("intel", null)
		var intel: String = str(raw_i) if typeof(raw_i) == TYPE_STRING else ""
		if intel == "" or GameState.flags.has(intel):
			continue
		pending.append(d)
	if pending.is_empty():
		print("[invite] 可邀约对象已全部拿到情报（线索数=%d）" % GameState.flags.size())
		print("[invite] RESULT = PASS")
		if _quit_after:
			get_tree().quit(0)
		return
	var pick: Dictionary = pending[0]
	print("[invite] 邀请 ", pick["name"], " → 期望线索 ", pick.get("intel", ""))
	_invite(str(pick["id"]))

func _shot_and_quit() -> void:
	await get_tree().create_timer(1.2).timeout
	var img := get_viewport().get_texture().get_image()
	var path := OS.get_environment("TIANSHU_SHOT")
	var err := img.save_png(path)
	print("[shot] ", path, " err=", err)
	get_tree().quit()
