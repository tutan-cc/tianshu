extends Node
## 成就系统（对应网页版 ACHV + checkAchv）
## 每 0.5 秒评估一次；解锁写进 GameState.achv 并落盘。

const ACHV := {
	"reborn": {"n": "重生者", "d": "通关序章"},
	"cash40": {"n": "第一桶金预告", "d": "财富达到 40"},
	"charm60": {"n": "万人迷", "d": "总羁绊达到 60"},
	"ko": {"n": "一拳成名", "d": "拳击 QTE 打出完美"},
	"family": {"n": "兄妹同心", "d": "陈果羁绊达到 20"},
	"shark": {"n": "风口猎人", "d": "风口三连问全答对"},
	"bull": {"n": "股神", "d": "六日交易收益 ≥ 80%"},
	"dodge": {"n": "身法", "d": "躲过数据流且未受伤"},
	"audit": {"n": "取证完毕", "d": "线路取证完美"},
	"flash": {"n": "前世之忆", "d": "完整复现记忆序列"},
	"gear": {"n": "武装到牙齿", "d": "持有 3 件以上道具"},
	"deal": {"n": "谈判高手", "d": "一次谈成合同"},
	"brawlWin": {"n": "后巷立威", "d": "打赢老城区的两个人"},
	"mjWin": {"n": "牌桌老千", "d": "在麻将局胡牌"},
	"bfWin": {"n": "早餐店老板", "d": "在早餐店达标"},
	"onedaofu": {"n": "一刀富", "d": "赌石单块净赚 ≥ 80"},
	"slashCombo": {"n": "一刀两断", "d": "切果连击 ≥ 5"},
	"slashAce": {"n": "刀客", "d": "切果单局 ≥ 400 分"},
	"coGhost": {"n": "无声潜行", "d": "办公室潜行 45 秒内通关"},
	"mjStreak3": {"n": "三连庄", "d": "连续三局麻将获胜"},
	"mjRival": {"n": "冤家", "d": "单局麻将输掉两倍以上底分"},
	"mjPayer": {"n": "包赔三家", "d": "被抢杠时由你赔付（杠者承包）"},
	"luAllIntel": {"n": "情报贩子", "d": "获得 5 条牌桌线索"},
}

const ACHV_CATEGORY := {
	"剧情": ["reborn", "cash40", "charm60", "family", "gear", "deal"],
	"节点玩法": ["ko", "dodge", "audit", "flash", "shark", "bull", "brawlWin", "bfWin", "onedaofu", "slashCombo", "slashAce", "coGhost"],
	"麻将": ["mjWin", "mjStreak3", "mjRival", "mjPayer"],
	"探索": ["luAllIntel"],
}

var _t := 0.0


func _ready() -> void:
	# 兼容：GameState 可能先于本节点初始化完成
	await get_tree().process_frame
	_evaluate()


func _process(delta: float) -> void:
	_t += delta
	if _t < 0.5:
		return
	_t = 0.0
	_evaluate()


func _evaluate() -> void:
	if not GameState:
		return
	var m: Dictionary = GameState.metrics
	var total_bond := 0
	for k in GameState.bonds.keys():
		total_bond += int(GameState.bonds[k])

	_unlock_if("reborn", GameState.done.has("intro"))
	_unlock_if("cash40", GameState.cash >= 40)
	_unlock_if("charm60", total_bond >= 60)
	_unlock_if("family", int(GameState.bonds.get("guo", 0)) >= 20)
	_unlock_if("gear", GameState.items.size() >= 3)
	_unlock_if("ko", bool(m.get("qte_perfect", false)))
	_unlock_if("shark", bool(m.get("biz_quiz_win", false)))
	_unlock_if("bull", float(m.get("stock_gain", 0.0)) >= 0.8)
	_unlock_if("dodge", bool(m.get("dodge_perfect", false)))
	_unlock_if("audit", bool(m.get("circuit_perfect", false)))
	_unlock_if("flash", bool(m.get("memory_perfect", false)))
	_unlock_if("deal", bool(m.get("talk_done", false)))
	_unlock_if("brawlWin", bool(m.get("fight_win", false)))
	_unlock_if("mjWin", bool(m.get("mj_win", false)))
	_unlock_if("bfWin", bool(m.get("bf_win", false)))
	_unlock_if("onedaofu", float(m.get("jade_best_stone", 0.0)) >= 80.0)
	_unlock_if("slashCombo", int(m.get("slash_best_combo", 0)) >= 5)
	_unlock_if("slashAce", int(m.get("slash_best_score", 0)) >= 400)
	_unlock_if("coGhost", bool(m.get("co_ghost", false)))
	_unlock_if("luAllIntel", GameState.flags.size() >= 5)
	_unlock_if("mjStreak3", int(m.get("mj_win_streak", 0)) >= 3)
	_unlock_if("mjRival", bool(m.get("mj_big_loss", false)))
	_unlock_if("mjPayer", bool(m.get("mj_payer", false)))


func _unlock_if(id: String, cond: bool) -> void:
	if not cond:
		return
	if GameState.achv.has(id):
		return
	GameState.achv.append(id)
	GameState.add_xp(10)
	if Toast:
		Toast.notify("🏆 成就解锁 · %s" % str(ACHV[id]["n"]))
	if Sfx:
		Sfx.achv()
	print("[achv] 解锁 ", ACHV[id]["n"], "（", ACHV[id]["d"], "）")
	SaveSystem.save_game()


func progress_text() -> String:
	return "%d / %d" % [GameState.achv.size(), ACHV.size()]