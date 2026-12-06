param(
    [Parameter(Mandatory = $true)]
    [string]$Version,
    [string]$Branch = "production",
    [switch]$SkipBuild,
    [switch]$SkipCommit,
    [switch]$ForceTag
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
Set-Location $repoRoot

$ver = $Version.TrimStart("v")
if ($ver -notmatch "^(\d+)\.(\d+)\.(\d+)$") {
    throw "Invalid Version '$Version'. Expected semantic version like '1.1.0' or 'v1.1.0'."
}
$major = $Matches[1]
$minor = $Matches[2]
$patch = $Matches[3]
$tag = "v$ver"
$repoSlug = "MonsieurKas/chiaki-pd"

Write-Host "==> Preparing Chiaki-pd $tag on branch '$Branch'..." -ForegroundColor Cyan

# Update CMakeLists.txt version
$cmakePath = Join-Path $repoRoot "CMakeLists.txt"
$cmakeContent = Get-Content -Path $cmakePath -Raw -Encoding UTF8
$cmakeUpdated = $cmakeContent `
    -replace "(?m)^set\(CHIAKI_VERSION_MAJOR\s+\d+\)", "set(CHIAKI_VERSION_MAJOR $major)" `
    -replace "(?m)^set\(CHIAKI_VERSION_MINOR\s+\d+\)", "set(CHIAKI_VERSION_MINOR $minor)" `
    -replace "(?m)^set\(CHIAKI_VERSION_PATCH\s+\d+\)", "set(CHIAKI_VERSION_PATCH $patch)"
if ($cmakeUpdated -ne $cmakeContent) {
    Set-Content -Path $cmakePath -Value $cmakeUpdated -NoNewline -Encoding UTF8
    Write-Host "Updated CMakeLists.txt version to $ver"
}

# Update README.md version references
$readmePath = Join-Path $repoRoot "README.md"
if (Test-Path $readmePath) {
    $readmeContent = Get-Content -Path $readmePath -Raw -Encoding UTF8
    $readmeUpdated = $readmeContent `
        -replace "Release-v\d+\.\d+\.\d+-", "Release-$tag-" `
        -replace "Download Latest Release \(v\d+\.\d+\.\d+\)", "Download Latest Release ($tag)" `
        -replace "Chiaki-pd-v\d+\.\d+\.\d+-win64-portable\.zip", "Chiaki-pd-$tag-win64-portable.zip" `
        -replace "Chiaki-pd-v\d+\.\d+\.\d+-Setup-x64\.exe", "Chiaki-pd-$tag-Setup-x64.exe" `
        -replace "(?m)(-\s+\*\*``production``\*\*.*?\(e\.g\.\s+``)v\d+\.\d+\.\d+(``\))", "`${1}$tag`$2"
    if ($readmeUpdated -ne $readmeContent) {
        Set-Content -Path $readmePath -Value $readmeUpdated -NoNewline -Encoding UTF8
        Write-Host "Updated README.md references to $tag"
    }
}

# Extract release notes from CHANGELOG.md
$changelogPath = Join-Path $repoRoot "CHANGELOG.md"
if (-not (Test-Path $changelogPath)) {
    throw "CHANGELOG.md not found at: $changelogPath. Create it and add a '## [$tag]' section first."
}
$changelogLines = Get-Content -Path $changelogPath -Encoding UTF8
$sectionLines = [System.Collections.Generic.List[string]]::new()
$inSection = $false
foreach ($line in $changelogLines) {
    if ($line -match ("^##\s+\[" + [regex]::Escape($tag) + "\]")) {
        $inSection = $true
        continue
    }
    if ($inSection -and $line -match "^##\s+\[") {
        break
    }
    if ($inSection) {
        $sectionLines.Add($line)
    }
}
$changelogBody = ($sectionLines -join "`n").Trim()
if ([string]::IsNullOrWhiteSpace($changelogBody)) {
    throw "No release notes found in CHANGELOG.md for '## [$tag]'. Please add a '## [$tag]' section to CHANGELOG.md first."
}

# Optional local incremental build
$buildDir = Join-Path $repoRoot "build"
$builtExePath = Join-Path $repoRoot "build\gui\Chiaki-pd.exe"
$exePath = Join-Path $repoRoot "build-win\Chiaki-pd.exe"
if (-not $SkipBuild -and (Test-Path $buildDir)) {
    Write-Host "==> Building Chiaki-pd target..." -ForegroundColor Cyan
    $mingwBin = "C:\msys64\mingw64\bin"
    if (Test-Path $mingwBin) {
        $env:PATH = "$mingwBin;$env:PATH"
    }
    & cmake --build $buildDir --target chiaki
    if ($LASTEXITCODE -ne 0) {
        throw "cmake --build failed with exit code $LASTEXITCODE"
    }
    if (Test-Path $builtExePath) {
        Copy-Item -Path $builtExePath -Destination $exePath -Force
        Write-Host "Copied $builtExePath -> $exePath"
    }
}

if (-not (Test-Path $exePath)) {
    throw "Expected deployed binary not found at: $exePath"
}

if (-not $SkipCommit) {
    Write-Host "==> Staging source changes (excluding build artifacts)..." -ForegroundColor Cyan
    git add -A
    git reset -- build build-deps build-win release 2>$null | Out-Null

    & git diff --cached --quiet
    if ($LASTEXITCODE -ne 0) {
        git commit -m "chore(release): prepare Chiaki-pd $tag"
        if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    } else {
        Write-Host "No new staged source changes to commit."
    }
}

# Create or verify annotated tag on HEAD
$headSha = ((git rev-parse HEAD) | Out-String).Trim()
$existingTag = ((git tag -l $tag) | Out-String).Trim()
if ($existingTag) {
    $tagCommit = ((git rev-list -n 1 $tag) | Out-String).Trim()
    if ($ForceTag) {
        git tag -f -a $tag -m "Chiaki-pd $tag"
        if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    } elseif ($tagCommit -ne $headSha) {
        throw "Tag '$tag' already exists at $tagCommit (HEAD is $headSha). Pass -ForceTag to move it."
    } else {
        Write-Host "Tag '$tag' already points to HEAD ($headSha)."
    }
} else {
    git tag -a $tag -m "Chiaki-pd $tag"
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}

Write-Host "==> Pushing $Branch and $tag to origin ($repoSlug)..." -ForegroundColor Cyan
git push -u origin $Branch
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
if ($ForceTag) {
    git push -f origin "refs/tags/$tag"
} else {
    git push origin "refs/tags/$tag"
}
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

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
    $icoPath = Join-Path $repoRoot "gui\chiaki-pd.ico"
    @"
[Setup]
AppName=Chiaki-pd
AppVersion=$ver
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

$changelogBody

### How to Play
1. Download ``Chiaki-pd-$tag-win64-portable.zip`` below (or ``Chiaki-pd-$tag-Setup-x64.exe`` if attached).
2. Extract the ``.zip`` folder anywhere on your PC (**keep ``Chiaki-pd.exe`` together with ``qml/`` and the bundled ``.dll`` files**) and run **``Chiaki-pd.exe``**.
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
    $null = & gh release view $tag --repo $repoSlug 2>&1
    if ($LASTEXITCODE -eq 0) {
        & gh release edit $tag --repo $repoSlug --title "Chiaki-pd $tag (Windows x64)" --notes-file $notesFile
        if ($LASTEXITCODE -ne 0) { throw "gh release edit failed with exit code $LASTEXITCODE" }
        & gh release upload $tag @assets --repo $repoSlug --clobber
        if ($LASTEXITCODE -ne 0) { throw "gh release upload failed with exit code $LASTEXITCODE" }
    } else {
        & gh release create $tag @assets --repo $repoSlug --title "Chiaki-pd $tag (Windows x64)" --notes-file $notesFile
        if ($LASTEXITCODE -ne 0) { throw "gh release create failed with exit code $LASTEXITCODE" }
    }
    Remove-Item $notesFile -Force -ErrorAction SilentlyContinue
    Write-Host "Release published: https://github.com/$repoSlug/releases/tag/$tag" -ForegroundColor Green
} else {
    Write-Host "`nPackaged release assets ready:" -ForegroundColor Green
    $assets | ForEach-Object { Write-Host "  $_" }
    Start-Process explorer.exe -ArgumentList $releaseDir
    Start-Process "https://github.com/$repoSlug/releases/new?tag=$tag&title=Chiaki-pd+$tag+(Windows+x64)"
    Write-Host "Drag the packaged file from $releaseDir into the GitHub release page and click 'Publish release'." -ForegroundColor Yellow
}
