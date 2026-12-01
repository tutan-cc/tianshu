extends Node3D
## 麻将小游戏宿主：以「访客模式」启动 mahjong/main.gd，结算后回剧情。
## - 不读写自己的比赛存档（guest_mode）
## - 结算时把结果映射为 perfect / ok / miss 并结算到 GameState

const MJMain = preload("res://mahjong/main.gd")

var _game: Node = null
var _done := false
var _score_before: Array = []


func _ready() -> void:
	_game = MJMain.new()
	_game.name = "MahjongGame"
	_game.guest_mode = true
	add_child(_game)
	_game.match_finished.connect(_on_finished)
	_score_before = _game.get("scores").duplicate() if _game.get("scores") != null else []
	if OS.get_environment("TIANSHU_AUTOPLAY") == "1":
		await get_tree().create_timer(2.0).timeout
		if not _done:
			_on_finished("自摸", "autoplay")
	if OS.get_environment("TIANSHU_SHOT") != "":
		_shot_and_quit()


func _shot_and_quit() -> void:
	await get_tree().create_timer(2.5).timeout
	var img := get_viewport().get_texture().get_image()
	var path := OS.get_environment("TIANSHU_SHOT")
	var err := img.save_png(path)
	print("[shot] ", path, " err=", err, " ", img.get_width(), "x", img.get_height())
	get_tree().quit()


func _on_finished(title: String, detail: String) -> void:
	if _done:
		return
	_done = true
	var tier := "miss"
	if title.contains("胡") or title.contains("自摸"):
		tier = "perfect"
	elif title.contains("流局") or title.contains("荒牌"):
		tier = "ok"
	var node: Dictionary = GameData.node(GameState.node_id)
	var inter: Dictionary = node.get("inter", {})
	print("[mahjong] title=", title, " detail=", detail, " -> tier=", tier)
	if tier == "perfect":
		GameState.metric("mj_win", true)
	_record_mj_stats(title)
	if GameState.mj_invite_id != "":
		_finish_invite(title, tier)
		return
	if inter.has(tier) and inter[tier] is Dictionary:
		GameState.apply(inter[tier])
	GameState.pending_after = true
	SaveSystem.save_game()
	await get_tree().create_timer(0.6).timeout
	get_tree().change_scene_to_file("res://scenes/story.tscn")


## 邀请局结算：赢了给该角色的牌桌情报（线索），并加羁绊
func _finish_invite(title: String, tier: String) -> void:
	var inv_id := GameState.mj_invite_id
	GameState.mj_invite_id = ""
	var f := FileAccess.open("res://data/invites.json", FileAccess.READ)
	var intel := ""
	var bond_key := ""
	if f != null:
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		f.close()
		if typeof(parsed) == TYPE_DICTIONARY:
			for inv in (parsed as Dictionary).get("invites", []):
				var d: Dictionary = inv
				if str(d["id"]) == inv_id:
					var raw: Variant = d.get("intel", null)
					intel = str(raw) if typeof(raw) == TYPE_STRING else ""
					bond_key = str(d.get("bond", ""))
					break
	var won := title.contains("胡") or title.contains("自摸")
	if won and intel != "" and not GameState.flags.has(intel):
		GameState.flags.append(intel)
	if bond_key != "":
		GameState.bonds[bond_key] = int(GameState.bonds.get(bond_key, 0)) + (3 if won else 1)
	GameState.changed.emit()
	SaveSystem.save_game()
	print("[invite] 结算 ", inv_id, " won=", won, " 线索=", intel, " 现有线索=", GameState.flags.size())
	await get_tree().create_timer(0.6).timeout
	get_tree().change_scene_to_file("res://scenes/mahjong_invite.tscn")

## 麻将内部统计：连胜 / 单局重输（普通局与邀请局共用）
func _record_mj_stats(title: String) -> void:
	var won := title.contains("胡") or title.contains("自摸")
	var after: Array = []
	if _game and _game.get("scores") != null:
		after = _game.get("scores")
	var delta := 0
	if after.size() > 0 and _score_before.size() > 0:
		delta = int(after[0]) - int(_score_before[0])
	if won:
		GameState.metric("mj_win_streak", int(GameState.metrics.get("mj_win_streak", 0)) + 1)
	else:
		GameState.metric("mj_win_streak", 0)
	if delta <= -4:
		GameState.metric("mj_big_loss", true)
	if _game and _game.get("guest_flags") != null:
		var gf: Dictionary = _game.get("guest_flags")
		if bool(gf.get("robbed_payer", false)):
			GameState.metric("mj_big_loss", true)
			GameState.metric("mj_payer", true)
	print("[mahjong] score_delta=", delta, " streak=", int(GameState.metrics.get("mj_win_streak", 0)))
