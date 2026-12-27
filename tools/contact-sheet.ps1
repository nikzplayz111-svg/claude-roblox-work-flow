# Turns a playtest video into one picture with many frames, to judge movement.
# powershell -File tools/contact-sheet.ps1 -Video clip.mp4 -From 5 -Step 0.7 -Count 12 -Cols 3 -Out sheet.png -X 0 -Y 0 -W 1056 -H 624 -Scale 0.5
# -Video and -Out must be full paths. Do not ask for frames past the end of the clip.
param([string]$Video, [double]$From, [double]$Step, [int]$Count, [string]$Out, [int]$Cols = 4, [int]$X = 200, [int]$Y = 160, [int]$W = 700, [int]$H = 400, [double]$Scale = 0.6)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Runtime.WindowsRuntime
Add-Type -AssemblyName System.Drawing
[void][Windows.Storage.StorageFile, Windows.Storage, ContentType = WindowsRuntime]
[void][Windows.Media.Editing.MediaClip, Windows.Media, ContentType = WindowsRuntime]
[void][Windows.Media.Editing.MediaComposition, Windows.Media, ContentType = WindowsRuntime]
[void][Windows.Graphics.Imaging.BitmapDecoder, Windows.Graphics, ContentType = WindowsRuntime]
$asTask = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' })[0]
function Wait-Op($op, $type) { $t = $asTask.MakeGenericMethod($type).Invoke($null, @($op)); [void]$t.Wait(60000); $t.Result }
$file = Wait-Op ([Windows.Storage.StorageFile]::GetFileFromPathAsync($Video)) ([Windows.Storage.StorageFile])
$clip = Wait-Op ([Windows.Media.Editing.MediaClip]::CreateFromFileAsync($file)) ([Windows.Media.Editing.MediaClip])
$p = $clip.GetVideoEncodingProperties()
"video $($p.Width)x$($p.Height) length $($clip.OriginalDuration.TotalSeconds)"
$comp = New-Object Windows.Media.Editing.MediaComposition
[void][System.Collections.Generic.ICollection`1].MakeGenericType([Windows.Media.Editing.MediaClip]).GetMethod("Add").Invoke($comp.Clips, @($clip))
$cw = [int]($W * $Scale); $ch = [int]($H * $Scale)
$rows = [math]::Ceiling($Count / $Cols)
$bmp = New-Object System.Drawing.Bitmap ($cw * $Cols), ($ch * $rows)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.InterpolationMode = 'NearestNeighbor'
$font = New-Object System.Drawing.Font 'Consolas', 10
for ($i = 0; $i -lt $Count; $i++) {
  $t = $From + $i * $Step
  $s = Wait-Op ($comp.GetThumbnailAsync([TimeSpan]::FromSeconds($t), [int]$p.Width, [int]$p.Height, [Windows.Media.Editing.VideoFramePrecision]::NearestFrame)) ([Windows.Graphics.Imaging.ImageStream])
  $net = [System.IO.WindowsRuntimeStreamExtensions]::AsStreamForRead($s)
  $img = [System.Drawing.Image]::FromStream($net)
  $k = $img.Width / 1059.0
  $dst = New-Object System.Drawing.Rectangle (($i % $Cols) * $cw), ([math]::Floor($i / $Cols) * $ch), $cw, $ch
  $src = New-Object System.Drawing.Rectangle ([int]($X * $k)), ([int]($Y * $k)), ([int]($W * $k)), ([int]($H * $k))
  $g.DrawImage($img, $dst, $src, 'Pixel')
  $g.DrawString(('{0:0.00}' -f $t), $font, [System.Drawing.Brushes]::White, $dst.X + 2, $dst.Y + 2)
  $img.Dispose()
}
$bmp.Save($Out, 'Png')
"saved"
