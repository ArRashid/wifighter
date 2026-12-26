<p align="center"><img src="fastlane/metadata/android/en-US/images/featureGraphic.png" alt="WiFighter: connect karo, phir thoko" width="820"></p>

# WiFighter: offline 1v1 fighting game for Android

> Free, open source fighting game with Indian meme characters, for two friends on the same Wi-Fi or hotspot. Combos, Supers, finishers, no internet, no ads. Made with Godot 4. **[Website](https://arrashid.github.io/wifighter/)** · **[Download the APK](https://github.com/ArRashid/wifighter/releases/latest)**

| Fight | Super | Choose |
|---|---|---|
| ![Modi Ji kicks Gandhi Ji in a TV news studio](fastlane/metadata/android/en-US/images/phoneScreenshots/2.jpg) | ![Khela Hobe: Mamata Ji kicks a giant football at Rahul Ji](fastlane/metadata/android/en-US/images/phoneScreenshots/3.jpg) | ![Choosing one of five fighters and the level](fastlane/metadata/android/en-US/images/phoneScreenshots/6.jpg) |

## ⚡ Get it

| Source | Updates | Needs |
|---|---|---|
| [GitHub releases](https://github.com/ArRashid/wifighter/releases/latest) | The game tells you and installs after you agree | Android 7 or newer, 64 bit |
| [Our repo for the F-Droid app](https://arrashid.gitlab.io/fdroid/repo?fingerprint=42C225A5E328D3C0A3BC96B7F3B6A9546F1EDDA52587545A4E62D2B981C6D92C) | The F-Droid app updates it, within about a day | The same, and the F-Droid app |
| Main catalogue of F-Droid | Planned | The same |

The first two are the same file, so you can change between them freely. Friend battles need the same version on both phones.

⚠️ New and hardly tried on real phones yet. Please [tell us](https://github.com/ArRashid/wifighter/issues) how it runs on yours.

## 🎯 What is in it

| Part | Content |
|---|---|
| Fighters | Modi Ji (power), Gandhi Ji (counter), Rahul Ji (speed), Kejriwal Ji (trouble) and Mamata Ji (striker), each with own powers, a Super and a finisher |
| Power bars | Three for each fighter, each filled in its own way. A full bar opens one power; all three open the Super |
| Modes | Friend battle, solo (Easy, Medium, Hard), Learn to Fight, practice; two players on one PC. Tournament is planned |
| Stage | The loudest news studio of India |
| Joining | Search the Wi-Fi, scan a QR code, or type the address |
| Network | Rollback: your own buttons answer quickly, even on a poor line |
| Controls | Touch buttons you can move, keyboard, gamepad; warnings show how to defend |

## 🥊 Moves

| Button | Modi Ji | Gandhi Ji | Rahul Ji | Kejriwal Ji | Mamata Ji |
|---|---|---|---|---|---|
| Special | Mic Drop | Salt Wave | Aloo Toss | Khaansi Cloud | Penalty Kick |
| Forward + Special | Jhappi Grab | Lathi Sweep | Bharat Jodo Dash | Jhaadu Sweep | Scooty Ride |
| Down + Special | 56-inch Chest | Charkha Shield | Escape Velocity | Dharna | Cholbe Na! |
| Back + Special | Godi Media, or Andhbhakt | | | | |
| Super, all bars | Surprise Landing | Dandi March | Sona Machine | Free Bijli | Khela Hobe! |

## 🔧 Run it from source

| Step | Command | Result |
|---|---|---|
| 1. Get [Godot 4.8](https://godotengine.org/download) | `godot --version` | `4.8.stable` |
| 2. Import | `godot --headless --path . --import` | Takes some minutes the first time |
| 3. Play | `godot --path .` | The title opens |
| 4. Test | `pwsh tools/run_checks.ps1` | `0 failed` in every line |

## 🧩 Help to make it better

| You want to | Read |
|---|---|
| Report a bug or an idea | [Issues](https://github.com/ArRashid/wifighter/issues) |
| Change code, fighters or sounds | [CONTRIBUTING.md](CONTRIBUTING.md) |
| Understand how it works | [CLAUDE.md](CLAUDE.md) |
| Add your own voice clips | [docs/guide-voice-clips.md](docs/guide-voice-clips.md) |
| Publish a version | [docs/runbook-wifighter-release.md](docs/runbook-wifighter-release.md) |
| Report a security problem | [SECURITY.md](SECURITY.md) |

## ⚖️ Licence

| Part | Licence |
|---|---|
| Code | [GPL-3.0-or-later](LICENSE) |
| Models, pictures, sounds, letters | CC0, CC BY, OGA-BY and OFL: [assets/CREDITS.md](assets/CREDITS.md) |

A parody made for fun. It is not connected to, or approved by, any person, party, film or TV channel. The lines are jokes and quotes in subtitles; no real person's voice is in this open edition.

## Two editions

| Edition | Voices | For whom |
|---|---|---|
| Open: this repository | Subtitles, grunts, effects | Everyone |
| Closed | Voice clips, not part of this repository | Only people with permission, see the [website](https://arrashid.github.io/wifighter/#editions) |
