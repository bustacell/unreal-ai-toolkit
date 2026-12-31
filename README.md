# Unreal AI Toolkit

> **New here? Read [START-HERE.md](START-HERE.md)**: from zero to your first Unreal floor plan in about 15 minutes,
> no coding needed.
>
> **Download:** the [latest release](../../releases/latest) has the whole toolkit as one ZIP (a new one is published
> with every update), or clone the repository.
>
> **Status: early public preview.** The Unreal (1998) sister of the UT99, UT2003 and UT2004 AI Toolkits, built with
> an AI coding agent (Claude Code). Expect rough edges.
>
> **No game content is included.** You need your own copy of Unreal or Unreal Gold. Maps and textures are read from
> *your* install at run time and never redistributed. Unreal is © Epic Games, Inc. This is an unofficial fan project,
> not affiliated with or endorsed by Epic Games or OldUnreal. See [NOTICE.md](NOTICE.md).
>
> **Your install stays untouched** by the map atlas (it only reads). The map generator writes new maps into your
> `Maps` folder: use a separate copy of Unreal if you want to keep yours clean. The bot film adds its package
> `DDFilm.u` and its own settings copies (`DDFilm.ini`, `DDFilmUser.ini`) to `System`; `Unreal.ini` and `User.ini`
> are never changed.

Tools for the original Unreal (Unreal Gold: Unreal and Return to Na Pali, OldUnreal patch 227), built the same way as
the UT99, UT2003 and UT2004 AI Toolkits but kept apart from them. Two modules:

- **Map atlas**: top-down floor plans (PNG + SVG) and website data for every `.unr` map, read straight from the
  binary packages: floors by height, items, monsters by family, the level start and the exit to the next map, lifts,
  teleporters and bot paths. All 102 maps of Unreal Gold draw, plus a **campaign world map** that lays out the
  single-player levels in the order their exits lead.
- **Map generation**: maps written as Python programs, built into playable `.unr` files through UnrealEd.
- **Bot film**: bots filmed by an automatic director, on deathmatch maps against each other and on campaign levels
  against the monsters, cut into a highlight reel.

Made for Claude Code: the skills `/start`, `/map-atlas`, `/map-gen` and `/bot-film` (`.claude/skills/`) walk an agent
through them.
Also works with **Codex** ([AGENTS.md](AGENTS.md), skills in `.agents/skills/`): type `$start`.

**New to coding agents?** Follow [START-HERE.md](START-HERE.md): install Claude Code, open this folder
and type `/start`. The agent checks your setup and draws your first floor plan with you. `python tools/start.py`
runs the same check without an agent.

## Map atlas

```powershell
python -m pip install -r requirements.txt
python tools\start.py --game "C:\UnrealGold"            # writes unrealRoot into config.json
python tools\atlas\map_atlas.py NyLeve --paths           # one map: output\atlas\NyLeve\NyLeve.png + .svg + .atlas.json
python tools\atlas\map_atlas.py --all --jobs 8           # every map (about 4 minutes with 8 processes)
python tools\atlas\campaign.py                           # campaign world maps in output\campaign
python tools\atlas\site_export.py output\atlas output\site\map-atlas-unreal   # website data
```

The atlas JSON has the UT99 layout (`map, info, bounds, levels, floors, walls, things, movers, nav`), so the UT99
drawing code and website work on it.

## What is read

| Part | Source in the `.unr` |
|---|---|
| Floors, walls | Level BSP (`Model`): inline arrays in newer packages, separate `BspNodes`/`BspSurfs`/`Vectors`/`Verts` objects in the old ones (version 60/61) |
| Items | weapons (Dispersion Pistol, Automag, Stinger, ASMD, Eightball, Flak Cannon, Razorjack, GES Bio Rifle, Sniper Rifle, Minigun; Return to Na Pali: Combat Assault Rifle, Grenade Launcher, Quadshot), ammo, health (Bandages, Nali Fruit, Health Pack, Super Health), armor and suits, power-ups (Amplifier, Invisibility, Jump Boots, Scuba Gear, Flares, Seeds, Translator, ...) |
| Creatures | every monster, grouped in families: Skaarj, Brute/Behemoth, Krall, Mercenary, bosses (Titan, Warlord, Queen), flyers, water creatures, small creatures; Nali, cows and rabbits as friendly; creature factories |
| Start and exits | the single-player `PlayerStart`; `Teleporter`s whose URL names another map (`exitTo`, resolved to the map file) |
| Lifts, teleporters | `Mover` brushes with their key positions; local teleporters |
| Bot paths | `ReachSpec` records of the level (`Start`, `End`, `Distance`, `reachFlags`) |
| Level info | `LevelInfo` Title, Author, IdealPlayerCount, Song |

Monster counts include all difficulty levels.

## Campaign world map

`campaign.py` follows the exits: a campaign starts at a map that no other map leads to and that has an exit itself,
and is walked depth first. The result is one sheet per campaign (39 levels of Unreal from Vortex2 to Endgame, 20 of
Return to Na Pali from Intro1 to End) and `campaigns.json` with each map's place, title, exits, monster and item
counts. Deathmatch, menu and intermission maps stay outside.

## Website data

`site_export.py` writes the same layout as the UT99 Map Atlas website: `data/catalog.json` (one entry per map with
stats, weapon list, monster families, thumbnail outline), `data/maps/<id>.json` (levels with outlines, merged floor
polygons, things, lifts, bot paths, campaign place), `svg/<id>/*.svg` and the campaign sheets. The extra fields for
Unreal are described in its docstring.

## Map generation

```powershell
python tools\mapgen\nali_shrine.py output\mapgen\AIShrine.t3d
python tools\mapgen\map_check.py output\mapgen\AIShrine.t3d            # layout check before the build
.\tools\mapgen\Build-Map.ps1 -T3D output\mapgen\AIShrine.t3d -Map AIShrine -TexturePackages Ancient
python tools\atlas\map_atlas.py AIShrine --paths                        # check the result as a floor plan
```

`nali_shrine.py` is the example: a single-player level with an entry chamber, a shrine hall with galleries and
stairs, pillars, torches, items, monsters, path nodes and an exit teleporter to the next map. `t3d.py` writes convex
CSG brushes with world-aligned textures, lights and actors. `Build-Map.ps1` starts UnrealEd, imports the `.t3d`
through the command bar, runs the menu command Build > Build All with window messages (no mouse or keyboard), saves
the map and closes the editor. UnrealEd must be closed before a build. `map_check.py` also checks a built `.unr` for
z-fighting.

## Bot film

```powershell
.\tools\mapgen\Build-DDFilm.ps1                                          # once, with Unreal closed
.\tools\mapgen\Film-Map.ps1 -Map SkyTown -Seconds 150 -Bots 5            # one take, the game takes the screen
python tools\mapgen\film_pick.py reel.mp4 take1.mp4 take2.mp4 --seconds 60
```

`Film-Map.ps1` starts Unreal with the `DDFilm` package: a spectator director that cuts between first-person, chase,
gliding and fixed TV-camera shots of whoever is fighting, while ffmpeg records the game window at 60 fps. `Dm*` maps
run a deathmatch. Every other map runs **Bot Expedition**: the bots are one team, armed with a random weapon each,
appear near groups of hostile monsters and hunt them; Nali and other peaceful creatures are left alone.
`film_pick.py` cuts the best moments of several takes into one reel. Needs Unreal 227 (its Direct3D 11 renderer),
ffmpeg 8 or newer and Python with `opencv-python`. `Unreal.ini` and `User.ini` stay untouched: takes run with copies.
Details and traps: the `/bot-film` skill.

## Characters and maps to Blender (glTF)

`tools\unrealizer.py` exports characters (with skeleton and every animation) and whole maps of your own Unreal install
to glTF, which Blender and most 3D programs open. It runs [Unrealizer](https://github.com/urpackage-org/Unrealizer), a
separate GPL-3.0 program by other authors that is not part of this toolkit: download its Windows `.zip` from its
releases page, unpack it anywhere and set `"unrealizer"` in `config.json` to the path of `unrealizer.exe`.

```
python tools\unrealizer.py check
python tools\unrealizer.py map Vortex2 --preview
```

Files go to `output\unrealizer\`; `--preview` also renders a still with Blender (`"blender"` in `config.json`). The
exports are made from the game's own assets: keep them for your own projects, never commit or publish them.

Maps convert; characters of a 227-patched Unreal Gold do not (an Unrealizer limit at version 0.3.32).

## A level from outside (X-ray)

```
blender -b --factory-startup -P tools\xray\xray.py -- SkyCaves output\skycaves.png
blender -b --factory-startup -P tools\xray\xray.py -- SkyCaves output\skycaves.mp4 --seconds 12
```

Draws the real map with its own textures and light from anywhere: from outside with the rooms lying open, as a slow turn
or along a stored camera move. Needs Blender, FFmpeg and a graphics card, not the running game. See `docs\XRAY.md`.

`python tools\xray\xray_spot.py` finds out where an old screenshot of a map was taken, so you can film the same view again.

For matched shots with a staged runner or a trace in the game, see [Frame takes](docs/FRAME-TAKES.md).
For the archive survey, cutaway renderer and remaster checks, see [Sightlines](docs/SIGHTLINES.md).

## Tests

```powershell
python -m unittest discover -s tests      # made-up data, no game needed
```

## Not done yet

- Level split for maps with stacked rooms (most maps draw as one level).
- A camera flight through a map, as in the other toolkits.
