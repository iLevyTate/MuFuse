# Record the chat on its own (043), for the reel's two chat shots: open the strip's chat, ask the
# starter question, wait for the local model's whole answer and its card, hold, close. A take of its
# own so a model answer that reads wrong can be asked again without recording everything; check the
# answer before cutting it in. Same stage and placement as record_reel.ps1, engine started without
# MUFUSE_DEMO_CHAT; takes the mouse and keyboard for about 100 seconds; writes real.mp4 and
# scenes.txt to -Out.
param([string]$Out = "$env:TEMP\mufuse-reel-chat", [int]$Seconds = 100)
. "$PSScriptRoot\place.ps1"
. "$PSScriptRoot\find_text.ps1"
New-Item -ItemType Directory -Force $Out | Out-Null
$screen = [pscustomobject]@{ X = 0; Y = 0; S = 1.0 }
function Click-Word([string]$word, [int]$x, [int]$y, [int]$w, [int]$h, [int]$fx, [int]$fy) {
  $hit = Find-Text $word $x $y $w $h
  if ($hit) { Click-At $screen $hit.X $hit.Y } else { Click-At $screen $fx $fy }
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

Scene "strip-chat"
Click-Word 'chat' 509 16 1542 60 1296 40; Start-Sleep -Milliseconds 1500
Scene "strip-ask"
Type-Slowly "What has changed since I started?" 55
Start-Sleep -Milliseconds 500
[System.Windows.Forms.SendKeys]::SendWait("{ENTER}")
# the answer comes whole, after the filter, with its card ("What I looked at"); the first question
# also starts llama-server
for ($i = 0; $i -lt 75; $i++) {
  if (Find-Text 'looked' 509 100 1542 800) { break }
  Start-Sleep -Milliseconds 500
}
Start-Sleep -Milliseconds 400
Scene "strip-card"
Move-To $screen 1300 700 30; Start-Sleep 7
Click-Word 'chat' 509 16 1542 60 1296 40; Start-Sleep 1   # close the chat
Scene "end"
$ff.WaitForExit()
"recorded $video"
