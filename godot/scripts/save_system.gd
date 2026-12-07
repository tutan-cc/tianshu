extends Node
## 存档：按可用性依次尝试多个位置，真实写入探测后固定下来。
## 候选：res://saves（源码运行）→ 可执行文件同级 saves（导出后）→ user://（正常桌面环境）
const SAVE_VERSION := 2
const FILE_NAME := "save.json"

var _path: String = ""


func _ready() -> void:
	_path = _resolve_path()
	print("[SaveSystem] save path = ", _path if _path != "" else "(none)")


func _candidates() -> Array[String]:
	var list: Array[String] = []
	list.append("res://saves/" + FILE_NAME)
	var exe_dir := OS.get_executable_path().get_base_dir()
	if exe_dir != "":
		list.append(exe_dir.path_join("saves").path_join(FILE_NAME))
	list.append("user://" + FILE_NAME)
	return list


func _resolve_path() -> String:
	for c in _candidates():
		var dir := c.get_base_dir()
		DirAccess.make_dir_recursive_absolute(dir)
		# 已有存档：直接认定该位置可写（绝不能用 WRITE 探测，否则会清空存档）
		if FileAccess.file_exists(c):
			return c
		# 不存在：用 .probe 试写，成功后删掉
		var probe_path := c + ".probe"
		var probe := FileAccess.open(probe_path, FileAccess.WRITE)
		if probe != null:
			probe.store_string("ok")
			probe.close()
			DirAccess.remove_absolute(probe_path)
			return c
	return ""


func save_path() -> String:
	return _path


func has_save() -> bool:
	if _path == "":
		_path = _resolve_path()
	if _path == "":
		return false
	if not FileAccess.file_exists(_path):
		return false
	var f := FileAccess.open(_path, FileAccess.READ)
	if f == null:
		return false
	var txt := f.get_as_text()
	f.close()
	return txt.strip_edges().length() > 2


func save_game() -> bool:
	if _path == "":
		_path = _resolve_path()
	if _path == "":
		push_error("SaveSystem: 没有可写位置")
		return false
	var f := FileAccess.open(_path, FileAccess.WRITE)
	if f == null:
		push_error("SaveSystem: 无法写入 " + _path)
		return false
	var data: Dictionary = GameState.to_dict()
	data["rpg"] = RPG.to_dict()
	data["contacts"] = Contacts.to_dict()
	f.store_string(JSON.stringify(data, "  "))
	f.close()
	return true


func load_game() -> bool:
	if _path == "":
		_path = _resolve_path()
	if _path == "" or not FileAccess.file_exists(_path):
		return false
	var f := FileAccess.open(_path, FileAccess.READ)
	if f == null:
		return false
	var txt := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("SaveSystem: 存档损坏 " + _path)
		return false
	GameState.from_dict(parsed)
	# v2 起多一段 RPG（属性 / 装备 / 背包）；旧档没有这段就回到初始档
	if parsed.has("rpg"):
		RPG.from_dict(parsed["rpg"])
	else:
		RPG.reset()
	# 联系人对话同样是可选段：旧档没有就回到初始对话
	if parsed.has("contacts"):
		Contacts.from_dict(parsed["contacts"])
	else:
		Contacts.reset()
	return true


func delete_save() -> void:
	if _path == "":
		return
	if FileAccess.file_exists(_path):
		DirAccess.remove_absolute(_path)

## 只读存档摘要（主菜单显示用，不改动游戏状态）
func peek_info() -> Dictionary:
	var path := _resolve_path()
	if path == "" or not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	var d: Dictionary = parsed
	return {
		"day": int(d.get("day", 1)),
		"per": int(d.get("per", 0)),
		"done": (d.get("done", []) as Array).size(),
		"cash": int(d.get("cash", 0)),
		"node": str(d.get("node", "")),
		"achv": (d.get("achv", []) as Array).size(),
	}
