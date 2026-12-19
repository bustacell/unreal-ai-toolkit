---
name: start
description: First steps with the Unreal AI Toolkit for a newcomer. Check Python, packages and the Unreal Gold folder, write config.json, draw a first floor plan of a stock map, then suggest prompts to try. Use when someone opens the toolkit for the first time, asks how to begin, or says it does not work yet.
---

# Getting started with the Unreal AI Toolkit

The person may never have used a coding agent, a terminal or Python. Speak plainly, one step at a time, and say
what each command does before you run it. No jargon without a one-line explanation. Keep every reply short.

## 1. Say what this is

In two or three sentences: this toolkit lets an AI agent draw floor plans of any Unreal or Return to Na Pali map
(monsters, items, the level start and exit, bot paths), lay out the whole campaign as a world map, and build new
levels from a description. It needs the person's own Unreal install. The atlas only reads it; a generated map is
written into its `Maps` folder.

## 2. Check the computer

Run `python tools/start.py` and read its output to the person in plain words.

- `python` not found, or the Microsoft Store opens: Python is missing. Install it for them; they should not have to
  type anything. Say what it is and that it is free, ask once for Python and the packages together, then run
  `winget install -e --id Python.Python.3.12 --source winget --scope user --accept-package-agreements --accept-source-agreements`
  (only for this Windows user, no admin rights; the two last options accept the package's terms, so say that too).
  This session does not see the new PATH yet. Don't make them restart now: use the full path
  `%LOCALAPPDATA%\Programs\Python\Python312\python.exe` wherever a guide says `python`, and say at the end that plain
  `python` works once they reopen the agent. If winget is missing or fails, open https://www.python.org/downloads/ with
  them and have them tick "Add python.exe to PATH" in the installer.
- Missing packages: ask, then run `python -m pip install -r requirements.txt`.
- `[found]`: show the path and ask whether it is their Unreal, then run the `--game` line it printed.
- `[not found]`: ask where Unreal is installed (the folder with `System`, `Maps` and `Textures`). Never download
  the game for them and never search their whole disk.

Run the check again until every line says `[ok]`.

## 3. First result in a minute

Run `python tools/atlas/map_atlas.py NyLeve --paths` (a few seconds, reads only). Show
`output/atlas/NyLeve/NyLeve.png` and explain in one sentence what the colours and symbols are (floors by height,
monsters, items, the green start arrow, the exit to the next map, the bots' paths). Offer one map they name
themselves next, or the whole campaign world map.

## 4. Before anything writes to the game

Map generation starts UnrealEd and writes a new map into `Maps`. Before the first such step, say in one line that a
separate copy of Unreal (or a backup of `Maps`) keeps their install clean, and that UnrealEd must be closed during a
build.

## 5. Hand over

Offer three or four prompts they can type next, adapted to what worked:

- "/map-atlas Draw the whole Unreal campaign as one world map."
- "/map-atlas Draw SkyTown and tell me where the Skaarj are and how to reach the exit."
- "/map-gen Build a small Nali temple with a hidden armory and two Skaarj guarding the exit."
- "/map-atlas Which Return to Na Pali level has the most monsters?"

Point them to START-HERE.md for the full list and the README for the details. Finish with one line on what is now
set up and what is still missing.
