<#
============================================================
 Dual-monitor wallpaper shuffler for Windows
 (PowerShell port of shuffle-wallpapers.sh)

 Uses only built-in .NET (System.Drawing) — no ImageMagick or
 other external tools required.

 IMPORTANT: The monitor dimensions/offsets below are just
 placeholders copied from the Linux/GNOME setup. Find your own
 with:
   Add-Type -AssemblyName System.Windows.Forms
   [System.Windows.Forms.Screen]::AllScreens | Format-Table DeviceName,Bounds
 `Bounds` gives you each monitor's width, height, and X/Y offset
 on the virtual desktop — use those values below.
============================================================
#>

$PortraitDir  = Join-Path $env:USERPROFILE 'Pictures\wallpapers\vertical'
$LandscapeDir = Join-Path $env:USERPROFILE 'Pictures\wallpapers\widescreen'
$OutputDir    = Join-Path $env:USERPROFILE 'Pictures\wallpapers\generated'
$Output       = Join-Path $OutputDir 'current.jpg'

# Monitor dimensions — adjust to match your setup (see note above)
$PortraitW  = 1080
$PortraitH  = 1920

$LandscapeW = 2560
$LandscapeH = 1440

$DesktopW   = 3640
$DesktopH   = 1920

# Where each monitor's image is placed on the combined canvas
$PortraitOffsetX  = 0
$PortraitOffsetY  = 0
$LandscapeOffsetX = 1080
$LandscapeOffsetY = 256

# Supported formats. Note: unlike the ImageMagick-based bash script,
# .NET's built-in GDI+ decoder does NOT support .webp out of the box.
$Extensions = @('*.jpg', '*.jpeg', '*.png', '*.bmp', '*.tiff')

Add-Type -AssemblyName System.Drawing

# ------------------------------------------------------------
# Helpers
# ------------------------------------------------------------

function Get-RandomImage {
    param([string]$Dir)

    $files = @(Get-ChildItem -Path $Dir -File -Include $Extensions -Recurse -ErrorAction SilentlyContinue)
    return $files
}

function Repair-Orientation {
    # Equivalent to ImageMagick's -auto-orient: rotate/flip in place
    # based on the EXIF orientation tag, then strip it.
    param([System.Drawing.Bitmap]$Bitmap)

    $orientationId = 0x0112
    if ($Bitmap.PropertyIdList -contains $orientationId) {
        $value = $Bitmap.GetPropertyItem($orientationId).Value[0]
        switch ($value) {
            2 { $Bitmap.RotateFlip([System.Drawing.RotateFlipType]::RotateNoneFlipX) }
            3 { $Bitmap.RotateFlip([System.Drawing.RotateFlipType]::Rotate180FlipNone) }
            4 { $Bitmap.RotateFlip([System.Drawing.RotateFlipType]::Rotate180FlipX) }
            5 { $Bitmap.RotateFlip([System.Drawing.RotateFlipType]::Rotate90FlipX) }
            6 { $Bitmap.RotateFlip([System.Drawing.RotateFlipType]::Rotate90FlipNone) }
            7 { $Bitmap.RotateFlip([System.Drawing.RotateFlipType]::Rotate270FlipX) }
            8 { $Bitmap.RotateFlip([System.Drawing.RotateFlipType]::Rotate270FlipNone) }
        }
        $Bitmap.RemovePropertyItem($orientationId)
    }
}

function Get-FilledCrop {
    # Equivalent to: -resize "WxH^" -gravity center -crop "WxH+0+0"
    # Scales the source to fully cover WxH, then crops the centered
    # WxH region.
    param(
        [string]$Path,
        [int]$TargetW,
        [int]$TargetH
    )

    $src = [System.Drawing.Bitmap]::FromFile($Path)
    try {
        Repair-Orientation -Bitmap $src

        $scale = [Math]::Max($TargetW / $src.Width, $TargetH / $src.Height)
        $scaledW = [Math]::Ceiling($src.Width * $scale)
        $scaledH = [Math]::Ceiling($src.Height * $scale)

        $cropX = [Math]::Floor(($scaledW - $TargetW) / 2)
        $cropY = [Math]::Floor(($scaledH - $TargetH) / 2)

        $result = New-Object System.Drawing.Bitmap $TargetW, $TargetH
        $g = [System.Drawing.Graphics]::FromImage($result)
        try {
            $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
            $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
            $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality

            $destRect = New-Object System.Drawing.Rectangle (-$cropX), (-$cropY), $scaledW, $scaledH
            $g.DrawImage($src, $destRect)
        }
        finally {
            $g.Dispose()
        }
        return $result
    }
    finally {
        $src.Dispose()
    }
}

function Set-Wallpaper {
    param([string]$Path)

    Add-Type @"
using System;
using System.Runtime.InteropServices;
public class Wallpaper {
    [DllImport("user32.dll", CharSet = CharSet.Auto)]
    public static extern int SystemParametersInfo(int uAction, int uParam, string lpvParam, int fuWinIni);
}
"@ -ErrorAction SilentlyContinue

    $SPI_SETDESKWALLPAPER = 0x0014
    $SPIF_UPDATEINIFILE   = 0x01
    $SPIF_SENDCHANGE      = 0x02

    # WallpaperStyle 22 = "Span" (one image stretched across all
    # monitors as one canvas) — the closest equivalent to GNOME's
    # 'spanned' picture-options mode used by the bash version.
    Set-ItemProperty -Path 'HKCU:\Control Panel\Desktop' -Name WallpaperStyle -Value '22'
    Set-ItemProperty -Path 'HKCU:\Control Panel\Desktop' -Name TileWallpaper -Value '0'

    [Wallpaper]::SystemParametersInfo($SPI_SETDESKWALLPAPER, 0, $Path, $SPIF_UPDATEINIFILE -bor $SPIF_SENDCHANGE) | Out-Null
}

# ------------------------------------------------------------
# Main
# ------------------------------------------------------------

New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null

$portraits  = Get-RandomImage -Dir $PortraitDir
$landscapes = Get-RandomImage -Dir $LandscapeDir

if ($portraits.Count -eq 0) {
    Write-Error "No portrait images found in:`n  $PortraitDir"
    exit 1
}

if ($landscapes.Count -eq 0) {
    Write-Error "No landscape images found in:`n  $LandscapeDir"
    exit 1
}

$portrait  = $portraits  | Get-Random
$landscape = $landscapes | Get-Random

Write-Output "Portrait:  $($portrait.Name)"
Write-Output "Landscape: $($landscape.Name)"

$portraitBmp  = Get-FilledCrop -Path $portrait.FullName  -TargetW $PortraitW  -TargetH $PortraitH
$landscapeBmp = Get-FilledCrop -Path $landscape.FullName -TargetW $LandscapeW -TargetH $LandscapeH

$canvas = New-Object System.Drawing.Bitmap $DesktopW, $DesktopH
$g = [System.Drawing.Graphics]::FromImage($canvas)
try {
    $g.Clear([System.Drawing.Color]::Black)
    $g.DrawImage($portraitBmp,  $PortraitOffsetX,  $PortraitOffsetY)
    $g.DrawImage($landscapeBmp, $LandscapeOffsetX, $LandscapeOffsetY)
}
finally {
    $g.Dispose()
    $portraitBmp.Dispose()
    $landscapeBmp.Dispose()
}

# Save to a temp file first, then move into place atomically
$tmp = Join-Path $OutputDir ("current.tmp." + [guid]::NewGuid().ToString("N") + ".jpg")
$jpegCodec = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq 'image/jpeg' }
$encParams = New-Object System.Drawing.Imaging.EncoderParameters 1
$encParams.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter ([System.Drawing.Imaging.Encoder]::Quality), 92
$canvas.Save($tmp, $jpegCodec, $encParams)
$canvas.Dispose()

Move-Item -Path $tmp -Destination $Output -Force

Set-Wallpaper -Path $Output

Write-Output "Wallpaper updated."
