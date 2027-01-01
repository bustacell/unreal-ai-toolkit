---
name: bot-film
description: Film bots on an Unreal (Unreal Gold, OldUnreal 227) map with the Unreal AI Toolkit - on a deathmatch map the bots fight each other, on a campaign level they fight their way through the level's monsters as one armed team; a director cuts to whoever is fighting (first person, chase camera, gliding drone camera, fixed TV cameras), ffmpeg records the game window at 60 fps and a picker cuts the best moments of several takes into a highlight reel. Use when the user wants gameplay footage, a trailer clip or a highlight reel of an Unreal map, asks to "film the bots" or wants bots against monsters.
---

# Bot film (Unreal AI Toolkit)

Three tools in `tools/mapgen/`, one chain: **director** (package `DDFilm`) -> **recorder** (`Film-Map.ps1`) ->
**picker** (`film_pick.py`). Read `CLAUDE.md` first. Talk to the user in plain words.

Needs: Unreal Gold with the OldUnreal 227 patch (its Direct3D 11 renderer), `DDFilm.u` in the game's `System`
folder (`.\tools\mapgen\Build-DDFilm.ps1`, game closed), ffmpeg 8 or newer on PATH, Python with `opencv-python` and
`numpy`. Unreal.ini and User.ini stay untouched (the run uses copies).

## Steps

1. **Pick the map.** `Dm*` maps run a deathmatch. Every other map runs **Bot Expedition** (`DDFilm.DDQuestGame`):
   the bots are one team against the level's monsters. Good levels have many hostile monsters on open ground:
   SkyTown, Dig, DasaCellars, Foundry, ExtremeDark, ExtremeCore, Glathriel2. The map atlas (`/map-atlas`) shows
   where the monsters are. Intro, credit and menu maps are refused.
2. **Record takes.** Each take is one match:
   `.\tools\mapgen\Film-Map.ps1 -Map SkyTown -Seconds 150 -Bots 5`
   The game window takes the screen for the whole take and quits by itself; tell the user, and that the screen must
   stay unlocked. Record 2-3 takes. Add `-Sound` for the game's own sound (see Traps).
   Output: `output\mapgen\film\<Map>\take-<time>.mp4` + `.cuts.txt` (every cut: seconds since rolling, subject, shot
   type; every kill: `ForgeFilm kill <seconds> <killer|victim|off> <killer> > <victim>`, the third word says whether
   the pawn on camera made the kill, died, or the kill happened elsewhere; monsters count too).
3. **Check the takes** before anything else: pull a frame every few seconds into a contact sheet and look at it.
   A take must show the game only, and in an expedition the bots must meet monsters (kills in the log).
4. **Reel.** `python tools\mapgen\film_pick.py reel.mp4 take1.mp4 take2.mp4 --seconds 60 --clip 4.5`
   Writes the reel (1920x1080, 60 fps, fades) and `reel_sheet.png`. Look at the sheet; rerun with other takes if
   clips show walls or nothing happening. Kills on camera raise a clip's score.
5. **Before a film goes out** (a reel, or anything cut from it), check the finished file:
   `python tools\flash_check.py reel.mp4` (too many flashes can trigger seizures) and, if it has sound,
   `python tools\av_sync.py reel.mp4`. Exit code 1 = fix it first; 2 from `av_sync.py` = **not measured, not passed**.
   `python tools\frame_check.py reel.mp4 --sheet odd.jpg` shows faults that last only one to three pictures; with subtitles,
   `python tools\subtitle_preview.py reel.mp4 reel.srt` shows what they cover.
   What to do then, and tips for longer films: `docs/FINISH-A-FILM.md`.

## Bot Expedition

- Every bot gets one random weapon at full ammo on top of the Dispersion Pistol (ASMD, Eightball, Stinger, Flak,
  Minigun, Razorjack): with the pistol alone the first Krall Elite wins.
- Bots appear on a path node near a group of hostile monsters (not closer than 750 units to any, never in water or
  a pain zone), and come back there after a death. A level's start is often a room that only the player's progress
  opens (triggers, keys, scripted doors): bots that start there never meet a monster.
- Every 2 s, a bot without a fight is sent to hunt the nearest hostile monster it can reach. A bot that stays in
  one place for 8 s without seeing an enemy drops in again elsewhere, unless the camera is on it.
- Nali, cows, rabbits, birds, fish and every monster that does not hate the player are left alone.
- The log has `ForgeFilm hunt <seconds> <bot> > <monster> <distance>` and `ForgeFilm unstuck <seconds> <bot>` lines
  in `System\DDFilm.log` (not in the cuts file): many unstuck lines mean the level is mostly locked doors.

## Director

Every few seconds it scores the fighters (sees its enemy, firing, health) and cuts to the best. Monsters are only
followed while they fight a bot, so two monsters brawling never take over the film. Shot types: **pov** (bots only,
only in a fight, share `-Pov`), **chase**, **drone** (a gliding camera, distance scaled to the subject's size) and
**fixed** (a TV camera above a path node 300-1000 units away that sees the subject). The HUD and console stay hidden;
Esc ends the take.

## Traps

- After an update of the toolkit, rebuild `DDFilm.u` (`Build-DDFilm.ps1`, game closed).
- In 227, `ucc make` takes `make` as a package name: the build runs `ucc Editor.MakeCommandlet`.
- The window capture gets about 5 pictures a second from 227's OpenGL renderer: takes use the Direct3D 11 renderer
  (`-Renderer`). Campaign levels are dark on video: takes run at brightness 0.65 (`-Brightness`).
- Unreal shows a small start-up dialog first: the recorder waits for the game's view window (class
  `...ViewportWindow`) to stand for a second. 227 does not flush its log while it runs, so the log cannot tell when the
  match started.
- A `System\Running.ini` left over from a crash opens the recovery dialog: the recorder moves it to
  `runtime\Running.ini.bak`.
- Game sound: `-Sound` (needs `pip install soundcard`) records what the default output plays (WASAPI loopback). On
  many sound cards that is the sound AFTER the Windows volume: at a low volume the take is silent (the recorder
  warns). Ask the user before changing any volume, and say that everything the computer plays lands in the take.
- UnrealScript has no exponent literals: `1e9` compiles silently as 1.
