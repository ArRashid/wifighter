<#
.SYNOPSIS
    Builds the signed app for a GitHub release: build/WiFighter-<version>.apk.
.DESCRIPTION
    Checks that the version is the same everywhere and its code is new, exports the preset
    "GitHub" without any ERROR: line, and checks the certificate and the content of the result.
    Does not publish anything.
.PARAMETER Tag
    The git tag of the release, for example v1.0.1. Must fit the version in project.godot.
.EXAMPLE
    pwsh tools/build_release.ps1
.NOTES
    Needs godot 4.8 with export templates, the Android SDK, Java 17, and git with the remote
    "origin", to read the release tags.
    Reads WIFIGHTER_KEYSTORE (path) and WIFIGHTER_KEYSTORE_PASSWORD, or else the files
    wifighter-release.keystore and wifighter-release.password.txt in ~/Android/keys.
    Exit codes: 0 success | 2 something is missing | 3 a check failed
#>
[CmdletBinding()]
param([string]$Tag)

$ErrorActionPreference = 'Stop'
$project = Split-Path $PSScriptRoot -Parent

# SECURITY: SHA-256 of the only certificate that may sign a release. Phones refuse an update with
# another one. The F-Droid repo compares with the same value (games.json in ArRashid/fdroid).
$releaseCertificate = '690d9cb08975a9a16310b6061631d4a398b2f6cb8edb91e39a1455a71b315684'

# Exact lines with "ERROR:" that a good build prints, each with its reason. A clean import and
# export with Godot 4.8 print none, so the list is empty.
$harmless = @()

# Godot can exit 0 after an error, so its output counts as well.
function Invoke-Godot([string]$step, [string[]]$arguments, [string]$makes) {
    $log = @(godot --headless --path $project @arguments 2>&1 | ForEach-Object { "$_" })
    $code = $LASTEXITCODE
    $bad = $log | Where-Object { $_ -cmatch 'ERROR:' -and $_.Trim() -cnotin $harmless }
    if ($code -eq 0 -and -not $bad -and (-not $makes -or (Test-Path $makes))) { return }
    Write-Output "$step failed: Godot ended with code $code and $(@($bad).Count) unexpected ERROR: lines"
    if ($bad) { $log | Select-String 'ERROR:' -CaseSensitive -Context 0, 2 | Out-String -Width 500 }
    else { $log | Select-Object -Last 40 }
    exit 3
}

# ============ PHASE 1: VERSION AND KEY ============
$version = (Select-String -Path "$project/project.godot" -Pattern '^config/version="([\d.]+)"').Matches[0].Groups[1].Value
$names = (Select-String -Path "$project/export_presets.cfg" -Pattern '^version/name="([\d.]+)"').Matches | ForEach-Object { $_.Groups[1].Value }
if ($names | Where-Object { $_ -ne $version }) { Write-Output "export_presets.cfg does not say $version"; exit 3 }
if ($Tag -and $Tag -ne "v$version") { Write-Output "Tag $Tag does not fit version $version"; exit 3 }

$codes = @((Select-String -Path "$project/export_presets.cfg" -Pattern '^version/code=(\d+)').Matches | ForEach-Object { [int]$_.Groups[1].Value } | Select-Object -Unique)
if ($codes.Count -ne 1) { Write-Output "export_presets.cfg needs one version/code in all presets, not: $codes"; exit 3 }
$code = $codes[0]
$notes = "fastlane/metadata/android/en-US/changelogs/$code.txt"
if (-not (Test-Path "$project/$notes") -or -not "$(Get-Content "$project/$notes" -Raw)".Trim()) { Write-Output "$notes is missing or empty"; exit 3 }

# The list comes from GitHub, because a shallow or old clone does not know every tag. Only lower
# versions count, so the same tag can be built again.
$listed = git -C $project ls-remote --tags --refs origin 2>&1
if ($LASTEXITCODE -ne 0) { Write-Output 'The release tags cannot be read from origin:' "$listed"; exit 3 }
$last = $listed | ForEach-Object { if ("$_" -match 'refs/tags/v(\d+\.\d+\.\d+)$') { [version]$Matches[1] } } |
    Where-Object { $_ -lt [version]$version } | Sort-Object | Select-Object -Last 1
if ($last) {
    $old = git -C $project show "v${last}:export_presets.cfg" 2>&1
    if ($LASTEXITCODE -ne 0) { Write-Output "Tag v$last cannot be read, try: git fetch --tags origin" "$old"; exit 3 }
    $oldCode = $old | ForEach-Object { if ("$_" -match '^version/code=(\d+)') { [int]$Matches[1] } } | Sort-Object | Select-Object -Last 1
    if (-not $oldCode) { Write-Output "Tag v$last has no version/code"; exit 3 }
    if ($code -le $oldCode) { Write-Output "version/code $code must be higher than $oldCode of v$last"; exit 3 }
    "Version code $code follows $oldCode of v$last"
}
else { "Version code $code, first release: origin has no lower version" }

$keys = Join-Path $HOME 'Android/keys'
$store = $env:WIFIGHTER_KEYSTORE ? $env:WIFIGHTER_KEYSTORE : "$keys/wifighter-release.keystore"
$password = $env:WIFIGHTER_KEYSTORE_PASSWORD
if (-not $password -and (Test-Path "$keys/wifighter-release.password.txt")) {
    $password = (Get-Content "$keys/wifighter-release.password.txt" -Raw).Trim()
}
if (-not (Test-Path $store) -or -not $password) { Write-Output 'The release key or its password is missing'; exit 2 }
$sdk = @($env:ANDROID_HOME, "$HOME/Android/sdk") | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
$java = @($env:JAVA_HOME, "$HOME/Android/jdk-17") | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
if (-not $sdk -or -not $java) { Write-Output 'The Android SDK or Java is missing'; exit 2 }

# ============ PHASE 2: EXPORT ============
New-Item -ItemType Directory -Force "$project/build" | Out-Null
$apk = "$project/build/WiFighter-$version.apk"
if (Test-Path $apk) { Remove-Item $apk }
$env:GODOT_ANDROID_KEYSTORE_RELEASE_PATH = $store
$env:GODOT_ANDROID_KEYSTORE_RELEASE_USER = 'wifighter'
$env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD = $password
# The second import sees all new files. Only the first one complains about a broken asset.
foreach ($try in 1..2) { Invoke-Godot "Import $try" '--import' }
Invoke-Godot 'Export' '--export-release', 'GitHub', $apk -makes $apk

# ============ PHASE 3: CHECKS ============
$tools = Get-ChildItem "$sdk/build-tools" | Sort-Object { [version]($_.Name -replace '-.*') } | Select-Object -Last 1
$signature = & "$java/bin/java" -jar "$($tools.FullName)/lib/apksigner.jar" verify --print-certs $apk 2>&1 | Out-String
if ($LASTEXITCODE -ne 0) { Write-Output $signature; exit 3 }
$signers = @([regex]::Matches($signature, 'certificate SHA-256 digest: ([0-9a-f]{64})') | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique)
if ($signers.Count -ne 1 -or $signers[0] -ne $releaseCertificate) {
    Write-Output "Wrong key: the app is not signed with the release certificate $releaseCertificate" $signature; exit 3
}
$aapt = Join-Path $tools.FullName ($IsWindows ? 'aapt.exe' : 'aapt')
if ((& $aapt dump permissions $apk 2>$null | Out-String) -notmatch 'REQUEST_INSTALL_PACKAGES') {
    Write-Output 'The app may not install updates: the permission is missing'; exit 3
}
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = [IO.Compression.ZipFile]::OpenRead($apk)
$content = $zip.Entries.FullName
$zip.Dispose()
foreach ($needed in 'assets/LICENSE', 'assets/assets/fonts/OFL-Teko.txt', 'assets/assets/CREDITS.md') {
    if ($content -notcontains $needed) { Write-Output "$needed is missing in the app"; exit 3 }
}
if ($content -match '^assets/(tests|tools|docs|website)/') { Write-Output 'Tests or tools are in the app'; exit 3 }
# SECURITY: recordings of real people and films may never be published.
if ($content -match 'audio/memes|bhaiyon_behnon|daro_mat|khel_khatam') { Write-Output 'Recordings are in the app'; exit 3 }

($signature -split "`n" | Select-String 'SHA-256 digest').Line
"SHA-256 of the file: $((Get-FileHash $apk).Hash.ToLower())"
"Built $apk"
