# Draws the SquiggleWords launcher icon and writes every Android size.
# Run from the project root:  powershell -ExecutionPolicy Bypass -File tool\make_icon.ps1
# Needs Google Chrome, which turns the drawing into pixels.
param([string]$Chrome = 'C:\Program Files\Google\Chrome\Application\chrome.exe')
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$res = Join-Path (Get-Location) 'android\app\src\main\res'
$work = Join-Path ([IO.Path]::GetTempPath()) ('icon_' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $work | Out-Null

# The 1080 canvas is Android's 108dp icon layer. Launchers may crop to any
# shape, so the boat stays within 330 of the centre; only sea runs to the edge.
$boat = @'
<g transform="translate(180 172) scale(0.72)" stroke="#23233a" stroke-width="24" stroke-linejoin="round" stroke-linecap="round">
  <rect x="478" y="110" width="44" height="520" rx="10" fill="#c98a4b"/>
  <path d="M522 112 L655 152 L522 198 Z" fill="#ff5d73"/>
  <path d="M540 215 C598 254 648 303 692 340 L540 340 Z" fill="#ff5d5d"/>
  <path d="M540 340 L692 340 C733 384 760 420 778 455 L540 455 Z" fill="#ffd23f"/>
  <path d="M540 455 L778 455 C790 490 797 525 800 565 L540 565 Z" fill="#4cc46b"/>
  <path d="M460 215 C400 265 372 303 344 340 L460 340 Z" fill="#ff9a3c"/>
  <path d="M460 340 L344 340 C311 384 290 420 276 455 L460 455 Z" fill="#b06ce0"/>
  <path d="M460 455 L276 455 C258 490 247 525 240 565 L460 565 Z" fill="#4aa8ff"/>
  <path d="M110 620 L890 620 C870 760 800 850 700 850 L300 850 C200 850 130 760 110 620 Z" fill="#e5394b"/>
  <path d="M110 620 L890 620 L878 692 L122 692 Z" fill="#ffffff"/>
  <circle cx="330" cy="755" r="34" fill="#ffe27a"/>
  <circle cx="500" cy="755" r="34" fill="#ffe27a"/>
  <circle cx="670" cy="755" r="34" fill="#ffe27a"/>
</g>
<path d="M-60 748 Q30 700 120 748 T300 748 T480 748 T660 748 T840 748 T1020 748 T1200 748 L1200 1200 L-60 1200 Z" fill="#1f86e0" stroke="#23233a" stroke-width="18"/>
'@
$sky = '<rect x="-60" y="-60" width="1200" height="1200" fill="#bfe9ff"/>'

function Invoke-Render([string]$name, [string]$viewBox, [string]$content) {
    $html = Join-Path $work "$name.html"
    $png = Join-Path $work "$name.png"
    $svg = "<svg xmlns='http://www.w3.org/2000/svg' width='1080' height='1080' viewBox='$viewBox'>$content</svg>"
    [IO.File]::WriteAllText($html, "<!doctype html><body style='margin:0;overflow:hidden;background:transparent'>$svg</body>")
    $chromeArgs = @('--headless=new', '--disable-gpu', '--hide-scrollbars', "--user-data-dir=`"$work\profile`"",
        '--default-background-color=00000000', '--window-size=1080,1080',
        "--screenshot=`"$png`"", "`"file:///$($html -replace '\\','/')`"")
    Start-Process -FilePath $Chrome -ArgumentList $chromeArgs -Wait -WindowStyle Hidden
    if (-not (Test-Path $png)) { throw "Chrome did not draw $name" }
    return $png
}

function Save-Size([string]$source, [string]$target, [int]$size) {
    New-Item -ItemType Directory -Force -Path (Split-Path $target) | Out-Null
    $from = [Drawing.Image]::FromFile($source)
    $to = New-Object Drawing.Bitmap $size, $size
    $g = [Drawing.Graphics]::FromImage($to)
    $g.InterpolationMode = 'HighQualityBicubic'
    $g.PixelOffsetMode = 'HighQuality'
    $g.DrawImage($from, 0, 0, $size, $size)
    $g.Dispose()
    $to.Save($target, [Drawing.Imaging.ImageFormat]::Png)
    $to.Dispose()
    $from.Dispose()
}

$foreground = Invoke-Render 'foreground' '0 0 1080 1080' $boat
# Older phones get the visible middle of the icon, already rounded.
$legacy = Invoke-Render 'legacy' '180 180 720 720' ("<clipPath id='r'><rect x='190' y='190' width='700' height='700' rx='150'/></clipPath><g clip-path='url(#r)'>$sky$boat</g>")

$scales = @{ mdpi = 1; hdpi = 1.5; xhdpi = 2; xxhdpi = 3; xxxhdpi = 4 }
foreach ($d in $scales.Keys) {
    Save-Size $foreground "$res\mipmap-$d\ic_launcher_foreground.png" ([int](108 * $scales[$d]))
    Save-Size $legacy "$res\mipmap-$d\ic_launcher.png" ([int](48 * $scales[$d]))
}

$utf8 = New-Object Text.UTF8Encoding $false
New-Item -ItemType Directory -Force -Path "$res\mipmap-anydpi-v26" | Out-Null
[IO.File]::WriteAllText("$res\mipmap-anydpi-v26\ic_launcher.xml", @'
<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background"/>
    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>
</adaptive-icon>
'@, $utf8)
[IO.File]::WriteAllText("$res\values\ic_launcher_background.xml", @'
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="ic_launcher_background">#BFE9FF</color>
</resources>
'@, $utf8)

Remove-Item -Recurse -Force $work -ErrorAction SilentlyContinue
Write-Output 'Wrote icon'
