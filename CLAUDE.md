# WiFighter

1v1 fighting game with Indian meme characters, for friends on the same Wi-Fi. Open source (GPL-3.0): https://github.com/ArRashid/wifighter
Godot 4.8, typed GDScript, mobile renderer. Funny looks, fair rules: comedy never decides a fight.

## Structure

| Folder | Holds |
|---|---|
| `sim/` | The rules. Whole numbers only, no nodes. `fighters.gd` has all balance numbers |
| `view/` | 3D picture of the state: fighters (`fighter_model.gd`, clips, props, `fighter_face.gd` expressions, `fighter_shape.gd` cloth, `fighter_paint.gd` second colour, `fighter_looks.gd` what differs per fighter), Dandi crowd (`crowd_view.gd`), news studio (`studio*.gd`), shots, camera. `puppet.gd` is only the fallback |
| `match/` | Fight scene, keyboard and gamepad, practice opponent, computer opponent (`computer.gd`, difficulty in `SKILLS`), sounds and meme voices (`voices.gd`, `sound_settings.gd`) |
| `network/`, `qr/` | Friend battle: discovery, connection (`friend_link.gd`), rollback (`net_match.gd`), version check; QR code. Adapted from Nearfire |
| `update/` | Updates from GitHub, only in the preset "GitHub" (feature `updater`) |
| `ui/` | Look of everything (`ui_theme.gd`, `game_button.gd`, `dialog.gd`), menu pages (`menu_*.gd`) over a living studio (`menu_stage.gd`), VS card, screen wipe, friend battle screens (`friend_*.gd`), bars and ticker (`hud.gd`), touch buttons, pause, result, settings, move list, practice tools |
| `assets/` | Characters and moves, studio (build scripts in `studio/build/`), fonts, sounds, `CREDITS.md`. `audio/memes/` is private and ignored by git |
| `website/`, `fastlane/`, `.github/`, `docs/` | Page, store texts and pictures, checks and releases, guides |
| `tests/`, `tools/` | Tests; checks, pictures, icon |

## How it works

```mermaid
flowchart LR
    Input[Touch, keys, pad, practice opponent] -- bits per tick --> Sim[FightSim.step, 60 a second]
    Sim -- state --> World[FightWorld: 3D]
    Sim -- events --> Hud[Hud and Sounds]
    Sim -- save and restore --> Net[NetMatch: rollback]
    Net -- inputs only --> Friend[Friend's phone, same fight]
```

| Rule | Value |
|---|---|
| Cancel order | Punch, second punch, kick, special, Super; only after touching the opponent |
| Block | Hold back; low attacks need down-back, jump attacks need standing |
| Power | 3 parts; holding Special costs 1, Super costs all |
| Super after a hit | `_shock` holds the opponent until it lands |

## Commands

| Task | Command |
|---|---|
| All checks | `pwsh tools/run_checks.ps1` |
| Play | `godot --path .` |
| Pictures of every move | `godot --path . --script tools/take_pictures.gd -- <folder>` |
| Pictures of every screen | `godot --path . --script tools/screen_pictures.gd -- <folder> menu`, also `fight`, `friend` |
| New pictures of the fighters | `tools/make_portraits.gd -- <folder> [fighter]`, then `tools/make_portraits.py` |
| Who says what in whole matches | `godot --headless --path . --script tools/voice_timeline.gd -- 24 timeline.json` |
| Build the private APK, with recordings | `godot --headless --path . --export-debug Private build/WiFighter-debug.apk` |
| Build the public APK | `pwsh tools/build_release.ps1`; publishing: `docs/runbook-wifighter-release.md` |
| Test friend battle on a bad line | `NET_FIGHTS=40`, then `pwsh tools/run_checks.ps1 -Only test_net_match` |
| Install on a phone | `adb install -r build/WiFighter-debug.apk` |

Keys: player 1 WASD, J punch, K kick, L special, I grab, O super. Player 2 arrows, numpad 1, 2, 3, 5, 6.

## Never do

- Never use floats, `randf`, time or physics nodes in `sim/`: two phones would see different fights.
- Never add a changing value to the simulation without saving it (`FighterState.FIELDS`, `FightSim.save`).
- Never give the computer extra health, damage or a look at the player's buttons; it only reacts faster.
- Never change a message or packet without raising `NetConfig.PROTOCOL`.
- Never play a sound or show an effect straight from `sim.events` in a friend battle: replayed ticks would repeat it. Use what `link.play()` returns.
- Never change scenes directly from a button: use `ScreenWipe.to()` or `VersusCard.open()`. Only a friend rematch reloads at once.
- Never let a fighter speak with another person's voice; film and TV lines belong to the studio and only play in pauses.
- Never put recordings of real people, films or TV into git or the preset "GitHub"; without them `Voices.stream_of()` gives silence with a subtitle.
- Never rename the APK or tag of a release: `ReleaseInfo` accepts only `v1.2.3` with `WiFighter-1.2.3.apk`.
- Never let `view/` or `ui/` change the fight. Exception: practice tools.
- Never trust exit code 0 from Godot alone: `ERROR:` in the output is a failure.

## Build order

1. ✅ Fighting test: rules, two fighters, practice, touch
2. ✅ Computer opponent: Easy, Medium, Hard
3. ✅ Friend battle over Wi-Fi with rollback (tested between two programs on a PC, not yet on phones)
4. ✅ Real 3D characters and news studio
5. ✅ Meme clips in each fighter's own voice, finishers, new screens (version 1.0; not yet heard or tried on phones by us)
6. ✅ Rahul Ji and Kejriwal Ji (version 1.1; own models, not yet tried on phones by us)
7. Open: kurta of Modi Ji (needs a new skirt mesh), then tournament, more stages
