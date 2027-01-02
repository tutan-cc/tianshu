# Windows x64, Rust stable MSVC and the Visual Studio C++ build tools.
# Run with the editor and game closed for this checkout.
$ErrorActionPreference = "Stop"
if ($env:OS -ne "Windows_NT" -or -not [Environment]::Is64BitOperatingSystem) {
    throw "SpaWave needs Windows x64. Other systems can run Songjian using shader water."
}
$manifest = Join-Path $PSScriptRoot "Cargo.toml"
$scene = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot "../../songjian")).Path
if (-not (Test-Path -LiteralPath (Join-Path $scene "project.godot"))) {
    throw "Missing Songjian project."
}
$events = & cargo build --manifest-path $manifest --locked --release --message-format=json-render-diagnostics
if ($LASTEXITCODE -ne 0) { throw "SpaWave build failed." }
$dll = $events | ForEach-Object { ConvertFrom-Json -InputObject $_ } |
    Where-Object { $_.reason -eq "compiler-artifact" -and $_.target.name -eq "spa_wave" } |
    ForEach-Object { $_.filenames } | Where-Object { $_ -like "*spa_wave.dll" } |
    Select-Object -First 1
if (-not $dll) { throw "Cargo did not produce spa_wave.dll." }
$pe = [System.IO.File]::ReadAllBytes($dll)
$header = [BitConverter]::ToInt32($pe, 60)
if ([BitConverter]::ToUInt16($pe, $header+4) -ne 0x8664) { throw "Expected an x86_64 Windows DLL." }
Copy-Item -LiteralPath $dll -Destination $scene -Force
foreach ($file in "spa_wave.gdextension.uid","spa_wave.gdextension") {
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot $file) -Destination $scene -Force
}
Write-Output "SpaWave ready in $scene. Reimport the Godot project before running or exporting."
