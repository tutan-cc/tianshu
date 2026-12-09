extends Node
## 联系人运行时：静态定义来自 data/contacts.json，条件回复库来自 data/contact_replies.json；
## 状态是每个联系人的 消息记录 / 未读数 / 剩余话题 / 待送达回复 / 已用过的回复条目。
## 界面只读这里的数据并调用这里的接口。

signal changed

const DEFAULT_PATH := "res://data/contacts.json"
const REPLY_PATH := "res://data/contact_replies.json"
const FROM_ME := "me"
const FROM_THEM := "them"
const MAX_FREE_LEN := 60          # 自由输入的字符上限
const BOND_TIERS := [10, 30]      # 羁绊分档：<10 生疏，10~29 熟络，>=30 亲近

var order: Array = []        # 联系人 id，顺序即列表顺序
var defs: Dictionary = {}    # id -> 静态定义
var bank: Dictionary = {}    # id -> { keys: [{id,keys,reply,bond,when}], fallback: [{id,reply,when}] }
var state: Dictionary = {}   # id -> { messages, unread, replies, pending, used, fb_cursor, pushed }
var loaded := false
var bank_loaded := false
## 界面正在看的联系人：对方主动发来的消息不计入未读
var viewing_id := ""
var _checking := false


func _ready() -> void:
	load_data()
	load_replies()
	reset()
	# 剧情推进（获得标记、羁绊变化、跨天）时，对方会主动发消息
	if has_node("/root/GameState") and not GameState.changed.is_connected(_on_game_state_changed):
		GameState.changed.connect(_on_game_state_changed)


func _on_game_state_changed() -> void:
	check_pushes()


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


## 条件回复库：给每条回复补上稳定 id（<联系人>_k<序号> / _f<序号>），界面与存档都靠它去重
func load_replies(path: String = REPLY_PATH) -> bool:
	bank = {}
	if not FileAccess.file_exists(path):
		push_warning("Contacts: 没有回复库 " + path + "，自由输入只会得到兜底回复")
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Contacts: 回复库解析失败 " + path)
		return false
	var all: Variant = (parsed as Dictionary).get("contacts", {})
	if not (all is Dictionary):
		return false
	for id in (all as Dictionary).keys():
		var src: Variant = all[id]
		if not (src is Dictionary):
			continue
		var keys: Array = []
		var k_list: Variant = (src as Dictionary).get("keys", [])
		if k_list is Array:
			for i in (k_list as Array).size():
				var e: Variant = k_list[i]
				if e is Dictionary and e.get("reply", []) is Array and (e["reply"] as Array).size() > 0:
					var d: Dictionary = (e as Dictionary).duplicate(true)
					d["id"] = "%s_k%d" % [str(id), i]
					d["_kind"] = "keys"
					d["when"] = _norm_when(d.get("when", {}))
					keys.append(d)
		var fb: Array = []
		var f_list: Variant = (src as Dictionary).get("fallback", [])
		if f_list is Array:
			for i in (f_list as Array).size():
				var e2: Variant = f_list[i]
				if e2 is Dictionary and e2.get("reply", []) is Array and (e2["reply"] as Array).size() > 0:
					var d2: Dictionary = (e2 as Dictionary).duplicate(true)
					d2["id"] = "%s_f%d" % [str(id), i]
					d2["_kind"] = "fallback"
					d2["when"] = _norm_when(d2.get("when", {}))
					fb.append(d2)
		bank[str(id)] = { "keys": keys, "fallback": fb }
	bank_loaded = true
	return true


## 条件归一化：手写数据常把属性条件写成 {"cha":900}，统一折进 stat；其余字段原样保留
func _norm_when(w: Variant) -> Dictionary:
	var out := {}
	if not (w is Dictionary):
		return out
	var src: Dictionary = w
	var stat := {}
	var st: Variant = src.get("stat", {})
	if st is Dictionary:
		stat = (st as Dictionary).duplicate()
	for k in src.keys():
		var key := str(k)
		if RPGData.stats.has(key):
			stat[key] = src[k]
		else:
			out[key] = src[k]
	if not stat.is_empty():
		out["stat"] = stat
	return out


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
			"used": [],
			"fb_cursor": 0,
			"pushed": [],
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


func bond_of(id: String) -> int:
	var bond_id := str(info(id).get("bond", id))
	if bond_id == "" or not has_node("/root/GameState"):
		return 0
	return int(GameState.bonds.get(bond_id, 0))


## 还可选且已解锁的话题（按数据里的顺序）
func replies(id: String) -> Array:
	var out: Array = []
	for t in topics(id):
		if not bool(t.get("locked", false)):
			out.append(t["def"])
	return out


## 全部话题：未用过的带 index；locked 表示条件没满足，hint 是给玩家看的解锁条件
func topics(id: String) -> Array:
	var out: Array = []
	var all: Array = info(id).get("replies", [])
	var left: Array = state.get(id, {}).get("replies", [])
	for i in all.size():
		if not left.has(i):
			continue
		var d: Dictionary = all[i]
		var need := _norm_when(d.get("need", {}))
		var hint := _need_hint(id, need)
		var locked := hint != "" or not _when_ok(id, need)
		out.append({ "index": i, "def": d, "locked": locked, "hint": hint })
	return out


func has_pending(id: String) -> bool:
	return not (state.get(id, {}).get("pending", []) as Array).is_empty()


# ---------------------------------------------------------------- 变更

func mark_read(id: String) -> void:
	if not state.has(id) or unread(id) == 0:
		return
	state[id]["unread"] = 0
	changed.emit()


## 我发一条（不给回复；自由输入走 send_free）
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
	if not _when_ok(id, r.get("need", {})):
		return out   # 条件没满足的话题点不动
	left.remove_at(pos)
	if not _append(id, FROM_ME, str(r.get("t", ""))):
		return out
	var bond := int(r.get("bond", 0))
	_apply_bond(id, bond)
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


## 自由输入：我发出去 → 按关键词 / 属性 / 羁绊 / 时段 / flag 挑一条回复 → 对方回复进 pending。
## 返回 {ok, bond, matched, texts, entry}。带羁绊的回复条目只会触发一次（记在 used 里）。
func send_free(id: String, text: String) -> Dictionary:
	var out := { "ok": false, "bond": 0, "matched": false, "texts": [], "entry": "" }
	if not state.has(id):
		return out
	var clean := text.strip_edges()
	if clean == "" or clean.length() > MAX_FREE_LEN:
		return out
	if not _append(id, FROM_ME, clean):
		return out
	var entry: Dictionary = _pick_reply(id, clean)
	var texts: Array = []
	if entry.is_empty():
		texts.append("……")   # 没有回复库时的兜底，保证对话不会卡住
	else:
		for t in entry.get("reply", []):
			var s := str(t)
			if s != "":
				texts.append(s)
		var bond := int(entry.get("bond", 0))
		if bond != 0:
			_apply_bond(id, bond)
			var used: Array = state[id]["used"]
			if not used.has(str(entry.get("id", ""))):
				used.append(str(entry.get("id", "")))
		out["bond"] = bond
		out["matched"] = str(entry.get("_kind", "")) == "keys"
		out["entry"] = str(entry.get("id", ""))
	state[id]["pending"] = texts
	out["ok"] = true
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


## 对方主动发来的消息（push）：条件满足且没发过就送达一次，返回这次送达的条数。
## 正在看的联系人（viewing_id）不计未读。剧情推进时由 GameState.changed 自动触发。
func check_pushes() -> int:
	if _checking or not loaded:
		return 0
	_checking = true
	var n := 0
	for id in order:
		var list: Variant = (defs[id] as Dictionary).get("push", [])
		if not (list is Array):
			continue
		var pushed: Array = state[id]["pushed"]
		for e in list:
			if not (e is Dictionary):
				continue
			var pid := str(e.get("id", ""))
			var text := str(e.get("t", ""))
			if pid == "" or text == "" or pushed.has(pid):
				continue
			if not _when_ok(id, e.get("when", {})):
				continue
			pushed.append(pid)
			if not _append(id, FROM_THEM, text):
				continue
			_apply_bond(id, int(e.get("bond", 0)))
			if id != viewing_id:
				state[id]["unread"] = unread(id) + 1
			n += 1
	_checking = false
	if n > 0:
		changed.emit()
	return n


## 还没发过、且条件已经满足的 push 条目（调试与自检用）
func due_pushes(id: String) -> Array:
	var out: Array = []
	if not state.has(id):
		return out
	var list: Variant = (defs[id] as Dictionary).get("push", [])
	if not (list is Array):
		return out
	for e in list:
		if e is Dictionary and _when_ok(id, e.get("when", {})):
			out.append(e)
	return out


# ---------------------------------------------------------------- 回复挑选与条件判定

func _pick_reply(id: String, text: String) -> Dictionary:
	var b: Dictionary = bank.get(id, {})
	var used: Array = state.get(id, {}).get("used", [])
	var low := text.to_lower()
	var best: Dictionary = {}
	var best_score := 0
	for e in b.get("keys", []):
		var bond := int(e.get("bond", 0))
		if bond != 0 and used.has(str(e.get("id", ""))):
			continue   # 带羁绊的条目只给一次，防止刷
		var score := 0
		for k in e.get("keys", []):
			var key := str(k).to_lower()
			if key != "" and low.contains(key):
				score += key.length()   # 命中越长越具体，优先
		if score > best_score and _when_ok(id, e.get("when", {})):
			best = e
			best_score = score
	if not best.is_empty():
		return best
	# 没命中关键词：在当前羁绊档的兜底回复里轮换，避免连续两句一样
	var pool: Array = []
	for e2 in b.get("fallback", []):
		if _when_ok(id, e2.get("when", {})):
			pool.append(e2)
	if pool.is_empty():
		return {}
	var cursor := int(state[id].get("fb_cursor", 0)) % pool.size()
	state[id]["fb_cursor"] = cursor + 1
	return pool[cursor]


## 条件是否满足。支持的字段：stat / bondMin / bondMax / per / flag / noFlag / dayMin / cashMin / cashMax。
## 属性条件也可以直接写在顶层（{"cha":900}），与 {"stat":{"cha":900}} 等价。
func _when_ok(id: String, when: Variant) -> bool:
	if not (when is Dictionary) or (when as Dictionary).is_empty():
		return true
	var w: Dictionary = when
	for k in w.keys():
		if RPGData.stats.has(str(k)):
			w = _norm_when(w)
			break
	var st: Variant = w.get("stat", {})
	if st is Dictionary:
		for k in (st as Dictionary).keys():
			if not RPGData.stats.has(str(k)) or RPG.stat_total(str(k)) < int(st[k]):
				return false
	var bond := bond_of(id)
	if w.has("bondMin") and bond < int(w["bondMin"]):
		return false
	if w.has("bondMax") and bond > int(w["bondMax"]):
		return false
	if not has_node("/root/GameState"):
		return not (w.has("per") or w.has("flag") or w.has("noFlag") or w.has("dayMin") or w.has("cashMin") or w.has("cashMax"))
	if w.has("per"):
		var per: Variant = w["per"]
		if not (per is Array) or not (per as Array).has(GameState.per):
			return false
	if w.has("flag") and not GameState.flags.has(str(w["flag"])):
		return false
	if w.has("noFlag") and GameState.flags.has(str(w["noFlag"])):
		return false
	if w.has("dayMin") and GameState.day < int(w["dayMin"]):
		return false
	if w.has("cashMin") and GameState.cash < int(w["cashMin"]):
		return false
	if w.has("cashMax") and GameState.cash > int(w["cashMax"]):
		return false
	return true


## 把「还没满足的条件」写成人话，给界面当解锁提示；全部满足返回空串
func _need_hint(id: String, need: Dictionary) -> String:
	if need.is_empty():
		return ""
	var has_gs := has_node("/root/GameState")
	var parts: Array = []
	var st: Variant = need.get("stat", {})
	if st is Dictionary:
		for k in (st as Dictionary).keys():
			var key := str(k)
			if not RPGData.stats.has(key):
				parts.append("条件无效")
			elif RPG.stat_total(key) < int(st[k]):
				parts.append("%s ≥ %d" % [RPGData.stat_name(key), int(st[k])])
	var bond := bond_of(id)
	if need.has("bondMin") and bond < int(need["bondMin"]):
		parts.append("羁绊 ≥ %d" % int(need["bondMin"]))
	if need.has("bondMax") and bond > int(need["bondMax"]):
		parts.append("羁绊 ≤ %d" % int(need["bondMax"]))
	if not has_gs:
		return " · ".join(parts)
	if need.has("flag") and not GameState.flags.has(str(need["flag"])):
		parts.append("需要「%s」" % str(need["flag"]))
	if need.has("noFlag") and GameState.flags.has(str(need["noFlag"])):
		parts.append("未获得「%s」" % str(need["noFlag"]))
	if need.has("per"):
		var per: Variant = need["per"]
		if per is Array and not (per as Array).has(GameState.per):
			var names: Array = []
			for p in per:
				if int(p) >= 0 and int(p) < GameData.per.size():
					names.append(str(GameData.per[int(p)]))
			parts.append("仅%s" % "/".join(names))
	if need.has("dayMin") and GameState.day < int(need["dayMin"]):
		parts.append("第 %d 天后" % int(need["dayMin"]))
	if need.has("cashMin") and GameState.cash < int(need["cashMin"]):
		parts.append("现金 ≥ %d" % int(need["cashMin"]))
	if need.has("cashMax") and GameState.cash > int(need["cashMax"]):
		parts.append("现金 ≤ %d" % int(need["cashMax"]))
	return " · ".join(parts)


func _apply_bond(id: String, amount: int) -> void:
	if amount == 0:
		return
	var bond_id := str(info(id).get("bond", id))
	if bond_id != "" and has_node("/root/GameState"):
		GameState.apply({ "bond": { bond_id: amount } })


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
		# 已用过的回复条目只认当前回复库里真实存在的 id
		var known := {}
		for e in bank.get(id, {}).get("keys", []):
			known[str(e.get("id", ""))] = true
		var used: Array = []
		for u in src.get("used", []):
			var uid := str(u)
			if known.has(uid) and not used.has(uid):
				used.append(uid)
		state[id]["used"] = used
		state[id]["fb_cursor"] = maxi(0, int(src.get("fb_cursor", 0)))
		# 已发过的 push 只认数据里真实存在的 id
		var known_push := {}
		var p_list: Variant = (defs[id] as Dictionary).get("push", [])
		if p_list is Array:
			for e in p_list:
				if e is Dictionary:
					known_push[str(e.get("id", ""))] = true
		var pushed: Array = []
		for p in src.get("pushed", []):
			var pid := str(p)
			if known_push.has(pid) and not pushed.has(pid):
				pushed.append(pid)
		state[id]["pushed"] = pushed
	check_pushes()   # 读档期间错过的事件（标记、跨天）在这里补发
	changed.emit()
