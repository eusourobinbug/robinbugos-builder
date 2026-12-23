<#
===============================================================================
  ROBIN BUG OS - TOOLBOX (JANELA)
  BUG — O Fora da Lei do Código | Robin Bug — @eusourobinbug! 🎭🏹
===============================================================================

  A janela do Toolbox, no Estilo Bug. Quem abre este arquivo é o
  RobinBug-Toolbox.ps1 (não rode este direto). Todas as funções (o que cada
  botão faz de verdade) estão lá; aqui fica só a interface:

   - Barra lateral com as seções; cada seção mostra cartões com botões.
   - Cada clique roda a função num "trabalhador" em segundo plano (um
     runspace), então a janela não trava enquanto o winget baixa algo.
   - Tudo o que a função escreve aparece no REGISTRO, na parte de baixo, e
     é salvo em C:\RobinBug\logs\toolbox_DATA.log.
   - Ações que pedem confirmação ou um valor (dias, pasta...) perguntam
     numa janelinha antes de rodar.
===============================================================================
#>

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Xaml
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch { }   # acentos do winget/sfc no registro

$ArquivoToolbox = Join-Path $PSScriptRoot 'RobinBug-Toolbox.ps1'
$Recs = Join-Path $PSScriptRoot 'img'          # ícone do Toolbox e banner dos Canais
$LogArquivo = Join-Path $PastaLogs ("toolbox_{0:yyyyMMdd_HHmmss}.log" -f (Get-Date))

# ============================================================================
#  CORES DO ESTILO BUG
# ============================================================================
$C = @{
    bg = '#07090f'; surface = '#0e131e'; surface2 = '#151b29'; line = '#222b3e'
    fg = '#eaf0fa'; muted = '#8d97ad'; red = '#ff2e45'; blue = '#3aa8ff'
    ok = '#2fd27a'; warn = '#ffb020'; bad = '#ff5a6a'; onAccent = '#05070c'
    redSoft = '#24ff2e45'; blueSoft = '#243aa8ff'
}
$conv = New-Object Windows.Media.BrushConverter
function Get-Cor([string]$Hex) { $conv.ConvertFromString($Hex) }

$FonteTitulo = 'Chakra Petch, Bahnschrift SemiBold, Segoe UI Semibold'
$FonteTexto  = 'Inter, Segoe UI'
$FonteMono   = 'JetBrains Mono, Cascadia Mono, Consolas'
$FonteIcone  = 'Segoe Fluent Icons, Segoe MDL2 Assets'

# ============================================================================
#  JANELA (XAML)
# ============================================================================
$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Robin Bug Toolbox" Width="1180" Height="780" MinWidth="900" MinHeight="600"
        WindowStartupLocation="CenterScreen" Background="#07090f" Foreground="#eaf0fa"
        FontFamily="Inter, Segoe UI" FontSize="14" WindowStyle="None" ResizeMode="CanResize">
  <WindowChrome.WindowChrome>
    <WindowChrome CaptionHeight="52" ResizeBorderThickness="6" CornerRadius="0" GlassFrameThickness="0" UseAeroCaptionButtons="False"/>
  </WindowChrome.WindowChrome>
  <Window.Resources>
    <SolidColorBrush x:Key="Bg" Color="#07090f"/>
    <SolidColorBrush x:Key="Surface" Color="#0e131e"/>
    <SolidColorBrush x:Key="Surface2" Color="#151b29"/>
    <SolidColorBrush x:Key="Line" Color="#222b3e"/>
    <SolidColorBrush x:Key="Fg" Color="#eaf0fa"/>
    <SolidColorBrush x:Key="Muted" Color="#8d97ad"/>
    <SolidColorBrush x:Key="Red" Color="#ff2e45"/>
    <SolidColorBrush x:Key="Blue" Color="#3aa8ff"/>
    <SolidColorBrush x:Key="RedSoft" Color="#24ff2e45"/>
    <SolidColorBrush x:Key="BlueSoft" Color="#243aa8ff"/>

    <Style x:Key="Btn" TargetType="Button">
      <Setter Property="Foreground" Value="#eaf0fa"/>
      <Setter Property="Background" Value="#151b29"/>
      <Setter Property="BorderBrush" Value="#222b3e"/>
      <Setter Property="BorderThickness" Value="1"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="FontSize" Value="13.5"/>
      <Setter Property="MinHeight" Value="40"/>
      <Setter Property="Padding" Value="16,0"/>
      <Setter Property="Margin" Value="0,0,8,8"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="b" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                    BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="12" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="BorderBrush" Value="#3aa8ff"/></Trigger>
              <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="b" Property="BorderBrush" Value="#3aa8ff"/><Setter TargetName="b" Property="BorderThickness" Value="2"/></Trigger>
              <Trigger Property="IsPressed" Value="True"><Setter TargetName="b" Property="RenderTransform"><Setter.Value><ScaleTransform ScaleX=".97" ScaleY=".97"/></Setter.Value></Setter><Setter TargetName="b" Property="RenderTransformOrigin" Value=".5,.5"/></Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter TargetName="b" Property="Opacity" Value=".4"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="BtnPrimario" TargetType="Button" BasedOn="{StaticResource Btn}">
      <Setter Property="Background" Value="#3aa8ff"/>
      <Setter Property="BorderBrush" Value="#3aa8ff"/>
      <Setter Property="Foreground" Value="#05070c"/>
    </Style>
    <Style x:Key="BtnPerigo" TargetType="Button" BasedOn="{StaticResource Btn}">
      <Setter Property="Background" Value="Transparent"/>
      <Setter Property="BorderBrush" Value="#ff5a6a"/>
      <Setter Property="Foreground" Value="#ff5a6a"/>
    </Style>
    <Style x:Key="BtnTitulo" TargetType="Button" BasedOn="{StaticResource Btn}">
      <Setter Property="Width" Value="42"/>
      <Setter Property="MinHeight" Value="34"/>
      <Setter Property="Height" Value="34"/>
      <Setter Property="Padding" Value="0"/>
      <Setter Property="Margin" Value="6,0,0,0"/>
      <Setter Property="FontFamily" Value="Segoe Fluent Icons, Segoe MDL2 Assets"/>
      <Setter Property="FontSize" Value="11"/>
      <Setter Property="WindowChrome.IsHitTestVisibleInChrome" Value="True"/>
    </Style>
    <Style x:Key="Nav" TargetType="RadioButton">
      <Setter Property="Foreground" Value="#8d97ad"/>
      <Setter Property="FontSize" Value="14"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Margin" Value="0,0,0,4"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="RadioButton">
            <Border x:Name="b" Background="Transparent" BorderBrush="Transparent" BorderThickness="1" CornerRadius="10" Padding="12,9">
              <ContentPresenter/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Background" Value="#151b29"/></Trigger>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="b" Property="Background" Value="#24ff2e45"/>
                <Setter TargetName="b" Property="BorderBrush" Value="#55ff2e45"/>
                <Setter Property="Foreground" Value="#ff2e45"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style TargetType="CheckBox">
      <Setter Property="Foreground" Value="#eaf0fa"/>
      <Setter Property="Margin" Value="0,0,8,8"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="CheckBox">
            <Border x:Name="b" Background="#151b29" BorderBrush="#222b3e" BorderThickness="1" CornerRadius="10" Padding="10,8" MinWidth="250">
              <StackPanel Orientation="Horizontal">
                <Border x:Name="caixa" Width="18" Height="18" CornerRadius="5" BorderBrush="#3a4766" BorderThickness="1.5" Background="Transparent" VerticalAlignment="Center">
                  <TextBlock x:Name="v" Text="&#xE73E;" FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets" FontSize="11" Foreground="#05070c" HorizontalAlignment="Center" VerticalAlignment="Center" Visibility="Collapsed"/>
                </Border>
                <ContentPresenter Margin="10,0,0,0" VerticalAlignment="Center"/>
              </StackPanel>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="BorderBrush" Value="#3aa8ff"/></Trigger>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="caixa" Property="Background" Value="#3aa8ff"/>
                <Setter TargetName="caixa" Property="BorderBrush" Value="#3aa8ff"/>
                <Setter TargetName="v" Property="Visibility" Value="Visible"/>
                <Setter TargetName="b" Property="Background" Value="#243aa8ff"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style TargetType="TextBox" x:Key="Campo">
      <Setter Property="Background" Value="#05070c"/>
      <Setter Property="Foreground" Value="#eaf0fa"/>
      <Setter Property="BorderBrush" Value="#222b3e"/>
      <Setter Property="CaretBrush" Value="#3aa8ff"/>
      <Setter Property="Padding" Value="10,8"/>
      <Setter Property="FontSize" Value="14"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="TextBox">
            <Border x:Name="b" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="12">
              <ScrollViewer x:Name="PART_ContentHost" Margin="{TemplateBinding Padding}"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="b" Property="BorderBrush" Value="#3aa8ff"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <!-- Barra de rolagem fina e escura -->
    <Style x:Key="Polegar" TargetType="Thumb">
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Thumb"><Border x:Name="p" CornerRadius="4" Background="#2a3550"/>
            <ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="p" Property="Background" Value="#3aa8ff"/></Trigger></ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style TargetType="ScrollBar">
      <Setter Property="Background" Value="Transparent"/>
      <Setter Property="Width" Value="8"/>
      <Setter Property="MinWidth" Value="8"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ScrollBar">
            <Track x:Name="PART_Track" IsDirectionReversed="True" Margin="0,2">
              <Track.Thumb><Thumb Style="{StaticResource Polegar}"/></Track.Thumb>
            </Track>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
      <Style.Triggers>
        <Trigger Property="Orientation" Value="Horizontal">
          <Setter Property="Width" Value="Auto"/>
          <Setter Property="MinWidth" Value="0"/>
          <Setter Property="Height" Value="8"/>
          <Setter Property="Template">
            <Setter.Value>
              <ControlTemplate TargetType="ScrollBar">
                <Track x:Name="PART_Track" Margin="2,0"><Track.Thumb><Thumb Style="{StaticResource Polegar}"/></Track.Thumb></Track>
              </ControlTemplate>
            </Setter.Value>
          </Setter>
        </Trigger>
      </Style.Triggers>
    </Style>
  </Window.Resources>

  <Border BorderBrush="#222b3e" BorderThickness="1" Background="#07090f">
  <Grid>
    <Grid.RowDefinitions>
      <RowDefinition Height="52"/>
      <RowDefinition Height="*"/>
      <RowDefinition Height="Auto"/>
    </Grid.RowDefinitions>

    <!-- Barra de título -->
    <Border Grid.Row="0" Background="#0b0f18" BorderBrush="#222b3e" BorderThickness="0,0,0,1">
      <DockPanel Margin="14,0,10,0" LastChildFill="False">
        <Image x:Name="Logo" DockPanel.Dock="Left" Width="30" Height="30" Margin="0,0,10,0" VerticalAlignment="Center"/>
        <StackPanel DockPanel.Dock="Left" Orientation="Vertical" VerticalAlignment="Center">
          <TextBlock FontFamily="Chakra Petch, Bahnschrift SemiBold, Segoe UI Semibold" FontSize="17" FontWeight="Bold">
            <Run Text="Robin Bug "/><Run Text="Toolbox" Foreground="#ff2e45"/>
          </TextBlock>
          <TextBlock x:Name="SubTitulo" FontSize="11" Foreground="#8d97ad" Text="Ajustes para games do Robin Bug OS"/>
        </StackPanel>
        <Button x:Name="BFechar" DockPanel.Dock="Right" Style="{StaticResource BtnTitulo}" Content="&#xE8BB;"/>
        <Button x:Name="BMax" DockPanel.Dock="Right" Style="{StaticResource BtnTitulo}" Content="&#xE922;"/>
        <Button x:Name="BMin" DockPanel.Dock="Right" Style="{StaticResource BtnTitulo}" Content="&#xE921;"/>
      </DockPanel>
    </Border>

    <!-- Corpo: menu lateral + página -->
    <Grid Grid.Row="1">
      <Grid.ColumnDefinitions>
        <ColumnDefinition Width="232"/>
        <ColumnDefinition Width="*"/>
      </Grid.ColumnDefinitions>
      <Border Grid.Column="0" Background="#0b0f18" BorderBrush="#222b3e" BorderThickness="0,0,1,0">
        <DockPanel Margin="12,14,12,12">
          <TextBlock DockPanel.Dock="Bottom" TextWrapping="Wrap" FontSize="11.5" Foreground="#8d97ad" Margin="6,10,0,0">
            <Run Text="Robin "/><Run Text="Bug" Foreground="#ff2e45" FontWeight="Bold"/><Run Text=" — @eusourobinbug"/>
          </TextBlock>
          <ScrollViewer VerticalScrollBarVisibility="Auto">
            <StackPanel x:Name="Menu"/>
          </ScrollViewer>
        </DockPanel>
      </Border>
      <ScrollViewer x:Name="Rolagem" Grid.Column="1" VerticalScrollBarVisibility="Auto" Padding="28,22,28,28">
        <StackPanel x:Name="Pagina" MaxWidth="980" HorizontalAlignment="Stretch"/>
      </ScrollViewer>
      <!-- Aviso rápido (toast) -->
      <Border x:Name="Toast" Grid.Column="1" Background="#eaf0fa" CornerRadius="12" Padding="16,10" Margin="0,0,24,18"
              HorizontalAlignment="Right" VerticalAlignment="Bottom" Visibility="Collapsed">
        <TextBlock x:Name="ToastTexto" Foreground="#07090f" FontWeight="SemiBold"/>
      </Border>
    </Grid>

    <!-- Registro -->
    <Border Grid.Row="2" Background="#0b0f18" BorderBrush="#222b3e" BorderThickness="0,1,0,0">
      <Grid Margin="16,10,16,12">
        <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
        <DockPanel Grid.Row="0" LastChildFill="True" Margin="0,0,0,8">
          <TextBlock DockPanel.Dock="Left" Text="REGISTRO" FontSize="11" FontWeight="SemiBold" Foreground="#8d97ad" VerticalAlignment="Center"/>
          <Border x:Name="Selo" DockPanel.Dock="Left" Margin="12,0,0,0" CornerRadius="999" BorderThickness="1" Padding="10,2" BorderBrush="#2fd27a" Background="#202fd27a" VerticalAlignment="Center">
            <TextBlock x:Name="Status" Text="● Pronto" FontSize="12" FontWeight="Bold" Foreground="#2fd27a"/>
          </Border>
          <StackPanel DockPanel.Dock="Right" Orientation="Horizontal">
            <Button x:Name="BParar" Style="{StaticResource BtnPerigo}" Content="Parar" MinHeight="30" Height="30" Margin="8,0,0,0" Visibility="Collapsed"/>
            <Button x:Name="BRecolher" Style="{StaticResource Btn}" Content="Esconder" MinHeight="30" Height="30" Margin="8,0,0,0"/>
            <Button x:Name="BCopiar" Style="{StaticResource Btn}" Content="Copiar" MinHeight="30" Height="30" Margin="8,0,0,0"/>
            <Button x:Name="BLimpar" Style="{StaticResource Btn}" Content="Limpar" MinHeight="30" Height="30" Margin="8,0,0,0"/>
          </StackPanel>
          <TextBlock x:Name="Tarefa" Margin="12,0,0,0" Foreground="#8d97ad" FontSize="12" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
        </DockPanel>
        <TextBox x:Name="Log" Grid.Row="1" Height="112" IsReadOnly="True" TextWrapping="NoWrap" AcceptsReturn="True"
                 VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Auto"
                 Background="#05070c" Foreground="#c9d3e6" BorderBrush="#222b3e" BorderThickness="1" Padding="10,8"
                 FontFamily="JetBrains Mono, Cascadia Mono, Consolas" FontSize="12.5"/>
      </Grid>
    </Border>
  </Grid>
  </Border>
</Window>
'@

$janela = [Windows.Markup.XamlReader]::Parse($xaml)
$ui = @{}
foreach ($n in 'Logo', 'SubTitulo', 'BFechar', 'BMax', 'BMin', 'Menu', 'Rolagem', 'Pagina', 'Toast', 'ToastTexto',
               'Selo', 'Status', 'BParar', 'BRecolher', 'BCopiar', 'BLimpar', 'Tarefa', 'Log') {
    $ui[$n] = $janela.FindName($n)
}
$icoArq = Join-Path $Recs 'toolbox.ico'
if (-not (Test-Path $icoArq)) { $icoArq = Join-Path $PSScriptRoot 'recursos\robinbug.ico' }
if (Test-Path $icoArq) {
    try {
        $dec = New-Object Windows.Media.Imaging.IconBitmapDecoder((New-Object Uri $icoArq), 'None', 'OnLoad')
        $maior = $dec.Frames | Sort-Object { $_.PixelWidth } -Descending | Select-Object -First 1
        $janela.Icon = $maior; $ui.Logo.Source = $maior
    } catch { }
}
$ui.SubTitulo.Text = "$($VersaoWin.Nome) $($VersaoWin.Versao) · build $($VersaoWin.Build)"
if ($Versao) { $ui.SubTitulo.Text = "Robin Bug OS $($Versao.Nivel) · $($Versao.Variante) · $($VersaoWin.Nome) $($VersaoWin.Versao)" }

# Barra de título própria
$ui.BFechar.Add_Click({ $janela.Close() })
$ui.BMin.Add_Click({ $janela.WindowState = 'Minimized' })
$ui.BMax.Add_Click({ $janela.WindowState = $(if ($janela.WindowState -eq 'Maximized') { 'Normal' } else { 'Maximized' }) })
$janela.Add_StateChanged({ $janela.BorderThickness = $(if ($janela.WindowState -eq 'Maximized') { 7 } else { 0 }) })

# ============================================================================
#  REGISTRO E AVISOS
# ============================================================================
function Add-Log([string]$Linha) {
    $ui.Log.AppendText($Linha + "`r`n")
    $ui.Log.ScrollToEnd()
    Add-Content $LogArquivo $Linha -Encoding UTF8 -ErrorAction SilentlyContinue
}
$toastRelogio = New-Object Windows.Threading.DispatcherTimer
$toastRelogio.Interval = [TimeSpan]::FromSeconds(2.8)
$toastRelogio.Add_Tick({ $ui.Toast.Visibility = 'Collapsed'; $toastRelogio.Stop() })
function Show-Toast([string]$Texto) {
    $ui.ToastTexto.Text = $Texto; $ui.Toast.Visibility = 'Visible'
    $toastRelogio.Stop(); $toastRelogio.Start()
}
function Set-Status([string]$Texto, [string]$Cor) {
    $ui.Status.Text = "● $Texto"; $ui.Status.Foreground = Get-Cor $Cor
    $ui.Selo.BorderBrush = Get-Cor $Cor
    $ui.Selo.Background = Get-Cor ('#20' + $Cor.TrimStart('#'))
}
$ui.BCopiar.Add_Click({ if ($ui.Log.Text) { [Windows.Clipboard]::SetText($ui.Log.Text); Show-Toast 'Registro copiado.' } })
$ui.BLimpar.Add_Click({ $ui.Log.Clear() })
$ui.BRecolher.Add_Click({
    if ($ui.Log.Visibility -eq 'Visible') { $ui.Log.Visibility = 'Collapsed'; $ui.BRecolher.Content = 'Mostrar' }
    else { $ui.Log.Visibility = 'Visible'; $ui.BRecolher.Content = 'Esconder' }
})

# ============================================================================
#  JANELINHA DE PERGUNTA (confirmação ou valor), no Estilo Bug
# ============================================================================
function Show-Pergunta {
    param([string]$Titulo, [string]$Texto, [switch]$ComCampo, [string]$Padrao = '', [string]$Botao = 'Continuar', [switch]$Perigo)
    $x = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Width="460" SizeToContent="Height" WindowStyle="None" ResizeMode="NoResize" Background="#0e131e" Foreground="#eaf0fa"
        WindowStartupLocation="CenterOwner" ShowInTaskbar="False" FontFamily="Inter, Segoe UI" FontSize="14">
  <Border BorderBrush="#ff2e45" BorderThickness="1.5" Padding="22,20">
    <StackPanel>
      <TextBlock x:Name="T" FontFamily="Chakra Petch, Bahnschrift SemiBold, Segoe UI Semibold" FontSize="19" FontWeight="Bold" TextWrapping="Wrap"/>
      <TextBlock x:Name="M" Margin="0,10,0,0" TextWrapping="Wrap" Foreground="#c9d3e6" LineHeight="20"/>
      <TextBox x:Name="E" Margin="0,14,0,0" Visibility="Collapsed"/>
      <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,18,0,0">
        <Button x:Name="N" Content="Cancelar" IsCancel="True"/>
        <Button x:Name="S" IsDefault="True"/>
      </StackPanel>
    </StackPanel>
  </Border>
</Window>
'@
    $d = [Windows.Markup.XamlReader]::Parse($x)
    $d.Owner = $janela
    $d.FindName('T').Text = $Titulo
    $d.FindName('M').Text = $Texto
    $s = $d.FindName('S'); $n = $d.FindName('N'); $e = $d.FindName('E')
    $s.Content = $Botao
    $s.Style = $janela.Resources[$(if ($Perigo) { 'BtnPerigo' } else { 'BtnPrimario' })]
    $n.Style = $janela.Resources['Btn']
    $e.Style = $janela.Resources['Campo']
    if ($ComCampo) { $e.Visibility = 'Visible'; $e.Text = $Padrao; $d.Add_ContentRendered({ $e.Focus(); $e.SelectAll() }) }
    $script:respostaPergunta = $null
    $s.Add_Click({ $script:respostaPergunta = $(if ($ComCampo) { $e.Text } else { 'sim' }); $d.Close() })
    $d.Add_MouseLeftButtonDown({ try { $d.DragMove() } catch { } })
    [void]$d.ShowDialog()
    return $script:respostaPergunta
}

# ============================================================================
#  TRABALHADOR EM SEGUNDO PLANO
#  Um runspace com todas as funções do Toolbox carregadas. Cada botão manda
#  um comando para ele; a saída volta por uma fila e vai para o registro.
# ============================================================================
$fila = New-Object 'System.Collections.Concurrent.ConcurrentQueue[string]'
$rs = [runspacefactory]::CreateRunspace()
$rs.ApartmentState = 'STA'
$rs.Open()
$rs.SessionStateProxy.SetVariable('fila', $fila)
$init = [powershell]::Create(); $init.Runspace = $rs
[void]$init.AddScript("[Console]::OutputEncoding = [Text.Encoding]::UTF8; . '$($ArquivoToolbox.Replace("'", "''"))' -SoFuncoes")
[void]$init.Invoke(); $init.Dispose()

$script:Rodando = $null     # @{ PS; Handle; Nome; Inicio }
$script:BotoesAcao = New-Object System.Collections.ArrayList

$executor = @'
param($cmd, $entrada)
$Entrada = $entrada
$ErrorActionPreference = 'Continue'
try {
    & ([scriptblock]::Create($cmd)) *>&1 | ForEach-Object {
        $t = if ($_ -is [System.Management.Automation.ErrorRecord]) { "  [X]  " + $_.Exception.Message } else { "$_" }
        foreach ($l in ($t -split "`r?`n")) {
            # Some com as "barras" e o giro de progresso do winget.
            if ($l -match '^\s*[-\\|/]?\s*$' -or $l -match '[\u2580-\u259F]') { continue }
            $fila.Enqueue($l.TrimEnd())
        }
    }
} catch { $fila.Enqueue("  [X]  " + $_.Exception.Message) }
'@

function Set-BotoesAtivos([bool]$Ativo) {
    foreach ($b in $script:BotoesAcao) { try { $b.IsEnabled = $Ativo } catch { } }
}

function Invoke-Acao {
    <# Roda um comando do Toolbox no trabalhador, perguntando antes se precisar. #>
    param([string]$Nome, [string]$Cmd, [string]$Confirma = '', $Pergunta = $null)
    if ($script:Rodando) { Show-Toast 'Espere a tarefa atual terminar.'; return }
    $entrada = $null
    if ($Pergunta) {
        $entrada = Show-Pergunta -Titulo $Nome -Texto $Pergunta.Texto -ComCampo -Padrao $Pergunta.Padrao -Botao 'Aplicar'
        if ($null -eq $entrada -or "$entrada".Trim() -eq '') { return }
    }
    if ($Confirma) {
        if (-not (Show-Pergunta -Titulo $Nome -Texto $Confirma -Botao 'Sim, fazer' -Perigo)) { return }
    }
    Add-Log ''
    Add-Log ("▶ {0}   [{1:HH:mm:ss}]" -f $Nome, (Get-Date))
    $ps = [powershell]::Create(); $ps.Runspace = $rs
    [void]$ps.AddScript($executor).AddArgument($Cmd).AddArgument($entrada)
    $script:Rodando = @{ PS = $ps; Handle = $ps.BeginInvoke(); Nome = $Nome; Inicio = Get-Date }
    Set-Status 'Rodando' $C.blue
    $ui.Tarefa.Text = $Nome
    $ui.BParar.Visibility = 'Visible'
    Set-BotoesAtivos $false
}

$relogio = New-Object Windows.Threading.DispatcherTimer
$relogio.Interval = [TimeSpan]::FromMilliseconds(150)
$relogio.Add_Tick({
    $linha = $null
    $n = 0
    while ($n -lt 200 -and $fila.TryDequeue([ref]$linha)) { Add-Log $linha; $n++ }
    if ($script:Rodando) {
        $seg = [int]((Get-Date) - $script:Rodando.Inicio).TotalSeconds
        $ui.Tarefa.Text = "{0}  ·  {1}:{2:D2}" -f $script:Rodando.Nome, [int][math]::Floor($seg / 60), ($seg % 60)
        if ($script:Rodando.Handle.IsCompleted -and $fila.IsEmpty) {
            try { [void]$script:Rodando.PS.EndInvoke($script:Rodando.Handle) } catch { Add-Log "  [X]  $($_.Exception.Message)" }
            $script:Rodando.PS.Dispose()
            Add-Log ("■ Terminou em {0} s." -f $seg)
            $script:Rodando = $null
            Set-Status 'Pronto' $C.ok
            $ui.Tarefa.Text = ''
            $ui.BParar.Visibility = 'Collapsed'
            Set-BotoesAtivos $true
        }
    }
})
$relogio.Start()
$ui.BParar.Add_Click({
    if ($script:Rodando) { Add-Log '  [!]  Parando a tarefa...'; try { $script:Rodando.PS.BeginStop($null, $null) | Out-Null } catch { } }
})

# ============================================================================
#  PEÇAS DA PÁGINA
# ============================================================================
function New-Texto([string]$Texto, [double]$Tam = 14, [string]$Cor = $C.fg, [string]$Fonte = $FonteTexto, [string]$Peso = 'Normal') {
    $t = New-Object Windows.Controls.TextBlock
    $t.Text = $Texto; $t.FontSize = $Tam; $t.Foreground = Get-Cor $Cor
    $t.FontFamily = $Fonte; $t.FontWeight = $Peso; $t.TextWrapping = 'Wrap'
    return $t
}
function New-Rotulo([string]$Texto) {
    $t = New-Texto $Texto.ToUpper() 11 $C.muted $FonteTexto 'SemiBold'
    $t.Margin = '2,18,0,8'
    return $t
}
function New-Cartao {
    param([string]$Borda = $C.line, [double]$Espessura = 1, [switch]$Destaque)
    $b = New-Object Windows.Controls.Border
    $b.Background = Get-Cor $C.surface
    $b.BorderBrush = Get-Cor $Borda
    $b.BorderThickness = $Espessura
    $b.CornerRadius = 14
    $b.Padding = '18,16,18,10'
    $b.Margin = '0,0,0,12'
    if ($Destaque) {
        $g = New-Object Windows.Media.LinearGradientBrush
        $g.StartPoint = '0,0'; $g.EndPoint = '1,1'
        # vermelho-suave -> azul-suave já misturados com o fundo escuro
        $g.GradientStops.Add((New-Object Windows.Media.GradientStop ([Windows.Media.ColorConverter]::ConvertFromString('#2a0f19')), 0))
        $g.GradientStops.Add((New-Object Windows.Media.GradientStop ([Windows.Media.ColorConverter]::ConvertFromString('#0d1f33')), 1))
        $b.Background = $g
        $b.BorderBrush = Get-Cor $C.red
        $b.BorderThickness = 1.5
    }
    return $b
}
function New-Botao {
    param([string]$Texto, [string]$Estilo = 'Btn', [scriptblock]$Clique, [switch]$Acao)
    $b = New-Object Windows.Controls.Button
    $b.Content = $Texto
    $b.Style = $janela.Resources[$Estilo]
    if ($Clique) { $b.Add_Click($Clique) }
    if ($Acao) { [void]$script:BotoesAcao.Add($b); $b.IsEnabled = -not $script:Rodando }
    return $b
}
function Get-ExplicacaoCurta([string]$Funcao) {
    <# Explicação da função (o comentário de ajuda dela), numa linha só, para o cartão. #>
    if (-not $Funcao) { return '' }
    $txt = Get-Explicacao $Funcao
    return (($txt -split "`r?`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ }) -join ' ') -replace '\s+', ' '
}

# Selos dos cartões: deixam claro, de bater o olho, o que cada ajuste é.
$MapaSelos = @{
    jogo     = @('Bom para jogos', '#3aa8ff')
    reinicia = @('Reinicie depois', '#ffb020')
    cuidado  = @('Menos segurança', '#ff5a6a')
    seguro   = @('Só apaga lixo', '#2fd27a')
    internet = @('Precisa de internet', '#8d97ad')
    padrao   = @('Já vem assim no Bug OS', '#ff2e45')
}
function New-Selo([string[]]$Def) {
    $b = New-Object Windows.Controls.Border
    $b.CornerRadius = 999; $b.BorderThickness = 1; $b.Padding = '9,1,9,2'; $b.Margin = '0,2,6,2'
    $b.BorderBrush = Get-Cor $Def[1]; $b.Background = Get-Cor ('#22' + $Def[1].TrimStart('#'))
    $t = New-Texto ('● ' + $Def[0]) 11.5 $Def[1] $FonteTexto 'Bold'
    $b.Child = $t
    return $b
}

function Add-CartaoAcao {
    <#
      Um cartão com título, explicação e botões. Cada botão:
        @{ T = 'texto'; Cmd = 'comando do Toolbox'; E = 'Btn|BtnPrimario|BtnPerigo'
           Confirma = 'texto da pergunta'; Pergunta = @{ Texto; Padrao } }
    #>
    param($Painel, [string]$Titulo, [string]$Funcao, [object[]]$Botoes, [string]$Texto = '', [string[]]$Selos = @())
    $card = New-Cartao
    $sp = New-Object Windows.Controls.StackPanel
    $topo = New-Object Windows.Controls.WrapPanel
    $tt = New-Texto $Titulo 16 $C.fg $FonteTitulo 'SemiBold'; $tt.Margin = '0,0,10,0'; $tt.VerticalAlignment = 'Center'
    $topo.Children.Add($tt) | Out-Null
    foreach ($sl in $Selos) { if ($MapaSelos[$sl]) { $topo.Children.Add((New-Selo @($MapaSelos[$sl]))) | Out-Null } }
    $sp.Children.Add($topo) | Out-Null
    $exp = if ($Texto) { $Texto } else { Get-ExplicacaoCurta $Funcao }
    if ($exp) { $t = New-Texto $exp 13 $C.muted; $t.Margin = '0,4,0,12'; $t.LineHeight = 19; $sp.Children.Add($t) | Out-Null }
    $wp = New-Object Windows.Controls.WrapPanel
    foreach ($bt in $Botoes) {
        $estilo = if ($bt.E) { $bt.E } else { 'Btn' }
        $b = New-Botao $bt.T $estilo -Acao
        $b.Tag = @{ Nome = "$Titulo — $($bt.T)"; Cmd = $bt.Cmd; Confirma = "$($bt.Confirma)"; Pergunta = $bt.Pergunta }
        $b.Add_Click({ param($s) $g = $s.Tag; Invoke-Acao -Nome $g.Nome -Cmd $g.Cmd -Confirma $g.Confirma -Pergunta $g.Pergunta })
        $wp.Children.Add($b) | Out-Null
    }
    $sp.Children.Add($wp) | Out-Null
    $card.Child = $sp
    $Painel.Children.Add($card) | Out-Null
}

function Add-Cabecalho($Painel, [string]$Titulo, [string]$Sub) {
    $t = New-Texto $Titulo 28 $C.fg $FonteTitulo 'Bold'
    $Painel.Children.Add($t) | Out-Null
    if ($Sub) { $s = New-Texto $Sub 14 $C.muted; $s.Margin = '0,4,0,10'; $Painel.Children.Add($s) | Out-Null }
}

# ============================================================================
#  ROBIN BUG — CANAIS (obrigatório em todo app do Robin Bug)
# ============================================================================
$U = 'eusourobinbug'
$Redes = @(
    @('YouTube', 'YT', '#ff0033', "https://www.youtube.com/@$U"), @('Instagram', 'IG', '#d62976', "https://www.instagram.com/$U"),
    @('TikTok', 'TT', '#111111', "https://www.tiktok.com/@$U"), @('Facebook', 'FB', '#1877f2', 'https://www.facebook.com/profile.php?id=61597163637330'),
    @('Kwai', 'KW', '#ff7a00', "https://www.kwai.com/@$U"), @('X', 'X', '#000000', "https://x.com/$U")
)
$Foruns = @(
    @('Reddit', 'RD', '#ff4500', "https://www.reddit.com/user/$U"), @('GitHub', 'GH', '#24292f', "https://github.com/$U"),
    @('TabNews', 'TN', '#0e7a4a', "https://www.tabnews.com.br/$U")
)
if ($Marca) {
    $dc = $Marca.Comunidades | Where-Object { $_.Nome -eq 'Discord' -and $_.Link } | Select-Object -First 1
    if ($dc) { $Foruns += , @('Discord', 'DC', '#5865f2', $dc.Link) }
}

function Open-Link([string]$Url) {
    <# Abre o link no navegador padrão. Sem navegador padrão, abre no Robin Bug Browser; e sempre copia o link. #>
    [Windows.Clipboard]::SetText($Url)
    $padrao = Get-RegValor 'HKCU:\Software\Microsoft\Windows\Shell\Associations\UrlAssociations\https\UserChoice' 'ProgId'
    $nav = "$env:ProgramFiles\Robin Bug Browser\RobinBugBrowser.exe"
    try {
        if ($padrao) { Start-Process $Url; Show-Toast 'Abrindo... (link também copiado)' }
        elseif (Test-Path $nav) { Start-Process $nav -ArgumentList "`"$Url`""; Show-Toast 'Abrindo no Robin Bug Browser... (link copiado)' }
        else { Show-Toast 'Link copiado. Cole no navegador.' }
    } catch { Show-Toast 'Link copiado. Cole no navegador.' }
}

function Add-BlocoCanais($Painel) {
    $Painel.Children.Add((New-Rotulo 'Robin Bug — Canais')) | Out-Null
    # Banner
    $banner = New-Object Windows.Controls.Border
    $banner.CornerRadius = 16; $banner.BorderBrush = Get-Cor $C.line; $banner.BorderThickness = 1
    $banner.Background = Get-Cor '#05070c'; $banner.Height = 300; $banner.ClipToBounds = $true
    $g = New-Object Windows.Controls.Grid
    $img = Join-Path $Recs 'robin-bug.jpg'
    if (Test-Path $img) {
        $bi = New-Object Windows.Media.Imaging.BitmapImage
        $bi.BeginInit(); $bi.UriSource = New-Object Uri $img; $bi.CacheOption = 'OnLoad'; $bi.EndInit()
        $ib = New-Object Windows.Media.ImageBrush $bi
        $ib.Stretch = 'UniformToFill'; $ib.AlignmentX = 'Right'
        $fundo = New-Object Windows.Controls.Border
        $fundo.Background = $ib; $fundo.CornerRadius = 15
        $fundo.ToolTip = 'Robin Bug, personagem de capuz com rosto de LED sorrindo, segurando uma lupa diante do computador'
        $g.Children.Add($fundo) | Out-Null
    }
    $veu = New-Object Windows.Controls.Border
    $gr = New-Object Windows.Media.LinearGradientBrush
    $gr.StartPoint = '0,0'; $gr.EndPoint = '0,1'
    $gr.GradientStops.Add((New-Object Windows.Media.GradientStop ([Windows.Media.Colors]::Transparent), 0.45))
    $gr.GradientStops.Add((New-Object Windows.Media.GradientStop ([Windows.Media.ColorConverter]::ConvertFromString('#EB03050A')), 1))
    $veu.Background = $gr; $veu.CornerRadius = 15
    $g.Children.Add($veu) | Out-Null
    $cap = New-Object Windows.Controls.StackPanel
    $cap.VerticalAlignment = 'Bottom'; $cap.Margin = '16,0,16,14'
    $tb = New-Object Windows.Controls.TextBlock
    $tb.FontFamily = $FonteTitulo; $tb.FontSize = 21; $tb.FontWeight = 'Bold'; $tb.Foreground = Get-Cor '#f2f5fb'
    $tb.Inlines.Add((New-Object Windows.Documents.Run 'Robin '))
    $r2 = New-Object Windows.Documents.Run 'Bug'; $r2.Foreground = Get-Cor '#ff4558'; $tb.Inlines.Add($r2)
    $tb.Inlines.Add((New-Object Windows.Documents.Run ' — @eusourobinbug! 🎭🏹'))
    $cap.Children.Add($tb) | Out-Null
    $cap.Children.Add((New-Texto 'Criado por Robin Bug' 13 '#9fb6d6')) | Out-Null
    $g.Children.Add($cap) | Out-Null
    $banner.Child = $g
    $Painel.Children.Add($banner) | Out-Null

    foreach ($grupo in @(@('Redes', $Redes), @('Fóruns e comunidades', $Foruns))) {
        $Painel.Children.Add((New-Rotulo $grupo[0])) | Out-Null
        $ug = New-Object Windows.Controls.Primitives.UniformGrid
        $ug.Columns = 3
        foreach ($r in $grupo[1]) {
            $b = New-Object Windows.Controls.Button
            $b.Style = $janela.Resources['Btn']
            $b.Background = Get-Cor $C.surface
            $b.HorizontalContentAlignment = 'Left'
            $b.MinHeight = 44; $b.Margin = '0,0,6,6'; $b.Padding = '8,0'
            $b.ToolTip = "$($r[0]) @eusourobinbug"
            $sp = New-Object Windows.Controls.StackPanel; $sp.Orientation = 'Horizontal'
            $sel = New-Object Windows.Controls.Border
            $sel.Width = 22; $sel.Height = 22; $sel.CornerRadius = 7; $sel.Background = Get-Cor $r[2]; $sel.Margin = '0,0,8,0'
            $ab = New-Texto $r[1] 9.5 '#ffffff' $FonteMono 'Bold'; $ab.HorizontalAlignment = 'Center'; $ab.VerticalAlignment = 'Center'
            $sel.Child = $ab
            $sp.Children.Add($sel) | Out-Null
            $nm = New-Texto $r[0] 12.5 $C.fg $FonteTexto 'SemiBold'; $nm.VerticalAlignment = 'Center'
            $sp.Children.Add($nm) | Out-Null
            $b.Content = $sp
            $b.Tag = $r[3]
            $b.Add_Click({ param($s) Open-Link $s.Tag })
            $ug.Children.Add($b) | Out-Null
        }
        $Painel.Children.Add($ug) | Out-Null
    }
    $sig = New-Texto 'Robin Bug Toolbox · por Robin Bug — @eusourobinbug' 12 $C.muted
    $sig.HorizontalAlignment = 'Center'; $sig.Margin = '0,14,0,4'
    $Painel.Children.Add($sig) | Out-Null
    $bord = New-Texto '“Meu plano maligno? Você não pagar nada.”' 12 '#ff6b78'
    $bord.HorizontalAlignment = 'Center'; $bord.FontStyle = 'Italic'
    $Painel.Children.Add($bord) | Out-Null
}

# ============================================================================
#  PÁGINAS
# ============================================================================
$script:InfoPc = $null
function Get-InfoPc {
    if ($script:InfoPc) { return $script:InfoPc }
    $os = Get-CimInstance Win32_OperatingSystem
    $script:InfoPc = [ordered]@{
        'Windows' = $VersaoWin.Nome
        'Versão'  = "$($VersaoWin.Versao)  (build $($VersaoWin.Build))"
        'CPU'     = (Get-CimInstance Win32_Processor | Select-Object -First 1).Name.Trim()
        'GPU'     = ((Get-CimInstance Win32_VideoController | ForEach-Object { $_.Name }) -join ' / ')
        'RAM'     = "{0} GB" -f [math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB, 1)
        'Disco C:' = $(try { $d = Get-PSDrive C; "{0:N0} GB livres de {1:N0} GB" -f ($d.Free / 1GB), (($d.Used + $d.Free) / 1GB) } catch { '?' })
    }
    if ($Versao) { $script:InfoPc['Robin Bug OS'] = "$($Versao.Nivel) · $($Versao.Variante)" }
    return $script:InfoPc
}

function Show-Inicio($P) {
    Add-Cabecalho $P 'E aí, cúmplice!' 'Tudo o que o Robin Bug OS sabe fazer, em botões. Passe o olho e clique; o registro lá embaixo mostra cada passo.'

    $hero = New-Cartao -Destaque
    $hs = New-Object Windows.Controls.StackPanel
    $hs.Children.Add((New-Texto 'PERFIL JOGOS — UM CLIQUE' 11 $C.blue $FonteTexto 'Bold')) | Out-Null
    $hs.Children.Add((New-Texto 'Deixa o Windows no modo jogo de uma vez' 22 $C.fg $FonteTitulo 'Bold')) | Out-Null
    $t = New-Texto (Get-ExplicacaoCurta 'Invoke-PerfilJogos') 13 '#c9d3e6'; $t.Margin = '0,6,0,12'; $t.LineHeight = 19
    $hs.Children.Add($t) | Out-Null
    $b = New-Botao 'Aplicar o Perfil Jogos ▶' 'BtnPrimario' -Acao
    $b.FontFamily = $FonteTitulo; $b.FontSize = 15; $b.MinHeight = 46; $b.HorizontalAlignment = 'Left'
    $b.Add_Click({ Invoke-Acao -Nome 'Perfil Jogos' -Cmd 'Invoke-PerfilJogos' -Confirma 'Aplicar o perfil recomendado para jogos? Um ponto de restauração é criado antes. Depois, reinicie o PC.' })
    $hs.Children.Add($b) | Out-Null
    $hero.Child = $hs
    $P.Children.Add($hero) | Out-Null

    $P.Children.Add((New-Rotulo 'Este PC')) | Out-Null
    $info = New-Cartao
    $gi = New-Object Windows.Controls.Grid
    $gi.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition -Property @{ Width = 'Auto' }))
    $gi.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition))
    $linha = 0
    foreach ($k in (Get-InfoPc).Keys) {
        $gi.RowDefinitions.Add((New-Object Windows.Controls.RowDefinition))
        $a = New-Texto $k 13 $C.muted; $a.Margin = '0,0,18,8'
        $v = New-Texto ((Get-InfoPc)[$k]) 13 $C.fg $FonteMono 'Medium'; $v.Margin = '0,0,0,8'
        [Windows.Controls.Grid]::SetRow($a, $linha); [Windows.Controls.Grid]::SetRow($v, $linha); [Windows.Controls.Grid]::SetColumn($v, 1)
        $gi.Children.Add($a) | Out-Null; $gi.Children.Add($v) | Out-Null
        $linha++
    }
    $info.Child = $gi
    $P.Children.Add($info) | Out-Null

    $P.Children.Add((New-Rotulo 'Atalhos')) | Out-Null
    Add-CartaoAcao $P 'Apps do Bug' '' -Texto 'O Robin Bug Browser (Radar Gamer de jogos grátis, bloqueador de anúncios, salvar vídeos) e o BugTorrent já vêm instalados.' @(
        @{ T = 'Abrir o Robin Bug Browser'; Cmd = "Start-AppBug 'Navegador'"; E = 'BtnPrimario' }
        @{ T = 'Abrir o BugTorrent'; Cmd = "Start-AppBug 'Torrent'" }
    )
    Add-CartaoAcao $P 'Limpeza rápida' 'Clear-Temporarios' @(
        @{ T = 'Limpar temporários + shaders'; Cmd = 'Clear-Temporarios; Clear-CacheShader' }
    )
    Add-CartaoAcao $P 'Ponto de restauração' 'New-PontoRestauracao' @(
        @{ T = 'Criar agora'; Cmd = 'New-PontoRestauracao' }
    )
    Add-BlocoCanais $P
}

function Show-Programas($P) {
    Add-Cabecalho $P 'Apps para games' 'Instalados pelo winget, direto das fontes oficiais (Valve, Epic, Mozilla...), sem navegador. Os runtimes de jogos já vieram instalados no Robin Bug OS; marque de novo só se um jogo reclamar.'
    if (-not (Test-Winget)) {
        Add-CartaoAcao $P 'O winget não está instalado' 'Install-Winget' @(@{ T = 'Instalar o winget'; Cmd = 'Install-Winget'; E = 'BtnPrimario' })
        return
    }
    $caixas = New-Object System.Collections.ArrayList
    # Games primeiro; runtimes e navegadores por último.
    $ordemCat = 'Lojas de jogos', 'Organizar a biblioteca', 'FPS, temperatura e desempenho', 'Controles e jogar à distância',
                'Gravar, falar e compartilhar', 'Emuladores', 'Para os apps do Bug', 'Utilitários', 'Runtimes (jogos precisam)', 'Navegadores (se precisar)'
    $cats = @($ordemCat | Where-Object { $nomeCat = $_; $Catalogo | Where-Object { $_.Cat -eq $nomeCat } }) +
            @($Catalogo | ForEach-Object { $_.Cat } | Select-Object -Unique | Where-Object { $ordemCat -notcontains $_ })
    foreach ($cat in $cats) {
        $P.Children.Add((New-Rotulo $cat)) | Out-Null
        $wp = New-Object Windows.Controls.WrapPanel
        foreach ($item in ($Catalogo | Where-Object { $_.Cat -eq $cat })) {
            $cb = New-Object Windows.Controls.CheckBox
            $cb.Content = $item.Nome; $cb.Tag = $item; $cb.ToolTip = $item.Id
            $wp.Children.Add($cb) | Out-Null
            [void]$caixas.Add($cb)
        }
        $P.Children.Add($wp) | Out-Null
    }
    $script:CaixasProgramas = $caixas
    $barra = New-Object Windows.Controls.WrapPanel
    $barra.Margin = '0,14,0,0'
    $bi = New-Botao 'Instalar os marcados' 'BtnPrimario' -Acao -Clique {
        $sel = @($script:CaixasProgramas | Where-Object { $_.IsChecked } | ForEach-Object { $_.Tag })
        if (-not $sel) { Show-Toast 'Marque pelo menos um programa.'; return }
        $cmd = ($sel | ForEach-Object { "Install-Programa '{0}' '{1}'" -f $_.Id.Replace("'", "''"), $_.Nome.Replace("'", "''") }) -join '; '
        Invoke-Acao -Nome ("Instalar {0} programa(s)" -f $sel.Count) -Cmd $cmd
    }
    $br = New-Botao 'Marcar todos os runtimes' 'Btn' -Clique {
        foreach ($cb in $script:CaixasProgramas) { if ($cb.Tag.Cat -like 'Runtimes*') { $cb.IsChecked = $true } }
    }
    $bd = New-Botao 'Desmarcar tudo' 'Btn' -Clique { foreach ($cb in $script:CaixasProgramas) { $cb.IsChecked = $false } }
    $ba = New-Botao 'Atualizar TODOS os programas' 'Btn' -Acao -Clique {
        Invoke-Acao -Nome 'Atualizar todos os programas' -Cmd 'winget.exe upgrade --all --silent --accept-package-agreements --accept-source-agreements --disable-interactivity'
    }
    foreach ($x in $bi, $br, $bd, $ba) { $barra.Children.Add($x) | Out-Null }
    $P.Children.Add($barra) | Out-Null

    $P.Children.Add((New-Rotulo 'Buscar outro programa')) | Out-Null
    $card = New-Cartao
    $sp = New-Object Windows.Controls.StackPanel
    $sp.Children.Add((New-Texto 'Digite o nome para buscar no winget. Para instalar, copie o Id que aparecer no registro (ex.: Spotify.Spotify) e cole no segundo campo.' 13 $C.muted)) | Out-Null
    $g = New-Object Windows.Controls.Grid
    $g.Margin = '0,12,0,0'
    $g.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition))
    $g.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition -Property @{ Width = 'Auto' }))
    $g.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition))
    $g.ColumnDefinitions.Add((New-Object Windows.Controls.ColumnDefinition -Property @{ Width = 'Auto' }))
    $tBusca = New-Object Windows.Controls.TextBox; $tBusca.Style = $janela.Resources['Campo']; $tBusca.Margin = '0,0,8,8'
    $tId = New-Object Windows.Controls.TextBox; $tId.Style = $janela.Resources['Campo']; $tId.Margin = '8,0,8,8'; $tId.FontFamily = $FonteMono
    $script:CampoBusca = $tBusca; $script:CampoId = $tId
    $bB = New-Botao 'Buscar' 'Btn' -Acao -Clique {
        $termo = $script:CampoBusca.Text.Trim()
        if ($termo) { Invoke-Acao -Nome "Buscar '$termo'" -Cmd ("winget.exe search '{0}' --source winget --disable-interactivity" -f $termo.Replace("'", "''")) }
    }
    $bI = New-Botao 'Instalar este Id' 'BtnPrimario' -Acao -Clique {
        $idp = $script:CampoId.Text.Trim()
        if ($idp) { Invoke-Acao -Nome "Instalar $idp" -Cmd ("Install-Programa '{0}' '{0}'" -f $idp.Replace("'", "''")) }
    }
    [Windows.Controls.Grid]::SetColumn($bB, 1); [Windows.Controls.Grid]::SetColumn($tId, 2); [Windows.Controls.Grid]::SetColumn($bI, 3)
    foreach ($x in $tBusca, $bB, $tId, $bI) { $g.Children.Add($x) | Out-Null }
    $sp.Children.Add($g) | Out-Null
    $card.Child = $sp
    $P.Children.Add($card) | Out-Null
}

# Páginas feitas só de cartões de ação (mesmas funções do modo texto).
$PaginasAcoes = @{
    'Desempenho' = @{
        Sub = 'Energia, memória, GPU, mouse e prioridade. Quase tudo pede reiniciar ou fazer logoff para valer.'
        Itens = @(
            @{ T = 'Plano de energia'; S = @('jogo'); F = 'Set-PlanoEnergia'; B = @(@{ T = 'Desempenho Máximo'; Cmd = 'Set-PlanoEnergia $true'; E = 'BtnPrimario' }, @{ T = 'Equilibrado (padrão)'; Cmd = 'Set-PlanoEnergia $false' }) }
            @{ T = 'Hibernação'; S = @('padrao'); F = 'Set-Hibernacao'; B = @(@{ T = 'Desligar'; Cmd = 'Set-Hibernacao $false'; E = 'BtnPrimario' }, @{ T = 'Ligar'; Cmd = 'Set-Hibernacao $true' }) }
            @{ T = 'Memória virtual (paginação)'; S = @('reinicia'); F = 'Set-ArquivoPaginacao'; B = @(@{ T = 'Automático'; Cmd = "Set-ArquivoPaginacao '1'" }, @{ T = 'Fixo 8 GB'; Cmd = "Set-ArquivoPaginacao '2'" }, @{ T = 'Fixo 16 GB'; Cmd = "Set-ArquivoPaginacao '3'" }, @{ T = 'Fixo 32 GB'; Cmd = "Set-ArquivoPaginacao '4'" }) }
            @{ T = 'Agendamento de GPU (HAGS)'; S = @('jogo','reinicia'); F = 'Set-HAGS'; B = @(@{ T = 'Ligar'; Cmd = 'Set-HAGS $true'; E = 'BtnPrimario' }, @{ T = 'Desligar'; Cmd = 'Set-HAGS $false' }) }
            @{ T = 'Modo de Jogo e gravação (Game DVR)'; S = @('jogo'); F = 'Set-GameDVR'; B = @(@{ T = 'Modo de Jogo ON + gravação OFF'; Cmd = 'Set-GameDVR $true'; E = 'BtnPrimario' }, @{ T = 'Reativar gravação'; Cmd = 'Set-GameDVR $false' }) }
            @{ T = 'Otimizações de tela cheia'; S = @('jogo'); F = 'Set-OtimizacaoTelaCheia'; B = @(@{ T = 'Desligar'; Cmd = 'Set-OtimizacaoTelaCheia $true' }, @{ T = 'Padrão'; Cmd = 'Set-OtimizacaoTelaCheia $false' }) }
            @{ T = 'Mouse sem aceleração'; S = @('jogo'); F = 'Set-MouseSemAceleracao'; B = @(@{ T = 'Sem aceleração'; Cmd = 'Set-MouseSemAceleracao $true'; E = 'BtnPrimario' }, @{ T = 'Com aceleração (padrão)'; Cmd = 'Set-MouseSemAceleracao $false' }) }
            @{ T = 'Prioridade de CPU/GPU para jogos'; S = @('jogo'); F = 'Set-PrioridadeJogos'; B = @(@{ T = 'Aplicar'; Cmd = 'Set-PrioridadeJogos $true'; E = 'BtnPrimario' }, @{ T = 'Padrão do Windows'; Cmd = 'Set-PrioridadeJogos $false' }) }
            @{ T = 'Efeitos visuais'; S = @('jogo'); F = 'Set-EfeitosVisuais'; B = @(@{ T = 'Modo desempenho'; Cmd = 'Set-EfeitosVisuais $true' }, @{ T = 'Padrão'; Cmd = 'Set-EfeitosVisuais $false' }) }
            @{ T = 'Apps em segundo plano'; S = @('jogo'); F = 'Set-AppsSegundoPlano'; B = @(@{ T = 'Desligar'; Cmd = 'Set-AppsSegundoPlano $true'; E = 'BtnPrimario' }, @{ T = 'Liberar'; Cmd = 'Set-AppsSegundoPlano $false' }) }
            @{ T = 'Indexação da Pesquisa do Windows'; S = @('jogo'); F = 'Set-PesquisaWindows'; B = @(@{ T = 'Desligar'; Cmd = 'Set-PesquisaWindows $false'; E = 'BtnPrimario' }, @{ T = 'Ligar'; Cmd = 'Set-PesquisaWindows $true' }) }
            @{ T = 'SysMain (Superfetch)'; F = 'Set-SysMain'; B = @(@{ T = 'Desligar (SSD)'; Cmd = 'Set-SysMain $false' }, @{ T = 'Ligar (HD)'; Cmd = 'Set-SysMain $true' }) }
            @{ T = 'Isolamento de núcleo (VBS)'; S = @('cuidado','reinicia'); F = 'Set-VBS'; B = @(@{ T = 'Desligar'; Cmd = 'Set-VBS $false'; E = 'BtnPerigo'; Confirma = 'Desligar o isolamento de núcleo reduz a segurança do PC, e alguns anti-cheats exigem ele ligado. Continuar?' }, @{ T = 'Ligar'; Cmd = 'Set-VBS $true' }) }
            @{ T = 'Programas que abrem com o Windows'; F = 'Open-Inicializacao'; B = @(@{ T = 'Abrir a lista'; Cmd = 'Open-Inicializacao' }) }
        )
    }
    'Rede' = @{
        Titulo = 'Rede e internet'
        Sub = 'DNS rápido, teste de ping e o conserto de internet que parou do nada.'
        Itens = @(
            @{ T = 'DNS rápido'; F = 'Set-DnsRapido'; B = @(@{ T = 'Cloudflare 1.1.1.1'; Cmd = "Set-DnsRapido 'Cloudflare'"; E = 'BtnPrimario' }, @{ T = 'Google 8.8.8.8'; Cmd = "Set-DnsRapido 'Google'" }, @{ T = 'Automático'; Cmd = "Set-DnsRapido 'Auto'" }) }
            @{ T = 'Testar ping'; F = 'Test-Ping'; B = @(@{ T = 'Testar agora'; Cmd = 'Test-Ping'; E = 'BtnPrimario' }) }
            @{ T = 'Cache de DNS'; F = 'Clear-CacheDns'; B = @(@{ T = 'Limpar'; Cmd = 'Clear-CacheDns' }) }
            @{ T = 'Redefinir a rede'; F = 'Reset-Rede'; B = @(@{ T = 'Redefinir'; Cmd = 'Reset-Rede'; E = 'BtnPerigo'; Confirma = 'Redefinir Winsock e TCP/IP? A internet cai até você reiniciar o PC.' }) }
        )
    }
    'Aparencia' = @{
        Titulo = 'Aparência e Explorer'
        Sub = 'O visual do Bug, o menu Iniciar clássico e ajustes práticos do Explorador de Arquivos.'
        Itens = @(
            @{ T = 'Tema do Bug (fundo, mouse, ícones)'; F = 'Set-PapelDeParedeBug'; B = @(@{ T = 'Aplicar o tema do Bug'; Cmd = 'Set-PapelDeParedeBug'; E = 'BtnPrimario' }, @{ T = 'Desfazer'; Cmd = 'Undo-TemaBug' }) }
            @{ T = 'Ícone do Bug em todas as pastas'; F = 'Set-IconesPastasBug'; B = @(@{ T = 'Ligar'; Cmd = 'Set-IconesPastasBug $true' }, @{ T = 'Desligar'; Cmd = 'Set-IconesPastasBug $false' }) }
            @{ T = 'Menu Iniciar clássico (Windows 7)'; F = 'Set-MenuIniciarClassico'; B = @(@{ T = 'Ligar'; Cmd = 'Set-MenuIniciarClassico $true'; E = 'BtnPrimario' }, @{ T = 'Voltar ao do Windows 11'; Cmd = 'Set-MenuIniciarClassico $false' }) }
            @{ T = 'Menu do botão direito'; F = 'Set-MenuContextoClassico'; B = @(@{ T = 'Clássico (completo)'; Cmd = 'Set-MenuContextoClassico $true' }, @{ T = 'Windows 11'; Cmd = 'Set-MenuContextoClassico $false' }) }
            @{ T = 'Modo escuro'; F = 'Set-TemaEscuro'; B = @(@{ T = 'Escuro'; Cmd = 'Set-TemaEscuro $true' }, @{ T = 'Claro'; Cmd = 'Set-TemaEscuro $false' }) }
            @{ T = 'Barra de tarefas'; F = 'Set-BarraEsquerda'; B = @(@{ T = 'À esquerda'; Cmd = 'Set-BarraEsquerda $true' }, @{ T = 'No centro'; Cmd = 'Set-BarraEsquerda $false' }) }
            @{ T = 'Explorer prático'; F = 'Set-ExplorerUtil'; B = @(@{ T = 'Aplicar'; Cmd = 'Set-ExplorerUtil $true' }, @{ T = 'Padrão'; Cmd = 'Set-ExplorerUtil $false' }) }
        )
    }
    'Privacidade' = @{
        Sub = 'Menos dados para a Microsoft, sem propaganda e sem IA espiando a tela.'
        Itens = @(
            @{ T = 'Telemetria'; F = 'Set-Telemetria'; B = @(@{ T = 'Mínima'; Cmd = 'Set-Telemetria $true'; E = 'BtnPrimario' }, @{ T = 'Padrão'; Cmd = 'Set-Telemetria $false' }) }
            @{ T = 'Copilot e Recall'; F = 'Set-CopilotRecall'; B = @(@{ T = 'Desligar'; Cmd = 'Set-CopilotRecall $true'; E = 'BtnPrimario' }, @{ T = 'Liberar'; Cmd = 'Set-CopilotRecall $false' }) }
            @{ T = 'Sugestões e anúncios'; F = 'Set-Sugestoes'; B = @(@{ T = 'Desligar'; Cmd = 'Set-Sugestoes $true'; E = 'BtnPrimario' }, @{ T = 'Ligar'; Cmd = 'Set-Sugestoes $false' }) }
            @{ T = 'Bing na pesquisa do Iniciar'; F = 'Set-BingPesquisa'; B = @(@{ T = 'Desligar'; Cmd = 'Set-BingPesquisa $true'; E = 'BtnPrimario' }, @{ T = 'Ligar'; Cmd = 'Set-BingPesquisa $false' }) }
        )
    }
    'Limpeza' = @{
        Sub = 'Deixa o Windows leve e assim fica: a limpeza automática roda sozinha todo domingo. Nada disso apaga seus arquivos, jogos ou saves.'
        Itens = @(
            @{ T = 'Limpeza automática toda semana'; S = @('seguro', 'padrao'); F = 'Set-LimpezaAutomatica'; B = @(@{ T = 'Ligar'; Cmd = 'Set-LimpezaAutomatica $true'; E = 'BtnPrimario' }, @{ T = 'Desligar'; Cmd = 'Set-LimpezaAutomatica $false' }) }
            @{ T = 'Limpar agora'; S = @('seguro'); F = 'Start-Limpeza'; B = @(@{ T = 'Limpeza rápida'; Cmd = 'Start-Limpeza $false'; E = 'BtnPrimario' }, @{ T = 'Limpeza profunda'; Cmd = 'Start-Limpeza $true'; Confirma = 'A limpeza profunda também esvazia a Lixeira, apaga o cache de shaders (o 1º carregamento de cada jogo fica mais lento) e a pasta Windows.old. Continuar?' }) }
            @{ T = 'Arquivos temporários'; S = @('seguro'); F = 'Clear-Temporarios'; B = @(@{ T = 'Limpar'; Cmd = 'Clear-Temporarios' }) }
            @{ T = 'Cache do Windows Update'; S = @('seguro'); F = 'Clear-CacheUpdate'; B = @(@{ T = 'Limpar'; Cmd = 'Clear-CacheUpdate' }) }
            @{ T = 'Cache de shaders'; S = @('jogo'); F = 'Clear-CacheShader'; B = @(@{ T = 'Limpar'; Cmd = 'Clear-CacheShader' }) }
            @{ T = 'Lixeira'; F = 'Clear-Lixeira'; B = @(@{ T = 'Esvaziar'; Cmd = 'Clear-Lixeira'; E = 'BtnPerigo'; Confirma = 'Esvaziar a Lixeira? Os arquivos não podem ser recuperados depois.' }) }
            @{ T = 'Limpeza de componentes (DISM)'; F = 'Clear-Componentes'; B = @(@{ T = 'Rodar'; Cmd = 'Clear-Componentes' }) }
        )
    }
    'Update' = @{
        Titulo = 'Windows Update'
        Sub = 'Na ISO Extremo o Update vem desligado de propósito: não religue.'
        Itens = @(
            @{ T = 'Pausar atualizações'; F = 'Suspend-WindowsUpdate'; B = @(@{ T = 'Pausar por N dias'; Cmd = 'Suspend-WindowsUpdate $Entrada'; Pergunta = @{ Texto = 'Pausar por quantos dias? (ex.: 30, 365)'; Padrao = '30' } }, @{ T = 'Despausar'; Cmd = 'Resume-WindowsUpdate' }) }
            @{ T = 'Serviços do Windows Update'; F = 'Set-ServicoUpdate'; B = @(@{ T = 'Desligar'; Cmd = 'Set-ServicoUpdate $false'; E = 'BtnPerigo'; Confirma = 'Desligar o Windows Update? Sem ele você não recebe correções de segurança.' }, @{ T = 'Religar'; Cmd = 'Set-ServicoUpdate $true' }) }
            @{ T = 'Drivers pelo Update'; F = 'Set-DriversPeloUpdate'; B = @(@{ T = 'Não trocar meus drivers'; Cmd = 'Set-DriversPeloUpdate $false'; E = 'BtnPrimario' }, @{ T = 'Permitir'; Cmd = 'Set-DriversPeloUpdate $true' }) }
        )
    }
    'Seguranca' = @{
        Titulo = 'Segurança'
        Sub = 'Firewall, UAC e Defender. O Robin Bug OS vem com firewall desligado e UAC em "nunca notificar"; aqui você muda se quiser. Na ISO SemDefender as opções do Defender avisam que ele não existe.'
        Itens = @(
            @{ T = 'Firewall do Windows'; S = @('padrao', 'cuidado'); F = 'Set-Firewall'; B = @(@{ T = 'Desligar'; Cmd = 'Set-Firewall $false'; E = 'BtnPerigo'; Confirma = 'Desligar o firewall deixa qualquer programa receber conexões da rede. Em Wi-Fi público, ligue de novo. Continuar?' }, @{ T = 'Ligar'; Cmd = 'Set-Firewall $true' }) }
            @{ T = 'Controle de Conta de Usuário (UAC)'; S = @('padrao', 'cuidado'); F = 'Set-UAC'; B = @(@{ T = 'Nunca notificar'; Cmd = 'Set-UAC $true'; E = 'BtnPerigo'; Confirma = 'Com o UAC em "nunca notificar", programas viram administrador sem perguntar. Continuar?' }, @{ T = 'Padrão do Windows'; Cmd = 'Set-UAC $false' }) }
            @{ T = 'Status do Defender'; F = 'Show-StatusDefender'; B = @(@{ T = 'Ver status'; Cmd = 'Show-StatusDefender'; E = 'BtnPrimario' }) }
            @{ T = 'Atualizar definições de vírus'; F = 'Update-DefinicoesDefender'; B = @(@{ T = 'Atualizar'; Cmd = 'Update-DefinicoesDefender' }) }
            @{ T = 'Verificação rápida'; F = 'Start-VerificacaoRapida'; B = @(@{ T = 'Verificar'; Cmd = 'Start-VerificacaoRapida' }) }
            @{ T = 'Proteção em tempo real'; F = 'Set-TempoRealDefender'; B = @(@{ T = 'Ligar'; Cmd = 'Set-TempoRealDefender $true' }, @{ T = 'Desligar'; Cmd = 'Set-TempoRealDefender $false'; E = 'BtnPerigo'; Confirma = 'Desligar a proteção em tempo real deixa o PC sem antivírus ativo. Continuar?' }) }
            @{ T = 'Excluir pasta de jogos da verificação'; F = 'Add-ExclusaoDefender'; B = @(@{ T = 'Escolher a pasta'; Cmd = 'Add-ExclusaoDefender $Entrada'; Pergunta = @{ Texto = 'Caminho da pasta de jogos (ex.: C:\Jogos ou D:\SteamLibrary):'; Padrao = 'C:\Jogos' } }) }
            @{ T = 'SmartScreen'; F = 'Set-SmartScreen'; B = @(@{ T = 'Ligar'; Cmd = 'Set-SmartScreen $true'; E = 'BtnPrimario' }, @{ T = 'Desligar'; Cmd = 'Set-SmartScreen $false'; E = 'BtnPerigo'; Confirma = 'Sem o SmartScreen o Windows não avisa antes de abrir programas desconhecidos. Continuar?' }) }
        )
    }
    'Xbox' = @{
        Titulo = 'Store e Xbox'
        Sub = 'Para quem joga pelo Game Pass. Instale nesta ordem: Store, Gaming Services, Xbox.'
        Itens = @(
            @{ T = 'Microsoft Store'; F = 'Install-Store'; B = @(@{ T = 'Reinstalar a Store'; Cmd = 'Install-Store'; E = 'BtnPrimario' }) }
            @{ T = 'Gaming Services'; X = 'Obrigatório para o Game Pass: instala e gerencia os jogos do Xbox no PC.'; B = @(@{ T = 'Instalar'; Cmd = "Install-AppLoja '9MWPM2CQNLHN' 'Gaming Services'" }) }
            @{ T = 'App Xbox (Game Pass)'; X = 'O app do Xbox para PC. Precisa da Store e do Gaming Services.'; B = @(@{ T = 'Instalar'; Cmd = "Install-AppLoja '9MV0B5HZVK9Z' 'Xbox'" }) }
            @{ T = 'Xbox Identity Provider'; X = 'Login com a conta Xbox dentro dos jogos (Forza, Halo, Minecraft...).'; B = @(@{ T = 'Instalar'; Cmd = "Install-AppLoja '9WZDNCRD1HKW' 'Xbox Identity Provider'" }) }
            @{ T = 'Xbox Game Bar (Win+G)'; X = 'Barra de jogo com FPS, captura e gravação. Vem removida por padrão.'; B = @(@{ T = 'Instalar'; Cmd = "Install-AppLoja '9NZKPSTSNW4P' 'Xbox Game Bar'" }) }
        )
    }
    'Sistema' = @{
        Sub = 'Informações, restauração e consertos.'
        Itens = @(
            @{ T = 'Informações do sistema e dos ajustes'; F = 'Show-InfoSistema'; B = @(@{ T = 'Mostrar no registro'; Cmd = 'Show-InfoSistema'; E = 'BtnPrimario' }) }
            @{ T = 'Ponto de restauração'; F = 'New-PontoRestauracao'; B = @(@{ T = 'Criar agora'; Cmd = 'New-PontoRestauracao' }) }
            @{ T = 'Consertar arquivos do Windows'; F = 'Repair-ArquivosWindows'; B = @(@{ T = 'Rodar o SFC'; Cmd = 'Repair-ArquivosWindows' }) }
            @{ T = 'Relatório da bateria'; F = 'Show-Bateria'; B = @(@{ T = 'Gerar'; Cmd = 'Show-Bateria' }) }
            @{ T = 'Gerenciador de Dispositivos'; X = 'Confira os drivers: ponto de exclamação amarelo = driver faltando.'; B = @(@{ T = 'Abrir'; Cmd = 'Start-Process devmgmt.msc' }) }
            @{ T = 'Reiniciar o PC'; X = 'Reinicia na hora. Salve o que estiver aberto antes.'; B = @(@{ T = 'Reiniciar agora'; Cmd = 'Restart-Computer -Force'; E = 'BtnPerigo'; Confirma = 'Reiniciar o PC agora?' }) }
        )
    }
}

function Show-Restaurar($P) {
    Add-Cabecalho $P 'Restaurar o que foi removido' 'O Robin Bug OS tirou estes itens para ficar leve. Sentiu falta de algum? Ele volta direto da Microsoft. Precisa de internet.'
    Add-CartaoAcao $P 'Microsoft Store' 'Install-Store' -Selos @('internet') @(@{ T = 'Reinstalar a Store'; Cmd = 'Install-Store'; E = 'BtnPrimario' })
    $botoes = foreach ($a in $AppsRemovidos) { @{ T = $a.Nome; Cmd = "Install-AppRemovido '$($a.Nome.Replace("'", "''"))'" } }
    Add-CartaoAcao $P 'Apps do Windows' 'Install-AppRemovido' -Selos @('internet') $botoes
    Add-CartaoAcao $P '.NET Framework 3.5 (jogos antigos)' 'Enable-Net35' -Selos @('internet', 'jogo') @(@{ T = 'Ligar o .NET 3.5'; Cmd = 'Enable-Net35' })
    Add-CartaoAcao $P 'Xbox, Game Pass e Game Bar' '' -Texto 'Ficam na seção Store e Xbox, na ordem certa de instalar.' @()
    Add-CartaoAcao $P 'Firewall e UAC' '' -Texto 'Para religar o firewall ou voltar o UAC a perguntar, use a seção Segurança.' @()
    Add-CartaoAcao $P 'Windows Update' '' -Texto 'Religar fica na seção Windows Update. Na ISO Extremo ele não funciona (a cópia de componentes foi reduzida); na Lite funciona normal.' @()
    Add-CartaoAcao $P 'Windows Defender' '' -Texto 'Na ISO SemDefender os arquivos do Defender foram apagados e ele não volta por aqui. Quer antivírus? Use a ISO ComDefender ou instale outro antivírus.' @()
}

function Show-PaginaAcoes($P, [string]$Chave, [string]$TituloPadrao) {
    $pg = $PaginasAcoes[$Chave]
    $titulo = if ($pg.Titulo) { $pg.Titulo } else { $TituloPadrao }
    Add-Cabecalho $P $titulo $pg.Sub
    foreach ($it in $pg.Itens) {
        $txt = if ($it.X) { $it.X } else { '' }
        $selos = if ($it.S) { [string[]]$it.S } else { @() }
        Add-CartaoAcao $P $it.T "$($it.F)" $it.B -Texto $txt -Selos $selos
    }
}

# Menu lateral: Nome | ícone (Segoe Fluent) | o que desenha
$Secoes = @(
    @{ Nome = 'Início';          Ico = [char]0xE80F; Abre = { param($p) Show-Inicio $p } }
    @{ Nome = 'Desempenho';      Ico = [char]0xEC4A; Abre = { param($p) Show-PaginaAcoes $p 'Desempenho' 'Desempenho para jogos' } }
    @{ Nome = 'Apps para games'; Ico = [char]0xE7FC; Abre = { param($p) Show-Programas $p } }
    @{ Nome = 'Rede';            Ico = [char]0xE968; Abre = { param($p) Show-PaginaAcoes $p 'Rede' 'Rede' } }
    @{ Nome = 'Aparência';       Ico = [char]0xE771; Abre = { param($p) Show-PaginaAcoes $p 'Aparencia' 'Aparência' } }
    @{ Nome = 'Privacidade';     Ico = [char]0xE72E; Abre = { param($p) Show-PaginaAcoes $p 'Privacidade' 'Privacidade' } }
    @{ Nome = 'Limpeza';         Ico = [char]0xE74D; Abre = { param($p) Show-PaginaAcoes $p 'Limpeza' 'Limpeza' } }
    @{ Nome = 'Windows Update';  Ico = [char]0xE895; Abre = { param($p) Show-PaginaAcoes $p 'Update' 'Windows Update' } }
    @{ Nome = 'Segurança';       Ico = [char]0xEA18; Abre = { param($p) Show-PaginaAcoes $p 'Seguranca' 'Segurança' } }
    @{ Nome = 'Store e Xbox';    Ico = [char]0xE990; Abre = { param($p) Show-PaginaAcoes $p 'Xbox' 'Store e Xbox' } }
    @{ Nome = 'Sistema';         Ico = [char]0xE770; Abre = { param($p) Show-PaginaAcoes $p 'Sistema' 'Sistema' } }
    @{ Nome = 'Restaurar';       Ico = [char]0xE777; Abre = { param($p) Show-Restaurar $p } }
    @{ Nome = 'Canais do Bug';   Ico = [char]0xE716; Abre = { param($p) Add-Cabecalho $p 'Canais do Robin Bug' 'Tem uma ideia? Um problema chato? Chega mais, cúmplice. Pode virar o próximo projeto.'; Add-BlocoCanais $p } }
)

function Open-Secao($Secao) {
    $script:BotoesAcao.Clear()
    $ui.Pagina.Children.Clear()
    try { & $Secao.Abre $ui.Pagina }
    catch { $ui.Pagina.Children.Add((New-Texto "Erro ao abrir esta seção: $($_.Exception.Message)" 14 $C.bad)) | Out-Null }
    $ui.Rolagem.ScrollToTop()
}

foreach ($s in $Secoes) {
    $rb = New-Object Windows.Controls.RadioButton
    $rb.Style = $janela.Resources['Nav']
    $rb.GroupName = 'menu'
    $sp = New-Object Windows.Controls.StackPanel; $sp.Orientation = 'Horizontal'
    $ic = New-Object Windows.Controls.TextBlock
    $ic.Text = $s.Ico; $ic.FontFamily = $FonteIcone; $ic.FontSize = 16; $ic.Width = 26; $ic.VerticalAlignment = 'Center'
    $nm = New-Object Windows.Controls.TextBlock; $nm.Text = $s.Nome; $nm.VerticalAlignment = 'Center'
    $sp.Children.Add($ic) | Out-Null; $sp.Children.Add($nm) | Out-Null
    $rb.Content = $sp
    $rb.Tag = $s
    $rb.Add_Checked({ param($o) Open-Secao $o.Tag })
    $ui.Menu.Children.Add($rb) | Out-Null
}

# ============================================================================
#  ABRIR
# ============================================================================
$janela.Add_Closing({
    param($o, $e)
    if ($script:Rodando) {
        if (-not (Show-Pergunta -Titulo 'Ainda tem tarefa rodando' -Texto "“$($script:Rodando.Nome)” não terminou. Fechar mesmo assim? A tarefa é interrompida." -Botao 'Fechar' -Perigo)) { $e.Cancel = $true; return }
        try { $script:Rodando.PS.Stop() } catch { }
    }
    $relogio.Stop()
    try { $rs.Close() } catch { }
})
$janela.Add_ContentRendered({
    Add-Log ("Robin Bug Toolbox aberto em {0:dd/MM/yyyy HH:mm}. {1}" -f (Get-Date), $Assinatura)
    Add-Log "Registro salvo em $LogArquivo"
})
$ui.Menu.Children[0].IsChecked = $true
[void]$janela.ShowDialog()
