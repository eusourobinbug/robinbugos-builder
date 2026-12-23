<#
===============================================================================
  ROBIN BUG OS - BOAS-VINDAS
  BUG — O Fora da Lei do Código | Robin Bug — @eusourobinbug! 🎭🏹
===============================================================================
  Roda sozinho UMA vez, no primeiro login de cada usuário (RunOnce).

   1) Tela cheia com os papéis de parede do Bug passando, com frases
      debochadas enquanto o Windows termina de se arrumar.
   2) Cartão de boas-vindas: foto, recado de que este Windows foi pensado
      para os games, os canais do @eusourobinbug e botões para abrir o
      Toolbox ou ir jogar.

  -SoCanais : abre direto o cartão, numa janela normal (atalho da Área de
              Trabalho "Robin Bug - Canais").
#>
param([switch]$SoCanais)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase

# --- Onde estão os arquivos (na ISO: C:\RobinBug; no projeto: pasta Builder)
$aqui = $PSScriptRoot
$marcaArq = @("$aqui\marca.json", "$(Split-Path $aqui -Parent)\marca.json") | Where-Object { Test-Path $_ } | Select-Object -First 1
$marca = Get-Content $marcaArq -Raw -Encoding UTF8 | ConvertFrom-Json
$pastaFotos = @('C:\Windows\Web\Wallpaper\RobinBug', "$aqui\recursos\papeis-de-parede") | Where-Object { Test-Path $_ } | Select-Object -First 1
$fotos = @(Get-ChildItem $pastaFotos -Filter *.jpg | Sort-Object Name | ForEach-Object FullName)
$perfil = "$aqui\recursos\perfil-grande.png"
$toolbox = "$aqui\RobinBug-Toolbox.ps1"

# --- Frases na pegada do BUG -------------------------------------------------
$frases = @(
    'Instalando o Windows mais leve da quebrada...'
    'Removendo propaganda que você nem pediu.'
    'Expulsando o Edge... sem ressentimentos.'
    'Colocando o Copilot pra dormir. Shhh.'
    'Telemetria? Aqui não, parceiro.'
    'Liberando os FPS que estavam escondidos.'
    'Calibrando a mira do seu mouse.'
    'Dando um café pro processador.'
    'Se der erro, o nome é BUG mesmo. Assumo a responsabilidade.'
    'Tem um problema chato? Chega mais, cúmplice.'
    'Meu plano maligno? Você não pagar nada.'
    'Quase lá... o Bug só está terminando o café.'
)

function ConvertTo-Brush([string]$Cor) {
    return New-Object Windows.Media.SolidColorBrush([Windows.Media.ColorConverter]::ConvertFromString($Cor))
}

function Get-Foto([string]$Caminho) {
    $img = New-Object Windows.Media.Imaging.BitmapImage
    $img.BeginInit(); $img.CacheOption = 'OnLoad'; $img.UriSource = New-Object Uri($Caminho); $img.EndInit(); $img.Freeze()
    return $img
}

function Test-TemNavegador {
    <# Este Windows vem SEM navegador. Só abre links se já houver um instalado. #>
    $p = Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\Shell\Associations\UrlAssociations\https\UserChoice' -ErrorAction SilentlyContinue
    return [bool]($p -and $p.ProgId)
}

# --- Janela -------------------------------------------------------------------
[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Robin Bug OS" Background="Black" WindowStartupLocation="CenterScreen"
        FontFamily="Segoe UI" Foreground="White">
  <Grid>
    <!-- FASE 1: apresentação com fotos e frases -->
    <Grid x:Name="Fase1">
      <Image x:Name="FotoA" Stretch="UniformToFill"/>
      <Image x:Name="FotoB" Stretch="UniformToFill" Opacity="0"/>
      <Border VerticalAlignment="Top" HorizontalAlignment="Center" Margin="0,70,0,0"
              Background="#B0000000" CornerRadius="18" Padding="36,18" BorderBrush="#FF3B3B" BorderThickness="0,0,0,3">
        <StackPanel>
          <TextBlock x:Name="Frase" FontSize="34" FontWeight="SemiBold" TextAlignment="Center" TextWrapping="Wrap" MaxWidth="1100"/>
          <ProgressBar x:Name="Barra" Height="6" Margin="0,16,0,0" Minimum="0" Maximum="100"
                       Foreground="#3BB8FF" Background="#33FFFFFF" BorderThickness="0"/>
        </StackPanel>
      </Border>
      <Button x:Name="Pular" Content="Pular  &#x23ED;" HorizontalAlignment="Right" VerticalAlignment="Bottom"
              Margin="0,0,40,40" Padding="18,8" FontSize="16" Background="#80000000" Foreground="White"
              BorderBrush="#3BB8FF" Cursor="Hand"/>
    </Grid>

    <!-- FASE 2: cartão de boas-vindas -->
    <Grid x:Name="Fase2" Visibility="Collapsed">
      <Image x:Name="Fundo" Stretch="UniformToFill" Opacity="0.35"/>
      <Border Background="#E60B0F1A" CornerRadius="24" Padding="40" MaxWidth="1100" Margin="30"
              VerticalAlignment="Center" BorderBrush="#FF3B3B" BorderThickness="2">
        <Grid>
          <Grid.ColumnDefinitions>
            <ColumnDefinition Width="Auto"/>
            <ColumnDefinition Width="*"/>
          </Grid.ColumnDefinitions>
          <StackPanel Margin="0,0,36,0" VerticalAlignment="Top">
            <Ellipse Width="220" Height="220" Stroke="#3BB8FF" StrokeThickness="4">
              <Ellipse.Fill><ImageBrush x:Name="Perfil" Stretch="UniformToFill"/></Ellipse.Fill>
            </Ellipse>
            <TextBlock Text="Robin Bug OS" FontSize="26" FontWeight="Black" HorizontalAlignment="Center" Margin="0,16,0,0"/>
            <TextBlock x:Name="Arroba" FontSize="18" Foreground="#3BB8FF" HorizontalAlignment="Center"/>
          </StackPanel>
          <StackPanel Grid.Column="1">
            <TextBlock Text="Bem-vindo ao Robin Bug OS, cúmplice!" FontSize="34" FontWeight="Black" TextWrapping="Wrap"/>
            <TextBlock Text="BUG — O Fora da Lei do Código" FontSize="18" Foreground="#FF3B3B" Margin="0,4,0,14"/>
            <TextBlock FontSize="17" TextWrapping="Wrap" Foreground="#DDDDDD" LineHeight="26">
              Este Windows foi pensado para os <Run Foreground="#3BB8FF" FontWeight="Bold">GAMES</Run>:
              leve, sem propaganda, sem Copilot, sem telemetria e sem enrolação.
              Só o básico para ligar e jogar.
              <LineBreak/>Quer instalar Steam, Discord, drivers ou um navegador? Abra o
              <Run FontWeight="Bold">Robin Bug Toolbox</Run> (atalho na Área de Trabalho).
            </TextBlock>
            <TextBlock Text="Me segue que tem mais invenção vindo:" FontSize="16" FontWeight="SemiBold" Margin="0,18,0,8"/>
            <WrapPanel x:Name="Redes"/>
            <TextBlock Text="Fóruns e comunidades:" FontSize="16" FontWeight="SemiBold" Margin="0,10,0,8"/>
            <WrapPanel x:Name="Comunidades"/>
            <TextBlock x:Name="Aviso" FontSize="14" Foreground="#FFD54F" TextWrapping="Wrap" Margin="0,6,0,0"/>
            <StackPanel Orientation="Horizontal" Margin="0,20,0,0">
              <Button x:Name="BtnToolbox" Content="Abrir o Toolbox" Padding="22,10" FontSize="16" Margin="0,0,12,0"
                      Background="#1E2A44" Foreground="White" BorderBrush="#3BB8FF" Cursor="Hand"/>
              <Button x:Name="BtnJogar" Content="Bora jogar!  &#x1F3AE;" Padding="22,10" FontSize="16" FontWeight="Bold"
                      Background="#C62828" Foreground="White" BorderBrush="#FF3B3B" Cursor="Hand"/>
            </StackPanel>
            <TextBlock x:Name="Bordao" FontSize="15" FontStyle="Italic" Foreground="#FF6B6B" Margin="0,22,0,0"/>
            <TextBlock x:Name="Assinatura" FontSize="18" FontWeight="Bold" Foreground="#3BB8FF" Margin="0,4,0,0"/>
          </StackPanel>
        </Grid>
      </Border>
    </Grid>
  </Grid>
</Window>
'@
$janela = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml))
$ui = @{}
foreach ($n in 'Fase1', 'Fase2', 'FotoA', 'FotoB', 'Frase', 'Barra', 'Pular', 'Fundo', 'Perfil', 'Arroba', 'Redes',
               'Comunidades', 'Aviso', 'BtnToolbox', 'BtnJogar', 'Bordao', 'Assinatura') {
    $ui[$n] = $janela.FindName($n)
}

# --- Cartão (fase 2) ----------------------------------------------------------
if (Test-Path $perfil) { $ui.Perfil.ImageSource = Get-Foto $perfil }
if ($fotos) { $ui.Fundo.Source = Get-Foto ($fotos | Get-Random) }
$ui.Arroba.Text = $marca.Arroba
$ui.Bordao.Text = [char]0x201C + $marca.Bordao + [char]0x201D
$ui.Assinatura.Text = $marca.Assinatura

function Add-BotaoRede($Painel, $Rede) {
    $b = New-Object Windows.Controls.Button
    $b.Margin = '0,0,8,8'; $b.Padding = '12,6'; $b.Cursor = 'Hand'
    $b.Background = ConvertTo-Brush '#141C2E'; $b.Foreground = [Windows.Media.Brushes]::White
    $b.BorderBrush = ConvertTo-Brush '#FF3B3B'
    $sp = New-Object Windows.Controls.StackPanel
    $t1 = New-Object Windows.Controls.TextBlock; $t1.Text = $Rede.Nome; $t1.FontWeight = 'Bold'; $t1.FontSize = 14
    $t2 = New-Object Windows.Controls.TextBlock; $t2.Text = $marca.Arroba; $t2.FontSize = 12; $t2.Foreground = ConvertTo-Brush '#3BB8FF'
    $sp.Children.Add($t1) | Out-Null; $sp.Children.Add($t2) | Out-Null
    $b.Content = $sp
    $b.Tag = $Rede
    $b.ToolTip = $(if ($Rede.Link) { $Rede.Link } else { "$($Rede.Nome): procure por $($marca.Arroba)" })
    $b.Add_Click({
        param($s, $e)
        $r = $s.Tag
        if (-not $r.Link) { $ui.Aviso.Text = "$($r.Nome): procure por $($marca.Arroba). 😉"; return }
        $navBug = "$env:ProgramFiles\Robin Bug Browser\RobinBugBrowser.exe"
        if (Test-TemNavegador) {
            Start-Process $r.Link
        } elseif (Test-Path $navBug) {
            # Sem navegador padrão escolhido: abre no Robin Bug Browser, que já vem instalado.
            [Windows.Clipboard]::SetText($r.Link)
            Start-Process $navBug -ArgumentList "`"$($r.Link)`""
            $ui.Aviso.Text = "Abrindo o $($r.Nome) no Robin Bug Browser (link também copiado)."
        } else {
            [Windows.Clipboard]::SetText($r.Link)
            $ui.Aviso.Text = "Link do $($r.Nome) copiado: cole no navegador."
        }
    })
    $Painel.Children.Add($b) | Out-Null
}
foreach ($r in $marca.Redes) { Add-BotaoRede $ui.Redes $r }
foreach ($r in $marca.Comunidades) { Add-BotaoRede $ui.Comunidades $r }

$ui.BtnJogar.Add_Click({ $janela.Close() })
$ui.BtnToolbox.Add_Click({
    if (Test-Path $toolbox) {
        Start-Process powershell.exe -Verb RunAs -ArgumentList "-NoProfile -STA -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$toolbox`""
    }
    $janela.Close()
})
$janela.Add_KeyDown({ param($s, $e) if ($e.Key -eq 'Escape') { $janela.Close() } })

function Show-Fase2 {
    $ui.Fase1.Visibility = 'Collapsed'
    $ui.Fase2.Visibility = 'Visible'
    $janela.Topmost = $false   # deixa o Toolbox abrir por cima
}

# --- Apresentação (fase 1) ----------------------------------------------------
if ($SoCanais -or -not $fotos) {
    $janela.Width = 1180; $janela.Height = 760
    Show-Fase2
} else {
    $janela.WindowStyle = 'None'
    $janela.WindowState = 'Maximized'
    $janela.Topmost = $true
    $script:passo = 0
    $total = [math]::Max($fotos.Count, $frases.Count)
    $ui.FotoA.Source = Get-Foto $fotos[0]
    $ui.Frase.Text = $frases[0]
    $script:frente = $ui.FotoA; $script:tras = $ui.FotoB

    $relogio = New-Object Windows.Threading.DispatcherTimer
    $relogio.Interval = [TimeSpan]::FromSeconds(3.5)
    $relogio.Add_Tick({
        $script:passo++
        if ($script:passo -ge $total) { $relogio.Stop(); Show-Fase2; return }
        # Troca de foto com efeito de "dissolver".
        $script:tras.Source = Get-Foto $fotos[$script:passo % $fotos.Count]
        $entra = New-Object Windows.Media.Animation.DoubleAnimation(0, 1, [TimeSpan]::FromSeconds(1))
        $sai = New-Object Windows.Media.Animation.DoubleAnimation(1, 0, [TimeSpan]::FromSeconds(1))
        $script:tras.BeginAnimation([Windows.UIElement]::OpacityProperty, $entra)
        $script:frente.BeginAnimation([Windows.UIElement]::OpacityProperty, $sai)
        $script:frente, $script:tras = $script:tras, $script:frente
        $ui.Frase.Text = $frases[$script:passo % $frases.Count]
        $ui.Barra.Value = [math]::Round(100 * ($script:passo + 1) / $total)
    })
    $ui.Barra.Value = [math]::Round(100 / $total)
    $ui.Pular.Add_Click({ $relogio.Stop(); Show-Fase2 })
    $janela.Add_ContentRendered({ $relogio.Start() })
}

$janela.ShowDialog() | Out-Null
