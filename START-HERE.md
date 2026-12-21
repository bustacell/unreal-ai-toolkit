# Start here

New to AI coding agents? This page takes you from nothing to your first Unreal floor plan in about 15 minutes, and
then to maps of your own. You type ideas in plain English; the agent runs the tools.

## What you need

- A Windows 10 or 11 PC with **your own install of Unreal Gold** (or Unreal with Return to Na Pali), ideally with the
  OldUnreal 227 patch.
- An AI coding agent: **Claude Code** (needs a paid Claude plan or an API account) or **Codex** (OpenAI). The
  steps below use Claude Code; Codex works the same way.

The floor plans only read your install. A generated map is written into your `Maps` folder. If you want to keep your
install untouched, use a separate copy of Unreal for map building.

## 1. Get the toolkit

Download the ZIP from the [latest release](../../releases/latest) and unzip it to a short path without spaces, for
example `C:\UnrealToolkit`.

## 2. Install Claude Code

Get the Claude desktop app and use its **Code** tab, or install the command-line version: open **PowerShell**
(press Start, type `powershell`, press Enter) and run:

```powershell
irm https://claude.ai/install.ps1 | iex
```

Sign in when it asks. The [Claude Code page](https://claude.com/claude-code) has the details.

Using **Codex** instead? Install it as OpenAI describes and open the toolkit folder in it; it reads `AGENTS.md`
and the skills in `.agents/skills/`.

## 3. Open the toolkit and type /start

In the desktop app, pick the toolkit folder as the project. On the command line:

```powershell
cd C:\UnrealToolkit
claude
```

Then type:

```
/start
```

The agent checks your PC, installs Python and its packages if they are missing, finds your Unreal folder (or asks you for it) and draws a floor plan of
NyLeve with its monsters, items, the level start and the exit. It asks before it installs anything.
In Codex, type `$start` instead.

## 4. Try more

Some prompts to copy:

- `/map-atlas Draw the whole Unreal campaign as one world map.`
- `/map-atlas Draw SkyTown and tell me where the Skaarj are and how to reach the exit.`
- `/map-atlas Which Return to Na Pali level has the most monsters?`
- `/map-gen Build a small Nali temple with a hidden armory and two Skaarj guarding the exit.`
- `/bot-film Film five bots fighting their way through the Skaarj in SkyTown and cut a one-minute reel.`
- `Something went wrong. Read the last error and fix it.`

Map building opens UnrealEd for about a minute and closes it again. Keep UnrealEd closed while it runs. A bot film
take runs the game in a window for a few minutes; leave the screen unlocked until it closes by itself.

## Without an agent

Every step also runs by hand. Install Python first (`winget install Python.Python.3.12` in PowerShell, then open a new
PowerShell window). `python tools/start.py` checks your setup and prints the next commands. The
[README](README.md) lists them all.

## When something goes wrong

| Problem | Fix |
| --- | --- |
| `python` opens the Microsoft Store or is "not recognized" | Type `/start`: the agent installs Python for you. Just installed? Close and reopen the agent or PowerShell once. |
| "does not look like an Unreal folder" | Give the folder that contains `System`, `Maps` and `Textures`, not `System` itself. |
| A map build hangs | Close UnrealEd and run it again. Only one UnrealEd may be open. |
| The agent did something you did not want | Say so. It is your PC: ask it to undo, or to explain first and wait. |

## Words you will see

- **Agent**: an AI that can read files and run commands on your PC, with your permission.
- **Skill**: a written recipe the agent follows, started with `/name` (`/start`, `/map-atlas`, `/map-gen`, `/bot-film`),
  or `$name` in Codex.
- **T3D**: the text format of Unreal maps. The generator writes one, and UnrealEd builds it into a `.unr` map.
- **config.json**: your local settings (where Unreal is installed). It stays on your PC.
