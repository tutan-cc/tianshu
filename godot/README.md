# 天枢原型 · Godot 迁移版

本目录是《天枢原型》从 Web 版迁移到 **Godot 4.7** 的工程源码（分支 `feat/godot-port`）。

## 运行方式

1. 用 Godot 4.7.x 打开本目录（`project.godot` 所在目录）
2. 首次打开会导入资源，等进度完成
3. 主场景：`res://scenes/main.tscn`
   - `res://scenes/map3d.tscn`：3D 滨河街区（6×6 街区）
   - `res://scenes/breakfast.tscn`：早餐店小游戏

## 本次 PR 包含

- `scripts/`：全部 GDScript（`map3d.gd` 街区生成、`breakfast.gd` 早餐店、`street_layout.gd` 街道布局等）
- `scenes/`：主场景、3D 地图、早餐店等
- `data/`、`tools/`：数据配置与验收/诊断脚本
- `art/**/*.png|jpg`：贴图（<=2MB）

## 未包含（体积原因）

以下大体积二进制未随本 PR 提交，需要时请向作者索取或走 Git LFS：

- `art/models/**/*.glb|fbx`（单个最大 158MB）
- `assets/video/*.ogv`
- `.godot/` 导入缓存

缺失这些资源时编辑器可以打开工程、阅读代码，但 3D 场景里的模型会显示为空。

## 关键实现说明

- 6×6 街区网格：`COLS`/`ROWS` 步长 16m，街区 9.2m 见方
- 用户提供的 14 栋 3D 建筑各只出现一次（`UNIQUE_SITES` 表）
- 公园四周（x=±8 / z=±8）为慢行区，机动车禁行
- 车辆具备车道吸附、同向让行、颜色可配置
- 进图有加载遮罩，等所有模型定位完成再显示