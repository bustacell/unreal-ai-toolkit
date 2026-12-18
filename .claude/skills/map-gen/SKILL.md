---
name: map-gen
description: Build a playable Unreal (Unreal Gold, OldUnreal 227) map from code with the Unreal AI Toolkit - write the layout as a Python program that emits brushes, lights, items, monsters, player starts, path nodes and an exit teleporter as .t3d, check the layout, build it through UnrealEd (Build All: geometry, BSP, lighting, paths) without touching the mouse, then check it with the map atlas floor plan and a short game run. Use when the user wants to make or change an Unreal map from code, or asks for a generated Unreal level.
---

# Map generation (Unreal AI Toolkit)

You write an Unreal map as a Python program in `tools/mapgen/`, turn it into `.t3d` text, build it into a `.unr` and
check it. Read `CLAUDE.md` first. Talk to the user in plain words.

Start from `tools/mapgen/nali_shrine.py` (AIShrine: entry chamber, shrine hall with two galleries and stairs, dais,
pillars, torches, items, monsters, path nodes, exit teleporter). `t3d.py` is the library under it (convex brushes,
prisms, stairs, lights, actors, world-aligned `Tex`). Textures use short names from packages passed to the build
with `-TexturePackages` (e.g. `Ancient`); a name that is not loaded imports silently as the default texture.

## Steps

1. **Layout.** Write or change the generator. Heights above the floor: player starts 40, items 24 to 48, monsters 48
   to 64 (bigger ones higher), path nodes 40 above the floor under them (also on stairs). A single-player level
   needs exactly one `PlayerStart` without `bSinglePlayerStart=False`; extra starts for coop/deathmatch get it.
   An exit is a `Teleporter` with `URL="NextMap#"` (the `#` makes it a level change).
2. **T3D.** `python tools\mapgen\nali_shrine.py output\mapgen\Name.t3d`
3. **Check.** `python tools\mapgen\map_check.py output\mapgen\Name.t3d`: brushes, reachable floors, path nodes in
   solid geometry. Fix every ERROR and WARN.
4. **Build.** `.\tools\mapgen\Build-Map.ps1 -T3D output\mapgen\Name.t3d -Map Name -TexturePackages Ancient`.
   UnrealEd must be closed. Its window opens for a minute and closes again; tell the user. Then
   `python tools\mapgen\map_check.py "<unrealRoot>\Maps\Name.unr"` looks for z-fighting.
5. **Floor plan.** `python tools\atlas\map_atlas.py Name --paths` and look at the PNG: every floor reached, items
   and monsters where planned, the start and the exit, a connected bot path network.
6. **Game run.** Start `Unreal.exe "Name?Difficulty=1" -windowed` from `System\` (the game takes the screen; say so),
   look at a screenshot and the end of `System\Unreal.log`. Close the game you started afterwards.

## Traps

- In UnrealEd 227 only the menu command Build > Build All builds; MAP REBUILD and BSP REBUILD typed into the command
  bar leave the BSP empty. The build script sends the menu command as a window message.
- A brush model named `Model1` collides with the level BSP: keep `t3d.py`'s `GenBrushModelN` names.
- UnrealEd's `FILE=` stops at the first space: the `.t3d` path must not contain spaces (the script refuses it).
- Monsters see an idle player quickly: a player standing still at the start may die before you look.
