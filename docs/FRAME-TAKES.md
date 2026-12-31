# Frame-by-frame camera for Unreal 227

Use DDFrame for matched shots of two builds, staged runs and in-engine checks of
[sightlines](SIGHTLINES.md). It advances once per screenshot, independently of capture speed.
World effects still use game time. Keep a note of any extra lights, staged movement and time dilation.

## Prepare a separate capture copy

Use a disposable local copy of the game with its own writable System, Maps and Screenshots folders.
Keep the player installation and original INI files untouched. Close the capture game before building.

1. Copy the toolkit's unreal/DDFrame directory into the capture root, beside System. It contains only
   UnrealScript. Start with no DDFrame.u in this copy.
2. In that copy's System folder copy Unreal.ini to FrameRun.ini and User.ini to FrameUser.ini. In
   FrameRun.ini add EditPackages=DDFrame after the last EditPackages line. Under Engine.Engine set
   Console=DDFrame.FrameConsole and GameRenderDevice=OpenGLDrv.OpenGLRenderDevice. Use windowed
   mode with mouse capture off. Set the desired WindowedViewportX and WindowedViewportY in the
   active client section. Select PNG screenshots and allow enough space for every frame.
3. In the copy's System folder run the command below and check that DDFrame.u was built.

```powershell
.\ucc.exe Editor.MakeCommandlet "-ini=$PWD\FrameRun.ini"
```

## Plan a shot

Save a plan like this in a working folder. Replace the example world coordinates with your own.

```json
{
  "shots": [
    {"eye":[900,600,400], "look":[0,0,40], "end":[400,800,230],
     "aim":[0,0,40], "frames":96, "arc":80, "fov":80, "end_fov":62},
    {"eye":[0,800,240], "look":[0,0,40], "frames":72,
     "run":[[-500,0,40],[500,0,40]]}
  ],
  "lights":[{"at":[0,0,600], "hue":151, "sat":87, "radius":80, "bright":120}],
  "tests":[{"from":[900,600,400], "to":[0,0,40]}]
}
```

From the toolkit root run `python tools/mapgen/frame_take.py plan.json DDFrame.ini --stride 12`.
The output must be new. Copy it to the capture System folder. Omit --stride for full takes.
A proof skips frames within each shot. The tool prints the expected number of screenshots.

Each of up to 128 shots needs eye, look and frames. Omit end and aim for a locked view.
Arc adds height at mid-shot. FOV defaults to 90 degrees. Normal moves ease in and out.
A run uses linear camera motion and a staged, non-colliding actor. Its gait follows distance
along the straight line. Choose a flat route and check the feet for sliding and clipping.
Lights and tests each have 32 slots. All are optional.

## Capture and check

From the capture System folder run this with a trusted map name in place of Example.

```powershell
.\Unreal.exe 'Example?Game=UnrealShare.DeathMatchGame?Mutator=DDFrame.FrameMut' ini=FrameRun.ini userini=FrameUser.ini log=FrameTake.log -windowed -nosound -FORCELOGFLUSH
```

The console hides the HUD, warms up for 20 frames, then calls shot after rendering each pose.
Three warmup frames separate shots. The game exits at the end. Escape stops early.
Inspect FrameTake.log for DDFrame shot, rifle and trace lines. Read impact only on blocked traces.
Check the new screenshots in timestamp order against the predicted count before numbering them
in a fresh directory. For a build comparison reuse the same plan and resolution for both takes.
The same frame number gives the same camera pose. It does not measure player movement speed.
