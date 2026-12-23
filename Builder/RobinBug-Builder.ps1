<#
===============================================================================
  ROBIN BUG OS - BUILDER
  BUG — O Fora da Lei do Código
  Cria uma ISO do Windows 11 Pro "lite" para jogos, a partir da ISO oficial,
  com a cara do Robin Bug: papéis de parede, foto de perfil, menu Iniciar
  clássico (estilo Windows 7), instalação sem perguntas e tela de boas-vindas.
  Robin Bug — @eusourobinbug! 🎭🏹
===============================================================================

  O QUE ESTE SCRIPT FAZ (resumo)
  ------------------------------
   1. Confere se está rodando como Administrador e se há espaço em disco.
   2. Monta a ISO oficial (só leitura - a ISO original nunca é alterada).
   3. Copia os arquivos da ISO para uma pasta de trabalho.
   4. Exporta SOMENTE a edição Pro do install.wim (as outras são descartadas).
   5. Monta a imagem do Windows (install.wim) numa pasta para poder editá-la.
   6. Remove os aplicativos da loja (AppX) - fica só o que estiver na lista
      $AppsParaManter.
   7. Remove pacotes do sistema (Internet Explorer, Media Player, reconhecimento
      de voz/escrita, etc.) e, na variante "SemDefender", o Windows Defender.
   8. Apaga o Microsoft Edge, o WebView2 e o OneDrive da imagem.
   9. Aplica ajustes no registro (sem requisitos de TPM, conta local, sem
      telemetria, sem Copilot/Recall, sem propaganda, ajustes para jogos...).
  10. No nível "Extremo": remove o WinRE e reduz a pasta WinSxS ao mínimo.
  11. Copia o Robin Bug Toolbox, a marca, os papéis de parede e o menu clássico.
  12. Desmonta, compacta e gera a ISO final com o oscdimg (ferramenta da
      Microsoft).

  COMO USAR
  ---------
   Abra o PowerShell COMO ADMINISTRADOR e rode, por exemplo:

     # Só mostra o que seria removido, sem alterar nada (recomendado primeiro):
     .\RobinBug-Builder.ps1 -Simular

     # PADRÃO SEGURO (beta): Lite + Com Defender + firewall e UAC normais,
     # sem runtimes/apps embutidos e com o instalador da Microsoft:
     .\RobinBug-Builder.ps1

     # MODO AVANÇADO (por sua conta e risco, só para teste em VM):
     # sem Defender / Extremo / sem firewall / UAC sem avisar. O PC fica
     # sem proteções importantes; não use como sistema do dia a dia.
     .\RobinBug-Builder.ps1 -Defender SemDefender -Nivel Extremo -SemFirewall $true -UACNuncaNotificar $true

  NÍVEIS
  ------
   Lite    : remove apps, Edge, OneDrive, pacotes inúteis e aplica os ajustes.
             O Windows continua recebendo atualizações normalmente.
   Extremo : tudo do Lite + reduz o WinSxS e remove o WinRE. Fica BEM menor,
             mas NÃO recebe mais atualizações, não aceita novos idiomas nem
             recursos opcionais (ex.: .NET 3.5 - por isso ele é ativado antes).

  AVISO
  -----
   - Use a sua própria licença do Windows. Este script NÃO ativa o Windows.
   - A ISO gerada é para uso pessoal / estudo. Não redistribua.
   - Teste primeiro numa máquina virtual (Hyper-V ou VirtualBox).
===============================================================================
#>

[CmdletBinding()]
param(
    # Caminho da ISO oficial. Se ficar vazio, procura um .iso na pasta acima.
    [string]$Iso = '',

    # Quais variantes gerar. PADRÃO SEGURO: só ComDefender. SemDefender/Ambas
    # são modo avançado (PC sem antivírus) - só para teste em VM.
    [ValidateSet('ComDefender', 'SemDefender', 'Ambas')]
    [string]$Defender = 'ComDefender',

    # Nível de redução. PADRÃO SEGURO: Lite (mantém Windows Update).
    # Extremo é modo avançado: sem atualizações de segurança.
    [ValidateSet('Lite', 'Extremo')]
    [string]$Nivel = 'Lite',

    # Pasta temporária onde a imagem é editada (precisa de ~40 GB livres).
    [string]$PastaTrabalho = '',

    # Onde a ISO final será salva. Vazio = a pasta onde está a ISO original.
    [string]$PastaSaida = '',

    # Ativar o .NET Framework 3.5 (muitos jogos antigos precisam). Só no nível Lite.
    [bool]$AtivarNet35 = $true,

    # Compactar a imagem final como ESD (ISO menor, mas demora mais).
    [bool]$CompactarESD = $true,

    # Usar o instalador próprio Robin Bug (telas do Bug no boot do pendrive).
    # Precisa do arquivo recursos\instalador-robinbug.wim, criado pelo
    # Ferramentas\montar-instalador.ps1. Sem ele, usa o da Microsoft (com fundo do Bug).
    [bool]$InstaladorProprio = $false,

    # Já instalar os runtimes de jogos (Visual C++, DirectX, .NET, XNA, WebView2)
    # no primeiro boot. Os instaladores oficiais vêm de recursos\runtimes
    # (Ferramentas\baixar-runtimes.ps1; o Builder roda ele sozinho se faltar).
    [bool]$IncluirRuntimes = $false,

    # Já instalar os apps do Bug (Robin Bug Browser e BugTorrent). Os
    # instaladores vêm de recursos\apps (Ferramentas\preparar-apps.ps1).
    [bool]$IncluirApps = $false,

    # MODO AVANÇADO: firewall DESLIGADO. Padrão seguro: $false (ligado).
    # O serviço continua existindo (a Store e alguns instaladores dependem
    # dele); dá para religar pelo Toolbox > Segurança.
    [bool]$SemFirewall = $false,

    # MODO AVANÇADO: UAC em "Nunca notificar". Padrão seguro: $false (normal).
    # Programas que
    # pedem administrador abrem direto, sem a tela escura de "Deseja permitir".
    # (O UAC não é desligado por completo: isso quebraria a Store e apps modernos.)
    [bool]$UACNuncaNotificar = $false,

    # Apenas mostra o que seria feito, sem alterar nada.
    [switch]$Simular
)

# Para o script ao primeiro erro grave (os erros "esperados" são tratados).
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
if (-not $PastaTrabalho -or -not (Test-Path (Split-Path $PastaTrabalho -Qualifier))) { $PastaTrabalho = Get-PastaTrabalhoBug }

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2.0

# ============================================================================
#  MARCA ROBIN BUG OS (os dados completos e as redes ficam em ..\marca.json)
# ============================================================================
$Assinatura   = 'Robin Bug — @eusourobinbug! 🎭🏹'
$NomeSistema  = 'Robin Bug OS'
$Recursos     = Join-Path $PSScriptRoot 'recursos'   # imagens, ícone, Open-Shell

# ============================================================================
#  LISTAS DE CONFIGURAÇÃO - edite aqui para mudar o que é removido/mantido
# ============================================================================

# APLICATIVOS (AppX) QUE FICAM. Todo o resto é removido.
# Usamos uma "lista branca": é mais seguro que listar o que remover, porque
# apps novos que a Microsoft colocar em builds futuras também saem.
$AppsParaManter = @(
    'Microsoft.DesktopAppInstaller'   # winget: instala programas sem navegador
    'Microsoft.VCLibs'                # bibliotecas C++ usadas pelo winget
    'Microsoft.UI.Xaml'               # interface usada pelo winget
    'Microsoft.WindowsAppRuntime'     # runtime de apps modernos
    'Microsoft.NET.Native'            # runtime .NET Native de apps modernos
    'Microsoft.WindowsNotepad'        # Bloco de Notas (leve e útil)
    'Microsoft.SecHealthUI'           # tela "Segurança do Windows" (só se tiver Defender)
)

# PACOTES DO SISTEMA (CBS) A REMOVER. É um "começa com" no nome do pacote.
# {LANG} é trocado pelo idioma da imagem (ex.: pt-BR).
$PacotesParaRemover = @(
    'Microsoft-Windows-InternetExplorer-Optional-Package'   # Internet Explorer
    'Microsoft-Windows-MediaPlayer-Package'                 # Windows Media Player antigo
    'Microsoft-Windows-WordPad-FoD-Package'                 # WordPad
    'Microsoft-Windows-StepsRecorder-Package'               # Gravador de Passos
    'Microsoft-Windows-TabletPCMath-Package'                # Painel de Matemática
    'Microsoft-Windows-Wallpaper-Content-Extended-FoD'      # papéis de parede extras
    'Microsoft-Windows-Kernel-LA57-FoD-Package'             # suporte a 5 níveis de paginação (servidores)
    'Microsoft-Windows-Hello-Face-Package'                  # reconhecimento facial
    'Microsoft-Windows-PowerShell-ISE-FOD-Package'          # editor PowerShell ISE
    'Microsoft-Windows-QuickAssist-Package'                 # Assistência Rápida
    'Microsoft-Windows-LanguageFeatures-Handwriting-{LANG}' # reconhecimento de escrita
    'Microsoft-Windows-LanguageFeatures-OCR-{LANG}'         # leitura de texto em imagens
    'Microsoft-Windows-LanguageFeatures-Speech-{LANG}'      # reconhecimento de voz
    'Microsoft-Windows-LanguageFeatures-TextToSpeech-{LANG}'# leitura em voz alta
)

# Pacote do Windows Defender (removido só na variante SemDefender).
$PacoteDefender = 'Windows-Defender-Client-Package'

# Serviços do Defender que são desativados (Start = 4) na variante SemDefender.
$ServicosDefender = @(
    'WinDefend'              # antivírus principal
    'WdNisSvc'               # inspeção de rede
    'WdNisDrv'               # driver de inspeção de rede
    'WdFilter'               # driver de filtro de arquivos (tempo real)
    'WdBoot'                 # proteção na inicialização
    'Sense'                  # Defender for Endpoint (empresarial)
    'MDCoreSvc'              # núcleo do Defender
    'SecurityHealthService'  # serviço da Central de Segurança
    'webthreatdefsvc'        # proteção contra ameaças web
    'webthreatdefusersvc'    # idem, por usuário
)

# Pastas do WinSxS que ficam no nível Extremo (o resto é apagado).
# São os componentes mínimos para o Windows inicializar e rodar programas.
$WinSxSParaManter = @(
    'Catalogs', 'FileMaps', 'Fusion', 'InstallTemp', 'Manifests', 'SettingsManifests', 'Temp'
    'amd64_microsoft.vc80.crt_1fc8b3b9a1e18e3b_*'
    'amd64_microsoft.vc90.crt_1fc8b3b9a1e18e3b_*'
    'amd64_microsoft.windows.c..-controls.resources_6595b64144ccf1df_*'
    'amd64_microsoft.windows.common-controls_6595b64144ccf1df_*'
    'amd64_microsoft.windows.gdiplus_6595b64144ccf1df_*'
    'amd64_microsoft.windows.i..utomation.proxystub_6595b64144ccf1df_*'
    'amd64_microsoft.windows.isolationautomation_6595b64144ccf1df_*'
    'amd64_microsoft-windows-s..stack-inetsrv-extra_31bf3856ad364e35_*'
    'amd64_microsoft-windows-s..stack-msg.resources_31bf3856ad364e35_*'
    'amd64_microsoft-windows-s..stack-termsrv-extra_31bf3856ad364e35_*'
    'amd64_microsoft-windows-servicingstack_31bf3856ad364e35_*'
    'amd64_microsoft-windows-servicingstack-inetsrv_31bf3856ad364e35_*'
    'amd64_microsoft-windows-servicingstack-msg_31bf3856ad364e35_*'
    'amd64_microsoft-windows-servicingstack-onecore_31bf3856ad364e35_*'
    'x86_microsoft.vc80.crt_1fc8b3b9a1e18e3b_*'
    'x86_microsoft.vc90.crt_1fc8b3b9a1e18e3b_*'
    'x86_microsoft.windows.c..-controls.resources_6595b64144ccf1df_*'
    'x86_microsoft.windows.common-controls_6595b64144ccf1df_*'
    'x86_microsoft.windows.gdiplus_6595b64144ccf1df_*'
    'x86_microsoft.windows.i..utomation.proxystub_6595b64144ccf1df_*'
    'x86_microsoft.windows.isolationautomation_6595b64144ccf1df_*'
    'x86_microsoft-windows-s..ngstack-onecorebase_31bf3856ad364e35_*'
    'x86_microsoft-windows-s..stack-termsrv-extra_31bf3856ad364e35_*'
    'x86_microsoft-windows-servicingstack_31bf3856ad364e35_*'
    'x86_microsoft-windows-servicingstack-inetsrv_*'
    'x86_microsoft-windows-servicingstack-onecore_*'
)

# ============================================================================
#  FUNÇÕES AUXILIARES
# ============================================================================

function Write-Etapa {
    <#
      Mostra um título de etapa colorido e grava no log.
      Serve só para você acompanhar em que ponto o script está.
    #>
    param([string]$Texto)
    Write-Host ''
    Write-Host ('=' * 78) -ForegroundColor DarkCyan
    Write-Host "  $Texto" -ForegroundColor Cyan
    Write-Host ('=' * 78) -ForegroundColor DarkCyan
}

function Write-Info {
    <# Mostra uma linha de informação comum. #>
    param([string]$Texto, [string]$Cor = 'Gray')
    Write-Host "  $Texto" -ForegroundColor $Cor
}

function Test-Administrador {
    <#
      Retorna $true se o PowerShell foi aberto como Administrador.
      Editar imagens do Windows (DISM) e o registro offline exige isso.
    #>
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($id)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Invoke-Dism {
    <#
      Roda o DISM (ferramenta oficial da Microsoft para editar imagens do
      Windows) com saída em inglês, para o script conseguir ler as respostas.
      Se o DISM falhar, lança um erro com o código de saída.
      -PermitirFalha: não para o script se der erro (só avisa).
    #>
    param([string[]]$Argumentos, [switch]$PermitirFalha, [switch]$Silencioso)
    # No PowerShell 5.1, texto no "stderr" de um programa vira erro fatal se
    # ErrorActionPreference = Stop. Aqui quem decide o erro é o código de saída.
    $ErrorActionPreference = 'Continue'
    # Comandos que mexem numa imagem montada (/Image:) também ganham /ScratchDir
    # na pasta de trabalho, para não encher o disco C:.
    if (($Argumentos -match '^/Image:') -and -not ($Argumentos -match '^/ScratchDir:') -and $env:TEMP -like "$PastaTrabalho*") {
        $Argumentos = @($Argumentos) + "/ScratchDir:$env:TEMP"
    }
    $saida = & dism.exe /English @Argumentos 2>&1
    $codigo = $LASTEXITCODE
    if (-not $Silencioso) { $saida | Where-Object { $_ -match '\S' } | ForEach-Object { Write-Verbose $_ } }
    if ($codigo -ne 0) {
        $msg = "DISM falhou (código $codigo): dism $($Argumentos -join ' ')"
        if ($PermitirFalha) { Write-Info "AVISO: $msg" 'Yellow' } else { throw $msg }
    }
    return $saida
}

function Grant-AcessoTotal {
    <#
      Toma posse de um arquivo/pasta e dá controle total aos Administradores.
      Os arquivos do Windows pertencem ao "TrustedInstaller"; sem isso não dá
      para apagá-los. Usamos o SID S-1-5-32-544 (Administradores) em vez do
      nome, porque o nome muda conforme o idioma ("Administradores" em pt-BR).
    #>
    param([string]$Caminho)
    if (-not (Test-Path -LiteralPath $Caminho)) { return }
    $ehPasta = (Get-Item -LiteralPath $Caminho -Force).PSIsContainer
    if ($ehPasta) {
        # A entrada vazia (< nul) responde "não" a qualquer pergunta do takeown.
        cmd.exe /c "takeown /f `"$Caminho`" /a /r < nul" | Out-Null
        icacls.exe "$Caminho" /grant '*S-1-5-32-544:F' /T /C /Q | Out-Null
    } else {
        takeown.exe /f "$Caminho" /a | Out-Null
        icacls.exe "$Caminho" /grant '*S-1-5-32-544:F' /C /Q | Out-Null
    }
}

function Remove-Caminho {
    <#
      Apaga um arquivo ou pasta da imagem montada, tomando posse antes.
      Se não existir, apenas ignora. Em modo -Simular, só mostra.
    #>
    param([string]$Caminho, [string]$Descricao)
    if (-not (Test-Path -LiteralPath $Caminho)) { return }
    if ($Simular) { Write-Info "[simulação] apagaria: $Descricao ($Caminho)" 'DarkYellow'; return }
    Grant-AcessoTotal $Caminho
    Remove-Item -LiteralPath $Caminho -Recurse -Force -ErrorAction SilentlyContinue
    Write-Info "Removido: $Descricao"
}

# ----------------------------------------------------------------------------
#  Registro offline
#  O registro do Windows fica em arquivos (hives) dentro da imagem:
#    Windows\System32\config\SOFTWARE  -> HKEY_LOCAL_MACHINE\SOFTWARE
#    Windows\System32\config\SYSTEM    -> HKEY_LOCAL_MACHINE\SYSTEM
#    Windows\System32\config\DEFAULT   -> perfil do sistema (.DEFAULT)
#    Users\Default\NTUSER.DAT          -> modelo de todo usuário novo (HKCU)
#  Nós "carregamos" esses arquivos em HKLM\RB_xxx, editamos e descarregamos.
# ----------------------------------------------------------------------------

function Invoke-Reg {
    <#
      Roda o reg.exe (editor de registro de linha de comando do Windows).
      No PowerShell 5.1, se o reg.exe escrever um aviso (ex.: "chave não
      encontrada" ao apagar algo que já não existe), isso viraria erro fatal.
      Aqui o aviso é descartado e quem decide se deu certo é o código de saída
      ($LASTEXITCODE: 0 = sucesso).
    #>
    $ErrorActionPreference = 'Continue'
    & reg.exe @args 2>&1 | Out-Null
}

$script:HivesCarregadas = @()

function Mount-Hives {
    <# Carrega os 4 arquivos de registro da imagem montada em HKLM\RB_*. #>
    param([string]$Montagem)
    $mapa = [ordered]@{
        'RB_SOFTWARE' = "$Montagem\Windows\System32\config\SOFTWARE"
        'RB_SYSTEM'   = "$Montagem\Windows\System32\config\SYSTEM"
        'RB_DEFAULT'  = "$Montagem\Windows\System32\config\DEFAULT"
        'RB_NTUSER'   = "$Montagem\Users\Default\NTUSER.DAT"
    }
    foreach ($nome in $mapa.Keys) {
        Invoke-Reg load "HKLM\$nome" $mapa[$nome] | Out-Null
        if ($LASTEXITCODE -ne 0) { throw "Não consegui carregar o registro $($mapa[$nome])" }
        $script:HivesCarregadas += $nome
    }
}

function Dismount-Hives {
    <#
      Descarrega os registros carregados. Antes, força o .NET a liberar
      qualquer "handle" aberto (senão o Windows diz que o arquivo está em uso).
    #>
    foreach ($nome in @($script:HivesCarregadas)) {
        for ($tentativa = 1; $tentativa -le 5; $tentativa++) {
            [GC]::Collect(); [GC]::WaitForPendingFinalizers()
            Invoke-Reg unload "HKLM\$nome" | Out-Null
            if ($LASTEXITCODE -eq 0) { break }
            Start-Sleep -Seconds 2
        }
    }
    $script:HivesCarregadas = @()
}

function Set-RegOffline {
    <#
      Grava um valor no registro da imagem.
        -Hive  SOFTWARE | SYSTEM | DEFAULT | NTUSER
        -Chave caminho dentro da hive (ex.: 'Policies\Microsoft\Windows\...')
        -Nome  nome do valor
        -Tipo  REG_DWORD | REG_SZ | REG_EXPAND_SZ ...
        -Valor o dado
    #>
    param([string]$Hive, [string]$Chave, [string]$Nome, [string]$Tipo = 'REG_DWORD', [string]$Valor)
    $caminho = "HKLM\RB_$Hive\$Chave"
    if ($Simular) { Write-Verbose "[simulação] reg add $caminho /v $Nome = $Valor"; return }
    # O PowerShell 5.1 "come" as aspas de dentro dos argumentos passados a
    # programas externos; por isso escapamos " como \" (o 7.3+ já faz isso).
    if ($PSVersionTable.PSVersion.Major -lt 7) { $Valor = $Valor.Replace('"', '\"') }
    # Monta os argumentos. Valor vazio: não passamos /d (o 5.1 descartaria o
    # argumento vazio e o reg.exe leria "/f" como se fosse o dado).
    $argumentos = @('add', $caminho)
    if ($Nome -eq '') { $argumentos += '/ve' } else { $argumentos += @('/v', $Nome) }   # /ve = valor "(Padrão)"
    $argumentos += @('/t', $Tipo)
    if ($Valor -ne '') { $argumentos += @('/d', $Valor) }
    $argumentos += '/f'
    Invoke-Reg @argumentos | Out-Null
    if ($LASTEXITCODE -ne 0) { Write-Info "AVISO: falhou reg add $caminho\$Nome" 'Yellow' }
}

function Remove-RegOffline {
    <# Apaga uma chave inteira do registro da imagem (se existir). #>
    param([string]$Hive, [string]$Chave)
    if ($Simular) { return }
    Invoke-Reg delete "HKLM\RB_$Hive\$Chave" /f | Out-Null
}

function Set-ServicoOffline {
    <#
      Muda o tipo de inicialização de um serviço na imagem:
        2 = Automático, 3 = Manual, 4 = Desativado.
      Só mexe se o serviço existir na imagem.
    #>
    param([string]$Servico, [int]$Inicio)
    $chave = "HKLM:\RB_SYSTEM\ControlSet001\Services\$Servico"
    if (Test-Path $chave) {
        Set-RegOffline -Hive SYSTEM -Chave "ControlSet001\Services\$Servico" -Nome 'Start' -Valor $Inicio
        Write-Info "Serviço $Servico -> Start=$Inicio"
    }
}

# ============================================================================
#  ETAPAS DO BUILD
# ============================================================================

function Get-Oscdimg {
    <#
      Encontra o oscdimg.exe (programa da Microsoft que cria ISOs inicializáveis).
      1º procura no Windows ADK instalado; 2º na pasta do script; 3º baixa do
      servidor oficial de símbolos da Microsoft (msdl.microsoft.com).
      Depois de baixar, confere a ASSINATURA DIGITAL: só aceita se for da
      Microsoft. Assim temos certeza de que o arquivo não foi alterado.
    #>
    $adk = "${env:ProgramFiles(x86)}\Windows Kits\10\Assessment and Deployment Kit\Deployment Tools\amd64\Oscdimg\oscdimg.exe"
    if (Test-Path $adk) { return $adk }
    $local = Join-Path $PSScriptRoot 'oscdimg.exe'
    if (-not (Test-Path $local)) {
        Write-Info 'Baixando oscdimg.exe do servidor oficial da Microsoft...'
        $url = 'https://msdl.microsoft.com/download/symbols/oscdimg.exe/3D44737265000/oscdimg.exe'
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        Invoke-WebRequest -Uri $url -OutFile $local -UseBasicParsing
    }
    # A cópia do servidor de símbolos NÃO tem assinatura embutida (na Microsoft
    # ela é assinada por catálogo). Por isso aceitamos de duas formas:
    #  1) assinatura digital válida da Microsoft (ex.: cópia do ADK), ou
    #  2) impressão digital SHA-256 idêntica à do arquivo oficial do msdl.
    $hashOficial = 'F5129F313ED7EB46F2677CF522E64264A225F226307ED0DDB52BB14C46E7CFDD'
    $assinatura = Get-AuthenticodeSignature $local
    $assinadoMS = $assinatura.Status -eq 'Valid' -and $assinatura.SignerCertificate.Subject -match 'Microsoft'
    $hashConfere = (Get-FileHash $local -Algorithm SHA256).Hash -eq $hashOficial
    if (-not ($assinadoMS -or $hashConfere)) {
        Remove-Item $local -Force
        throw 'O oscdimg.exe não confere (nem assinatura da Microsoft, nem SHA-256 oficial). Abortado por segurança.'
    }
    return $local
}

function Copy-BaseDaIso {
    <#
      Copia todos os arquivos da ISO para $Destino, MENOS o install.wim/esd
      (que é exportado separadamente, só com a edição Pro).
      Usa o robocopy (cópia rápida e robusta do Windows).
    #>
    param([string]$Origem, [string]$Destino)
    New-Item -ItemType Directory -Force $Destino | Out-Null
    robocopy.exe "$Origem\" "$Destino" /E /NFL /NDL /NJH /NJS /NP /XF install.wim install.esd | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "robocopy falhou com código $LASTEXITCODE" }
    # Arquivos copiados de um CD/ISO vêm como "somente leitura"; tiramos isso.
    Get-ChildItem $Destino -Recurse -File | ForEach-Object { $_.IsReadOnly = $false }
}

function Get-IndicePro {
    <#
      Descobre qual índice do install.wim é o Windows 11 Pro (EditionId
      "Professional"). Não usamos um número fixo porque ele muda entre ISOs.
    #>
    param([string]$Wim)
    # Usamos o dism.exe (e não os cmdlets Get-WindowsImage) de propósito:
    # os cmdlets deixam uma sessão do DISM aberta dentro do PowerShell e isso
    # faz as consultas seguintes na imagem montada falharem.
    $indices = Invoke-Dism @('/Get-WimInfo', "/WimFile:$Wim") -Silencioso |
        Select-String '^Index : (\d+)' | ForEach-Object { [int]$_.Matches[0].Groups[1].Value }
    foreach ($i in $indices) {
        $info = Get-InfoWim -Wim $Wim -Indice $i
        if ($info.Edicao -eq 'Professional') {
            Write-Info "Edição Pro encontrada no índice ${i}: $($info.Nome) ($($info.Versao))"
            return $i
        }
    }
    throw 'Não encontrei a edição Pro nesta ISO.'
}

function Get-InfoWim {
    <#
      Lê os dados de um índice do WIM com "dism /Get-WimInfo": nome, edição
      (ex.: Professional), versão e idioma padrão (ex.: pt-BR).
    #>
    param([string]$Wim, [int]$Indice)
    $saida = Invoke-Dism @('/Get-WimInfo', "/WimFile:$Wim", "/Index:$Indice") -Silencioso
    $info = @{ Nome = ''; Edicao = ''; Versao = ''; Idioma = 'pt-BR' }
    foreach ($linha in $saida) {
        if ($linha -match '^Name : (.+)$') { $info.Nome = $Matches[1].Trim() }
        if ($linha -match '^Edition : (.+)$') { $info.Edicao = $Matches[1].Trim() }
        if ($linha -match '^Version : (.+)$') { $info.Versao = $Matches[1].Trim() }
        if ($linha -match '^\s+(\S+) \(Default\)') { $info.Idioma = $Matches[1].Trim() }
    }
    return $info
}

function Remove-AppsProvisionados {
    <#
      Remove os aplicativos modernos (AppX) que vêm "provisionados" - ou seja,
      que são instalados automaticamente para todo usuário novo.
      Fica só o que bate com $AppsParaManter.
    #>
    param([string]$Montagem, [bool]$ComDefender)
    # Lê a lista no formato "DisplayName : X" / "PackageName : Y" do dism.exe.
    $saida = Invoke-Dism @("/Image:$Montagem", '/Get-ProvisionedAppxPackages') -Silencioso
    $apps = @(); $nome = $null
    foreach ($linha in $saida) {
        if ($linha -match '^DisplayName : (.+)$') { $nome = $Matches[1].Trim() }
        if ($linha -match '^PackageName : (.+)$' -and $nome) {
            $apps += [pscustomobject]@{ DisplayName = $nome; PackageName = $Matches[1].Trim() }; $nome = $null
        }
    }
    # dism lista DisplayName depois de PackageName em algumas versões; trata os dois casos.
    if (-not $apps) {
        $pkg = $null
        foreach ($linha in $saida) {
            if ($linha -match '^PackageName : (.+)$') { $pkg = $Matches[1].Trim() }
            if ($linha -match '^DisplayName : (.+)$' -and $pkg) {
                $apps += [pscustomobject]@{ DisplayName = $Matches[1].Trim(); PackageName = $pkg }; $pkg = $null
            }
        }
    }
    foreach ($app in $apps) {
        $manter = $false
        foreach ($m in $AppsParaManter) { if ($app.DisplayName -like "$m*") { $manter = $true } }
        if ($app.DisplayName -like 'Microsoft.SecHealthUI*' -and -not $ComDefender) { $manter = $false }
        if ($manter) { Write-Info "Mantido : $($app.DisplayName)" 'DarkGreen'; continue }
        if ($Simular) { Write-Info "[simulação] removeria app: $($app.DisplayName)" 'DarkYellow'; continue }
        $null = Invoke-Dism @("/Image:$Montagem", '/Remove-ProvisionedAppxPackage', "/PackageName:$($app.PackageName)") -PermitirFalha -Silencioso
        if ($LASTEXITCODE -eq 0) { Write-Info "Removido: $($app.DisplayName)" }
    }
}

function Remove-PacotesSistema {
    <#
      Remove pacotes do sistema (CBS) cujo nome começa com algum item de
      $PacotesParaRemover (e o Defender, se pedido). Pacotes marcados como
      "permanentes" pela Microsoft não podem sair - nesse caso só avisamos.
    #>
    param([string]$Montagem, [bool]$ComDefender, [string]$Idioma)
    $padroes = $PacotesParaRemover | ForEach-Object { $_.Replace('{LANG}', $Idioma) }
    if (-not $ComDefender) { $padroes += $PacoteDefender }
    # Tabela do dism.exe: "Nome-do-pacote | Estado | Tipo | Data".
    $saida = Invoke-Dism @("/Image:$Montagem", '/Get-Packages', '/Format:Table') -Silencioso
    $pacotes = $saida | Where-Object { $_ -match '~31bf3856ad364e35~' } | ForEach-Object { ($_ -split '\|')[0].Trim() }
    foreach ($p in $pacotes) {
        $alvo = $false
        foreach ($padrao in $padroes) { if ($p -like "$padrao*") { $alvo = $true } }
        if (-not $alvo) { continue }
        if ($Simular) { Write-Info "[simulação] removeria pacote: $p" 'DarkYellow'; continue }
        $null = Invoke-Dism @("/Image:$Montagem", '/Remove-Package', "/PackageName:$p", '/NoRestart') -PermitirFalha -Silencioso
        if ($LASTEXITCODE -eq 0) { Write-Info "Removido: $p" }
    }
}

function Remove-ArquivosDefender {
    <#
      Nesta build (26300) o Defender NÃO é um pacote removível - ele faz parte
      do núcleo do Windows. Então, na variante SemDefender, além de desativar
      os serviços (no registro), apagamos as pastas do programa e da
      plataforma. Sem os executáveis, ele não pode ser religado nem
      "consertado" sozinho pelo Windows.
    #>
    param([string]$Montagem)
    Remove-Caminho "$Montagem\Program Files\Windows Defender"                          'Defender (programa)'
    Remove-Caminho "$Montagem\Program Files (x86)\Windows Defender"                    'Defender (32 bits)'
    Remove-Caminho "$Montagem\Program Files\Windows Defender Advanced Threat Protection" 'Defender ATP'
    Remove-Caminho "$Montagem\ProgramData\Microsoft\Windows Defender\Platform"         'Defender (plataforma)'
    Remove-Caminho "$Montagem\ProgramData\Microsoft\Windows Defender Advanced Threat Protection" 'Defender ATP (dados)'
}

function Remove-EdgeOneDrive {
    <#
      Apaga o Microsoft Edge, o atualizador do Edge, o WebView2 do sistema
      e o instalador do OneDrive. Depois, se precisar de um navegador ou do
      WebView2 (alguns launchers de jogos usam), instale pelo Toolbox.
    #>
    param([string]$Montagem)
    Remove-Caminho "$Montagem\Program Files (x86)\Microsoft\Edge"       'Microsoft Edge'
    Remove-Caminho "$Montagem\Program Files (x86)\Microsoft\EdgeCore"   'Edge (núcleo)'
    Remove-Caminho "$Montagem\Program Files (x86)\Microsoft\EdgeUpdate" 'Atualizador do Edge'
    Remove-Caminho "$Montagem\Program Files (x86)\Microsoft\EdgeWebView" 'WebView2 (Program Files)'
    Remove-Caminho "$Montagem\Windows\System32\Microsoft-Edge-Webview"  'WebView2 do sistema'
    Remove-Caminho "$Montagem\ProgramData\Microsoft\Windows\Start Menu\Programs\Microsoft Edge.lnk" 'Atalho do Edge'
    Get-ChildItem "$Montagem\Windows\WinSxS" -Directory -Filter 'amd64_microsoft-edge-webview_31bf3856ad364e35*' -ErrorAction SilentlyContinue |
        ForEach-Object { Remove-Caminho $_.FullName 'WebView2 (WinSxS)' }
    Remove-Caminho "$Montagem\Windows\System32\OneDriveSetup.exe" 'Instalador do OneDrive'
    Remove-Caminho "$Montagem\Windows\SysWOW64\OneDriveSetup.exe" 'Instalador do OneDrive (32 bits)'
}

function Remove-WinRE {
    <#
      Troca o WinRE (ambiente de recuperação, ~600 MB) por um arquivo vazio.
      Sem ele, a opção "Restaurar o PC" e o reparo automático não funcionam.
      Para recuperar, use um pendrive com a ISO.
    #>
    param([string]$Montagem)
    $winre = "$Montagem\Windows\System32\Recovery\winre.wim"
    if (-not (Test-Path $winre)) { return }
    if ($Simular) { Write-Info '[simulação] removeria o WinRE' 'DarkYellow'; return }
    Grant-AcessoTotal "$Montagem\Windows\System32\Recovery"
    Remove-Item $winre -Force
    New-Item -ItemType File -Path $winre -Force | Out-Null
    Write-Info 'WinRE removido.'
}

function Test-Pendencias {
    <#
      Confere se a imagem tem operações "pendentes" (coisas que o Windows só
      termina no primeiro boot, como ativar recursos opcionais). Lê o registro
      da imagem: chave PackagesPending do Component Based Servicing.
      Retorna $true se houver pendências.
    #>
    param([string]$Montagem)
    Invoke-Reg load 'HKLM\RB_CHK' "$Montagem\Windows\System32\config\SOFTWARE" | Out-Null
    try {
        return (Test-Path 'HKLM:\RB_CHK\Microsoft\Windows\CurrentVersion\Component Based Servicing\PackagesPending')
    } finally {
        [GC]::Collect(); [GC]::WaitForPendingFinalizers()
        Invoke-Reg unload 'HKLM\RB_CHK' | Out-Null
    }
}

function Reduce-WinSxS {
    <#
      O WinSxS guarda cópias de componentes para atualizações e reparos.
      Aqui criamos uma pasta nova só com o mínimo ($WinSxSParaManter),
      apagamos a original e renomeamos. Economiza vários GB.
      CONSEQUÊNCIA: o Windows não recebe mais atualizações nem recursos.
    #>
    param([string]$Montagem)
    $sxs = "$Montagem\Windows\WinSxS"
    $novo = "$Montagem\Windows\WinSxS_novo"
    if ($Simular) { Write-Info '[simulação] reduziria o WinSxS ao mínimo' 'DarkYellow'; return }
    Write-Info 'Tomando posse do WinSxS (demora vários minutos)...'
    Grant-AcessoTotal $sxs
    New-Item -ItemType Directory -Force $novo | Out-Null
    foreach ($filtro in $WinSxSParaManter) {
        Get-ChildItem $sxs -Directory -Filter $filtro -ErrorAction SilentlyContinue | ForEach-Object {
            robocopy.exe $_.FullName (Join-Path $novo $_.Name) /E /COPYALL /NFL /NDL /NJH /NJS /NP | Out-Null
        }
    }
    Write-Info 'Apagando o WinSxS original...'
    cmd.exe /c "rd /s /q `"$sxs`"" | Out-Null
    Rename-Item $novo 'WinSxS'
    Write-Info 'WinSxS reduzido.'
}

function Set-AjustesRegistro {
    <#
      Aplica todos os ajustes de registro na imagem. Cada bloco está comentado
      com o que faz. Nada aqui ativa o Windows nem burla licença.
    #>
    param([bool]$ComDefender, [string]$NivelAtual)

    # --- Instalar em PCs sem TPM 2.0 / Secure Boot / CPU suportada ---------
    # O instalador lê HKLM\SYSTEM\Setup\LabConfig; com esses valores ele
    # pula as verificações de hardware do Windows 11.
    foreach ($v in 'BypassTPMCheck', 'BypassSecureBootCheck', 'BypassRAMCheck', 'BypassStorageCheck', 'BypassCPUCheck') {
        Set-RegOffline SYSTEM 'Setup\LabConfig' $v 'REG_DWORD' 1
    }
    Set-RegOffline SYSTEM 'Setup\MoSetup' 'AllowUpgradesWithUnsupportedTPMOrCPU' 'REG_DWORD' 1
    # Esconde a marca d'água "requisitos do sistema não atendidos".
    foreach ($h in 'DEFAULT', 'NTUSER') {
        Set-RegOffline $h 'Control Panel\UnsupportedHardwareNotificationCache' 'SV1' 'REG_DWORD' 0
        Set-RegOffline $h 'Control Panel\UnsupportedHardwareNotificationCache' 'SV2' 'REG_DWORD' 0
    }

    # --- Conta local na instalação (sem obrigar conta Microsoft/internet) -
    Set-RegOffline SOFTWARE 'Microsoft\Windows\CurrentVersion\OOBE' 'BypassNRO' 'REG_DWORD' 1

    # --- Sem apps patrocinados / sugestões / propaganda -------------------
    $cdm = 'Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
    foreach ($v in 'ContentDeliveryAllowed', 'FeatureManagementEnabled', 'OemPreInstalledAppsEnabled',
                   'PreInstalledAppsEnabled', 'PreInstalledAppsEverEnabled', 'SilentInstalledAppsEnabled',
                   'SoftLandingEnabled', 'SubscribedContentEnabled', 'SystemPaneSuggestionsEnabled',
                   'SubscribedContent-310093Enabled', 'SubscribedContent-338388Enabled',
                   'SubscribedContent-338389Enabled', 'SubscribedContent-338393Enabled',
                   'SubscribedContent-353694Enabled', 'SubscribedContent-353696Enabled') {
        Set-RegOffline NTUSER $cdm $v 'REG_DWORD' 0
    }
    Remove-RegOffline NTUSER "$cdm\Subscriptions"
    Remove-RegOffline NTUSER "$cdm\SuggestedApps"
    Set-RegOffline SOFTWARE 'Policies\Microsoft\Windows\CloudContent' 'DisableWindowsConsumerFeatures' 'REG_DWORD' 1
    Set-RegOffline SOFTWARE 'Policies\Microsoft\Windows\CloudContent' 'DisableConsumerAccountStateContent' 'REG_DWORD' 1
    Set-RegOffline SOFTWARE 'Policies\Microsoft\Windows\CloudContent' 'DisableCloudOptimizedContent' 'REG_DWORD' 1
    Set-RegOffline SOFTWARE 'Policies\Microsoft\PushToInstall' 'DisablePushToInstall' 'REG_DWORD' 1
    # Menu Iniciar sem ícones fixados de propaganda.
    Set-RegOffline SOFTWARE 'Microsoft\PolicyManager\current\device\Start' 'ConfigureStartPins' 'REG_SZ' '{"pinnedList": [{}]}'

    # --- Impedir que o Windows reinstale Outlook, DevHome, Teams, Edge ----
    Set-RegOffline SOFTWARE 'Microsoft\Windows\CurrentVersion\WindowsUpdate\Orchestrator\UScheduler\OutlookUpdate' 'workCompleted' 'REG_DWORD' 1
    Set-RegOffline SOFTWARE 'Microsoft\Windows\CurrentVersion\WindowsUpdate\Orchestrator\UScheduler\DevHomeUpdate' 'workCompleted' 'REG_DWORD' 1
    Remove-RegOffline SOFTWARE 'Microsoft\WindowsUpdate\Orchestrator\UScheduler_Oobe\OutlookUpdate'
    Remove-RegOffline SOFTWARE 'Microsoft\WindowsUpdate\Orchestrator\UScheduler_Oobe\DevHomeUpdate'
    Set-RegOffline SOFTWARE 'Policies\Microsoft\Teams' 'DisableInstallation' 'REG_DWORD' 1
    Set-RegOffline SOFTWARE 'Policies\Microsoft\Windows\Windows Mail' 'PreventRun' 'REG_DWORD' 1
    Set-RegOffline SOFTWARE 'Microsoft\EdgeUpdate' 'DoNotUpdateToEdgeWithChromium' 'REG_DWORD' 1
    Remove-RegOffline SOFTWARE 'WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\Microsoft Edge'
    Remove-RegOffline SOFTWARE 'WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\Microsoft Edge Update'
    Set-ServicoOffline 'edgeupdate' 4
    Set-ServicoOffline 'edgeupdatem' 4
    # OneDrive: não instalar no primeiro login e não sincronizar.
    Invoke-Reg delete 'HKLM\RB_NTUSER\Software\Microsoft\Windows\CurrentVersion\Run' /v 'OneDriveSetup' /f | Out-Null
    Set-RegOffline SOFTWARE 'Policies\Microsoft\Windows\OneDrive' 'DisableFileSyncNGSC' 'REG_DWORD' 1

    # --- Sem Copilot, Recall, Widgets, Chat e pesquisa do Bing ------------
    Set-RegOffline SOFTWARE 'Policies\Microsoft\Windows\WindowsCopilot' 'TurnOffWindowsCopilot' 'REG_DWORD' 1
    Set-RegOffline NTUSER   'Software\Policies\Microsoft\Windows\WindowsCopilot' 'TurnOffWindowsCopilot' 'REG_DWORD' 1
    Set-RegOffline SOFTWARE 'Policies\Microsoft\Windows\WindowsAI' 'AllowRecallEnablement' 'REG_DWORD' 0
    Set-RegOffline SOFTWARE 'Policies\Microsoft\Windows\WindowsAI' 'DisableAIDataAnalysis' 'REG_DWORD' 1
    # Widgets: o app (MicrosoftWindows.Client.WebExperience) já foi removido.
    # As chaves "Dsh\AllowNewsAndInterests" e "TaskbarDa" são protegidas pela
    # Microsoft nesta build e não aceitam gravação - por isso não usamos.
    Set-RegOffline SOFTWARE 'Policies\Microsoft\Windows\Windows Chat' 'ChatIcon' 'REG_DWORD' 3
    Set-RegOffline NTUSER   'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'TaskbarMn' 'REG_DWORD' 0
    Set-RegOffline SOFTWARE 'Policies\Microsoft\Windows\Explorer' 'DisableSearchBoxSuggestions' 'REG_DWORD' 1
    Set-RegOffline NTUSER   'Software\Policies\Microsoft\Windows\Explorer' 'DisableSearchBoxSuggestions' 'REG_DWORD' 1
    Set-RegOffline SOFTWARE 'Policies\Microsoft\Windows\Windows Search' 'AllowCortana' 'REG_DWORD' 0
    Set-RegOffline SOFTWARE 'Policies\Microsoft\Windows\Windows Search' 'ConnectedSearchUseWeb' 'REG_DWORD' 0

    # --- Telemetria e privacidade ----------------------------------------
    Set-RegOffline SOFTWARE 'Policies\Microsoft\Windows\DataCollection' 'AllowTelemetry' 'REG_DWORD' 0
    Set-RegOffline SOFTWARE 'Policies\Microsoft\Windows\DataCollection' 'DoNotShowFeedbackNotifications' 'REG_DWORD' 1
    Set-RegOffline SOFTWARE 'Policies\Microsoft\Windows\AdvertisingInfo' 'DisabledByGroupPolicy' 'REG_DWORD' 1
    Set-RegOffline SOFTWARE 'Policies\Microsoft\Windows\System' 'EnableActivityFeed' 'REG_DWORD' 0
    Set-RegOffline SOFTWARE 'Policies\Microsoft\Windows\System' 'PublishUserActivities' 'REG_DWORD' 0
    Set-RegOffline SOFTWARE 'Policies\Microsoft\Windows\AppCompat' 'DisableInventory' 'REG_DWORD' 1
    Set-RegOffline SOFTWARE 'Policies\Microsoft\Windows\Windows Error Reporting' 'Disabled' 'REG_DWORD' 1
    Set-RegOffline NTUSER   'Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo' 'Enabled' 'REG_DWORD' 0
    Set-RegOffline NTUSER   'Software\Microsoft\Windows\CurrentVersion\Privacy' 'TailoredExperiencesWithDiagnosticDataEnabled' 'REG_DWORD' 0
    Set-RegOffline NTUSER   'Software\Microsoft\InputPersonalization' 'RestrictImplicitInkCollection' 'REG_DWORD' 1
    Set-RegOffline NTUSER   'Software\Microsoft\InputPersonalization' 'RestrictImplicitTextCollection' 'REG_DWORD' 1
    Set-RegOffline NTUSER   'Software\Microsoft\InputPersonalization\TrainedDataStore' 'HarvestContacts' 'REG_DWORD' 0
    Set-RegOffline NTUSER   'Software\Microsoft\Siuf\Rules' 'NumberOfSIUFInPeriod' 'REG_DWORD' 0
    Set-ServicoOffline 'DiagTrack' 4          # "Experiências do Usuário Conectado e Telemetria"
    Set-ServicoOffline 'dmwappushservice' 4   # roteamento de mensagens de telemetria
    # Otimização de Entrega: não usar sua internet para enviar updates a outros PCs.
    Set-RegOffline SOFTWARE 'Policies\Microsoft\Windows\DeliveryOptimization' 'DODownloadMode' 'REG_DWORD' 0

    # --- Espaço e criptografia -------------------------------------------
    # Desliga o "Armazenamento reservado" (~7 GB guardados para updates).
    Set-RegOffline SOFTWARE 'Microsoft\Windows\CurrentVersion\ReserveManager' 'ShippedWithReserves' 'REG_DWORD' 0
    # Não criptografa o disco automaticamente com BitLocker (evita perder dados
    # e ganha desempenho de disco). Você pode ligar manualmente depois.
    Set-RegOffline SYSTEM 'ControlSet001\Control\BitLocker' 'PreventDeviceEncryption' 'REG_DWORD' 1
    # Hibernação desligada: libera o hiberfil.sys (tamanho da sua RAM).
    Set-RegOffline SYSTEM 'ControlSet001\Control\Power' 'HibernateEnabled' 'REG_DWORD' 0
    Set-RegOffline SYSTEM 'ControlSet001\Control\Power' 'HibernateEnabledDefault' 'REG_DWORD' 0

    # --- Ajustes para JOGOS ------------------------------------------------
    # Agendamento de GPU acelerado por hardware (HAGS): menos latência em GPUs
    # modernas (NVIDIA série 10+ / AMD RX 5000+). 2 = ligado.
    Set-RegOffline SYSTEM 'ControlSet001\Control\GraphicsDrivers' 'HwSchMode' 'REG_DWORD' 2
    # Modo de Jogo ligado (prioriza o jogo em execução).
    Set-RegOffline NTUSER 'Software\Microsoft\GameBar' 'AutoGameModeEnabled' 'REG_DWORD' 1
    Set-RegOffline NTUSER 'Software\Microsoft\GameBar' 'AllowAutoGameMode' 'REG_DWORD' 1
    # Game DVR / gravação em segundo plano desligada (custa FPS). Também evita
    # o aviso "ms-gamingoverlay" já que a Xbox Game Bar foi removida.
    Set-RegOffline NTUSER 'System\GameConfigStore' 'GameDVR_Enabled' 'REG_DWORD' 0
    Set-RegOffline NTUSER 'Software\Microsoft\Windows\CurrentVersion\GameDVR' 'AppCaptureEnabled' 'REG_DWORD' 0
    Set-RegOffline SOFTWARE 'Policies\Microsoft\Windows\GameDVR' 'AllowGameDVR' 'REG_DWORD' 0
    Set-RegOffline NTUSER 'Software\Microsoft\GameBar' 'UseNexusForGameBarEnabled' 'REG_DWORD' 0
    # MMCSS (agendador multimídia): dá prioridade máxima a jogos e não limita a rede.
    $mm = 'Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile'
    Set-RegOffline SOFTWARE $mm 'SystemResponsiveness' 'REG_DWORD' 10
    Set-RegOffline SOFTWARE $mm 'NetworkThrottlingIndex' 'REG_DWORD' '0xffffffff'
    Set-RegOffline SOFTWARE "$mm\Tasks\Games" 'GPU Priority' 'REG_DWORD' 8
    Set-RegOffline SOFTWARE "$mm\Tasks\Games" 'Priority' 'REG_DWORD' 6
    Set-RegOffline SOFTWARE "$mm\Tasks\Games" 'Scheduling Category' 'REG_SZ' 'High'
    Set-RegOffline SOFTWARE "$mm\Tasks\Games" 'SFIO Priority' 'REG_SZ' 'High'
    # Mouse sem aceleração ("Aumentar precisão do ponteiro" desligado) - mira consistente.
    Set-RegOffline NTUSER 'Control Panel\Mouse' 'MouseSpeed' 'REG_SZ' '0'
    Set-RegOffline NTUSER 'Control Panel\Mouse' 'MouseThreshold1' 'REG_SZ' '0'
    Set-RegOffline NTUSER 'Control Panel\Mouse' 'MouseThreshold2' 'REG_SZ' '0'
    # Apps em segundo plano não rodam (exceto os que você abrir).
    Set-RegOffline SOFTWARE 'Policies\Microsoft\Windows\AppPrivacy' 'LetAppsRunInBackground' 'REG_DWORD' 2
    # Mostra extensões de arquivos (segurança: ver ".exe" disfarçado de ".pdf").
    Set-RegOffline NTUSER 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'HideFileExt' 'REG_DWORD' 0
    # Menu de contexto clássico (botão direito completo, sem "Mostrar mais opções").
    Set-RegOffline NTUSER 'Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32' '' 'REG_SZ' ''

    # --- Marca Robin Bug OS ------------------------------------------------
    # Aparece em Configurações > Sistema > Sobre (logo, fabricante, suporte).
    $oem = 'Microsoft\Windows\CurrentVersion\OEMInformation'
    Set-RegOffline SOFTWARE $oem 'Manufacturer' 'REG_SZ' $NomeSistema
    Set-RegOffline SOFTWARE $oem 'Model' 'REG_SZ' 'Windows 11 Pro para games - BUG, O Fora da Lei do Código'
    Set-RegOffline SOFTWARE $oem 'SupportURL' 'REG_SZ' 'https://www.youtube.com/@eusourobinbug'
    Set-RegOffline SOFTWARE $oem 'SupportHours' 'REG_SZ' '24h por dia (movido a café)'
    Set-RegOffline SOFTWARE $oem 'Logo' 'REG_SZ' 'C:\RobinBug\recursos\logo-oem.bmp'
    # "Registrado para" (aparece no winver).
    Set-RegOffline SOFTWARE 'Microsoft\Windows NT\CurrentVersion' 'RegisteredOwner' 'REG_SZ' 'Robin Bug'
    Set-RegOffline SOFTWARE 'Microsoft\Windows NT\CurrentVersion' 'RegisteredOrganization' 'REG_SZ' '@eusourobinbug'

    # Tela de bloqueio/login com a foto do telhado (funciona no Pro pelo
    # "PersonalizationCSP") e sem as fotos/propagandas do Spotlight.
    $csp = 'Microsoft\Windows\CurrentVersion\PersonalizationCSP'
    Set-RegOffline SOFTWARE $csp 'LockScreenImagePath' 'REG_SZ' 'C:\Windows\Web\Screen\robinbug-bloqueio.jpg'
    Set-RegOffline SOFTWARE $csp 'LockScreenImageUrl' 'REG_SZ' 'C:\Windows\Web\Screen\robinbug-bloqueio.jpg'
    Set-RegOffline SOFTWARE $csp 'LockScreenImageStatus' 'REG_DWORD' 1
    Set-RegOffline NTUSER $cdm 'RotatingLockScreenEnabled' 'REG_DWORD' 0
    Set-RegOffline NTUSER $cdm 'RotatingLockScreenOverlayEnabled' 'REG_DWORD' 0

    # Papel de parede inicial (o tema troca sozinho entre todas as fotos).
    Set-RegOffline NTUSER 'Control Panel\Desktop' 'WallPaper' 'REG_SZ' 'C:\Windows\Web\Wallpaper\RobinBug\robinbug-02.jpg'
    Set-RegOffline NTUSER 'Control Panel\Desktop' 'WallpaperStyle' 'REG_SZ' '10'
    Set-RegOffline NTUSER 'Control Panel\Desktop' 'TileWallpaper' 'REG_SZ' '0'
    # Modo escuro no sistema e nos apps (combina com o vermelho/azul do Bug).
    Set-RegOffline NTUSER 'Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' 'AppsUseLightTheme' 'REG_DWORD' 0
    Set-RegOffline NTUSER 'Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' 'SystemUsesLightTheme' 'REG_DWORD' 0

    # Sem a animação "Olá / Isso pode levar alguns minutos" no 1º login:
    # no lugar dela entra a tela de boas-vindas do Robin Bug.
    Set-RegOffline SOFTWARE 'Microsoft\Windows NT\CurrentVersion\Winlogon' 'EnableFirstLogonAnimation' 'REG_DWORD' 0
    Set-RegOffline SOFTWARE 'Microsoft\Windows\CurrentVersion\Policies\System' 'EnableFirstLogonAnimation' 'REG_DWORD' 0
    # RunOnce do perfil padrão: roda UMA vez no primeiro login de cada usuário.
    Set-RegOffline NTUSER 'Software\Microsoft\Windows\CurrentVersion\RunOnce' 'RobinBugBoasVindas' 'REG_SZ' `
        'powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -WindowStyle Hidden -File "C:\RobinBug\boas-vindas.ps1"'

    # Menu Iniciar clássico (Open-Shell, estilo Windows 7) já configurado:
    # tema escuro "Midnight", botão Iniciar com o rosto do Bug e sem a janela
    # de configuração na primeira vez (ShowedStyle2 = 1).
    $os = 'Software\OpenShell\StartMenu\Settings'
    Set-RegOffline NTUSER $os 'MenuStyle' 'REG_SZ' 'Win7'
    Set-RegOffline NTUSER $os 'SkinW7' 'REG_SZ' 'Midnight'
    Set-RegOffline NTUSER $os 'StartButtonType' 'REG_SZ' 'CustomButton'
    Set-RegOffline NTUSER $os 'StartButtonPath' 'REG_SZ' 'C:\RobinBug\recursos\botao-iniciar.png'
    Set-RegOffline NTUSER $os 'EnableStartButton' 'REG_DWORD' 1
    Set-RegOffline NTUSER $os 'ShowedStyle2' 'REG_DWORD' 1

    # --- Tema dark do Bug: ícones, ponteiros e nomes -------------------------
    # Ícones gerados pelo Ferramentas\gerar-tema.ps1, em C:\Windows\Resources\Themes\RobinBug.
    $ico = 'C:\Windows\Resources\Themes\RobinBug'
    # "Shell Icons" troca o ícone padrão de TODAS as pastas (3 = fechada, 4 = aberta).
    $si = 'Microsoft\Windows\CurrentVersion\Explorer\Shell Icons'
    Set-RegOffline SOFTWARE $si '3' 'REG_SZ' "$ico\pasta.ico,0"
    Set-RegOffline SOFTWARE $si '4' 'REG_SZ' "$ico\pasta-aberta.ico,0"
    Set-RegOffline SOFTWARE $si '8' 'REG_SZ' "$ico\disco.ico,0"
    Set-RegOffline SOFTWARE 'Microsoft\Windows\CurrentVersion\Explorer\DriveIcons\C\DefaultIcon' '' 'REG_SZ' "$ico\disco.ico,0"
    # Nomes: "Este Computador" vira "QG do Bug" e a Lixeira vira "Lixeira do Bug".
    Set-RegOffline NTUSER 'Software\Microsoft\Windows\CurrentVersion\Explorer\CLSID\{20D04FE0-3AEA-1069-A2D8-08002B30309D}' '' 'REG_SZ' 'QG do Bug'
    Set-RegOffline NTUSER 'Software\Microsoft\Windows\CurrentVersion\Explorer\CLSID\{645FF040-5081-101B-9F08-00AA002F954E}' '' 'REG_SZ' 'Lixeira do Bug'
    # Ponteiros do mouse: grava o esquema "Robin Bug OS" (aparece em
    # Configurações > Mouse > Ponteiros) e já deixa ele ativo no perfil padrão.
    $cur = '%SystemRoot%\Cursors\RobinBug'
    $ponteiros = [ordered]@{
        'Arrow' = "$cur\seta.cur"; 'Help' = "$cur\ajuda.cur"; 'AppStarting' = "$cur\trabalhando.ani"; 'Wait' = "$cur\ocupado.ani"
        'Crosshair' = "$cur\mira.cur"; 'IBeam' = "$cur\texto.cur"; 'NWPen' = '%SystemRoot%\Cursors\pen_r.cur'; 'No' = "$cur\proibido.cur"
        'SizeNS' = "$cur\redimensionar-vertical.cur"; 'SizeWE' = "$cur\redimensionar-horizontal.cur"
        'SizeNWSE' = "$cur\redimensionar-diagonal1.cur"; 'SizeNESW' = "$cur\redimensionar-diagonal2.cur"
        'SizeAll' = "$cur\mover.cur"; 'UpArrow' = '%SystemRoot%\Cursors\up_r.cur'; 'Hand' = "$cur\mao.cur"
        'Pin' = '%SystemRoot%\Cursors\pin_r.cur'; 'Person' = '%SystemRoot%\Cursors\person_r.cur'
    }
    foreach ($k in $ponteiros.Keys) { Set-RegOffline NTUSER 'Control Panel\Cursors' $k 'REG_EXPAND_SZ' $ponteiros[$k] }
    Set-RegOffline NTUSER 'Control Panel\Cursors' '' 'REG_SZ' 'Robin Bug OS'
    Set-RegOffline NTUSER 'Control Panel\Cursors' 'Scheme Source' 'REG_DWORD' 2
    # Ordem do esquema exigida pelo Windows (vírgulas; o 15º item fica vazio).
    $ordem = 'Arrow', 'Help', 'AppStarting', 'Wait', 'Crosshair', 'IBeam', 'NWPen', 'No', 'SizeNS', 'SizeWE', 'SizeNWSE', 'SizeNESW', 'SizeAll', 'UpArrow'
    $esquema = (($ordem | ForEach-Object { $ponteiros[$_] }) + @($ponteiros['Hand'], $ponteiros['Pin'], $ponteiros['Person'])) -join ','
    Set-RegOffline SOFTWARE 'Microsoft\Windows\CurrentVersion\Control Panel\Cursors\Schemes' 'Robin Bug OS' 'REG_EXPAND_SZ' $esquema
    # Tema do Bug como tema PADRÃO do Windows. Sem isso, no primeiro login o
    # Windows aplicava o aero.theme por cima do perfil e o Bug sumia
    # (papel de parede, cor e ponteiros voltavam ao normal).
    $temaArq = '%SystemRoot%\Resources\Themes\robinbug.theme'
    Set-RegOffline SOFTWARE 'Microsoft\Windows\CurrentVersion\Themes' 'InstallTheme' 'REG_EXPAND_SZ' $temaArq
    Set-RegOffline SOFTWARE 'Microsoft\Windows\CurrentVersion\Themes' 'DefaultTheme' 'REG_EXPAND_SZ' $temaArq
    Set-RegOffline NTUSER 'Software\Microsoft\Windows\CurrentVersion\Themes' 'CurrentTheme' 'REG_SZ' 'C:\Windows\Resources\Themes\robinbug.theme'
    # Cor de destaque vermelha já no perfil padrão.
    Set-RegOffline NTUSER 'Software\Microsoft\Windows\DWM' 'AccentColor' 'REG_DWORD' '0xff2311e8'
    Set-RegOffline NTUSER 'Software\Microsoft\Windows\DWM' 'ColorizationColor' 'REG_DWORD' '0xc4e81123'
    Set-RegOffline NTUSER 'Software\Microsoft\Windows\CurrentVersion\Explorer\Accent' 'AccentColorMenu' 'REG_DWORD' '0xff2311e8'
    # E, para garantir, o tema é aplicado de novo com o usuário já logado
    # (tema-usuario.ps1). Fica em Run (não RunOnce): o script tenta a cada
    # login até conferir que tudo entrou, e aí se tira da lista sozinho.
    Set-RegOffline NTUSER 'Software\Microsoft\Windows\CurrentVersion\Run' 'RobinBugTema' 'REG_SZ' `
        'powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "C:\RobinBug\tema-usuario.ps1"'

    # --- Firewall e UAC (pedidos do Robin Bug) -------------------------------
    if ($SemFirewall) {
        foreach ($perfil in 'DomainProfile', 'StandardProfile', 'PublicProfile') {
            Set-RegOffline SYSTEM "ControlSet001\Services\SharedAccess\Parameters\FirewallPolicy\$perfil" 'EnableFirewall' 'REG_DWORD' 0
            Set-RegOffline SYSTEM "ControlSet001\Services\SharedAccess\Parameters\FirewallPolicy\$perfil" 'DisableNotifications' 'REG_DWORD' 1
        }
        # Sem o aviso "o firewall está desligado" da Segurança do Windows.
        Set-RegOffline SOFTWARE 'Policies\Microsoft\Windows Defender Security Center\Notifications' 'DisableEnhancedNotifications' 'REG_DWORD' 1
        Set-RegOffline SOFTWARE 'Microsoft\Windows Defender Security Center\Notifications' 'DisableNotifications' 'REG_DWORD' 1
        Write-Info 'Firewall do Windows: desligado'
    }
    if ($UACNuncaNotificar) {
        $uac = 'Microsoft\Windows\CurrentVersion\Policies\System'
        Set-RegOffline SOFTWARE $uac 'ConsentPromptBehaviorAdmin' 'REG_DWORD' 0   # 0 = eleva sem perguntar
        Set-RegOffline SOFTWARE $uac 'PromptOnSecureDesktop' 'REG_DWORD' 0        # sem a tela escurecida
        Set-RegOffline SOFTWARE $uac 'EnableLUA' 'REG_DWORD' 1                    # UAC continua existindo (apps modernos precisam)
        Write-Info 'UAC: nunca notificar'
    }

    # --- Windows Defender (só na variante SemDefender) --------------------
    if (-not $ComDefender) {
        foreach ($s in $ServicosDefender) { Set-ServicoOffline $s 4 }
        # Políticas que desligam o Defender e o SmartScreen.
        Set-RegOffline SOFTWARE 'Policies\Microsoft\Windows Defender' 'DisableAntiSpyware' 'REG_DWORD' 1
        Set-RegOffline SOFTWARE 'Policies\Microsoft\Windows Defender\Real-Time Protection' 'DisableRealtimeMonitoring' 'REG_DWORD' 1
        Set-RegOffline SOFTWARE 'Policies\Microsoft\Windows Defender\Spynet' 'SpynetReporting' 'REG_DWORD' 0
        Set-RegOffline SOFTWARE 'Policies\Microsoft\Windows Defender\Spynet' 'SubmitSamplesConsent' 'REG_DWORD' 2
        Set-RegOffline SOFTWARE 'Policies\Microsoft\Windows\System' 'EnableSmartScreen' 'REG_DWORD' 0
        Set-RegOffline SOFTWARE 'Microsoft\Windows\CurrentVersion\Explorer' 'SmartScreenEnabled' 'REG_SZ' 'Off'
        Set-RegOffline SOFTWARE 'Policies\Microsoft\MRT' 'DontOfferThroughWUAU' 'REG_DWORD' 1
        # Remove o ícone da Segurança do Windows da inicialização.
        Invoke-Reg delete 'HKLM\RB_SOFTWARE\Microsoft\Windows\CurrentVersion\Run' /v 'SecurityHealth' /f | Out-Null
        $paginas = 'hide:windowsdefender'
    } else {
        $paginas = ''
    }

    # --- Windows Update ----------------------------------------------------
    if ($NivelAtual -eq 'Extremo') {
        # Sem WinSxS completo, as atualizações falhariam em loop. Então o
        # Windows Update é desligado. (O Defender, se existir, pode atualizar
        # as definições pelo Toolbox, que não depende do Windows Update.)
        # IMPORTANTE: NÃO desligamos aqui na imagem. Se o Windows Update já
        # estiver desligado durante a instalação, a tarefa "Schedule Scan
        # Static Task" nasce desativada e a tela de configuração inicial
        # (etapa ZDP) falha com "A tarefa está desabilitada", mostrando
        # "Por que meu computador foi reiniciado?" em loop. Por isso quem
        # desliga é o primeiro-boot.ps1, que roda DEPOIS dessa tela.
        if ($paginas) { $paginas += ';windowsupdate' } else { $paginas = 'hide:windowsupdate' }
    } else {
        # No Lite: atualizações continuam, mas drivers não são trocados
        # automaticamente (você instala o driver de vídeo que quiser).
        Set-RegOffline SOFTWARE 'Policies\Microsoft\Windows\WindowsUpdate' 'ExcludeWUDriversInQualityUpdate' 'REG_DWORD' 1
    }
    if ($paginas) {
        Set-RegOffline SOFTWARE 'Microsoft\Windows\CurrentVersion\Policies\Explorer' 'SettingsPageVisibility' 'REG_SZ' $paginas
    }
}

function Set-ArquivosExtras {
    <#
      Copia para dentro da imagem:
       - O Robin Bug Toolbox em C:\RobinBug
       - SetupComplete.cmd: o Windows roda este arquivo sozinho (como SYSTEM)
         no fim da instalação. Ele chama o primeiro-boot.ps1.
       - autounattend.xml em Sysprep (responde partes da instalação).
    #>
    param([string]$Montagem, [string]$PastaIso, [bool]$ComDefender, [string]$NivelAtual)
    if ($Simular) { Write-Info '[simulação] copiaria Toolbox, marca, imagens, SetupComplete e autounattend' 'DarkYellow'; return }
    $raiz = Split-Path $PSScriptRoot -Parent
    $destToolbox = "$Montagem\RobinBug"
    New-Item -ItemType Directory -Force "$destToolbox\recursos" | Out-Null
    Copy-Item "$raiz\Toolbox\*" $destToolbox -Recurse -Force -Exclude 'logs'
    if (Test-Path "$raiz\GUIA.md") { Copy-Item "$raiz\GUIA.md" $destToolbox -Force }
    Copy-Item "$raiz\marca.json" $destToolbox -Force
    Copy-Item "$PSScriptRoot\boas-vindas.ps1" $destToolbox -Force
    foreach ($f in 'botao-iniciar.png', 'robinbug.ico', 'logo-oem.bmp', 'perfil-grande.png', 'OpenShellSetup.exe') {
        if (Test-Path "$Recursos\$f") { Copy-Item "$Recursos\$f" "$destToolbox\recursos" -Force }
    }
    Write-Info 'Toolbox, marca e tela de boas-vindas copiados para C:\RobinBug'

    # Papéis de parede: pasta própria + tema que troca as fotos sozinho.
    $wall = "$Montagem\Windows\Web\Wallpaper\RobinBug"
    New-Item -ItemType Directory -Force $wall | Out-Null
    Copy-Item "$Recursos\papeis-de-parede\*.jpg" $wall -Force
    Copy-Item "$PSScriptRoot\robinbug.theme" "$Montagem\Windows\Resources\Themes\robinbug.theme" -Force
    # Troca também o papel de parede padrão do Windows (caso o tema não
    # seja aplicado, o Windows mostra o Bug do mesmo jeito).
    foreach ($padrao in @(Get-ChildItem "$Montagem\Windows\Web\Wallpaper\Windows\*.jpg", "$Montagem\Windows\Web\4K\Wallpaper\Windows\*.jpg" -ErrorAction SilentlyContinue)) {
        Grant-AcessoTotal $padrao.FullName
        Copy-Item "$wall\robinbug-02.jpg" $padrao.FullName -Force
    }
    # Tela de bloqueio: arquivo próprio + substitui a imagem padrão (img100).
    Copy-Item "$Recursos\tela-de-bloqueio.jpg" "$Montagem\Windows\Web\Screen\robinbug-bloqueio.jpg" -Force
    foreach ($padrao in @(Get-ChildItem "$Montagem\Windows\Web\Screen\img10*.jpg", "$Montagem\Windows\Web\Screen\img10*.png" -ErrorAction SilentlyContinue)) {
        Grant-AcessoTotal $padrao.FullName
        Copy-Item "$Recursos\tela-de-bloqueio.jpg" $padrao.FullName -Force
    }
    Write-Info "Papéis de parede ($((Get-ChildItem $wall).Count)) e tela de bloqueio instalados"

    # Tema dark do Bug: ícones, ponteiros do mouse e script do usuário.
    $temaIco = "$Montagem\Windows\Resources\Themes\RobinBug"
    $temaCur = "$Montagem\Windows\Cursors\RobinBug"
    New-Item -ItemType Directory -Force $temaIco, $temaCur | Out-Null
    Copy-Item "$Recursos\tema\icones\*.ico" $temaIco -Force
    Copy-Item "$Recursos\tema\cursores\*" $temaCur -Force
    Copy-Item "$PSScriptRoot\tema-usuario.ps1" $destToolbox -Force
    Write-Info "Tema dark: $((Get-ChildItem $temaIco).Count) ícones e $((Get-ChildItem $temaCur).Count) ponteiros do mouse"

    # Foto de perfil padrão (todo usuário novo nasce com o rosto do Bug).
    $fotos = "$Montagem\ProgramData\Microsoft\User Account Pictures"
    New-Item -ItemType Directory -Force $fotos | Out-Null
    Grant-AcessoTotal $fotos
    Copy-Item "$Recursos\fotos-de-perfil\*" $fotos -Force
    Write-Info 'Foto de perfil do Bug instalada'
    # Grava qual variante é, para o Toolbox saber.
    @{ Variante = $(if ($ComDefender) { 'ComDefender' } else { 'SemDefender' }); Nivel = $NivelAtual; Criado = (Get-Date).ToString('s')
       SemFirewall = $SemFirewall; UACNuncaNotificar = $UACNuncaNotificar } |
        ConvertTo-Json | Set-Content "$destToolbox\versao.json" -Encoding UTF8

    $scripts = "$Montagem\Windows\Setup\Scripts"
    New-Item -ItemType Directory -Force $scripts | Out-Null
    Copy-Item "$PSScriptRoot\primeiro-boot.ps1" $scripts -Force
    $cmd = "@echo off`r`npowershell.exe -NoProfile -ExecutionPolicy Bypass -File `"%WINDIR%\Setup\Scripts\primeiro-boot.ps1`" > `"%WINDIR%\Setup\Scripts\primeiro-boot.log`" 2>&1`r`n"
    [IO.File]::WriteAllText("$scripts\SetupComplete.cmd", $cmd, [Text.Encoding]::ASCII)

    # Runtimes de jogos e apps do Bug: o primeiro-boot.ps1 instala e apaga.
    if ($IncluirRuntimes -and (Test-Path "$Recursos\runtimes\runtimes.json")) {
        Copy-Item "$Recursos\runtimes" "$scripts\runtimes" -Recurse -Force
        Write-Info "Runtimes de jogos: $(@(Get-Content "$Recursos\runtimes\runtimes.json" -Raw | ConvertFrom-Json).Count) instaladores"
    } elseif ($IncluirRuntimes) { Write-Info 'AVISO: sem recursos\runtimes; a ISO vai sem os runtimes de jogos.' 'Yellow' }
    if ($IncluirApps -and (Test-Path "$Recursos\apps\apps.json")) {
        Copy-Item "$Recursos\apps" "$scripts\apps" -Recurse -Force
        Write-Info "Apps do Bug: $((@(Get-Content "$Recursos\apps\apps.json" -Raw | ConvertFrom-Json) | ForEach-Object { $_.Nome }) -join ', ')"
    } elseif ($IncluirApps) { Write-Info 'AVISO: sem recursos\apps; a ISO vai sem o navegador e o BugTorrent.' 'Yellow' }

    Copy-Item "$PSScriptRoot\autounattend.xml" "$Montagem\Windows\System32\Sysprep\autounattend.xml" -Force
    Copy-Item "$PSScriptRoot\autounattend.xml" "$PastaIso\autounattend.xml" -Force
}

function Edit-BootWim {
    <#
      O boot.wim é o "instalador" que roda quando você dá boot pelo pendrive.
      Aplicamos nele também as chaves LabConfig, para o instalador não
      recusar PCs sem TPM 2.0 / Secure Boot. O índice 2 é o Windows Setup.
    #>
    param([string]$PastaIso, [string]$Montagem)
    Write-Etapa 'Ajustando o instalador (boot.wim)'
    if ($Simular) { Write-Info '[simulação] aplicaria LabConfig no boot.wim' 'DarkYellow'; return }
    $boot = "$PastaIso\sources\boot.wim"
    # Fundo usado quando o instalador é aberto de dentro do Windows (setup.exe).
    if (Test-Path "$PastaIso\sources\background_cli.bmp") {
        Copy-Item "$Recursos\instalador.bmp" "$PastaIso\sources\background_cli.bmp" -Force
    }
    # A pasta de montagem precisa existir e estar vazia antes do DISM montar.
    if (Test-Path $Montagem) { Remove-Item $Montagem -Recurse -Force -ErrorAction SilentlyContinue }
    New-Item -ItemType Directory -Force $Montagem | Out-Null
    Invoke-Dism @('/Mount-Image', "/ImageFile:$boot", '/Index:2', "/MountDir:$Montagem") | Out-Null
    try {
        Invoke-Reg load 'HKLM\RB_SYSTEM' "$Montagem\Windows\System32\config\SYSTEM" | Out-Null
        $script:HivesCarregadas = @('RB_SYSTEM')
        foreach ($v in 'BypassTPMCheck', 'BypassSecureBootCheck', 'BypassRAMCheck', 'BypassStorageCheck', 'BypassCPUCheck') {
            Set-RegOffline SYSTEM 'Setup\LabConfig' $v 'REG_DWORD' 1
        }
        Dismount-Hives
        # Fundo do instalador com o Bug no telhado (no lugar do azul padrão).
        foreach ($f in "$Montagem\sources\background.bmp", "$Montagem\Windows\System32\setup.bmp") {
            if (Test-Path $f) { Grant-AcessoTotal $f; Copy-Item "$Recursos\instalador.bmp" $f -Force }
        }
        Write-Info 'Fundo do instalador trocado pelo Robin Bug'
        Invoke-Dism @('/Unmount-Image', "/MountDir:$Montagem", '/Commit') | Out-Null
    } catch {
        Dismount-Hives
        Invoke-Dism @('/Unmount-Image', "/MountDir:$Montagem", '/Discard') -PermitirFalha | Out-Null
        throw
    }
}

function New-Iso {
    <#
      Gera a ISO inicializável (BIOS antigo + UEFI) com o oscdimg.
       -m  permite imagens grandes      -o  economiza arquivos duplicados
       -u2 -udfver102  sistema de arquivos UDF (aceita arquivos > 4 GB)
       -bootdata  setor de boot BIOS (etfsboot.com) e UEFI (efisys.bin)
    #>
    param([string]$PastaIso, [string]$ArquivoIso, [string]$Rotulo)
    $oscdimg = Get-Oscdimg
    $boot = "2#p0,e,b$PastaIso\boot\etfsboot.com#pEF,e,b$PastaIso\efi\microsoft\boot\efisys.bin"
    & $oscdimg '-m' '-o' '-u2' '-udfver102' "-l$Rotulo" "-bootdata:$boot" "$PastaIso" "$ArquivoIso" | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "oscdimg falhou (código $LASTEXITCODE)" }
}

function Build-Variante {
    <#
      Faz TODO o processo para uma variante (ComDefender ou SemDefender):
      copia a base, exporta o Pro, edita, compacta e gera a ISO.
    #>
    param([string]$Variante, [string]$Base, [string]$WimOriginal, [int]$Indice)

    $comDefender = ($Variante -eq 'ComDefender')
    $pastaIso = Join-Path $PastaTrabalho "iso_$Variante"
    $montagem = Join-Path $PastaTrabalho 'montagem'
    $nomeIso = "RobinBugOS_Win11_Pro_${Nivel}_$Variante.iso"

    Write-Etapa "VARIANTE: $Variante  |  NÍVEL: $Nivel"

    if (-not $Simular) {
        Write-Info 'Copiando a base da ISO...'
        if (Test-Path $pastaIso) { cmd.exe /c "rd /s /q `"$pastaIso`"" | Out-Null }
        robocopy.exe "$Base" "$pastaIso" /E /NFL /NDL /NJH /NJS /NP | Out-Null
        if ($LASTEXITCODE -ge 8) { throw "robocopy falhou com código $LASTEXITCODE" }

        Write-Info 'Exportando somente a edição Pro...'
        $wim = "$pastaIso\sources\install.wim"
        Invoke-Dism @('/Export-Image', "/SourceImageFile:$WimOriginal", "/SourceIndex:$Indice",
                      "/DestinationImageFile:$wim", '/Compress:max', '/CheckIntegrity') | Out-Null
    } else {
        $wim = $WimOriginal
    }

    New-Item -ItemType Directory -Force $montagem | Out-Null
    Write-Etapa 'Montando a imagem do Windows (pode demorar)'
    if ($Simular) {
        Invoke-Dism @('/Mount-Image', "/ImageFile:$wim", "/Index:$Indice", "/MountDir:$montagem", '/ReadOnly') | Out-Null
    } else {
        Invoke-Dism @('/Mount-Image', "/ImageFile:$wim", '/Index:1', "/MountDir:$montagem") | Out-Null
    }

    $sucesso = $false
    try {
        # Idioma da imagem (ex.: pt-BR), usado nos pacotes de idioma.
        # Lido dos metadados do WIM (mais confiável que "dism /Get-Intl").
        $idioma = 'pt-BR'
        try { $idioma = (Get-InfoWim -Wim $wim -Indice $(if ($Simular) { $Indice } else { 1 })).Idioma } catch { }
        Write-Info "Idioma da imagem: $idioma"

        Write-Etapa 'Removendo aplicativos (AppX)'
        Remove-AppsProvisionados -Montagem $montagem -ComDefender $comDefender

        Write-Etapa 'Removendo pacotes do sistema'
        Remove-PacotesSistema -Montagem $montagem -ComDefender $comDefender -Idioma $idioma

        if ($AtivarNet35 -and $Nivel -eq 'Extremo') {
            # Ativar o .NET 3.5 com a imagem desligada deixa uma operação
            # "pendente" que o Windows termina no 1º boot. No Extremo os
            # arquivos para isso (WinSxS) são apagados, e a instalação falha
            # perto dos 50%. Por isso o .NET 3.5 só existe no nível Lite.
            Write-Info 'AVISO: .NET 3.5 não é compatível com o nível Extremo (só no Lite). Pulando.' 'Yellow'
        } elseif ($AtivarNet35) {
            Write-Etapa 'Ativando o .NET Framework 3.5 (jogos antigos)'
            if ($Simular) { Write-Info '[simulação] ativaria NetFx3' 'DarkYellow' }
            else {
                Invoke-Dism @("/Image:$montagem", '/Enable-Feature', '/FeatureName:NetFx3', '/All',
                              "/Source:$pastaIso\sources\sxs", '/LimitAccess') -PermitirFalha | Out-Null
            }
        }

        Write-Etapa 'Removendo Edge, WebView2 e OneDrive'
        Remove-EdgeOneDrive -Montagem $montagem
        if (-not $comDefender) {
            Write-Etapa 'Removendo arquivos do Windows Defender'
            Remove-ArquivosDefender -Montagem $montagem
        }

        Write-Etapa 'Aplicando ajustes no registro'
        if (-not $Simular) {
            Mount-Hives -Montagem $montagem
            try { Set-AjustesRegistro -ComDefender $comDefender -NivelAtual $Nivel }
            finally { Dismount-Hives }
        } else {
            Write-Info '[simulação] aplicaria todos os ajustes de registro' 'DarkYellow'
        }

        Write-Etapa 'Copiando Toolbox e scripts de primeiro boot'
        Set-ArquivosExtras -Montagem $montagem -PastaIso $pastaIso -ComDefender $comDefender -NivelAtual $Nivel

        if (-not $Simular) {
            Write-Etapa 'Limpando componentes antigos (ResetBase)'
            Invoke-Dism @("/Image:$montagem", '/Cleanup-Image', '/StartComponentCleanup', '/ResetBase') -PermitirFalha | Out-Null
        }

        if ($Nivel -eq 'Extremo') {
            Write-Etapa 'Nível Extremo: removendo WinRE e reduzindo WinSxS'
            Remove-WinRE -Montagem $montagem
            if (-not $Simular -and (Test-Pendencias -Montagem $montagem)) {
                # Segurança: com operações pendentes, apagar o WinSxS geraria
                # uma ISO que trava na instalação. Melhor uma ISO maior que funciona.
                Write-Info 'AVISO: a imagem tem operações pendentes; o WinSxS NÃO será reduzido (evita erro na instalação).' 'Yellow'
            } else {
                Reduce-WinSxS -Montagem $montagem
            }
        }
        $sucesso = $true
    } finally {
        Dismount-Hives
        Write-Etapa 'Desmontando a imagem'
        if ($Simular -or -not $sucesso) {
            Invoke-Dism @('/Unmount-Image', "/MountDir:$montagem", '/Discard') -PermitirFalha | Out-Null
        } else {
            Invoke-Dism @('/Unmount-Image', "/MountDir:$montagem", '/Commit') | Out-Null
        }
    }

    if ($Simular) { return }

    Write-Etapa 'Compactando a imagem final'
    $wimFinal = "$pastaIso\sources\install_final"
    if ($CompactarESD) {
        Invoke-Dism @('/Export-Image', "/SourceImageFile:$wim", '/SourceIndex:1',
                      "/DestinationImageFile:$wimFinal.esd", '/Compress:recovery') | Out-Null
        Remove-Item $wim -Force
        Rename-Item "$wimFinal.esd" 'install.esd'
    } else {
        Invoke-Dism @('/Export-Image', "/SourceImageFile:$wim", '/SourceIndex:1',
                      "/DestinationImageFile:$wimFinal.wim", '/Compress:max') | Out-Null
        Remove-Item $wim -Force
        Rename-Item "$wimFinal.wim" 'install.wim'
    }

    Write-Etapa 'Gerando a ISO'
    $saida = Join-Path $PastaSaida $nomeIso
    New-Iso -PastaIso $pastaIso -ArquivoIso $saida -Rotulo 'ROBINBUG_OS'
    $tamanho = [math]::Round((Get-Item $saida).Length / 1GB, 2)
    Write-Info "PRONTO: $saida ($tamanho GB)" 'Green'
    cmd.exe /c "rd /s /q `"$pastaIso`"" | Out-Null
}

# ============================================================================
#  PROGRAMA PRINCIPAL
# ============================================================================

Write-Host ''
Write-Host '   ____       _     _         ____              ' -ForegroundColor Red
Write-Host '  |  _ \ ___ | |__ (_)_ __   | __ ) _   _  __ _ ' -ForegroundColor Red
Write-Host '  | |_) / _ \| ''_ \| | ''_ \  |  _ \| | | |/ _` |' -ForegroundColor Red
Write-Host '  |  _ < (_) | |_) | | | | | | |_) | |_| | (_| |' -ForegroundColor Blue
Write-Host '  |_| \_\___/|_.__/|_|_| |_| |____/ \__,_|\__, |' -ForegroundColor Blue
Write-Host '        O S  -  BUILDER do Windows 11 Pro   |___/ ' -ForegroundColor Blue
Write-Host '        BUG — O Fora da Lei do Código' -ForegroundColor Red
Write-Host "        $Assinatura" -ForegroundColor Cyan
Write-Host ''

if (-not (Test-Administrador)) {
    Write-Host 'Abra o PowerShell como ADMINISTRADOR e rode o script de novo.' -ForegroundColor Red
    exit 1
}

# Descobre a ISO automaticamente, se não foi informada.
if (-not $Iso) {
    $candidata = Get-ChildItem (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) -Filter '*.iso' |
        Where-Object { $_.Name -notlike 'RobinBugOS_*' -and $_.Name -notlike 'RobinHood_*' } | Select-Object -First 1
    if (-not $candidata) { Write-Host 'Nenhuma ISO encontrada. Use -Iso "caminho\da\iso".' -ForegroundColor Red; exit 1 }
    $Iso = $candidata.FullName
}
if (-not $PastaSaida) { $PastaSaida = Split-Path $Iso -Parent }

# Confere se as imagens da marca estão na pasta "recursos".
# O Open-Shell é OPCIONAL e não vem no pacote: sem ele, o menu Iniciar
# continua o do Windows (veja THIRD_PARTY_NOTICES.md).
$faltando = @(@('instalador.bmp', 'tela-de-bloqueio.jpg', 'botao-iniciar.png', 'robinbug.ico', 'logo-oem.bmp',
                'perfil-grande.png', 'papeis-de-parede\robinbug-02.jpg', 'fotos-de-perfil\user.png',
                'tema\icones\pasta.ico', 'tema\icones\este-pc.ico', 'tema\cursores\seta.cur', 'tema\cursores\ocupado.ani') |
    Where-Object { -not (Test-Path (Join-Path $Recursos $_)) })
foreach ($f in 'boas-vindas.ps1', 'robinbug.theme', 'autounattend.xml', 'primeiro-boot.ps1', 'tema-usuario.ps1') {
    if (-not (Test-Path (Join-Path $PSScriptRoot $f))) { $faltando += $f }
}
if ($faltando) {
    Write-Host "Faltam arquivos: $($faltando -join ', ')" -ForegroundColor Red
    Write-Host 'Rode antes: powershell -STA -ExecutionPolicy Bypass -File ..\Ferramentas\gerar-imagens.ps1' -ForegroundColor Yellow
    Write-Host '       e:   powershell -STA -ExecutionPolicy Bypass -File ..\Ferramentas\gerar-tema.ps1' -ForegroundColor Yellow
    exit 1
}
# Se você colocou o Open-Shell por conta própria, ele precisa ser o oficial
# (mesmo SHA-256 do GitHub, v4.4.198); senão o build para por segurança.
if ((Test-Path (Join-Path $Recursos 'OpenShellSetup.exe')) -and (Get-FileHash (Join-Path $Recursos 'OpenShellSetup.exe')).Hash -ne 'A4D2D4459DE55B5E962BA2A14F7BB794170511649138173DFA72949837B48C3F') {
    Write-Host 'OpenShellSetup.exe não confere com o oficial do GitHub (v4.4.198). Abortado.' -ForegroundColor Red
    exit 1
}
# Runtimes de jogos e apps do Bug: se ainda não foram preparados, prepara agora.
$ferramentas = Join-Path (Split-Path $PSScriptRoot -Parent) 'Ferramentas'
if ($IncluirRuntimes -and -not $Simular -and -not (Test-Path (Join-Path $Recursos 'runtimes\runtimes.json'))) {
    Write-Info 'Baixando os runtimes de jogos (só na primeira vez)...' 'Cyan'
    try { & (Join-Path $ferramentas 'baixar-runtimes.ps1') } catch { Write-Info "AVISO: runtimes não baixados: $($_.Exception.Message)" 'Yellow' }
}
if ($IncluirApps -and -not $Simular -and -not (Test-Path (Join-Path $Recursos 'apps\apps.json'))) {
    Write-Info 'Juntando os apps do Bug (navegador e BugTorrent)...' 'Cyan'
    try { & (Join-Path $ferramentas 'preparar-apps.ps1') } catch { Write-Info "AVISO: apps não preparados: $($_.Exception.Message)" 'Yellow' }
}
Write-Info "ISO de origem : $Iso"
Write-Info "Pasta de saída: $PastaSaida"
Write-Info "Variante(s)   : $Defender   |   Nível: $Nivel   |   Simulação: $([bool]$Simular)"

# Espaço em disco: ~15 GB por variante + base.
$letra = (Split-Path $PastaTrabalho -Qualifier).TrimEnd(':')
$livreGB = [math]::Round((Get-PSDrive $letra).Free / 1GB, 1)
if (-not $Simular -and $livreGB -lt 40) { Write-Host "Pouco espaço em ${letra}: ($livreGB GB). Precisa de 40 GB." -ForegroundColor Red; exit 1 }

New-Item -ItemType Directory -Force $PastaTrabalho | Out-Null
$log = Join-Path $PastaTrabalho ("build_{0:yyyyMMdd_HHmmss}.log" -f (Get-Date))
Start-Transcript -Path $log | Out-Null
$inicio = Get-Date
$montouIso = $false

try {
    # Se ficou alguma montagem de uma execução anterior que travou, limpa.
    Invoke-Dism @('/Cleanup-Mountpoints') -PermitirFalha -Silencioso | Out-Null

    # O DISM usa a pasta temporária (TEMP) para descompactar e compactar. Ela
    # fica no C:, que pode estar quase cheio (erro 112 = disco cheio). Aqui a
    # pasta temporária deste build vai para a pasta de trabalho, que tem espaço.
    $tempBuild = Join-Path $PastaTrabalho 'temp'
    New-Item -ItemType Directory -Force $tempBuild | Out-Null
    $env:TEMP = $tempBuild; $env:TMP = $tempBuild

    Write-Etapa 'Montando a ISO original (somente leitura)'
    $img = Get-DiskImage -ImagePath $Iso
    if (-not $img.Attached) { $img = Mount-DiskImage -ImagePath $Iso -PassThru; $montouIso = $true }
    $letraIso = ($img | Get-Volume).DriveLetter
    $origem = "${letraIso}:"
    $wimOriginal = "$origem\sources\install.wim"
    if (-not (Test-Path $wimOriginal)) { $wimOriginal = "$origem\sources\install.esd" }
    Write-Info "ISO montada em $origem"
    $indicePro = Get-IndicePro -Wim $wimOriginal

    $base = Join-Path $PastaTrabalho 'base'
    if (-not $Simular) {
        Write-Etapa 'Copiando arquivos da ISO para a pasta de trabalho'
        if (Test-Path $base) { cmd.exe /c "rd /s /q `"$base`"" | Out-Null }
        Copy-BaseDaIso -Origem $origem -Destino $base
        $wimProprio = Join-Path $Recursos 'instalador-robinbug.wim'
        if ($InstaladorProprio -and (Test-Path $wimProprio)) {
            # Troca o instalador da Microsoft pelo do Robin Bug. O setup.exe da
            # Microsoft continua na ISO e pode ser aberto pelo botão "plano B".
            Write-Etapa 'Colocando o instalador próprio Robin Bug'
            Copy-Item $wimProprio "$base\sources\boot.wim" -Force
            if (Test-Path "$base\sources\background_cli.bmp") {
                Copy-Item "$Recursos\instalador.bmp" "$base\sources\background_cli.bmp" -Force
            }
            Write-Info 'boot.wim trocado: no boot do pendrive aparecem as telas do Bug'
            # Atualiza as telas (instalador.hta, fotos) e as respostas automáticas
            # dentro do WinPE, para valer a versão atual sem recriar o WinPE inteiro.
            $mPe = Join-Path $PastaTrabalho 'montagem-pe'
            New-Item -ItemType Directory -Force $mPe | Out-Null
            try {
                Invoke-Dism @('/Mount-Image', "/ImageFile:$base\sources\boot.wim", '/Index:1', "/MountDir:$mPe") | Out-Null
                $raizProj = Split-Path $PSScriptRoot -Parent
                New-Item -ItemType Directory -Force "$mPe\RobinBug" | Out-Null
                Copy-Item "$raizProj\Instalador\instalador.hta" "$mPe\RobinBug" -Force
                Copy-Item "$raizProj\Instalador\img" "$mPe\RobinBug" -Recurse -Force
                Copy-Item "$PSScriptRoot\autounattend.xml" "$mPe\RobinBug\unattend.xml" -Force
                Invoke-Dism @('/Unmount-Image', "/MountDir:$mPe", '/Commit') | Out-Null
                Write-Info 'Telas do instalador atualizadas dentro do WinPE'
            } catch {
                Invoke-Dism @('/Unmount-Image', "/MountDir:$mPe", '/Discard') -PermitirFalha -Silencioso | Out-Null
                Write-Info "AVISO: não atualizei as telas do instalador ($($_.Exception.Message)); vale a versão do WinPE." 'Yellow'
            }
        } else {
            if ($InstaladorProprio) {
                Write-Info 'AVISO: recursos\instalador-robinbug.wim não existe; usando o instalador da Microsoft.' 'Yellow'
                Write-Info '       Para ter as telas do Bug, rode antes: Ferramentas\montar-instalador.ps1' 'Yellow'
            }
            Edit-BootWim -PastaIso $base -Montagem (Join-Path $PastaTrabalho 'montagem')
        }
    }

    $variantes = if ($Defender -eq 'Ambas') { @('ComDefender', 'SemDefender') } else { @($Defender) }
    foreach ($v in $variantes) {
        Build-Variante -Variante $v -Base $base -WimOriginal $wimOriginal -Indice $indicePro
    }

    if (-not $Simular) { cmd.exe /c "rd /s /q `"$base`"" | Out-Null }
    $tempo = (Get-Date) - $inicio
    Write-Etapa ("Concluído em {0:hh\:mm\:ss}" -f $tempo)
    Write-Info "Log completo: $log"
    Write-Info 'Meu plano maligno? Você não pagar nada.' 'Red'
    Write-Info $Assinatura 'Cyan'
} catch {
    Write-Host ''
    Write-Host "ERRO: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "Veja o log: $log" -ForegroundColor Red
    Dismount-Hives
    Invoke-Dism @('/Unmount-Image', "/MountDir:$(Join-Path $PastaTrabalho 'montagem')", '/Discard') -PermitirFalha -Silencioso | Out-Null
    Invoke-Dism @('/Unmount-Image', "/MountDir:$(Join-Path $PastaTrabalho 'montagem-pe')", '/Discard') -PermitirFalha -Silencioso | Out-Null
    exit 1
} finally {
    if ($montouIso) { Dismount-DiskImage -ImagePath $Iso | Out-Null }
    Stop-Transcript | Out-Null
}
