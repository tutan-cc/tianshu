# 松间足道 · 材质与反射工具

游戏直接使用 `songjian/pbr` 内的资源。以下工具用于美术迭代，重新生成会覆盖相应贴图或数据。请先拉取 Git LFS 的 `Songjian.glb`，在独立工作副本中执行并检查差异。

## 材质与平面倒影

在仓库根目录执行。Python 需要 NumPy、Pillow 和 SciPy。

```powershell
python godot-scenes/tools/songjian/materials.py
python godot-scenes/tools/songjian/proxy.py
```

前者生成十组基础色、法线和 ORM 贴图及清单。后者读取场景模型，生成供地面倒影使用的 `planar.dat` 与 `planar.json`。修改后用 Godot 重新导入。Windows 导出预设包含这两种数据文件。

## 重新采集局部环境

用支持 OpenGL 的 Godot 4.7.2 运行。七个采样位置各输出六面 RGB 数据。下列命令使用当前场景采样，灯光或材质发生变化会影响结果。原始采样和截图仅保存在本地。

```powershell
$root = (Resolve-Path "./godot-scenes").Path
$cache = Join-Path $root "build/songjian-probes"
New-Item -ItemType Directory -Force -Path $cache | Out-Null
& godot --path "$root/songjian" --script "$root/tools/songjian/inspect.gd" -- $cache probes --no-capture
if ($LASTEXITCODE -ne 0) { throw "Probe capture failed" }
python godot-scenes/tools/songjian/lightfield.py
& godot --headless --path "$root/songjian" --import
```

`inspect.gd` 也可用 `verify` 模式检查倒影。将该命令的脚本换成 `tour.gd`，把 `probes` 换成 `preview`，可以按预设动线输出漫游预览帧。指定的输出目录须事先创建。

如需在 Blender 5.2 中查看材质库，执行 `blender --background --factory-startup --python godot-scenes/tools/songjian/library.py`。结果写入 `godot-scenes/build/songjian-materials` 和 `godot-scenes/build/songjian-review`。
