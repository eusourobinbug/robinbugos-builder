<#
===============================================================================
  ROBIN BUG OS - GERADOR DE IMAGENS
  Robin Bug — @eusourobinbug! 🎭🏹
===============================================================================
  Pega as fotos originais da pasta "imagens" e cria tudo o que a ISO usa,
  na pasta Builder\recursos:

   papeis-de-parede\robinbug-NN.jpg  -> 1920x1080 com a marca no canto
                                        (fotos quadradas ganham um fundo
                                        desfocado para virar tela larga)
   tela-de-bloqueio.jpg              -> foto "02-telhado"
   instalador.bmp                    -> fundo do instalador do Windows
   fotos-de-perfil\user*.png/.bmp    -> foto de perfil (foto "01-rosto")
   logo-oem.bmp                      -> logo em Configurações > Sistema > Sobre
   botao-iniciar.png                 -> botão Iniciar do menu clássico
   robinbug.ico                      -> ícone dos atalhos

  COMO USAR (no Windows PowerShell 5.1, que já vem no Windows):
     powershell -STA -ExecutionPolicy Bypass -File .\gerar-imagens.ps1

  Quer trocar/adicionar papel de parede? Coloque a foto (.webp/.jpg/.png)
  na pasta "imagens" e rode de novo. A ordem segue o nome do arquivo.
  O "01-rosto" é sempre a foto de perfil e o "02-telhado" a tela de bloqueio.
#>

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationCore, PresentationFramework, WindowsBase

$raiz     = Split-Path $PSScriptRoot -Parent
$origem   = Join-Path $raiz 'imagens'
$recursos = Join-Path $raiz 'Builder\recursos'
$marca    = Get-Content (Join-Path $raiz 'marca.json') -Raw -Encoding UTF8 | ConvertFrom-Json

$L = 1920; $A = 1080   # tamanho final dos papéis de parede

function Read-Imagem {
    <# Abre uma imagem (webp, jpg, png...) usando os decodificadores do Windows. #>
    param([string]$Caminho)
    $bytes = [IO.File]::ReadAllBytes($Caminho)
    $img = New-Object Windows.Media.Imaging.BitmapImage
    $img.BeginInit()
    $img.CacheOption = 'OnLoad'
    $img.StreamSource = New-Object IO.MemoryStream(, $bytes)
    $img.EndInit()
    $img.Freeze()
    return $img
}

function Save-Imagem {
    <# Salva um bitmap como jpg, png ou bmp (bmp sempre em 24 bits). #>
    param($Bitmap, [string]$Caminho)
    $ext = [IO.Path]::GetExtension($Caminho).ToLower()
    switch ($ext) {
        '.jpg' { $enc = New-Object Windows.Media.Imaging.JpegBitmapEncoder; $enc.QualityLevel = 93 }
        '.png' { $enc = New-Object Windows.Media.Imaging.PngBitmapEncoder }
        '.bmp' {
            $enc = New-Object Windows.Media.Imaging.BmpBitmapEncoder
            $Bitmap = New-Object Windows.Media.Imaging.FormatConvertedBitmap($Bitmap, [Windows.Media.PixelFormats]::Bgr24, $null, 0)
        }
    }
    $enc.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($Bitmap))
    New-Item -ItemType Directory -Force (Split-Path $Caminho) | Out-Null
    $fs = [IO.File]::Create($Caminho)
    try { $enc.Save($fs) } finally { $fs.Close() }
}

function Render-Elemento {
    <# "Fotografa" um elemento de tela do WPF e devolve o bitmap. #>
    param($Elemento, [int]$Largura, [int]$Altura)
    $Elemento.Width = $Largura; $Elemento.Height = $Altura
    $Elemento.Measure((New-Object Windows.Size($Largura, $Altura)))
    $Elemento.Arrange((New-Object Windows.Rect(0, 0, $Largura, $Altura)))
    $Elemento.UpdateLayout()
    $rtb = New-Object Windows.Media.Imaging.RenderTargetBitmap($Largura, $Altura, 96, 96, [Windows.Media.PixelFormats]::Pbgra32)
    $rtb.Render($Elemento)
    $rtb.Freeze()
    return $rtb
}

function New-Texto {
    param([string]$Texto, [double]$Tamanho, [string]$Cor, [string]$Peso = 'Normal', [string]$Fonte = 'Segoe UI')
    $t = New-Object Windows.Controls.TextBlock
    $t.Text = $Texto
    $t.FontFamily = New-Object Windows.Media.FontFamily($Fonte)
    $t.FontSize = $Tamanho
    $t.FontWeight = [Windows.FontWeights]::$Peso
    $t.Foreground = New-Object Windows.Media.SolidColorBrush([Windows.Media.ColorConverter]::ConvertFromString($Cor))
    $sombra = New-Object Windows.Media.Effects.DropShadowEffect
    $sombra.BlurRadius = 12; $sombra.ShadowDepth = 0; $sombra.Opacity = 0.9
    $t.Effect = $sombra
    return $t
}

function New-Marca {
    <# Bloco de texto da marca (canto inferior esquerdo). #>
    param([double]$Escala = 1.0, [string]$Extra = '')
    $p = New-Object Windows.Controls.StackPanel
    $p.Children.Add((New-Texto 'ROBIN BUG OS' (44 * $Escala) '#FFFFFF' 'Black' 'Segoe UI Black')) | Out-Null
    $p.Children.Add((New-Texto 'BUG — O Fora da Lei do Código' (22 * $Escala) '#FF3B3B' 'SemiBold')) | Out-Null
    $p.Children.Add((New-Texto $marca.Arroba (22 * $Escala) '#3BB8FF' 'SemiBold')) | Out-Null
    if ($Extra) { $p.Children.Add((New-Texto $Extra (20 * $Escala) '#DDDDDD')) | Out-Null }
    return $p
}

function New-PapelDeParede {
    <#
      Monta um papel de parede 1920x1080:
       - foto larga: preenche a tela;
       - foto quadrada: fundo desfocado e escuro + foto nítida à direita,
         com a borda esquerda se misturando ao fundo.
      Coloca a marca no canto inferior esquerdo.
    #>
    param($Foto, [string]$Extra = '')
    $tela = New-Object Windows.Controls.Grid
    $tela.Background = [Windows.Media.Brushes]::Black
    $larga = ($Foto.PixelWidth / $Foto.PixelHeight) -gt 1.4

    if ($larga) {
        $img = New-Object Windows.Controls.Image
        $img.Source = $Foto; $img.Stretch = 'UniformToFill'
        $tela.Children.Add($img) | Out-Null
    } else {
        # Fundo: a mesma foto, ampliada, desfocada e escurecida.
        $fundo = New-Object Windows.Controls.Image
        $fundo.Source = $Foto; $fundo.Stretch = 'UniformToFill'; $fundo.Margin = '-80'
        $blur = New-Object Windows.Media.Effects.BlurEffect; $blur.Radius = 70
        $fundo.Effect = $blur
        $tela.Children.Add($fundo) | Out-Null
        $escuro = New-Object Windows.Controls.Border
        $escuro.Background = New-Object Windows.Media.SolidColorBrush([Windows.Media.Color]::FromArgb(170, 0, 0, 0))
        $tela.Children.Add($escuro) | Out-Null
        # Foto nítida encostada à direita.
        $frente = New-Object Windows.Controls.Image
        $frente.Source = $Foto; $frente.Stretch = 'Uniform'
        $frente.Width = $A; $frente.Height = $A; $frente.HorizontalAlignment = 'Right'
        $mascara = New-Object Windows.Media.LinearGradientBrush
        $mascara.StartPoint = '0,0'; $mascara.EndPoint = '1,0'
        $mascara.GradientStops.Add((New-Object Windows.Media.GradientStop([Windows.Media.Colors]::Transparent, 0))) | Out-Null
        $mascara.GradientStops.Add((New-Object Windows.Media.GradientStop([Windows.Media.Colors]::Black, 0.30))) | Out-Null
        $frente.OpacityMask = $mascara
        $tela.Children.Add($frente) | Out-Null
    }
    $m = New-Marca -Extra $Extra
    $m.HorizontalAlignment = 'Left'; $m.VerticalAlignment = 'Bottom'; $m.Margin = '60,0,0,60'
    $tela.Children.Add($m) | Out-Null
    return (Render-Elemento $tela $L $A)
}

function New-Quadrado {
    <# Recorta o centro da foto num quadrado e redimensiona (foto de perfil, logo). #>
    param($Foto, [int]$Tamanho, [double]$Brilho = 1.0, [double]$Zoom = 1.0)
    $g = New-Object Windows.Controls.Grid
    $g.Background = [Windows.Media.Brushes]::Black
    $g.ClipToBounds = $true
    $img = New-Object Windows.Controls.Image
    $img.Source = $Foto; $img.Stretch = 'UniformToFill'
    if ($Zoom -ne 1.0) {
        # Aproxima no rosto (que fica um pouco acima do centro da foto).
        $img.RenderTransformOrigin = '0.5,0.46'
        $img.RenderTransform = New-Object Windows.Media.ScaleTransform($Zoom, $Zoom)
    }
    [Windows.Media.RenderOptions]::SetBitmapScalingMode($img, 'HighQuality')
    $g.Children.Add($img) | Out-Null
    if ($Brilho -ne 1.0) {
        $camada = New-Object Windows.Controls.Border
        if ($Brilho -gt 1) { $cor = [Windows.Media.Color]::FromArgb([byte](255 * ($Brilho - 1)), 255, 255, 255) }
        else { $cor = [Windows.Media.Color]::FromArgb([byte](255 * (1 - $Brilho)), 0, 0, 0) }
        $camada.Background = New-Object Windows.Media.SolidColorBrush($cor)
        $g.Children.Add($camada) | Out-Null
    }
    return (Render-Elemento $g $Tamanho $Tamanho)
}

function New-Circulo {
    <# Foto recortada em círculo com fundo transparente (botão Iniciar). #>
    param($Foto, [int]$Tamanho, [double]$Brilho = 1.0)
    $q = New-Quadrado $Foto $Tamanho $Brilho 1.9
    $e = New-Object Windows.Shapes.Ellipse
    $pincel = New-Object Windows.Media.ImageBrush($q)
    $e.Fill = $pincel
    return (Render-Elemento $e $Tamanho $Tamanho)
}

function Save-Ico {
    <# Cria um .ico com vários tamanhos (formato PNG dentro do ICO). #>
    param($Foto, [string]$Caminho)
    $tamanhos = 256, 48, 32, 16
    $pngs = foreach ($t in $tamanhos) {
        $enc = New-Object Windows.Media.Imaging.PngBitmapEncoder
        $enc.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create((New-Circulo $Foto $t)))
        $ms = New-Object IO.MemoryStream; $enc.Save($ms); , $ms.ToArray()
    }
    $fs = [IO.File]::Create($Caminho); $bw = New-Object IO.BinaryWriter($fs)
    try {
        $bw.Write([uint16]0); $bw.Write([uint16]1); $bw.Write([uint16]$tamanhos.Count)
        $offset = 6 + 16 * $tamanhos.Count
        for ($i = 0; $i -lt $tamanhos.Count; $i++) {
            $t = $tamanhos[$i]; $b = if ($t -ge 256) { 0 } else { $t }
            $bw.Write([byte]$b); $bw.Write([byte]$b); $bw.Write([byte]0); $bw.Write([byte]0)
            $bw.Write([uint16]1); $bw.Write([uint16]32)
            $bw.Write([uint32]$pngs[$i].Length); $bw.Write([uint32]$offset)
            $offset += $pngs[$i].Length
        }
        foreach ($p in $pngs) { $bw.Write($p) }
    } finally { $bw.Close() }
}

# ----------------------------------------------------------------------------
Write-Host 'Robin Bug OS - gerando imagens...' -ForegroundColor Cyan
$fotos = Get-ChildItem $origem -File | Where-Object { $_.Extension -match '\.(webp|jpe?g|png|bmp)$' } | Sort-Object Name
if (-not $fotos) { throw "Nenhuma imagem em $origem" }
$rosto   = Read-Imagem ($fotos | Where-Object Name -like '01-*' | Select-Object -First 1).FullName
$telhado = Read-Imagem ($fotos | Where-Object Name -like '02-*' | Select-Object -First 1).FullName

if (Test-Path "$recursos\papeis-de-parede") { Get-ChildItem "$recursos\papeis-de-parede" -File | Remove-Item -Force }

# 1) Papéis de parede (todas as fotos, na ordem do nome).
$n = 0
foreach ($f in $fotos) {
    $n++
    $saida = Join-Path $recursos ('papeis-de-parede\robinbug-{0:D2}.jpg' -f $n)
    Save-Imagem (New-PapelDeParede (Read-Imagem $f.FullName)) $saida
    Write-Host "  papel de parede $n : $($f.Name)"
}

# 2) Tela de bloqueio (telhado, com marca).
Save-Imagem (New-PapelDeParede $telhado) "$recursos\tela-de-bloqueio.jpg"

# 3) Fundo do instalador do Windows (bmp 24 bits).
Save-Imagem (New-PapelDeParede $telhado -Extra 'Instalando... pega um café que o Bug resolve.') "$recursos\instalador.bmp"

# 4) Fotos de perfil (Windows usa estes nomes e tamanhos).
foreach ($nome in 'user', 'guest') {
    Save-Imagem (New-Quadrado $rosto 448) "$recursos\fotos-de-perfil\$nome.png"
    Save-Imagem (New-Quadrado $rosto 448) "$recursos\fotos-de-perfil\$nome.bmp"
    foreach ($t in 32, 40, 48, 192) { Save-Imagem (New-Quadrado $rosto $t) "$recursos\fotos-de-perfil\$nome-$t.png" }
}
Save-Imagem (New-Quadrado $rosto 448) "$recursos\perfil-grande.png"

# 5) Logo OEM (Configurações > Sistema > Sobre) - 120x120 bmp.
Save-Imagem (New-Quadrado $rosto 120) "$recursos\logo-oem.bmp"

# 6) Botão Iniciar do menu clássico: 3 estados empilhados (normal, mouse em
#    cima, clicado), cada um 48x48, com fundo transparente.
$t = 48
$pilha = New-Object Windows.Controls.StackPanel
foreach ($b in 1.0, 1.25, 0.7) {
    $i = New-Object Windows.Controls.Image; $i.Source = (New-Circulo $rosto $t $b); $i.Width = $t; $i.Height = $t
    $pilha.Children.Add($i) | Out-Null
}
Save-Imagem (Render-Elemento $pilha $t ($t * 3)) "$recursos\botao-iniciar.png"

# 7) Ícone.
Save-Ico $rosto "$recursos\robinbug.ico"

Write-Host "Pronto! Arquivos em $recursos" -ForegroundColor Green
Write-Host $marca.Assinatura -ForegroundColor Magenta
