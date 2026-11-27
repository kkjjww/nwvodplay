# 影视播放器 · 便携包打包脚本
# 用法: powershell -ExecutionPolicy Bypass -File build.ps1
# 产物: ..\dist\影视播放器-win64-v<version>.zip
$ErrorActionPreference = 'Stop'

$Root    = Split-Path -Parent $MyInvocation.MyCommand.Path
$Dist    = Join-Path (Split-Path -Parent $Root) 'dist'
$AppName = '影视播放器'

$pkg      = Get-Content (Join-Path $Root 'package.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$Version  = $pkg.version
$StageDir = Join-Path $Dist "stage\$AppName"
$Zip      = Join-Path $Dist "$AppName-win64-v$Version.zip"

# ---- 打包策略 ----
# 排除：开发期产物、用户数据、运行时会自动重建的缓存、无用的原始 ffmpeg 备份
$ExcludeRootFiles = @(
    'ffmpeg.dll.bak',   # 替换前的原版 dll（不含 H.264/AAC），发布不需要
    'build.ps1'         # 本打包脚本自身
)
$ExcludeRootDirs  = @('.qwen', 'dist')           # 测试脚手架 / 打包输出
$KeepLocales      = '^(zh-CN|en-US)'             # 456 个语言包 → 16 个，省约 121 MB
$HtmlInclude      = @('index.html', 'hls.min.js', 'public-sources.json')
# html/downloads（离线影片）、favorites.json、categories.json 均不入包：
# 前两者是用户数据，后者首次运行会自行拉取并写盘

Write-Host "=== 打包 $AppName v$Version ==="
Write-Host "源目录: $Root"
Write-Host "输出:   $Zip"

# 1. 重建暂存目录
$StageRoot = Join-Path $Dist 'stage'
if (Test-Path $StageRoot) { Remove-Item $StageRoot -Recurse -Force }
New-Item -ItemType Directory -Path $StageDir -Force | Out-Null

# 2. NW.js 运行时 + package.json（根目录全部文件，仅排除备份 dll）
$rootFiles = Get-ChildItem $Root -File | Where-Object { $ExcludeRootFiles -notcontains $_.Name }
$rootFiles | Copy-Item -Destination $StageDir
Write-Host ("运行时文件: {0} 个" -f $rootFiles.Count)

# 3. 主程序改名（NW.js 按自身所在目录定位 package.json，改名不影响启动）
Rename-Item (Join-Path $StageDir 'nw.exe') "$AppName.exe"

# 4. locales 精简
New-Item -ItemType Directory -Path (Join-Path $StageDir 'locales') -Force | Out-Null
$loc = Get-ChildItem (Join-Path $Root 'locales') -File | Where-Object { $_.Name -match $KeepLocales }
$loc | Copy-Item -Destination (Join-Path $StageDir 'locales')
Write-Host ("语言包: {0} / {1} 个" -f $loc.Count, (Get-ChildItem (Join-Path $Root 'locales') -File).Count)

# 5. 其余运行时目录（Dictionaries 等），跳过空目录
Get-ChildItem $Root -Directory | Where-Object {
    $ExcludeRootDirs -notcontains $_.Name -and $_.Name -notin @('locales', 'html')
} | ForEach-Object {
    $files = Get-ChildItem $_.FullName -Recurse -File -Force
    if ($files.Count -gt 0) {
        Copy-Item $_.FullName -Destination $StageDir -Recurse -Force
        Write-Host ("目录 {0}\: {1} 个文件" -f $_.Name, $files.Count)
    } else {
        Write-Host ("目录 {0}\: 空，跳过" -f $_.Name)
    }
}

# 6. 应用文件
New-Item -ItemType Directory -Path (Join-Path $StageDir 'html') -Force | Out-Null
foreach ($f in $HtmlInclude) {
    $src = Join-Path $Root "html\$f"
    if (-not (Test-Path $src)) { throw "缺少必需的应用文件: html\$f" }
    Copy-Item $src -Destination (Join-Path $StageDir 'html')
}
Write-Host ("应用文件: {0}" -f ($HtmlInclude -join ', '))

# 7. 打包前自检
$checks = @(
    "$AppName.exe", 'nw.dll', 'nw_elf.dll', 'node.dll', 'ffmpeg.dll', 'icudtl.dat',
    'resources.pak', 'v8_context_snapshot.bin', 'package.json',
    'html\index.html', 'html\hls.min.js', 'html\public-sources.json',
    'locales\zh-CN.pak', 'locales\en-US.pak'
)
$missing = $checks | Where-Object { -not (Test-Path (Join-Path $StageDir $_)) }
if ($missing) { throw "暂存目录缺少关键文件: $($missing -join ', ')" }

# 反向自检：这些文件绝不能出现在发行包里
$leaked = @('nw.exe', 'build.ps1', 'ffmpeg.dll.bak', 'html\favorites.json', 'html\categories.json') |
    Where-Object { Test-Path (Join-Path $StageDir $_) }
if ($leaked) { throw "暂存目录含不应发布的文件: $($leaked -join ', ')" }
if (Test-Path (Join-Path $StageDir 'html\downloads')) { throw 'html\downloads 泄漏进发行包' }

$stageSize = (Get-ChildItem $StageDir -Recurse -File | Measure-Object Length -Sum)
Write-Host ("暂存体积: {0:N1} MB / {1} 个文件" -f ($stageSize.Sum / 1MB), $stageSize.Count)

# 8. 压缩（显式 UTF-8 条目名，避免中文文件名在解压端乱码）
Add-Type -AssemblyName System.IO.Compression.FileSystem
if (Test-Path $Zip) { Remove-Item $Zip -Force }
Write-Host '压缩中...'
$sw = [System.Diagnostics.Stopwatch]::StartNew()
[System.IO.Compression.ZipFile]::CreateFromDirectory(
    $StageDir, $Zip,
    [System.IO.Compression.CompressionLevel]::Optimal,
    $true,
    [System.Text.Encoding]::UTF8)
$sw.Stop()

$zipSize = (Get-Item $Zip).Length
Write-Host ("=== 完成 ===")
Write-Host ("产物: {0}" -f $Zip)
Write-Host ("大小: {0:N1} MB（压缩率 {1:P0}），耗时 {2:N0}s" -f ($zipSize / 1MB), (1 - $zipSize / $stageSize.Sum), $sw.Elapsed.TotalSeconds)
