# mp4 -> Ogg Theora（.ogv），供 Godot VideoStreamPlayer 使用
# 关键点（踩过的坑）：
#   1) 必须显式 format=yuv420p
#   2) 必须 -g 1（全关键帧）：否则 Godot 的 theora 解码器会整片花屏
#   3) 转完逐个解码校验，出错即报 BAD
param(
  [string]$Source = "D:\deepseek工作区\重生2-原型\video",
  [string]$Target = (Join-Path (Split-Path -Parent $PSScriptRoot) "assets\video"),
  [int]$Quality = 3,
  [int]$MaxWidth = 960,
  [switch]$Verify
)
$ff = (Get-Command ffmpeg -ErrorAction SilentlyContinue).Source
if (-not $ff) { Write-Error "找不到 ffmpeg"; exit 1 }
New-Item -ItemType Directory -Path $Target -Force | Out-Null
$files = Get-ChildItem -LiteralPath $Source -Recurse -Filter *.mp4
Write-Host ("待转码 {0} 个视频 -> {1}" -f $files.Count, $Target)
$i = 0; $fail = 0
foreach ($f in $files) {
  $i++
  $rel = $f.FullName.Substring($Source.Length).TrimStart('\')
  $out = Join-Path $Target ([System.IO.Path]::ChangeExtension($rel, ".ogv"))
  New-Item -ItemType Directory -Path (Split-Path $out) -Force | Out-Null
  Write-Host ("[{0}/{1}] {2}" -f $i,$files.Count,$rel)
  & $ff -y -loglevel error -i $f.FullName -vf ("scale='min({0},iw)':-2,format=yuv420p" -f $MaxWidth) `
      -c:v libtheora -q:v $Quality -g 1 -c:a libvorbis -q:a 1 $out
  if ($LASTEXITCODE -ne 0) { $fail++; Write-Host ("   失败: {0}" -f $rel); continue }
  if ($Verify) {
    $err = & $ff -v error -i $out -f null - 2>&1
    $n = ($err | Measure-Object).Count
    if ($n -gt 0) { $fail++; Write-Host ("   校验失败({0} 行): {1}" -f $n, $rel) }
  }
}
Write-Host ("完成：{0} 个，失败 {1}" -f $files.Count, $fail)