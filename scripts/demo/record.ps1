# Record the real app (031/032): the stage, the strip and the monitor window on screen, run by the
# engine on the simulator in a seeded MUFUSE_HOME; ffmpeg records the stage's area at 30 frames a
# second while this moves the mouse and types through each part, and writes when each scene
# starts to scenes.txt. Positions are in each window's own points (measured from the app's layout).
# Takes the mouse and keyboard for about 90 seconds.
param([string]$Out = "$env:TEMP\mufuse-real", [int]$Seconds = 114)
. "$PSScriptRoot\place.ps1"
. "$PSScriptRoot\find_text.ps1"
New-Item -ItemType Directory -Force $Out | Out-Null

function Client($h, [double]$points) {
  $r = New-Object RECT; [W]::GetClientRect($h, [ref]$r) | Out-Null
  $p = New-Object POINT; [W]::ClientToScreen($h, [ref]$p) | Out-Null
  [pscustomobject]@{ X = $p.X; Y = $p.Y; W = $r.Right; H = $r.Bottom; S = $r.Right / $points }
}
$m = Client $monitor 1676
$s = Client $strip 1040

# Park the pointer on the stage, away from the windows, then start recording.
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
function Wheel([int]$notches) {
  for ($i = 0; $i -lt [math]::Abs($notches); $i++) {
    [W]::mouse_event(0x0800, 0, 0, [math]::Sign($notches) * -120, [IntPtr]::Zero); Start-Sleep -Milliseconds 180
  }
}
Start-Sleep -Milliseconds 1200

Scene "live"
Move-To $m 1100 420 40; Start-Sleep 5
Scene "map"
Click-At $m 609 228; Start-Sleep -Milliseconds 3500
Scene "map-theta"
Click-At $m 289 536; Start-Sleep -Milliseconds 2500
Scene "map-beta"
Click-At $m 404 536; Start-Sleep -Milliseconds 2500
Scene "map-alpha"
Click-At $m 347 536; Start-Sleep -Milliseconds 1500
Scene "ears"
Click-At $m 1565 224; Start-Sleep 4
Click-At $m 548 228; Start-Sleep -Milliseconds 600   # back to Contact
Scene "signals"
Click-At $m 842 81; Start-Sleep 6
Scene "alldata"
Click-At $m 910 81; Start-Sleep 2
Move-To $m 840 520; Wheel 8; Start-Sleep 1; Wheel -8; Start-Sleep 1
Click-At $m 770 81; Start-Sleep 1   # back to Overview

Scene "strip-checkin"
Click-At $s 493 24; Start-Sleep 3
Scene "strip-answer"
# the answers come shuffled: read them and click "daydreaming" wherever it is
$hit = Find-Text 'daydreaming' $s.X $s.Y $s.W ([int](260 * $s.S))
if ($hit) { Click-At $s (($hit.X - $s.X) / $s.S) (($hit.Y - $s.Y) / $s.S) } else { Click-At $s 77 149 }
Start-Sleep -Milliseconds 2500
Scene "strip-chat"
Click-At $s 586 24; Start-Sleep -Milliseconds 1200   # the chat opens with its box ready to type in
Type-Slowly "What changed just now?" 60
Start-Sleep -Milliseconds 500
[System.Windows.Forms.SendKeys]::SendWait("{ENTER}"); Start-Sleep 7
Click-At $s 586 24; Start-Sleep -Milliseconds 1200   # close the chat

Scene "note"
Click-At $m 1433 108; Start-Sleep 1
Type-Slowly "Reading the report, finally focused." 55
Start-Sleep -Milliseconds 500
[System.Windows.Forms.SendKeys]::SendWait("{ENTER}"); Start-Sleep 3

Scene "fit"
Click-At $m 794 32; Start-Sleep 5
Scene "check"
Click-At $m 859 81; Start-Sleep 3
Scene "day"
Click-At $m 868 32; Start-Sleep 6
Scene "learn"
Click-At $m 952 32; Start-Sleep 5
Scene "settings"
Click-At $m 1520 32; Start-Sleep 4
[System.Windows.Forms.SendKeys]::SendWait("{ESC}"); Start-Sleep 1
Click-At $m 738 32
Move-To $m 1500 780 30
Scene "end"
$ff.WaitForExit()
"recorded $video"
