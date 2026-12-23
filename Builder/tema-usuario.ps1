<#
===============================================================================
  ROBIN BUG OS - TEMA DARK DO USUÁRIO
  BUG — O Fora da Lei do Código | Robin Bug — @eusourobinbug!
===============================================================================

  Deixa o perfil do usuário com o visual completo do Bug. Roda sozinho no
  login (entrada "RobinBugTema" em HKCU\...\Run, gravada pelo Builder) até
  dar certo, e se apaga dessa lista quando confere que o tema entrou.
  Também é chamado pelo Toolbox (Aparência > Tema do Bug).

  POR QUE NÃO BASTA GRAVAR NO REGISTRO DA IMAGEM:
  No primeiro login o Windows aplica o tema padrão dele por cima do perfil,
  e isso apagava o papel de parede, a cor e os ponteiros do Bug. Aqui o tema
  é aplicado DEPOIS disso, com o usuário já logado, do mesmo jeito que um
  clique duplo no arquivo robinbug.theme, e depois cada parte é conferida.

   1. Aplica o robinbug.theme (modo escuro, vermelho, papéis de parede
      trocando sozinhos, ponteiros e ícones da Área de Trabalho).
   2. Confere ponteiros, papel de parede e modo escuro; o que não entrou é
      gravado direto e o Windows é avisado na hora.
   3. Ícones do Bug nas pastas do usuário (Documentos, Downloads...).
   4. C:\Jogos no Acesso rápido; QG do Bug e Lixeira na Área de Trabalho.

  Registro do que aconteceu: C:\RobinBug\logs\tema.log
  Para voltar ao normal: Toolbox > Aparência > Tema do Bug: desfazer.
===============================================================================
#>
param([switch]$Desfazer)

$ErrorActionPreference = 'Continue'
$icones  = "$env:WINDIR\Resources\Themes\RobinBug"
$tema    = "$env:WINDIR\Resources\Themes\robinbug.theme"
$fundos  = "$env:WINDIR\Web\Wallpaper\RobinBug"
$log     = 'C:\RobinBug\logs\tema.log'
New-Item -ItemType Directory -Force (Split-Path $log) -ErrorAction SilentlyContinue | Out-Null
function Write-Log([string]$t) { Add-Content $log ("[{0:dd/MM HH:mm:ss}] {1}" -f (Get-Date), $t) -Encoding UTF8 -ErrorAction SilentlyContinue }

Add-Type -Namespace RB -Name Tema -MemberDefinition @'
[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern bool SystemParametersInfo(int acao, int p, string valor, int flags);
[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern System.IntPtr SendMessageTimeout(System.IntPtr h, int msg, System.IntPtr w, string l, int f, int t, out System.IntPtr r);
'@ -ErrorAction SilentlyContinue
function Send-Mudanca([string]$Area) {
    # Avisa todas as janelas (Explorer, barra de tarefas) que algo mudou.
    $r = [IntPtr]::Zero
    [RB.Tema]::SendMessageTimeout([IntPtr]0xffff, 0x1A, [IntPtr]::Zero, $Area, 2, 3000, [ref]$r) | Out-Null
}

# ---------------------------------------------------------------------------
#  Ponteiros do Bug (mesma lista do robinbug.theme)
# ---------------------------------------------------------------------------
$cur = '%SystemRoot%\Cursors\RobinBug'
$ponteiros = [ordered]@{
    'Arrow' = "$cur\seta.cur"; 'Help' = "$cur\ajuda.cur"; 'AppStarting' = "$cur\trabalhando.ani"; 'Wait' = "$cur\ocupado.ani"
    'Crosshair' = "$cur\mira.cur"; 'IBeam' = "$cur\texto.cur"; 'NWPen' = '%SystemRoot%\Cursors\pen_r.cur'; 'No' = "$cur\proibido.cur"
    'SizeNS' = "$cur\redimensionar-vertical.cur"; 'SizeWE' = "$cur\redimensionar-horizontal.cur"
    'SizeNWSE' = "$cur\redimensionar-diagonal1.cur"; 'SizeNESW' = "$cur\redimensionar-diagonal2.cur"
    'SizeAll' = "$cur\mover.cur"; 'UpArrow' = '%SystemRoot%\Cursors\up_r.cur'; 'Hand' = "$cur\mao.cur"
    'Pin' = '%SystemRoot%\Cursors\pin_r.cur'; 'Person' = '%SystemRoot%\Cursors\person_r.cur'
}

function Get-Dword([string]$Hex) {
    <# Converte um hexa de 8 dígitos (ex.: FF2311E8) no DWORD que o registro espera. #>
    [BitConverter]::ToInt32([BitConverter]::GetBytes([Convert]::ToUInt32($Hex, 16)), 0)
}
function Get-Valor($Chave, $Nome) { try { (Get-ItemProperty $Chave -Name $Nome -ErrorAction Stop).$Nome } catch { $null } }

function Test-TemaOk {
    <# Confere se as partes principais do tema estão no perfil. #>
    $seta  = "$(Get-Valor 'HKCU:\Control Panel\Cursors' 'Arrow')"
    $fundo = "$(Get-Valor 'HKCU:\Control Panel\Desktop' 'WallPaper')"
    $claro = Get-Valor 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' 'SystemUsesLightTheme'
    # Com a apresentação de slides ligada, o Windows guarda a foto atual em TranscodedWallpaper.
    $fundoOk = ($fundo -match 'RobinBug') -or ($fundo -match 'TranscodedWallpaper') -or ("$(Get-Valor 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes' 'CurrentTheme')" -match 'robinbug')
    return [pscustomobject]@{ Ponteiros = ($seta -match 'RobinBug'); Fundo = $fundoOk; Escuro = ($claro -eq 0) }
}

# Pasta do usuário -> (ícone do Bug, ícone original do Windows)
$pastas = @(
    @{ Id = 'Personal';    Bug = 'pasta-documentos.ico';       Original = '%SystemRoot%\system32\imageres.dll,-112' }
    @{ Id = '{374DE290-123F-4565-9164-39C4925E467B}'; Bug = 'pasta-downloads.ico'; Original = '%SystemRoot%\system32\imageres.dll,-184' }
    @{ Id = 'My Music';    Bug = 'pasta-musicas.ico';          Original = '%SystemRoot%\system32\imageres.dll,-108' }
    @{ Id = 'My Pictures'; Bug = 'pasta-imagens.ico';          Original = '%SystemRoot%\system32\imageres.dll,-113' }
    @{ Id = 'My Video';    Bug = 'pasta-videos.ico';           Original = '%SystemRoot%\system32\imageres.dll,-189' }
    @{ Id = 'Desktop';     Bug = 'pasta-area-de-trabalho.ico'; Original = '%SystemRoot%\system32\imageres.dll,-183' }
)

function Set-IconePasta {
    <# Troca (ou cria) a linha IconResource no desktop.ini da pasta. #>
    param([string]$Pasta, [string]$Icone)
    if (-not (Test-Path $Pasta)) { return }
    $ini = Join-Path $Pasta 'desktop.ini'
    $linhas = @()
    if (Test-Path $ini) {
        $linhas = @(Get-Content $ini -Encoding Unicode -ErrorAction SilentlyContinue)
        if (-not ($linhas -match '^\[\.ShellClassInfo\]')) { $linhas = @(Get-Content $ini) }   # arquivo em ANSI
        (Get-Item $ini -Force).Attributes = 'Normal'
    }
    if (-not ($linhas -match '^\[\.ShellClassInfo\]')) { $linhas = @('[.ShellClassInfo]') + $linhas }
    $linhas = @($linhas | Where-Object { $_ -notmatch '^IconResource=' })
    $i = [Array]::FindIndex([string[]]$linhas, [Predicate[string]] { param($l) $l -match '^\[\.ShellClassInfo\]' })
    $novo = New-Object System.Collections.Generic.List[string]
    $novo.AddRange([string[]]$linhas); $novo.Insert($i + 1, "IconResource=$Icone")
    Set-Content $ini $novo -Encoding Unicode
    (Get-Item $ini -Force).Attributes = 'Hidden, System'
    # O Windows só lê o desktop.ini de pastas marcadas como "somente leitura"/sistema.
    $d = Get-Item $Pasta -Force
    $d.Attributes = $d.Attributes -bor [IO.FileAttributes]::ReadOnly
}

# ===========================================================================
#  DESFAZER: só os ícones das pastas (o resto o Toolbox desfaz)
# ===========================================================================
$chave = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders'
if ($Desfazer) {
    foreach ($p in $pastas) {
        $caminho = [Environment]::ExpandEnvironmentVariables("$(Get-Valor $chave $p.Id)")
        if ($caminho) { Set-IconePasta $caminho $p.Original }
    }
    Start-Process "$env:WINDIR\System32\ie4uinit.exe" -ArgumentList '-show' -WindowStyle Hidden -ErrorAction SilentlyContinue
    Write-Log 'Ícones das pastas do usuário voltaram ao padrão.'
    return
}

Write-Log "Aplicando o tema do Bug para $env:USERNAME"

# No login, espera a Área de Trabalho existir (o Explorer aplica o tema padrão
# do Windows logo depois de abrir; se aplicarmos antes, ele passa por cima).
for ($i = 0; $i -lt 60 -and -not (Get-Process explorer -ErrorAction SilentlyContinue); $i++) { Start-Sleep -Seconds 1 }
Start-Sleep -Seconds 6

# ---------------------------------------------------------------------------
# 1) Aplica o arquivo de tema (como um clique duplo nele). O Windows abre a
#    tela de Personalização para isso; ela é fechada logo em seguida.
# ---------------------------------------------------------------------------
if (Test-Path $tema) {
    $jaAbertas = @(Get-Process SystemSettings -ErrorAction SilentlyContinue | ForEach-Object Id)
    try {
        Start-Process $tema -ErrorAction Stop
        for ($i = 0; $i -lt 20; $i++) {
            Start-Sleep -Milliseconds 500
            if ("$(Get-Valor 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes' 'CurrentTheme')" -match 'robinbug') { break }
        }
        Start-Sleep -Seconds 2
        Get-Process SystemSettings -ErrorAction SilentlyContinue | Where-Object { $jaAbertas -notcontains $_.Id } | Stop-Process -Force -ErrorAction SilentlyContinue
        Write-Log 'Arquivo robinbug.theme aplicado.'
    } catch { Write-Log "Não consegui abrir o robinbug.theme: $($_.Exception.Message)" }
} else { Write-Log "Tema não encontrado: $tema" }

# ---------------------------------------------------------------------------
# 2) Confere cada parte e grava direto o que faltou.
# ---------------------------------------------------------------------------
$p = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'
New-Item $p -Force -ErrorAction SilentlyContinue | Out-Null
Set-ItemProperty $p 'AppsUseLightTheme' 0 -Type DWord
Set-ItemProperty $p 'SystemUsesLightTheme' 0 -Type DWord
# Cor de destaque vermelha do Bug (formato ABGR: FF 23 11 E8 = #E81123).
$dwm = 'HKCU:\Software\Microsoft\Windows\DWM'
New-Item $dwm -Force -ErrorAction SilentlyContinue | Out-Null
Set-ItemProperty $dwm 'AccentColor' (Get-Dword 'FF2311E8') -Type DWord -ErrorAction SilentlyContinue
Set-ItemProperty $dwm 'ColorizationColor' (Get-Dword 'C4E81123') -Type DWord -ErrorAction SilentlyContinue
Set-ItemProperty $dwm 'ColorizationAfterglow' (Get-Dword 'C4E81123') -Type DWord -ErrorAction SilentlyContinue
$acc = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Accent'
New-Item $acc -Force -ErrorAction SilentlyContinue | Out-Null
Set-ItemProperty $acc 'AccentColorMenu' (Get-Dword 'FF2311E8') -Type DWord -ErrorAction SilentlyContinue
Set-ItemProperty $acc 'StartColorMenu' (Get-Dword 'FF1A0DB0') -Type DWord -ErrorAction SilentlyContinue
Send-Mudanca 'ImmersiveColorSet'

$ok = Test-TemaOk
if (-not $ok.Ponteiros) {
    $c = 'HKCU:\Control Panel\Cursors'
    foreach ($k in $ponteiros.Keys) { New-ItemProperty $c $k -Value $ponteiros[$k] -PropertyType ExpandString -Force | Out-Null }
    Set-ItemProperty $c '(default)' 'Robin Bug OS'
    Set-ItemProperty $c 'Scheme Source' 2 -Type DWord -ErrorAction SilentlyContinue
    [RB.Tema]::SystemParametersInfo(0x57, 0, $null, 3) | Out-Null      # SPI_SETCURSORS
    Write-Log 'Ponteiros do Bug gravados direto.'
}
if (-not $ok.Fundo) {
    $foto = Join-Path $fundos 'robinbug-02.jpg'
    if (-not (Test-Path $foto)) { $foto = (Get-ChildItem $fundos -Filter *.jpg -ErrorAction SilentlyContinue | Select-Object -First 1).FullName }
    if ($foto) {
        Set-ItemProperty 'HKCU:\Control Panel\Desktop' 'WallpaperStyle' '10'
        Set-ItemProperty 'HKCU:\Control Panel\Desktop' 'TileWallpaper' '0'
        [RB.Tema]::SystemParametersInfo(0x14, 0, $foto, 3) | Out-Null   # SPI_SETDESKWALLPAPER
        Write-Log "Papel de parede gravado direto: $foto"
    }
}

# ---------------------------------------------------------------------------
# 3) Ícones do Bug nas pastas do usuário.
# ---------------------------------------------------------------------------
foreach ($p in $pastas) {
    $caminho = [Environment]::ExpandEnvironmentVariables("$(Get-Valor $chave $p.Id)")
    $icone = Join-Path $icones $p.Bug
    if ($caminho -and (Test-Path $icone)) { Set-IconePasta $caminho $icone }
}

# ---------------------------------------------------------------------------
# 4) C:\Jogos no Acesso rápido; QG do Bug e Lixeira na Área de Trabalho.
# ---------------------------------------------------------------------------
if (Test-Path 'C:\Jogos') {
    try { (New-Object -ComObject Shell.Application).Namespace('C:\Jogos').Self.InvokeVerb('pintohome') } catch { }
}
$h = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\HideDesktopIcons\NewStartPanel'
New-Item $h -Force | Out-Null
Set-ItemProperty $h '{20D04FE0-3AEA-1069-A2D8-08002B30309D}' 0 -Type DWord
Set-ItemProperty $h '{645FF040-5081-101B-9F08-00AA002F954E}' 0 -Type DWord

# Atualiza os ícones e a Área de Trabalho sem precisar reiniciar.
Start-Process "$env:WINDIR\System32\ie4uinit.exe" -ArgumentList '-show' -WindowStyle Hidden -ErrorAction SilentlyContinue
Send-Mudanca 'Environment'

# ---------------------------------------------------------------------------
# 5) Deu certo? Então sai da lista de inicialização.
# ---------------------------------------------------------------------------
$ok = Test-TemaOk
Write-Log ("Conferência: ponteiros={0} papel de parede={1} escuro={2}" -f $ok.Ponteiros, $ok.Fundo, $ok.Escuro)
if ($ok.Ponteiros -and $ok.Fundo -and $ok.Escuro) {
    Remove-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' 'RobinBugTema' -ErrorAction SilentlyContinue
    New-Item 'HKCU:\Software\RobinBug' -Force | Out-Null
    Set-ItemProperty 'HKCU:\Software\RobinBug' 'TemaAplicado' (Get-Date).ToString('s')
    Write-Log 'Tema do Bug OK.'
} else {
    Write-Log 'Alguma parte não entrou; tento de novo no próximo login.'
}
