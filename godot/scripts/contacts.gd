extends Node
## 联系人运行时：静态定义来自 data/contacts.json，状态是每个联系人的
## 消息记录 / 未读数 / 剩余话题 / 还没送达的对方回复。界面只读这里的数据并调用这里的接口。

signal changed

const DEFAULT_PATH := "res://data/contacts.json"
const FROM_ME := "me"
const FROM_THEM := "them"

var order: Array = []        # 联系人 id，顺序即列表顺序
var defs: Dictionary = {}    # id -> 静态定义
var state: Dictionary = {}   # id -> { messages, unread, replies, pending }
var loaded := false


func _ready() -> void:
	load_data()
	reset()


func load_data(path: String = DEFAULT_PATH) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("Contacts: 无法打开 " + path)
		return false
	var txt := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Contacts: JSON 解析失败 " + path)
		return false
	order = []
	defs = {}
	var list: Variant = (parsed as Dictionary).get("contacts", [])
	if list is Array:
		for c in list:
			if c is Dictionary and str(c.get("id", "")) != "":
				var id := str(c["id"])
				if not defs.has(id):
					order.append(id)
				defs[id] = c
	loaded = true
	return true


## 回到初始状态：初始对话 + 初始未读 + 全部话题可选
func reset() -> void:
	state = {}
	for id in order:
		var d: Dictionary = defs[id]
		var idx: Array = []
		for i in (d.get("replies", []) as Array).size():
			idx.append(i)
		state[id] = {
			"messages": (d.get("thread", []) as Array).duplicate(true),
			"unread": maxi(0, int(d.get("unread", 0))),
			"replies": idx,
			"pending": [],
		}
	changed.emit()


# ---------------------------------------------------------------- 查询

func ids() -> Array:
	return order.duplicate()


func info(id: String) -> Dictionary:
	return defs.get(id, {})


func messages(id: String) -> Array:
	return state.get(id, {}).get("messages", [])


func unread(id: String) -> int:
	return int(state.get(id, {}).get("unread", 0))


func total_unread() -> int:
	var n := 0
	for id in order:
		n += unread(id)
	return n


## 最后一条消息（列表页的预览用）；没有就返回空字典
func last_message(id: String) -> Dictionary:
	var msgs: Array = messages(id)
	if msgs.is_empty():
		return {}
	var m: Variant = msgs[msgs.size() - 1]
	return m if m is Dictionary else {}


## 还可选的话题（按数据里的顺序）
func replies(id: String) -> Array:
	var out: Array = []
	var d: Dictionary = defs.get(id, {})
	var all: Array = d.get("replies", [])
	for i in state.get(id, {}).get("replies", []):
		var idx := int(i)
		if idx >= 0 and idx < all.size():
			out.append(all[idx])
	return out


func has_pending(id: String) -> bool:
	return not (state.get(id, {}).get("pending", []) as Array).is_empty()


# ---------------------------------------------------------------- 变更

func mark_read(id: String) -> void:
	if not state.has(id) or unread(id) == 0:
		return
	state[id]["unread"] = 0
	changed.emit()


## 我发一条（自由文本；界面目前只用话题回复，但接口留着）
func send(id: String, text: String) -> bool:
	return _append(id, FROM_ME, text)


## 对方来一条；silent=true 表示对话正开着，不计未读
func receive(id: String, text: String, silent: bool = false) -> bool:
	if not _append(id, FROM_THEM, text):
		return false
	if not silent:
		state[id]["unread"] = unread(id) + 1
		changed.emit()
	return true


## 选一个话题：我发出去、消耗该话题、按 bond 增减羁绊、对方的回复进入 pending 等界面逐条送达
func choose_reply(id: String, index: int) -> Dictionary:
	var out := { "ok": false, "bond": 0, "texts": [] }
	if not state.has(id):
		return out
	var left: Array = state[id]["replies"]
	var pos := left.find(index)
	if pos < 0:
		return out
	var all: Array = (defs[id] as Dictionary).get("replies", [])
	if index < 0 or index >= all.size():
		return out
	var r: Dictionary = all[index]
	left.remove_at(pos)
	if not _append(id, FROM_ME, str(r.get("t", ""))):
		return out
	var bond := int(r.get("bond", 0))
	var bond_id := str((defs[id] as Dictionary).get("bond", id))
	if bond != 0 and bond_id != "" and has_node("/root/GameState"):
		GameState.apply({ "bond": { bond_id: bond } })
	var texts: Array = []
	for t in r.get("reply", []):
		var s := str(t)
		if s != "":
			texts.append(s)
	state[id]["pending"] = texts
	out["ok"] = true
	out["bond"] = bond
	out["texts"] = texts.duplicate()
	changed.emit()
	return out


## 送达一条 pending；没有可送的就返回空串
func deliver_pending(id: String, silent: bool = false) -> String:
	if not state.has(id):
		return ""
	var pending: Array = state[id]["pending"]
	if pending.is_empty():
		return ""
	var text := str(pending.pop_front())
	if not _append(id, FROM_THEM, text):
		return ""
	if not silent:
		state[id]["unread"] = unread(id) + 1
	changed.emit()
	return text


func _append(id: String, from: String, text: String) -> bool:
	if not state.has(id) or text.strip_edges() == "":
		return false
	(state[id]["messages"] as Array).append({ "from": from, "t": text, "time": _now() })
	changed.emit()
	return true


## 新消息的时间戳：跟着剧情时钟走（Day 3 · 下午）
func now() -> String:
	return _now()


func _now() -> String:
	if not has_node("/root/GameState"):
		return ""
	var per_name := ""
	if GameState.per >= 0 and GameState.per < GameData.per.size():
		per_name = str(GameData.per[GameState.per])
	return "Day %d · %s" % [GameState.day, per_name]


# ---------------------------------------------------------------- 存档

func to_dict() -> Dictionary:
	var out := {}
	for id in order:
		out[id] = (state[id] as Dictionary).duplicate(true)
	return out


func from_dict(d: Dictionary) -> void:
	reset()
	for id in order:
		if not d.has(id) or not (d[id] is Dictionary):
			continue
		var src: Dictionary = d[id]
		var msgs: Array = []
		for m in src.get("messages", []):
			if m is Dictionary and str(m.get("t", "")) != "":
				msgs.append({
					"from": FROM_ME if str(m.get("from", FROM_THEM)) == FROM_ME else FROM_THEM,
					"t": str(m["t"]),
					"time": str(m.get("time", "")),
				})
		if not msgs.is_empty():
			state[id]["messages"] = msgs
		state[id]["unread"] = maxi(0, int(src.get("unread", 0)))
		# 话题索引必须在数据范围内、且不重复
		var seen := {}
		var idx: Array = []
		for i in src.get("replies", []):
			var v := int(i)
			var total := ((defs[id] as Dictionary).get("replies", []) as Array).size()
			if v >= 0 and v < total and not seen.has(v):
				seen[v] = true
				idx.append(v)
		if src.has("replies"):
			state[id]["replies"] = idx
		var pend: Array = []
		for t in src.get("pending", []):
			if t is String and t != "":
				pend.append(t)
		state[id]["pending"] = pend
	changed.emit()
