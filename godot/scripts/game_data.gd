extends Node
## 数据层：读取 data/game.json（从网页版 index.html 抽取的 NODES/PLACES/BONDS/ITEMS）
var nodes: Dictionary = {}
var places: Dictionary = {}
var bonds: Dictionary = {}
var items: Dictionary = {}
var stats: Dictionary = {}
var per: Array = []
var quizzes: Dictionary = {}
var loaded := false


func _ready() -> void:
	load_data()


func load_data(path: String = "res://data/game.json") -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("GameData: 无法打开 " + path)
		return false
	var txt := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("GameData: JSON 解析失败")
		return false
	var d: Dictionary = parsed
	nodes = d.get("nodes", {})
	places = d.get("places", {})
	bonds = d.get("bonds", {})
	items = d.get("items", {})
	stats = d.get("stats", {})
	per = d.get("per", [])
	quizzes = d.get("quizzes", {})
	loaded = true
	return true


func node(id: String) -> Dictionary:
	return nodes.get(id, {})


func place(id: String) -> Dictionary:
	return places.get(id, {})


func start_node() -> String:
	return "intro" if nodes.has("intro") else (nodes.keys()[0] if nodes.size() > 0 else "")

## 枢纽可用节点：前置节点已完成、且自身未完成；无前置的一律可用
func available_ids(done: Array) -> Array:
	var out: Array = []
	for id in nodes.keys():
		if done.has(id):
			continue
		var has_parent := false
		var unlocked := false
		for pid in nodes.keys():
			var nxt: Array = nodes[pid].get("next", [])
			if nxt.has(id):
				has_parent = true
				if done.has(pid):
					unlocked = true
		if has_parent:
			if unlocked:
				out.append(id)
		else:
			out.append(id)
	return out
