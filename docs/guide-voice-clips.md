# 🎙️ Your own voice clips

> The fighters speak in subtitles. Put recordings into one folder, build the game, and they speak aloud.

Recordings of politicians, films and TV belong to others, so this repository has none. Use only what you may use, and do not send it in a pull request.

## 🔧 Add a clip

| # | Step | Detail |
|---|---|---|
| 1 | Choose a line | The names are in `TEXTS` in `match/voices.gd`, for example `modi/sab_changa` |
| 2 | Save the recording | `assets/audio/memes/game/modi/sab_changa.ogg`, Ogg Vorbis, mono. Git ignores this folder |
| 3 | Set its length | `SECONDS` in `match/voices.gd`, within 0.02 s |
| 4 | Check | `pwsh tools/run_checks.ps1 -Only test_voices` |
| 5 | Build | `godot --headless --path . --export-debug "Private" build/WiFighter-debug.apk` |

A clip that is missing stays a subtitle, so you can start with a single one.

## 📋 Rules of the voices

| Rule | Reason |
|---|---|
| A clip must be shorter than `room` of its moment in `MOMENTS` | Otherwise it is never chosen |
| `modi/`, `gandhi/`, `rahul/`, `kejriwal/` and `mamata/` are only for that fighter, `common/` for the studio | One person, one voice |
| The preset "GitHub" leaves the clips out | The public app stays free |
