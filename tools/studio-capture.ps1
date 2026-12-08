<#
.SYNOPSIS
  Capture the Roblox Studio window to a PNG file on disk.

.DESCRIPTION
  The Studio MCP's screen_capture returns its image inline, and a full-size Studio
  window exceeds what the cloud transport will carry ("media omitted: too large to
  send to Cloud"). This writes a bounded-width PNG to disk instead, so the render can
  be read straight back.

  Grabs the RobloxStudioBeta window with PrintWindow. A screen copy is used only when
  PrintWindow comes back black AND Studio is already the foreground window, so no
  other window is ever captured. A black frame fails instead of being saved.

.PARAMETER OutFile
  PNG path. Relative paths resolve against the current directory. Defaults to
  <repo>/ui/shots/studio-hud.png.

.PARAMETER MaxWidth
  Downscale to this width. The default 1400 gives 570-640 KB, under the 768 KB
  attachment limit; 1600 measured 782 KB and could not be opened.

.PARAMETER Restore
  Un-minimise the Studio window with SW_SHOWNOACTIVATE, which does not take focus.
  Off by default, because restoring changes what is on the user's screen. No capture
  can read a minimised window: it reports a 160x28 rect.

.EXAMPLE
  powershell -NoProfile -ExecutionPolicy Bypass -File tools/studio-capture.ps1 -Restore
#>
param(
  [string]$OutFile = "",
  [int]$MaxWidth = 1400,
  [switch]$Restore
)
$ErrorActionPreference = "Stop"
if ($MaxWidth -lt 1) { throw "-MaxWidth must be at least 1 (got $MaxWidth)" }
# Emit UTF-8 without a BOM: powershell.exe writes one by default, which breaks a
# caller that parses this output as JSON.
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
Add-Type -AssemblyName System.Drawing
Add-Type @"
using System;
using System.Runtime.InteropServices;
public class WinCap {
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hWnd, out RECT rect);
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr hWnd, IntPtr hdcBlt, uint nFlags);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left; public int Top; public int Right; public int Bottom; }
}
"@
[void][WinCap]::SetProcessDPIAware()

$MIN_AREA = 200000

function Get-WindowRect($handle) {
  $rect = New-Object WinCap+RECT
  [void][WinCap]::GetWindowRect($handle, [ref]$rect)
  return $rect
}

function Get-BlackFraction($bitmap, $width, $height) {
  $black = 0
  $total = 0
  for ($y = 0; $y -lt $height; $y += 24) {
    for ($x = 0; $x -lt $width; $x += 24) {
      $c = $bitmap.GetPixel($x, $y)
      $total++
      if ($c.R -lt 12 -and $c.G -lt 12 -and $c.B -lt 12) { $black++ }
    }
  }
  if ($total -eq 0) { return 1 }
  return $black / $total
}

# Exact process name only: a "*Studio*" match also catches Visual Studio, Android
# Studio and Studio3T, and picking the largest window would then capture one of those.
$pick = $null
foreach ($p in @(Get-Process -Name RobloxStudioBeta -ErrorAction SilentlyContinue)) {
  $handle = $p.MainWindowHandle
  if (-not $handle) { continue }
  $rect = Get-WindowRect $handle
  $area = ($rect.Right - $rect.Left) * ($rect.Bottom - $rect.Top)
  if (-not $pick -or $area -gt $pick.Area) {
    $pick = [pscustomobject]@{ Handle = $handle; Area = $area; Rect = $rect }
  }
}
if (-not $pick) { throw "No RobloxStudioBeta window found" }

if ($pick.Area -lt $MIN_AREA) {
  if (-not $Restore) {
    throw "Studio window is minimised ($($pick.Area) px). Bring it up, or rerun with -Restore to un-minimise it without taking focus."
  }
  [void][WinCap]::ShowWindow($pick.Handle, 4)
  Start-Sleep -Milliseconds 900
  $rect = Get-WindowRect $pick.Handle
  $area = ($rect.Right - $rect.Left) * ($rect.Bottom - $rect.Top)
  if ($area -lt $MIN_AREA) { throw "Studio window still unavailable after -Restore ($area px)" }
  $pick.Area = $area
  $pick.Rect = $rect
}

$h = $pick.Handle
$r = $pick.Rect
$w = $r.Right - $r.Left
$ht = $r.Bottom - $r.Top

$bmp = New-Object System.Drawing.Bitmap($w, $ht)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$hdc = $g.GetHdc()
$pwOk = [WinCap]::PrintWindow($h, $hdc, 2)
$g.ReleaseHdc($hdc)
$g.Dispose()

$method = "PrintWindow"
$blackFrac = Get-BlackFraction $bmp $w $ht
if ($blackFrac -gt 0.9 -and [WinCap]::GetForegroundWindow() -eq $h) {
  $g2 = [System.Drawing.Graphics]::FromImage($bmp)
  $g2.CopyFromScreen($r.Left, $r.Top, 0, 0, (New-Object System.Drawing.Size($w, $ht)))
  $g2.Dispose()
  $method = "screen(foreground)"
  $blackFrac = Get-BlackFraction $bmp $w $ht
}
if ($blackFrac -gt 0.9) {
  $bmp.Dispose()
  throw ("Capture came back {0}% black via {1}; refusing to save a blank image. Bring the Studio window up and retry." -f [math]::Round($blackFrac * 100, 1), $method)
}

# Resolve the output path before touching the filesystem: Split-Path on a bare file
# name returns an empty parent, which Test-Path rejects.
if (-not $OutFile) {
  $OutFile = Join-Path (Split-Path $PSScriptRoot -Parent) "ui/shots/studio-hud.png"
}
else {
  $OutFile = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutFile)
}
$dir = Split-Path $OutFile -Parent
if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }

$final = $bmp
$resized = $w -gt $MaxWidth
if ($resized) {
  $nw = $MaxWidth
  $nh = [int]($ht * $MaxWidth / $w)
  $res = New-Object System.Drawing.Bitmap($nw, $nh)
  $gr = [System.Drawing.Graphics]::FromImage($res)
  $gr.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $gr.DrawImage($bmp, 0, 0, $nw, $nh)
  $gr.Dispose()
  $final = $res
}
# Save beside the target and move it into place only once it is written, so a failed
# run can never leave an older render sitting at the documented path looking current.
$partial = "$OutFile.partial"
try {
  $final.Save($partial, [System.Drawing.Imaging.ImageFormat]::Png)
}
catch {
  if (Test-Path $partial) { Remove-Item $partial -Force }
  throw
}
$outW = $final.Width
$outH = $final.Height
# $final is the same bitmap as $bmp unless a resize created a second one.
if ($resized) { $final.Dispose() }
$bmp.Dispose()
Move-Item -Force $partial $OutFile
$bytes = (Get-Item $OutFile).Length

# Forward slashes keep this valid JSON without escaping every path separator.
[Console]::Out.WriteLine(('{{"path":"{0}","window":"{1}x{2}","saved":"{3}x{4}","bytes":{5},"method":"{6}","printWindowOk":{7},"blackFrac":{8}}}' -f `
    $OutFile.Replace('\', '/'), $w, $ht, $outW, $outH, $bytes, $method, $pwOk.ToString().ToLower(), [math]::Round($blackFrac, 4)))
