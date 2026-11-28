Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
Set-Location $repoRoot

$version = "1.0.0"
$tag = "v$version"
$exePath = Join-Path $repoRoot "build-win\Chiaki-pd.exe"
if (-not (Test-Path $exePath)) {
    throw "Expected deployed binary not found at: $exePath"
}

Write-Host "==> Staging source changes (excluding build artifacts)..." -ForegroundColor Cyan
git add -A
git reset -- build build-deps build-win release 2>$null | Out-Null

& git diff --cached --quiet
if ($LASTEXITCODE -ne 0) {
    git commit -m "Chiaki-pd ${tag}: Obsidian UI revamp, NIS/RTX VSR upscaling, and Windows low-latency engine"
} else {
    Write-Host "No new staged source changes to commit."
}

$existingTag = git tag -l $tag
if (-not $existingTag) {
    git tag -a $tag -m "Chiaki-pd $tag"
}

Write-Host "==> Pushing main and $tag to origin (MonsieurKas/chiaki-pd)..." -ForegroundColor Cyan
git push -u origin main
git push origin $tag

Write-Host "==> Packaging portable Windows x64 release..." -ForegroundColor Cyan
$releaseDir = Join-Path $repoRoot "release"
$stagingRoot = Join-Path $releaseDir "staging"
$stagingApp = Join-Path $stagingRoot "Chiaki-pd"
$zipPath = Join-Path $releaseDir "Chiaki-pd-$tag-win64-portable.zip"

if (Test-Path $stagingRoot) {
    Remove-Item $stagingRoot -Recurse -Force
}
New-Item -ItemType Directory -Path $stagingApp -Force | Out-Null

Get-ChildItem -Path (Join-Path $repoRoot "build-win") | Where-Object {
    $_.Extension -ne ".prev" -and $_.Extension -ne ".pdb"
} | ForEach-Object {
    Copy-Item $_.FullName -Destination $stagingApp -Recurse -Force
}

if (Test-Path $zipPath) {
    Remove-Item $zipPath -Force
}
Compress-Archive -Path $stagingApp -DestinationPath $zipPath -Force
Remove-Item $stagingRoot -Recurse -Force

$assets = @($zipPath)

# Optional Inno Setup single-file installer if ISCC.exe is installed
$iscc = $null
$isccCmd = Get-Command "ISCC.exe" -ErrorAction SilentlyContinue
if ($isccCmd) {
    $iscc = $isccCmd.Source
} elseif (Test-Path "C:\Program Files (x86)\Inno Setup 6\ISCC.exe") {
    $iscc = "C:\Program Files (x86)\Inno Setup 6\ISCC.exe"
}

if ($iscc) {
    Write-Host "==> Building single-file Setup.exe via Inno Setup..." -ForegroundColor Cyan
    $issPath = Join-Path $env:TEMP "chiaki-pd-$tag.iss"
    $setupName = "Chiaki-pd-$tag-Setup-x64"
    $buildWinDir = Join-Path $repoRoot "build-win"
    $icoPath = Join-Path $repoRoot "gui\chiaking.ico"
    @"
[Setup]
AppName=Chiaki-pd
AppVersion=$version
DefaultDirName={autopf}\Chiaki-pd
DefaultGroupName=Chiaki-pd
OutputDir=$releaseDir
OutputBaseFilename=$setupName
Compression=lzma2
SolidCompression=yes
ArchitecturesInstallIn64BitMode=x64compatible
WizardStyle=modern
$(if (Test-Path $icoPath) { "SetupIconFile=$icoPath" })

[Files]
Source: "$buildWinDir\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs; Excludes: "*.prev,*.pdb"

[Icons]
Name: "{group}\Chiaki-pd"; Filename: "{app}\Chiaki-pd.exe"
Name: "{autodesktop}\Chiaki-pd"; Filename: "{app}\Chiaki-pd.exe"

[Run]
Filename: "{app}\Chiaki-pd.exe"; Description: "Launch Chiaki-pd"; Flags: nowait postinstall skipifsilent
"@ | Set-Content -Path $issPath -Encoding UTF8
    & $iscc $issPath
    $setupExe = Join-Path $releaseDir "$setupName.exe"
    if (Test-Path $setupExe) {
        $assets += $setupExe
    }
    Remove-Item $issPath -Force -ErrorAction SilentlyContinue
}

$notes = @"
## Chiaki-pd $tag (Windows x64)

Unofficial custom fork of **[chiaki-ng](https://github.com/chiaki-ng/chiaki-ng)** (originally forked from [Chiaki](https://git.sr.ht/~thestr4ng3r/chiaki)) featuring:
- Complete **Obsidian / DualSense Spatial UI** revamp
- Tuned **NIS**, **RTX VSR**, **FSR**, and **FSRCNNX** upscaling
- **Vulkan MAILBOX** low-latency VSync, **Windows MMCSS** real-time thread scheduling, **500 Hz** controller polling, and congestion sequence-wraparound fix

### How to Play
1. Download ``Chiaki-pd-$tag-win64-portable.zip`` below (or ``Chiaki-pd-$tag-Setup-x64.exe`` if attached).
2. Extract the ``.zip`` folder anywhere on your PC and run **``Chiaki-pd.exe``**.
"@

$gh = Get-Command "gh" -ErrorAction SilentlyContinue
$ghAuthed = $false
if ($gh) {
    $null = & gh auth status 2>&1
    $ghAuthed = ($LASTEXITCODE -eq 0)
}

if ($gh -and $ghAuthed) {
    Write-Host "==> Publishing GitHub Release $tag via gh CLI..." -ForegroundColor Cyan
    $notesFile = Join-Path $env:TEMP "chiaki-pd-release-notes-$tag.md"
    $notes | Set-Content -Path $notesFile -Encoding UTF8
    $null = & gh release view $tag --repo "MonsieurKas/chiaki-pd" 2>&1
    if ($LASTEXITCODE -eq 0) {
        & gh release upload $tag @assets --repo "MonsieurKas/chiaki-pd" --clobber
    } else {
        & gh release create $tag @assets --repo "MonsieurKas/chiaki-pd" --title "Chiaki-pd $tag (Windows x64)" --notes-file $notesFile
    }
    Remove-Item $notesFile -Force -ErrorAction SilentlyContinue
    Write-Host "Release published: https://github.com/MonsieurKas/chiaki-pd/releases/tag/$tag" -ForegroundColor Green
} else {
    Write-Host "`nPackaged release assets ready:" -ForegroundColor Green
    $assets | ForEach-Object { Write-Host "  $_" }
    Start-Process explorer.exe -ArgumentList $releaseDir
    Start-Process "https://github.com/MonsieurKas/chiaki-pd/releases/new?tag=$tag&title=Chiaki-pd+$tag+(Windows+x64)"
    Write-Host "Drag the packaged file from $releaseDir into the GitHub release page and click 'Publish release'." -ForegroundColor Yellow
}
