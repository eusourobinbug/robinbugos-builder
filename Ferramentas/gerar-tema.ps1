<#
===============================================================================
  ROBIN BUG OS - GERADOR DO TEMA DARK (ÍCONES E PONTEIROS DO MOUSE)
  BUG — O Fora da Lei do Código | Robin Bug — @eusourobinbug!
===============================================================================

  Desenha do zero, com as cores do Bug (preto azulado, vermelho neon e azul
  neon), tudo o que o tema do Robin Bug OS troca no Windows:

  ÍCONES (Builder\recursos\tema\icones\*.ico)
    pasta, pasta-aberta       -> TODAS as pastas do Windows
    pasta-documentos, -downloads, -musicas, -imagens, -videos,
    -area-de-trabalho          -> pastas do usuário (com um símbolo no meio)
    pasta-jogos                -> a pasta C:\Jogos (com um controle)
    este-pc                    -> "Este Computador" (monitor com o Bug na tela)
    lixeira-vazia, -cheia      -> Lixeira
    disco                      -> discos (C:, D: ...)

  PONTEIROS DO MOUSE (Builder\recursos\tema\cursores\)
    seta, ajuda, mao (links), texto, mira (precisão: estilo mira de FPS),
    proibido, redimensionar (4 direções), mover, e os animados ocupado.ani
    e trabalhando.ani (anel girando vermelho e azul).

  Tudo é vetorial (desenhado com formas do WPF), então fica nítido em
  qualquer tamanho. Os símbolos das pastas usam a fonte "Segoe MDL2 Assets",
  que já vem no Windows.

  Como rodar (Windows PowerShell, com -STA):
    powershell -STA -ExecutionPolicy Bypass -File .\gerar-tema.ps1

  Também gera Builder\recursos\tema\previa.png, uma folha com tudo, para
  conferir antes de gerar a ISO.
===============================================================================
#>

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationCore, PresentationFramework, WindowsBase

$raiz    = Split-Path $PSScriptRoot -Parent
$saida   = Join-Path $raiz 'Builder\recursos\tema'
$pIcones = Join-Path $saida 'icones'
$pCursor = Join-Path $saida 'cursores'
New-Item -ItemType Directory -Force $pIcones, $pCursor | Out-Null

# Cores do Bug
$PRETO    = '#0B0F1A'
$GRAFITE  = '#1B2336'
$VERMELHO = '#FF3B47'
$AZUL     = '#3BB8FF'
$BRANCO   = '#F2F5FA'

# ============================================================================
#  FERRAMENTAS DE DESENHO
# ============================================================================
function Get-Pincel([string]$Cor) {
    $b = New-Object Windows.Media.SolidColorBrush ([Windows.Media.ColorConverter]::ConvertFromString($Cor))
    $b.Freeze(); return $b
}

function Get-Degrade([string]$Cima, [string]$Baixo) {
    $g = New-Object Windows.Media.LinearGradientBrush
    $g.StartPoint = '0,0'; $g.EndPoint = '0,1'
    $g.GradientStops.Add((New-Object Windows.Media.GradientStop ([Windows.Media.ColorConverter]::ConvertFromString($Cima)), 0))
    $g.GradientStops.Add((New-Object Windows.Media.GradientStop ([Windows.Media.ColorConverter]::ConvertFromString($Baixo)), 1))
    return $g
}

function Get-Brilho([string]$Cor, [double]$Raio) {
    # "Neon": sombra sem deslocamento, só o brilho em volta.
    $e = New-Object Windows.Media.Effects.DropShadowEffect
    $e.Color = [Windows.Media.ColorConverter]::ConvertFromString($Cor)
    $e.ShadowDepth = 0; $e.BlurRadius = $Raio; $e.Opacity = 0.9
    return $e
}

function Add-Forma {
    <# Desenha um caminho (sintaxe de caminho SVG/WPF) no canvas. #>
    param($Canvas, [string]$Dados, $Preenche = $null, [string]$Contorno = '', [double]$Espessura = 0,
          $Efeito = $null, [double]$Girar = 0, [double]$Cx = 0, [double]$Cy = 0, [double]$Opacidade = 1)
    $p = New-Object Windows.Shapes.Path
    $p.Data = [Windows.Media.Geometry]::Parse($Dados)
    if ($Preenche -is [string]) { $p.Fill = Get-Pincel $Preenche } elseif ($Preenche) { $p.Fill = $Preenche }
    if ($Contorno) { $p.Stroke = Get-Pincel $Contorno; $p.StrokeThickness = $Espessura }
    $p.StrokeLineJoin = 'Round'; $p.StrokeStartLineCap = 'Round'; $p.StrokeEndLineCap = 'Round'
    if ($Efeito) { $p.Effect = $Efeito }
    if ($Girar) { $p.RenderTransform = New-Object Windows.Media.RotateTransform($Girar, $Cx, $Cy) }
    $p.Opacity = $Opacidade
    [void]$Canvas.Children.Add($p)
}

function Add-Simbolo {
    <# Coloca um símbolo da fonte Segoe MDL2 Assets centralizado em (X,Y). #>
    param($Canvas, [int]$Codigo, [double]$X, [double]$Y, [double]$Tamanho, [string]$Cor, $Efeito = $null)
    $t = New-Object Windows.Controls.TextBlock
    $t.Text = [string][char]$Codigo
    $t.FontFamily = New-Object Windows.Media.FontFamily('Segoe MDL2 Assets')
    $t.FontSize = $Tamanho; $t.Foreground = Get-Pincel $Cor
    $t.Width = $Tamanho * 1.4; $t.Height = $Tamanho * 1.4
    $t.TextAlignment = 'Center'
    if ($Efeito) { $t.Effect = $Efeito }
    [Windows.Controls.Canvas]::SetLeft($t, $X - $t.Width / 2)
    [Windows.Controls.Canvas]::SetTop($t, $Y - $Tamanho * 0.62)
    [void]$Canvas.Children.Add($t)
}

function Add-Foto {
    <# Foto recortada num círculo (ou retângulo) dentro do desenho. #>
    param($Canvas, [string]$Arquivo, [double]$X, [double]$Y, [double]$L, [double]$A, [switch]$Circulo, [double]$Zoom = 1.0)
    $bytes = [IO.File]::ReadAllBytes($Arquivo)
    $img = New-Object Windows.Media.Imaging.BitmapImage
    $img.BeginInit(); $img.CacheOption = 'OnLoad'; $img.StreamSource = New-Object IO.MemoryStream(, $bytes); $img.EndInit()
    $pincel = New-Object Windows.Media.ImageBrush($img)
    $pincel.Stretch = 'UniformToFill'
    if ($Zoom -ne 1.0) { $pincel.RelativeTransform = New-Object Windows.Media.ScaleTransform($Zoom, $Zoom, 0.5, 0.45) }
    if ($Circulo) { $f = New-Object Windows.Shapes.Ellipse } else { $f = New-Object Windows.Shapes.Rectangle; $f.RadiusX = 4; $f.RadiusY = 4 }
    $f.Width = $L; $f.Height = $A; $f.Fill = $pincel
    [Windows.Controls.Canvas]::SetLeft($f, $X); [Windows.Controls.Canvas]::SetTop($f, $Y)
    [void]$Canvas.Children.Add($f)
}

function Render-Desenho {
    <#
      Chama o bloco de desenho num canvas do tamanho "Grade" (256 nos ícones,
      32 nos cursores) e fotografa no tamanho final pedido.
    #>
    param([scriptblock]$Desenho, [int]$Grade, [int]$Tamanho, $Param = $null)
    $c = New-Object Windows.Controls.Canvas
    $c.Width = $Grade; $c.Height = $Grade
    & $Desenho $c $Tamanho $Param
    $v = New-Object Windows.Controls.Viewbox
    $v.Child = $c
    $v.Width = $Tamanho; $v.Height = $Tamanho
    $v.Measure((New-Object Windows.Size($Tamanho, $Tamanho)))
    $v.Arrange((New-Object Windows.Rect(0, 0, $Tamanho, $Tamanho)))
    $v.UpdateLayout()
    $rtb = New-Object Windows.Media.Imaging.RenderTargetBitmap($Tamanho, $Tamanho, 96, 96, [Windows.Media.PixelFormats]::Pbgra32)
    $rtb.Render($v); $rtb.Freeze()
    return $rtb
}

function Get-Png($Bitmap) {
    $enc = New-Object Windows.Media.Imaging.PngBitmapEncoder
    $enc.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($Bitmap))
    $ms = New-Object IO.MemoryStream; $enc.Save($ms); return , $ms.ToArray()
}

function Get-Dib($Bitmap) {
    <#
      Imagem no formato antigo dos cursores (DIB 32 bits + máscara),
      que o Windows aceita em qualquer tamanho de ponteiro.
    #>
    $b = New-Object Windows.Media.Imaging.FormatConvertedBitmap($Bitmap, [Windows.Media.PixelFormats]::Bgra32, $null, 0)
    $w = $b.PixelWidth; $h = $b.PixelHeight; $stride = $w * 4
    $px = New-Object byte[] ($stride * $h); $b.CopyPixels($px, $stride, 0)
    $mascLinha = [int]([Math]::Ceiling($w / 32.0) * 4)
    $ms = New-Object IO.MemoryStream; $bw = New-Object IO.BinaryWriter($ms)
    $bw.Write([uint32]40); $bw.Write([int32]$w); $bw.Write([int32]($h * 2))
    $bw.Write([uint16]1); $bw.Write([uint16]32); $bw.Write([uint32]0)
    $bw.Write([uint32]($stride * $h + $mascLinha * $h)); $bw.Write([int32]0); $bw.Write([int32]0)
    $bw.Write([uint32]0); $bw.Write([uint32]0)
    for ($y = $h - 1; $y -ge 0; $y--) { $bw.Write($px, $y * $stride, $stride) }   # de baixo para cima
    $bw.Write((New-Object byte[] ($mascLinha * $h)))
    $bw.Flush(); return , $ms.ToArray()
}

function Write-Container {
    <#
      Monta um .ico (Tipo 1) ou .cur (Tipo 2). Cada item: @{ T = tamanho; Dados = bytes; Hx; Hy }
      No .cur, os campos Hx/Hy guardam o "ponto quente" (onde o clique acontece).
    #>
    param([object[]]$Itens, [int]$Tipo)
    $ms = New-Object IO.MemoryStream; $bw = New-Object IO.BinaryWriter($ms)
    $bw.Write([uint16]0); $bw.Write([uint16]$Tipo); $bw.Write([uint16]$Itens.Count)
    $off = 6 + 16 * $Itens.Count
    foreach ($i in $Itens) {
        $b = if ($i.T -ge 256) { 0 } else { $i.T }
        $bw.Write([byte]$b); $bw.Write([byte]$b); $bw.Write([byte]0); $bw.Write([byte]0)
        if ($Tipo -eq 1) { $bw.Write([uint16]1); $bw.Write([uint16]32) } else { $bw.Write([uint16]$i.Hx); $bw.Write([uint16]$i.Hy) }
        $bw.Write([uint32]$i.Dados.Length); $bw.Write([uint32]$off); $off += $i.Dados.Length
    }
    foreach ($i in $Itens) { $bw.Write($i.Dados) }
    $bw.Flush(); return , $ms.ToArray()
}

$script:Previa = New-Object System.Collections.ArrayList   # @{ Nome; Bitmap; Cursor }

function Save-Icone([string]$Nome, [scriptblock]$Desenho, $Param = $null) {
    $itens = foreach ($t in 256, 64, 48, 32, 24, 16) {
        @{ T = $t; Dados = (Get-Png (Render-Desenho $Desenho 256 $t $Param)) }
    }
    [IO.File]::WriteAllBytes((Join-Path $pIcones "$Nome.ico"), (Write-Container $itens 1))
    [void]$script:Previa.Add(@{ Nome = $Nome; Grande = (Render-Desenho $Desenho 256 128 $Param); Pequeno = (Render-Desenho $Desenho 256 32 $Param) })
    Write-Host "   ícone  $Nome.ico" -ForegroundColor Gray
}

function Get-CurBytes([scriptblock]$Desenho, [double]$Hx, [double]$Hy, $Param = $null, [int[]]$Tamanhos = @(32, 48, 64, 96, 128)) {
    $itens = foreach ($t in $Tamanhos) {
        $k = $t / 32.0
        @{ T = $t; Dados = (Get-Dib (Render-Desenho $Desenho 32 $t $Param)); Hx = [int][Math]::Round($Hx * $k); Hy = [int][Math]::Round($Hy * $k) }
    }
    return , (Write-Container $itens 2)
}

function Save-Cursor([string]$Nome, [scriptblock]$Desenho, [double]$Hx, [double]$Hy) {
    [IO.File]::WriteAllBytes((Join-Path $pCursor "$Nome.cur"), (Get-CurBytes $Desenho $Hx $Hy))
    [void]$script:Previa.Add(@{ Nome = $Nome; Grande = (Render-Desenho $Desenho 32 64); Pequeno = (Render-Desenho $Desenho 32 32); Cursor = $true })
    Write-Host "   ponteiro $Nome.cur" -ForegroundColor Gray
}

function Save-CursorAnimado([string]$Nome, [scriptblock]$Desenho, [double]$Hx, [double]$Hy, [int]$Quadros = 12, [int]$Velocidade = 5) {
    <#
      .ani = vários .cur seguidos dentro de um arquivo RIFF "ACON".
      Velocidade em 1/60 s por quadro (5 = 12 quadros por segundo).
    #>
    # Animados: até 64 px (igual aos do Windows), senão o arquivo não carrega.
    $frames = for ($q = 0; $q -lt $Quadros; $q++) { , (Get-CurBytes $Desenho $Hx $Hy ($q / $Quadros) @(32, 48, 64)) }
    $ms = New-Object IO.MemoryStream; $bw = New-Object IO.BinaryWriter($ms)
    $txt = { param($s) $bw.Write([Text.Encoding]::ASCII.GetBytes($s)) }
    & $txt 'RIFF'; $bw.Write([uint32]0); & $txt 'ACON'
    & $txt 'anih'; $bw.Write([uint32]36)
    $bw.Write([uint32]36); $bw.Write([uint32]$Quadros); $bw.Write([uint32]$Quadros)
    $bw.Write([uint32]0); $bw.Write([uint32]0); $bw.Write([uint32]32); $bw.Write([uint32]1)   # largura, altura, 32 bits, 1 plano
    $bw.Write([uint32]$Velocidade); $bw.Write([uint32]1)   # 1 = quadros são ícones/cursores
    $tamLista = 4; foreach ($f in $frames) { $tamLista += 8 + $f.Length + ($f.Length % 2) }
    & $txt 'LIST'; $bw.Write([uint32]$tamLista); & $txt 'fram'
    foreach ($f in $frames) {
        & $txt 'icon'; $bw.Write([uint32]$f.Length); $bw.Write($f)
        if ($f.Length % 2) { $bw.Write([byte]0) }
    }
    $bw.Flush()
    $bytes = $ms.ToArray()
    [BitConverter]::GetBytes([uint32]($bytes.Length - 8)).CopyTo($bytes, 4)
    [IO.File]::WriteAllBytes((Join-Path $pCursor "$Nome.ani"), $bytes)
    [void]$script:Previa.Add(@{ Nome = $Nome; Grande = (Render-Desenho $Desenho 32 64 0.15); Pequeno = (Render-Desenho $Desenho 32 32 0.15); Cursor = $true })
    Write-Host "   ponteiro $Nome.ani (animado, $Quadros quadros)" -ForegroundColor Gray
}

# ============================================================================
#  ÍCONES (grade 256 x 256)
# ============================================================================
Write-Host 'Robin Bug OS - gerando o tema dark...' -ForegroundColor Cyan
$fotoRosto = Join-Path $raiz 'Builder\recursos\perfil-grande.png'
$fotoTela  = Join-Path $raiz 'Builder\recursos\papeis-de-parede\robinbug-02.jpg'

# Pasta: aba de trás grafite com contorno vermelho neon, frente com degradê
# e uma linha azul neon. $P = @{ Simbolo = código da fonte; Rosto = $true; Aberta = $true }
$desenhoPasta = {
    param($c, $t, $P)
    $neon = $t -ge 48
    Add-Forma $c 'M16,58 Q16,40 34,40 L98,40 Q106,40 112,46 L124,60 L222,60 Q240,60 240,78 L240,198 Q240,216 222,216 L34,216 Q16,216 16,198 Z' `
        $GRAFITE $VERMELHO 6 $(if ($neon) { Get-Brilho $VERMELHO 14 })
    if ($P.Aberta) {
        Add-Forma $c 'M44,96 Q46,86 58,86 L238,86 Q252,86 248,100 L222,204 Q219,216 206,216 L30,216 Q16,216 19,202 Z' `
            (Get-Degrade '#2C3854' '#111726') $AZUL 5
    } else {
        Add-Forma $c 'M16,96 Q16,82 30,82 L226,82 Q240,82 240,96 L240,200 Q240,216 224,216 L32,216 Q16,216 16,200 Z' `
            (Get-Degrade '#2C3854' '#111726') $AZUL 5
    }
    if ($t -ge 24) {
        Add-Forma $c 'M34,100 L222,100' $null $VERMELHO 5 $(if ($neon) { Get-Brilho $VERMELHO 10 }) -Opacidade 0.9
    }
    if ($t -ge 32) {
        if ($P.Rosto) {
            Add-Forma $c 'M128,157 m-45,0 a45,45 0 1,0 90,0 a45,45 0 1,0 -90,0' $PRETO
            Add-Foto $c $fotoRosto 84 113 88 88 -Circulo -Zoom 1.6
            Add-Forma $c 'M128,157 m-45,0 a45,45 0 1,0 90,0 a45,45 0 1,0 -90,0' $null $AZUL 6 $(if ($neon) { Get-Brilho $AZUL 14 })
        } elseif ($P.Simbolo) {
            Add-Simbolo $c $P.Simbolo 128 160 82 $AZUL $(if ($neon) { Get-Brilho $AZUL 18 })
        }
    }
}

Save-Icone 'pasta'              $desenhoPasta @{ Rosto = $true }
Save-Icone 'pasta-aberta'       $desenhoPasta @{ Rosto = $true; Aberta = $true }
Save-Icone 'pasta-documentos'   $desenhoPasta @{ Simbolo = 0xE8A5 }
Save-Icone 'pasta-downloads'    $desenhoPasta @{ Simbolo = 0xE896 }
Save-Icone 'pasta-musicas'      $desenhoPasta @{ Simbolo = 0xE8D6 }
Save-Icone 'pasta-imagens'      $desenhoPasta @{ Simbolo = 0xE91B }
Save-Icone 'pasta-videos'       $desenhoPasta @{ Simbolo = 0xE714 }
Save-Icone 'pasta-area-de-trabalho' $desenhoPasta @{ Simbolo = 0xE7F4 }
Save-Icone 'pasta-jogos'        $desenhoPasta @{ Simbolo = 0xE7FC }

# Este Computador: monitor com o Bug na tela e base vermelha.
Save-Icone 'este-pc' {
    param($c, $t, $P)
    Add-Forma $c 'M110,182 L146,182 L156,214 L100,214 Z' $GRAFITE
    Add-Forma $c 'M70,212 L186,212 Q194,212 194,220 Q194,228 186,228 L70,228 Q62,228 62,220 Q62,212 70,212 Z' $VERMELHO $null 0 $(if ($t -ge 48) { Get-Brilho $VERMELHO 14 })
    Add-Forma $c 'M30,34 L226,34 Q242,34 242,50 L242,170 Q242,186 226,186 L30,186 Q14,186 14,170 L14,50 Q14,34 30,34 Z' $PRETO $AZUL 7 $(if ($t -ge 48) { Get-Brilho $AZUL 16 })
    if ($t -ge 24) { Add-Foto $c $fotoTela 30 50 196 120 } else { Add-Forma $c 'M30,50 L226,50 L226,170 L30,170 Z' $VERMELHO }
}

# Lixeira: corpo escuro com listras azuis e contorno vermelho. Cheia = tampa
# torta e "bugs" amassados saindo.
$desenhoLixeira = {
    param($c, $t, $P)
    $neon = $t -ge 48
    Add-Forma $c 'M58,82 L198,82 L182,226 Q180,238 168,238 L88,238 Q76,238 74,226 Z' (Get-Degrade '#2C3854' '#0F1422') $VERMELHO 7 $(if ($neon) { Get-Brilho $VERMELHO 14 })
    if ($t -ge 32) { foreach ($x in 100, 128, 156) { Add-Forma $c "M$x,106 L$x,214" $null $AZUL 9 -Opacidade 0.85 } }
    if ($P.Cheia) {
        Add-Forma $c 'M86,70 m-26,0 a26,26 0 1,0 52,0 a26,26 0 1,0 -52,0' $AZUL $PRETO 4
        Add-Forma $c 'M140,64 m-30,0 a30,30 0 1,0 60,0 a30,30 0 1,0 -60,0' $VERMELHO $PRETO 4
        Add-Forma $c 'M178,76 m-20,0 a20,20 0 1,0 40,0 a20,20 0 1,0 -40,0' '#C9D1E2' $PRETO 4
        Add-Forma $c 'M40,58 L216,58 Q226,58 226,68 L226,72 Q226,80 216,80 L40,80 Q30,80 30,72 L30,68 Q30,58 40,58 Z' $GRAFITE $AZUL 6 -Girar -16 -Cx 40 -Cy 70
    } else {
        Add-Forma $c 'M106,40 L150,40 Q160,40 160,50 L160,58 L96,58 L96,50 Q96,40 106,40 Z' $null $AZUL 6
        Add-Forma $c 'M40,58 L216,58 Q226,58 226,68 L226,72 Q226,80 216,80 L40,80 Q30,80 30,72 L30,68 Q30,58 40,58 Z' $GRAFITE $AZUL 6 $(if ($neon) { Get-Brilho $AZUL 12 })
    }
}
Save-Icone 'lixeira-vazia' $desenhoLixeira @{}
Save-Icone 'lixeira-cheia' $desenhoLixeira @{ Cheia = $true }

# Disco: bloco escuro com LED vermelho e faixa azul.
Save-Icone 'disco' {
    param($c, $t, $P)
    Add-Forma $c 'M36,72 L220,72 Q240,72 240,92 L240,172 Q240,192 220,192 L36,192 Q16,192 16,172 L16,92 Q16,72 36,72 Z' (Get-Degrade '#2C3854' '#0F1422') $AZUL 7 $(if ($t -ge 48) { Get-Brilho $AZUL 14 })
    Add-Forma $c 'M40,150 L170,150' $null $AZUL 10 -Opacidade 0.6
    Add-Forma $c 'M200,150 m-14,0 a14,14 0 1,0 28,0 a14,14 0 1,0 -28,0' $VERMELHO $null 0 $(if ($t -ge 32) { Get-Brilho $VERMELHO 18 })
    if ($t -ge 48) {
        $txt = New-Object Windows.Controls.TextBlock
        $txt.Text = 'BUG'; $txt.FontFamily = 'Segoe UI'; $txt.FontWeight = 'Black'; $txt.FontSize = 44; $txt.Foreground = Get-Pincel $VERMELHO
        [Windows.Controls.Canvas]::SetLeft($txt, 40); [Windows.Controls.Canvas]::SetTop($txt, 82); [void]$c.Children.Add($txt)
    }
}

# ============================================================================
#  PONTEIROS (grade 32 x 32; o ponto quente é dado na mesma grade)
# ============================================================================
$seta = 'M2,2 L2,25 L7.6,19.6 L11.4,28 L15,26.4 L11.2,18.2 L19,18.2 Z'

Save-Cursor 'seta' {
    param($c)
    Add-Forma $c $seta $PRETO $VERMELHO 1.7
    Add-Forma $c 'M4,7 L4,19' $null $AZUL 1.1 -Opacidade 0.9
} 2 2

Save-Cursor 'ajuda' {
    param($c)
    Add-Forma $c $seta $PRETO $VERMELHO 1.7
    $t = New-Object Windows.Controls.TextBlock
    $t.Text = '?'; $t.FontFamily = 'Segoe UI'; $t.FontWeight = 'Black'; $t.FontSize = 16; $t.Foreground = Get-Pincel $AZUL
    $t.Effect = Get-Brilho $PRETO 3
    [Windows.Controls.Canvas]::SetLeft($t, 19); [Windows.Controls.Canvas]::SetTop($t, 2); [void]$c.Children.Add($t)
} 2 2

Save-Cursor 'mao' {
    param($c)
    Add-Forma $c 'M11,4 Q13.6,1.6 16.2,4 L16.2,13.4 L23.6,14.6 Q27.2,15.3 26.8,18.8 L25.8,24.8 Q25,29.6 20.2,29.6 L13.8,29.6 Q11.2,29.6 9.8,27.6 L4.8,20.2 Q3.6,18 5.6,16.8 Q7.6,15.8 9.2,17.6 L11,19.6 Z' $PRETO $AZUL 1.7
    Add-Forma $c 'M19.6,14.4 L19.6,18.6 M23,15.2 L23,18.8' $null $AZUL 1.1
    Add-Forma $c 'M13.6,5 L13.6,12' $null $VERMELHO 1.2
} 13.6 2.5

Save-Cursor 'texto' {
    param($c)
    Add-Forma $c 'M11.5,4 L20.5,4 M16,4 L16,28 M11.5,28 L20.5,28' $null $PRETO 4.2
    Add-Forma $c 'M11.5,4 L20.5,4 M16,4 L16,28 M11.5,28 L20.5,28' $null $AZUL 1.9
} 16 16

Save-Cursor 'mira' {
    param($c)
    Add-Forma $c 'M16,7 a9,9 0 1,0 0.01,0' $null $PRETO 3.4
    Add-Forma $c 'M16,7 a9,9 0 1,0 0.01,0' $null $AZUL 1.5
    foreach ($l in 'M16,1.5 L16,11', 'M16,21 L16,30.5', 'M1.5,16 L11,16', 'M21,16 L30.5,16') {
        Add-Forma $c $l $null $PRETO 4; Add-Forma $c $l $null $VERMELHO 1.9
    }
    Add-Forma $c 'M16,14.4 a1.6,1.6 0 1,0 0.01,0' $VERMELHO $PRETO 0.8
} 16 16

Save-Cursor 'proibido' {
    param($c)
    Add-Forma $c 'M16,4 a12,12 0 1,0 0.01,0 M7.6,7.6 L24.4,24.4' $null $PRETO 6
    Add-Forma $c 'M16,4 a12,12 0 1,0 0.01,0 M7.6,7.6 L24.4,24.4' $null $VERMELHO 3.2
} 16 16

$duplaSeta = 'M16,2.5 L22.5,9.8 L18.3,9.8 L18.3,22.2 L22.5,22.2 L16,29.5 L9.5,22.2 L13.7,22.2 L13.7,9.8 L9.5,9.8 Z'
$desenhoDupla = { param($c, $t, $g) Add-Forma $c $duplaSeta $PRETO $VERMELHO 1.6 -Girar $g -Cx 16 -Cy 16 }
foreach ($par in @(@('redimensionar-vertical', 0), @('redimensionar-horizontal', 90), @('redimensionar-diagonal1', -45), @('redimensionar-diagonal2', 45))) {
    $g = $par[1]
    Save-Cursor $par[0] ([scriptblock]::Create("param(`$c) Add-Forma `$c '$duplaSeta' '$PRETO' '$VERMELHO' 1.6 -Girar $g -Cx 16 -Cy 16")) 16 16
}

Save-Cursor 'mover' {
    param($c)
    Add-Forma $c 'M16,1.5 L21.2,7.4 L17.6,7.4 L17.6,14.4 L24.6,14.4 L24.6,10.8 L30.5,16 L24.6,21.2 L24.6,17.6 L17.6,17.6 L17.6,24.6 L21.2,24.6 L16,30.5 L10.8,24.6 L14.4,24.6 L14.4,17.6 L7.4,17.6 L7.4,21.2 L1.5,16 L7.4,10.8 L7.4,14.4 L14.4,14.4 L14.4,7.4 L10.8,7.4 Z' $PRETO $AZUL 1.5
} 16 16

# Animados: anel girando (vermelho com rastro azul).
$desenhoAnel = {
    param($c, $t, $fase, $cx, $cy, $r)
    $graus = 360 * $fase
    Add-Forma $c "M$cx,$($cy - $r) a$r,$r 0 1,0 0.01,0" $null $GRAFITE ($r * 0.42)
    Add-Forma $c "M$cx,$($cy - $r) A$r,$r 0 0,1 $($cx + $r),$cy" $null $VERMELHO ($r * 0.42) -Girar $graus -Cx $cx -Cy $cy
    Add-Forma $c "M$($cx + $r),$cy A$r,$r 0 0,1 $cx,$($cy + $r)" $null $AZUL ($r * 0.42) -Girar $graus -Cx $cx -Cy $cy -Opacidade 0.75
}
Save-CursorAnimado 'ocupado' { param($c, $t, $f) & $desenhoAnel $c $t $f 16 16 10.5 } 16 16
Save-CursorAnimado 'trabalhando' {
    param($c, $t, $f)
    Add-Forma $c $seta $PRETO $VERMELHO 1.7
    & $desenhoAnel $c $t $f 23.5 23.5 5.6
} 2 2

# ============================================================================
#  FOLHA DE PRÉVIA
# ============================================================================
$cols = 6; $cel = 170
$linhas = [Math]::Ceiling($script:Previa.Count / $cols)
$grade = New-Object Windows.Controls.Canvas
$grade.Background = Get-Pincel '#070A12'
$i = 0
foreach ($item in $script:Previa) {
    $x = ($i % $cols) * $cel; $y = [Math]::Floor($i / $cols) * $cel
    # metade de baixo clara, para ver o ponteiro nos dois fundos
    $claro = New-Object Windows.Shapes.Rectangle; $claro.Width = $cel - 10; $claro.Height = 50; $claro.Fill = Get-Pincel '#E9EDF5'
    [Windows.Controls.Canvas]::SetLeft($claro, $x + 5); [Windows.Controls.Canvas]::SetTop($claro, $y + 112); [void]$grade.Children.Add($claro)
    $g = New-Object Windows.Controls.Image; $g.Source = $item.Grande
    $tg = if ($item.Cursor) { 64 } else { 96 }
    $g.Width = $tg; $g.Height = $tg
    [Windows.Controls.Canvas]::SetLeft($g, $x + ($cel - $tg) / 2); [Windows.Controls.Canvas]::SetTop($g, $y + 8); [void]$grade.Children.Add($g)
    foreach ($k in 0, 1) {
        $p = New-Object Windows.Controls.Image; $p.Source = $item.Pequeno; $p.Width = 32; $p.Height = 32
        [Windows.Media.RenderOptions]::SetBitmapScalingMode($p, 'NearestNeighbor')
        [Windows.Controls.Canvas]::SetLeft($p, $x + 40 + $k * 58); [Windows.Controls.Canvas]::SetTop($p, $y + 121); [void]$grade.Children.Add($p)
    }
    $n = New-Object Windows.Controls.TextBlock; $n.Text = $item.Nome; $n.FontSize = 11; $n.Foreground = Get-Pincel '#9AA6BF'
    $n.Width = $cel; $n.TextAlignment = 'Center'
    [Windows.Controls.Canvas]::SetLeft($n, $x); [Windows.Controls.Canvas]::SetTop($n, $y + 96); [void]$grade.Children.Add($n)
    $i++
}
$L = $cols * $cel; $A = [int]($linhas * $cel)
$grade.Width = $L; $grade.Height = $A
$grade.Measure((New-Object Windows.Size($L, $A))); $grade.Arrange((New-Object Windows.Rect(0, 0, $L, $A))); $grade.UpdateLayout()
$rtb = New-Object Windows.Media.Imaging.RenderTargetBitmap($L, $A, 96, 96, [Windows.Media.PixelFormats]::Pbgra32)
$rtb.Render($grade)
[IO.File]::WriteAllBytes((Join-Path $saida 'previa.png'), (Get-Png $rtb))

Write-Host ''
Write-Host "Pronto! Tudo em $saida" -ForegroundColor Green
Write-Host 'Robin Bug — @eusourobinbug! 🎭🏹' -ForegroundColor Cyan
