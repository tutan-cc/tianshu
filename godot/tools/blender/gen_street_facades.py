"""天枢 · 重生 —— 样板街立面生成器（Blender 4.5 / 无第三方依赖）

生成 3 套可组合立面系统，导出 6 栋可复用建筑：

  A 老住宅   street_res_a / street_res_b   （砖/抹灰、层间腰线、阳台、女儿墙、屋顶水箱）
  B 底层商铺 street_shop_a / street_shop_b （底层大玻璃 + 斜雨棚 + 店招带 + 上层住宅窗）
  C 街角楼   street_corner_a / street_corner_b （石砌勒脚、转角壁柱、重檐口、层高更大）

统一约定（Godot 侧按此接线，不要再猜）：
  * 朝向：正面朝 Blender **-Y**，经 glTF 换算后即 Godot **+Z**；宽度沿 X，进深沿 Y
    （Godot 里绕 Y 转 +90° 后正面朝 +X，正好面对街道东侧的马路）
  * 原点：占地中心、地面 z=0（导出后 min Y = 0）
  * 尺寸：单位米，宽度为 4.4 的整数倍，进深 6.2~7.4，层高 3.0~3.9
  * UV：世界尺度投影，1 UV 单位 = 2 米（Godot 侧 uv1_scale = 1.0 即可对齐）
  * 材质：只写名字里的语义（wall_brick / glass / trim ...），不带贴图；
    Godot 侧把名字映射回 art/textures 里已有的贴图，保证和旧城同色系
  * 随机：每栋一个固定 seed，重复运行输出逐字节一致

用法：
  blender.exe -b -P tools/blender/gen_street_facades.py -- --out art/models/city/street
  可选：--render  额外渲一张六栋对照图 street_sheet.png
"""

import bpy
import math
import os
import sys
import json
import random
from mathutils import Vector

# ── 材质表（名称 → 预览用颜色）────────────────────────────────
MATS = {
    "wall_brick":    (0.46, 0.28, 0.24, 1.0),
    "wall_plaster":  (0.82, 0.78, 0.68, 1.0),
    "wall_stone":    (0.64, 0.62, 0.56, 1.0),
    "wall_concrete": (0.58, 0.58, 0.56, 1.0),
    "trim":          (0.90, 0.88, 0.82, 1.0),
    "roof":          (0.23, 0.24, 0.26, 1.0),
    "glass":         (0.15, 0.21, 0.24, 1.0),
    "shop_glass":    (0.13, 0.19, 0.21, 1.0),
    "metal":         (0.34, 0.36, 0.38, 1.0),
    "wood":          (0.35, 0.23, 0.15, 1.0),
    "sign":          (0.09, 0.10, 0.12, 1.0),
    "awning_a":      (0.62, 0.26, 0.24, 1.0),
    "awning_b":      (0.20, 0.42, 0.40, 1.0),
    "awning_c":      (0.72, 0.58, 0.26, 1.0),
}

TILE = 2.0          # 1 UV 单位 = 2 米
GROUND = 0.0        # 地平线


# ── 几何构建 ────────────────────────────────────────────────
class Builder:
    """把盒子/圆柱堆进一个 mesh，逐面写材质索引与世界尺度 UV。"""

    def __init__(self):
        self.verts = []
        self.faces = []          # (i0, i1, i2, i3)
        self.face_mat = []       # 与 faces 同序
        self.mat_names = []      # 按首次出现排序

    def _mi(self, name):
        if name not in MATS:
            raise KeyError("unknown material: " + name)
        if name not in self.mat_names:
            self.mat_names.append(name)
        return self.mat_names.index(name)

    def _quad(self, p0, p1, p2, p3, mat, outward):
        p0, p1, p2, p3 = (Vector(v) for v in (p0, p1, p2, p3))
        out = Vector(outward)
        n = (p1 - p0).cross(p2 - p0)
        if n.length < 1e-9:                     # 退化面：跳过，别写进 mesh
            return
        if n.dot(out) < 0.0:
            p1, p3 = p3, p1
        base = len(self.verts)
        self.verts.extend([tuple(p0), tuple(p1), tuple(p2), tuple(p3)])
        self.faces.append((base, base + 1, base + 2, base + 3))
        self.face_mat.append(self._mi(mat))

    def box(self, cx, cy, cz, sx, sy, sz, mat, rot=0.0):
        """中心点 + 尺寸；rot 为绕 Z 的弧度。"""
        hx, hy, hz = sx * 0.5, sy * 0.5, sz * 0.5
        c, s = math.cos(rot), math.sin(rot)

        def T(x, y, z):
            x, y = x * c - y * s, x * s + y * c
            return (cx + x, cy + y, cz + z)

        def R(x, y):
            return (x * c - y * s, x * s + y * c, 0.0)

        v = [T(-hx, -hy, -hz), T(hx, -hy, -hz), T(hx, hy, -hz), T(-hx, hy, -hz),
             T(-hx, -hy, hz), T(hx, -hy, hz), T(hx, hy, hz), T(-hx, hy, hz)]
        self._quad(v[0], v[3], v[2], v[1], mat, (0.0, 0.0, -1.0))   # 底
        self._quad(v[4], v[5], v[6], v[7], mat, (0.0, 0.0, 1.0))    # 顶
        self._quad(v[0], v[1], v[5], v[4], mat, R(0, -1))           # -Y 正面
        self._quad(v[3], v[7], v[6], v[2], mat, R(0, 1))            # +Y 背面
        self._quad(v[0], v[4], v[7], v[3], mat, R(-1, 0))           # -X
        self._quad(v[1], v[2], v[6], v[5], mat, R(1, 0))            # +X

    def box_base(self, cx, cy, z0, sx, sy, sz, mat, rot=0.0):
        """以底面 z0 定位。"""
        self.box(cx, cy, z0 + sz * 0.5, sx, sy, sz, mat, rot)

    def cyl(self, cx, cy, cz, r, h, mat, seg=10):
        ring_b, ring_t = [], []
        for i in range(seg):
            a = 2.0 * math.pi * i / seg
            ring_b.append((cx + r * math.cos(a), cy + r * math.sin(a), cz - h * 0.5))
            ring_t.append((cx + r * math.cos(a), cy + r * math.sin(a), cz + h * 0.5))
        for i in range(seg):
            j = (i + 1) % seg
            ax, ay = math.cos(2.0 * math.pi * (i + 0.5) / seg), math.sin(2.0 * math.pi * (i + 0.5) / seg)
            self._quad(ring_b[i], ring_b[j], ring_t[j], ring_t[i], mat, (ax, ay, 0.0))
        # 顶盖 / 底盖
        base = len(self.verts)
        for p in ring_t:
            self.verts.append(p)
        self.faces.append(tuple(range(base, base + seg)))
        self.face_mat.append(self._mi(mat))
        base = len(self.verts)
        for p in reversed(ring_b):
            self.verts.append(p)
        self.faces.append(tuple(range(base, base + seg)))
        self.face_mat.append(self._mi(mat))

    # ── 导出 ──────────────────────────────────────────────
    def to_mesh(self, name):
        me = bpy.data.meshes.new(name)
        me.from_pydata(self.verts, [], self.faces)
        me.update()
        if len(me.polygons) != len(self.faces):
            raise RuntimeError("面数不一致：%d vs %d（避免材质索引错位）"
                               % (len(me.polygons), len(self.faces)))
        for nm in self.mat_names:
            me.materials.append(_material(nm))
        for poly, midx in zip(me.polygons, self.face_mat):
            poly.material_index = midx
            poly.use_smooth = False
        uv = me.uv_layers.new(name="UVMap")
        for poly in me.polygons:
            nrm = poly.normal
            axis = max(range(3), key=lambda i: abs(nrm[i]))
            for li in poly.loop_indices:
                co = me.vertices[me.loops[li].vertex_index].co
                if axis == 0:
                    u, w = co.y, co.z
                elif axis == 1:
                    u, w = co.x, co.z
                else:
                    u, w = co.x, co.y
                uv.data[li].uv = (u / TILE, w / TILE)
        return me


_STORE = {}


def _material(name):
    if name in _STORE:
        return _STORE[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    col = MATS[name]
    if bsdf is not None:
        bsdf.inputs["Base Color"].default_value = col
        rough = 0.55 if name.startswith("glass") or name.startswith("shop_glass") else 0.85
        bsdf.inputs["Roughness"].default_value = rough
        if name.startswith("glass") or name.startswith("shop_glass"):
            bsdf.inputs["Metallic"].default_value = 0.35
    m.diffuse_color = col
    _STORE[name] = m
    return m


# ── 通用构件 ───────────────────────────────────────────────
def window(b, x, y, zc, ww, wh, mat="glass", frame="trim", depth=0.06, shed=False):
    """朝 -Y 的窗：玻璃 + 窗台 + 过梁 + 可选窗套。"""
    b.box(x, y - 0.012, zc, ww, 0.05, wh, mat)
    b.box(x, y - 0.05, zc - wh * 0.5 - 0.05, ww + 0.26, 0.14, 0.10, frame)   # 窗台
    b.box(x, y - 0.04, zc + wh * 0.5 + 0.06, ww + 0.22, 0.12, 0.10, frame)   # 过梁
    if shed:
        b.box(x, y - 0.07, zc, 0.10, 0.06, wh + 0.10, frame)                 # 中挺
        b.box(x, y - 0.055, zc + wh * 0.12, ww, 0.04, 0.045, frame)          # 横挺


def side_window(b, sx, y, zc, ww, wh, mat="glass", frame="trim"):
    """朝 ±X 的侧窗（街角楼两侧也能看）。"""
    b.box(sx - 0.012 * (1 if sx > 0 else -1), y, zc, 0.05, ww, wh, mat)
    b.box(sx - 0.05 * (1 if sx > 0 else -1), y, zc - wh * 0.5 - 0.05, 0.14, ww + 0.26, 0.10, frame)


def balcony(b, x, zf, ww, depth_out=0.85):
    """朝 -Y 的挑阳台：板 + 三根栏杆 + 立柱。"""
    y0 = zf - 0.10
    b.box(x, y0 - depth_out * 0.5, zf + 0.10, ww + 0.60, depth_out, 0.10, "trim")
    yy = y0 - depth_out + 0.06
    for k in range(3):
        b.box(x, yy, zf + 0.30 + k * 0.24, ww + 0.60, 0.045, 0.045, "metal")
    for k in range(5):
        px = x - (ww + 0.60) * 0.5 + (ww + 0.60) * k / 4.0
        b.box(px, yy, zf + 0.30, 0.05, 0.05, 0.78, "metal")
    # 两侧封边
    for s in (-1, 1):
        b.box(x + s * (ww + 0.60) * 0.5, yy + depth_out * 0.25, zf + 0.56,
              0.05, depth_out * 0.55, 0.05, "metal")


def parapet(b, W, D, ztop, h=0.45, t=0.18, mat="trim"):
    b.box(0, -D * 0.5 + t * 0.5, ztop + h * 0.5, W, t, h, mat)
    b.box(0, D * 0.5 - t * 0.5, ztop + h * 0.5, W, t, h, mat)
    b.box(-W * 0.5 + t * 0.5, 0, ztop + h * 0.5, t, D - t * 2, h, mat)
    b.box(W * 0.5 - t * 0.5, 0, ztop + h * 0.5, t, D - t * 2, h, mat)


def cornice(b, W, D, z, heavy=1.0):
    b.box(0, 0, z + 0.09 * heavy, W + 0.24 * heavy, D + 0.24 * heavy, 0.18 * heavy, "trim")
    b.box(0, 0, z + 0.24 * heavy, W + 0.14 * heavy, D + 0.14 * heavy, 0.12 * heavy, "trim")


# ── A 老住宅 ───────────────────────────────────────────────
def sys_residence(b, W, D, floors, seed, wall="wall_brick"):
    rng = random.Random(seed)          # 固定种子 → 同一 seed 逐字节复现
    hg, hu = 3.30, 3.00
    H = hg + hu * (floors - 1)
    b.box(0, 0, GROUND + H * 0.5, W, D, H, wall)
    b.box(0, 0, GROUND + 0.34, W + 0.18, D + 0.18, 0.68, "wall_stone")     # 勒脚

    # 层间腰线
    for f in range(1, floors):
        z = GROUND + hg + hu * (f - 1)
        b.box(0, 0, z, W + 0.12, D + 0.12, 0.16, "trim")

    bays = max(2, int(round((W - 0.7) / 1.30)))
    bw = (W - 0.7) / bays
    door_bay = rng.randrange(bays)            # 门开在哪一开间：seed 决定
    bal_every = rng.choice([3, 4, 4, 5])      # 阳台疏密：seed 决定

    for f in range(floors):
        zbase = GROUND + (hg if f >= 1 else 0.0) + hu * max(0, f - 1)
        if f == 0:
            zc = zbase + 1.90
        else:
            zc = zbase + 1.55
        for i in range(bays):
            xc = -W * 0.5 + 0.35 + bw * (i + 0.5)
            if f == 0:
                # 底层：一开间开门，其余开窗
                if i == door_bay:
                    b.box(xc, -D * 0.5 - 0.02, GROUND + 1.15, 1.12, 0.10, 2.30, "wood")
                    b.box(xc, -D * 0.5 - 0.10, GROUND + 2.34, 1.34, 0.16, 0.12, "trim")
                    for st in range(2):                                   # 门前台阶
                        b.box(xc, -D * 0.5 - 0.10 - 0.16 * (st + 1), GROUND + 0.05 + st * 0.09,
                              1.30 - st * 0.16, 0.32, 0.10 + st * 0.09, "wall_stone")
                    continue
                ww = min(1.02, bw * 0.62)
                b.box(xc, -D * 0.5 - 0.02, GROUND + 1.75, ww, 0.05, 1.30, "glass")
                b.box(xc, -D * 0.5 - 0.06, GROUND + 1.06, ww + 0.24, 0.16, 0.12, "trim")
            else:
                ww = min(1.00, bw * 0.60)
                wh = 1.45
                window(b, xc, -D * 0.5, zc, ww, wh, shed=(seed + i + f) % 3 == 0)
                if (i * 3 + f) % bal_every == 0 and f >= 2:
                    balcony(b, xc, zc - wh * 0.5, ww)

    # 屋顶：女儿墙 + 水箱 + 楼梯间（组合由 seed 决定）
    cornice(b, W, D, GROUND + H, 1.0)
    parapet(b, W + 0.20, D + 0.20, GROUND + H + 0.30)
    if rng.random() < 0.5:
        b.box(W * 0.18, D * 0.12, GROUND + H + 0.90, 1.20, 1.20, 1.20, "trim")     # 楼梯间
        b.cyl(-W * 0.20, -D * 0.10, GROUND + H + 0.80, 0.52, 1.10, "metal", 10)    # 水箱
    else:
        b.cyl(W * 0.10, D * 0.16, GROUND + H + 0.86, 0.62, 1.20, "metal", 10)
        b.box(-W * 0.16, -D * 0.14, GROUND + H + 0.40, 0.90, 0.90, 0.22, "roof")
    for n in range(rng.choice([1, 2, 2, 3])):
        ax = W * (0.30 - 0.42 * n)
        b.box(ax, -D * 0.5 - 0.12, GROUND + hg + 0.62, 0.34, 0.22, 0.26, "metal")
    return H + 1.20


# ── B 底层商铺 ─────────────────────────────────────────────
def sys_shop(b, W, D, seed, wall="wall_plaster", awning="awning_a"):
    rng = random.Random(seed)
    hg, hu = 3.50, 3.00
    H = hg + hu
    b.box(0, 0, GROUND + H * 0.5, W, D, H, wall)
    b.box(0, 0, GROUND + 0.22, W + 0.10, D + 0.10, 0.44, "wall_stone")

    # 底层店面：墙面是实心的，所以玻璃必须压在墙面前方（y 更负），
    # 再用外凸的门头 / 下槛 / 竖挺围出"内凹"的错觉。
    yf = -D * 0.5
    gw = W - 0.72
    b.box(0, yf - 0.012, GROUND + 1.52, gw, 0.06, 2.05, "shop_glass")
    b.box(0, yf - 0.070, GROUND + 2.62, gw + 0.18, 0.18, 0.20, "wood")     # 门头横梁
    b.box(0, yf - 0.070, GROUND + 0.40, gw + 0.18, 0.18, 0.18, "wood")     # 下槛
    for k in range(1, 3):                                                   # 竖挺
        b.box(-gw * 0.5 + gw * k / 3.0, yf - 0.055, GROUND + 1.52, 0.10, 0.14, 2.05, "wood")
    # 店门（偏一侧）：门扇压在最前，金属只做把手，别再拿金属板罩住木门
    door_side = rng.choice([-1.0, 1.0])        # 门在左还是右：seed 决定
    dx = W * 0.26 * door_side
    b.box(dx, yf - 0.055, GROUND + 1.15, 0.98, 0.10, 2.24, "wood")
    b.box(dx, yf - 0.045, GROUND + 2.34, 1.14, 0.10, 0.16, "wood")
    b.box(dx, yf - 0.115, GROUND + 1.58, 0.07, 0.06, 0.24, "metal")

    # 斜雨棚：三段台阶逼近坡度（外挑由 seed 微调，下倾约 16°）
    aw_depth = 0.92 + rng.random() * 0.28
    for k in range(3):
        b.box(0, yf - 0.26 * aw_depth - 0.42 * k, GROUND + 2.98 - 0.13 * k,
              W - 0.30, 0.46, 0.06, awning)
    # 店招：彩色底板 + 内嵌深色牌面（不写字，避免和剧情设定冲突）
    sign_h = 0.50 + rng.random() * 0.10
    b.box(0, yf - 0.05, GROUND + 3.28, W - 0.36, 0.10, sign_h, awning)
    b.box(0, yf - 0.115, GROUND + 3.28, W - 0.48, 0.05, sign_h - 0.18, "sign")

    # 上层：两扇窗 + 一处小阳台
    n = max(1, int((W - 0.6) / 1.6))
    for i in range(n):
        xc = -W * 0.5 + (W / n) * (i + 0.5)
        window(b, xc, -D * 0.5, GROUND + hg + 1.45, min(1.00, (W / n) * 0.62), 1.35,
               shed=(seed + i) % 2 == 0)
    if n >= 2:
        balcony(b, -W * 0.5 + (W / n) * 0.5, GROUND + hg + 0.72, 0.90, 0.70)

    cornice(b, W, D, GROUND + H, 0.9)
    parapet(b, W + 0.16, D + 0.16, GROUND + H + 0.24, 0.40, 0.16)
    b.box(W * 0.24, D * 0.20, GROUND + H + 0.55, 0.90, 0.90, 0.55, "metal")   # 压缩机
    return H + 0.80


# ── C 街角楼 ───────────────────────────────────────────────
def sys_corner(b, W, D, floors, seed, wall="wall_stone"):
    rng = random.Random(seed)
    hg, hu = 3.90, 3.20
    H = hg + hu * (floors - 1)
    b.box(0, 0, GROUND + H * 0.5, W, D, H, wall)

    # 石砌勒脚：横向条石，层数由 seed 决定
    for k in range(rng.choice([2, 3, 3])):
        b.box(0, 0, GROUND + 0.28 + k * 0.30, W + 0.20 - k * 0.05, D + 0.20 - k * 0.05,
              0.26, "wall_concrete")

    # 转角壁柱（两端通高），宽度由 seed 微调
    pier = 0.66 + rng.random() * 0.14
    for s in (-1, 1):
        b.box(s * (W * 0.5 - pier * 0.55), 0, GROUND + H * 0.5, pier, D + 0.16, H, "wall_concrete")
        b.box(s * (W * 0.5 - pier * 0.55), -D * 0.5 - 0.06, GROUND + H * 0.5, pier + 0.10, 0.14, H, "trim")

    # 底层大橱窗：同样压到墙面前方，再围一圈外凸窗套
    inner = W - pier * 2.2
    yf = -D * 0.5
    for i, xc in enumerate((-inner * 0.25, inner * 0.25)):
        b.box(xc, yf - 0.050, GROUND + 1.62, inner * 0.46, 0.14, 2.42, "wall_concrete")  # 窗套
        b.box(xc, yf - 0.012, GROUND + 1.62, inner * 0.40, 0.06, 2.24, "shop_glass")
        b.box(xc, yf - 0.100, GROUND + 2.86, inner * 0.50, 0.20, 0.20, "trim")          # 上过梁
        b.box(xc, yf - 0.100, GROUND + 0.38, inner * 0.50, 0.20, 0.18, "wall_concrete") # 窗下坎

    # 一层顶重檐口（这条线是"街角楼"的识别特征）
    b.box(0, 0, GROUND + hg + 0.10, W + 0.34, D + 0.34, 0.26, "trim")
    b.box(0, 0, GROUND + hg + 0.32, W + 0.22, D + 0.22, 0.16, "trim")

    bays = max(2, int(round((W - 1.6) / 1.45)))
    bw = (W - 1.6) / bays
    for f in range(1, floors):
        zbase = GROUND + hg + hu * (f - 1)
        zc = zbase + 1.60
        for i in range(bays):
            xc = -W * 0.5 + 0.80 + bw * (i + 0.5)
            window(b, xc, -D * 0.5, zc, min(1.05, bw * 0.62), 1.55,
                   frame="wall_concrete", shed=(seed + i + f) % 2 == 0)
        # 侧窗（转角可见）
        for s in (-1, 1):
            side_window(b, s * (W * 0.5 + 0.01), 0.0, zc, 1.10, 1.45)

    cornice(b, W, D, GROUND + H, 1.15)
    b.box(0, 0, GROUND + H + 0.34, W + 0.10, D + 0.10, 0.14, "trim")
    parapet(b, W + 0.22, D + 0.22, GROUND + H + 0.44, 0.50, 0.20)
    b.box(-W * 0.22, D * 0.18, GROUND + H + 0.95, 1.60, 1.30, 0.90, "trim")
    return H + 1.45


# ── 六栋样板 ───────────────────────────────────────────────
SPECS = [
    dict(name="street_res_a",    sys="A", W=4.40, D=7.00, floors=4, seed=1101,
         wall="wall_brick",   awning=None,         note="老住宅 · 砖 · 4 层 · 带阳台"),
    dict(name="street_res_b",    sys="A", W=4.40, D=7.20, floors=5, seed=1102,
         wall="wall_plaster", awning=None,         note="老住宅 · 抹灰 · 5 层 · 窄开间高瘦"),
    dict(name="street_shop_a",   sys="B", W=4.40, D=6.20, floors=2, seed=2201,
         wall="wall_plaster", awning="awning_a",   note="底层商铺 · 红雨棚"),
    dict(name="street_shop_b",   sys="B", W=4.40, D=6.20, floors=2, seed=2202,
         wall="wall_concrete", awning="awning_b",  note="底层商铺 · 青雨棚"),
    dict(name="street_corner_a", sys="C", W=8.80, D=7.40, floors=3, seed=3301,
         wall="wall_stone",   awning=None,         note="街角楼 · 石 · 3 层"),
    dict(name="street_corner_b", sys="C", W=8.80, D=7.20, floors=4, seed=3302,
         wall="wall_concrete", awning=None,        note="街角楼 · 混凝土 · 4 层"),
]


def build_one(spec):
    b = Builder()
    if spec["sys"] == "A":
        top = sys_residence(b, spec["W"], spec["D"], spec["floors"], spec["seed"], spec["wall"])
    elif spec["sys"] == "B":
        top = sys_shop(b, spec["W"], spec["D"], spec["seed"], spec["wall"], spec["awning"] or "awning_a")
    else:
        top = sys_corner(b, spec["W"], spec["D"], spec["floors"], spec["seed"], spec["wall"])
    me = b.to_mesh(spec["name"])
    ob = bpy.data.objects.new(spec["name"], me)
    bpy.context.scene.collection.objects.link(ob)
    return ob, top


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out_dir = None
    do_render = False
    for i, a in enumerate(argv):
        if a == "--out" and i + 1 < len(argv):
            out_dir = argv[i + 1]
        if a == "--render":
            do_render = True
    if out_dir is None:
        out_dir = os.path.join(os.path.dirname(os.path.abspath(__file__)),
                               "..", "..", "art", "models", "city", "street")
    out_dir = os.path.abspath(out_dir)
    os.makedirs(out_dir, exist_ok=True)

    # 清空场景
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _STORE.clear()

    manifest = []
    for spec in SPECS:
        ob, top = build_one(spec)
        me = ob.data
        tris = sum(len(p.vertices) - 2 for p in me.polygons)
        path = os.path.join(out_dir, spec["name"] + ".glb")
        for o in bpy.context.scene.objects:
            o.select_set(False)
        ob.select_set(True)
        bpy.context.view_layer.objects.active = ob
        bpy.ops.export_scene.gltf(
            filepath=path,
            export_format="GLB",
            use_selection=True,
            export_apply=True,
            export_yup=True,
            export_materials="EXPORT",
            export_normals=True,
            export_texcoords=True,
            export_cameras=False,
            export_lights=False,
            export_extras=False,
        )
        manifest.append(dict(
            name=spec["name"], file=spec["name"] + ".glb", system=spec["sys"],
            note=spec["note"], floors=spec["floors"], seed=spec["seed"],
            width=round(spec["W"], 3), depth=round(spec["D"], 3),
            height=round(top, 3), tris=tris, verts=len(me.vertices),
            front="+Z", ground=0.0, uv_meters=TILE,
            materials=list(dict.fromkeys([m.name for m in me.materials])),
            bytes=os.path.getsize(path),
        ))
        print("[glb] %-18s tris=%-6d verts=%-6d h=%.2f  %s"
              % (spec["name"], tris, len(me.vertices), top, os.path.basename(path)))

    # 可继续编辑的 .blend（含全部六栋，便于在 Blender 里改立面）
    blend_path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "street_facades.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print("[blend] " + blend_path)

    with open(os.path.join(out_dir, "manifest.json"), "w", encoding="utf-8") as f:
        json.dump(manifest, f, ensure_ascii=False, indent=2)
    print("[manifest] %d 栋 -> %s" % (len(manifest), out_dir))

    if do_render:
        render_sheet(out_dir)


def render_sheet(out_dir):
    """一张六栋并排的对照图，只用于交付说明。"""
    from mathutils import Vector
    scene = bpy.context.scene
    # 摆成一条街：按高度从低到高，间距 11.5m
    objs = sorted([o for o in scene.objects if o.type == "MESH"], key=lambda o: o.name)
    x = 0.0
    for ob in objs:
        ob.location = (x, 0.0, 0.0)
        x += 11.5
    span = x
    cx = span * 0.5 - 5.75
    # 地面
    bpy.ops.mesh.primitive_plane_add(size=300, location=(cx, 0, -0.01))
    ground = bpy.context.object
    gm = bpy.data.materials.new("ground")
    gm.use_nodes = True
    gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.34, 0.34, 0.33, 1)
    ground.data.materials.append(gm)
    # 光
    bpy.ops.object.light_add(type="SUN", location=(0, -60, 80))
    sun = bpy.context.object
    sun.data.energy = 3.2
    sun.rotation_euler = (math.radians(48), 0, math.radians(26))
    bpy.ops.object.light_add(type="SUN", location=(0, 60, 40))
    fill = bpy.context.object
    fill.data.energy = 1.1
    fill.rotation_euler = (math.radians(-64), 0, math.radians(198))
    # 相机：看向街面中心，35mm 框住整排
    target = Vector((cx, 0.0, 8.0))
    loc = Vector((cx - 6.0, -96.0, 30.0))
    bpy.ops.object.camera_add(location=loc)
    cam = bpy.context.object
    cam.data.lens = 35
    cam.rotation_euler = (target - loc).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 32
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 1600
    scene.render.resolution_y = 700
    scene.render.film_transparent = False
    scene.render.filepath = os.path.join(out_dir, "street_sheet.png")
    bpy.ops.render.render(write_still=True)
    print("[render] " + scene.render.filepath)


main()
