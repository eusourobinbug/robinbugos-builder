<#
===============================================================================
  ROBIN BUG OS - CENTRAL DO BUG (o aplicativo)
  BUG — O Fora da Lei do Código | Robin Bug — @eusourobinbug! 🎭🏹
===============================================================================
  Uma janela com botões para fazer tudo sem digitar comandos:
   - Escolher a ISO oficial do Windows 11 ou baixá-la sozinho dos servidores
     da Microsoft (última versão ou versão de desenvolvedor);
   - Gerar a ISO (escolhendo variante, nível e opções);
   - Cancelar com segurança (desmonta a imagem e solta os registros);
   - Limpar montagens travadas;
   - Gerar o tema (ícones e cursores) e recriar o instalador do Bug;
   - Abrir a pasta das ISOs, o último log e o guia.

  Como abrir: dois cliques em "Robin Bug Central.exe" (na pasta RobinBugOS).
  Ele pede permissão de administrador, porque editar imagens do Windows exige.

  Por baixo, ele roda os mesmos scripts de sempre (Builder\RobinBug-Builder.ps1
  e os da pasta Ferramentas), escondidos, e mostra o que eles escrevem na
  caixa de "Registro" da janela.
===============================================================================
#>

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms

# Como a Central roda sem janela preta, qualquer erro inesperado vira um aviso na tela.
trap {
    [System.Windows.MessageBox]::Show("A Central do Bug encontrou um erro:`n`n$($_.Exception.Message)`n`nLinha $($_.InvocationInfo.ScriptLineNumber)", 'Robin Bug OS', 'OK', 'Error') | Out-Null
    exit 1
}

$Raiz        = Split-Path $PSScriptRoot -Parent
$Builder     = Join-Path $Raiz 'Builder\RobinBug-Builder.ps1'
$GerarTema   = Join-Path $Raiz 'Ferramentas\gerar-tema.ps1'
$MontarInst  = Join-Path $Raiz 'Ferramentas\montar-instalador.ps1'
$BaixarWin   = Join-Path $Raiz 'Ferramentas\baixar-windows.ps1'
$Recursos    = Join-Path $Raiz 'Builder\recursos'
# Pasta de trabalho: o D: se for um disco fixo; senão o disco fixo com mais
# espaço livre que não seja o do Windows; em último caso, o próprio C:.
function Get-PastaTrabalhoBug([string]$Sub = '') {
    $fixos = @(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' -ErrorAction SilentlyContinue)
    $d = $fixos | Where-Object { $_.DeviceID -eq 'D:' } | Select-Object -First 1
    if (-not $d) { $d = $fixos | Where-Object { $_.DeviceID -ne $env:SystemDrive } | Sort-Object FreeSpace -Descending | Select-Object -First 1 }
    $letra = if ($d) { $d.DeviceID } else { $env:SystemDrive }
    $p = Join-Path "$letra\" 'RobinBug_Trabalho'
    if ($Sub) { $p = Join-Path $p $Sub }
    return $p
}
$ConfigArq   = Join-Path $PSScriptRoot 'central.json'
# A unidade escolhida na lista "Unidade de trabalho" vale mais que a automática.
$PastaTrab   = Get-PastaTrabalhoBug
try {
    $uSalva = (Get-Content $ConfigArq -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json).Unidade
    if ($uSalva -and (Test-Path "$uSalva\")) { $PastaTrab = Join-Path "$uSalva\" 'RobinBug_Trabalho' }
} catch { }
$Assinatura  = 'Robin Bug — @eusourobinbug! 🎭🏹'

# --- Precisa ser administrador ----------------------------------------------
$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $admin) {
    try {
        Start-Process powershell.exe -Verb RunAs -WindowStyle Hidden -ArgumentList @('-NoProfile', '-STA', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', "`"$PSCommandPath`"")
    } catch {
        [System.Windows.MessageBox]::Show('A Central do Bug precisa de permissão de administrador para editar imagens do Windows.', 'Robin Bug OS') | Out-Null
    }
    exit
}

# --- Impede o PC de dormir enquanto um build roda ----------------------------
Add-Type -Namespace RobinBug -Name Energia -MemberDefinition @'
[DllImport("kernel32.dll")] public static extern uint SetThreadExecutionState(uint flags);
'@
function Set-AcordadoBug([bool]$Ligar) {
    # ES_CONTINUOUS (0x80000000) + ES_SYSTEM_REQUIRED (0x1)
    if ($Ligar) { [void][RobinBug.Energia]::SetThreadExecutionState([uint32]2147483649) }
    else        { [void][RobinBug.Energia]::SetThreadExecutionState([uint32]2147483648) }
}

# ============================================================================
#  JANELA (XAML)
# ============================================================================
[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Robin Bug OS — Central do Bug" Width="1120" Height="760" MinWidth="980" MinHeight="640"
        WindowStartupLocation="CenterScreen" Background="#0B0F1A" FontFamily="Segoe UI" Foreground="#E8ECF4">
  <Window.Resources>
    <SolidColorBrush x:Key="Vermelho" Color="#FF3B47"/>
    <SolidColorBrush x:Key="Azul" Color="#3BB8FF"/>
    <SolidColorBrush x:Key="Cartao" Color="#141B2B"/>
    <SolidColorBrush x:Key="Borda" Color="#24304A"/>
    <SolidColorBrush x:Key="Apagado" Color="#8A96AD"/>

    <Style x:Key="Botao" TargetType="Button">
      <Setter Property="Foreground" Value="#E8ECF4"/>
      <Setter Property="Background" Value="#1B2336"/>
      <Setter Property="BorderBrush" Value="#3BB8FF"/>
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="Padding" Value="14,8"/>
      <Setter Property="Margin" Value="0,0,0,8"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="HorizontalContentAlignment" Value="Left"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="b" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                    BorderThickness="1" CornerRadius="6" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="{TemplateBinding HorizontalContentAlignment}" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="b" Property="Background" Value="#22304D"/>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False">
                <Setter TargetName="b" Property="Opacity" Value="0.4"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="BotaoGrande" TargetType="Button" BasedOn="{StaticResource Botao}">
      <Setter Property="Background" Value="#C42430"/>
      <Setter Property="BorderBrush" Value="#FF3B47"/>
      <Setter Property="FontSize" Value="17"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="HorizontalContentAlignment" Value="Center"/>
      <Setter Property="Padding" Value="14,12"/>
    </Style>

    <Style TargetType="RadioButton">
      <Setter Property="Foreground" Value="#E8ECF4"/>
      <Setter Property="Margin" Value="0,0,18,6"/>
      <Setter Property="FontSize" Value="13"/>
    </Style>
    <Style TargetType="CheckBox">
      <Setter Property="Foreground" Value="#E8ECF4"/>
      <Setter Property="Margin" Value="0,0,0,7"/>
      <Setter Property="FontSize" Value="13"/>
    </Style>
    <Style x:Key="Titulo" TargetType="TextBlock">
      <Setter Property="FontSize" Value="15"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Foreground" Value="#3BB8FF"/>
      <Setter Property="Margin" Value="0,0,0,10"/>
    </Style>
    <Style x:Key="Dica" TargetType="TextBlock">
      <Setter Property="FontSize" Value="11.5"/>
      <Setter Property="Foreground" Value="#8A96AD"/>
      <Setter Property="TextWrapping" Value="Wrap"/>
      <Setter Property="Margin" Value="20,-4,0,8"/>
    </Style>
  </Window.Resources>

  <Grid Margin="18">
    <Grid.RowDefinitions>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="*"/>
      <RowDefinition Height="Auto"/>
    </Grid.RowDefinitions>

    <!-- CABEÇALHO -->
    <Border Grid.Row="0" CornerRadius="10" Padding="16,12" Margin="0,0,0,14" BorderBrush="{StaticResource Borda}" BorderThickness="1">
      <Border.Background>
        <LinearGradientBrush StartPoint="0,0" EndPoint="1,0">
          <GradientStop Color="#1B0F18" Offset="0"/>
          <GradientStop Color="#101A2E" Offset="1"/>
        </LinearGradientBrush>
      </Border.Background>
      <DockPanel>
        <Border DockPanel.Dock="Left" Width="64" Height="64" CornerRadius="32" BorderBrush="#FF3B47" BorderThickness="2" Margin="0,0,14,0" ClipToBounds="True">
          <Ellipse x:Name="Foto" Width="60" Height="60"/>
        </Border>
        <StackPanel DockPanel.Dock="Right" VerticalAlignment="Center" HorizontalAlignment="Right">
          <TextBlock Text="Meu plano maligno? Você não pagar nada." Foreground="#8A96AD" FontStyle="Italic" HorizontalAlignment="Right"/>
          <TextBlock x:Name="Assinatura" Foreground="#3BB8FF" HorizontalAlignment="Right" Margin="0,4,0,0"/>
        </StackPanel>
        <StackPanel VerticalAlignment="Center">
          <TextBlock FontSize="26" FontWeight="Bold">
            <Run Text="ROBIN "/><Run Text="BUG" Foreground="#FF3B47"/><Run Text=" OS"/>
            <Run Text="  ·  Central do Bug" FontSize="16" FontWeight="Normal" Foreground="#8A96AD"/>
          </TextBlock>
          <TextBlock Text="BUG — O Fora da Lei do Código" Foreground="#3BB8FF" Margin="0,2,0,0"/>
        </StackPanel>
      </DockPanel>
    </Border>

    <!-- AVISOS (espaço em disco etc.) -->
    <Border x:Name="CaixaAviso" Grid.Row="1" Background="#3A1A10" BorderBrush="#FF9E3B" BorderThickness="1" CornerRadius="8" Padding="12,8" Margin="0,0,0,12" Visibility="Collapsed">
      <TextBlock x:Name="TextoAviso" Foreground="#FFD2A8" TextWrapping="Wrap"/>
    </Border>

    <!-- CORPO -->
    <Grid Grid.Row="2">
      <Grid.ColumnDefinitions>
        <ColumnDefinition Width="350"/>
        <ColumnDefinition Width="14"/>
        <ColumnDefinition Width="*"/>
      </Grid.ColumnDefinitions>

      <!-- COLUNA ESQUERDA: gerar ISO + ferramentas -->
      <ScrollViewer Grid.Column="0" VerticalScrollBarVisibility="Auto">
        <StackPanel>
          <Border Background="{StaticResource Cartao}" BorderBrush="{StaticResource Borda}" BorderThickness="1" CornerRadius="10" Padding="16" Margin="0,0,0,14">
            <StackPanel>
              <TextBlock Text="💿  ISO do Windows 11" Style="{StaticResource Titulo}"/>
              <TextBlock x:Name="IsoNome" Text="Nenhuma ISO escolhida" FontSize="13.5" FontWeight="SemiBold" TextWrapping="Wrap"/>
              <TextBlock x:Name="IsoInfo" FontSize="11.5" Foreground="#8A96AD" TextWrapping="Wrap" Margin="0,3,0,10"/>
              <TextBlock Text="Baixar qual versão?" Foreground="#8A96AD" Margin="0,0,0,4"/>
              <WrapPanel Margin="0,0,0,2">
                <RadioButton x:Name="CanalUltima" GroupName="canal" Content="Última versão" IsChecked="True"/>
                <RadioButton x:Name="CanalDev" GroupName="canal" Content="Desenvolvedor (Insider)"/>
              </WrapPanel>
              <TextBlock x:Name="CanalDica" Style="{StaticResource Dica}" Margin="0,0,0,10" Text="A versão pública mais nova do Windows 11, direto dos servidores da Microsoft. Baixa e monta a ISO sozinho."/>
              <Grid>
                <Grid.ColumnDefinitions><ColumnDefinition/><ColumnDefinition Width="8"/><ColumnDefinition/></Grid.ColumnDefinitions>
                <Button x:Name="BtnEscolherIso" Style="{StaticResource Botao}" Content="📂  Escolher ISO..." HorizontalContentAlignment="Center" Margin="0"/>
                <Button x:Name="BtnBaixarIso" Grid.Column="2" Style="{StaticResource Botao}" Content="⬇  Baixar da Microsoft" HorizontalContentAlignment="Center" Margin="0" BorderBrush="#FF3B47"/>
              </Grid>
              <TextBlock Style="{StaticResource Dica}" Margin="0,8,0,0" Text="Escolher: use uma ISO que você já tem, em qualquer pasta. Baixar: a Central baixa, confere e já passa a usar a ISO."/>
            </StackPanel>
          </Border>

          <Border Background="{StaticResource Cartao}" BorderBrush="{StaticResource Borda}" BorderThickness="1" CornerRadius="10" Padding="16" Margin="0,0,0,14">
            <StackPanel>
              <TextBlock Text="💾  Unidade de trabalho" Style="{StaticResource Titulo}"/>
              <ComboBox x:Name="CbUnidade" FontSize="13" Padding="8,5"/>
              <TextBlock x:Name="UnidadeDica" Style="{StaticResource Dica}" Margin="0,6,0,0"
                         Text="Onde a Central monta tudo (pasta RobinBug_Trabalho). Gerar a ISO precisa de uns 40 GB livres; baixar o Windows, uns 11 GB. Aparecem todas as unidades: C, D, E, F, G, H... e HDs externos."/>
            </StackPanel>
          </Border>

          <Border Background="{StaticResource Cartao}" BorderBrush="{StaticResource Borda}" BorderThickness="1" CornerRadius="10" Padding="16" Margin="0,0,0,14">
            <StackPanel>
              <TextBlock Text="🏹  Gerar a ISO do Robin Bug OS" Style="{StaticResource Titulo}"/>

              <TextBlock Text="Variante" Foreground="#8A96AD" Margin="0,0,0,4"/>
              <WrapPanel>
                <RadioButton x:Name="VarAmbas" GroupName="var" Content="As duas (avançado)"/>
                <RadioButton x:Name="VarCom" GroupName="var" Content="Com Defender (recomendado)" IsChecked="True"/>
                <RadioButton x:Name="VarSem" GroupName="var" Content="Sem Defender (avançado)"/>
              </WrapPanel>
              <TextBlock Style="{StaticResource Dica}" Margin="0,0,0,10" Text="Padrão seguro: Com Defender (antivírus ligado). Sem Defender é modo avançado: PC sem antivírus, só para teste em máquina virtual."/>

              <TextBlock Text="Nível" Foreground="#8A96AD" Margin="0,0,0,4"/>
              <WrapPanel>
                <RadioButton x:Name="NivExtremo" GroupName="niv" Content="Extremo (avançado)"/>
                <RadioButton x:Name="NivLite" GroupName="niv" Content="Lite (recomendado)" IsChecked="True"/>
              </WrapPanel>
              <TextBlock Style="{StaticResource Dica}" Margin="0,0,0,10" Text="Padrão seguro: Lite (recebe atualizações de segurança). Extremo é modo avançado: menor, mas sem Windows Update."/>

              <CheckBox x:Name="OptInstalador" Content="Instalador próprio do Bug (avançado, opcional)"/>
              <TextBlock Style="{StaticResource Dica}" Text="As telas do Bug no boot do pendrive (em vez do instalador da Microsoft)."/>
              <CheckBox x:Name="OptNet35" Content=".NET Framework 3.5 (só no Lite)" IsChecked="True"/>
              <TextBlock Style="{StaticResource Dica}" Text="Jogos antigos precisam. No Extremo ele é pulado sozinho."/>
              <CheckBox x:Name="OptEsd" Content="Compactar ao máximo (ESD)" IsChecked="True"/>
              <TextBlock Style="{StaticResource Dica}" Text="ISO bem menor; demora mais para gerar."/>
              <CheckBox x:Name="OptSimular" Content="Só simular (não altera nada)"/>
              <TextBlock Style="{StaticResource Dica}" Text="Mostra o que seria feito. Bom para testar."/>

              <Button x:Name="BtnGerar" Style="{StaticResource BotaoGrande}" Content="▶  GERAR ISO" Margin="0,8,0,8"/>
              <Button x:Name="BtnCancelar" Style="{StaticResource Botao}" Content="■  Cancelar com segurança" HorizontalContentAlignment="Center" BorderBrush="#FF3B47" IsEnabled="False"/>
            </StackPanel>
          </Border>

          <Border Background="{StaticResource Cartao}" BorderBrush="{StaticResource Borda}" BorderThickness="1" CornerRadius="10" Padding="16">
            <StackPanel>
              <TextBlock Text="🛠  Ferramentas" Style="{StaticResource Titulo}"/>
              <Button x:Name="BtnLimpar" Style="{StaticResource Botao}" Content="🧹  Limpar montagens travadas"/>
              <Button x:Name="BtnTema" Style="{StaticResource Botao}" Content="🎨  Gerar tema (ícones e cursores)"/>
              <Button x:Name="BtnInstalador" Style="{StaticResource Botao}" Content="💿  Recriar instalador do Bug (WinPE)"/>
              <Button x:Name="BtnPastaIso" Style="{StaticResource Botao}" Content="📂  Abrir pasta das ISOs"/>
              <Button x:Name="BtnLog" Style="{StaticResource Botao}" Content="📄  Abrir último log"/>
              <Button x:Name="BtnGuia" Style="{StaticResource Botao}" Content="📘  Abrir o guia" Margin="0"/>
            </StackPanel>
          </Border>
        </StackPanel>
      </ScrollViewer>

      <!-- COLUNA DIREITA: situação + progresso + registro -->
      <Grid Grid.Column="2">
        <Grid.RowDefinitions>
          <RowDefinition Height="Auto"/>
          <RowDefinition Height="Auto"/>
          <RowDefinition Height="*"/>
        </Grid.RowDefinitions>

        <Border Grid.Row="0" Background="{StaticResource Cartao}" BorderBrush="{StaticResource Borda}" BorderThickness="1" CornerRadius="10" Padding="16,12" Margin="0,0,0,14">
          <StackPanel>
            <DockPanel Margin="0,0,0,6">
              <Button x:Name="BtnAtualizar" DockPanel.Dock="Right" Style="{StaticResource Botao}" Content="↻ Atualizar" Padding="10,3" Margin="0" FontSize="12"/>
              <TextBlock Text="📋  Situação" Style="{StaticResource Titulo}" Margin="0"/>
            </DockPanel>
            <ItemsControl x:Name="ListaSituacao"/>
          </StackPanel>
        </Border>

        <Border Grid.Row="1" Background="{StaticResource Cartao}" BorderBrush="{StaticResource Borda}" BorderThickness="1" CornerRadius="10" Padding="16,12" Margin="0,0,0,14">
          <StackPanel>
            <DockPanel>
              <TextBlock x:Name="Tempo" DockPanel.Dock="Right" Foreground="#8A96AD" FontFamily="Consolas" FontSize="14"/>
              <TextBlock x:Name="Etapa" Text="Pronto para trabalhar, cúmplice." FontSize="15" FontWeight="SemiBold" TextTrimming="CharacterEllipsis"/>
            </DockPanel>
            <TextBlock x:Name="SubEtapa" Foreground="#8A96AD" Margin="0,3,0,8" TextTrimming="CharacterEllipsis"/>
            <ProgressBar x:Name="Barra" Height="8" Foreground="#FF3B47" Background="#1B2336" BorderThickness="0"/>
          </StackPanel>
        </Border>

        <Border Grid.Row="2" Background="#070A12" BorderBrush="{StaticResource Borda}" BorderThickness="1" CornerRadius="10" Padding="4">
          <DockPanel>
            <DockPanel DockPanel.Dock="Top" Margin="10,6,6,4">
              <Button x:Name="BtnCopiar" DockPanel.Dock="Right" Style="{StaticResource Botao}" Content="Copiar registro" Padding="10,3" Margin="0" FontSize="12"/>
              <TextBlock Text="Registro (o que está acontecendo)" Foreground="#8A96AD" VerticalAlignment="Center"/>
            </DockPanel>
            <TextBox x:Name="Registro" Background="Transparent" Foreground="#C9D3E6" BorderThickness="0" FontFamily="Consolas" FontSize="12.5"
                     IsReadOnly="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto" Padding="8,2"/>
          </DockPanel>
        </Border>
      </Grid>
    </Grid>

    <!-- RODAPÉ -->
    <TextBlock Grid.Row="3" Margin="0,12,0,0" Foreground="#5D6880" FontSize="11.5" TextWrapping="Wrap"
               Text="Uso pessoal / estudo. Não redistribua as ISOs. Ative o Windows com a SUA licença. Teste sempre numa máquina virtual antes de instalar no PC de verdade."/>
  </Grid>
</Window>
'@

$janela = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml))
$ui = @{}
$xaml.SelectNodes('//*[@*[local-name()="Name"]]') | ForEach-Object {
    $n = $_.Attributes | Where-Object { $_.LocalName -eq 'Name' } | Select-Object -First 1
    $ui[$n.Value] = $janela.FindName($n.Value)
}
$ui.Assinatura.Text = $Assinatura

# Foto do Bug no cabeçalho e ícone da janela.
$foto = Join-Path $Raiz 'Instalador\img\perfil.png'
if (Test-Path $foto) {
    $bmp = New-Object Windows.Media.Imaging.BitmapImage
    $bmp.BeginInit(); $bmp.UriSource = [Uri]$foto; $bmp.CacheOption = 'OnLoad'; $bmp.EndInit()
    $pincel = New-Object Windows.Media.ImageBrush $bmp
    $pincel.Stretch = 'UniformToFill'
    $ui.Foto.Fill = $pincel
}
$icone = Join-Path $Recursos 'robinbug.ico'
if (Test-Path $icone) { try { $janela.Icon = [Windows.Media.Imaging.BitmapFrame]::Create([Uri]$icone) } catch { } }

# ============================================================================
#  FUNÇÕES
# ============================================================================

function Add-Registro([string]$Texto) {
    $ui.Registro.AppendText($Texto + [Environment]::NewLine)
    $ui.Registro.ScrollToEnd()
}

$PastaIsos   = Split-Path $Raiz -Parent

function Get-ConfigCentral {
    $cfg = try { Get-Content $ConfigArq -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json } catch { $null }
    [pscustomobject]@{ Iso = [string]$cfg.Iso; Unidade = [string]$cfg.Unidade }
}

function Save-ConfigCentral {
    # Guarda as escolhas (ISO e unidade) para a próxima vez que a Central abrir.
    param([string]$Iso, [string]$Unidade)
    $cfg = Get-ConfigCentral
    if ($PSBoundParameters.ContainsKey('Iso')) { $cfg.Iso = $Iso }
    if ($PSBoundParameters.ContainsKey('Unidade')) { $cfg.Unidade = $Unidade }
    [IO.File]::WriteAllText($ConfigArq, ($cfg | ConvertTo-Json), (New-Object Text.UTF8Encoding $false))
}

function Set-IsoEscolhida([string]$Caminho) {
    Save-ConfigCentral -Iso $Caminho
    Update-Situacao
}

function Get-Unidades {
    # Todas as unidades com letra: discos internos (3) e pendrives/HDs externos (2).
    # Fora: CD/DVD e unidades de rede.
    Get-CimInstance Win32_LogicalDisk -ErrorAction SilentlyContinue |
        Where-Object { ($_.DriveType -eq 3 -or $_.DriveType -eq 2) -and $_.Size -gt 0 } |
        Sort-Object DeviceID
}

$script:PreenchendoUnidades = $false
function Update-ListaUnidades {
    $script:PreenchendoUnidades = $true
    try {
        $ui.CbUnidade.Items.Clear()
        $auto = Get-PastaTrabalhoBug
        $itemAuto = New-Object Windows.Controls.ComboBoxItem
        $itemAuto.Content = "Automático (agora: $(Split-Path $auto -Qualifier))"
        $itemAuto.Tag = ''
        [void]$ui.CbUnidade.Items.Add($itemAuto)
        $cfg = Get-ConfigCentral
        $sel = $itemAuto
        foreach ($u in Get-Unidades) {
            $livre = [math]::Round($u.FreeSpace / 1GB, 1)
            $tipo = if ($u.DriveType -eq 2) { 'pendrive/externo' } elseif ($u.DeviceID -eq $env:SystemDrive) { 'disco do Windows' } else { 'disco' }
            $nome = if ($u.VolumeName) { " $($u.VolumeName)" } else { '' }
            $aviso = if ($livre -lt 11) { '  ✗ pouco espaço' } elseif ($livre -lt 40) { '  ! dá para baixar, não para gerar' } else { '' }
            $it = New-Object Windows.Controls.ComboBoxItem
            $it.Content = "$($u.DeviceID)$nome — $livre GB livres ($tipo)$aviso"
            $it.Tag = $u.DeviceID
            if ($livre -lt 11) { $it.Foreground = '#FF6B75' } elseif ($livre -lt 40) { $it.Foreground = '#FFB86B' }
            [void]$ui.CbUnidade.Items.Add($it)
            if ($cfg.Unidade -eq $u.DeviceID) { $sel = $it }
        }
        $ui.CbUnidade.SelectedItem = $sel
    } finally { $script:PreenchendoUnidades = $false }
}

function Find-IsoOriginal {
    # 1º a ISO que você escolheu; senão, a mesma regra do Builder: o .iso na
    # pasta acima de RobinBugOS que não foi gerado por nós.
    $cfg = Get-ConfigCentral
    if ($cfg.Iso -and (Test-Path -LiteralPath $cfg.Iso)) { return Get-Item -LiteralPath $cfg.Iso }
    Get-ChildItem $PastaIsos -Filter '*.iso' -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -notlike 'RobinBugOS_*' -and $_.Name -notlike 'RobinHood_*' } |
        Sort-Object LastWriteTime -Descending | Select-Object -First 1
}

function Get-VersaoDoNome([string]$Nome) {
    # Pista da versão pelo nome do arquivo (Win11_26H2_..., ..._26300_...).
    if ($Nome -match '(\d{2}H\d)') { return $Matches[1].ToUpper() }
    $mapa = [ordered]@{ 26300 = '26H2'; 26200 = '25H2'; 26100 = '24H2'; 22631 = '23H2'; 22621 = '22H2'; 22000 = '21H2' }
    foreach ($b in $mapa.Keys) { if ($Nome -match "(^|[^\d])$b([^\d]|$)") { return $mapa[$b] } }
    return ''
}

function Update-IsoCartao {
    $iso = Find-IsoOriginal
    if ($iso) {
        $v = Get-VersaoDoNome $iso.Name
        $ui.IsoNome.Text = '✓  ' + $iso.Name
        $ui.IsoNome.Foreground = '#4ADE80'
        $ui.IsoInfo.Text = ("{0}{1:N2} GB · {2}" -f $(if ($v) { "Windows 11 $v · " } else { '' }), ($iso.Length / 1GB), $iso.DirectoryName)
    } else {
        $ui.IsoNome.Text = '✗  Nenhuma ISO do Windows 11 ainda'
        $ui.IsoNome.Foreground = '#FF3B47'
        $ui.IsoInfo.Text = 'Escolha a sua ISO ou baixe a oficial direto da Microsoft.'
    }
}

function Start-BaixarWindows {
    <#
      Baixa o Windows 11 com Ferramentas\baixar-windows.ps1, escondido, com o
      progresso na barra da Central. Última versão: tudo sozinho. Desenvolvedor:
      a Microsoft exige entrar com a conta na página do Insider; a Central abre
      a página e pega a ISO sozinha quando o navegador terminar de baixar.
    #>
    $canal = if ($ui.CanalDev.IsChecked) { 'Desenvolvedor' } else { 'Ultima' }
    if ($canal -eq 'Ultima') {
        $msg = "Baixar a última versão do Windows 11 (Pro, Português do Brasil) dos servidores da Microsoft?`n`n" +
               "• Baixa uns 4,5 GB e monta a ISO sozinho (precisa de uns 11 GB livres em $(Split-Path $PastaTrab -Qualifier) e 6 GB em $(Split-Path $PastaIsos -Qualifier)).`n" +
               "• Para saber qual é a versão mais nova, a Central abre por alguns segundos a Ferramenta de Criação de Mídia oficial da Microsoft (minimizada) e aceita os termos de licença da Microsoft por você.`n`n" +
               'Se a internet cair, clique de novo: continua de onde parou.'
    } else {
        $msg = "Versão de desenvolvedor (Windows Insider)`n`n" +
               "A Microsoft só entrega essas ISOs para quem entra com a conta Microsoft (inscrita no Windows Insider). Não tem como pular essa parte.`n`n" +
               "A Central vai abrir a página do Insider no navegador. Entre, escolha a build Dev ou Canary, o idioma e clique em 64-bit Download. A Central fica de olho na pasta Downloads e usa a ISO sozinha quando terminar.`n`nAbrir agora?"
    }
    if ([System.Windows.MessageBox]::Show($msg, 'Robin Bug OS', 'YesNo', 'Question') -ne 'Yes') { return }
    $cmd = "& '$($BaixarWin.Replace("'", "''"))' -Canal $canal -Pasta '$($PastaIsos.Replace("'", "''"))' -PastaTrabalho '$PastaTrab'"
    $nome = if ($canal -eq 'Ultima') { 'Baixando o Windows 11 (última versão)' } else { 'Esperando a ISO do Insider' }
    Start-TarefaBug -Nome $nome -Comando $cmd
}

function Get-LivreGB([string]$Letra) {
    try { [math]::Round((Get-PSDrive $Letra -ErrorAction Stop).Free / 1GB, 1) } catch { -1 }
}

function Update-Situacao {
    $itens = New-Object System.Collections.ArrayList
    function Add-Item([bool]$Ok, [string]$Texto, [bool]$Alerta = $false) {
        $tb = New-Object Windows.Controls.TextBlock
        $tb.Margin = '0,2,0,2'; $tb.TextWrapping = 'Wrap'; $tb.FontSize = 13
        $r1 = New-Object Windows.Documents.Run (@('✗  ', '✓  ')[[int]$Ok])
        if ($Alerta) { $r1.Text = '!  '; $r1.Foreground = '#FF9E3B' }
        elseif ($Ok) { $r1.Foreground = '#4ADE80' } else { $r1.Foreground = '#FF3B47' }
        $r1.FontWeight = 'Bold'
        $tb.Inlines.Add($r1); $tb.Inlines.Add((New-Object Windows.Documents.Run $Texto))
        [void]$itens.Add($tb)
    }
    $avisos = @()

    $iso = Find-IsoOriginal
    Update-IsoCartao
    if ($iso) { $v = Get-VersaoDoNome $iso.Name; Add-Item $true ("ISO oficial: {0}{1}" -f $iso.Name, $(if ($v) { " (Windows 11 $v)" } else { '' })) }
    else { Add-Item $false 'Nenhuma ISO oficial do Windows 11 escolhida.'; $avisos += 'Escolha a ISO do Windows 11 ou clique em "Baixar da Microsoft" (cartão ISO do Windows 11, à esquerda).' }

    $winpe = "${env:ProgramFiles(x86)}\Windows Kits\10\Assessment and Deployment Kit\Windows Preinstallation Environment\amd64\en-us\winpe.wim"
    $inst  = Join-Path $Recursos 'instalador-robinbug.wim'
    if (Test-Path $inst) { Add-Item $true 'Instalador do Bug pronto (instalador-robinbug.wim)' }
    elseif (Test-Path $winpe) { Add-Item $false 'Instalador do Bug ainda não foi criado. Use "Recriar instalador do Bug".' $true }
    else { Add-Item $false 'Instalador do Bug não existe e o Windows ADK/WinPE não está instalado (a ISO usa o instalador da Microsoft).' $true }

    if ((Test-Path (Join-Path $Recursos 'tema\icones\pasta.ico')) -and (Test-Path (Join-Path $Recursos 'tema\cursores\seta.cur'))) { Add-Item $true 'Tema dark do Bug gerado (ícones e cursores)' }
    else { Add-Item $false 'Tema dark não gerado. Use "Gerar tema".' }

    # Runtimes de jogos e apps do Bug que a ISO já traz instalados.
    $rtJson = Join-Path $Recursos 'runtimes\runtimes.json'
    if (Test-Path $rtJson) { Add-Item $true ("Runtimes de jogos prontos ({0} instaladores)" -f @(Get-Content $rtJson -Raw | ConvertFrom-Json).Count) }
    else { Add-Item $false 'Runtimes de jogos ainda não baixados (o Builder baixa sozinho no próximo build; precisa de internet).' $true }
    $apJson = Join-Path $Recursos 'apps\apps.json'
    if (Test-Path $apJson) { Add-Item $true ("Apps do Bug: {0}" -f ((@(Get-Content $apJson -Raw | ConvertFrom-Json) | ForEach-Object { $_.Nome }) -join ', ')) }
    else { Add-Item $false 'Apps do Bug (navegador e BugTorrent) não preparados: rode Ferramentas\preparar-apps.ps1.' $true }

    $sis = $env:SystemDrive
    $letraTrab = Split-Path $PastaTrab -Qualifier
    $c = Get-LivreGB $sis.TrimEnd(':'); $d = Get-LivreGB $letraTrab.TrimEnd(':')
    if ($d -lt 0) {
        Add-Item $false "A unidade de trabalho $letraTrab não existe mais (pendrive tirado?). Escolha outra em ""Unidade de trabalho""."
        $avisos += "A unidade de trabalho $letraTrab sumiu. Escolha outra na lista ""Unidade de trabalho""."
    } else {
        $okD = $d -ge 40
        Add-Item $okD ("Espaço livre na pasta de trabalho ({0}): {1} GB {2}" -f $PastaTrab, $d, @('(precisa de 40 GB para gerar)', '')[[int]$okD])
    }
    if ($c -ge 0 -and $letraTrab -ne $sis) {
        $okC = $c -ge 5
        Add-Item $okC ("Espaço livre no disco do Windows ({0}): {1} GB" -f $sis, $c) (-not $okC)
        if (-not $okC) { $avisos += "O disco do Windows ($sis) está com só $c GB livres. O build usa $letraTrab, mas o seu Windows pode ficar lento ou travar. Libere espaço no $sis (Limpeza de Disco)." }
    }

    $montadas = @(dism.exe /English /Get-MountedImageInfo 2>$null | Select-String 'Mount Dir')
    if ($montadas.Count -gt 0 -and -not $script:Rodando) { Add-Item $false "Há $($montadas.Count) imagem(ns) montada(s) de um build que parou no meio. Use ""Limpar montagens travadas""." $true }

    $ultimas = Get-ChildItem (Split-Path $Raiz -Parent) -Filter 'RobinBugOS_*.iso' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending
    foreach ($u in $ultimas | Select-Object -First 3) {
        Add-Item $true ("ISO gerada: {0} ({1:N2} GB, {2:dd/MM HH:mm})" -f $u.Name, ($u.Length / 1GB), $u.LastWriteTime)
    }

    $ui.ListaSituacao.ItemsSource = $itens
    if ($avisos) { $ui.TextoAviso.Text = '⚠  ' + ($avisos -join "`n⚠  "); $ui.CaixaAviso.Visibility = 'Visible' }
    else { $ui.CaixaAviso.Visibility = 'Collapsed' }
}

# --- Rodar um script escondido e ler o que ele escreve -------------------------
$script:Proc = $null
$script:Rodando = $false
$script:Saida = $null
$script:Posicao = 0
$script:Resto = ''
$script:Inicio = $null
$script:Tarefa = ''
$script:Isos = @()
$script:TeveErro = $false
$script:Cancelado = $false
$script:UltimoTitulo = $false

function Set-Ocupado([bool]$Ocupado) {
    $script:Rodando = $Ocupado
    foreach ($b in 'BtnGerar', 'BtnLimpar', 'BtnTema', 'BtnInstalador', 'BtnEscolherIso', 'BtnBaixarIso', 'CbUnidade') { $ui[$b].IsEnabled = -not $Ocupado }
    $ui.BtnCancelar.IsEnabled = $Ocupado
    $ui.Barra.IsIndeterminate = $Ocupado
    if (-not $Ocupado) { $ui.Barra.Value = 0 }
    Set-AcordadoBug $Ocupado
}

function Start-TarefaBug {
    <#
      Roda um comando do PowerShell escondido. A saída vai para um arquivo
      de texto, que um relógio (a cada meio segundo) lê e mostra no Registro.
      -Comando: texto do PowerShell a executar. -Sta: para scripts com WPF.
    #>
    param([string]$Nome, [string]$Comando, [switch]$Sta)
    if ($script:Rodando) { return }
    New-Item -ItemType Directory -Force $PastaTrab | Out-Null
    $script:Saida = Join-Path $PastaTrab ("central_{0:yyyyMMdd_HHmmss}.txt" -f (Get-Date))
    $script:Posicao = 0; $script:Resto = ''; $script:Isos = @(); $script:TeveErro = $false; $script:Cancelado = $false; $script:IsoBaixada = $null
    $script:Tarefa = $Nome
    $script:Inicio = Get-Date

    # Um "embrulho" temporário: deixa a saída em UTF-8 (acentos certos) e
    # devolve 0 (deu certo) ou 1 (deu erro) para a Central saber o resultado.
    $completo = @"
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding `$false
`$ProgressPreference = 'SilentlyContinue'
`$c = 0
try { $Comando; if (-not `$?) { `$c = 1 } } catch { Write-Host "ERRO: `$(`$_.Exception.Message)"; `$c = 1 }
exit `$c
"@
    $embrulho = [IO.Path]::ChangeExtension($script:Saida, '.ps1')
    [IO.File]::WriteAllText($embrulho, $completo, (New-Object Text.UTF8Encoding $true))
    $opcaoSta = if ($Sta) { '-STA ' } else { '' }
    $psi = New-Object Diagnostics.ProcessStartInfo 'cmd.exe'
    $psi.Arguments = "/d /c powershell.exe -NoProfile $opcaoSta-ExecutionPolicy Bypass -File `"$embrulho`" > `"$($script:Saida)`" 2>&1"
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.WorkingDirectory = $Raiz
    Add-Registro ''
    Add-Registro ("=== {0} — começou às {1:HH:mm:ss} ===" -f $Nome, $script:Inicio)
    $ui.Etapa.Text = $Nome
    $ui.SubEtapa.Text = 'Começando...'
    Set-Ocupado $true
    $script:Proc = [Diagnostics.Process]::Start($psi)
    $relogio.Start()
}

function Read-SaidaNova {
    if (-not $script:Saida -or -not (Test-Path $script:Saida)) { return }
    try {
        $fs = [IO.File]::Open($script:Saida, 'Open', 'Read', 'ReadWrite')
        try {
            if ($fs.Length -le $script:Posicao) { return }
            [void]$fs.Seek($script:Posicao, 'Begin')
            $buf = New-Object byte[] ($fs.Length - $script:Posicao)
            $lidos = $fs.Read($buf, 0, $buf.Length)
            $script:Posicao += $lidos
        } finally { $fs.Close() }
    } catch { return }
    $texto = $script:Resto + [Text.Encoding]::UTF8.GetString($buf, 0, $lidos)
    $linhas = $texto -split "`r?`n"
    $script:Resto = $linhas[-1]
    $anteriorEraTitulo = $false
    foreach ($l in $linhas[0..($linhas.Count - 2)]) {
        $limpa = $l.TrimEnd()
        # Progresso de download: mexe na barra, sem encher o Registro.
        if ($limpa -match '^PROGRESSO: ([\d.]+)\|(.*)$') {
            $ui.Barra.IsIndeterminate = $false
            $ui.Barra.Value = [double]::Parse($Matches[1], [Globalization.CultureInfo]::InvariantCulture)
            $ui.SubEtapa.Text = $Matches[2]
            continue
        }
        if ($limpa -match '^ISO BAIXADA: (.+\.iso)$') { $script:IsoBaixada = $Matches[1].Trim() }
        Add-Registro $limpa
        $t = $limpa.Trim()
        if ($t -match '^={10,}$') { $script:UltimoTitulo = $true; continue }
        if ($script:UltimoTitulo -and $t) {
            $script:UltimoTitulo = $false
            if ($t -match '^VARIANTE:') { $ui.Etapa.Text = "$($script:Tarefa) — $t" } else { $ui.SubEtapa.Text = $t }
            continue
        }
        if ($t -match '^>> (.+)') { $ui.SubEtapa.Text = $Matches[1]; continue }
        if ($t -match 'PRONTO: (.+\.iso)') { $script:Isos += $Matches[1] }
        if ($t -match '^ERRO:') { $script:TeveErro = $true }
        if ($t -and $t -notmatch '^\*+$' -and $t.Length -lt 140) { $ui.SubEtapa.ToolTip = $t }
    }
}

function Stop-ArvoreProcessos([int]$Id) {
    # Mata o processo e todos os filhos (PowerShell, DISM...).
    & taskkill.exe /PID $Id /T /F 2>$null | Out-Null
}

$ComandoLimpeza = @'
Write-Host '>> Soltando registros da imagem'
foreach ($h in 'RB_SOFTWARE','RB_SYSTEM','RB_DEFAULT','RB_NTUSER','RB_CHK','RB_PE') {
    & reg.exe unload "HKLM\$h" 2>$null | Out-Null
    if ($LASTEXITCODE -eq 0) { Write-Host "   Solto: $h" }
}
Write-Host '>> Desmontando imagens que ficaram montadas'
$dirs = & dism.exe /English /Get-MountedImageInfo | Select-String 'Mount Dir : (.+)$' | ForEach-Object { $_.Matches[0].Groups[1].Value.Trim() }
foreach ($d in $dirs) {
    Write-Host "   Descartando: $d"
    & dism.exe /English /Unmount-Image "/MountDir:$d" /Discard | Out-Null
}
Write-Host '>> Limpando montagens antigas'
& dism.exe /English /Cleanup-Mountpoints | Out-Null
Write-Host '>> Ejetando a ISO original (se estiver montada)'
$escolhida = try { (Get-Content (Join-Path '__RAIZ__' 'App\central.json') -Raw | ConvertFrom-Json).Iso } catch { '' }
@(Get-ChildItem (Split-Path '__RAIZ__' -Parent) -Filter '*.iso' | Where-Object { $_.Name -notlike 'RobinBugOS_*' }) + @(if ($escolhida -and (Test-Path -LiteralPath $escolhida)) { Get-Item -LiteralPath $escolhida }) | ForEach-Object {
    try { $img = Get-DiskImage -ImagePath $_.FullName -ErrorAction Stop; if ($img.Attached) { Dismount-DiskImage -ImagePath $_.FullName | Out-Null; Write-Host "   Ejetada: $($_.Name)" } } catch { }
}
Write-Host ''
Write-Host 'Limpeza concluída. Pode gerar de novo, cúmplice!'
'@.Replace('__RAIZ__', $Raiz)

function Complete-Tarefa {
    $relogio.Stop()
    Read-SaidaNova
    if ($script:Resto) { Add-Registro $script:Resto; $script:Resto = '' }
    $codigo = try { $script:Proc.ExitCode } catch { -1 }
    $nome = $script:Tarefa
    $duracao = (Get-Date) - $script:Inicio
    Set-Ocupado $false
    $script:Proc = $null

    if ($script:Cancelado) {
        Add-Registro '=== Cancelado. Limpando o que ficou pela metade... ==='
        Start-TarefaBug -Nome 'Limpeza depois do cancelamento' -Comando $ComandoLimpeza
        return
    }
    $ok = ($codigo -eq 0) -and -not $script:TeveErro
    Add-Registro ("=== {0} — {1} em {2:hh\:mm\:ss} ===" -f $nome, @('FALHOU', 'terminou')[[int]$ok], $duracao)
    if ($ok) {
        $ui.Etapa.Text = "✓  $nome — concluído!"
        $ui.SubEtapa.Text = "Tempo: {0:hh\:mm\:ss}" -f $duracao
        $ui.Barra.Value = 100
        if ($script:IsoBaixada -and (Test-Path -LiteralPath $script:IsoBaixada)) {
            Set-IsoEscolhida $script:IsoBaixada
            [System.Windows.MessageBox]::Show("Windows 11 pronto!`n`n$($script:IsoBaixada)`n`nA Central já vai usar essa ISO. Pode clicar em GERAR ISO.", 'Robin Bug OS', 'OK', 'Information') | Out-Null
        }
        if ($script:Isos.Count) {
            $lista = ($script:Isos | ForEach-Object { '• ' + (Split-Path $_ -Leaf) }) -join "`n"
            $r = [System.Windows.MessageBox]::Show("Pronto, cúmplice! ISO(s) gerada(s):`n`n$lista`n`nTeste primeiro numa máquina virtual.`n`nAbrir a pasta agora?", 'Robin Bug OS', 'YesNo', 'Information')
            if ($r -eq 'Yes') { Start-Process explorer.exe "/select,`"$($script:Isos[-1])`"" }
        }
    } else {
        $ui.Etapa.Text = "✗  $nome — deu BUG. Literalmente."
        $ui.SubEtapa.Text = 'Veja as últimas linhas do Registro. Use "Copiar registro" e mande para o suporte.'
        [System.Windows.MessageBox]::Show("$nome falhou.`n`nAs últimas linhas do Registro mostram o motivo. Se uma imagem ficou montada, use ""Limpar montagens travadas"" antes de tentar de novo.", 'Robin Bug OS', 'OK', 'Warning') | Out-Null
    }
    Update-Situacao
}

# Relógio que lê a saída e atualiza o tempo.
$relogio = New-Object Windows.Threading.DispatcherTimer
$relogio.Interval = [TimeSpan]::FromMilliseconds(500)
$relogio.Add_Tick({
    Read-SaidaNova
    if ($script:Inicio) { $ui.Tempo.Text = '{0:hh\:mm\:ss}' -f ((Get-Date) - $script:Inicio) }
    if ($script:Proc -and $script:Proc.HasExited) { Complete-Tarefa }
})

# ============================================================================
#  BOTÕES
# ============================================================================

$ui.BtnGerar.Add_Click({
    $variante = if ($ui.VarCom.IsChecked) { 'ComDefender' } elseif ($ui.VarSem.IsChecked) { 'SemDefender' } else { 'Ambas' }
    $nivel = if ($ui.NivLite.IsChecked) { 'Lite' } else { 'Extremo' }
    $simular = [bool]$ui.OptSimular.IsChecked
    $isoOrig = Find-IsoOriginal
    if (-not $isoOrig) {
        [System.Windows.MessageBox]::Show("Ainda não tem a ISO oficial do Windows 11.`n`nUse ""Escolher ISO..."" (se já tem o arquivo) ou ""Baixar da Microsoft"", no cartão ISO do Windows 11.", 'Robin Bug OS', 'OK', 'Warning') | Out-Null; return
    }
    if (-not $simular) {
        $tempo = if ($variante -eq 'Ambas') { 'umas 3 horas' } else { 'por volta de 1h30' }
        $msg = "Gerar a ISO agora?`n`nVariante: $variante`nNível: $nivel`n`nDemora $tempo. Pode minimizar a janela e usar o PC (o computador não vai dormir enquanto isso)."
        if ([System.Windows.MessageBox]::Show($msg, 'Robin Bug OS', 'YesNo', 'Question') -ne 'Yes') { return }
    }
    $cmd = "& '$($Builder.Replace("'", "''"))' -Iso '$($isoOrig.FullName.Replace("'", "''"))' -PastaSaida '$($PastaIsos.Replace("'", "''"))' -Defender $variante -Nivel $nivel -PastaTrabalho '$PastaTrab'" +
           " -InstaladorProprio `$$([bool]$ui.OptInstalador.IsChecked) -AtivarNet35 `$$([bool]$ui.OptNet35.IsChecked) -CompactarESD `$$([bool]$ui.OptEsd.IsChecked)"
    if ($simular) { $cmd += ' -Simular' }
    $nome = if ($simular) { 'Simulação da ISO' } else { 'Gerando a ISO' }
    Start-TarefaBug -Nome $nome -Comando $cmd
})

$ui.BtnCancelar.Add_Click({
    if (-not $script:Proc) { return }
    $r = [System.Windows.MessageBox]::Show("Cancelar o que está rodando?`n`nA imagem em edição é descartada e as montagens são limpas sozinhas. As ISOs já prontas não são apagadas.", 'Robin Bug OS', 'YesNo', 'Warning')
    if ($r -ne 'Yes') { return }
    $script:Cancelado = $true
    $ui.Etapa.Text = 'Cancelando...'
    Stop-ArvoreProcessos $script:Proc.Id
})

$ui.BtnLimpar.Add_Click({ Start-TarefaBug -Nome 'Limpando montagens travadas' -Comando $ComandoLimpeza })

$ui.BtnTema.Add_Click({
    Start-TarefaBug -Nome 'Gerando o tema dark do Bug' -Sta -Comando "& '$($GerarTema.Replace("'", "''"))'"
})

$ui.BtnInstalador.Add_Click({
    $r = [System.Windows.MessageBox]::Show("Recriar o instalador do Bug (WinPE)?`n`nPrecisa do Windows ADK + complemento WinPE instalados. Demora uns 10 minutos.", 'Robin Bug OS', 'YesNo', 'Question')
    if ($r -ne 'Yes') { return }
    Start-TarefaBug -Nome 'Recriando o instalador do Bug' -Comando "& '$($MontarInst.Replace("'", "''"))'"
})

$ui.BtnEscolherIso.Add_Click({
    $dlg = New-Object Microsoft.Win32.OpenFileDialog
    $dlg.Title = 'Escolha a ISO oficial do Windows 11'
    $dlg.Filter = 'Imagem de disco (*.iso)|*.iso'
    $atual = Find-IsoOriginal
    $dlg.InitialDirectory = if ($atual) { $atual.DirectoryName } else { $PastaIsos }
    if (-not $dlg.ShowDialog($janela)) { return }
    $nome = [IO.Path]::GetFileName($dlg.FileName)
    if ($nome -like 'RobinBugOS_*') {
        [System.Windows.MessageBox]::Show('Essa é uma ISO já gerada pelo Robin Bug OS. Escolha a ISO ORIGINAL da Microsoft.', 'Robin Bug OS', 'OK', 'Warning') | Out-Null; return
    }
    Set-IsoEscolhida $dlg.FileName
    Add-Registro "ISO escolhida: $($dlg.FileName)"
})

$ui.BtnBaixarIso.Add_Click({ Start-BaixarWindows })
$ui.CbUnidade.Add_SelectionChanged({
    if ($script:PreenchendoUnidades -or -not $ui.CbUnidade.SelectedItem) { return }
    $letra = [string]$ui.CbUnidade.SelectedItem.Tag
    Save-ConfigCentral -Unidade $letra
    $script:PastaTrab = if ($letra) { Join-Path "$letra\" 'RobinBug_Trabalho' } else { Get-PastaTrabalhoBug }
    Add-Registro "Unidade de trabalho: $($script:PastaTrab)"
    Update-Situacao
})
# Pendrive ou HD externo ligado depois: a lista se atualiza ao abrir.
$ui.CbUnidade.Add_DropDownOpened({ if (-not $script:Rodando) { Update-ListaUnidades } })
$ui.CanalUltima.Add_Checked({ $ui.CanalDica.Text = 'A versão pública mais nova do Windows 11, direto dos servidores da Microsoft. Baixa e monta a ISO sozinho.' })
$ui.CanalDev.Add_Checked({ $ui.CanalDica.Text = 'Builds do Windows Insider (Dev/Canary), as mais novas e menos testadas. A Microsoft pede para entrar com a conta Microsoft; a Central abre a página e pega a ISO sozinha.' })

$ui.BtnPastaIso.Add_Click({ Start-Process explorer.exe (Split-Path $Raiz -Parent) })

$ui.BtnLog.Add_Click({
    $log = Get-ChildItem $PastaTrab -Filter 'build_*.log' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($log) { Start-Process notepad.exe "`"$($log.FullName)`"" }
    else { [System.Windows.MessageBox]::Show('Ainda não existe nenhum log de build.', 'Robin Bug OS') | Out-Null }
})

$ui.BtnGuia.Add_Click({ Start-Process notepad.exe "`"$(Join-Path $Raiz 'GUIA.md')`"" })

$ui.BtnAtualizar.Add_Click({ Update-Situacao })

$ui.BtnCopiar.Add_Click({
    if ($ui.Registro.Text) { [System.Windows.Clipboard]::SetText($ui.Registro.Text); $ui.SubEtapa.Text = 'Registro copiado. É só colar (Ctrl+V) onde quiser.' }
})

# Fechar a janela no meio de um build: pergunta e limpa.
$janela.Add_Closing({
    param($s, $e)
    if ($script:Rodando -and $script:Proc) {
        $r = [System.Windows.MessageBox]::Show("Tem um trabalho rodando. Fechar mesmo assim?`n`nEle será cancelado e a imagem em edição descartada.", 'Robin Bug OS', 'YesNo', 'Warning')
        if ($r -ne 'Yes') { $e.Cancel = $true; return }
        $relogio.Stop()
        Stop-ArvoreProcessos $script:Proc.Id
        # Limpeza rápida antes de sair (espera até 3 minutos).
        $limpeza = Join-Path $PastaTrab 'central_limpeza_saida.ps1'
        [IO.File]::WriteAllText($limpeza, $ComandoLimpeza, (New-Object Text.UTF8Encoding $true))
        $p = Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$limpeza`"" -WindowStyle Hidden -PassThru
        [void]$p.WaitForExit(180000)
    }
    Set-AcordadoBug $false
})

# ============================================================================
#  INÍCIO
# ============================================================================
Add-Registro 'Bem-vindo à Central do Bug, cúmplice! 🎭🏹'
Add-Registro 'Escolha as opções à esquerda e clique em GERAR ISO. Tudo que acontecer aparece aqui.'
Update-ListaUnidades
Update-Situacao
[void]$janela.ShowDialog()
