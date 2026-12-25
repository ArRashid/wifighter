# 🧩 Contributing to WiFighter

> Everybody can help: code, fighters, stages, sounds, tests on phones, or a clear bug report.

## 🗺️ From idea to release

```mermaid
flowchart LR
    A[Issue: say what you plan] --> B[Fork and branch]
    B --> C[Change and test]
    C --> D[Pull request]
    D --> E{Checks green and reviewed?}
    E -->|No| C
    E -->|Yes| F[Merged into main]
    F --> G[Next release]
```

Small fixes need no issue. For a new fighter, stage or mode, open one first, so that nobody works for nothing.

## 📋 Before you open a pull request

| Check | How |
|---|---|
| All tests pass | `pwsh tools/run_checks.ps1` |
| Network changes survive a bad line | Set `NET_FIGHTS=40`, then `pwsh tools/run_checks.ps1 -Only test_net_match` |
| Pictures of what changed | `tools/screen_pictures.gd` and `tools/take_pictures.gd` |
| Tried on a phone, if it is about touch or speed | Name the phone in the pull request |

## 🔧 Rules for code

| Rule | Reason |
|---|---|
| Type every variable | Errors show before the game runs |
| Only whole numbers in `sim/`, no `randf`, no time, no nodes | Two phones must see the same fight |
| Save every changing value of the simulation | Rollback goes back in time |
| Raise `NetConfig.PROTOCOL` when messages change | Old versions get a clear answer |
| The computer opponent only reacts faster, never cheats | Funny looks, fair rules |

How it works inside: [CLAUDE.md](CLAUDE.md).

## 🎨 Rules for models, pictures and sounds

| Licence | Welcome? |
|---|---|
| CC0, public domain | ✅ Best |
| CC BY, MIT, OFL | ✅ With the author's name in `assets/CREDITS.md` |
| CC BY-SA, GPL | ⚠️ Ask in an issue first |
| Any "NC" or "ND", ripped from other games, films or TV, or no licence | ❌ Never |
| Recordings, cloned or imitated voices of real people | ❌ Never; see [docs/guide-voice-clips.md](docs/guide-voice-clips.md) |

## 🙂 Rules for humour

Friendly parody that everybody can laugh about. No hate, no religion, no caste, no party advertising, no blood.

## ⚖️ Licence of your work

By opening a pull request you agree that your code is published under GPL-3.0-or-later. Models, pictures and sounds keep the licence you name in `assets/CREDITS.md`.
