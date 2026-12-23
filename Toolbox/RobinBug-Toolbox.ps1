<#
===============================================================================
  ROBIN BUG OS - TOOLBOX
  BUG — O Fora da Lei do Código | Robin Bug — @eusourobinbug! 🎭🏹
  Menu de ajustes para o Windows 11 (feito para o Robin Bug OS, mas funciona
  em qualquer Windows 11).
===============================================================================

  COMO USAR
  ---------
   - Dê dois cliques no atalho "Robin Bug Toolbox" da Área de Trabalho: abre a
     JANELA do Toolbox (visual Bug, botões, registro de tudo na parte de baixo).
   - Modo antigo, em texto (útil se a janela não abrir):
       powershell -ExecutionPolicy Bypass -File C:\RobinBug\RobinBug-Toolbox.ps1 -Console

  A janela fica em janela.ps1 (mesma pasta). Ela usa as MESMAS funções deste
  arquivo: cada botão chama uma função daqui, então a explicação de cada
  opção (o comentário de ajuda no começo da função) aparece nos dois modos.

  No modo texto, em qualquer menu:
     digite o NÚMERO da opção para executá-la;
     digite ?NÚMERO (ex.: ?3) para ler a explicação completa ANTES de executar;
     digite 0 para voltar.

  Tudo o que o Toolbox faz pode ser desfeito pela opção oposta (Ligar/Desligar).
  Um registro de tudo fica em C:\RobinBug\logs.

  O QUE O TOOLBOX NÃO FAZ (de propósito)
  --------------------------------------
   - Não ativa o Windows (use a sua licença).
   - Não baixa nada de sites desconhecidos: programas vêm pelo winget, que usa
     o repositório oficial da Microsoft com os instaladores oficiais.
   - Não apaga logs do sistema nem esconde nada de você.
===============================================================================
#>

# ============================================================================
#  INÍCIO: pedir permissão de Administrador
#  Quase tudo aqui mexe em HKLM (registro da máquina) e serviços, o que exige
#  Administrador. Se não estiver, o script se reabre pedindo permissão (UAC).
# ============================================================================
param(
    [switch]$Console,     # menu antigo, em texto
    [switch]$SoFuncoes    # só carrega as funções (a janela usa isso por baixo)
)

$id = [Security.Principal.WindowsIdentity]::GetCurrent()
if (-not $SoFuncoes -and -not (New-Object Security.Principal.WindowsPrincipal($id)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    $modo = if ($Console) { '-Console' } else { '' }
    $estilo = if ($Console) { '' } else { '-WindowStyle Hidden' }
    Start-Process powershell.exe -Verb RunAs -ArgumentList "-NoProfile -STA -ExecutionPolicy Bypass $estilo -File `"$PSCommandPath`" $modo"
    exit
}

$ErrorActionPreference = 'Continue'
$PastaToolbox = $PSScriptRoot
$PastaLogs = Join-Path $PastaToolbox 'logs'
New-Item -ItemType Directory -Force $PastaLogs | Out-Null
if ($Console) {
    $Host.UI.RawUI.WindowTitle = 'Robin Bug OS - Toolbox  |  @eusourobinbug'
    Start-Transcript -Path (Join-Path $PastaLogs ("toolbox_{0:yyyyMMdd_HHmmss}.log" -f (Get-Date))) | Out-Null
}
# Na janela, quem pergunta "tem certeza?" é a própria janela, antes de rodar.
$script:ModoJanela = [bool]$SoFuncoes

# Variante instalada pelo Builder (ComDefender/SemDefender, Lite/Extremo).
$Assinatura = 'Robin Bug — @eusourobinbug! 🎭🏹'
$Marca = $null
try { $Marca = Get-Content (Join-Path $PastaToolbox 'marca.json') -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json } catch { }
$Versao = $null
try { $Versao = Get-Content (Join-Path $PastaToolbox 'versao.json') -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json } catch { }

function Get-VersaoWindows {
    <#
      Nome, versão (ex.: 26H2) e build do Windows, lidos do próprio registro,
      então acompanham as atualizações. O registro ainda chama o Windows 11 de
      "Windows 10" (herança da Microsoft); o build 22000 ou maior é Windows 11.
    #>
    $cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue
    $build = [int]$cv.CurrentBuild
    $nome = [string]$cv.ProductName
    if ($build -ge 22000) { $nome = $nome -replace 'Windows 10', 'Windows 11' }
    $ver = [string]$cv.DisplayVersion
    if (-not $ver) { $ver = [string]$cv.ReleaseId }
    $buildTxt = if ($cv.UBR) { "$build.$($cv.UBR)" } else { "$build" }
    [pscustomobject]@{ Nome = $nome; Versao = $ver; Build = $buildTxt; Texto = "$nome · versão $ver · build $buildTxt" }
}
$VersaoWin = Get-VersaoWindows

# ============================================================================
#  FUNÇÕES AUXILIARES (usadas por todas as opções)
# ============================================================================

function Write-Ok    { param([string]$t) Write-Host "  [OK] $t" -ForegroundColor Green }
function Write-Aviso { param([string]$t) Write-Host "  [!]  $t" -ForegroundColor Yellow }
function Write-Erro  { param([string]$t) Write-Host "  [X]  $t" -ForegroundColor Red }
function Write-Txt   { param([string]$t) Write-Host "  $t" -ForegroundColor Gray }

function Confirm-Acao {
    <# Pergunta "Tem certeza? (S/N)". Retorna $true só se a resposta for S. #>
    param([string]$Pergunta = 'Tem certeza?')
    if ($script:ModoJanela) { return $true }
    $r = Read-Host "  $Pergunta (S/N)"
    return ($r -match '^[sS]')
}

function Set-Reg {
    <#
      Grava um valor no registro, criando a chave se ela não existir.
        -Caminho  ex.: 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'
        -Nome     nome do valor ('(default)' = valor padrão da chave)
        -Valor    o dado
        -Tipo     DWord | String | QWord | ExpandString | Binary
    #>
    param([string]$Caminho, [string]$Nome, $Valor, [string]$Tipo = 'DWord')
    if (-not (Test-Path $Caminho)) { New-Item -Path $Caminho -Force | Out-Null }
    if ($Nome -eq '(default)') { Set-Item -Path $Caminho -Value $Valor -Force | Out-Null; return }
    New-ItemProperty -Path $Caminho -Name $Nome -Value $Valor -PropertyType $Tipo -Force | Out-Null
}

function Remove-RegValor {
    <# Apaga um valor do registro (se existir). Usado para "voltar ao padrão". #>
    param([string]$Caminho, [string]$Nome)
    if (Test-Path $Caminho) { Remove-ItemProperty -Path $Caminho -Name $Nome -Force -ErrorAction SilentlyContinue }
}

function Get-RegValor {
    <# Lê um valor do registro. Retorna $null se não existir. #>
    param([string]$Caminho, [string]$Nome)
    try { return (Get-ItemProperty -Path $Caminho -Name $Nome -ErrorAction Stop).$Nome } catch { return $null }
}

function Set-InicioServico {
    <#
      Define como um serviço inicia: 2 = Automático, 3 = Manual, 4 = Desativado.
      Gravamos direto no registro porque alguns serviços protegidos não aceitam
      o comando Set-Service. Se for desativar, também para o serviço agora.
    #>
    param([string]$Servico, [int]$Inicio)
    $chave = "HKLM:\SYSTEM\CurrentControlSet\Services\$Servico"
    if (-not (Test-Path $chave)) { Write-Aviso "Serviço $Servico não existe neste Windows."; return }
    Set-Reg $chave 'Start' $Inicio
    if ($Inicio -eq 4) { Stop-Service $Servico -Force -ErrorAction SilentlyContinue }
    if ($Inicio -eq 2) { Start-Service $Servico -ErrorAction SilentlyContinue }
    Write-Ok "Serviço $Servico -> $(@{2='Automático';3='Manual';4='Desativado'}[$Inicio])"
}

function Restart-Explorer {
    <# Reinicia o Explorer para aplicar mudanças visuais sem reiniciar o PC. #>
    Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 1
    if (-not (Get-Process explorer -ErrorAction SilentlyContinue)) { Start-Process explorer.exe }
}

function Test-TemDefender {
    <# Retorna $true se o Windows Defender existe e está instalado neste PC. #>
    return [bool](Get-Command Get-MpComputerStatus -ErrorAction SilentlyContinue) -and
           (Test-Path 'HKLM:\SYSTEM\CurrentControlSet\Services\WinDefend')
}

function Get-Explicacao {
    <#
      Lê o texto explicativo (o bloco de comentário no início) de uma função
      deste script. É esse texto que aparece quando você digita ?N no menu.
      Assim a explicação fica num lugar só: junto do código que ela explica.
    #>
    param([string]$Funcao)
    $def = (Get-Command $Funcao -CommandType Function).Definition
    if ($def -match '<#([\s\S]*?)#>') { return $Matches[1].Trim() }
    return '(sem explicação)'
}

function Opcao {
    <#
      Cria um item de menu:
        Tecla      o que o usuário digita (ex.: '1')
        Nome       texto que aparece no menu
        Explicacao texto mostrado quando digita ?Tecla
        Acao       bloco de código executado
    #>
    param([string]$Tecla, [string]$Nome, [string]$Explicacao, [scriptblock]$Acao)
    [pscustomobject]@{ Tecla = $Tecla; Nome = $Nome; Explicacao = $Explicacao; Acao = $Acao }
}

function Show-Cabecalho {
    <# Desenha o topo da tela com o nome do Toolbox e a versão instalada. #>
    Clear-Host
    Write-Host ''
    Write-Host '  ======================================================================' -ForegroundColor DarkRed
    Write-Host '     ROBIN BUG OS  -  TOOLBOX para games' -ForegroundColor Red
    Write-Host '     BUG — O Fora da Lei do Código' -ForegroundColor DarkRed
    $info = "     $($VersaoWin.Nome)  versão $($VersaoWin.Versao)  (build $($VersaoWin.Build))"
    if ($Versao) { $info += "  |  ISO: $($Versao.Nivel) / $($Versao.Variante)" }
    Write-Host $info -ForegroundColor DarkGray
    Write-Host "     $Assinatura" -ForegroundColor Cyan
    Write-Host '  ======================================================================' -ForegroundColor DarkBlue
}

function Show-Menu {
    <#
      Mostra um menu e executa a opção escolhida. Fica em loop até digitar 0.
      ?N mostra a explicação da opção N sem executar nada.
    #>
    param([string]$Titulo, [object[]]$Itens)
    while ($true) {
        Show-Cabecalho
        Write-Host "   $Titulo" -ForegroundColor Cyan
        Write-Host '  ----------------------------------------------------------------------' -ForegroundColor DarkGray
        foreach ($i in $Itens) { Write-Host ("   [{0,2}] {1}" -f $i.Tecla, $i.Nome) }
        Write-Host '  ----------------------------------------------------------------------' -ForegroundColor DarkGray
        Write-Host '   [ 0] Voltar        ?N = explicar a opção N (ex.: ?1)' -ForegroundColor DarkGray
        $escolha = (Read-Host '  Opção').Trim()
        if ($escolha -eq '0' -or $escolha -eq '') { return }
        if ($escolha -match '^\?(.+)$') {
            $item = $Itens | Where-Object { $_.Tecla -eq $Matches[1] } | Select-Object -First 1
            if ($item) {
                Write-Host ''
                Write-Host "  $($item.Nome)" -ForegroundColor Cyan
                Write-Host ''
                $item.Explicacao -split "`n" | ForEach-Object { Write-Host "  $($_.Trim())" }
            } else { Write-Aviso 'Opção inexistente.' }
            Read-Host "`n  Enter para continuar" | Out-Null
            continue
        }
        $item = $Itens | Where-Object { $_.Tecla -eq $escolha } | Select-Object -First 1
        if (-not $item) { Write-Aviso 'Opção inexistente.'; Start-Sleep 1; continue }
        Write-Host ''
        try { & $item.Acao } catch { Write-Erro $_.Exception.Message }
        Read-Host "`n  Enter para continuar" | Out-Null
    }
}

# ============================================================================
#  1) DESEMPENHO PARA JOGOS
# ============================================================================

function Set-PlanoEnergia {
    <#
      Ativa o plano "Desempenho Máximo" (Ultimate Performance) ou volta para o
      "Equilibrado". O Desempenho Máximo mantém a CPU sempre na frequência alta
      e desliga economias de energia que causam engasgos (stutter) em jogos.
      Em notebook na bateria, gasta mais energia.
    #>
    param([bool]$Maximo)
    if ($Maximo) {
        $saida = powercfg.exe -duplicatescheme e9a42b02-d5df-448d-aa00-03f14749eb61 2>&1
        if ("$saida" -match '([0-9a-fA-F-]{36})') { powercfg.exe -setactive $Matches[1]; Write-Ok 'Plano Desempenho Máximo ativado.' }
        else { powercfg.exe -setactive 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c; Write-Ok 'Plano Alto Desempenho ativado.' }
    } else {
        powercfg.exe -setactive 381b4222-f694-41f0-9685-ff5bb260df2e
        Write-Ok 'Plano Equilibrado ativado.'
    }
}

function Set-Hibernacao {
    <#
      Liga/desliga a hibernação. Desligada, o arquivo C:\hiberfil.sys (do tamanho
      de boa parte da sua RAM) é apagado. Também desliga a "Inicialização
      Rápida", que às vezes causa problemas com drivers e dual boot.
    #>
    param([bool]$Ligar)
    if ($Ligar) { powercfg.exe /hibernate on; Write-Ok 'Hibernação ligada.' }
    else { powercfg.exe /hibernate off; Write-Ok 'Hibernação desligada (hiberfil.sys apagado).' }
}

function Set-ArquivoPaginacao {
    <#
      Configura o arquivo de paginação (memória virtual, C:\pagefile.sys).
      - Automático: o Windows decide (recomendado para a maioria).
      - Tamanho fixo: evita que o arquivo cresça/encolha durante o jogo.
      Não recomendamos desligar: vários jogos travam sem pagefile, mesmo com
      muita RAM.
    #>
    param([string]$Escolha = '')
    $cs = Get-CimInstance Win32_ComputerSystem
    Write-Txt "RAM instalada: $([math]::Round($cs.TotalPhysicalMemory / 1GB, 1)) GB"
    $r = $Escolha
    if (-not $r) {
        Write-Txt '[1] Automático (o Windows gerencia)'
        Write-Txt '[2] Fixo 8 GB    [3] Fixo 16 GB    [4] Fixo 32 GB'
        $r = Read-Host '  Escolha'
    }
    if ($r -eq '1') {
        Set-CimInstance -InputObject $cs -Property @{ AutomaticManagedPagefile = $true }
        Write-Ok 'Paginação automática. Reinicie o PC.'
        return
    }
    $mb = @{ '2' = 8192; '3' = 16384; '4' = 32768 }[$r]
    if (-not $mb) { Write-Aviso 'Opção inválida.'; return }
    Set-CimInstance -InputObject $cs -Property @{ AutomaticManagedPagefile = $false }
    $pf = Get-CimInstance Win32_PageFileSetting -ErrorAction SilentlyContinue
    if (-not $pf) { $pf = New-CimInstance -ClassName Win32_PageFileSetting -Property @{ Name = 'C:\pagefile.sys' } }
    Set-CimInstance -InputObject $pf -Property @{ InitialSize = [uint32]$mb; MaximumSize = [uint32]$mb }
    Write-Ok "Paginação fixa em $($mb / 1024) GB. Reinicie o PC."
}

function Set-SysMain {
    <#
      SysMain (antigo Superfetch) carrega na RAM, antes da hora, os programas
      que você mais usa. Em SSD o ganho é pequeno e ele pode causar uso de disco
      alto em segundo plano. Em HD mecânico, é melhor deixar ligado.
    #>
    param([bool]$Ligar)
    if ($Ligar) { Set-InicioServico 'SysMain' 2 } else { Set-InicioServico 'SysMain' 4 }
}

function Set-HAGS {
    <#
      Agendamento de GPU Acelerado por Hardware (HAGS). A própria placa de vídeo
      organiza sua fila de trabalho, reduzindo latência. Necessário para o
      DLSS Frame Generation da NVIDIA. Exige GPU NVIDIA GTX 10xx+ ou AMD RX 5000+
      e driver atualizado. Precisa reiniciar.
    #>
    param([bool]$Ligar)
    Set-Reg 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'HwSchMode' $(if ($Ligar) { 2 } else { 1 })
    Write-Ok "HAGS $(if ($Ligar) { 'ligado' } else { 'desligado' }). Reinicie o PC."
}

function Set-VBS {
    <#
      Isolamento de Núcleo / Integridade de Memória (VBS + HVCI).
      É uma proteção de segurança que usa virtualização. Em vários testes custa
      de 5% a 15% de FPS em CPUs mais antigas.
      ATENÇÃO: alguns anti-cheats (ex.: FACEIT, e jogos que exigem "VBS") pedem
      que ela fique LIGADA. Se um jogo reclamar, ligue de novo. Reinicie o PC.
    #>
    param([bool]$Ligar)
    $v = $(if ($Ligar) { 1 } else { 0 })
    Set-Reg 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard' 'EnableVirtualizationBasedSecurity' $v
    Set-Reg 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity' 'Enabled' $v
    Write-Ok "Isolamento de núcleo $(if ($Ligar) { 'LIGADO' } else { 'DESLIGADO' }). Reinicie o PC."
}

function Set-GameDVR {
    <#
      Modo de Jogo: o Windows dá prioridade ao jogo aberto e adia atualizações.
      Game DVR: grava em segundo plano os últimos minutos de jogo - custa FPS.
      "Modo jogo" = Modo de Jogo LIGADO e gravação DESLIGADA (recomendado).
    #>
    param([bool]$ModoJogo)
    if ($ModoJogo) {
        Set-Reg 'HKCU:\Software\Microsoft\GameBar' 'AutoGameModeEnabled' 1
        Set-Reg 'HKCU:\System\GameConfigStore' 'GameDVR_Enabled' 0
        Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' 'AppCaptureEnabled' 0
        Write-Ok 'Modo de Jogo ligado, gravação em segundo plano desligada.'
    } else {
        Set-Reg 'HKCU:\System\GameConfigStore' 'GameDVR_Enabled' 1
        Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR' 'AppCaptureEnabled' 1
        Remove-RegValor 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\GameDVR' 'AllowGameDVR'
        Write-Ok 'Gravação de jogos (Game DVR) reativada.'
    }
}

function Set-EfeitosVisuais {
    <#
      Desliga animações, sombras e transparências do Windows ("Ajustar para
      obter um melhor desempenho"), mantendo as fontes suavizadas. Libera um
      pouco de GPU/CPU e deixa a interface mais rápida. A opção Padrão volta
      a deixar o Windows decidir.
    #>
    param([bool]$Desempenho)
    $ve = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects'
    if ($Desempenho) {
        Set-Reg $ve 'VisualFXSetting' 3          # 3 = personalizado
        Set-Reg 'HKCU:\Control Panel\Desktop\WindowMetrics' 'MinAnimate' '0' 'String'
        Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'TaskbarAnimations' 0
        Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' 'EnableTransparency' 0
        Set-Reg 'HKCU:\Control Panel\Desktop' 'UserPreferencesMask' ([byte[]](0x90, 0x12, 0x03, 0x80, 0x10, 0x00, 0x00, 0x00)) 'Binary'
        Set-Reg 'HKCU:\Control Panel\Desktop' 'FontSmoothing' '2' 'String'
        Write-Ok 'Efeitos visuais no modo desempenho (faça logoff para aplicar tudo).'
    } else {
        Set-Reg $ve 'VisualFXSetting' 0
        Set-Reg 'HKCU:\Control Panel\Desktop\WindowMetrics' 'MinAnimate' '1' 'String'
        Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'TaskbarAnimations' 1
        Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' 'EnableTransparency' 1
        Set-Reg 'HKCU:\Control Panel\Desktop' 'UserPreferencesMask' ([byte[]](0x9E, 0x1E, 0x07, 0x80, 0x12, 0x00, 0x00, 0x00)) 'Binary'
        Write-Ok 'Efeitos visuais padrão (faça logoff para aplicar tudo).'
    }
}

function Set-MouseSemAceleracao {
    <#
      "Aumentar precisão do ponteiro" é, na prática, aceleração do mouse: o
      cursor anda mais quando você move rápido. Em jogos de tiro, desligar deixa
      a mira consistente (mesmo movimento = mesmo deslocamento).
    #>
    param([bool]$SemAceleracao)
    $m = 'HKCU:\Control Panel\Mouse'
    if ($SemAceleracao) { $v = @('0', '0', '0') } else { $v = @('1', '6', '10') }
    Set-Reg $m 'MouseSpeed' $v[0] 'String'
    Set-Reg $m 'MouseThreshold1' $v[1] 'String'
    Set-Reg $m 'MouseThreshold2' $v[2] 'String'
    Write-Ok "Aceleração do mouse $(if ($SemAceleracao) { 'DESLIGADA' } else { 'LIGADA (padrão)' }). Faça logoff."
}

function Set-PrioridadeJogos {
    <#
      Ajusta o MMCSS (serviço de agendamento multimídia do Windows):
       - SystemResponsiveness 10: reserva só 10% da CPU para tarefas de fundo
         (padrão 20%).
       - NetworkThrottlingIndex: desliga o limite de pacotes de rede que o
         Windows aplica durante reprodução de mídia.
       - Tarefa "Games": prioridade alta de CPU e GPU para jogos.
    #>
    param([bool]$Aplicar)
    $mm = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'
    if ($Aplicar) {
        Set-Reg $mm 'SystemResponsiveness' 10
        Set-Reg $mm 'NetworkThrottlingIndex' 0xffffffff
        Set-Reg "$mm\Tasks\Games" 'GPU Priority' 8
        Set-Reg "$mm\Tasks\Games" 'Priority' 6
        Set-Reg "$mm\Tasks\Games" 'Scheduling Category' 'High' 'String'
        Set-Reg "$mm\Tasks\Games" 'SFIO Priority' 'High' 'String'
        Write-Ok 'Prioridade para jogos aplicada.'
    } else {
        Set-Reg $mm 'SystemResponsiveness' 20
        Set-Reg $mm 'NetworkThrottlingIndex' 10
        Set-Reg "$mm\Tasks\Games" 'GPU Priority' 8
        Set-Reg "$mm\Tasks\Games" 'Priority' 2
        Set-Reg "$mm\Tasks\Games" 'Scheduling Category' 'Medium' 'String'
        Set-Reg "$mm\Tasks\Games" 'SFIO Priority' 'Normal' 'String'
        Write-Ok 'Valores padrão do Windows restaurados.'
    }
}

function Menu-Desempenho {
    Show-Menu 'DESEMPENHO PARA JOGOS' @(
        (Opcao '1'  'Plano de energia: Desempenho Máximo'      (Get-Explicacao Set-PlanoEnergia) { Set-PlanoEnergia $true })
        (Opcao '2'  'Plano de energia: Equilibrado (padrão)'   (Get-Explicacao Set-PlanoEnergia) { Set-PlanoEnergia $false })
        (Opcao '3'  'Hibernação: DESLIGAR'                     (Get-Explicacao Set-Hibernacao) { Set-Hibernacao $false })
        (Opcao '4'  'Hibernação: LIGAR'                        (Get-Explicacao Set-Hibernacao) { Set-Hibernacao $true })
        (Opcao '5'  'Arquivo de paginação (memória virtual)'   (Get-Explicacao Set-ArquivoPaginacao) { Set-ArquivoPaginacao })
        (Opcao '6'  'SysMain/Superfetch: DESLIGAR (SSD)'       (Get-Explicacao Set-SysMain) { Set-SysMain $false })
        (Opcao '7'  'SysMain/Superfetch: LIGAR'                (Get-Explicacao Set-SysMain) { Set-SysMain $true })
        (Opcao '8'  'Agendamento de GPU (HAGS): LIGAR'         (Get-Explicacao Set-HAGS) { Set-HAGS $true })
        (Opcao '9'  'Agendamento de GPU (HAGS): DESLIGAR'      (Get-Explicacao Set-HAGS) { Set-HAGS $false })
        (Opcao '10' 'Isolamento de núcleo (VBS): DESLIGAR'     (Get-Explicacao Set-VBS) { if (Confirm-Acao 'Isso reduz a segurança. Continuar?') { Set-VBS $false } })
        (Opcao '11' 'Isolamento de núcleo (VBS): LIGAR'        (Get-Explicacao Set-VBS) { Set-VBS $true })
        (Opcao '12' 'Modo de Jogo ON + gravação OFF'           (Get-Explicacao Set-GameDVR) { Set-GameDVR $true })
        (Opcao '13' 'Reativar gravação de jogos (Game DVR)'    (Get-Explicacao Set-GameDVR) { Set-GameDVR $false })
        (Opcao '14' 'Efeitos visuais: modo desempenho'         (Get-Explicacao Set-EfeitosVisuais) { Set-EfeitosVisuais $true })
        (Opcao '15' 'Efeitos visuais: padrão'                  (Get-Explicacao Set-EfeitosVisuais) { Set-EfeitosVisuais $false })
        (Opcao '16' 'Mouse: SEM aceleração'                    (Get-Explicacao Set-MouseSemAceleracao) { Set-MouseSemAceleracao $true })
        (Opcao '17' 'Mouse: com aceleração (padrão)'           (Get-Explicacao Set-MouseSemAceleracao) { Set-MouseSemAceleracao $false })
        (Opcao '18' 'Prioridade de CPU/GPU para jogos: APLICAR' (Get-Explicacao Set-PrioridadeJogos) { Set-PrioridadeJogos $true })
        (Opcao '19' 'Prioridade de CPU/GPU para jogos: PADRÃO' (Get-Explicacao Set-PrioridadeJogos) { Set-PrioridadeJogos $false })
    )
}

# ============================================================================
#  2) WINDOWS UPDATE
# ============================================================================

function Suspend-WindowsUpdate {
    <#
      Pausa as atualizações por quantos dias você quiser, usando as mesmas
      chaves que o botão "Pausar atualizações" das Configurações usa - só que
      sem o limite de 5 semanas. Para voltar, use "Despausar".
    #>
    param([string]$Dias = '')
    $dias = $Dias
    if (-not $dias) { $dias = Read-Host '  Pausar por quantos dias? (ex.: 30, 365)' }
    if ($dias -notmatch '^\d+$') { Write-Aviso 'Número inválido.'; return }
    $agora = (Get-Date).ToUniversalTime()
    $fim = $agora.AddDays([int]$dias)
    $ux = 'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'
    $ini = $agora.ToString('yyyy-MM-ddTHH:mm:ssZ'); $fimTxt = $fim.ToString('yyyy-MM-ddTHH:mm:ssZ')
    foreach ($n in 'PauseFeatureUpdatesStartTime', 'PauseQualityUpdatesStartTime', 'PauseUpdatesStartTime') { Set-Reg $ux $n $ini 'String' }
    foreach ($n in 'PauseFeatureUpdatesEndTime', 'PauseQualityUpdatesEndTime', 'PauseUpdatesExpiryTime') { Set-Reg $ux $n $fimTxt 'String' }
    Write-Ok "Atualizações pausadas até $($fim.ToLocalTime().ToString('dd/MM/yyyy'))."
}

function Resume-WindowsUpdate {
    <# Remove a pausa: o Windows volta a procurar atualizações normalmente. #>
    $ux = 'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'
    foreach ($n in 'PauseFeatureUpdatesStartTime', 'PauseQualityUpdatesStartTime', 'PauseUpdatesStartTime',
                   'PauseFeatureUpdatesEndTime', 'PauseQualityUpdatesEndTime', 'PauseUpdatesExpiryTime') { Remove-RegValor $ux $n }
    Write-Ok 'Atualizações despausadas.'
}

function Set-ServicoUpdate {
    <#
      Desliga/religa completamente o Windows Update (serviços wuauserv, UsoSvc
      e WaaSMedicSvc - este último é o que "conserta" o Update quando você o
      desliga). ATENÇÃO: sem updates você não recebe correções de segurança.
      Na ISO nível Extremo o Update já vem desligado e NÃO deve ser religado
      (a pasta WinSxS reduzida faz as atualizações falharem).
    #>
    param([bool]$Ligar)
    if ($Ligar -and $Versao -and $Versao.Nivel -eq 'Extremo') {
        Write-Aviso 'Esta é a ISO Extremo: o Windows Update não funciona nela (WinSxS reduzido).'
        if (-not (Confirm-Acao 'Religar mesmo assim?')) { return }
    }
    if ($Ligar) {
        Set-InicioServico 'wuauserv' 3; Set-InicioServico 'UsoSvc' 2; Set-InicioServico 'WaaSMedicSvc' 3
        Remove-RegValor 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU' 'NoAutoUpdate'
    } else {
        Set-InicioServico 'wuauserv' 4; Set-InicioServico 'UsoSvc' 4; Set-InicioServico 'WaaSMedicSvc' 4
        Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU' 'NoAutoUpdate' 1
    }
}

function Set-DriversPeloUpdate {
    <#
      Impede (ou permite) que o Windows Update troque seus drivers sozinho.
      Útil para jogos: evita que ele substitua o driver de vídeo que você
      instalou pelo site da NVIDIA/AMD/Intel por uma versão antiga.
    #>
    param([bool]$Permitir)
    $p = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'
    if ($Permitir) { Remove-RegValor $p 'ExcludeWUDriversInQualityUpdate'; Write-Ok 'Drivers pelo Windows Update permitidos.' }
    else { Set-Reg $p 'ExcludeWUDriversInQualityUpdate' 1; Write-Ok 'Windows Update não vai mais trocar drivers.' }
}

function Menu-Update {
    Show-Menu 'WINDOWS UPDATE' @(
        (Opcao '1' 'Pausar atualizações por N dias'           (Get-Explicacao Suspend-WindowsUpdate) { Suspend-WindowsUpdate })
        (Opcao '2' 'Despausar atualizações'                   (Get-Explicacao Resume-WindowsUpdate) { Resume-WindowsUpdate })
        (Opcao '3' 'DESLIGAR o Windows Update (serviços)'     (Get-Explicacao Set-ServicoUpdate) { if (Confirm-Acao) { Set-ServicoUpdate $false } })
        (Opcao '4' 'RELIGAR o Windows Update (serviços)'      (Get-Explicacao Set-ServicoUpdate) { Set-ServicoUpdate $true })
        (Opcao '5' 'Não deixar o Update trocar drivers'       (Get-Explicacao Set-DriversPeloUpdate) { Set-DriversPeloUpdate $false })
        (Opcao '6' 'Deixar o Update instalar drivers'         (Get-Explicacao Set-DriversPeloUpdate) { Set-DriversPeloUpdate $true })
    )
}

# ============================================================================
#  3) WINDOWS DEFENDER / SEGURANÇA
# ============================================================================

function Show-StatusDefender {
    <# Mostra se o Defender existe, se a proteção em tempo real está ligada e a data das definições. #>
    if (-not (Test-TemDefender)) {
        Write-Aviso 'O Windows Defender NÃO está instalado (ISO SemDefender).'
        Write-Txt 'Recomendação: não baixe arquivos de origem duvidosa e mantenha backups.'
        return
    }
    $s = Get-MpComputerStatus
    Write-Txt "Antivírus ligado ............: $($s.AntivirusEnabled)"
    Write-Txt "Proteção em tempo real ......: $($s.RealTimeProtectionEnabled)"
    Write-Txt "Proteção contra adulteração .: $($s.IsTamperProtected)"
    Write-Txt "Definições de vírus de ......: $($s.AntivirusSignatureLastUpdated)"
}

function Set-TempoRealDefender {
    <#
      Liga/desliga a proteção em tempo real do Defender. Para DESLIGAR, primeiro
      desative manualmente a "Proteção contra adulterações" em:
      Segurança do Windows > Proteção contra vírus e ameaças > Gerenciar
      configurações. (É uma trava da Microsoft que scripts não podem burlar.)
      O Windows pode religar a proteção sozinho depois de um tempo.
    #>
    param([bool]$Ligar)
    if (-not (Test-TemDefender)) { Write-Aviso 'Defender não instalado.'; return }
    Set-MpPreference -DisableRealtimeMonitoring (-not $Ligar)
    $agora = (Get-MpComputerStatus).RealTimeProtectionEnabled
    if ($agora -eq $Ligar) { Write-Ok "Proteção em tempo real: $agora" }
    else { Write-Aviso 'Não mudou. Desligue a "Proteção contra adulterações" e tente de novo.' }
}

function Update-DefinicoesDefender {
    <#
      Baixa as definições de vírus mais novas DIRETO dos servidores do Defender
      (MMPC), sem depender do Windows Update. Funciona até na ISO Extremo.
    #>
    if (-not (Test-TemDefender)) { Write-Aviso 'Defender não instalado.'; return }
    $mp = "$env:ProgramFiles\Windows Defender\MpCmdRun.exe"
    & $mp -SignatureUpdate -MMPC
    Write-Ok "Definições: $((Get-MpComputerStatus).AntivirusSignatureLastUpdated)"
}

function Start-VerificacaoRapida {
    <# Faz uma verificação rápida de vírus nos locais mais comuns. #>
    if (-not (Test-TemDefender)) { Write-Aviso 'Defender não instalado.'; return }
    Write-Txt 'Verificando... (pode levar alguns minutos)'
    Start-MpScan -ScanType QuickScan
    Write-Ok 'Verificação concluída. Veja o resultado em Segurança do Windows.'
}

function Add-ExclusaoDefender {
    <#
      Adiciona uma pasta às exclusões do Defender (ex.: C:\Jogos ou a
      biblioteca da Steam). O Defender para de escanear cada arquivo do jogo
      ao carregar, o que reduz engasgos e o tempo de loading.
      Só exclua pastas de jogos que você instalou de lojas oficiais.
    #>
    param([string]$Pasta = '')
    if (-not (Test-TemDefender)) { Write-Aviso 'Defender não instalado.'; return }
    $pasta = $Pasta
    if (-not $pasta) { $pasta = Read-Host '  Caminho da pasta (ex.: D:\SteamLibrary)' }
    if (-not (Test-Path $pasta)) { Write-Aviso 'Pasta não existe.'; return }
    Add-MpPreference -ExclusionPath $pasta
    Write-Ok "Pasta excluída da verificação: $pasta"
    Write-Txt "Exclusões atuais: $((Get-MpPreference).ExclusionPath -join '; ')"
}

function Set-SmartScreen {
    <#
      SmartScreen avisa antes de abrir programas baixados desconhecidos.
      Desligar remove o aviso "O Windows protegeu o computador".
      Recomendamos deixar LIGADO, principalmente na ISO sem Defender.
    #>
    param([bool]$Ligar)
    if ($Ligar) {
        Remove-RegValor 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' 'EnableSmartScreen'
        Set-Reg 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer' 'SmartScreenEnabled' 'Warn' 'String'
        Write-Ok 'SmartScreen ligado.'
    } else {
        Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' 'EnableSmartScreen' 0
        Set-Reg 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer' 'SmartScreenEnabled' 'Off' 'String'
        Write-Ok 'SmartScreen desligado.'
    }
}

function Menu-Defender {
    Show-Menu 'WINDOWS DEFENDER / SEGURANÇA' @(
        (Opcao '1' 'Ver status do Defender'                   (Get-Explicacao Show-StatusDefender) { Show-StatusDefender })
        (Opcao '2' 'Proteção em tempo real: DESLIGAR'         (Get-Explicacao Set-TempoRealDefender) { Set-TempoRealDefender $false })
        (Opcao '3' 'Proteção em tempo real: LIGAR'            (Get-Explicacao Set-TempoRealDefender) { Set-TempoRealDefender $true })
        (Opcao '4' 'Atualizar definições de vírus'            (Get-Explicacao Update-DefinicoesDefender) { Update-DefinicoesDefender })
        (Opcao '5' 'Verificação rápida'                       (Get-Explicacao Start-VerificacaoRapida) { Start-VerificacaoRapida })
        (Opcao '6' 'Excluir pasta de jogos da verificação'    (Get-Explicacao Add-ExclusaoDefender) { Add-ExclusaoDefender })
        (Opcao '7' 'SmartScreen: LIGAR'                       (Get-Explicacao Set-SmartScreen) { Set-SmartScreen $true })
        (Opcao '8' 'SmartScreen: DESLIGAR'                    (Get-Explicacao Set-SmartScreen) { Set-SmartScreen $false })
    )
}

# ============================================================================
#  4) PRIVACIDADE
# ============================================================================

function Set-Telemetria {
    <#
      Reduz ao mínimo o envio de dados de diagnóstico para a Microsoft:
      política AllowTelemetry=0, serviços DiagTrack e dmwappushservice
      desativados, ID de anúncio desligado, sem pedidos de feedback.
      "Padrão" desfaz tudo isso.
    #>
    param([bool]$Minima)
    $dc = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'
    if ($Minima) {
        Set-Reg $dc 'AllowTelemetry' 0
        Set-Reg $dc 'DoNotShowFeedbackNotifications' 1
        Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo' 'Enabled' 0
        Set-Reg 'HKCU:\Software\Microsoft\Siuf\Rules' 'NumberOfSIUFInPeriod' 0
        Set-InicioServico 'DiagTrack' 4
        Set-InicioServico 'dmwappushservice' 4
    } else {
        Remove-RegValor $dc 'AllowTelemetry'
        Remove-RegValor $dc 'DoNotShowFeedbackNotifications'
        Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo' 'Enabled' 1
        Set-InicioServico 'DiagTrack' 2
        Set-InicioServico 'dmwappushservice' 3
    }
    Write-Ok "Telemetria: $(if ($Minima) { 'mínima' } else { 'padrão' })."
}

function Set-CopilotRecall {
    <#
      Desliga (ou religa) o Copilot e o Recall (recurso que tira "fotos" da tela
      para busca por IA) por política do sistema. Também esconde o botão do
      Copilot da barra de tarefas.
    #>
    param([bool]$Desligar)
    $v = $(if ($Desligar) { 1 } else { 0 })
    Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot' 'TurnOffWindowsCopilot' $v
    Set-Reg 'HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot' 'TurnOffWindowsCopilot' $v
    Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' 'DisableAIDataAnalysis' $v
    Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' 'AllowRecallEnablement' $(1 - $v)
    Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'ShowCopilotButton' $(1 - $v)
    Write-Ok "Copilot/Recall $(if ($Desligar) { 'desligados' } else { 'liberados' })."
}

function Set-Sugestoes {
    <#
      Desliga dicas, "sugestões" no menu Iniciar, apps instalados sozinhos e
      propagandas da tela de bloqueio e das Configurações.
    #>
    param([bool]$Desligar)
    $cdm = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
    $v = $(if ($Desligar) { 0 } else { 1 })
    foreach ($n in 'ContentDeliveryAllowed', 'SilentInstalledAppsEnabled', 'SystemPaneSuggestionsEnabled', 'SoftLandingEnabled',
                   'SubscribedContentEnabled', 'SubscribedContent-338388Enabled', 'SubscribedContent-338389Enabled',
                   'SubscribedContent-353694Enabled', 'SubscribedContent-353696Enabled', 'RotatingLockScreenOverlayEnabled') {
        Set-Reg $cdm $n $v
    }
    Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'Start_IrisRecommendations' $v
    Write-Ok "Sugestões e anúncios $(if ($Desligar) { 'desligados' } else { 'ligados' })."
}

function Set-BingPesquisa {
    <# Tira (ou devolve) os resultados da internet/Bing da pesquisa do menu Iniciar. #>
    param([bool]$Desligar)
    $v = $(if ($Desligar) { 1 } else { 0 })
    Set-Reg 'HKCU:\Software\Policies\Microsoft\Windows\Explorer' 'DisableSearchBoxSuggestions' $v
    Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search' 'BingSearchEnabled' $(1 - $v)
    Write-Ok "Pesquisa na web $(if ($Desligar) { 'desligada' } else { 'ligada' }). Reinicie o Explorer ou faça logoff."
}

function Menu-Privacidade {
    Show-Menu 'PRIVACIDADE' @(
        (Opcao '1' 'Telemetria: MÍNIMA'                       (Get-Explicacao Set-Telemetria) { Set-Telemetria $true })
        (Opcao '2' 'Telemetria: padrão'                       (Get-Explicacao Set-Telemetria) { Set-Telemetria $false })
        (Opcao '3' 'Copilot e Recall: DESLIGAR'               (Get-Explicacao Set-CopilotRecall) { Set-CopilotRecall $true })
        (Opcao '4' 'Copilot e Recall: liberar'                (Get-Explicacao Set-CopilotRecall) { Set-CopilotRecall $false })
        (Opcao '5' 'Sugestões e anúncios: DESLIGAR'           (Get-Explicacao Set-Sugestoes) { Set-Sugestoes $true })
        (Opcao '6' 'Sugestões e anúncios: ligar'              (Get-Explicacao Set-Sugestoes) { Set-Sugestoes $false })
        (Opcao '7' 'Bing na pesquisa do Iniciar: DESLIGAR'    (Get-Explicacao Set-BingPesquisa) { Set-BingPesquisa $true })
        (Opcao '8' 'Bing na pesquisa do Iniciar: ligar'       (Get-Explicacao Set-BingPesquisa) { Set-BingPesquisa $false })
    )
}

# ============================================================================
#  5) LIMPEZA
# ============================================================================

function Get-TamanhoPasta {
    <# Soma o tamanho (em MB) de todos os arquivos de uma pasta. #>
    param([string]$Pasta)
    if (-not (Test-Path $Pasta)) { return 0 }
    $s = (Get-ChildItem $Pasta -Recurse -File -Force -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
    return [math]::Round(($s / 1MB), 1)
}

function Clear-Pasta {
    <# Apaga o CONTEÚDO de uma pasta (não a pasta). Arquivos em uso são pulados. #>
    param([string]$Pasta, [string]$Nome)
    if (-not (Test-Path $Pasta)) { return }
    $antes = Get-TamanhoPasta $Pasta
    Get-ChildItem $Pasta -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
    $depois = Get-TamanhoPasta $Pasta
    Write-Ok ("{0}: {1} MB liberados" -f $Nome, [math]::Round($antes - $depois, 1))
}

function Clear-Temporarios {
    <# Apaga arquivos temporários do usuário e do Windows (%TEMP% e C:\Windows\Temp). #>
    Clear-Pasta $env:TEMP 'Temp do usuário'
    Clear-Pasta "$env:WINDIR\Temp" 'Temp do Windows'
    Clear-Pasta "$env:WINDIR\Prefetch" 'Prefetch'
}

function Clear-CacheUpdate {
    <#
      Apaga os downloads antigos do Windows Update (SoftwareDistribution\Download)
      e o cache da Otimização de Entrega. Para os serviços antes e religa depois.
    #>
    Stop-Service wuauserv, bits, dosvc -Force -ErrorAction SilentlyContinue
    Clear-Pasta "$env:WINDIR\SoftwareDistribution\Download" 'Cache do Windows Update'
    Clear-Pasta "$env:WINDIR\ServiceProfiles\NetworkService\AppData\Local\Microsoft\Windows\DeliveryOptimization\Cache" 'Otimização de Entrega'
    Start-Service bits -ErrorAction SilentlyContinue
}

function Clear-CacheShader {
    <#
      Apaga o cache de shaders do DirectX e dos drivers NVIDIA/AMD. Útil quando
      um jogo começa a dar engasgos ou artefatos depois de atualizar o driver.
      Na primeira vez que abrir cada jogo depois disso, ele recompila os
      shaders (o primeiro carregamento fica mais lento).
    #>
    Clear-Pasta "$env:LOCALAPPDATA\D3DSCache" 'Cache DirectX'
    Clear-Pasta "$env:LOCALAPPDATA\NVIDIA\DXCache" 'Cache NVIDIA DX'
    Clear-Pasta "$env:LOCALAPPDATA\NVIDIA\GLCache" 'Cache NVIDIA GL'
    Clear-Pasta "$env:LOCALAPPDATA\AMD\DxCache" 'Cache AMD DX'
    Clear-Pasta "$env:LOCALAPPDATA\AMD\DxcCache" 'Cache AMD DXC'
    Clear-Pasta "$env:LOCALAPPDATA\AMD\VkCache" 'Cache AMD Vulkan'
}

function Clear-Lixeira {
    <# Esvazia a Lixeira de todas as unidades. Os arquivos não podem ser recuperados depois. #>
    Clear-RecycleBin -Force -ErrorAction SilentlyContinue
    Write-Ok 'Lixeira esvaziada.'
}

function Clear-Componentes {
    <#
      Limpeza oficial de componentes do Windows (DISM /StartComponentCleanup):
      remove versões antigas de arquivos substituídos por atualizações.
      Não funciona (nem é necessário) na ISO Extremo.
    #>
    if ($Versao -and $Versao.Nivel -eq 'Extremo') { Write-Aviso 'Não disponível na ISO Extremo (WinSxS já reduzido).'; return }
    dism.exe /Online /Cleanup-Image /StartComponentCleanup
}

function Menu-Limpeza {
    Show-Menu 'LIMPEZA' @(
        (Opcao '1' 'Arquivos temporários'                     (Get-Explicacao Clear-Temporarios) { Clear-Temporarios })
        (Opcao '2' 'Cache do Windows Update'                  (Get-Explicacao Clear-CacheUpdate) { Clear-CacheUpdate })
        (Opcao '3' 'Cache de shaders (DirectX/NVIDIA/AMD)'    (Get-Explicacao Clear-CacheShader) { Clear-CacheShader })
        (Opcao '4' 'Esvaziar a Lixeira'                       (Get-Explicacao Clear-Lixeira) { if (Confirm-Acao) { Clear-Lixeira } })
        (Opcao '5' 'Limpeza de componentes (DISM)'            (Get-Explicacao Clear-Componentes) { Clear-Componentes })
        (Opcao '6' 'TUDO (1 + 2 + 3)'                         'Executa as opções 1, 2 e 3 em sequência.' { Clear-Temporarios; Clear-CacheUpdate; Clear-CacheShader })
    )
}

# ============================================================================
#  6) APARÊNCIA E EXPLORER
# ============================================================================

function Set-MenuContextoClassico {
    <#
      Windows 11 esconde metade do menu do botão direito atrás de "Mostrar mais
      opções". Esta opção traz de volta o menu clássico completo (do Windows 10).
    #>
    param([bool]$Classico)
    $k = 'HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}'
    if ($Classico) { Set-Reg "$k\InprocServer32" '(default)' '' 'String' }
    else { Remove-Item $k -Recurse -Force -ErrorAction SilentlyContinue }
    Restart-Explorer
    Write-Ok "Menu de contexto $(if ($Classico) { 'clássico' } else { 'do Windows 11' })."
}

function Set-TemaEscuro {
    <# Muda o tema do Windows e dos aplicativos entre escuro e claro. #>
    param([bool]$Escuro)
    $p = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'
    $v = $(if ($Escuro) { 0 } else { 1 })
    Set-Reg $p 'AppsUseLightTheme' $v
    Set-Reg $p 'SystemUsesLightTheme' $v
    Restart-Explorer
    Write-Ok "Tema $(if ($Escuro) { 'escuro' } else { 'claro' })."
}

function Set-BarraEsquerda {
    <# Alinha os ícones da barra de tarefas à esquerda (como no Windows 10) ou no centro. #>
    param([bool]$Esquerda)
    Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'TaskbarAl' $(if ($Esquerda) { 0 } else { 1 })
    Write-Ok "Barra de tarefas $(if ($Esquerda) { 'à esquerda' } else { 'centralizada' })."
}

function Set-ExplorerUtil {
    <#
      Ajustes práticos do Explorador de Arquivos:
       - mostra extensões (.exe, .txt...) - evita cair em arquivo disfarçado;
       - mostra arquivos ocultos;
       - abre em "Este Computador" em vez de "Início";
       - esconde a pesquisa e a Visão de Tarefas da barra.
      (O botão de Widgets é protegido pela Microsoft no Windows 11 24H2+ e
      não pode ser escondido por script; no Robin Bug OS ele já não existe.)
    #>
    param([bool]$Aplicar)
    $a = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
    if ($Aplicar) {
        Set-Reg $a 'HideFileExt' 0; Set-Reg $a 'Hidden' 1; Set-Reg $a 'LaunchTo' 1
        Set-Reg $a 'ShowTaskViewButton' 0
        Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search' 'SearchboxTaskbarMode' 0
    } else {
        Set-Reg $a 'HideFileExt' 1; Set-Reg $a 'Hidden' 2; Set-Reg $a 'LaunchTo' 2
        Set-Reg $a 'ShowTaskViewButton' 1
        Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search' 'SearchboxTaskbarMode' 1
    }
    Restart-Explorer
    Write-Ok "Ajustes do Explorer $(if ($Aplicar) { 'aplicados' } else { 'revertidos' })."
}

function Set-MenuIniciarClassico {
    <#
      Menu Iniciar clássico estilo Windows 7 (Open-Shell, gratuito e de código
      aberto). No Robin Bug OS ele já vem instalado e ligado, com tema escuro
      e o botão Iniciar com o rosto do Bug.
       LIGAR   : instala se faltar (pelo instalador oficial guardado em
                 C:\RobinBug\recursos ou pelo winget) e ativa para você.
       DESLIGAR: fecha o Open-Shell e não abre mais no login. Volta o menu
                 Iniciar normal do Windows 11. Nada é desinstalado.
    #>
    param([bool]$Ligar)
    $exe = "$env:ProgramFiles\Open-Shell\StartMenu.exe"
    $cfg = 'HKCU:\Software\OpenShell\StartMenu\Settings'
    if ($Ligar) {
        if (-not (Test-Path $exe)) {
            $setup = Join-Path $PastaToolbox 'recursos\OpenShellSetup.exe'
            Write-Txt 'Instalando o Open-Shell...'
            if (Test-Path $setup) { Start-Process $setup -ArgumentList '/qn', 'ADDLOCAL=StartMenu' -Wait }
            else { winget install --id Open-Shell.Open-Shell-Menu -e --accept-package-agreements --accept-source-agreements --silent }
        }
        if (-not (Test-Path $exe)) { Write-Erro 'Não consegui instalar o Open-Shell.'; return }
        Set-Reg $cfg 'MenuStyle' 'Win7' 'String'
        Set-Reg $cfg 'SkinW7' 'Midnight' 'String'
        $botao = Join-Path $PastaToolbox 'recursos\botao-iniciar.png'
        if (Test-Path $botao) {
            Set-Reg $cfg 'StartButtonType' 'CustomButton' 'String'
            Set-Reg $cfg 'StartButtonPath' $botao 'String'
        }
        Set-Reg $cfg 'EnableStartButton' 1
        Set-Reg $cfg 'ShowedStyle2' 1
        Set-Reg $cfg 'AutoStart' 1
        Start-Process $exe
        Write-Ok 'Menu Iniciar clássico (Windows 7) ligado.'
    } else {
        if (Test-Path $exe) { Start-Process $exe -ArgumentList '-exit' -Wait }
        Set-Reg $cfg 'AutoStart' 0
        Write-Ok 'Menu Iniciar do Windows 11 de volta. (Para religar: opção 9 deste menu.)'
    }
}

function Set-PapelDeParedeBug {
    <#
      Volta o visual do Robin Bug OS: tema escuro, cor vermelha e os papéis de
      parede do Bug trocando sozinhos a cada 10 minutos. Útil se você mudou
      o fundo e quer o Bug de volta.
    #>
    $tema = "$env:WINDIR\Resources\Themes\robinbug.theme"
    if (-not (Test-Path $tema)) { Write-Erro 'Tema do Robin Bug não encontrado.'; return }
    Start-Process $tema
    Start-Sleep -Seconds 3
    Get-Process SystemSettings -ErrorAction SilentlyContinue | Stop-Process -Force
    # Ícones das pastas do usuário (Documentos, Downloads...), C:\Jogos no Acesso rápido.
    $script = Join-Path $PSScriptRoot 'tema-usuario.ps1'
    if (Test-Path $script) { & $script }
    Write-Ok 'Tema dark do Bug aplicado: papéis de parede, ponteiros do mouse e ícones.'
}

function Undo-TemaBug {
    <#
      Desfaz o tema dark do Bug: volta os ponteiros do mouse padrão do
      Windows, os ícones originais das pastas do usuário e os nomes
      "Este Computador" e "Lixeira". (O modo escuro continua.)
    #>
    $c = 'HKCU:\Control Panel\Cursors'
    foreach ($n in 'Arrow', 'Help', 'AppStarting', 'Wait', 'Crosshair', 'IBeam', 'NWPen', 'No', 'SizeNS', 'SizeWE',
                   'SizeNWSE', 'SizeNESW', 'SizeAll', 'UpArrow', 'Hand', 'Pin', 'Person') {
        Set-ItemProperty $c $n '' -ErrorAction SilentlyContinue
    }
    Set-ItemProperty $c '(default)' 'Windows Default' -ErrorAction SilentlyContinue
    # Avisa o Windows para recarregar os ponteiros (SPI_SETCURSORS = 0x57).
    Add-Type -Namespace RB -Name Spi -MemberDefinition '[DllImport("user32.dll")] public static extern bool SystemParametersInfo(int a, int b, System.IntPtr c, int d);' -ErrorAction SilentlyContinue
    [RB.Spi]::SystemParametersInfo(0x57, 0, [IntPtr]::Zero, 3) | Out-Null
    foreach ($id in '{20D04FE0-3AEA-1069-A2D8-08002B30309D}', '{645FF040-5081-101B-9F08-00AA002F954E}') {
        Remove-Item "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\CLSID\$id" -Recurse -Force -ErrorAction SilentlyContinue
    }
    $script = Join-Path $PSScriptRoot 'tema-usuario.ps1'
    if (Test-Path $script) { & $script -Desfazer }
    Write-Ok 'Ponteiros, ícones das pastas e nomes voltaram ao padrão. (Os ícones de TODAS as pastas voltam com a opção 14.)'
}

function Set-IconesPastasBug {
    <#
      Liga ou desliga o ícone do Bug em TODAS as pastas do Windows (registro
      "Shell Icons", vale para o PC inteiro) e no disco C:.
    #>
    param([bool]$Ligar)
    $si = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\Shell Icons'
    $dr = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\DriveIcons\C'
    $ico = "$env:WINDIR\Resources\Themes\RobinBug"
    if ($Ligar) {
        New-Item $si -Force | Out-Null; New-Item "$dr\DefaultIcon" -Force | Out-Null
        Set-ItemProperty $si '3' "$ico\pasta.ico,0"; Set-ItemProperty $si '4' "$ico\pasta-aberta.ico,0"; Set-ItemProperty $si '8' "$ico\disco.ico,0"
        Set-ItemProperty "$dr\DefaultIcon" '(default)' "$ico\disco.ico,0"
    } else {
        foreach ($v in '3', '4', '8') { Remove-ItemProperty $si $v -ErrorAction SilentlyContinue }
        Remove-Item $dr -Recurse -Force -ErrorAction SilentlyContinue
    }
    Start-Process "$env:WINDIR\System32\ie4uinit.exe" -ArgumentList '-show' -WindowStyle Hidden
    Write-Ok "Ícones do Bug nas pastas: $(if ($Ligar) { 'LIGADOS' } else { 'DESLIGADOS' }). Se algum não mudar, reinicie o Explorador ou o PC."
}

function Show-Canais {
    <#
      Mostra os canais oficiais do Robin Bug (@eusourobinbug) e abre a janela
      com os botões de cada rede. Sem navegador instalado, o clique copia o
      link para você colar depois.
    #>
    Write-Host ''
    Write-Host "  $Assinatura" -ForegroundColor Cyan
    if ($Marca) {
        Write-Host '  Redes:' -ForegroundColor Red
        foreach ($r in $Marca.Redes) { Write-Txt ("  {0,-10} {1}" -f $r.Nome, $(if ($r.Link) { $r.Link } else { $Marca.Arroba })) }
        Write-Host '  Fóruns e comunidades:' -ForegroundColor Red
        foreach ($r in $Marca.Comunidades) { Write-Txt ("  {0,-10} {1}" -f $r.Nome, $(if ($r.Link) { $r.Link } else { $Marca.Arroba })) }
    }
    $bv = Join-Path $PastaToolbox 'boas-vindas.ps1'
    if (Test-Path $bv) {
        Start-Process powershell.exe -ArgumentList "-NoProfile -STA -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$bv`" -SoCanais"
    }
}

function Menu-Aparencia {
    Show-Menu 'APARÊNCIA E EXPLORER' @(
        (Opcao '1' 'Menu do botão direito: CLÁSSICO'          (Get-Explicacao Set-MenuContextoClassico) { Set-MenuContextoClassico $true })
        (Opcao '2' 'Menu do botão direito: Windows 11'        (Get-Explicacao Set-MenuContextoClassico) { Set-MenuContextoClassico $false })
        (Opcao '3' 'Tema ESCURO'                              (Get-Explicacao Set-TemaEscuro) { Set-TemaEscuro $true })
        (Opcao '4' 'Tema claro'                               (Get-Explicacao Set-TemaEscuro) { Set-TemaEscuro $false })
        (Opcao '5' 'Barra de tarefas à ESQUERDA'              (Get-Explicacao Set-BarraEsquerda) { Set-BarraEsquerda $true })
        (Opcao '6' 'Barra de tarefas no centro'               (Get-Explicacao Set-BarraEsquerda) { Set-BarraEsquerda $false })
        (Opcao '7' 'Explorer prático (extensões, ocultos...)' (Get-Explicacao Set-ExplorerUtil) { Set-ExplorerUtil $true })
        (Opcao '8' 'Explorer padrão'                          (Get-Explicacao Set-ExplorerUtil) { Set-ExplorerUtil $false })
        (Opcao '9' 'Menu Iniciar CLÁSSICO (Windows 7): ligar' (Get-Explicacao Set-MenuIniciarClassico) { Set-MenuIniciarClassico $true })
        (Opcao '10' 'Menu Iniciar do Windows 11: voltar'      (Get-Explicacao Set-MenuIniciarClassico) { Set-MenuIniciarClassico $false })
        (Opcao '11' 'Tema dark do Bug (fundo, mouse, ícones)'  (Get-Explicacao Set-PapelDeParedeBug) { Set-PapelDeParedeBug })
        (Opcao '12' 'Tema dark do Bug: desfazer'               (Get-Explicacao Undo-TemaBug) { Undo-TemaBug })
        (Opcao '13' 'Ícone do Bug em todas as pastas: LIGAR'   (Get-Explicacao Set-IconesPastasBug) { Set-IconesPastasBug $true })
        (Opcao '14' 'Ícone do Bug em todas as pastas: DESLIGAR' (Get-Explicacao Set-IconesPastasBug) { Set-IconesPastasBug $false })
    )
}

# ============================================================================
#  7) INSTALAR PROGRAMAS (winget)
#  O winget é o gerenciador de pacotes oficial da Microsoft. Ele baixa os
#  instaladores direto dos sites oficiais (Valve, Epic, Mozilla...) e confere
#  o hash SHA-256 de cada um. Assim não precisa de navegador.
# ============================================================================

# Catálogo: Nome que aparece | ID no winget | categoria
$Catalogo = @(
    @{ Cat = 'Runtimes (jogos precisam)'; Nome = 'Visual C++ 2015-2022 x64';   Id = 'Microsoft.VCRedist.2015+.x64' }
    @{ Cat = 'Runtimes (jogos precisam)'; Nome = 'Visual C++ 2015-2022 x86';   Id = 'Microsoft.VCRedist.2015+.x86' }
    @{ Cat = 'Runtimes (jogos precisam)'; Nome = 'Visual C++ 2013 x64';        Id = 'Microsoft.VCRedist.2013.x64' }
    @{ Cat = 'Runtimes (jogos precisam)'; Nome = 'Visual C++ 2013 x86';        Id = 'Microsoft.VCRedist.2013.x86' }
    @{ Cat = 'Runtimes (jogos precisam)'; Nome = 'Visual C++ 2012 x64';        Id = 'Microsoft.VCRedist.2012.x64' }
    @{ Cat = 'Runtimes (jogos precisam)'; Nome = 'Visual C++ 2012 x86';        Id = 'Microsoft.VCRedist.2012.x86' }
    @{ Cat = 'Runtimes (jogos precisam)'; Nome = 'Visual C++ 2010 x64';        Id = 'Microsoft.VCRedist.2010.x64' }
    @{ Cat = 'Runtimes (jogos precisam)'; Nome = 'Visual C++ 2010 x86';        Id = 'Microsoft.VCRedist.2010.x86' }
    @{ Cat = 'Runtimes (jogos precisam)'; Nome = 'Visual C++ 2008 x64';        Id = 'Microsoft.VCRedist.2008.x64' }
    @{ Cat = 'Runtimes (jogos precisam)'; Nome = 'Visual C++ 2008 x86';        Id = 'Microsoft.VCRedist.2008.x86' }
    @{ Cat = 'Runtimes (jogos precisam)'; Nome = 'Visual C++ 2005 x64';        Id = 'Microsoft.VCRedist.2005.x64' }
    @{ Cat = 'Runtimes (jogos precisam)'; Nome = 'Visual C++ 2005 x86';        Id = 'Microsoft.VCRedist.2005.x86' }
    @{ Cat = 'Runtimes (jogos precisam)'; Nome = 'DirectX (runtime de jun/2010)'; Id = 'Microsoft.DirectX' }
    @{ Cat = 'Runtimes (jogos precisam)'; Nome = '.NET Desktop Runtime 8';     Id = 'Microsoft.DotNet.DesktopRuntime.8' }
    @{ Cat = 'Runtimes (jogos precisam)'; Nome = '.NET Desktop Runtime 9';     Id = 'Microsoft.DotNet.DesktopRuntime.9' }
    @{ Cat = 'Runtimes (jogos precisam)'; Nome = 'XNA Framework 4.0';          Id = 'Microsoft.XNARedist' }
    @{ Cat = 'Runtimes (jogos precisam)'; Nome = 'WebView2 (launchers usam)';  Id = 'Microsoft.EdgeWebView2Runtime' }
    @{ Cat = 'Lojas de jogos';            Nome = 'Steam';                      Id = 'Valve.Steam' }
    @{ Cat = 'Lojas de jogos';            Nome = 'Epic Games Launcher';        Id = 'EpicGames.EpicGamesLauncher' }
    @{ Cat = 'Lojas de jogos';            Nome = 'EA app';                     Id = 'ElectronicArts.EADesktop' }
    @{ Cat = 'Lojas de jogos';            Nome = 'Ubisoft Connect';            Id = 'Ubisoft.Connect' }
    @{ Cat = 'Lojas de jogos';            Nome = 'GOG Galaxy';                 Id = 'GOG.Galaxy' }
    @{ Cat = 'Lojas de jogos';            Nome = 'Battle.net';                 Id = 'Blizzard.BattleNet' }
    @{ Cat = 'Lojas de jogos';            Nome = 'Amazon Games';               Id = 'Amazon.Games' }
    @{ Cat = 'Lojas de jogos';            Nome = 'Minecraft Launcher';         Id = 'Mojang.MinecraftLauncher' }
    @{ Cat = 'Organizar a biblioteca';    Nome = 'Playnite (todas as lojas num lugar)'; Id = 'Playnite.Playnite' }
    @{ Cat = 'Organizar a biblioteca';    Nome = 'Heroic (Epic/GOG/Amazon leve)';       Id = 'HeroicGamesLauncher.HeroicGamesLauncher' }
    @{ Cat = 'FPS, temperatura e desempenho'; Nome = 'RivaTuner (FPS na tela / limitar FPS)'; Id = 'Guru3D.RTSS' }
    @{ Cat = 'FPS, temperatura e desempenho'; Nome = 'GPU-Z';                  Id = 'TechPowerUp.GPU-Z' }
    @{ Cat = 'FPS, temperatura e desempenho'; Nome = 'CrystalDiskInfo (saúde do SSD/HD)'; Id = 'CrystalDewWorld.CrystalDiskInfo' }
    @{ Cat = 'FPS, temperatura e desempenho'; Nome = 'Process Lasso (prioridade automática)'; Id = 'BitSum.ProcessLasso' }
    @{ Cat = 'Controles e jogar à distância'; Nome = 'DS4Windows (controle PS4/PS5)'; Id = 'Ryochan7.DS4Windows' }
    @{ Cat = 'Controles e jogar à distância'; Nome = 'Parsec (jogar com amigo pela internet)'; Id = 'Parsec.Parsec' }
    @{ Cat = 'Controles e jogar à distância'; Nome = 'Moonlight (jogar o PC na TV/celular)'; Id = 'MoonlightGameStreamingProject.Moonlight' }
    @{ Cat = 'Emuladores';                Nome = 'RetroArch (vários consoles)'; Id = 'Libretro.RetroArch' }
    @{ Cat = 'Emuladores';                Nome = 'PCSX2 (PlayStation 2)';      Id = 'PCSX2Team.PCSX2' }
    @{ Cat = 'Emuladores';                Nome = 'Dolphin (GameCube/Wii)';     Id = 'DolphinEmulator.Dolphin' }
    @{ Cat = 'Emuladores';                Nome = 'PPSSPP (PSP)';               Id = 'PPSSPPTeam.PPSSPP' }
    @{ Cat = 'Gravar, falar e compartilhar'; Nome = 'ShareX (print e clipes)'; Id = 'ShareX.ShareX' }
    @{ Cat = 'Gravar, falar e compartilhar'; Nome = 'TeamSpeak';               Id = 'TeamSpeakSystems.TeamSpeakClient' }
    @{ Cat = 'Gravar, falar e compartilhar'; Nome = 'Discord';                    Id = 'Discord.Discord' }
    @{ Cat = 'Utilitários';               Nome = '7-Zip';                      Id = '7zip.7zip' }
    @{ Cat = 'FPS, temperatura e desempenho'; Nome = 'MSI Afterburner (FPS/OC)';   Id = 'Guru3D.Afterburner' }
    @{ Cat = 'FPS, temperatura e desempenho'; Nome = 'CPU-Z';                      Id = 'CPUID.CPU-Z' }
    @{ Cat = 'FPS, temperatura e desempenho'; Nome = 'HWiNFO (temperaturas)';      Id = 'REALiX.HWiNFO' }
    @{ Cat = 'Utilitários';               Nome = 'Notepad++';                  Id = 'Notepad++.Notepad++' }
    @{ Cat = 'Utilitários';               Nome = 'Windows Terminal';           Id = 'Microsoft.WindowsTerminal' }
    @{ Cat = 'Para os apps do Bug';       Nome = 'yt-dlp (Salvar vídeo do Robin Bug Browser)'; Id = 'yt-dlp.yt-dlp' }
    @{ Cat = 'Para os apps do Bug';       Nome = 'FFmpeg (vídeo + áudio / MP3 no navegador)';   Id = 'Gyan.FFmpeg' }
    @{ Cat = 'Para os apps do Bug';       Nome = 'VLC (player externo do BugTorrent)';          Id = 'VideoLAN.VLC' }
    @{ Cat = 'Gravar, falar e compartilhar'; Nome = 'OBS Studio (gravar / live)'; Id = 'OBSProject.OBSStudio' }
    @{ Cat = 'Navegadores (se precisar)'; Nome = 'Firefox';                    Id = 'Mozilla.Firefox' }
    @{ Cat = 'Navegadores (se precisar)'; Nome = 'Google Chrome';              Id = 'Google.Chrome' }
    @{ Cat = 'Navegadores (se precisar)'; Nome = 'Brave';                      Id = 'Brave.Brave' }
)

function Test-Winget {
    <# Retorna $true se o comando winget existe neste PC. #>
    return [bool](Get-Command winget.exe -ErrorAction SilentlyContinue)
}

function Install-Winget {
    <#
      Instala o winget, se ele não existir, baixando a versão mais recente
      direto do GitHub OFICIAL da Microsoft (github.com/microsoft/winget-cli).
      Instala também as dependências (VCLibs, UI.Xaml) que vêm no mesmo release.
    #>
    if (Test-Winget) { Write-Ok "winget já instalado: $(winget.exe --version)"; return }
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $tmp = Join-Path $env:TEMP 'robinbug_winget'
    New-Item -ItemType Directory -Force $tmp | Out-Null
    Write-Txt 'Consultando o último release oficial do winget...'
    $rel = Invoke-RestMethod 'https://api.github.com/repos/microsoft/winget-cli/releases/latest' -Headers @{ 'User-Agent' = 'RobinBugToolbox' }
    $bundle = $rel.assets | Where-Object { $_.name -like '*.msixbundle' } | Select-Object -First 1
    $deps = $rel.assets | Where-Object { $_.name -like 'DesktopAppInstaller_Dependencies.zip' } | Select-Object -First 1
    if ($deps) {
        Write-Txt 'Baixando dependências...'
        Invoke-WebRequest $deps.browser_download_url -OutFile "$tmp\deps.zip" -UseBasicParsing
        Expand-Archive "$tmp\deps.zip" "$tmp\deps" -Force
        Get-ChildItem "$tmp\deps" -Recurse -Filter '*.appx' | Where-Object { $_.FullName -match 'x64' } |
            ForEach-Object { Add-AppxPackage -Path $_.FullName -ErrorAction SilentlyContinue }
    }
    Write-Txt "Baixando $($bundle.name)..."
    Invoke-WebRequest $bundle.browser_download_url -OutFile "$tmp\winget.msixbundle" -UseBasicParsing
    Add-AppxPackage -Path "$tmp\winget.msixbundle"
    Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
    if (Test-Winget) { Write-Ok 'winget instalado.' } else { Write-Aviso 'Instalado; feche e abra o Toolbox de novo para usar.' }
}

function Install-Programa {
    <#
      Instala um programa pelo winget, em modo silencioso, aceitando os
      contratos automaticamente. --source winget usa o repositório oficial.
    #>
    param([string]$Id, [string]$Nome)
    Write-Host "  >> Instalando $Nome ($Id)..." -ForegroundColor Cyan
    winget.exe install --id $Id --exact --source winget --silent --accept-package-agreements --accept-source-agreements
    if ($LASTEXITCODE -eq 0) { Write-Ok "$Nome instalado." } else { Write-Aviso "$Nome terminou com código $LASTEXITCODE (pode já estar instalado)." }
}

function Menu-Programas {
    <#
      Mostra o catálogo numerado. Você pode escolher vários de uma vez
      separando por vírgula (ex.: 1,2,18,25) ou digitar R para todos os runtimes.
    #>
    if (-not (Test-Winget)) {
        Write-Aviso 'O winget não está instalado.'
        if (Confirm-Acao 'Instalar o winget agora (do GitHub oficial da Microsoft)?') { Install-Winget }
        if (-not (Test-Winget)) { Read-Host '  Enter para voltar' | Out-Null; return }
    }
    while ($true) {
        Show-Cabecalho
        Write-Host '   INSTALAR PROGRAMAS (winget - fontes oficiais)' -ForegroundColor Cyan
        $cat = ''
        for ($i = 0; $i -lt $Catalogo.Count; $i++) {
            if ($Catalogo[$i].Cat -ne $cat) { $cat = $Catalogo[$i].Cat; Write-Host "   -- $cat" -ForegroundColor DarkCyan }
            Write-Host ("   [{0,2}] {1}" -f ($i + 1), $Catalogo[$i].Nome)
        }
        Write-Host '  ----------------------------------------------------------------------' -ForegroundColor DarkGray
        Write-Host '   R = todos os runtimes   A = atualizar TODOS os programas   B = buscar outro programa' -ForegroundColor DarkGray
        Write-Host '   Vários de uma vez: 1,2,18     0 = voltar' -ForegroundColor DarkGray
        $r = (Read-Host '  Opção').Trim().ToUpper()
        if ($r -eq '0' -or $r -eq '') { return }
        if ($r -eq 'A') { winget.exe upgrade --all --silent --accept-package-agreements --accept-source-agreements; Read-Host '  Enter' | Out-Null; continue }
        if ($r -eq 'B') {
            $termo = Read-Host '  Nome do programa'
            winget.exe search $termo --source winget
            $idEscolhido = Read-Host '  Digite o Id exato para instalar (ou Enter para cancelar)'
            if ($idEscolhido) { Install-Programa $idEscolhido $idEscolhido }
            Read-Host '  Enter' | Out-Null; continue
        }
        $escolhidos = @()
        if ($r -eq 'R') { $escolhidos = $Catalogo | Where-Object { $_.Cat -like 'Runtimes*' } }
        else {
            foreach ($n in ($r -split '[,; ]+')) {
                if ($n -match '^\d+$' -and [int]$n -ge 1 -and [int]$n -le $Catalogo.Count) { $escolhidos += $Catalogo[[int]$n - 1] }
            }
        }
        foreach ($p in $escolhidos) { Install-Programa $p.Id $p.Nome }
        Read-Host "`n  Enter para continuar" | Out-Null
    }
}

# ============================================================================
#  8) MICROSOFT STORE E XBOX
# ============================================================================

function Install-Store {
    <#
      Reinstala a Microsoft Store (removida na ISO). Usa o comando oficial
      "wsreset -i", que baixa a Store dos servidores da Microsoft. Pode levar
      alguns minutos e aparece como notificação quando termina.
      Necessária para Xbox App / Game Pass.
    #>
    Write-Txt 'Reinstalando a Microsoft Store (aguarde alguns minutos)...'
    Start-Process wsreset.exe -ArgumentList '-i' -Wait
    Write-Ok 'Comando enviado. Procure "Microsoft Store" no Iniciar em alguns minutos.'
}

function Install-AppLoja {
    <# Instala um app da Microsoft Store pelo winget (fonte msstore). Precisa da Store instalada. #>
    param([string]$Id, [string]$Nome)
    if (-not (Test-Winget)) { Write-Aviso 'Instale o winget primeiro (menu Instalar programas).'; return }
    Write-Host "  >> Instalando $Nome..." -ForegroundColor Cyan
    winget.exe install --id $Id --source msstore --accept-package-agreements --accept-source-agreements
}

function Menu-Xbox {
    Show-Menu 'MICROSOFT STORE E XBOX' @(
        (Opcao '1' 'Reinstalar a Microsoft Store'             (Get-Explicacao Install-Store) { Install-Store })
        (Opcao '2' 'Xbox App (Game Pass para PC)'             'Instala o app Xbox pela Store. Precisa da Store (opção 1) e de Gaming Services (opção 3).' { Install-AppLoja '9MV0B5HZVK9Z' 'Xbox' })
        (Opcao '3' 'Gaming Services (obrigatório p/ Game Pass)' 'Serviço que instala e gerencia jogos do Game Pass/Xbox no PC.' { Install-AppLoja '9MWPM2CQNLHN' 'Gaming Services' })
        (Opcao '4' 'Xbox Identity Provider (login Xbox)'      'Permite fazer login com a conta Xbox dentro dos jogos (ex.: Forza, Halo, Minecraft).' { Install-AppLoja '9WZDNCRD1HKW' 'Xbox Identity Provider' })
        (Opcao '5' 'Xbox Game Bar (Win+G)'                    'Barra de jogo com FPS, captura de tela e gravação. Removida na ISO por padrão.' { Install-AppLoja '9NZKPSTSNW4P' 'Xbox Game Bar' })
    )
}

# ============================================================================
#  9) SISTEMA
# ============================================================================

function Show-InfoSistema {
    <# Mostra hardware, versão do Windows e o estado dos principais ajustes do Toolbox. #>
    $os = Get-CimInstance Win32_OperatingSystem
    $cpu = (Get-CimInstance Win32_Processor | Select-Object -First 1).Name
    $gpu = (Get-CimInstance Win32_VideoController | ForEach-Object { $_.Name }) -join ' / '
    $ram = [math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB, 1)
    Write-Txt "Windows ..........: $($VersaoWin.Nome)"
    Write-Txt "Versão ...........: $($VersaoWin.Versao)  (build $($VersaoWin.Build))"
    Write-Txt "CPU ..............: $cpu"
    Write-Txt "GPU ..............: $gpu"
    Write-Txt "RAM ..............: $ram GB"
    if ($Versao) { Write-Txt "Robin Bug OS ....: $($Versao.Nivel) / $($Versao.Variante) (criada em $($Versao.Criado))" }
    Write-Host ''
    $hags = Get-RegValor 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'HwSchMode'
    $vbs = (Get-CimInstance -Namespace root\Microsoft\Windows\DeviceGuard -ClassName Win32_DeviceGuard -ErrorAction SilentlyContinue).VirtualizationBasedSecurityStatus
    $plano = (powercfg.exe /getactivescheme) -replace '.*\((.*)\).*', '$1'
    Write-Txt "Plano de energia .: $plano"
    Write-Txt "HAGS .............: $(if ($hags -eq 2) { 'ligado' } else { 'desligado' })"
    Write-Txt "VBS (isolamento) .: $(if ($vbs -eq 2) { 'RODANDO' } else { 'desligado' })"
    Write-Txt "Defender .........: $(if (Test-TemDefender) { 'instalado' } else { 'não instalado' })"
    Write-Txt "Windows Update ...: $((Get-Service wuauserv -ErrorAction SilentlyContinue).StartType)"
    Write-Txt "winget ...........: $(if (Test-Winget) { 'instalado' } else { 'não instalado' })"
}

function New-PontoRestauracao {
    <#
      Cria um ponto de restauração do sistema antes de mexer em algo. Se der
      problema, você volta em: Painel de Controle > Recuperação > Abrir
      Restauração do Sistema. Liga a Proteção do Sistema no C: se estiver desligada.
    #>
    Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction SilentlyContinue
    # O Windows só permite 1 ponto a cada 24 h; esta chave remove o limite.
    Set-Reg 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore' 'SystemRestorePointCreationFrequency' 0
    Checkpoint-Computer -Description "Robin Bug OS $(Get-Date -Format 'dd/MM HH:mm')" -RestorePointType MODIFY_SETTINGS
    Write-Ok 'Ponto de restauração criado.'
}

function Menu-Sistema {
    Show-Menu 'SISTEMA' @(
        (Opcao '1' 'Informações do sistema e dos ajustes'     (Get-Explicacao Show-InfoSistema) { Show-InfoSistema })
        (Opcao '2' 'Criar ponto de restauração'               (Get-Explicacao New-PontoRestauracao) { New-PontoRestauracao })
        (Opcao '3' 'Abrir Gerenciador de Dispositivos'        'Abre o devmgmt.msc para conferir drivers (ponto de exclamação = driver faltando).' { Start-Process devmgmt.msc })
        (Opcao '4' 'Reiniciar o PC agora'                     'Reinicia o computador imediatamente. Salve seus arquivos antes.' { if (Confirm-Acao) { Restart-Computer -Force } })
    )
}

# ============================================================================
#  10) REDE E EXTRAS (opções novas)
# ============================================================================

function Get-PlacaRede {
    <# Devolve as placas de rede conectadas (cabo ou Wi-Fi). #>
    Get-NetAdapter -Physical -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' }
}

function Set-DnsRapido {
    <#
      Troca o DNS (o "catálogo de endereços" da internet) da placa de rede.
      Um DNS rápido abre sites e conecta nos servidores dos jogos mais rápido
      e às vezes resolve "não conecta" em launchers.
       - Cloudflare: 1.1.1.1 e 1.0.0.1 (o mais rápido no Brasil, na maioria).
       - Google: 8.8.8.8 e 8.8.4.4.
       - Automático: volta a usar o DNS da sua operadora/roteador.
      Não muda o seu ping dentro da partida (isso é a rota até o servidor).
    #>
    param([ValidateSet('Cloudflare', 'Google', 'Auto')][string]$Tipo = 'Cloudflare')
    $placas = @(Get-PlacaRede)
    if (-not $placas) { Write-Aviso 'Nenhuma placa de rede conectada.'; return }
    $ips = @{ Cloudflare = @('1.1.1.1', '1.0.0.1'); Google = @('8.8.8.8', '8.8.4.4') }[$Tipo]
    foreach ($pl in $placas) {
        if ($Tipo -eq 'Auto') { Set-DnsClientServerAddress -InterfaceIndex $pl.ifIndex -ResetServerAddresses }
        else { Set-DnsClientServerAddress -InterfaceIndex $pl.ifIndex -ServerAddresses $ips }
        Write-Ok "DNS $Tipo em: $($pl.Name)"
    }
    Clear-DnsClientCache
}

function Clear-CacheDns {
    <# Limpa o cache de DNS (o mesmo que "ipconfig /flushdns"). Ajuda quando um site ou launcher não abre depois de mudar algo na rede. #>
    Clear-DnsClientCache
    Write-Ok 'Cache de DNS limpo.'
}

function Reset-Rede {
    <#
      Reinicia as configurações de rede do Windows (Winsock e TCP/IP), como
      no botão "Redefinição de rede". Resolve internet que parou do nada,
      "sem acesso à internet" com o cabo ligado e erros de conexão em jogos.
      Precisa reiniciar o PC. Senhas de Wi-Fi salvas continuam.
    #>
    netsh.exe winsock reset | Out-Null
    netsh.exe int ip reset | Out-Null
    ipconfig.exe /flushdns | Out-Null
    Write-Ok 'Rede redefinida. Reinicie o PC.'
}

function Test-Ping {
    <# Mede o ping até a Cloudflare, o Google e a Steam, 4 vezes cada. Bom para ver se a internet está "lagada". #>
    foreach ($alvo in '1.1.1.1', '8.8.8.8', 'store.steampowered.com') {
        $r = Test-Connection $alvo -Count 4 -ErrorAction SilentlyContinue
        if ($r) { Write-Ok ("{0,-24} média {1} ms" -f $alvo, [math]::Round(($r | Measure-Object ResponseTime -Average).Average)) }
        else { Write-Aviso "$alvo não respondeu." }
    }
}

function Set-AppsSegundoPlano {
    <#
      Impede (ou volta a permitir) que os apps da Microsoft fiquem rodando em
      segundo plano quando estão fechados. Libera um pouco de RAM e CPU.
      Não afeta Steam, Discord e programas normais.
    #>
    param([bool]$Desligar)
    $v = $(if ($Desligar) { 1 } else { 0 })
    Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications' 'GlobalUserDisabled' $v
    Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search' 'BackgroundAppGlobalToggle' $(1 - $v)
    Write-Ok "Apps em segundo plano: $(if ($Desligar) { 'DESLIGADOS' } else { 'liberados' })."
}

function Set-OtimizacaoTelaCheia {
    <#
      "Otimizações de tela cheia" do Windows: em alguns jogos antigos ou
      DirectX 9/11 causam queda de FPS ou atraso no mouse. Desligar faz os
      jogos em tela cheia rodarem em tela cheia "de verdade" (exclusiva).
      Se algum jogo ficar estranho ao trocar de janela (Alt+Tab), volte ao padrão.
    #>
    param([bool]$Desligar)
    $g = 'HKCU:\System\GameConfigStore'
    if ($Desligar) {
        Set-Reg $g 'GameDVR_FSEBehaviorMode' 2; Set-Reg $g 'GameDVR_FSEBehavior' 2
        Set-Reg $g 'GameDVR_HonorUserFSEBehaviorMode' 1; Set-Reg $g 'GameDVR_DXGIHonorFSEWindowsCompatible' 1
    } else {
        Set-Reg $g 'GameDVR_FSEBehaviorMode' 0; Remove-RegValor $g 'GameDVR_FSEBehavior'
        Set-Reg $g 'GameDVR_HonorUserFSEBehaviorMode' 0; Set-Reg $g 'GameDVR_DXGIHonorFSEWindowsCompatible' 0
    }
    Write-Ok "Otimizações de tela cheia: $(if ($Desligar) { 'DESLIGADAS' } else { 'padrão' }). Reinicie o jogo."
}

function Open-Inicializacao {
    <# Abre a aba "Aplicativos de inicialização" do Gerenciador de Tarefas: desligue ali o que não precisa abrir junto com o Windows. #>
    Start-Process taskmgr.exe -ArgumentList '/0', '/startup'
    Write-Ok 'Gerenciador de Tarefas aberto na aba de inicialização.'
}

function Repair-ArquivosWindows {
    <#
      Confere e conserta arquivos do Windows corrompidos (sfc /scannow). Use
      se aparecer erro estranho, tela azul ou app do sistema que não abre.
      Demora de 5 a 15 minutos. Na ISO Extremo, alguns reparos não são
      possíveis (a cópia de segurança dos arquivos foi reduzida).
    #>
    Write-Txt 'Verificando os arquivos do Windows (5 a 15 minutos)...'
    sfc.exe /scannow
}

function Show-Bateria {
    <# Gera um relatório da bateria (notebooks) na Área de Trabalho: capacidade original x atual e histórico de uso. #>
    $arq = Join-Path ([Environment]::GetFolderPath('Desktop')) 'relatorio-bateria.html'
    powercfg.exe /batteryreport /output $arq | Out-Null
    if (Test-Path $arq) { Write-Ok "Relatório salvo em $arq" } else { Write-Aviso 'Este PC não tem bateria.' }
}

function Start-AppBug {
    <# Abre um dos apps do Robin Bug que já vêm no Robin Bug OS (Robin Bug Browser ou BugTorrent). #>
    param([ValidateSet('Navegador', 'Torrent')][string]$App)
    $exe = @{ Navegador = "$env:ProgramFiles\Robin Bug Browser\RobinBugBrowser.exe"; Torrent = "$env:ProgramFiles\BugTorrent\BugTorrent.exe" }[$App]
    if (-not (Test-Path $exe)) {
        $alt = @{ Navegador = "$env:LOCALAPPDATA\Programs\Robin Bug Browser\RobinBugBrowser.exe"; Torrent = "$env:LOCALAPPDATA\Programs\BugTorrent\BugTorrent.exe" }[$App]
        if (Test-Path $alt) { $exe = $alt } else { Write-Aviso "Não achei o app ($exe)."; return }
    }
    Start-Process $exe
    Write-Ok "Abrindo $(Split-Path $exe -Leaf)..."
}

function Set-Firewall {
    <#
      Liga ou desliga o Firewall do Windows (perfis Domínio, Privado e Público).
      No Robin Bug OS ele vem DESLIGADO: nada bloqueia conexões de jogos, de
      servidores que você hospeda (Minecraft, CS) ou do BugTorrent.
      O preço: nenhum programa é barrado de receber conexões da rede. Em rede
      pública (Wi-Fi de shopping, hotel), ligue de novo.
    #>
    param([bool]$Ligar)
    $estado = $(if ($Ligar) { 'on' } else { 'off' })
    netsh.exe advfirewall set allprofiles state $estado | Out-Null
    foreach ($perfil in 'DomainProfile', 'StandardProfile', 'PublicProfile') {
        Set-Reg "HKLM:\SYSTEM\CurrentControlSet\Services\SharedAccess\Parameters\FirewallPolicy\$perfil" 'EnableFirewall' $(if ($Ligar) { 1 } else { 0 })
    }
    Write-Ok "Firewall do Windows: $(if ($Ligar) { 'LIGADO' } else { 'DESLIGADO' })."
}

function Set-UAC {
    <#
      Controle de Conta de Usuário (UAC): a tela escura "Deseja permitir que
      este aplicativo faça alterações?".
       - Nunca notificar (padrão do Robin Bug OS): programas que pedem
         administrador abrem direto, sem perguntar.
       - Padrão do Windows: volta a perguntar.
      O UAC não é desligado por completo, porque isso quebra a Store e os apps
      modernos. Faça logoff para valer em tudo.
    #>
    param([bool]$NuncaNotificar)
    $k = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'
    Set-Reg $k 'EnableLUA' 1
    Set-Reg $k 'ConsentPromptBehaviorAdmin' $(if ($NuncaNotificar) { 0 } else { 5 })
    Set-Reg $k 'PromptOnSecureDesktop' $(if ($NuncaNotificar) { 0 } else { 1 })
    Write-Ok "UAC: $(if ($NuncaNotificar) { 'nunca notificar' } else { 'padrão do Windows (pergunta)' })."
}

function Set-PesquisaWindows {
    <#
      Indexação da Pesquisa do Windows (serviço WSearch): fica lendo o disco em
      segundo plano para a busca do menu Iniciar achar arquivos mais rápido.
      Desligada, o disco fica livre durante o jogo; a busca de apps continua
      funcionando, só a busca DENTRO de arquivos fica mais lenta.
    #>
    param([bool]$Ligar)
    if ($Ligar) { Set-InicioServico 'WSearch' 2 } else { Set-InicioServico 'WSearch' 4 }
}

function Set-LimpezaAutomatica {
    <#
      Limpeza automática toda semana (domingo 12h; se o PC estava desligado,
      roda assim que ligar). Apaga só lixo: temporários, downloads antigos do
      Windows Update, relatórios de erro, despejos de travamento e logs
      antigos. Nunca mexe nos seus arquivos, jogos ou saves.
      Vem LIGADA no Robin Bug OS. Registro em C:\RobinBug\logs\limpeza.log.
    #>
    param([bool]$Ligar)
    $nome = 'Robin Bug - Limpeza automática'
    $script = Join-Path $PastaToolbox 'limpeza-automatica.ps1'
    if ($Ligar) {
        if (-not (Test-Path $script)) { Write-Erro "Não achei $script"; return }
        $acao = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$script`""
        $quando = New-ScheduledTaskTrigger -Weekly -DaysOfWeek Sunday -At 12:00
        $config = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Hours 1)
        Register-ScheduledTask -TaskName $nome -TaskPath '\RobinBug\' -Action $acao -Trigger $quando -Settings $config -User 'SYSTEM' -RunLevel Highest -Force | Out-Null
        Write-Ok 'Limpeza automática LIGADA (todo domingo).'
    } else {
        Unregister-ScheduledTask -TaskName $nome -TaskPath '\RobinBug\' -Confirm:$false -ErrorAction SilentlyContinue
        Write-Ok 'Limpeza automática desligada.'
    }
}

function Start-Limpeza {
    <#
      Roda a limpeza agora.
       - Normal: o mesmo que a limpeza automática faz (só lixo).
       - Profunda: também esvazia a Lixeira, apaga o cache de shaders e de
         miniaturas, a pasta Windows.old e (só na ISO Lite) roda a limpeza de
         componentes do DISM. Depois dela o primeiro carregamento de cada jogo
         fica um pouco mais lento (ele recompila os shaders).
    #>
    param([bool]$Profunda)
    $script = Join-Path $PastaToolbox 'limpeza-automatica.ps1'
    if (-not (Test-Path $script)) { Write-Erro "Não achei $script"; return }
    if ($Profunda) { & $script -Profunda } else { & $script }
}

# Apps que a ISO tirou e que podem voltar. Loja = Id da Microsoft Store; Winget = Id do winget.
$AppsRemovidos = @(
    @{ Nome = 'Calculadora';            Loja = '9WZDNCRFHVN5' }
    @{ Nome = 'Paint';                  Loja = '9PCFS5B6T72H' }
    @{ Nome = 'Fotos';                  Loja = '9WZDNCRFJBH4' }
    @{ Nome = 'Ferramenta de Captura';  Loja = '9MZ95KL8MR0L' }
    @{ Nome = 'Windows Terminal';       Winget = 'Microsoft.WindowsTerminal' }
    @{ Nome = 'Media Player';           Loja = '9WZDNCRFJ3PT' }
    @{ Nome = 'Câmera';                 Loja = '9WZDNCRFJBBG' }
    @{ Nome = 'Relógio e alarmes';      Loja = '9WZDNCRFJ3PR' }
    @{ Nome = 'Gravador de Som';        Loja = '9WZDNCRFHWKN' }
    @{ Nome = 'Clima';                  Loja = '9WZDNCRFJ3Q2' }
    @{ Nome = 'Microsoft Edge';         Winget = 'Microsoft.Edge' }
    @{ Nome = 'OneDrive';               Winget = 'Microsoft.OneDrive' }
)

function Install-AppRemovido {
    <#
      Reinstala um app que o Robin Bug OS tirou, direto da Microsoft (Store ou
      winget). Os da Store precisam da Microsoft Store instalada primeiro
      (botão "Microsoft Store" desta mesma seção).
    #>
    param([string]$Nome)
    $app = $AppsRemovidos | Where-Object { $_.Nome -eq $Nome } | Select-Object -First 1
    if (-not $app) { Write-Aviso "App desconhecido: $Nome"; return }
    if (-not (Test-Winget)) { Write-Aviso 'Instale o winget primeiro (seção Programas).'; return }
    if ($app.Winget) { Install-Programa $app.Winget $app.Nome }
    else {
        if (-not (Get-AppxPackage Microsoft.WindowsStore -ErrorAction SilentlyContinue)) { Write-Aviso 'Instale a Microsoft Store primeiro (botão desta seção).'; return }
        Install-AppLoja $app.Loja $app.Nome
    }
}

function Enable-Net35 {
    <#
      Liga o .NET Framework 3.5 (jogos e programas antigos pedem). Baixa da
      Microsoft pelo Windows Update, então precisa de internet. Na ISO Extremo
      não funciona (a cópia de componentes do Windows foi reduzida): nela, o
      jogo que pedir o .NET 3.5 costuma trazer o instalador próprio.
    #>
    if ($Versao -and $Versao.Nivel -eq 'Extremo') { Write-Aviso 'Não disponível na ISO Extremo.'; return }
    dism.exe /Online /Enable-Feature /FeatureName:NetFx3 /All /NoRestart
}

function Menu-Rede {
    Show-Menu 'REDE E EXTRAS' @(
        (Opcao '1'  'DNS rápido: Cloudflare (1.1.1.1)'        (Get-Explicacao Set-DnsRapido) { Set-DnsRapido 'Cloudflare' })
        (Opcao '2'  'DNS rápido: Google (8.8.8.8)'            (Get-Explicacao Set-DnsRapido) { Set-DnsRapido 'Google' })
        (Opcao '3'  'DNS: automático (operadora)'             (Get-Explicacao Set-DnsRapido) { Set-DnsRapido 'Auto' })
        (Opcao '4'  'Limpar cache de DNS'                     (Get-Explicacao Clear-CacheDns) { Clear-CacheDns })
        (Opcao '5'  'Testar ping'                             (Get-Explicacao Test-Ping) { Test-Ping })
        (Opcao '6'  'Redefinir a rede'                        (Get-Explicacao Reset-Rede) { if (Confirm-Acao) { Reset-Rede } })
        (Opcao '7'  'Apps em segundo plano: DESLIGAR'         (Get-Explicacao Set-AppsSegundoPlano) { Set-AppsSegundoPlano $true })
        (Opcao '8'  'Apps em segundo plano: liberar'          (Get-Explicacao Set-AppsSegundoPlano) { Set-AppsSegundoPlano $false })
        (Opcao '9'  'Otimizações de tela cheia: DESLIGAR'     (Get-Explicacao Set-OtimizacaoTelaCheia) { Set-OtimizacaoTelaCheia $true })
        (Opcao '10' 'Otimizações de tela cheia: padrão'       (Get-Explicacao Set-OtimizacaoTelaCheia) { Set-OtimizacaoTelaCheia $false })
        (Opcao '11' 'Programas que abrem com o Windows'       (Get-Explicacao Open-Inicializacao) { Open-Inicializacao })
        (Opcao '12' 'Consertar arquivos do Windows (SFC)'     (Get-Explicacao Repair-ArquivosWindows) { Repair-ArquivosWindows })
        (Opcao '13' 'Relatório da bateria (notebook)'         (Get-Explicacao Show-Bateria) { Show-Bateria })
        (Opcao '14' 'Abrir o Robin Bug Browser'               (Get-Explicacao Start-AppBug) { Start-AppBug 'Navegador' })
        (Opcao '15' 'Abrir o BugTorrent'                      (Get-Explicacao Start-AppBug) { Start-AppBug 'Torrent' })
        (Opcao '16' 'Firewall: DESLIGAR'                      (Get-Explicacao Set-Firewall) { Set-Firewall $false })
        (Opcao '17' 'Firewall: LIGAR'                         (Get-Explicacao Set-Firewall) { Set-Firewall $true })
        (Opcao '18' 'UAC: nunca notificar'                    (Get-Explicacao Set-UAC) { Set-UAC $true })
        (Opcao '19' 'UAC: padrão do Windows'                  (Get-Explicacao Set-UAC) { Set-UAC $false })
        (Opcao '20' 'Limpeza automática semanal: LIGAR'       (Get-Explicacao Set-LimpezaAutomatica) { Set-LimpezaAutomatica $true })
        (Opcao '21' 'Limpeza automática semanal: desligar'    (Get-Explicacao Set-LimpezaAutomatica) { Set-LimpezaAutomatica $false })
        (Opcao '22' 'Limpeza profunda agora'                  (Get-Explicacao Start-Limpeza) { if (Confirm-Acao) { Start-Limpeza $true } })
    )
}

# ============================================================================
#  PERFIL "UM CLIQUE" PARA JOGOS
# ============================================================================

function Invoke-PerfilJogos {
    <#
      Aplica de uma vez os ajustes recomendados para jogos:
      ponto de restauração, plano Desempenho Máximo, Modo de Jogo sem gravação,
      HAGS ligado, prioridade de jogos, mouse sem aceleração, telemetria mínima,
      sem sugestões/Copilot e limpeza de temporários.
      NÃO mexe no VBS nem no Defender (decisões de segurança ficam com você).
    #>
    if (-not (Confirm-Acao 'Aplicar o perfil recomendado para jogos?')) { return }
    try { New-PontoRestauracao } catch { Write-Aviso 'Não foi possível criar ponto de restauração.' }
    Set-PlanoEnergia $true
    Set-GameDVR $true
    Set-HAGS $true
    Set-PrioridadeJogos $true
    Set-MouseSemAceleracao $true
    Set-Telemetria $true
    Set-Sugestoes $true
    Set-CopilotRecall $true
    Clear-Temporarios
    Write-Ok 'Perfil para jogos aplicado. Reinicie o PC.'
}

# ============================================================================
#  QUAL MODO ABRIR
# ============================================================================

if ($SoFuncoes) { return }            # a janela só queria as funções
if (-not $Console) {
    # Janela do Toolbox (visual Bug). Se ela não abrir por algum motivo, cai no modo texto.
    try { . (Join-Path $PSScriptRoot 'janela.ps1'); return }
    catch {
        # Este processo foi aberto escondido; o modo texto abre num PowerShell visível.
        Add-Content (Join-Path $PastaLogs 'janela-erro.log') ("[{0}] {1}`n{2}" -f (Get-Date), $_.Exception.Message, $_.ScriptStackTrace) -Encoding UTF8
        Start-Process powershell.exe -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Console"
        return
    }
}

# ============================================================================
#  MENU PRINCIPAL (modo texto)
# ============================================================================

Show-Menu 'MENU PRINCIPAL' @(
    (Opcao '1' 'Desempenho para jogos'                        'Plano de energia, hibernação, memória virtual, HAGS, VBS, mouse, prioridade de jogos.' { Menu-Desempenho })
    (Opcao '2' 'Windows Update'                               'Pausar, despausar, desligar/religar e controlar drivers pelo Windows Update.' { Menu-Update })
    (Opcao '3' 'Windows Defender / Segurança'                 'Status, tempo real, atualizar definições, exclusões para jogos e SmartScreen.' { Menu-Defender })
    (Opcao '4' 'Privacidade'                                  'Telemetria, Copilot/Recall, anúncios e Bing na pesquisa.' { Menu-Privacidade })
    (Opcao '5' 'Limpeza'                                      'Temporários, cache do Update, cache de shaders, Lixeira e componentes.' { Menu-Limpeza })
    (Opcao '6' 'Aparência e Explorer'                         'Menu de contexto clássico, tema, barra de tarefas e Explorer.' { Menu-Aparencia })
    (Opcao '7' 'Instalar programas (Steam, Epic, runtimes...)' 'Catálogo de programas instalados pelo winget, direto das fontes oficiais.' { Menu-Programas })
    (Opcao '8' 'Microsoft Store e Xbox / Game Pass'           'Reinstala a Store e os apps do Xbox, se você jogar pelo Game Pass.' { Menu-Xbox })
    (Opcao '9' 'Sistema (info, restauração)'                  'Informações do PC, estado dos ajustes e ponto de restauração.' { Menu-Sistema })
    (Opcao 'R' 'Rede e extras (DNS, ping, SFC, apps do Bug)' 'DNS rápido, ping, redefinir rede, apps em segundo plano, tela cheia, SFC, bateria e os apps do Bug.' { Menu-Rede })
    (Opcao 'J' '>> PERFIL JOGOS (um clique) <<'               (Get-Explicacao Invoke-PerfilJogos) { Invoke-PerfilJogos })
    (Opcao 'B' 'Canais do Robin Bug (@eusourobinbug)'        (Get-Explicacao Show-Canais) { Show-Canais })
)

Write-Host ''
Write-Host '  Meu plano maligno? Você não pagar nada.' -ForegroundColor Red
Write-Host "  $Assinatura" -ForegroundColor Cyan
if ($Console) { Stop-Transcript | Out-Null }
