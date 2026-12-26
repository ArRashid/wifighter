# 🔧 Publish a WiFighter version

> A tag builds the signed app on GitHub and puts it on the release page. Every installed public version offers it within a day.

```mermaid
flowchart LR
    A[Raise the version] --> B[Tag v1.0.1]
    B --> C[GitHub: tests]
    C --> D[GitHub: build and sign]
    D --> E[Release page]
```

## 🚨 Before you start

| Risk | Effect |
|---|---|
| Release key or password lost | Nobody can update; everybody has to install anew |
| Release key stolen | Others can publish fake updates |
| App ID changed | Phones treat it as another app |

🔐 Keep two copies of the key outside this computer. Never put it into the repository.

## 📋 Once

| What | How |
|---|---|
| Release key | `wifighter-release.keystore` and `wifighter-release.password.txt` in `~/Android/keys` |
| Secret `WIFIGHTER_KEYSTORE_BASE64` | `[Convert]::ToBase64String([IO.File]::ReadAllBytes("$HOME/Android/keys/wifighter-release.keystore")) \| gh secret set WIFIGHTER_KEYSTORE_BASE64` |
| Secret `WIFIGHTER_KEYSTORE_PASSWORD` | `(Get-Content "$HOME/Android/keys/wifighter-release.password.txt" -Raw).Trim() \| gh secret set WIFIGHTER_KEYSTORE_PASSWORD` |

## 🔧 Each version

| # | Step | Result |
|---|---|---|
| 1 | Raise `config/version` in `project.godot`, and `version/name` and `version/code` in both presets of `export_presets.cfg`; the code must be higher than in the last release | `build_release.ps1` accepts it |
| 2 | Write `fastlane/metadata/android/en-US/changelogs/<code>.txt` and a row in `CHANGELOG.md` | Text of the release |
| 3 | `pwsh tools/run_checks.ps1` | `0 failed` everywhere |
| 4 | `pwsh tools/build_release.ps1`, then try the app on a phone | `Built .../WiFighter-<version>.apk` |
| 5 | Commit, `git tag v<version>`, `git push origin main v<version>` | The workflow "Release" starts |

## 📦 F-Droid

| What | Where |
|---|---|
| Our repo for players | https://arrashid.gitlab.io/fdroid/repo |
| Its source and how it works | https://gitlab.com/ArRashid/fdroid |
| New versions | Taken from the GitHub release once a day; at once: `glab ci run -R ArRashid/fdroid -b main` |
| Main catalogue of F-Droid | Asks for 6 months of public development (from 2026-12-25) or proof of users, and a preset without the updater |

## 🧪 Check and undo

| Task | Command |
|---|---|
| Look at it | `gh release view v<version>` |
| Take it back | `gh release delete v<version> --cleanup-tag`, then publish a repaired, higher version |

| Problem | Reason |
|---|---|
| Android: "App not installed" | An app with the same ID but another key is installed: remove it first |
| The game finds no update | The tag must be `v1.2.3`, the file `WiFighter-1.2.3.apk`, and the release no draft or pre-release |
| Key or password missing | The two secrets are not set |
| "Wrong key" | Another key signed the app. Use the release key; never change `$releaseCertificate` in `build_release.ps1` to get past this |
| "version/code ... must be higher" or "changelogs/... is missing" | Step 1 or 2 was forgotten |
| "The release tags cannot be read" or "Tag ... cannot be read" | No connection to GitHub, or `git fetch --tags origin` is needed |
| "Import failed" or "Export failed" | Godot printed `ERROR:`; the lines are in the log. Repair the cause. Only a line proven harmless belongs in `$harmless` in `build_release.ps1` |
| A tag failed before "Publish" | Nothing is public. Delete the tag (`git push origin :v<version>`, `git tag -d v<version>`), repair, tag again |
| "Recordings are in the app" | A clip is outside `assets/audio/memes/`, or the wrong preset was used |
