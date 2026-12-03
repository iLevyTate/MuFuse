# Find a word on screen with Windows' own text recognition (031/032): the demo recording reads the
# check-in's answers, which come in a shuffled order, and clicks the one it wants. Dot-sourced;
# Find-Text returns the centre of the first word that matches, in screen pixels, or $null.
Add-Type -AssemblyName System.Runtime.WindowsRuntime
$null = [Windows.Storage.StorageFile, Windows.Storage, ContentType = WindowsRuntime]
$null = [Windows.Media.Ocr.OcrEngine, Windows.Foundation, ContentType = WindowsRuntime]
$null = [Windows.Graphics.Imaging.BitmapDecoder, Windows.Graphics, ContentType = WindowsRuntime]
$script:asTask = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
    $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1'
  })[0]
function Await($op, [Type]$type) {
  $task = $script:asTask.MakeGenericMethod($type).Invoke($null, @($op)); $task.Wait() | Out-Null; $task.Result
}

# Recognise the words in a picture file; each with its box in the picture's pixels.
function Read-Words([string]$path) {
  $file = Await ([Windows.Storage.StorageFile]::GetFileFromPathAsync($path)) ([Windows.Storage.StorageFile])
  $stream = Await ($file.OpenAsync([Windows.Storage.FileAccessMode]::Read)) ([Windows.Storage.Streams.IRandomAccessStream])
  $decoder = Await ([Windows.Graphics.Imaging.BitmapDecoder]::CreateAsync($stream)) ([Windows.Graphics.Imaging.BitmapDecoder])
  $bitmap = Await ($decoder.GetSoftwareBitmapAsync()) ([Windows.Graphics.Imaging.SoftwareBitmap])
  $engine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromUserProfileLanguages()
  $result = Await ($engine.RecognizeAsync($bitmap)) ([Windows.Media.Ocr.OcrResult])
  $stream.Dispose()
  foreach ($line in $result.Lines) { foreach ($w in $line.Words) { [pscustomobject]@{ Text = $w.Text; Box = $w.BoundingRect } } }
}

# Capture a screen area and find `word` in it; its centre in screen pixels, or $null.
function Find-Text([string]$word, [int]$x, [int]$y, [int]$w, [int]$h) {
  # a new file each time (043): a locked or stale one was read instead of the screen
  $png = Join-Path $env:TEMP ("mufuse-find-{0}.png" -f [guid]::NewGuid().ToString("N"))
  & ffmpeg -y -loglevel error -f gdigrab -offset_x $x -offset_y $y -video_size "$($w - $w % 2)x$($h - $h % 2)" -i desktop -frames:v 1 $png
  if (-not (Test-Path $png)) { return $null }
  try {
    foreach ($found in Read-Words $png) {
      if ($found.Text -like "$word*") {
        return [pscustomobject]@{ X = $x + $found.Box.X + $found.Box.Width / 2; Y = $y + $found.Box.Y + $found.Box.Height / 2 }
      }
    }
    return $null
  } finally {
    Remove-Item $png -ErrorAction SilentlyContinue
  }
}
