# The stage for a real screen recording (031): a borderless window at the top left of the main
# screen showing the made-up desktop, so only it and the MuFuse windows are in the recorded area,
# never the person's own screen. Closes on Escape or when its process is stopped.
param([string]$Image, [int]$Width = 2560, [int]$Height = 1440)
Add-Type @"
using System; using System.Runtime.InteropServices;
public static class Dpi { [DllImport("user32.dll")] public static extern bool SetProcessDPIAware(); }
"@
[Dpi]::SetProcessDPIAware() | Out-Null
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
$form = New-Object System.Windows.Forms.Form
$form.FormBorderStyle = 'None'
$form.StartPosition = 'Manual'
$form.Location = New-Object System.Drawing.Point(0, 0)
$form.Size = New-Object System.Drawing.Size($Width, $Height)
$form.BackgroundImage = [System.Drawing.Image]::FromFile($Image)
$form.BackgroundImageLayout = 'Stretch'
$form.ShowInTaskbar = $false
$form.Text = 'MuFuse stage'
$form.KeyPreview = $true
$form.Add_KeyDown({ if ($_.KeyCode -eq 'Escape') { $form.Close() } })
[System.Windows.Forms.Application]::Run($form)
