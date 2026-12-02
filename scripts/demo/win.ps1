# Helpers for driving the MuFuse window in the demo recording (024): find the window, move the
# mouse, click and type in client coordinates of the 1280 x 830 layout (scaled to the screen).
Add-Type @"
using System; using System.Runtime.InteropServices;
public struct RECT { public int Left, Top, Right, Bottom; }
public struct POINT { public int X, Y; }
public static class W {
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref POINT p);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f, int x, int y, int d, IntPtr e);
  [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr a, int x, int y, int cx, int cy, uint f);
}
"@
[W]::SetProcessDPIAware() | Out-Null
Add-Type -AssemblyName System.Windows.Forms

function Get-MonitorWindow {
  for ($i = 0; $i -lt 60; $i++) {
    $p = Get-Process mufuse_strip -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
    if ($p) { return $p.MainWindowHandle }
    Start-Sleep -Milliseconds 500
  }
  throw "no MuFuse window"
}

function Get-Client($h) {
  $r = New-Object RECT; [W]::GetClientRect($h, [ref]$r) | Out-Null
  $p = New-Object POINT; [W]::ClientToScreen($h, [ref]$p) | Out-Null
  [pscustomobject]@{ X = $p.X; Y = $p.Y; W = $r.Right; H = $r.Bottom; S = $r.Right / 1280.0 }
}

# Move the mouse smoothly to a point of the 1280 x 830 layout, so the video shows where it goes.
function Move-To($c, [double]$x, [double]$y, [int]$steps = 18) {
  $tx = [int]($c.X + $x * $c.S); $ty = [int]($c.Y + $y * $c.S)
  $cur = [System.Windows.Forms.Cursor]::Position
  for ($i = 1; $i -le $steps; $i++) {
    $k = $i / $steps; $e = 1 - [math]::Pow(1 - $k, 3)
    [W]::SetCursorPos([int]($cur.X + ($tx - $cur.X) * $e), [int]($cur.Y + ($ty - $cur.Y) * $e)) | Out-Null
    Start-Sleep -Milliseconds 16
  }
}

function Click-At($c, [double]$x, [double]$y) {
  Move-To $c $x $y
  Start-Sleep -Milliseconds 120
  [W]::mouse_event(0x0002, 0, 0, 0, [IntPtr]::Zero); Start-Sleep -Milliseconds 60
  [W]::mouse_event(0x0004, 0, 0, 0, [IntPtr]::Zero)
}

function Type-Slowly([string]$text, [int]$ms = 45) {
  foreach ($ch in $text.ToCharArray()) {
    $k = "$ch"
    if ("+^%~(){}[]".Contains($k)) { $k = "{$k}" }
    [System.Windows.Forms.SendKeys]::SendWait($k); Start-Sleep -Milliseconds $ms
  }
}
