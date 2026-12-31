# Studio Plus · 六个 Godot 交互场景

每个文件夹都是独立的 Godot 4.7.2 工程。天枢主游戏的入口和存档保持不变。

## 运行

在仓库根目录使用 Git LFS 拉取场景资源，然后用 Godot 导入下表中的任意一个 `project.godot`，等待导入完成后按 F5。

```sh
git lfs pull --include="godot-scenes/**"
```

单击进入漫游，用 WASD 行走，移动鼠标环视，按 E 或左键互动。按 Esc 退出当前交互或释放鼠标。F11 切换全屏，F8 循环切换 720p、900p 和 1080p 渲染上限，实际渲染尺寸受窗口大小限制。

| 场景 | 入口 | 体验提示 |
| --- | --- | --- |
| 归处 · 出租屋 | [home25](home25/project.godot) | 按 1 看晾衣区，2 看床品，R 回到入户处。试试开关移门和洗衣机。 |
| 星光站 · 彩票店 | [starshop](starshop/project.godot) | 对准倾斜票架选票，按住左键拖动刮开，B 继续，L 切灯。只使用游戏积分。 |
| Atelier · 男装店 | [atelier](atelier/project.godot) | 9 到导购附近，E 开始对话，1 或 2 选择话题。 |
| 松间足道 | [songjian](songjian/project.godot) | 8 到前台，7 换鞋，6 到足浴位，B 切换足浴，双脚依次入水，空格收脚起身。F5 切换地面反射。 |
| 图坦科技 · 办公室 | [office](office/project.godot) | Tab 查看团队面板，E 查看员工任务。L 切换昼夜，N 调整色调。 |
| NOVA 电竞馆 | [nova](nova/project.godot) | M 地图，1–7 机位，E 入座或起身，左键训练，L 切灯。 |

办公室默认用演示数据。可复制 [team.example.json](office/team.example.json) 为 `team.json` 放在编辑器工程目录或发布程序旁。请勿提交实际任务数据。

### 小夜曲和水面

足道、男装店和彩票店使用同一首店内循环音乐，各场景在对话或服务时自动调低音量。F9 静音或恢复，左右方括号键分别减小和增大音量。设置按工程独立保存，切到其他窗口后音乐淡出。

足道默认使用着色器水面，Windows x64 可以[构建 SpaWave 原生扩展](tools/spa-wave/README.md)启用 Symplect3D 水波。按 F5 循环切换标准、精细和节能三档。节能档关闭地面动态倒影，保留水面和玻璃等材质的局部反射。平面倒影使用简化的店内几何，不包含人物。贴图和反射数据都已入库，[材质工具](tools/songjian/README.md)供后续重新生成时使用。

## 回归检查与导出

在仓库根目录执行下列 PowerShell 命令。将 `godot` 换成已安装的 Godot 控制台命令或完整路径。

```powershell
$godot = "godot"
$test = (Resolve-Path "godot-scenes/tools/verify.gd").Path
foreach ($scene in "home25","starshop","atelier","songjian","office","nova") {
    $dir = "godot-scenes/$scene"
    & $godot --headless --path $dir --import
    if ($LASTEXITCODE -ne 0) { throw "Import failed for $scene" }
    & $godot --headless --path $dir --script $test -- --no-capture
    if ($LASTEXITCODE -ne 0) { throw "Checks failed for $scene" }
}
& $godot --headless --path godot-scenes/home25 --script res://tests/check.gd
```

验证脚本检查画质切换、卧室机位、票面命中和续刮、导购、足浴调灯和坐姿、办公室遮挡及电竞馆机位。需要图形界面时，彩票店和男装店支持运行参数 `-- --test`，足道和办公室支持 `-- --check`，默认截图位于各自的 `user://screenshots` 或 `user://checks`。

在上述三个有音乐的工程中，可用 `godot --headless --audio-driver Dummy --path godot-scenes/songjian -- --score-test --no-capture` 单独测试播放、交互降音、静音与循环，替换最后的场景目录即可。成功时打印 `MUSIC PASS`。

Windows 导出需要安装匹配的标准模板，并创建 `godot-scenes/build` 目录。保留导出的 EXE 和同名 PCK 在同一个文件夹。启用原生水波时还要保留同目录的 `spa_wave.dll`。

## 资源与开发工具

- 各工程的第一人称控制器改编自 [building-map 的 UBoxing](https://github.com/tutan-cc/building-map/tree/98a17dd/shenzhen_city/uboxing)。`FirstPerson.scn` 自带运行时所需的骨架和身体网格。
- 男装店和办公室随附 [Humanoit 许可](atelier/Humanoit.txt)。导购的面部和耳朵贴图由 `atelier/PortraitImport.gd` 在模型导入时处理。
- 在仓库根目录运行 `blender --background --factory-startup --python godot-scenes/tools/soft_goods.py`，可用 Blender 5.2 在 `godot-scenes/build` 下重新生成出租屋纺织品工程和模型。确认效果后再替换 `home25/SoftGoods.glb`。卫衣印花由 `Interior.gdshader` 绘制。
- 原有的 `tools/cheek.cjs` 可在 build 下另存颧骨调整样本。`tools/people.py` 依赖 NumPy 和 SciPy，运行会覆盖 `songjian/People.glb`。日常运行游戏无需执行这些生成脚本。
