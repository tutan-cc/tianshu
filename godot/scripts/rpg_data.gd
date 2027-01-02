extends Node
## RPG 静态数据层：data/rpg.json（属性定义 / 装备槽 / 物品分类 / 物品表 / 段位阈值）
## 只负责“数据怎么读、怎么查”，不持有任何玩家状态——状态在 RPG。

const DEFAULT_PATH := "res://data/rpg.json"
const RARITY_COLORS := ["#8a93a0", "#5fb86a", "#4a9fe8", "#a86ce0", "#e8a33c"]

var tiers: Array = []
var stats: Dictionary = {}
var stat_order: Array = []
var slots: Array = []
var categories: Array = []
var items: Dictionary = {}
var loaded := false
## 稀有度配色预先解析好：格子/卡片会高频取用，避免每次都解析一次十六进制字符串
var _rarity_colors: Array[Color] = []


func _ready() -> void:
	for hex in RARITY_COLORS:
		_rarity_colors.append(Color(hex))
	load_data()


func load_data(path: String = DEFAULT_PATH) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("RPGData: 无法打开 " + path)
		return false
	var txt := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("RPGData: JSON 解析失败 " + path)
		return false
	var d: Dictionary = parsed
	tiers = d.get("tiers", [])
	stats = d.get("stats", {})
	stat_order = d.get("stat_order", stats.keys())
	slots = d.get("slots", [])
	categories = d.get("categories", [])
	items = d.get("items", {})
	loaded = true
	return true


# ---------------------------------------------------------------- 查询

func item(id: String) -> Dictionary:
	return items.get(id, {})


func has_item(id: String) -> bool:
	return items.has(id)


func item_name(id: String) -> String:
	return str(item(id).get("n", id))


func slot_name(sid: String) -> String:
	for s in slots:
		if str(s.get("id", "")) == sid:
			return str(s.get("n", sid))
	return sid


func stat_name(sid: String) -> String:
	return str(stats.get(sid, {}).get("n", sid))


func stat_color(sid: String) -> Color:
	return Color(str(stats.get(sid, {}).get("color", "#ffffff")))


func category_name(cid: String) -> String:
	for c in categories:
		if str(c.get("id", "")) == cid:
			return str(c.get("n", cid))
	return cid


func slot_ids() -> Array:
	var out: Array = []
	for s in slots:
		out.append(str(s.get("id", "")))
	return out


## 按段位阈值取档（tiers 从高到低，ratio 为 0~1）
func tier_for(ratio: float) -> Dictionary:
	for t in tiers:
		if ratio >= float(t.get("min", 0.0)):
			return t
	return tiers[-1] if tiers.size() > 0 else {}


func rarity_color(rarity: int) -> Color:
	var idx := clampi(rarity - 1, 0, RARITY_COLORS.size() - 1)
	if idx < _rarity_colors.size():
		return _rarity_colors[idx]
	return Color(RARITY_COLORS[idx])


## 某个分类下的所有物品 id（"all" 返回全部）
func item_ids_in(cid: String) -> Array:
	var out: Array = []
	for id in items.keys():
		if cid == "all" or str(items[id].get("cat", "other")) == cid:
			out.append(id)
	return out


## 数值加成转成可读文本：{"phy":24} -> ["体能 +24"]
func bonus_lines(bonus: Dictionary) -> Array:
	var out: Array = []
	for k in bonus.keys():
		var v := int(bonus[k])
		out.append("%s %s%d" % [stat_name(str(k)), "+" if v >= 0 else "", v])
	return out
