extends Node
## 存档：按可用性依次尝试多个位置，真实写入探测后固定下来。
## 候选：res://saves（源码运行）→ 可执行文件同级 saves（导出后）→ user://（正常桌面环境）
## 设了环境变量 TIANSHU_SAVE_DIR 时只用那个目录（自检用，避免碰玩家的真实存档）。
##
## 一个存档文件 = GameState.to_dict() + rpg + contacts + meta（保存时间）。
## 主存档 save.json 由游戏各处自动写；手动槽 slot_N.json 只有玩家在存档页存过才有。
## 读手动槽 / 导入 / 恢复备份都会先把手头的主存档备份成 save.json.bak。

const SAVE_VERSION := 2
const FILE_NAME := "save.json"
const BACKUP_NAME := "save.json.bak"
const SLOT_COUNT := 1
const EXPORT_DIR := "exports"
const MAX_BYTES := 2 * 1024 * 1024

var _path: String = ""


func _ready() -> void:
	_path = _resolve_path()
	print("[SaveSystem] save path = ", _path if _path != "" else "(none)")


func _candidates() -> Array[String]:
	var list: Array[String] = []
	var override := OS.get_environment("TIANSHU_SAVE_DIR")
	if override != "":
		list.append(override.path_join(FILE_NAME))
		return list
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


## 存档所在目录（手动槽、备份、导出都在这里）
func save_dir() -> String:
	if _path == "":
		_path = _resolve_path()
	return _path.get_base_dir() if _path != "" else ""


func slot_path(i: int) -> String:
	var dir := save_dir()
	return dir.path_join("slot_%d.json" % i) if dir != "" else ""


func backup_path() -> String:
	var dir := save_dir()
	return dir.path_join(BACKUP_NAME) if dir != "" else ""


func export_dir() -> String:
	var dir := save_dir()
	return dir.path_join(EXPORT_DIR) if dir != "" else ""


# ---------------------------------------------------------------- 主存档（自动）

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
	return _write(_path, _build_data())


func load_game() -> bool:
	if _path == "":
		_path = _resolve_path()
	var d: Variant = _read(_path)
	if d == null:
		return false
	var err := validate(d)
	if err != "":
		push_error("SaveSystem: 存档不可用（%s）：%s" % [err, _path])
		return false
	_apply(d)
	return true


func delete_save() -> void:
	if _path == "":
		return
	if FileAccess.file_exists(_path):
		DirAccess.remove_absolute(_path)


## 只读存档摘要（主菜单、验收清单显示用，不改动游戏状态）。
## 读不了（损坏 / 校验不过）的存档返回空字典：主菜单据此不显示「继续游戏」。
func peek_info() -> Dictionary:
	var info := file_info(_resolve_path())
	return {} if str(info.get("error", "")) != "" else info


# ---------------------------------------------------------------- 手动槽

func slot_exists(i: int) -> bool:
	var p := slot_path(i)
	return p != "" and FileAccess.file_exists(p)


## 手动槽的摘要：有 error 字段表示能解析但校验不过（存档页据此把「读取」置灰）
func slot_info(i: int) -> Dictionary:
	return file_info(slot_path(i))


func save_slot(i: int) -> bool:
	return _write(slot_path(i), _build_data())


## 读手动槽：先备份当前主存档，再把槽里的内容变成当前进度（主存档也一起换成它）
func load_slot(i: int) -> bool:
	var d: Variant = _read(slot_path(i))
	if d == null:
		return false
	var err := validate(d)
	if err != "":
		push_error("SaveSystem: 手动槽 %d 不可用（%s）" % [i, err])
		return false
	_backup()
	_apply(d)
	save_game()
	return true


func delete_slot(i: int) -> bool:
	var p := slot_path(i)
	if p == "" or not FileAccess.file_exists(p):
		return false
	return DirAccess.remove_absolute(p) == OK


# ---------------------------------------------------------------- 备份 / 导出 / 导入

func has_backup() -> bool:
	var p := backup_path()
	return p != "" and FileAccess.file_exists(p)


## 把上一次读取 / 导入 / 恢复之前的进度换回来：当前进度退到 .bak，.bak 的内容回到主存档
func restore_backup() -> bool:
	var bak := backup_path()
	if _path == "" or bak == "" or not FileAccess.file_exists(bak):
		return false
	var d: Variant = _read(bak)
	if d == null or validate(d) != "":
		return false
	var tmp := _path + ".swap"
	_remove_if_exists(tmp)
	var had_current := FileAccess.file_exists(_path)
	if had_current:
		DirAccess.copy_absolute(_path, tmp)
	DirAccess.copy_absolute(bak, _path)
	if had_current:
		_remove_if_exists(bak)
		DirAccess.rename_absolute(tmp, bak)
	_apply(d)
	return true


## 把当前进度导出成独立文件，返回文件路径（失败返回空串）
func export_save() -> String:
	var dir := export_dir()
	if dir == "":
		return ""
	DirAccess.make_dir_recursive_absolute(dir)
	var t := Time.get_datetime_dict_from_system()
	var path := dir.path_join("tianshu_save_%04d%02d%02d_%02d%02d%02d.json" % [
		int(t["year"]), int(t["month"]), int(t["day"]), int(t["hour"]), int(t["minute"]), int(t["second"])])
	return path if _write(path, _build_data()) else ""


## 导入外部存档：先校验，校验不过就原样不动；通过则备份当前进度后载入。
## 返回 {ok, error}，error 是给玩家看的原因
func import_save(path: String) -> Dictionary:
	var d: Variant = _read(path)
	if d == null:
		return { "ok": false, "error": "读不到这个文件，或不是 JSON" }
	var err := validate(d)
	if err != "":
		return { "ok": false, "error": err }
	_backup()
	_apply(d)
	save_game()
	return { "ok": true, "error": "" }


# ---------------------------------------------------------------- 校验

## 存档内容校验：返回空串表示可用，否则是给玩家看的原因。
## 导入的是外部文件，宁可拒绝也不要让坏数据进到状态里（网页版的 restore 也是这个思路）。
func validate(d: Variant) -> String:
	if not (d is Dictionary):
		return "不是有效的存档文件"
	var data: Dictionary = d
	var ver: Variant = data.get("version", 0)
	if (ver is int or ver is float) and int(ver) > SAVE_VERSION:
		return "来自更新的版本（v%d），当前只认 v%d" % [int(ver), SAVE_VERSION]
	for key in ["done", "flags", "achv", "endings", "items"]:
		if data.has(key) and not (data[key] is Array):
			return "字段 %s 不是列表" % key
	for id in data.get("done", []):
		if not (id is String) or not GameData.nodes.has(id):
			return "进度里有不认识的节点：%s" % str(id)
	for key in ["cash", "cha", "phy", "int", "xp"]:
		if data.has(key) and not _is_num(data[key], 1.0e9):
			return "数值 %s 不合法" % key
	var day: Variant = data.get("day", 1)
	if not _is_num(day, 999.0) or float(day) < 0.0:
		return "天数不合法"
	var per: Variant = data.get("per", 0)
	if not _is_num(per, 2.0) or float(per) < 0.0:
		return "时段不合法"
	var bonds: Variant = data.get("bonds", {})
	if not (bonds is Dictionary):
		return "羁绊不是表"
	for k in (bonds as Dictionary).keys():
		if not _is_num((bonds as Dictionary)[k], 100000.0):
			return "羁绊 %s 不合法" % str(k)
	for key in ["rpg", "contacts", "romance", "wishes", "bag", "metrics", "buffs"]:
		if data.has(key) and not (data[key] is Dictionary):
			return "字段 %s 不是表" % key
	var node: Variant = data.get("node", "")
	if not (node is String) or (node != "" and not GameData.nodes.has(node)):
		return "当前节点不认识：%s" % str(node)
	return ""


func _is_num(v: Variant, limit: float) -> bool:
	return (v is int or v is float) and not is_nan(float(v)) and not is_inf(float(v)) and absf(float(v)) <= limit


# ---------------------------------------------------------------- 内部

func _build_data() -> Dictionary:
	var data: Dictionary = GameState.to_dict()
	data["rpg"] = RPG.to_dict()
	data["contacts"] = Contacts.to_dict()
	data["meta"] = {
		"saved_at": int(Time.get_unix_time_from_system()),
		"save_version": SAVE_VERSION,
		"app": "tianshu-godot",
	}
	return data


func _write(path: String, data: Dictionary) -> bool:
	if path == "":
		push_error("SaveSystem: 没有可写位置")
		return false
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("SaveSystem: 无法写入 " + path)
		return false
	f.store_string(JSON.stringify(data, "  "))
	f.close()
	return true


## 读并解析一个存档文件；不存在 / 过大 / 不是 JSON 对象都返回 null
func _read(path: String) -> Variant:
	if path == "" or not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("SaveSystem: 无法读取 " + path)
		return null
	if f.get_length() > MAX_BYTES:
		push_error("SaveSystem: 存档过大 " + path)
		return null
	var txt := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("SaveSystem: 存档损坏 " + path)
		return null
	return parsed


func _apply(d: Dictionary) -> void:
	GameState.from_dict(d)
	# v2 起多一段 RPG（属性 / 装备 / 背包）；旧档没有这段就回到初始档
	if d.has("rpg"):
		RPG.from_dict(d["rpg"])
	else:
		RPG.reset()
	# 联系人对话同样是可选段：旧档没有就回到初始对话
	if d.has("contacts"):
		Contacts.from_dict(d["contacts"])
	else:
		Contacts.reset()


func _backup() -> bool:
	if _path == "" or not FileAccess.file_exists(_path):
		return false
	var bak := backup_path()
	_remove_if_exists(bak)
	return DirAccess.copy_absolute(_path, bak) == OK


func _remove_if_exists(path: String) -> void:
	if path != "" and FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


## 读文件做摘要：不改动任何状态。空字典表示没有这个文件；
## 有 error 字段表示文件在但读不了（存档页据此显示原因并把「读取」置灰）
func file_info(path: String) -> Dictionary:
	if path == "" or not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var size := f.get_length()
	var txt := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		return { "error": "不是有效的存档文件", "path": path, "size": size }
	var d: Dictionary = parsed
	var meta: Variant = d.get("meta", {})
	var saved_at := 0
	if meta is Dictionary:
		var ts: Variant = (meta as Dictionary).get("saved_at", 0)
		if ts is int or ts is float:
			saved_at = int(ts)
	if saved_at <= 0:
		saved_at = FileAccess.get_modified_time(path)   # 旧档没有 meta，退回文件修改时间
	var xp := int(d.get("xp", 0)) if _is_num(d.get("xp", 0), 1.0e9) else 0
	var level := mini(8, 1 + int(floor(float(xp) / 100.0)))
	var titles: Array = GameState.LEVEL_TITLES
	var bonds: Variant = d.get("bonds", {})
	var best_id := ""
	var best := -1
	var total := 0
	if bonds is Dictionary:
		for k in (bonds as Dictionary).keys():
			var v: Variant = (bonds as Dictionary)[k]
			var n := int(v) if _is_num(v, 100000.0) else 0
			total += n
			if n > best:
				best = n
				best_id = str(k)
	var wishes: Variant = d.get("wishes", {})
	var wishes_done := 0
	if wishes is Dictionary:
		for k in (wishes as Dictionary).keys():
			if bool((wishes as Dictionary)[k]):
				wishes_done += 1
	return {
		"day": int(d.get("day", 1)) if _is_num(d.get("day", 1), 999.0) else 1,
		"per": int(d.get("per", 0)) if _is_num(d.get("per", 0), 2.0) else 0,
		"done": (d.get("done", []) as Array).size() if d.get("done", []) is Array else 0,
		"cash": int(d.get("cash", 0)) if _is_num(d.get("cash", 0), 1.0e9) else 0,
		"node": str(d.get("node", "")),
		"achv": (d.get("achv", []) as Array).size() if d.get("achv", []) is Array else 0,
		"xp": xp,
		"level": level,
		"title": str(titles[clampi(level - 1, 0, titles.size() - 1)]),
		"endings": (d.get("endings", []) as Array).size() if d.get("endings", []) is Array else 0,
		"wishes": wishes_done,
		"bonds_total": total,
		"best_bond_id": best_id,
		"best_bond": maxi(best, 0),
		"saved_at": saved_at,
		"size": size,
		"path": path,
		"version": int(d.get("version", 0)) if _is_num(d.get("version", 0), 999.0) else 0,
		"error": validate(d),
	}
