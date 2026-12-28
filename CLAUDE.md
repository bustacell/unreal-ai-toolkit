# Unreal AI Toolkit

Sister project of the UT99, UT2003 and UT2004 AI Toolkits, for the original Unreal (Unreal Gold: Unreal plus Return
to Na Pali, as patched by OldUnreal to version 227). Same engine generation as UT99, so the UT99 atlas and map
generator were copied here and adapted. Never mix code or data of the other toolkits into this repo, and never point
it at their repos.

- Game install: `config.json` `unrealRoot` (gitignored). The atlas only reads game files. Map generation writes new
  maps into `Maps\` and nothing else; never change stock files or `Unreal.ini`.
- `output\` is a junction to the private data folder; never `git clean -x`.
- Privacy: `.githooks\pre-commit` runs `tools\check_private.py` (enable with `git config core.hooksPath .githooks`).
  Nothing personal in Git; never bypass the hook.
- Maps: 59 in `Maps\`, 43 Return to Na Pali maps in `Maps\UPak\` (`unrpkg.Install` walks subfolders). Package
  versions 60 to 69.
- Old packages (version 60/61) keep the level BSP in separate objects: after the Model's bounding box and sphere come
  six object references (Vectors normals, Vectors points, BspNodes, BspSurfs, Verts, Polys), each object = props +
  Num + Max + items in the UT99 record layout (BspNodes carry about 106 extra bytes per record, ignored).
  `ut_map.read_model` detects this by the referenced classes. Newer packages store the arrays inline as in UT99.
- Old string properties: type 7 (fixed, zero-terminated) and type 13 (compact length, negative = UTF-16).
- Level exits: a `Teleporter` URL changes the level only if it contains `#` or `/` (`dig#enterdig?peer`); a plain
  name is a local teleporter tag. The single-player start is a `PlayerStart` without `bSinglePlayerStart=False`.
- Monster counts include every difficulty (the atlas does not filter by the difficulty flags).
- Map generation: `tools\mapgen\` and the `/map-gen` skill. 227's `ucc` cannot build maps, and in UnrealEd 227 the
  console commands MAP REBUILD, BSP REBUILD and a typed BUILD ALL do nothing (the map saves with an empty BSP): only
  the menu command Build > Build All builds. `Build-Map.ps1` sends it as WM_COMMAND 40038 to the editor frame
  (Rebuild BSP 40161, Geometry 40160, Lighting 40162, AI Paths 40163). The command bar's parent class is
  `UnrealEdUnrealWBottomBar`. Menu item IDs only exist after WM_INITMENUPOPUP. `UnrealEd.log` is not flushed while
  the editor runs.
- T3D brush models must not be called `Model1` (that is the level BSP): `t3d.py` names them `GenBrushModelN`.
- The default Unreal Gold folder has a space in its path; UnrealEd's `FILE=` stops at spaces, so the build saves to
  `..\Maps\<name>.unr` relative to `System`.
- Bot film: `tools\mapgen\Film-Map.ps1` and the `/bot-film` skill, director package `unreal\DDFilm`
  (`Build-DDFilm.ps1`, game closed; 227's ucc needs the full commandlet name `Editor.MakeCommandlet`). Takes use the
  Direct3D 11 renderer (the window capture gets ~5 fps from OpenGL) and find the game by its `...ViewportWindow`
  class (a start-up dialog comes first; the log is not flushed while the game runs).
- X-ray (`tools\xray\`, `docs\XRAY.md`, shared with UT99): draws a whole level from outside in Blender's background mode.
  Its reader is self-contained and handles both BSP layouts; it doesn't use `tools\atlas`.
- Public edition: `tools\export_public.py <public clone> --commit` (see its docstring); `public\manifest.txt` and
  `public\overlay\` decide what goes out. Run `tools\check_private.py --dir` on the tree before every push.
