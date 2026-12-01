class_name StreetLayout
extends RefCounted
## 样板街数据 —— 出租屋（rent）正对面、道路 x=-24 西侧的那一段街。
##
## 为什么是这一段（布局约束，来自现有场景）：
##   * 道路中心 x=-24，宽 3.0 → 车行道 x ∈ [-25.5, -22.5]
##   * 两侧人行道各约 1.9m：西侧 [-27.4, -25.5]，东侧 [-22.5, -21.0]
##   * 既有车辆沿 x=-25.5 / -22.5 两条车道行驶（_moving_car 的 axis="x" 车道）
##   * 斑马线在 (-24, -8) / (-24, 8) / (-24, 24) 三个路口，必须保持通行
##   * 街区按 16m 网格，每块 9.2m（_filler_block 的 half=4.6），
##     所以一块地只能放「2 间 4.4m 铺面」或「1 栋 8.8m 街角楼」
##
## 立面统一在 x = FRONT_X 上（临街面），楼体向西退到地块里。
## 出租屋 rent 不动：ID / 坐标 (-16, 0) / 剧情入口 / 原程序化楼体全部保留，
## 它就是新旧对比里的「旧」。

const MODEL_DIR := "res://art/models/city/street/"

const FRONT_X := -27.45      # 临街立面（墙体）所在 x
const BASE_Y := 0.10         # = SIDEWALK_H，楼体落在人行道上
const FACE_YAW := 90.0       # glTF 把 Blender 的「正面 -Y」换算成 Godot 的 +Z，
                             # 所以正面朝 +Z；绕 Y 转 +90° 后正面朝 +X（面向街道）
const WALK_X := -25.95       # 西侧人行道中线偏马路一侧：雨棚外挑 1.33m（到 x≈-26.12），
                             # 跟随相机高 3.5m、贴在 -26.4 时会擦进雨棚，所以走线外移

# 6 栋 = 3 个地块。每栋只用一次，不重复。
# depth 必须与 art/models/city/street/manifest.json 里的 depth 一致：
# 它是「原点 → 临街墙面」的距离，用来把墙面对齐到 FRONT_X，
# 不能拿包围盒代替——雨棚/檐口会外挑，会把整栋楼往后推。
const BUILDINGS := [
	{"id": "corner_a", "model": "street_corner_a", "z": -32.0, "depth": 7.40, "plot": Vector2(-32.0, -32.0)},
	{"id": "res_a",    "model": "street_res_a",    "z": -18.2, "depth": 7.00, "plot": Vector2(-32.0, -16.0)},
	{"id": "res_b",    "model": "street_res_b",    "z": -13.8, "depth": 7.20, "plot": Vector2(-32.0, -16.0)},
	{"id": "shop_a",   "model": "street_shop_a",   "z":  -2.2, "depth": 6.20, "plot": Vector2(-32.0, 0.0)},
	{"id": "shop_b",   "model": "street_shop_b",   "z":   2.2, "depth": 6.20, "plot": Vector2(-32.0, 0.0)},
	{"id": "corner_b", "model": "street_corner_b", "z":  32.0, "depth": 7.20, "plot": Vector2(-32.0, 32.0)},
]

# 被样板街占用的地块：原来的自动填充楼 / 唯一模型都必须让位，
# 否则会出现"新楼和旧楼摆在同一位置"的叠模型。
const RESERVED := [
	Vector2(-32.0, -32.0),
	Vector2(-32.0, -16.0),
	Vector2(-32.0, 0.0),
	Vector2(-32.0, 32.0),
]

# 验收用固定机位（同一组参数在改动前后各拍一次，保证可比）
const SHOTS := {
	"street_top":  {"pos": Vector3(2.0, 38.0, 24.0), "look": Vector3(-27.0, 0.0, 0.0), "fov": 48.0},
	"street_face": {"pos": Vector3(-20.20, 1.70, 8.60), "look": Vector3(-27.45, 2.60, -2.40), "fov": 58.0},
	"street_walk": {"pos": Vector3(-24.00, 1.70, 20.00), "look": Vector3(-24.00, 1.60, -12.00), "fov": 70.0},
	"rent_close":  {"pos": Vector3(-19.60, 2.40, 8.40), "look": Vector3(-16.00, 2.60, 0.00), "fov": 55.0},
}


static func is_reserved(cx: float, cz: float) -> bool:
	for p in RESERVED:
		if absf(p.x - cx) < 0.5 and absf(p.y - cz) < 0.5:
			return true
	return false
