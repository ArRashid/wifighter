<#
.SYNOPSIS
    Builds the app with all voices on GitHub, in a private repository, and downloads it.
.DESCRIPTION
    Copies the project and the recordings into the private repository, waits for the build
    and puts the app into build/. The recordings never reach the public repository.
.PARAMETER Repository
    The private repository; it is created if it does not exist.
.PARAMETER Run
    Builds nothing: only downloads this finished run.
.PARAMETER DryRun
    Only shows what would be sent.
.PARAMETER Announce
    Builds nothing: tells every installed app that this version is in the folder. Only after the upload.
.EXAMPLE
    pwsh tools/build_online.ps1
.EXAMPLE
    pwsh tools/build_online.ps1 -DryRun
.NOTES
    Needs git, gh (logged in). Exit codes: 0 success | 1 not private | 2 something is missing | 3 build failed
#>
[CmdletBinding()]
param([string]$Repository = 'ArRashid/wifighter-private', [long]$Run, [switch]$DryRun, [switch]$Announce)

$ErrorActionPreference = 'Stop'
$project = Split-Path $PSScriptRoot -Parent
$copy = Join-Path ([IO.Path]::GetTempPath()) 'wifighter-private'
$version = (Select-String -Path "$project/project.godot" -Pattern '^config/version="([\d.]+)"').Matches[0].Groups[1].Value

if ($Announce) {
    $code = (Select-String -Path "$project/export_presets.cfg" -Pattern '^version/code=(\d+)').Matches[0].Groups[1].Value
    $notes = Get-Content "$project/fastlane/metadata/android/en-US/changelogs/$code.txt" -Raw
    $gist = ((Get-Content "$project/assets/audio/memes/game/updates.json" -Raw | ConvertFrom-Json).check -split '/')[4]
    $text = [ordered]@{ version = $version; notes = $notes.Trim() } | ConvertTo-Json -Compress
    gh api -X PATCH "gists/$gist" -f "files[wifighter.json][content]=$text" --jq '.files["wifighter.json"].content'
    exit ($LASTEXITCODE ? 3 : 0)
}

if (-not $Run) {
# ============ PHASE 1: WHAT IS SENT ============
$voices = Get-ChildItem "$project/assets/audio/memes/game" -Recurse -File | ForEach-Object { [IO.Path]::GetRelativePath($project, $_.FullName) -replace '\\', '/' }
$files = @(git -C $project ls-files --cached --others --exclude-standard | Where-Object { Test-Path "$project/$_" }) + $voices
if (-not $voices) { Write-Output 'The recordings are missing'; exit 2 }
"$($files.Count) files, $(@($voices -like '*.ogg').Count) voices, version $version"
if ($DryRun) { exit 0 }

# ============ PHASE 2: PRIVATE REPOSITORY ============
$visibility = gh repo view $Repository --json visibility --jq .visibility 2>$null
if (-not $visibility) {
    gh repo create $Repository --private --description 'Private build with recordings. Never make this public.' | Out-Null
    $visibility = gh repo view $Repository --json visibility --jq .visibility
}
# SECURITY: recordings of real people and films may never be published.
if ($visibility -ne 'PRIVATE') { Write-Output "$Repository is not private: nothing was sent"; exit 1 }
$settings = Get-ChildItem "$HOME/scoop/persist/godot/editor_data", "$env:APPDATA/Godot" -Filter 'editor_settings-4*.tres' -ErrorAction SilentlyContinue | Select-Object -First 1
$key = $env:WIFIGHTER_PRIVATE_KEYSTORE ? $env:WIFIGHTER_PRIVATE_KEYSTORE : (Select-String -Path $settings -Pattern 'debug_keystore = "(.+)"').Matches[0].Groups[1].Value
if (-not (Test-Path $key)) { Write-Output 'The key of the private app is missing'; exit 2 }
[Convert]::ToBase64String([IO.File]::ReadAllBytes($key)) | gh secret set PRIVATE_KEYSTORE_BASE64 -R $Repository

# ============ PHASE 3: SEND ============
if (Test-Path $copy) { Remove-Item $copy -Recurse -Force }
New-Item -ItemType Directory $copy | Out-Null
foreach ($file in $files) {
    $target = "$copy/$file"
    New-Item -ItemType Directory -Force (Split-Path $target) | Out-Null
    Copy-Item -LiteralPath "$project/$file" $target
}
# The public release and the website have nothing to do here.
Remove-Item "$copy/.github/workflows/release.yml", "$copy/.github/workflows/website.yml"
(Get-Content "$copy/.github/workflows/checks.yml" -Raw) -replace '(?s)on:\n.*?\n\n', "on:`n  workflow_call:`n`n" | Set-Content "$copy/.github/workflows/checks.yml" -NoNewline
Copy-Item "$project/tools/private_build.yml" "$copy/.github/workflows/private.yml"
git -C $copy init -q -b main
git -C $copy config user.name (git -C $project config user.name)
git -C $copy config user.email (git -C $project config user.email)
git -C $copy config core.safecrlf false
git -C $copy add -A
git -C $copy add -f assets/audio/memes/game
git -C $copy commit -qm "WiFighter $version with all voices"
git -C $copy remote add origin "https://github.com/$Repository.git"
# One commit only: old recordings should not stay in the history.
git -C $copy push -q --force origin main
if ($LASTEXITCODE -ne 0) { exit 3 }
$commit = git -C $copy rev-parse HEAD
"Sent $commit"

}

# ============ PHASE 4: WAIT AND DOWNLOAD ============
while (-not $run) { Start-Sleep 5; $run = gh run list -R $Repository --commit $commit --json databaseId --jq '.[0].databaseId' }
# Not "gh run watch": it can hang after the run is over.
$end = (Get-Date).AddMinutes(20)
do { Start-Sleep 15; $state = gh run view $run -R $Repository --json status,conclusion | ConvertFrom-Json } until ($state.status -eq 'completed' -or (Get-Date) -gt $end)
if ($state.conclusion -ne 'success') { gh run view $run -R $Repository; exit 3 }
$out = "$project/build/online"
if (Test-Path $out) { Remove-Item $out -Recurse -Force }
# "gh run download" stalls on a slow line: twelve parts, each goes on where it stopped.
$api = "repos/$Repository/actions"
$app = (gh api "$api/runs/$run/artifacts" | ConvertFrom-Json).artifacts[0]
New-Item -ItemType Directory $out | Out-Null
$address = "header = `"Authorization: Bearer $(gh auth token 2>$null)`"" | curl.exe -s -K - -o NUL -w '%{redirect_url}' "https://api.github.com/$api/artifacts/$($app.id)/zip"
$part = [Math]::Ceiling($app.size_in_bytes / 12)
0..11 | ForEach-Object -ThrottleLimit 12 -Parallel {
    $file = "$using:out/$_.part"
    $end = [Math]::Min(($_ + 1) * $using:part, ($using:app).size_in_bytes) - 1
    foreach ($try in 1..60) {
        $from = $_ * $using:part + ((Test-Path $file) ? (Get-Item $file).Length : 0)
        if ($from -gt $end) { break }
        curl.exe -sf --speed-limit 2000 --speed-time 10 -r "$from-$end" -o "$file.new" $using:address
        if (Test-Path "$file.new") {
            $all = [IO.File]::Open($file, 'Append')
            $new = [IO.File]::OpenRead("$file.new")
            $new.CopyTo($all); $new.Dispose(); $all.Dispose()
            Remove-Item "$file.new"
        }
    }
}
$all = [IO.File]::Create("$out/app.zip")
0..11 | ForEach-Object { $one = [IO.File]::OpenRead("$out/$_.part"); $one.CopyTo($all); $one.Dispose() }
$all.Dispose()
if ("sha256:$((Get-FileHash "$out/app.zip").Hash)" -ne $app.digest) { Write-Output 'The download is damaged'; exit 3 }
Expand-Archive "$out/app.zip" $out
Move-Item -Force "$out/WiFighter.apk" "$project/build/WiFighter-$version-voices.apk"
"Run $run"
"SHA-256 $((Get-FileHash "$project/build/WiFighter-$version-voices.apk").Hash.ToLower())"
Remove-Item $out -Recurse
"Built $project/build/WiFighter-$version-voices.apk"
