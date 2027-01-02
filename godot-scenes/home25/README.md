# 归处 · 25㎡ 写实版

用 Godot 4.7.2 导入 project.godot，等待资源导入后按 F5。使用兼容渲染器。发布 Windows 版需要匹配的标准导出模板。

Home.gd 管理玩家、交互、浴室镜面和碰撞。Interior.gdshader 负责表面着色。Room.glb 的静态物件按材质合并，UV 对应 Bounce.png 的光照数据，静态布局改变时须重新烘焙。Grain.png 的 RGB 通道分别用于木纹、石纹、织物。Probe0–2 是入口、卫浴、卧室的环境反射。

运行 godot --headless --script tests/check.gd 检查互动及碰撞。
