# Put the strip and the monitor window on the stage (031): the strip centred at the top, the
# monitor window under it, both in front. Dot-sourced by record.ps1; returns both handles.
. "$PSScriptRoot\win.ps1"
Add-Type @"
using System; using System.Runtime.InteropServices;
public struct RECTD { public int Left, Top, Right, Bottom; }
public static class Dwm {
  [DllImport("dwmapi.dll")] public static extern int DwmGetWindowAttribute(IntPtr h, int a, out RECTD r, int s);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr FindWindow(string c, string t);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECTD r);
}
"@

function Get-Handle([string]$title) {
  for ($i = 0; $i -lt 40; $i++) {
    $p = Get-Process mufuse_strip -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowTitle -eq $title } | Select-Object -First 1
    if ($p) { return $p.MainWindowHandle }
    Start-Sleep -Milliseconds 250
  }
  throw "no window '$title'"
}

function Get-Bounds($h) {
  $r = New-Object RECTD; [Dwm]::DwmGetWindowAttribute($h, 9, [ref]$r, 16) | Out-Null
  [pscustomobject]@{ X = $r.Left; Y = $r.Top; W = $r.Right - $r.Left; H = $r.Bottom - $r.Top }
}

# Move a window so its visible edge (not the invisible frame) lands at x, y.
function Set-Visible($h, [int]$x, [int]$y) {
  $b = Get-Bounds $h
  $r = New-Object RECT; [W]::GetClientRect($h, [ref]$r) | Out-Null
  [W]::SetWindowPos($h, [IntPtr]::Zero, $x, $y, 0, 0, 0x0001 -bor 0x0004) | Out-Null
  $b2 = Get-Bounds $h
  [W]::SetWindowPos($h, [IntPtr]::Zero, $x - ($b2.X - $x), $y - ($b2.Y - $y), 0, 0, 0x0001 -bor 0x0004) | Out-Null
}

# Size a window so its visible part is w x h (its invisible frame added back).
function Set-VisibleSize($h, [int]$w, [int]$hh) {
  $b = Get-Bounds $h
  $r = New-Object RECTD; [Dwm]::GetWindowRect($h, [ref]$r) | Out-Null
  $dw = ($r.Right - $r.Left) - $b.W; $dh = ($r.Bottom - $r.Top) - $b.H
  [W]::SetWindowPos($h, [IntPtr]::Zero, 0, 0, $w + $dw, $hh + $dh, 0x0002 -bor 0x0004) | Out-Null
}

$strip = Get-Handle 'MuFuse strip'
$monitor = Get-Handle 'MuFuse monitor'
Set-VisibleSize $monitor 2480 1230   # the monitor window fills the stage under the strip
Start-Sleep -Milliseconds 400
$sb = Get-Bounds $strip; $mb = Get-Bounds $monitor
Set-Visible $monitor ([int]((2560 - $mb.W) / 2)) 128
Set-Visible $strip ([int]((2560 - $sb.W) / 2)) 16
# the stage above everything else on the screen, then both windows in front of it; the strip above
# the monitor window, as it is on a real desk
$stage = [Dwm]::FindWindow([NullString]::Value, 'MuFuse stage')
if ($stage -ne [IntPtr]::Zero) { [W]::SetWindowPos($stage, [IntPtr](-1), 0, 0, 0, 0, 0x0001 -bor 0x0002 -bor 0x0010) | Out-Null }
[W]::SetWindowPos($monitor, [IntPtr](-1), 0, 0, 0, 0, 0x0001 -bor 0x0002) | Out-Null
[W]::SetWindowPos($strip, [IntPtr](-1), 0, 0, 0, 0, 0x0001 -bor 0x0002) | Out-Null
