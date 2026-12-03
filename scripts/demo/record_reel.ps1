# Record the highlights reel (043): the stage, the strip and the monitor window on screen, run by
# the engine on the simulator in a seeded MUFUSE_HOME. Like record.ps1, but through what came after
# it: the signal bars and the blue-white-orange map, blood oxygen held a moment, the chat's starter
# question answered by the local model (the engine started without MUFUSE_DEMO_CHAT) and its card,
# snooze with its end time, and the pill with the activity line. Text buttons are found by OCR;
# the strip's icon buttons by their measured screen positions. Takes the mouse and keyboard for
# about two minutes; writes real.mp4 and scenes.txt to -Out.
param([string]$Out = "$env:TEMP\mufuse-reel-rec", [int]$Seconds = 200)
. "$PSScriptRoot\place.ps1"
. "$PSScriptRoot\find_text.ps1"
New-Item -ItemType Directory -Force $Out | Out-Null

function Client($h, [double]$points) {
  $r = New-Object RECT; [W]::GetClientRect($h, [ref]$r) | Out-Null
  $p = New-Object POINT; [W]::ClientToScreen($h, [ref]$p) | Out-Null
  [pscustomobject]@{ X = $p.X; Y = $p.Y; W = $r.Right; H = $r.Bottom; S = $r.Right / $points }
}
$m = Client $monitor 1676
$screen = [pscustomobject]@{ X = 0; Y = 0; S = 1.0 }  # clicks in screen pixels

function Right-Click([int]$x, [int]$y) {
  Move-To $screen $x $y 14
  [W]::mouse_event(0x0008, 0, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 60
  [W]::mouse_event(0x0010, 0, 0, 0, [IntPtr]::Zero)
}
# Click the first word `word` seen in the screen box, or at the fallback point.
function Click-Word([string]$word, [int]$x, [int]$y, [int]$w, [int]$h, [int]$fx, [int]$fy) {
  $hit = Find-Text $word $x $y $w $h
  if ($hit) { Click-At $screen $hit.X $hit.Y } else { Click-At $screen $fx $fy }
}
# The strip's icon buttons sit right of its "monitor" pill: the moon 88 px on, make-small 148 px.
function Icon([int]$offset) {
  $hit = Find-Text 'monitor' 509 16 1542 60
  $x = if ($hit) { [int]$hit.X + $offset } else { 1708 + $offset }
  Click-At $screen $x 40
}
function Wheel([int]$notches) {
  for ($i = 0; $i -lt [math]::Abs($notches); $i++) {
    [W]::mouse_event(0x0800, 0, 0, [math]::Sign($notches) * -120, [IntPtr]::Zero); Start-Sleep -Milliseconds 180
  }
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
Start-Sleep -Milliseconds 1200

# The brain first
Scene "live"
Move-To $m 1100 420 40; Start-Sleep 5
Scene "map"
Click-At $m 609 228; Start-Sleep -Milliseconds 3500
Scene "map-theta"
Click-At $m 289 536; Start-Sleep -Milliseconds 2500
Scene "map-beta"
Click-At $m 404 536; Start-Sleep -Milliseconds 2500
Scene "map-alpha"
Click-At $m 347 536; Start-Sleep -Milliseconds 2000
Click-At $m 548 228; Start-Sleep -Milliseconds 600   # back to Contact: the signal bars
Scene "bars"
Move-To $m 300 600 30; Start-Sleep 3
Scene "ears"
Click-At $m 1565 224; Start-Sleep 4
Click-At $m 1474 224; Start-Sleep -Milliseconds 600   # back to Forehead
Scene "signals"
Click-At $m 842 81; Start-Sleep 5
Scene "oxygen"   # held still: the reel's close-up on the blood oxygen card
Start-Sleep 5
Scene "alldata"
Click-At $m 910 81; Start-Sleep 2
Move-To $m 840 520; Wheel 8; Start-Sleep 1; Wheel -8; Start-Sleep 1
Click-At $m 770 81; Start-Sleep 1   # back to Overview

# At the desk
Scene "strip-checkin"
Click-Word 'check' 509 16 1542 60 1160 40; Start-Sleep 3
Scene "strip-answer"
Click-Word 'daydreaming' 509 60 1542 500 640 230; Start-Sleep -Milliseconds 2500
Scene "strip-chat"
Click-Word 'chat' 509 16 1542 60 1296 40; Start-Sleep -Milliseconds 1500
Scene "strip-ask"
Type-Slowly "What has changed since I started?" 55   # the box is ready to type in (032)
Start-Sleep -Milliseconds 500
[System.Windows.Forms.SendKeys]::SendWait("{ENTER}")
# the local model's answer comes whole, after the filter, with its card ("What I looked at"); the
# first question also starts llama-server, so wait for the card, up to a minute (the reel cuts it)
for ($i = 0; $i -lt 60; $i++) {
  if (Find-Text 'looked' 509 100 1542 800) { break }
  Start-Sleep -Milliseconds 500
}
Start-Sleep -Milliseconds 400
Scene "strip-card"
Move-To $screen 1300 700 30; Start-Sleep 6
Click-Word 'chat' 509 16 1542 60 1296 40; Start-Sleep -Milliseconds 1200   # close the chat
Scene "snooze"
Icon 88; Start-Sleep 3
Icon 88; Start-Sleep -Milliseconds 1500   # resume
Scene "pill"
Icon 148; Start-Sleep 2
Right-Click 634 49; Start-Sleep -Milliseconds 900
Click-Word 'and' 509 40 900 400 700 200; Start-Sleep -Milliseconds 800
Scene "pill-line"
Move-To $screen 1400 900 30; Start-Sleep 4
Click-At $screen 745 49; Start-Sleep 2   # open the full strip again

# The rest
Scene "note"
Click-At $m 1433 108; Start-Sleep 1
Type-Slowly "Reading the report, finally focused." 55
Start-Sleep -Milliseconds 500
[System.Windows.Forms.SendKeys]::SendWait("{ENTER}"); Start-Sleep 3
Scene "fit"
Click-At $m 794 32; Start-Sleep 3
# the head and the band from each side: the view switch under the picture (screen pixels on the
# stage); the reel's shot opens on Above and holds Right about a second
Scene "views"
Start-Sleep -Milliseconds 800
foreach ($x in 696, 784, 868, 960) {   # Front, Left, Back, Right
  Click-At $screen $x 918; Start-Sleep -Milliseconds 1000
}
Start-Sleep -Milliseconds 400
Click-At $screen 600 918; Start-Sleep 1   # back to Above
Scene "check"
Click-At $m 859 81; Start-Sleep 3
Scene "day"
Click-At $m 868 32; Start-Sleep 6
Scene "learn"
Click-At $m 952 32; Start-Sleep 5
Click-At $m 738 32
Move-To $m 1500 780 30
Scene "end"
$ff.WaitForExit()
"recorded $video"
