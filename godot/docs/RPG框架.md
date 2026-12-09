# RPG 基础框架（属性 / 装备 / 道具）

分支 `jiali-rpg` 新增。参考《重生二》装备页的三栏布局：左属性、中人形装备槽、右道具格。
属性图标与中央人物立绘来自 MiniMax-H3-Image（`art/rpg/stats/*.png`、`art/rpg/paperdoll.png`）。

## 三块内容怎么分工

| 层 | 文件 | 职责 |
|---|---|---|
| 静态数据 | `data/rpg.json` | 五维属性定义、段位阈值、装备槽、物品分类、物品表 |
| 数据访问 | `scripts/rpg_data.gd`（autoload `RPGData`） | 读 JSON、查物品/槽位/分类、段位换算、稀有度配色 |
| 运行时状态 | `scripts/rpg.gd`（autoload `RPG`） | 基础属性、装备槽引用、背包堆叠、新道具标记、存读档 |
| 界面 | `scripts/character.gd` + `scenes/character.tscn` | 只负责画和转发操作 |

原则：界面不存数据，改数值只走 `RPG`；新增物品只改 `data/rpg.json`，不用碰代码。

## 属性系统

五维：体能 `phy` / 智慧 `int` / 魅力 `cha` / 酒量 `alc` / 道德 `mor`。

- 每维在 JSON 里有 `cap`（上限）、`color`、`d`（说明）、`icon`。
- **总值 = 基础值 + 装备加成**：`RPG.stat_total(id)` = `stat_base` + `stat_bonus`。
- **段位**按 `总值 / cap` 的比例查 `tiers`（SSS / SS / S / A / B / C / D），阈值可改。
  段位仍保留在数据层（`RPG.stat_rank()`）供后续玩法用，但界面不再显示字母。
- 界面用一根柔和的电量式长条（统一灰绿 `C_BAR`）画这个比例，长条后面跟数值，不按属性分色。
- 剧情侧（`GameState.phy / intel / cha`）的增量通过 `RPG.sync_game_state()` 合并进基础值，避免两套数值互不认识。

示例（初始档刻意对齐参考截图）：体能 524 + 装备 43 = 567 / 950 → SSS。

## 装备系统

- 六个槽：`head` 头部 / `body` 衣服 / `hand` 手部 / `feet` 鞋子 / `acc` 配饰 / `vehicle` 载具。
- 物品表里 `slot` 非空的就能装备；`rarity` 1~5 决定边框与名称配色。
- **装备是背包里的引用**：物品仍留在背包、格子右下角显示「已装备」（对应参考图），不复制、不吞掉。
- `RPG.equip(id)` / `RPG.unequip(slot)`，每次变更都 `changed.emit()`，界面整体重刷。
- 同槽只能有一件；换装即覆盖引用，旧件自然回到未装备状态。

## 物品系统

- 分类：全部 / 头部 / 衣服 / 手部 / 配饰 / 鞋子 / 载具 / 消耗品 / 其他。
- 背包是 `[{id, n, new}]` 数组，按 `stack` 上限堆叠：先填满已有堆叠，超出部分拆成新堆叠（单堆永远不超过 `stack`）。
- 消耗品用 `use` 字段写效果（如 `{"phy": 25}`），`RPG.use_item(id)` 扣 1 件并写回基础属性（夹在 0~cap）。
- `new` 标记在第一次点开该道具时清除（`RPG.mark_seen`）。
- 常用接口：`add_item` / `remove_item` / `count_of` / `is_equipped` / `entries_in(cat)`；数量 ≤ 0 的调用一律返回 `false` 且不改状态。

## 存档

`SaveSystem` 的 `SAVE_VERSION` 升到 **2**，在原有存档里多写一段 `"rpg"`：

```json
{ "cash": 15, "...": "...", "rpg": { "base": {...}, "equipment": {...}, "inventory": [...], "last_game": {...} } }
```

旧档（v1）没有 `rpg` 段时用初始档兜底，不会读坏。

读档时会校验（`RPG.from_dict`）：槽位必须是声明过的、物品的 `slot` 必须与槽位键一致、装备引用的物品必须在背包里；
背包里 `n <= 0` 的条目丢弃、超过 `stack` 的按上限拆开、未知物品丢弃。合法存档的行为与写入时完全一致。

## 界面操作

- 左栏看属性与段位；中栏点装备槽 → 弹出该件的道具卡。
- **点背包里的装备 ＝ 直接穿上**（自动替换同槽，弹一条 toast，卡片立刻变成「卸下」）。
- 已装备的物品点一下只会弹卡，不会误脱；脱下要点卡片里的 `卸下`。
- 消耗品点一下只弹卡，再点 `使用` 才生效。
- 悬停格子只见信息、不带按钮；点一下才钉住并出现按钮。
- **换装对比**：未装备的可装备物品，卡片里会写「换上后 · 替换 XXX」以及各属性的增减（绿色升、红色降）；已装备或不可装备的不显示。
- **属性说明条**：左栏底部固定一条，鼠标放到某个属性上就显示它的说明与构成（`基础 524 ＋ 装备 43 ＝ 567 ／ 上限 950`），不会盖住别的内容。
- 顶栏 `地图` 回地图场景，`联系人` 进联系人页，其它页签当前提示未接入。

## 自检与截图

```powershell
$godot = "C:\Users\50335\Downloads\Godot_v4.7.2-stable_win64_console.exe"
# 逻辑自检（无窗口，PASS/FAIL 决定退出码）
$env:TIANSHU_RPG_TEST="1"; & $godot --path . --headless res://scenes/character.tscn
# 界面截图：默认钉住一件已装备物品；下面两个环境变量可以换内容
$env:TIANSHU_SHOT="D:\tmp\rpg.png"; & $godot --path . res://scenes/character.tscn
$env:TIANSHU_SHOT="D:\tmp\tip.png"; $env:TIANSHU_SHOT_TIP="phy"   # 模拟悬停在某个属性上
$env:TIANSHU_SHOT="D:\tmp\card.png"; $env:TIANSHU_SHOT_CARD="exo_gauntlet"   # 只钉卡片、不触发穿戴
```

模型图片来自 MiniMax-H3-Image 文生图，存放 `art/rpg/items/*.png`（256×256）。
图标缺失时界面自动回退成「稀有度色块 + 物品首字」，不会报错。

## 加一件新装备/道具

1. 在 `data/rpg.json` 的 `items` 里加一条：`n / cat / slot / rarity / d / bonus`（消耗品用 `use`）。
2. 放一张图到 `art/rpg/items/<id>.png`，把 `icon` 指向它（不放也行，会自动回退）。
3. 想让它进初始背包，加到 `scripts/rpg.gd` 的 `SEED_BAG`。
