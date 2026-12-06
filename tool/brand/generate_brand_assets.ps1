# Draws every brand image the app and the store listing use, from code.
#
#   powershell -ExecutionPolicy Bypass -File tool/brand/generate_brand_assets.ps1 -Name "CINEQO AI" -Tagline "Ideas in. Videos out."
#
# Then regenerate the platform launcher icons:
#   dart run flutter_launcher_icons
#
# Colours here must match lib/theme.dart (Brand.*).
param(
  [string]$Name = "CINEQO AI",
  [string]$Tagline = "Ideas in. Videos out."
)

Add-Type -AssemblyName System.Drawing
$ErrorActionPreference = "Stop"

$root = Resolve-Path (Join-Path $PSScriptRoot "..\..")
$brandDir = Join-Path $root "assets\brand"
$storeDir = Join-Path $root "store"
New-Item -ItemType Directory -Force $brandDir, $storeDir | Out-Null

$pink   = [System.Drawing.Color]::FromArgb(255, 0xFF, 0x2E, 0x7E)
$orange = [System.Drawing.Color]::FromArgb(255, 0xFF, 0x8A, 0x1F)
$sun    = [System.Drawing.Color]::FromArgb(255, 0xFF, 0xD2, 0x3F)
$ink    = [System.Drawing.Color]::FromArgb(255, 0x14, 0x0F, 0x2B)
$white  = [System.Drawing.Color]::White

function New-Canvas([int]$w, [int]$h) {
  $bmp = New-Object System.Drawing.Bitmap $w, $h, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
  $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
  $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
  $g.Clear([System.Drawing.Color]::Transparent)
  return @($bmp, $g)
}

function Fill-Gradient($g, [float]$x, [float]$y, [float]$w, [float]$h) {
  $rect = New-Object System.Drawing.RectangleF $x, $y, $w, $h
  $brush = New-Object System.Drawing.Drawing2D.LinearGradientBrush $rect, $pink, $orange, 45.0
  $g.FillRectangle($brush, $rect)
  # A warm glow in the top-left corner for depth.
  $glow = New-Object System.Drawing.Drawing2D.GraphicsPath
  $glow.AddEllipse($x - $w * 0.35, $y - $h * 0.35, $w * 1.0, $h * 1.0)
  $pg = New-Object System.Drawing.Drawing2D.PathGradientBrush $glow
  $pg.CenterColor = [System.Drawing.Color]::FromArgb(70, 255, 255, 255)
  $pg.SurroundColors = @([System.Drawing.Color]::FromArgb(0, 255, 255, 255))
  $g.FillPath($pg, $glow)
}

# The mark: a bold "C" ring (for CINEQO) holding a play button, with a
# spark at its opening. (cx, cy) is the centre of the glyph box, s its side.
function Draw-Mark($g, [float]$cx, [float]$cy, [float]$s, $playColor, $sparkColor) {
  $x0 = $cx - $s / 2; $y0 = $cy - $s / 2
  function P([float]$u, [float]$v) { New-Object System.Drawing.PointF ($x0 + $u * $s), ($y0 + $v * $s) }

  # The C: a thick arc open to the right, with round ends.
  $r = 0.37 * $s
  $ring = New-Object System.Drawing.Pen $playColor, (0.15 * $s)
  $ring.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
  $ring.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
  $g.DrawArc($ring, ($cx - $r), ($cy - $r), (2 * $r), (2 * $r), 42, 276)

  # Play button inside the C.
  $tri = New-Object System.Drawing.Drawing2D.GraphicsPath
  $tri.AddPolygon([System.Drawing.PointF[]]@((P 0.43 0.38), (P 0.43 0.62), (P 0.62 0.50)))
  $pen = New-Object System.Drawing.Pen $playColor, ($s * 0.06)
  $pen.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Round
  $g.FillPath((New-Object System.Drawing.SolidBrush $playColor), $tri)
  $g.DrawPath($pen, $tri)

  # Four-point spark in the mouth of the C.
  $sx = 0.86; $sy = 0.50; $r2 = 0.12; $k = 0.025
  $spark = New-Object System.Drawing.Drawing2D.GraphicsPath
  $spark.AddBezier((P $sx ($sy - $r2)), (P ($sx + $k) ($sy - $k)), (P ($sx + $k) ($sy - $k)), (P ($sx + $r2) $sy))
  $spark.AddBezier((P ($sx + $r2) $sy), (P ($sx + $k) ($sy + $k)), (P ($sx + $k) ($sy + $k)), (P $sx ($sy + $r2)))
  $spark.AddBezier((P $sx ($sy + $r2)), (P ($sx - $k) ($sy + $k)), (P ($sx - $k) ($sy + $k)), (P ($sx - $r2) $sy))
  $spark.AddBezier((P ($sx - $r2) $sy), (P ($sx - $k) ($sy - $k)), (P ($sx - $k) ($sy - $k)), (P $sx ($sy - $r2)))
  $spark.CloseFigure()
  $g.FillPath((New-Object System.Drawing.SolidBrush $sparkColor), $spark)
}

function Save($bmp, $g, [string]$path) {
  $g.Dispose()
  $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose()
  Write-Host "wrote $path"
}

# Launcher icon (iOS, legacy Android, web): full-bleed gradient square.
$c = New-Canvas 1024 1024; $bmp = $c[0]; $g = $c[1]
Fill-Gradient $g 0 0 1024 1024
Draw-Mark $g 512 512 600 $white $sun
Save $bmp $g (Join-Path $brandDir "app_icon.png")

# Adaptive icon layers (Android 8+). flutter_launcher_icons insets the
# foreground by 16%, so the glyph is drawn large to land inside the safe zone.
$c = New-Canvas 1024 1024; $bmp = $c[0]; $g = $c[1]
Draw-Mark $g 512 512 640 $white $sun
Save $bmp $g (Join-Path $brandDir "app_icon_foreground.png")

$c = New-Canvas 1024 1024; $bmp = $c[0]; $g = $c[1]
Fill-Gradient $g 0 0 1024 1024
Save $bmp $g (Join-Path $brandDir "app_icon_background.png")

# In-app mark, drawn white on transparent; the app puts it on a gradient tile.
$c = New-Canvas 512 512; $bmp = $c[0]; $g = $c[1]
Draw-Mark $g 256 256 512 $white $sun
Save $bmp $g (Join-Path $brandDir "mark.png")

# Google Play: 512x512 hi-res icon.
$c = New-Canvas 512 512; $bmp = $c[0]; $g = $c[1]
Fill-Gradient $g 0 0 512 512
Draw-Mark $g 256 256 300 $white $sun
Save $bmp $g (Join-Path $storeDir "play_icon_512.png")

# Google Play: 1024x500 feature graphic.
$c = New-Canvas 1024 500; $bmp = $c[0]; $g = $c[1]
Fill-Gradient $g 0 0 1024 500
$tile = New-Object System.Drawing.Drawing2D.GraphicsPath
$tx = 96; $ty = 150; $ts = 200; $tr = 56
$tile.AddArc($tx, $ty, $tr, $tr, 180, 90)
$tile.AddArc($tx + $ts - $tr, $ty, $tr, $tr, 270, 90)
$tile.AddArc($tx + $ts - $tr, $ty + $ts - $tr, $tr, $tr, 0, 90)
$tile.AddArc($tx, $ty + $ts - $tr, $tr, $tr, 90, 90)
$tile.CloseFigure()
$g.FillPath((New-Object System.Drawing.SolidBrush $ink), $tile)
Draw-Mark $g ($tx + $ts / 2) ($ty + $ts / 2) 130 $white $sun

$fonts = New-Object System.Drawing.Text.PrivateFontCollection
$fonts.AddFontFile((Join-Path $root "assets\fonts\BricolageGrotesque-ExtraBold.ttf"))
$fonts.AddFontFile((Join-Path $root "assets\fonts\DMSans-SemiBold.ttf"))
$display = $fonts.Families | Where-Object { $_.Name -like "Bricolage*" } | Select-Object -First 1
$body = $fonts.Families | Where-Object { $_.Name -like "DM Sans*" } | Select-Object -First 1
if (-not $display) { $display = $fonts.Families[0] }
if (-not $body) { $body = $fonts.Families[-1] }
$titleFont = New-Object System.Drawing.Font $display, 104, ([System.Drawing.FontStyle]::Bold), ([System.Drawing.GraphicsUnit]::Pixel)
$tagFont = New-Object System.Drawing.Font $body, 38, ([System.Drawing.FontStyle]::Regular), ([System.Drawing.GraphicsUnit]::Pixel)
$g.DrawString($Name, $titleFont, (New-Object System.Drawing.SolidBrush $white), 340, 150)
$g.DrawString($Tagline, $tagFont, (New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(235, 255, 255, 255))), 348, 282)
Save $bmp $g (Join-Path $storeDir "feature_graphic_1024x500.png")
