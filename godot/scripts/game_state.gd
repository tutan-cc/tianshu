extends Node
## 运行时状态：数值 / 羁绊 / 道具 / 标记 / 进度。对应网页版的 S 对象。
signal changed

var cash := 0
var cha := 0
var phy := 0
var intel := 0
var bonds: Dictionary = {}
var items: Array = []
var flags: Array = []
var done: Array = []
var day := 1
var per := 0
var node_id := ""
var shot_index := 0
var pending_after := false
var mj_invite_id := ""
var achv: Array = []
var endings: Array = []
var map_pref := "3d"   # 剧情结束后回到哪张地图：3d=写实街区，2d=平面图  # 已达成结局节点 id
var xp := 0
var bag: Dictionary = {}
## 恋爱进度：id -> {talk: n, meal: n, gift: n, met: bool}。好感本身仍存在 bonds 里。
var romance: Dictionary = {}
## 心愿领取记录：id -> true（达成后只发一次奖励）
var wishes: Dictionary = {}
var volume := 0.8
var fullscreen := false    # 消耗品库存
var buffs: Dictionary = {}  # 一次性 buff（下一局生效）

const LEVEL_TITLES := ["重生者", "觉醒者", "小有名气", "崭露头角", "校园风云", "资本新贵", "江城新星", "命运之子"]


func level() -> int:
	return mini(8, 1 + int(floor(float(xp) / 100.0)))


func level_title() -> String:
	return str(LEVEL_TITLES[level() - 1])


func add_xp(n: int) -> void:
	xp += n
	changed.emit()          # 已解锁成就
var metrics: Dictionary = {}  # 玩法侧写回的统计（供成就判定）  # 当前麻将邀请局的对象 id（空=普通对局）  # 小游戏结算后直接进入 after 收尾镜头


func _ready() -> void:
	reset()
	var seed_c := OS.get_environment("TIANSHU_SEED_CASH")
	if seed_c != "":
		cash = int(seed_c)
	var seed_buffs := OS.get_environment("TIANSHU_BUFFS")
	if seed_buffs != "":
		for pair in seed_buffs.split(","):
			var kv := pair.split(":")
			if kv.size() == 2:
				buffs[kv[0]] = float(kv[1])
	var seed_b := OS.get_environment("TIANSHU_SEED_BONDS")
	if seed_b != "":
		for k in bonds.keys():
			bonds[k] = int(seed_b)


func reset() -> void:
	cash = 0
	cha = 0
	phy = 0
	intel = 0
	bonds.clear()
	if GameData and GameData.bonds is Dictionary:
		for k in GameData.bonds.keys():
			bonds[k] = 0
	items.clear()
	flags.clear()
	done.clear()
	romance.clear()
	wishes.clear()
	day = 1
	per = 0
	node_id = ""
	shot_index = 0
	pending_after = false
	changed.emit()


## r 形如 {cash:15, cha:10, bond:{hong:10}, bondAll:3, item:"badge", flags:["街面情报"]}
func apply(r: Dictionary) -> void:
	if r.has("cash"):
		cash += int(r["cash"])
	if r.has("cha"):
		cha += int(r["cha"])
	if r.has("phy"):
		phy += int(r["phy"])
	if r.has("int"):
		intel += int(r["int"])
	if r.has("bondAll"):
		var v := int(r["bondAll"])
		for k in bonds.keys():
			bonds[k] = int(bonds[k]) + v
	if r.has("bond") and r["bond"] is Dictionary:
		var bd: Dictionary = r["bond"]
		for k in bd.keys():
			bonds[k] = int(bonds.get(k, 0)) + int(bd[k])
	if r.has("item") and r["item"] is String:
		var it: String = r["item"]
		if not items.has(it):
			items.append(it)
	if r.has("flags") and r["flags"] is Array:
		for f in r["flags"]:
			if not flags.has(f):
				flags.append(f)
	changed.emit()


func buy_consum(id: String, price: int) -> bool:
	if cash < price:
		return false
	cash -= price
	bag[id] = int(bag.get(id, 0)) + 1
	changed.emit()
	return true


func use_consum(id: String, effect: Dictionary) -> bool:
	if int(bag.get(id, 0)) <= 0:
		return false
	bag[id] = int(bag[id]) - 1
	for k in effect.keys():
		buffs[k] = float(buffs.get(k, 0.0)) + float(effect[k])
	changed.emit()
	return true


## 只取用某一种 buff（避免进错玩法把其它 buff 也清掉）
func take_buff(key: String) -> float:
	var v := float(buffs.get(key, 0.0))
	buffs[key] = 0.0
	return v


## 取出并清空一次性 buff（下个玩法开局调用）
func take_buffs() -> Dictionary:
	var out := {"time": 0.0, "window": 0.0, "hp": 0.0, "capital": 0.0}
	for k in out.keys():
		out[k] = float(buffs.get(k, 0.0))
		buffs[k] = 0.0
	return out


func metric(key: String, value: Variant) -> void:
	metrics[key] = value


## 恋爱页的互动计数（好感走 bonds，这里只记次数与是否见过面）
func romance_bump(id: String, kind: String) -> void:
	var r: Dictionary = romance.get(id, {})
	r[kind] = int(r.get(kind, 0)) + 1
	r["met"] = true
	romance[id] = r
	changed.emit()


func romance_met(id: String) -> bool:
	return bool((romance.get(id, {}) as Dictionary).get("met", false))


## 心愿是否已领过奖励
func wish_claimed(id: String) -> bool:
	return bool(wishes.get(id, false))


## 记下心愿已领奖（奖励本身由心愿页 apply）
func mark_wish(id: String) -> void:
	wishes[id] = true
	changed.emit()


func mark_done(id: String) -> void:
	if not done.has(id):
		done.append(id)
	changed.emit()


func to_dict() -> Dictionary:
	return {
		"version": SaveSystem.SAVE_VERSION,
		"cash": cash, "cha": cha, "phy": phy, "int": intel,
		"bonds": bonds.duplicate(), "items": items.duplicate(),
		"flags": flags.duplicate(), "done": done.duplicate(),
		"day": day, "per": per, "node": node_id, "shot": shot_index,
		"achv": achv.duplicate(), "xp": xp, "endings": endings.duplicate(), "map_pref": map_pref, "metrics": metrics.duplicate(),
		"bag": bag.duplicate(), "volume": volume, "fullscreen": fullscreen,
		"romance": romance.duplicate(),
		"wishes": wishes.duplicate(),
	}


func from_dict(d: Dictionary) -> void:
	cash = int(d.get("cash", 0))
	cha = int(d.get("cha", 0))
	phy = int(d.get("phy", 0))
	intel = int(d.get("int", 0))
	bonds = d.get("bonds", {})
	items = d.get("items", [])
	flags = d.get("flags", [])
	done = d.get("done", [])
	day = int(d.get("day", 1))
	per = int(d.get("per", 0))
	node_id = str(d.get("node", ""))
	shot_index = int(d.get("shot", 0))
	achv = d.get("achv", [])
	endings = d.get("endings", [])
	map_pref = str(d.get("map_pref", "3d"))
	metrics = d.get("metrics", {})
	xp = int(d.get("xp", 0))
	bag = d.get("bag", {})
	volume = float(d.get("volume", 0.8))
	fullscreen = bool(d.get("fullscreen", false))
	romance = d.get("romance", {})
	wishes = d.get("wishes", {})
	changed.emit()

## 当前偏好的地图场景
func map_scene() -> String:
	return "res://scenes/map3d.tscn" if map_pref == "3d" else "res://scenes/map2d.tscn"
