# WiFighter

1v1 fighting game with Indian meme characters, for friends on the same Wi-Fi. Open source (GPL-3.0): https://github.com/ArRashid/wifighter
Godot 4.8, typed GDScript, mobile renderer. Funny looks, fair rules: comedy never decides a fight.

## Two editions, always both, same version (user rule)

| | Open | Closed |
|---|---|---|
| Preset, app ID | "GitHub", `io.github.arrashid.wifighter` | "Private", `com.wifighter.game` |
| Recordings | Never | All, `assets/audio/memes/` |
| Built by | Tag, public repository | `tools/build_online.ps1`, repository `wifighter-private`, never public |
| Google Drive folder | `WiFighter Open`: anyone with the link | `WiFighter`: only people with permission |
| Updates | From GitHub in the game | Message in the game opens the Drive folder |

## Structure

| Folder | Holds |
|---|---|
| `sim/` | The rules. Whole numbers only, no nodes. `fighters.gd` has all balance numbers |
| `view/` | 3D picture of the state: fighters (`fighter_model.gd`, clips, props, `fighter_face.gd` expressions, `fighter_shape.gd` cloth, `fighter_paint.gd` second colour, `fighter_looks.gd` what differs per fighter), crowds (`crowd_view.gd`), news studio "KAL TAK" (`studio*.gd`), shots, camera (`camera_*.gd`), effects (`effect_*.gd`, `hit_flash.*`). `puppet.gd` is only the fallback |
| `match/` | Fight scene, `profile.gd` (level, achievements, skill; never changes a fight), keyboard and gamepad (`player_keys.gd`, `stick_reader.gd`, `input_latch.gd` for quick taps, `haptics.gd`), practice opponent, computer opponent (`computer.gd`, difficulty in `SKILLS`), sounds and meme voices (`voices.gd`, `sound_settings.gd`) |
| `network/`, `qr/` | Friend battle: discovery, connection (`friend_link.gd`), staying on the Wi-Fi (`wifi_link.gd`), rollback (`net_match.gd`), version check; QR code. Adapted from Nearfire |
| `update/` | Updates from GitHub, only in the preset "GitHub" (feature `updater`) |
| `ui/` | Look of everything (`ui_theme.gd`, `game_button.gd`, `dialog.gd`), logo (`logo.gd`, picture from `tools/build_logo.py`), signs on buttons (`sign.gd`), `disclaimer_panel.gd` (first start and settings), `lesson.gd` (Learn to Fight), profile (`profile_*.gd`, `progress_strip.gd`), menu pages (`menu_*.gd`) over a living studio (`menu_stage.gd`), VS card, screen wipe, friend battle screens (`friend_*.gd`), bars and ticker (`hud.gd`), touch buttons (`touch_pad.gd`, `pad_editor.gd`, `controls_panel.gd`), gamepad in menus (`pad_focus.gd`), pause, result, settings, move list, practice tools |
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
| Cancel order | Punch, second punch, uppercut, kick, second kick, special, Super; hold up after the uppercut for an air combo; only after touching the opponent |
| Directions | What was held at the press counts; up to 3 ticks late still changes a Special |
| Block | Hold Block: stops all but grabs. Hold back: also blocks, low attacks need down-back, jump attacks standing; earns more power |
| Perfect block | Block pressed at most 8 ticks before the hit: no damage, free sooner |
| Warnings | `FightSim.danger_for(i)` says what comes; `hud.gd` shows it, the computer never reads it |
| Three bars, 0 to 100 | Own ones for each fighter: name, nature, move, rate in `fighters.gd` (`add_bar`), natures in `power_bar.gd`, points in `FightSim._learn()` and `_fill()`. Start empty, stay between rounds; the first is the fastest |
| Full bar | Opens its special, always strong (`power = {}` in `fighters.gd`). Not full: locked, the press only gives `Event.LOCKED`. Specials without a bar are always free |
| Used bar | Grey (`used_*`), fills again over the grey. All three full or grey: Super (`super_ready()`), which clears everything |
| Lost connection | After 2 s of silence the guest connects again every 3 s; the fight waits up to 60 s (`NetConfig`). `WifiLink.hold()` runs every 3 s, because a Wi-Fi that returns is a new network for Android |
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
| Build the version with all voices online | `pwsh tools/build_online.ps1`: private repository `wifighter-private`, never public; result in `build/`. After the upload to Drive `-Announce` tells the installed apps (`updates.json` beside the recordings) |
| Build the public APK | `pwsh tools/build_release.ps1`; publishing: `docs/runbook-wifighter-release.md` |
| Test friend battle on a bad line | `NET_FIGHTS=40`, then `pwsh tools/run_checks.ps1 -Only test_net_match` |
| Draw logo and app icons | `uv run --no-project --with pillow python tools/build_logo.py` |
| Install on a phone | `adb install -r build/WiFighter-debug.apk` |

Keys: player 1 WASD, J punch, K kick, L special, I grab, O super, U dash, Space block. Player 2 arrows, numpad 1, 2, 3, 5, 6, 4, 0.
Gamepad: X punch, A kick, B special, Y grab, RB super, LB dash, triggers block, Start pause; changeable in Settings, Controls.

## Never do

- Never use floats, `randf`, time or physics nodes in `sim/`: two phones would see different fights.
- Never add a changing value to the simulation without saving it (`FighterState.FIELDS`, `FightSim.save`).
- Never give the computer extra health, damage or a look at the player's buttons; it only reacts faster.
- Never change a message or packet without raising `NetConfig.PROTOCOL`.
- Never play a sound or show an effect straight from `sim.events` in a friend battle: replayed ticks would repeat it. Use what `link.play()` returns.
- Never read `TouchPad.bits` or `Input` for the fight: use `take()` and `PlayerKeys.read()` once per tick, or quick taps are lost.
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
7. ✅ Mamata Ji, second powers of Modi Ji, dash and long combos, cinematic camera, new controls (version 1.2)
8. ✅ Logo, Block button with warnings and lesson, new menu, profile (version 1.3)
9. ✅ Three own bars for each fighter that open the powers (version 1.5, public; not yet tried on phones by us)
10. Open: tournament (announced in the menu), kurta of Modi Ji (needs a new skirt mesh), more stages
