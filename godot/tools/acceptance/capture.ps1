# 样板街验收采集脚本（可复跑）
#
#   pwsh -File tools/acceptance/capture.ps1                 # 采 after + before 两套
#   pwsh -File tools/acceptance/capture.ps1 -Only after     # 只采改动后
#
# 输出（默认 _acceptance/ 目录）：
#   after_street_top.png / before_street_top.png  ...      同机位俯视对比
#   after_street_face.png / before_street_face.png ...      人眼高度街景对比
#   after_walkmode.png / before_walkmode.png               真实步行模式（游戏内相机）
#   after_pick_rent.png / before_pick_rent.png             点击出租屋后的剧情列表
#   perf_{mode}_{cold|warm}.txt                            进入耗时 + 帧时间
#
# before 用 TIANSHU_NOSTREET=1 复现改动前的地块（唯一模型 + 程序化填充楼），
# 除这 6 栋楼外场景完全一致，所以前后两套图可直接叠着看。

param(
    [string]$Out = "",
    [string]$Godot = "D:\deepseek工作区\Godot\Godot_v4.7.2-stable_win64_console.exe",
    [ValidateSet("both", "after", "before")][string]$Only = "both",
    [int]$TimeoutSec = 180
)

$ErrorActionPreference = "Stop"
$Proj = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
if ($Out -eq "") { $Out = Join-Path (Split-Path $Proj -Parent) "_acceptance" }
New-Item -ItemType Directory -Force -Path $Out | Out-Null

$Scene = "res://scenes/map3d.tscn"
$Views = @("street_top", "street_face", "street_walk", "rent_close")

function Clear-AcceptEnv {
    foreach ($k in @("TIANSHU_VIEW", "TIANSHU_SHOT", "TIANSHU_WALK", "TIANSHU_POS",
                     "TIANSHU_PICK_TEST", "TIANSHU_PERF", "TIANSHU_NOSTREET", "TIANSHU_CAM")) {
        Remove-Item "env:$k" -ErrorAction SilentlyContinue
    }
}

function Invoke-Godot {
    param([hashtable]$Env, [string]$Tag)
    Clear-AcceptEnv
    foreach ($k in $Env.Keys) { Set-Item "env:$k" $Env[$k] }
    $log = Join-Path $Out "_log_$Tag.txt"
    $err = Join-Path $Out "_err_$Tag.txt"
    $p = Start-Process -FilePath $Godot `
        -ArgumentList "--path", $Proj, "--resolution", "1280x720", $Scene `
        -PassThru -RedirectStandardOutput $log -RedirectStandardError $err -NoNewWindow
    if (-not $p.WaitForExit($TimeoutSec * 1000)) {
        Write-Host "  ! 超时 $Tag" -ForegroundColor Yellow
        try { $p.Kill() } catch {}
    }
    Clear-AcceptEnv
    return $log
}

$modes = if ($Only -eq "both") { @("after", "before") } else { @($Only) }

foreach ($mode in $modes) {
    $nostreet = if ($mode -eq "before") { @{ TIANSHU_NOSTREET = "1" } } else { @{} }
    Write-Host "=== $mode ===" -ForegroundColor Cyan

    foreach ($v in $Views) {
        $png = Join-Path $Out "${mode}_$v.png"
        Remove-Item $png -ErrorAction SilentlyContinue
        $e = @{} + $nostreet + @{ TIANSHU_VIEW = $v; TIANSHU_SHOT = $png }
        Invoke-Godot -Env $e -Tag "${mode}_$v" | Out-Null
        $f = Get-Item $png -ErrorAction SilentlyContinue
        Write-Host ("  {0,-12} {1}" -f $v, $(if ($f) { "OK $($f.Length)" } else { "MISSING" }))
    }

    # 真实步行模式：站在样板街西侧人行道上，游戏自己的跟随相机
    $png = Join-Path $Out "${mode}_walkmode.png"
    Remove-Item $png -ErrorAction SilentlyContinue
    $e = @{} + $nostreet + @{ TIANSHU_WALK = "1"; TIANSHU_POS = "-26.4,6"; TIANSHU_SHOT = $png }
    Invoke-Godot -Env $e -Tag "${mode}_walkmode" | Out-Null
    $f = Get-Item $png -ErrorAction SilentlyContinue
    Write-Host ("  {0,-12} {1}" -f "walkmode", $(if ($f) { "OK $($f.Length)" } else { "MISSING" }))

    # 点击出租屋 → 原有剧情列表
    $png = Join-Path $Out "${mode}_pick_rent.png"
    Remove-Item $png -ErrorAction SilentlyContinue
    $e = @{} + $nostreet + @{ TIANSHU_PICK_TEST = "rent"; TIANSHU_SHOT = $png }
    Invoke-Godot -Env $e -Tag "${mode}_pick_rent" | Out-Null
    $f = Get-Item $png -ErrorAction SilentlyContinue
    Write-Host ("  {0,-12} {1}" -f "pick_rent", $(if ($f) { "OK $($f.Length)" } else { "MISSING" }))

    # 性能：连跑两次，第一次是冷着色器缓存，第二次是热缓存
    foreach ($pass in @("cold", "warm")) {
        $e = @{} + $nostreet + @{ TIANSHU_PERF = "1" }
        $log = Invoke-Godot -Env $e -Tag "perf_${mode}_$pass"
        $lines = Get-Content $log -ErrorAction SilentlyContinue |
            Select-String -Pattern "^\[perf\]|^\[load\] _ready|^\[street\]|^\[fill\]"
        $txt = Join-Path $Out "perf_${mode}_$pass.txt"
        $lines | ForEach-Object { $_.Line } | Set-Content -Path $txt -Encoding utf8
        Write-Host ("  perf {0,-5} -> {1}" -f $pass, $txt)
        $lines | ForEach-Object { Write-Host ("      " + $_.Line) }
    }
}

Write-Host ""
Write-Host "输出目录: $Out" -ForegroundColor Green
