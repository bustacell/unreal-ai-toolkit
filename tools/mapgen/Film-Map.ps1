<#
.SYNOPSIS
  Film bots on any Unreal map: a director follows the fighting and cuts to whoever is in it, ffmpeg records the game
  window at 60 fps. On a deathmatch map the bots fight each other; on a level of the campaign they fight their way
  through the level's monsters as one team. No demo, no OBS and no camera actors in the map needed (skill bot-film).
.EXAMPLE
  .\tools\mapgen\Film-Map.ps1 -Map SkyTown -Seconds 150 -Bots 5
  .\tools\mapgen\Film-Map.ps1 -Map DmDeck16 -Bots 6 -Skill 3
  python tools\mapgen\film_pick.py reel.mp4 take1.mp4 take2.mp4        # the best moments as one reel
.DESCRIPTION
  Needs DDFilm.u (tools\mapgen\Build-DDFilm.ps1, once), ffmpeg 8 or newer (gfxcapture) on PATH and an unlocked screen.
  The game window takes the screen for the whole take and quits by itself; Esc ends the take early.
  Unreal.ini and User.ini stay untouched: the game runs with copies (System\DDFilm.ini, DDFilmUser.ini, log
  DDFilm.log). gfxcapture records the game window alone, so other windows stay out of the picture.
  Output: output\mapgen\film\<Map>\take-<time>.mp4 and .cuts.txt (the cuts and the kills, seconds since rolling).
.PARAMETER Skill
  0 (novice) to 3 (Unreal).
.PARAMETER Pov
  Share of first-person shots of the bots, 0 to 1. The rest is a chase camera, a gliding camera and fixed TV cameras.
.PARAMETER Game
  Game class; by default UnrealShare.DeathMatchGame for Dm maps, DDFilm.DDQuestGame (bots vs monsters) for the rest.
.PARAMETER Speed
  0.25: the game runs at a quarter of its speed while it is recorded, so a slow PC misses no picture. The take is slow
  motion; for normal speed: ffmpeg -i take.mp4 -vf "setpts=0.25*PTS,fps=60" -an smooth.mp4
.PARAMETER Sound
  Record the game's sound too (what the speakers play, loop_rec.py; needs pip install soundcard). Every sound the
  computer plays lands in the take: mute notifications. The map's music stays off (it would jump at every cut of a
  reel) unless -Music is given. -Volume is the game's sound volume for the take (0 to 255).
.PARAMETER KeepRaw
  Keep the raw recording too. It is always kept when something went wrong with the take.
.PARAMETER Brightness
  The game's brightness for the take, 0 to 1 (the game's own default is 0.5; the campaign levels are dark on video).
.PARAMETER Renderer
  The take's render device (default: the Direct3D 11 renderer of Unreal 227). The window capture gets only a few
  pictures a second from the OpenGL renderer.
#>
param([Parameter(Mandatory)][string]$Map, [int]$Seconds = 120, [ValidateRange(1, 16)][int]$Bots = 5,
      [ValidateRange(0, 3)][int]$Skill = 3, [ValidateRange(0, 1)][double]$Pov = 0.45, [string]$Game, [string]$Mutators,
      [int]$Width = 1600, [int]$Height = 900, [int]$Fps = 60, [ValidateRange(0.1, 1)][double]$Speed = 1,
      [switch]$Sound, [switch]$Music, [ValidateRange(0, 255)][int]$Volume = 160, [switch]$KeepRaw, [string]$Root,
      [string]$Renderer = 'ICBINDx11Drv.ICBINDx11RenderDevice', [ValidateRange(0, 1)][double]$Brightness = 0.65)
$ErrorActionPreference = 'Stop'
$inv = [Globalization.CultureInfo]::InvariantCulture
$repo = Split-Path (Split-Path $PSScriptRoot)
if (-not $Root) { $Root = (Get-Content -LiteralPath (Join-Path $repo 'config.json') -Raw | ConvertFrom-Json).unrealRoot }
$sys = Join-Path $Root 'System'
$exe = Join-Path $sys 'Unreal.exe'
if (-not (Test-Path -LiteralPath $exe)) { throw "Unreal.exe not found in $sys (config.json unrealRoot)" }
$Map = $Map -replace '\.unr$', ''
if (-not (Test-Path -LiteralPath (Join-Path $Root "Maps\$Map.unr")) -and -not (Test-Path -LiteralPath (Join-Path $Root "Maps\UPak\$Map.unr"))) {
    throw "no such map: $Map (looked in Maps and Maps\UPak)"
}
if ($Map -match '^(Entry|EntryII|Entry_MP|UGCredits|Unreal|UPack)$') { throw "$Map is a menu or credits level: nothing to film" }
if (-not (Test-Path -LiteralPath (Join-Path $sys 'DDFilm.u'))) { throw 'DDFilm.u missing: run tools\mapgen\Build-DDFilm.ps1 (Unreal closed)' }
if (-not $Game) { $Game = if ($Map -match '^Dm') { 'UnrealShare.DeathMatchGame' } else { 'DDFilm.DDQuestGame' } }
foreach ($c in 'ffmpeg', 'ffprobe') { if (-not (Get-Command $c -ErrorAction SilentlyContinue)) { throw "$c not found on PATH" } }
if (-not (& ffmpeg -hide_banner -filters 2>$null | Select-String 'gfxcapture' -Quiet)) { throw 'this ffmpeg has no gfxcapture: version 8 or newer is needed' }
if (Get-Process -Name Unreal, UnrealEd -ErrorAction SilentlyContinue) { throw 'Unreal is already running: close it first.' }

# the game's own settings, changed in copies only; a section the ini lacks is added at the end
function Copy-Ini([string]$From, [string]$To, [hashtable]$Set) {
    $sec = ''; $hit = @{}; $seen = @{}; $out = [Collections.Generic.List[string]]::new()
    $flush = { if ($Set.ContainsKey($sec)) { foreach ($k in $Set[$sec].Keys) { if (-not $hit["$sec$k"]) { $out.Add("$k=$($Set[$sec][$k])"); $hit["$sec$k"] = 1 } } } }
    foreach ($l in Get-Content -LiteralPath $From) {
        if ($l -match '^\[') { . $flush; $sec = $l.Trim(); $seen[$sec] = 1 }
        elseif ($Set.ContainsKey($sec) -and $l -match '^([^=;]+)=' -and $Set[$sec].ContainsKey($Matches[1])) {
            $k = $Matches[1]
            if (-not $hit["$sec$k"]) { $out.Add("$k=$($Set[$sec][$k])"); $hit["$sec$k"] = 1 }
            continue
        }
        $out.Add($l)
    }
    . $flush
    foreach ($s in $Set.Keys) {
        if ($seen[$s]) { continue }
        $out.Add(''); $out.Add($s)
        foreach ($k in $Set[$s].Keys) { $out.Add("$k=$($Set[$s][$k])") }
    }
    [IO.File]::WriteAllLines($To, $out, [Text.Encoding]::Latin1)
}
$vol = @{ SoundVolume = "$Volume"; MusicVolume = $(if ($Music) { "$Volume" } else { '0' }) }
Copy-Ini (Join-Path $sys 'Unreal.ini') (Join-Path $sys 'DDFilm.ini') @{
    # Direct3D 11: the window capture gets only a few pictures a second from the OpenGL renderer
    '[Engine.Engine]' = @{ Console = 'DDFilm.DDFilmConsole'; GameRenderDevice = $Renderer }
    '[WinDrv.WindowsClient]' = @{ WindowedViewportX = "$Width"; WindowedViewportY = "$Height"; StartupFullscreen = 'False'
                                  Brightness = $Brightness.ToString('0.000000', $inv) }
    '[ALAudio.ALAudioSubsystem]' = $vol
    '[Engine.GameInfo]' = @{ GameSpeed = '1.000000' }
    # no bots and no limits from the ini: the mutator adds the bots
    '[UnrealShare.DeathMatchGame]' = @{ InitialBots = '0'; FragLimit = '0'; TimeLimit = '0'; bMegaSpeed = 'False'; bHardCoreMode = 'False' }
    '[OpenGLDrv.OpenGLRenderDevice]' = @{ FrameRateLimit = "$(2 * $Fps)"; UseVSync = 'Off' }   # twice the recorder's rate: even motion
}
Copy-Item -Force -LiteralPath (Join-Path $sys 'User.ini') (Join-Path $sys 'DDFilmUser.ini')
$log = Join-Path $sys 'DDFilm.log'
Remove-Item -LiteralPath $log -ErrorAction SilentlyContinue
# a leftover Running.ini (an earlier crash) opens the game's recovery window instead of the match: set it aside
$running = Join-Path $sys 'Running.ini'
if (Test-Path -LiteralPath $running) {
    [void][IO.Directory]::CreateDirectory((Join-Path $repo 'runtime'))
    Move-Item -Force -LiteralPath $running (Join-Path $repo 'runtime\Running.ini.bak')
    Write-Host 'set aside System\Running.ini (left over from an earlier crash) -> runtime\Running.ini.bak'
}

$dest = Join-Path $repo "output\mapgen\film\$Map"
[void][IO.Directory]::CreateDirectory($dest)
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$mp4 = Join-Path $dest "take-$stamp.mp4"
$mkv = Join-Path $dest "take-$stamp.mkv"   # recorded as MKV (survives a hard stop), finished as MP4 at the end
# braces: "?" is a legal character in PowerShell variable names ("$Map?Game" is one variable)
$url = "${Map}?Game=${Game}?Mutator=DDFilm.DDFilmMut$(if ($Mutators) { ",$Mutators" })" +
       "?FilmTime=${Seconds}?FilmBots=${Bots}?FilmSkill=${Skill}?FilmPov=$($Pov.ToString($inv))" +
       "?FilmSpeed=$($Speed.ToString($inv))?FilmSettle=$((8 * $Speed).ToString($inv))"
Write-Host "Starting Unreal: $Bots bots on $Map ($Game), about $([int]($Seconds / $Speed) + 20) s (its window takes the screen, it quits by itself)..."
$gameArgs = @("`"$url`"", 'ini=DDFilm.ini', 'userini=DDFilmUser.ini', 'log=DDFilm.log', '-windowed', '-FORCELOGFLUSH')
if (-not $Sound) { $gameArgs += '-nosound' }
$p = Start-Process -FilePath $exe -ArgumentList $gameArgs -WorkingDirectory $sys -PassThru
Add-Type -Namespace DDFilm -Name Win -MemberDefinition @'
[System.Runtime.InteropServices.DllImport("user32.dll")] public static extern bool GetClientRect(System.IntPtr h, out RECT r);
[System.Runtime.InteropServices.DllImport("user32.dll")] public static extern bool GetWindowRect(System.IntPtr h, out RECT r);
[System.Runtime.InteropServices.DllImport("user32.dll")] public static extern bool MoveWindow(System.IntPtr h, int x, int y, int w, int hh, bool repaint);
[System.Runtime.InteropServices.DllImport("user32.dll")] public static extern bool SetForegroundWindow(System.IntPtr h);
[System.Runtime.InteropServices.DllImport("user32.dll")] public static extern bool IsWindowVisible(System.IntPtr h);
[System.Runtime.InteropServices.DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(System.IntPtr h, out uint pid);
public delegate bool EnumProc(System.IntPtr h, System.IntPtr l);
[System.Runtime.InteropServices.DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc f, System.IntPtr l);
[System.Runtime.InteropServices.DllImport("user32.dll", CharSet = System.Runtime.InteropServices.CharSet.Unicode)] public static extern int GetClassName(System.IntPtr h, System.Text.StringBuilder s, int n);
public struct RECT { public int L, T, R, B; }
// the game's view: Unreal 227 shows a start-up dialog first, which is the process's main window for a moment
public static System.IntPtr Biggest(uint want) {
    System.IntPtr best = System.IntPtr.Zero; long area = 0;
    EnumWindows(delegate (System.IntPtr h, System.IntPtr l) {
        uint pid; GetWindowThreadProcessId(h, out pid);
        RECT r;
        var c = new System.Text.StringBuilder(128);
        if (pid == want && IsWindowVisible(h) && GetClassName(h, c, 128) > 0 && c.ToString().EndsWith("ViewportWindow")
            && GetClientRect(h, out r)) {
            long a = (long)(r.R - r.L) * (r.B - r.T);
            if (a > area) { area = a; best = h; }
        }
        return true;
    }, System.IntPtr.Zero);
    return best;
}
// every window of the process, for an error message
public static string Describe(uint want) {
    var sb = new System.Text.StringBuilder();
    EnumWindows(delegate (System.IntPtr h, System.IntPtr l) {
        uint pid; GetWindowThreadProcessId(h, out pid);
        RECT r;
        var c = new System.Text.StringBuilder(128);
        if (pid == want) {
            GetClassName(h, c, 128); GetClientRect(h, out r);
            if (r.R > 0) sb.AppendFormat("{0}{1} {2}x{3}; ", IsWindowVisible(h) ? "" : "(hidden) ", c, r.R, r.B);
        }
        return true;
    }, System.IntPtr.Zero);
    return sb.ToString();
}
'@
function Read-FilmLog {
    if (-not (Test-Path -LiteralPath $log)) { return '' }
    $fs = [IO.File]::Open($log, 'Open', 'Read', 'ReadWrite')
    try { (New-Object IO.StreamReader($fs)).ReadToEnd() } finally { $fs.Dispose() }
}
$ff = $null; $rec = $null; $trouble = @()   # trouble: the take is still finished if it can be, but its raw files stay
$wav = Join-Path $dest "take-$stamp.wav"
$stop = Join-Path $dest "take-$stamp.stop"
try {
    # the game's window, in its final size, once the match is running
    $deadline = (Get-Date).AddSeconds(90); $h = [IntPtr]::Zero; $seen = 'none'
    while ($true) {
        $p.Refresh()
        if ($p.HasExited) { throw "Unreal closed during startup (see System\DDFilm.log); windows seen: $seen" }
        if ((Get-Date) -gt $deadline) { throw 'the match did not start within 90 s (see System\DDFilm.log)' }
        # the view window, up for a second: Unreal 227 does not always flush its log while it runs, so the log can not
        # tell when the match started; the director waits FilmSettle seconds before its first cut anyway
        $seen = [DDFilm.Win]::Describe([uint32]$p.Id)
        $v = [DDFilm.Win]::Biggest([uint32]$p.Id)
        if ($v -eq [IntPtr]::Zero -or $v -ne $h) { $h = $v; $since = Get-Date }
        elseif (((Get-Date) - $since).TotalSeconds -ge 1) { break }
        Start-Sleep -Milliseconds 200
    }
    $wr = New-Object DDFilm.Win+RECT
    [void][DDFilm.Win]::GetWindowRect($h, [ref]$wr)
    [void][DDFilm.Win]::MoveWindow($h, 40, 0, $wr.R - $wr.L, $wr.B - $wr.T, $true)   # wholly on the screen
    [void][DDFilm.Win]::SetForegroundWindow($h)
    Start-Sleep -Milliseconds 600
    $r = New-Object DDFilm.Win+RECT
    [void][DDFilm.Win]::GetClientRect($h, [ref]$r)
    $w = $r.R - $r.R % 2; $hh = $r.B - $r.B % 2
    if ($w -lt 320 -or $hh -lt 200) { throw "the game window is only ${w}x${hh}" }
    Write-Host "recording ${w}x${hh}, $Fps fps"
    $src = "gfxcapture=hwnd=$([int64]$h):capture_cursor=0:capture_border=0:max_framerate=${Fps}:width=${w}:height=${hh}"
    $psi = New-Object Diagnostics.ProcessStartInfo 'ffmpeg'
    # wall-clock timestamps: a take runs at the game's speed even when the capture drops pictures under load
    $psi.Arguments = "-hide_banner -loglevel error -y -use_wallclock_as_timestamps 1 -f lavfi -i `"$src`" " +
                     "-vf hwdownload,format=bgra $(if ($Sound) { '-fps_mode passthrough -copyts' } else { "-fps_mode cfr -r $Fps" }) " +
                     "-c:v libx264 -preset superfast -crf 16 -pix_fmt yuv420p `"$mkv`""
    $psi.UseShellExecute = $false
    $psi.RedirectStandardInput = $true
    if ($Sound) {
        $rec = Start-Process -FilePath python -ArgumentList "`"$(Join-Path $PSScriptRoot 'loop_rec.py')`"", "`"$wav`"", "`"$stop`"" -PassThru -WindowStyle Hidden
    }
    $ff = [Diagnostics.Process]::Start($psi)
    $recStart = Get-Date
    # the take ends with the game's WINDOW (the process can live on for a while), so the desktop is never filmed
    $limit = (Get-Date).AddSeconds($Seconds / $Speed + 90)
    while ([DDFilm.Win]::IsWindowVisible($h) -and -not $p.HasExited -and -not $ff.HasExited -and (Get-Date) -lt $limit) { Start-Sleep -Milliseconds 50 }
    if ((Get-Date) -ge $limit) { $trouble += 'Unreal did not quit in time (stopped)' }
    $recWall = ((Get-Date) - $recStart).TotalSeconds
    if ($ff.HasExited) { $trouble += 'the screen capture stopped before the game did, the take is short' }
} finally {
    if ($ff -and -not $ff.HasExited) {
        try { $ff.StandardInput.Write('q'); $ff.StandardInput.Flush() } catch { $trouble += 'ffmpeg did not take the stop signal' }
        if (-not $ff.WaitForExit(90000)) { Stop-Process -Id $ff.Id -Force; $trouble += 'ffmpeg did not finish (stopped)' }
    }
    if ($rec) {
        Set-Content -LiteralPath $stop -Value 'stop'
        if ($rec.WaitForExit(60000)) { Remove-Item -LiteralPath $stop } else { Stop-Process -Id $rec.Id -Force; $trouble += 'the sound recorder did not stop' }
    }
    if (-not $p.WaitForExit(10000)) { Stop-Process -Id $p.Id -Force }
    # the log belongs to the take even when the video needs work
    $text = Read-FilmLog
    $cuts = @($text -split "`r?`n" | Where-Object { $_ -match 'ForgeFilm' })
    $cuts | Set-Content -Encoding UTF8 -LiteralPath ([IO.Path]::ChangeExtension($mp4, '.cuts.txt'))
}
if ($text -match 'Critical: ') { $trouble += 'Unreal crashed (see System\DDFilm.log)' }
if (-not (Test-Path -LiteralPath $mkv) -or (Get-Item -LiteralPath $mkv).Length -eq 0) {
    throw "ffmpeg wrote no video (is the screen locked?); exit code $($ff.ExitCode)"
}
foreach ($t in $trouble) { Write-Warning $t }
$finish = @{ Video = $mkv; OutputPath = $mp4; Fps = $Fps; KeepRaw = ($KeepRaw -or $trouble.Count -gt 0) }
if ($Sound) { $finish.Sound = $true; $finish.Wav = $wav }
try { & (Join-Path $PSScriptRoot 'Complete-Take.ps1') @finish }
catch { throw "take not finished: $_. The raw recording is kept: $mkv" }
$dur = [double]::Parse((ffprobe -v error -show_entries format=duration -of csv=p=0 $mp4), $inv)
if ($trouble.Count) { Write-Warning "check this take; its raw recording is kept: $mkv" }
elseif ($recWall - $dur -gt 4) { Write-Warning ('the video is {0:N1} s shorter than the recording time: check this take' -f ($recWall - $dur)) }
if ($Sound) {
    # some sound cards hand the loopback recording the sound after the Windows volume: a low volume makes a silent take
    $peak = (ffmpeg -hide_banner -i $mp4 -vn -af volumedetect -f null - 2>&1 | Select-String 'max_volume: (-?[\d.]+)').Matches
    if ($peak -and [double]::Parse($peak[0].Groups[1].Value, $inv) -lt -40) {
        Write-Warning ('the sound is almost silent (loudest {0} dB): turn the Windows volume up for takes with sound' -f $peak[0].Groups[1].Value)
    }
}
$n = @($cuts | Where-Object { $_ -match 'ForgeFilm cut ' }).Count
$kills = @($cuts | Where-Object { $_ -match 'ForgeFilm kill ' }).Count
$seen = @($cuts | Where-Object { $_ -match 'ForgeFilm kill \S+ (killer|victim) ' }).Count
"video {0:N1} s, {1} shots, {2} kills ({3} on camera) -> {4}" -f $dur, $n, $kills, $seen, $mp4
