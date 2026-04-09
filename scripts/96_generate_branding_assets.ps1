param(
    [string]$OutputDir
)

$ErrorActionPreference = 'Stop'

Add-Type -AssemblyName System.Drawing

$repoRoot = Split-Path -Path $PSScriptRoot -Parent
if (-not $OutputDir) {
    $OutputDir = Join-Path $repoRoot 'site\assets'
}

New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null

function New-ColorBrush {
    param(
        [int]$A,
        [int]$R,
        [int]$G,
        [int]$B
    )

    return New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb($A, $R, $G, $B))
}

function Draw-Badges {
    param(
        [System.Drawing.Graphics]$Graphics,
        [int]$StartX,
        [int]$StartY,
        [string[]]$Labels,
        [System.Drawing.Font]$Font
    )

    $currentX = $StartX
    foreach ($label in $Labels) {
        $size = $Graphics.MeasureString($label, $Font)
        $width = [int][Math]::Ceiling($size.Width) + 32
        $height = [int][Math]::Ceiling($size.Height) + 16
        $rect = New-Object System.Drawing.RectangleF($currentX, $StartY, $width, $height)

        $badgePath = New-Object System.Drawing.Drawing2D.GraphicsPath
        $radius = 16
        $badgePath.AddArc($rect.X, $rect.Y, $radius, $radius, 180, 90)
        $badgePath.AddArc($rect.Right - $radius, $rect.Y, $radius, $radius, 270, 90)
        $badgePath.AddArc($rect.Right - $radius, $rect.Bottom - $radius, $radius, $radius, 0, 90)
        $badgePath.AddArc($rect.X, $rect.Bottom - $radius, $radius, $radius, 90, 90)
        $badgePath.CloseFigure()

        $badgeBrush = New-ColorBrush -A 210 -R 255 -G 252 -B 246
        $badgePen = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(50, 49, 39, 25)), 1.2
        $Graphics.FillPath($badgeBrush, $badgePath)
        $Graphics.DrawPath($badgePen, $badgePath)
        $Graphics.DrawString($label, $Font, (New-ColorBrush -A 255 -R 31 -G 28 -B 23), $currentX + 16, $StartY + 8)

        $badgeBrush.Dispose()
        $badgePen.Dispose()
        $badgePath.Dispose()

        $currentX += $width + 12
    }
}

function New-BrandImage {
    param(
        [string]$Path,
        [int]$Width,
        [int]$Height,
        [float]$TitleSize,
        [float]$SubtitleSize,
        [float]$BadgeSize,
        [float]$PillSize,
        [string]$Eyebrow,
        [string]$Title,
        [string]$Subtitle,
        [string[]]$Badges
    )

    $bitmap = New-Object System.Drawing.Bitmap $Width, $Height
    $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
    $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $graphics.CompositingQuality = [System.Drawing.Drawing2D.CompositingQuality]::HighQuality
    $graphics.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit

    $backgroundRect = New-Object System.Drawing.Rectangle 0, 0, $Width, $Height
    $backgroundBrush = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
        $backgroundRect,
        [System.Drawing.Color]::FromArgb(251, 246, 238),
        [System.Drawing.Color]::FromArgb(239, 229, 214),
        35
    )
    $graphics.FillRectangle($backgroundBrush, $backgroundRect)

    $overlay1 = New-ColorBrush -A 70 -R 198 -G 106 -B 28
    $overlay2 = New-ColorBrush -A 55 -R 15 -G 108 -B 116
    $overlay3 = New-ColorBrush -A 38 -R 79 -G 107 -B 55
    $graphics.FillEllipse($overlay1, -120, -80, [int]($Width * 0.42), [int]($Height * 0.78))
    $graphics.FillEllipse($overlay2, [int]($Width * 0.62), -100, [int]($Width * 0.34), [int]($Height * 0.52))
    $graphics.FillEllipse($overlay3, [int]($Width * 0.72), [int]($Height * 0.52), [int]($Width * 0.24), [int]($Height * 0.34))

    $panelBrush = New-ColorBrush -A 205 -R 255 -G 250 -B 242
    $panelPen = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(40, 49, 39, 25)), 1.4
    $panelRect = New-Object System.Drawing.RectangleF([single]($Width * 0.055), [single]($Height * 0.08), [single]($Width * 0.89), [single]($Height * 0.84))
    $panelPath = New-Object System.Drawing.Drawing2D.GraphicsPath
    $corner = [single]28
    $panelPath.AddArc($panelRect.X, $panelRect.Y, $corner, $corner, 180, 90)
    $panelPath.AddArc($panelRect.Right - $corner, $panelRect.Y, $corner, $corner, 270, 90)
    $panelPath.AddArc($panelRect.Right - $corner, $panelRect.Bottom - $corner, $corner, $corner, 0, 90)
    $panelPath.AddArc($panelRect.X, $panelRect.Bottom - $corner, $corner, $corner, 90, 90)
    $panelPath.CloseFigure()
    $graphics.FillPath($panelBrush, $panelPath)
    $graphics.DrawPath($panelPen, $panelPath)

    $eyebrowFont = New-Object System.Drawing.Font('Segoe UI Semibold', $PillSize, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
    $titleFont = New-Object System.Drawing.Font('Segoe UI Semibold', $TitleSize, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
    $subtitleFont = New-Object System.Drawing.Font('Segoe UI', $SubtitleSize, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
    $badgeFont = New-Object System.Drawing.Font('Segoe UI Semibold', $BadgeSize, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)

    $textBrush = New-ColorBrush -A 255 -R 31 -G 28 -B 23
    $mutedBrush = New-ColorBrush -A 255 -R 101 -G 94 -B 85
    $eyebrowBrush = New-ColorBrush -A 255 -R 156 -G 74 -B 7

    $left = [single]($Width * 0.10)
    $top = [single]($Height * 0.16)

    $graphics.DrawString($Eyebrow, $eyebrowFont, $eyebrowBrush, $left, $top)

    $titleRect = New-Object System.Drawing.RectangleF($left, [single]($top + 42), [single]($Width * 0.54), [single]($Height * 0.38))
    $titleMeasure = $graphics.MeasureString($Title, $titleFont, [int]$titleRect.Width)
    $graphics.DrawString($Title, $titleFont, $textBrush, $titleRect)

    $subtitleY = [single]($titleRect.Y + [Math]::Ceiling($titleMeasure.Height) + 12)
    $subtitleRect = New-Object System.Drawing.RectangleF($left, $subtitleY, [single]($Width * 0.52), [single]($Height * 0.18))
    $subtitleMeasure = $graphics.MeasureString($Subtitle, $subtitleFont, [int]$subtitleRect.Width)
    $graphics.DrawString($Subtitle, $subtitleFont, $mutedBrush, $subtitleRect)

    $badgeY = [int][Math]::Min([double]($Height * 0.76), [double]($subtitleRect.Y + [Math]::Ceiling($subtitleMeasure.Height) + 34))
    Draw-Badges -Graphics $graphics -StartX ([int]$left) -StartY $badgeY -Labels $Badges -Font $badgeFont

    $sideTitleFont = New-Object System.Drawing.Font('Segoe UI Semibold', [single]($BadgeSize + 8), [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
    $sideBodyFont = New-Object System.Drawing.Font('Segoe UI', [single]($BadgeSize + 1), [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Pixel)
    $rightX = [single]($Width * 0.66)
    $cardY = [single]($Height * 0.20)
    $cardW = [single]($Width * 0.20)
    $cardH = [single]($Height * 0.15)

    $cards = @(
        @{ Title = 'Default posture'; Body = 'Localhost-first'; Accent = [System.Drawing.Color]::FromArgb(255, 198, 106, 28) },
        @{ Title = 'Recommendation flow'; Body = 'Detect hardware first'; Accent = [System.Drawing.Color]::FromArgb(255, 15, 108, 116) },
        @{ Title = 'Release state'; Body = 'Pages + release ready'; Accent = [System.Drawing.Color]::FromArgb(255, 79, 107, 55) }
    )

    foreach ($card in $cards) {
        $cardPath = New-Object System.Drawing.Drawing2D.GraphicsPath
        $cardRect = New-Object System.Drawing.RectangleF($rightX, $cardY, $cardW, $cardH)
        $cardPath.AddArc($cardRect.X, $cardRect.Y, 24, 24, 180, 90)
        $cardPath.AddArc($cardRect.Right - 24, $cardRect.Y, 24, 24, 270, 90)
        $cardPath.AddArc($cardRect.Right - 24, $cardRect.Bottom - 24, 24, 24, 0, 90)
        $cardPath.AddArc($cardRect.X, $cardRect.Bottom - 24, 24, 24, 90, 90)
        $cardPath.CloseFigure()

        $cardBrush = New-ColorBrush -A 185 -R 255 -G 255 -B 255
        $cardPen = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(36, 49, 39, 25)), 1.2
        $graphics.FillPath($cardBrush, $cardPath)
        $graphics.DrawPath($cardPen, $cardPath)

        $accentBrush = New-Object System.Drawing.SolidBrush($card.Accent)
        $graphics.FillRectangle($accentBrush, $rightX + 18, $cardY + 18, 10, $cardH - 36)
        $graphics.DrawString($card.Title, $sideTitleFont, $textBrush, $rightX + 42, $cardY + 18)
        $graphics.DrawString($card.Body, $sideBodyFont, $mutedBrush, $rightX + 42, $cardY + 52)

        $accentBrush.Dispose()
        $cardBrush.Dispose()
        $cardPen.Dispose()
        $cardPath.Dispose()
        $cardY += $cardH + 16
    }

    $bitmap.Save($Path, [System.Drawing.Imaging.ImageFormat]::Png)

    $graphics.Dispose()
    $bitmap.Dispose()
    $backgroundBrush.Dispose()
    $overlay1.Dispose()
    $overlay2.Dispose()
    $overlay3.Dispose()
    $panelBrush.Dispose()
    $panelPen.Dispose()
    $panelPath.Dispose()
    $eyebrowFont.Dispose()
    $titleFont.Dispose()
    $subtitleFont.Dispose()
    $badgeFont.Dispose()
    $sideTitleFont.Dispose()
    $sideBodyFont.Dispose()
    $textBrush.Dispose()
    $mutedBrush.Dispose()
    $eyebrowBrush.Dispose()
}

$repoBannerPath = Join-Path $OutputDir 'repo-banner.png'
$socialPreviewPath = Join-Path $OutputDir 'social-preview.png'

New-BrandImage -Path $repoBannerPath -Width 1600 -Height 620 -TitleSize 66 -SubtitleSize 26 -BadgeSize 18 -PillSize 15 -Eyebrow 'WINDOWS 11 + WSL2 UBUNTU' -Title "OpenClaw VS Code`nHandoff Pack" -Subtitle 'Secure, adaptive OpenClaw + Ollama setup with guided phases, hardening gates, release packaging, and GitHub Pages automation.' -Badges @('Localhost-first', 'Hardware-aware', 'Release-ready')

New-BrandImage -Path $socialPreviewPath -Width 1280 -Height 640 -TitleSize 58 -SubtitleSize 24 -BadgeSize 16 -PillSize 14 -Eyebrow 'LOCAL AI SETUP + RELEASE FLOW' -Title "OpenClaw + Ollama`non Windows and WSL2" -Subtitle 'Public-facing setup pack with model recommendation, resumable install flow, validation, and GitHub-ready automation.' -Badges @('Guided setup', 'Security gate', 'Pages + releases')

Write-Host "Created branding assets:`n- $repoBannerPath`n- $socialPreviewPath"