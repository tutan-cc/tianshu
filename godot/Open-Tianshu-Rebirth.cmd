@echo off
setlocal
cd /d "%~dp0"
powershell.exe -NoProfile -Command "$exe = (Get-Command godot,godot4 -ErrorAction SilentlyContinue | Select-Object -First 1).Source; if (-not $exe) { $exe = Get-ChildItem D:\ -Directory -ErrorAction SilentlyContinue | ForEach-Object { Join-Path $_.FullName 'Godot\Godot_v4.7.2-stable_win64.exe' } | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1 }; if (-not $exe) { Write-Host 'Open project.godot with Godot 4.7.2.'; exit 1 }; Start-Process -FilePath $exe -WorkingDirectory (Get-Location).Path -ArgumentList @('--path','.','res://scenes/map3d.tscn')"
if errorlevel 1 pause
