# 嘉丽的 Godot 交互场景

四个目录分别是独立运行的 Godot 工程。它们各自包含入口场景、交互脚本、材质和运行资源。此目录不修改天枢主工程，也未接入 GASP。

## 从仓库运行

1. 安装 Git LFS，切换到 `jiali-godot` 分支，在仓库根目录执行 `git lfs pull --include="godot-scenes/**"`，确保模型已下载。
2. 使用 Godot 4.7.2 导入下表中任意一个 `project.godot`，等待首次资源导入完成。
3. 按 F5 运行。用 WASD 行走、鼠标环视，按 E 或点击左键互动。

| 项目 | 入口 | 体验提示 |
| --- | --- | --- |
| 归处 · 25㎡ 出租屋 | [home25](home25/project.godot) | 试试开关门和洗衣机，按 R 回到起点。 |
| 星光站 · 彩票店 | [starshop](starshop/project.godot) | 在柜台选票后按住左键拖动刮开，B 继续刮未完成的票，L 开关灯光。使用游戏积分。 |
| Atelier · 男装店 | [atelier](atelier/project.godot) | 数字键 1–9 切换视角，9 到导购附近，E 开始对话，1 或 2 选择话题。 |
| 松间 · 足道 | [songjian](songjian/project.godot) | 8 到前台，7 体验换鞋，6 到足浴位，B 操作泡脚，空格离座。 |

## 检查与导出

在仓库根目录运行下列命令。将 `godot` 换成本机 Godot 控制台程序路径。首次运行前先对每个工程执行导入，后三项测试需要图形环境，截图保存到各自工程的 `user://screenshots`。

```sh
godot --headless --path godot-scenes/home25 --import
godot --headless --path godot-scenes/starshop --import
godot --headless --path godot-scenes/atelier --import
godot --headless --path godot-scenes/songjian --import

godot --headless --path godot-scenes/home25 --script res://tests/check.gd
godot --path godot-scenes/starshop -- --test
godot --path godot-scenes/atelier -- --test
godot --path godot-scenes/songjian -- --check
```

导出 Windows 程序时，安装与编辑器同版本的导出模板，先创建 `godot-scenes/build` 目录。导出文件和本地导入缓存由 Git 忽略。

## 角色资源

- 男装店随附 [Humanoit 许可文件](atelier/Humanoit.txt)。可选的 `node godot-scenes/tools/cheek.cjs` 会在 `build` 下另存颧骨调整样本，不会修改游戏中的模型。
- 足道已包含前台与第一人称角色模型。需要重新生成时，在安装 NumPy 和 SciPy 后运行 `python godot-scenes/tools/people.py`，会覆盖 `songjian/People.glb`。正常游玩无需运行这些脚本。
