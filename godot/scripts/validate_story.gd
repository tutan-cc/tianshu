extends SceneTree
## 剧情图校验：结构问题（悬空 next / 不可达）→ FAIL；线索缺失 → WARN
## 线索来源：选项 flags、麻将邀请局 intel（data/invites.json）

func _initialize() -> void:
	var f := FileAccess.open("res://data/game.json", FileAccess.READ)
	if f == null:
		printerr("无法打开 data/game.json"); quit(1); return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		printerr("JSON 解析失败"); quit(1); return
	var d: Dictionary = parsed
	var nodes: Dictionary = d.get("nodes", {})
	var structural: Array = []
	var warns: Array = []
	var ids: Array = nodes.keys()

	# 邀请局可授予的线索
	var inv_flags := {}
	var fi := FileAccess.open("res://data/invites.json", FileAccess.READ)
	if fi != null:
		var ip: Variant = JSON.parse_string(fi.get_as_text())
		fi.close()
		if typeof(ip) == TYPE_DICTIONARY:
			var list: Array = (ip as Dictionary).get("invites", [])
			for inv in list:
				var item: Dictionary = inv
				var raw_i: Variant = item.get("intel", null)
				if typeof(raw_i) == TYPE_STRING and str(raw_i) != "":
					inv_flags[str(raw_i)] = true

	for id in ids:
		var nxts: Array = nodes[id].get("next", [])
		for nxt in nxts:
			if not nodes.has(nxt):
				structural.append("悬空 next: %s -> %s" % [id, nxt])

	var start: String = ""
	if nodes.has("intro"):
		start = "intro"
	elif ids.size() > 0:
		start = str(ids[0])
	var seen := {}
	var queue: Array = []
	if start != "":
		queue.append(start)
	while queue.size() > 0:
		var cur: String = str(queue.pop_front())
		if seen.has(cur):
			continue
		seen[cur] = true
		var nxts2: Array = nodes[cur].get("next", [])
		for nxt in nxts2:
			if nodes.has(nxt) and not seen.has(nxt):
				queue.append(nxt)
	for id in ids:
		if not seen.has(id):
			structural.append("不可达节点: %s" % id)

	var granted := {}
	var needed := {}
	for id in ids:
		var inter: Dictionary = nodes[id].get("inter", {})
		var opts: Array = inter.get("opts", [])
		for o in opts:
			var opt: Dictionary = o
			var r: Dictionary = opt.get("r", {})
			var fl: Array = r.get("flags", [])
			for one in fl:
				granted[str(one)] = true
			if opt.has("needFlag"):
				needed[str(opt["needFlag"])] = id
	for need in needed.keys():
		if granted.has(need) or inv_flags.has(need):
			continue
		warns.append("线索「%s」（节点 %s 需要）没有任何授予点" % [need, needed[need]])

	var types := {}
	var endings := 0
	for id in ids:
		var inter2: Dictionary = nodes[id].get("inter", {})
		var t := str(inter2.get("type", "none"))
		types[t] = int(types.get(t, 0)) + 1
		if bool(nodes[id].get("end", false)):
			endings += 1

	print("[validate] 节点=%d 可达=%d 结局=%d" % [ids.size(), seen.size(), endings])
	print("[validate] 交互类型: ", types)
	print("[validate] 邀请局线索: %d 条（%s）" % [inv_flags.size(), ", ".join(PackedStringArray(inv_flags.keys()))])
	for w in warns:
		print("[validate] WARN ", w)
	for s in structural:
		printerr("[validate] 结构问题: ", s)
	print("[validate] RESULT = ", "PASS" if structural.is_empty() else "FAIL")
	quit(0 if structural.is_empty() else 1)