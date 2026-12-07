extends Node
## RPG 运行时状态：五维属性 + 装备槽 + 背包（堆叠 / 新道具标记 / 装备中）
## 属性 = 基础值 + 装备加成；段位由 基础值/上限 的比例查 RPGData.tiers。

signal changed

## 存档里没有 RPG 段时的初始档：数值刻意对齐《重生二》参考截图
const SEED_STATS := { "phy": 524, "int": 632, "cha": 831, "alc": 616, "mor": 47 }
const SEED_EQUIP := { "head": "helm_tactical", "body": "jacket_worn", "hand": "gloves_work", "feet": "shoes_old" }
const SEED_BAG := [
	["helm_tactical", 1], ["jacket_worn", 1], ["gloves_work", 1], ["shoes_old", 1],
	["visor_riot", 1], ["vest_kevlar", 1], ["wrap_hand", 1], ["boots_tactical", 1],
	["shoes_mag", 1], ["glasses_smart", 1], ["suit_tailor", 1], ["exo_gauntlet", 1],
	["notes_insider", 1], ["watch_brand", 1], ["coin_lucky", 1], ["badge_old", 1],
	["moto_used", 1], ["sedan_black", 1], ["sports_mod", 1],
	["drink_energy", 6], ["soup_sober", 3], ["cigarette", 10], ["pill_pain", 2],
	["photo_old", 1], ["keys_ring", 1],
]
## 初始档里打“新”角标的三件
const SEED_NEW := ["exo_gauntlet", "sports_mod", "glasses_smart"]

var base_stats: Dictionary = {}
var equipment: Dictionary = {}
var inventory: Array = []

var _seeded := false
var _last_game: Dictionary = {}


func _ready() -> void:
	seed_defaults()


# ---------------------------------------------------------------- 初始化

func seed_defaults() -> void:
	if _seeded:
		return
	var off := _game_offsets()
	base_stats = {}
	for k in RPGData.stat_order:
		var id := str(k)
		base_stats[id] = clampi(int(SEED_STATS.get(id, 0)) + int(off.get(id, 0)), 0, stat_cap(id))
	equipment = SEED_EQUIP.duplicate(true)
	inventory = []
	for pair in SEED_BAG:
		var id := str(pair[0])
		_add_entry(id, int(pair[1]), SEED_NEW.has(id))
	_last_game = { "phy": int(GameState.phy), "int": int(GameState.intel), "cha": int(GameState.cha) }
	_seeded = true
	changed.emit()


## 剧情侧已经累计的属性值（作为初始档的偏移，避免两套数值互不认识）
func _game_offsets() -> Dictionary:
	if not has_node("/root/GameState"):
		return {}
	return { "phy": int(GameState.phy), "int": int(GameState.intel), "cha": int(GameState.cha) }


func reset() -> void:
	_seeded = false
	_last_game = {}
	seed_defaults()


## 通关剧情侧（GameState 的 phy/intel/cha）增量把数值接进来，避免两套数值各走各的。
## 首次调用只记录基线，不重复累加历史上已经算过的部分。
func sync_game_state() -> void:
	var now := { "phy": int(GameState.phy), "int": int(GameState.intel), "cha": int(GameState.cha) }
	if _last_game.is_empty():
		_last_game = now
		return
	var touched := false
	for k in now.keys():
		var delta: int = int(now[k]) - int(_last_game.get(k, 0))
		if delta != 0:
			base_stats[k] = clampi(int(base_stats.get(k, 0)) + delta, 0, stat_cap(str(k)))
			touched = true
	_last_game = now
	if touched:
		changed.emit()


# ---------------------------------------------------------------- 属性

func stat_cap(id: String) -> int:
	return int(RPGData.stats.get(id, {}).get("cap", 1000))


func stat_base(id: String) -> int:
	return int(base_stats.get(id, 0))


func stat_bonus(id: String) -> int:
	var total := 0
	for slot in equipment.keys():
		var it: Dictionary = RPGData.item(str(equipment[slot]))
		var bonus: Dictionary = it.get("bonus", {})
		total += int(bonus.get(id, 0))
	return total


func stat_total(id: String) -> int:
	return maxi(0, stat_base(id) + stat_bonus(id))


func stat_ratio(id: String) -> float:
	var cap := stat_cap(id)
	if cap <= 0:
		return 0.0
	return clampf(float(stat_total(id)) / float(cap), 0.0, 1.0)


## 返回 {rank, color, ratio}，直接喂给 UI
func stat_rank(id: String) -> Dictionary:
	var ratio := stat_ratio(id)
	var tier: Dictionary = RPGData.tier_for(ratio)
	return {
		"rank": str(tier.get("rank", "-")),
		"color": Color(str(tier.get("color", "#8a93a0"))),
		"ratio": ratio,
	}


func add_stat(id: String, amount: int) -> void:
	base_stats[id] = clampi(stat_base(id) + amount, 0, stat_cap(id))
	changed.emit()


# ---------------------------------------------------------------- 装备

func item_slot(id: String) -> String:
	return str(RPGData.item(id).get("slot", ""))


func is_equipped(id: String) -> bool:
	for slot in equipment.keys():
		if str(equipment[slot]) == id:
			return true
	return false


func equipped_in(slot: String) -> String:
	return str(equipment.get(slot, ""))


## 穿上：物品留在背包里（对应参考图的“已装备”角标），只记录槽位
func equip(id: String) -> bool:
	var it: Dictionary = RPGData.item(id)
	var slot := str(it.get("slot", ""))
	if slot == "" or not RPGData.has_item(id):
		return false
	if count_of(id) <= 0:
		return false
	if equipped_in(slot) == id:
		return true
	equipment[slot] = id
	changed.emit()
	return true


func unequip(slot: String) -> bool:
	var id := equipped_in(slot)
	if id == "":
		return false
	equipment.erase(slot)
	# 防呆：装备是背包里的引用，正常不会缺，缺了就补回背包
	if _find_entry(id) < 0:
		_add_entry(id, 1, false)
	changed.emit()
	return true


# ---------------------------------------------------------------- 背包

func count_of(id: String) -> int:
	var n := 0
	for e in inventory:
		if str(e.get("id", "")) == id:
			n += int(e.get("n", 0))
	return n


func _find_entry(id: String) -> int:
	for i in inventory.size():
		if str(inventory[i].get("id", "")) == id:
			return i
	return -1


func _add_entry(id: String, n: int, mark_new: bool) -> void:
	if not RPGData.has_item(id) or n <= 0:
		return
	var stack_max := int(RPGData.item(id).get("stack", 99))
	var idx := _find_entry(id)
	if idx >= 0 and int(inventory[idx].get("n", 0)) < stack_max:
		inventory[idx]["n"] = int(inventory[idx]["n"]) + n
		if mark_new:
			inventory[idx]["new"] = true
		return
	inventory.append({ "id": id, "n": n, "new": mark_new })


func _consume_one(id: String) -> void:
	var idx := _find_entry(id)
	if idx < 0:
		return
	inventory[idx]["n"] = int(inventory[idx]["n"]) - 1
	if int(inventory[idx]["n"]) <= 0:
		inventory.remove_at(idx)


func add_item(id: String, n: int = 1) -> bool:
	if not RPGData.has_item(id):
		return false
	_add_entry(id, n, true)
	changed.emit()
	return true


func remove_item(id: String, n: int = 1) -> bool:
	if count_of(id) < n:
		return false
	for _i in n:
		_consume_one(id)
	changed.emit()
	return true


## 使用消耗品：效果写回基础属性（道德可以为负增长，夹到 0）
func use_item(id: String) -> bool:
	var it: Dictionary = RPGData.item(id)
	var use: Dictionary = it.get("use", {})
	if use.is_empty() or count_of(id) <= 0:
		return false
	_consume_one(id)
	for k in use.keys():
		base_stats[k] = clampi(stat_base(str(k)) + int(use[k]), 0, stat_cap(str(k)))
	changed.emit()
	return true


func mark_seen(id: String) -> void:
	var idx := _find_entry(id)
	if idx >= 0 and bool(inventory[idx].get("new", false)):
		inventory[idx]["new"] = false
		changed.emit()


## 分类筛选后的背包条目（保持入包顺序）
func entries_in(cid: String) -> Array:
	if cid == "all":
		return inventory.duplicate()
	var out: Array = []
	for e in inventory:
		if str(RPGData.item(str(e.get("id", ""))).get("cat", "other")) == cid:
			out.append(e)
	return out


# ---------------------------------------------------------------- 存档

func to_dict() -> Dictionary:
	return {
		"base": base_stats.duplicate(true),
		"equipment": equipment.duplicate(true),
		"inventory": inventory.duplicate(true),
		"last_game": _last_game.duplicate(true),
	}


func from_dict(d: Dictionary) -> void:
	_seeded = true
	base_stats = {}
	for k in RPGData.stat_order:
		base_stats[str(k)] = int((d.get("base", {}) as Dictionary).get(k, SEED_STATS.get(k, 0)))
	equipment = {}
	var eq: Dictionary = d.get("equipment", {})
	for k in eq.keys():
		if RPGData.has_item(str(eq[k])):
			equipment[str(k)] = str(eq[k])
	inventory = []
	var inv: Array = d.get("inventory", [])
	for e in inv:
		if e is Dictionary and RPGData.has_item(str(e.get("id", ""))):
			inventory.append({
				"id": str(e["id"]),
				"n": int(e.get("n", 1)),
				"new": bool(e.get("new", false)),
			})
	_last_game = (d.get("last_game", {}) as Dictionary).duplicate(true)
	changed.emit()
