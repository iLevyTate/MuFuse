# Record the pill on its own (043), for the reel's pill shot: make the strip small, right-click to
# the activity line, then to the line and the time, hold, and open the strip again. Same stage and
# placement as record_reel.ps1; takes the mouse for about 25 seconds; writes real.mp4 and
# scenes.txt to -Out.
param([string]$Out = "$env:TEMP\mufuse-reel-pill", [int]$Seconds = 26)
. "$PSScriptRoot\place.ps1"
. "$PSScriptRoot\find_text.ps1"
New-Item -ItemType Directory -Force $Out | Out-Null
$screen = [pscustomobject]@{ X = 0; Y = 0; S = 1.0 }
function Right-Click([int]$x, [int]$y) {
  Move-To $screen $x $y 14
  [W]::mouse_event(0x0008, 0, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 60
  [W]::mouse_event(0x0010, 0, 0, 0, [IntPtr]::Zero)
}
function Pill-Centre {
  $b = Get-Bounds $strip
  [pscustomobject]@{ X = [int]($b.X + $b.W / 2); Y = [int]($b.Y + $b.H / 2) }
}

[W]::SetCursorPos(2380, 1200) | Out-Null
$video = Join-Path $Out "real.mp4"
$ff = Start-Process ffmpeg -PassThru -WindowStyle Hidden -ArgumentList @(
  "-y", "-loglevel", "error", "-f", "gdigrab", "-framerate", "30", "-offset_x", "0", "-offset_y", "0",
  "-video_size", "2560x1440", "-draw_mouse", "1", "-i", "desktop", "-t", $Seconds,
  "-c:v", "libx264", "-preset", "ultrafast", "-crf", "12", "-pix_fmt", "yuv420p", $video)
$t0 = Get-Date
$log = Join-Path $Out "scenes.txt"
Set-Content $log "" -Encoding utf8
function Scene([string]$name) { Add-Content $log ("{0:F2}`t{1}" -f ((Get-Date) - $t0).TotalSeconds, $name) -Encoding utf8 }
Start-Sleep -Milliseconds 1500

Scene "strip"
Move-To $screen 1500 300 20; Start-Sleep 2
$hit = Find-Text 'monitor' 509 16 1542 60
$x = if ($hit) { [int]$hit.X + 148 } else { 1856 }
Click-At $screen $x 40; Start-Sleep 2   # make it small
Scene "pill"
$c = Pill-Centre; Right-Click $c.X $c.Y; Start-Sleep -Milliseconds 1600   # the activity line
Scene "pill-line"
$c = Pill-Centre; Right-Click $c.X $c.Y; Start-Sleep -Milliseconds 600    # the line and the time
Scene "pill-both"
Move-To $screen 1500 700 30; Start-Sleep 6
$c = Pill-Centre; Click-At $screen $c.X $c.Y; Start-Sleep 2               # open the strip again
Scene "end"
$ff.WaitForExit()
"recorded $video"
