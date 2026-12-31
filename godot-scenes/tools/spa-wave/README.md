# 松间足道 · SpaWave

这是松间足道的可选 Windows x64 水波扩展。普通导入可用着色器水面体验双脚进出水。启用原生扩展后，游戏只为当前座位生成 68 × 52 的水面图，分别根据两只脚接触和离开水面的时刻计算波纹。

## 在仓库根目录构建

需要 Git LFS、Godot 4.7.2、稳定版 Rust MSVC 工具链和 Visual Studio 的 C++ 桌面生成工具。先关闭当前副本的 Godot 编辑器和游戏。首次构建需要联网获取锁定的依赖。

```powershell
git lfs pull --include="godot-scenes/songjian/**"
& ./godot-scenes/tools/spa-wave/build.ps1
$godot = "godot"
$test = (Resolve-Path "./godot-scenes/tools/verify.gd").Path
& $godot --headless --path godot-scenes/songjian --import
& $godot --headless --path godot-scenes/songjian --script $test -- --no-capture --require-wave
```

脚本用 `cargo build --locked --release` 编译并把动态库、扩展声明和 UID 复制到工程根目录。这三个生成文件由 Git 忽略。重新导入后，日志应包含 `SpaWave connected` 和 `VERIFY songjian failures=0`。如果需要恢复着色器模式，关闭工程，只移走 `songjian` 中的 `spa_wave.dll`、`spa_wave.gdextension` 和 `spa_wave.gdextension.uid` 并重新导入。

## 回归和分发

在有图形设备的环境执行 `godot --path godot-scenes/songjian -- --check --no-capture`，检查三个房间、六个足浴位、换鞋和起身。可将 `SPA_CHECK_DIR` 设为可写的截图目录。成功时日志会出现 `SONGJIAN COMPLETE`，原生模式的 `Wave samples` 应大于零。

Windows 测试建议沿用默认的用户数据目录。若将 `APPDATA` 重定向到很深的工作目录，Godot 的 OpenGL 着色器缓存子目录可能超过 260 个字符。遇到 `shader_gles3.cpp:802` 初始化错误时，先用较短的临时用户目录复测。

Windows 导出后须将 `Songjian.exe`、`Songjian.pck` 和 `spa_wave.dll` 放在一起分发，并附带有关许可证。此目录只跟踪源码、依赖锁和加载声明。

- [Symplect3D 0.5.0](https://github.com/tuzuminami/symplect3d/tree/641ed8841d221d4abefdf503aad156048123c990) 使用 [MIT 许可](Symplect3D-LICENSE.txt)。
- [godot-rust 0.4.5](https://github.com/godot-rust/gdext/tree/v0.4.5) 使用 [MPL 2.0](https://mozilla.org/MPL/2.0/)，此处使用未修改的上游依赖。
