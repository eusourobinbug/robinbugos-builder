<#
===============================================================================
  ROBIN BUG OS - ÍCONE DO TOOLBOX + BANNER DOS CANAIS
  BUG — O Fora da Lei do Código | Robin Bug — @eusourobinbug!
===============================================================================

  Desenha o ícone próprio do Robin Bug Toolbox (Toolbox\img\toolbox.ico) e
  converte o banner do Robin Bug (robin-bug.webp) para JPG
  (Toolbox\img\robin-bug.jpg), porque o Robin Bug OS vem sem o leitor de WebP.

  O ÍCONE (família Bug, desenho exclusivo deste app):
   - moldura: quadrado arredondado escuro com contorno vermelho neon;
   - olhos: duas PORCAS sextavadas azuis (de parafuso), com o furo no meio;
   - boca: uma CHAVE DE BOCA vermelha deitada em arco, formando o sorriso,
     com a "boca" da chave aberta na ponta direita.

  Como rodar (Windows PowerShell, com -STA):
     powershell -STA -ExecutionPolicy Bypass -File .\gerar-icone-toolbox.ps1
===============================================================================
#>
param([string]$Banner = (Join-Path $env:USERPROFILE '.claude\robin-bug.webp'))

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationCore, WindowsBase
$saida = Join-Path (Split-Path $PSScriptRoot -Parent) 'Toolbox\img'
New-Item -ItemType Directory -Force $saida | Out-Null

$conv = New-Object Windows.Media.BrushConverter
function Get-Pincel([string]$h) { $b = $conv.ConvertFromString($h); $b.Freeze(); $b }
function Get-Caneta([string]$h, [double]$w) {
    $p = New-Object Windows.Media.Pen((Get-Pincel $h), $w)
    $p.StartLineCap = 'Round'; $p.EndLineCap = 'Round'; $p.LineJoin = 'Round'; $p.Freeze(); $p
}
$vermelho = '#ff2e45'; $azul = '#3aa8ff'; $fundo = '#07090f'

function Get-Hexagono([double]$cx, [double]$cy, [double]$r) {
    $pts = for ($i = 0; $i -lt 6; $i++) { $a = [math]::PI / 180 * (60 * $i + 30); [string]::Format([Globalization.CultureInfo]::InvariantCulture, '{0:F1},{1:F1}', ($cx + $r * [math]::Cos($a)), ($cy + $r * [math]::Sin($a))) }
    [Windows.Media.Geometry]::Parse("M $($pts[0]) L $($pts[1..5] -join ' ') Z")
}

function Render-Icone([int]$T) {
    $dv = New-Object Windows.Media.DrawingVisual
    $dc = $dv.RenderOpen()
    $dc.PushTransform((New-Object Windows.Media.ScaleTransform ($T / 256), ($T / 256)))
    # Moldura (em tamanhos pequenos o contorno engrossa um pouco para não sumir).
    $borda = if ($T -le 24) { 26 } else { 20 }
    $dc.DrawRoundedRectangle((Get-Pincel $fundo), (Get-Caneta $vermelho $borda), (New-Object Windows.Rect 14, 14, 228, 228), 52, 52)
    # Olhos: porcas sextavadas azuis com furo.
    $traco = if ($T -le 24) { 18 } else { 13 }
    foreach ($x in 90, 166) {
        $dc.DrawGeometry($null, (Get-Caneta $azul $traco), (Get-Hexagono $x 104 24))
        if ($T -ge 32) { $dc.DrawEllipse((Get-Pincel $azul), $null, (New-Object Windows.Point $x, 104), 6.5, 6.5) }
    }
    # Boca: cabo da chave em arco (sorriso) terminando na "boca" aberta da chave.
    $cabo = if ($T -le 24) { 20 } else { 16 }
    $dc.DrawGeometry($null, (Get-Caneta $vermelho $cabo), [Windows.Media.Geometry]::Parse('M 64,158 Q 112,206 168,176'))
    # Cabeça da chave de boca: disco vermelho com o miolo vazado e a "boca" cortada para cima/direita.
    $cab = New-Object Windows.Media.EllipseGeometry((New-Object Windows.Point 184, 160), 28, 28)
    $furo = New-Object Windows.Media.EllipseGeometry((New-Object Windows.Point 184, 160), 10, 10)
    $boca = New-Object Windows.Media.RectangleGeometry((New-Object Windows.Rect 173, 116, 22, 44))
    $boca.Transform = New-Object Windows.Media.RotateTransform 45, 184, 160
    $g1 = [Windows.Media.Geometry]::Combine($cab, $furo, 'Exclude', $null)
    $dc.DrawGeometry((Get-Pincel $vermelho), $null, [Windows.Media.Geometry]::Combine($g1, $boca, 'Exclude', $null))
    $dc.Pop()
    $dc.Close()
    $bmp = New-Object Windows.Media.Imaging.RenderTargetBitmap $T, $T, 96, 96, ([Windows.Media.PixelFormats]::Pbgra32)
    $bmp.Render($dv)
    return $bmp
}

function Get-Png($Bitmap) {
    $enc = New-Object Windows.Media.Imaging.PngBitmapEncoder
    $enc.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($Bitmap))
    $ms = New-Object IO.MemoryStream; $enc.Save($ms); return , $ms.ToArray()
}

# --- Ícone (.ico com quadros PNG de 16 a 256) --------------------------------
$tamanhos = 16, 20, 24, 32, 40, 48, 64, 128, 256
$quadros = foreach ($t in $tamanhos) { , @{ T = $t; Dados = (Get-Png (Render-Icone $t)) } }
$ms = New-Object IO.MemoryStream
$bw = New-Object IO.BinaryWriter $ms
$bw.Write([uint16]0); $bw.Write([uint16]1); $bw.Write([uint16]$quadros.Count)
$pos = 6 + 16 * $quadros.Count
foreach ($q in $quadros) {
    $lado = if ($q.T -ge 256) { 0 } else { $q.T }
    $bw.Write([byte]$lado); $bw.Write([byte]$lado); $bw.Write([byte]0); $bw.Write([byte]0)
    $bw.Write([uint16]1); $bw.Write([uint16]32); $bw.Write([uint32]$q.Dados.Length); $bw.Write([uint32]$pos)
    $pos += $q.Dados.Length
}
foreach ($q in $quadros) { $bw.Write([byte[]]$q.Dados) }
[IO.File]::WriteAllBytes((Join-Path $saida 'toolbox.ico'), $ms.ToArray())
[IO.File]::WriteAllBytes((Join-Path $saida 'toolbox-256.png'), (Get-Png (Render-Icone 256)))
Write-Host "  ícone  $saida\toolbox.ico" -ForegroundColor Gray

# --- Banner dos Canais (WebP -> JPG) -----------------------------------------
if (Test-Path $Banner) {
    $jpg = Join-Path $saida 'robin-bug.jpg'
    try {
        # Leitor de WebP do Windows ("Extensões de Imagem WebP"), se estiver instalado.
        $dec = [Windows.Media.Imaging.BitmapDecoder]::Create((New-Object Uri $Banner), 'None', 'OnLoad')
        $enc = New-Object Windows.Media.Imaging.JpegBitmapEncoder
        $enc.QualityLevel = 90
        $enc.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($dec.Frames[0]))
        $fs = [IO.File]::Create($jpg); $enc.Save($fs); $fs.Close()
    } catch {
        # Sem o leitor de WebP: usa o FFmpeg, se existir (winget install Gyan.FFmpeg).
        if (-not (Get-Command ffmpeg.exe -ErrorAction SilentlyContinue)) { throw 'Sem leitor de WebP: instale as "Extensões de Imagem WebP" da Store ou o FFmpeg.' }
        & ffmpeg.exe -y -loglevel error -i $Banner -q:v 2 $jpg
    }
    Write-Host "  banner $jpg" -ForegroundColor Gray
} else { Write-Host "  [!] Banner não encontrado: $Banner" -ForegroundColor Yellow }
Write-Host '  Robin Bug — @eusourobinbug!' -ForegroundColor Cyan
