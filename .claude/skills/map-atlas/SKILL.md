---
name: map-atlas
description: Make top-down floor plans (PNG + SVG) of Unreal / Unreal Gold / Return to Na Pali maps with the Unreal AI Toolkit - floors by height, items, monsters by family, level start and exit to the next map, lifts, teleporters and bot paths - for one map, a list, or every map of an install, plus campaign world maps (levels in exit order) and website data (catalog.json, per-map JSON, SVGs). Use when the user asks for Unreal map overviews, floor plans, monster or item counts, the campaign route or the map atlas website data.
---

# Map atlas (Unreal AI Toolkit)

Read `CLAUDE.md` and `README.md` first. Everything only reads the game install.

- One or more maps: `python tools\atlas\map_atlas.py NyLeve SkyTown --paths`
- Every map: `python tools\atlas\map_atlas.py --all --jobs 8` (Maps and Maps\UPak; a failing map does not stop the
  batch). Run it in the background, about 4 minutes.
- Campaign world maps (after the atlas of all maps): `python tools\atlas\campaign.py` writes one sheet per campaign
  and `campaigns.json` to `output\campaign`.
- Website data in the UT99 Map Atlas layout: `python tools\atlas\site_export.py output\atlas output\site\map-atlas-unreal`
  (run campaign.py first, so every map knows its place in the campaign).

Look at the PNGs before you report: missing floors or scenery drawn as floor show at a glance.

Facts to keep in mind when answering questions:
- Monster counts include all difficulty levels; the game spawns fewer on Easy.
- A level exit is a Teleporter with a URL that contains `#` or `/`; its target is resolved to the map file. An exit
  to a map that is not installed is kept as `exitMissing`.
- Intermission, menu and credits maps (`Inter*`, `Entry*`, `UGCredits`) are drawn but belong to no campaign.
