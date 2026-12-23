<#
===============================================================================
  ROBIN BUG OS - PRIMEIRO BOOT
  BUG — O Fora da Lei do Código | Robin Bug — @eusourobinbug! 🎭🏹
  Este arquivo é colocado em C:\Windows\Setup\Scripts pelo Builder.
  O Windows o executa SOZINHO, uma única vez, no final da instalação
  (através do SetupComplete.cmd), com permissão de SYSTEM.
  O resultado fica em C:\Windows\Setup\Scripts\primeiro-boot.log
===============================================================================
  Algumas coisas não dá para fazer com a imagem "desligada" (offline), porque
  dependem do Windows estar rodando. Por isso elas ficam aqui.
#>

$ErrorActionPreference = 'Continue'

function Write-Log { param([string]$Texto) Write-Output ("[{0:HH:mm:ss}] {1}" -f (Get-Date), $Texto) }

# Lê qual variante foi instalada (gravado pelo Builder).
$versao = $null
try { $versao = Get-Content 'C:\RobinBug\versao.json' -Raw | ConvertFrom-Json } catch { }
Write-Log "Variante: $($versao.Variante) | Nível: $($versao.Nivel)"

# ---------------------------------------------------------------------------
# 1) Plano de energia "Desempenho Máximo" (Ultimate Performance)
#    Ele existe escondido no Windows. "duplicatescheme" cria uma cópia visível
#    e depois nós o ativamos. Evita que a CPU reduza a frequência em jogos.
# ---------------------------------------------------------------------------
$saida = powercfg.exe -duplicatescheme e9a42b02-d5df-448d-aa00-03f14749eb61 2>&1
if ("$saida" -match '([0-9a-fA-F-]{36})') {
    powercfg.exe -setactive $Matches[1] | Out-Null
    Write-Log "Plano Desempenho Máximo ativado: $($Matches[1])"
} else {
    powercfg.exe -setactive 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c | Out-Null   # Alto desempenho
    Write-Log 'Plano Alto Desempenho ativado.'
}

# ---------------------------------------------------------------------------
# 2) Desliga a hibernação (apaga o hiberfil.sys, que ocupa o tamanho da RAM).
# ---------------------------------------------------------------------------
powercfg.exe /hibernate off | Out-Null
Write-Log 'Hibernação desligada.'

# ---------------------------------------------------------------------------
# 3) Desativa tarefas agendadas de telemetria/coleta de dados.
#    Desativar (e não apagar) permite reverter depois pelo Agendador.
# ---------------------------------------------------------------------------
$tarefas = @(
    '\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser'
    '\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser Exp'
    '\Microsoft\Windows\Application Experience\ProgramDataUpdater'
    '\Microsoft\Windows\Application Experience\StartupAppTask'
    '\Microsoft\Windows\Application Experience\MareBackup'
    '\Microsoft\Windows\Application Experience\PcaPatchDbTask'
    '\Microsoft\Windows\Autochk\Proxy'
    '\Microsoft\Windows\Customer Experience Improvement Program\Consolidator'
    '\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip'
    '\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticDataCollector'
    '\Microsoft\Windows\Feedback\Siuf\DmClient'
    '\Microsoft\Windows\Feedback\Siuf\DmClientOnScenarioDownload'
    '\Microsoft\Windows\Windows Error Reporting\QueueReporting'
    '\Microsoft\Windows\Maps\MapsUpdateTask'
    '\Microsoft\Windows\Maps\MapsToastTask'
    # (CreateObjectTask NÃO entra aqui: a tela de configuração do Windows e
    #  algumas páginas de Contas dependem dela.)
)
if ($versao -and $versao.Variante -eq 'SemDefender') {
    $tarefas += '\Microsoft\Windows\Windows Defender\Windows Defender Cache Maintenance'
    $tarefas += '\Microsoft\Windows\Windows Defender\Windows Defender Cleanup'
    $tarefas += '\Microsoft\Windows\Windows Defender\Windows Defender Scheduled Scan'
    $tarefas += '\Microsoft\Windows\Windows Defender\Windows Defender Verification'
}
foreach ($t in $tarefas) {
    $pasta = (Split-Path $t -Parent) + '\'
    $nome = Split-Path $t -Leaf
    try {
        Disable-ScheduledTask -TaskPath $pasta -TaskName $nome -ErrorAction Stop | Out-Null
        Write-Log "Tarefa desativada: $t"
    } catch { }
}

# ---------------------------------------------------------------------------
# 3b) Nível Extremo: desliga o Windows Update. O WinSxS foi reduzido, então
#     as atualizações falhariam em loop. Isso é feito AQUI (e não na imagem)
#     porque a tela de configuração inicial do Windows precisa do Windows
#     Update ligado para terminar. Este script roda depois dela.
# ---------------------------------------------------------------------------
if ($versao -and $versao.Nivel -eq 'Extremo') {
    foreach ($svc in 'wuauserv', 'UsoSvc', 'WaaSMedicSvc') {
        Stop-Service $svc -Force -ErrorAction SilentlyContinue
        reg.exe add "HKLM\SYSTEM\CurrentControlSet\Services\$svc" /v Start /t REG_DWORD /d 4 /f | Out-Null
        if ($LASTEXITCODE -eq 0) { Write-Log "Serviço desligado: $svc" } else { Write-Log "Não consegui desligar o serviço: $svc" }
    }
    reg.exe add 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU' /v NoAutoUpdate /t REG_DWORD /d 1 /f | Out-Null
    reg.exe add 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' /v DoNotConnectToWindowsUpdateInternetLocations /t REG_DWORD /d 1 /f | Out-Null
    Write-Log 'Windows Update desligado (nível Extremo).'
}

# ---------------------------------------------------------------------------
# 4) Atalhos na Área de Trabalho de todos os usuários (ícone com o rosto do Bug).
# ---------------------------------------------------------------------------
try {
    $ws = New-Object -ComObject WScript.Shell
    $atalho = $ws.CreateShortcut("$env:PUBLIC\Desktop\Robin Bug Toolbox.lnk")
    $atalho.TargetPath = "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe"
    # Abre a janela do Toolbox (sem a tela preta do PowerShell por trás).
    $atalho.Arguments = '-NoProfile -STA -ExecutionPolicy Bypass -WindowStyle Hidden -File "C:\RobinBug\RobinBug-Toolbox.ps1"'
    $atalho.WorkingDirectory = 'C:\RobinBug'
    $atalho.IconLocation = 'C:\RobinBug\img\toolbox.ico'
    $atalho.Description = 'Robin Bug OS - Toolbox (ajustes para games)'
    $atalho.Save()
    # Marca o atalho para "Executar como administrador" (byte 0x15, bit 0x20).
    $bytes = [IO.File]::ReadAllBytes($atalho.FullName)
    $bytes[0x15] = $bytes[0x15] -bor 0x20
    [IO.File]::WriteAllBytes($atalho.FullName, $bytes)
    Write-Log 'Atalho do Toolbox criado na Área de Trabalho.'

    # Atalho "Robin Bug - Canais": abre a tela com as redes do @eusourobinbug.
    $canais = $ws.CreateShortcut("$env:PUBLIC\Desktop\Robin Bug - Canais.lnk")
    $canais.TargetPath = "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe"
    $canais.Arguments = '-NoProfile -STA -ExecutionPolicy Bypass -WindowStyle Hidden -File "C:\RobinBug\boas-vindas.ps1" -SoCanais'
    $canais.WorkingDirectory = 'C:\RobinBug'
    $canais.IconLocation = 'C:\RobinBug\recursos\robinbug.ico'
    $canais.Description = 'Robin Bug — @eusourobinbug! YouTube, Instagram, TikTok e mais'
    $canais.Save()
    Write-Log 'Atalho dos canais criado.'
} catch { Write-Log "Falha ao criar atalho: $($_.Exception.Message)" }

# ---------------------------------------------------------------------------
# 4a) Runtimes de jogos (Visual C++ 2005-2022, DirectX, .NET 8/9, XNA,
#     WebView2). Os instaladores oficiais vieram dentro da ISO (o Builder
#     pegou do Ferramentas\baixar-runtimes.ps1), então instala SEM internet.
#     Depois a pasta é apagada para não ocupar espaço.
# ---------------------------------------------------------------------------
$pastaRt = "$env:WINDIR\Setup\Scripts\runtimes"
$listaRt = Join-Path $pastaRt 'runtimes.json'
if (Test-Path $listaRt) {
    foreach ($rt in @(Get-Content $listaRt -Raw -Encoding UTF8 | ConvertFrom-Json)) {
        $arq = Join-Path $pastaRt $rt.Arquivo
        if (-not (Test-Path $arq)) { Write-Log "Runtime sem arquivo: $($rt.Nome)"; continue }
        try {
            switch ($rt.Tipo) {
                'msi' { $p = Start-Process msiexec.exe -ArgumentList "/i `"$arq`" $($rt.Args)" -Wait -PassThru -WindowStyle Hidden }
                'directx' {
                    # O pacote completo do DirectX se extrai e roda o DXSETUP em silêncio.
                    $dx = "$env:TEMP\robinbug-directx"
                    Start-Process $arq -ArgumentList "/Q /T:`"$dx`"" -Wait -WindowStyle Hidden
                    $p = Start-Process "$dx\DXSETUP.exe" -ArgumentList '/silent' -Wait -PassThru -WindowStyle Hidden
                    Remove-Item $dx -Recurse -Force -ErrorAction SilentlyContinue
                }
                default { $p = Start-Process $arq -ArgumentList $rt.Args -Wait -PassThru -WindowStyle Hidden }
            }
            # 0 = ok, 3010 = ok (pede reinício), 1638/5100 = já havia versão igual ou mais nova.
            $c = $p.ExitCode
            if ($c -in 0, 3010, 1638, 5100) { Write-Log "Runtime instalado: $($rt.Nome) (código $c)" }
            else { Write-Log "Runtime com problema: $($rt.Nome) (código $c)" }
        } catch { Write-Log "Falha no runtime $($rt.Nome): $($_.Exception.Message)" }
    }
    Remove-Item $pastaRt -Recurse -Force -ErrorAction SilentlyContinue
} else {
    Write-Log 'ISO sem runtimes de jogos (instale pelo Toolbox > Programas).'
}

# ---------------------------------------------------------------------------
# 4a2) Apps do Robin Bug já instalados: Robin Bug Browser e BugTorrent.
#      Vão para C:\Program Files (valem para todo usuário do PC), com atalho
#      na Área de Trabalho e no menu Iniciar. Vêm depois dos runtimes porque
#      o navegador precisa do WebView2.
# ---------------------------------------------------------------------------
$pastaApps = "$env:WINDIR\Setup\Scripts\apps"
$listaApps = Join-Path $pastaApps 'apps.json'
if (Test-Path $listaApps) {
    $ws2 = New-Object -ComObject WScript.Shell
    $menu = "$env:ProgramData\Microsoft\Windows\Start Menu\Programs"
    foreach ($app in @(Get-Content $listaApps -Raw -Encoding UTF8 | ConvertFrom-Json)) {
        $arq = Join-Path $pastaApps $app.Arquivo
        if (-not (Test-Path $arq)) { Write-Log "App sem instalador: $($app.Nome)"; continue }
        try {
            if ($app.Tipo -eq 'navegador') {
                # Instalador próprio do navegador: modo silencioso, pasta escolhida, sem atalhos
                # (ele criaria os atalhos no perfil do SYSTEM; os de todos os usuários são criados abaixo).
                $p = Start-Process $arq -ArgumentList "--silent --dir `"$($app.Pasta)`" --no-shortcuts" -Wait -PassThru -WindowStyle Hidden
            } else {
                # Instalador NSIS (electron-builder): /S = silencioso, /allusers = para todos.
                $p = Start-Process $arq -ArgumentList '/S', '/allusers', "/D=$($app.Pasta)" -Wait -PassThru -WindowStyle Hidden
            }
            $exe = Join-Path $app.Pasta $app.Exe
            if (Test-Path $exe) {
                foreach ($lnk in "$env:PUBLIC\Desktop\$($app.Nome).lnk", "$menu\$($app.Nome).lnk") {
                    if (Test-Path $lnk) { continue }
                    $a = $ws2.CreateShortcut($lnk); $a.TargetPath = $exe; $a.WorkingDirectory = $app.Pasta
                    $a.Description = "$($app.Nome) - por Robin Bug (@eusourobinbug)"; $a.Save()
                }
                Write-Log "App instalado: $($app.Nome) (código $($p.ExitCode))"
            } else { Write-Log "App não instalou: $($app.Nome) (código $($p.ExitCode))" }
        } catch { Write-Log "Falha no app $($app.Nome): $($_.Exception.Message)" }
    }
    Remove-Item $pastaApps -Recurse -Force -ErrorAction SilentlyContinue
} else {
    Write-Log 'ISO sem os apps do Bug (rode Ferramentas\preparar-apps.ps1 antes do Builder).'
}

# ---------------------------------------------------------------------------
# 4b) Menu Iniciar clássico estilo Windows 7 (Open-Shell, gratuito e de
#     código aberto). Instala em silêncio só o componente do menu. As
#     configurações (estilo Win7, tema escuro, botão com o rosto do Bug) já
#     estão no perfil padrão dos usuários, gravadas pelo Builder.
# ---------------------------------------------------------------------------
$openShell = 'C:\RobinBug\recursos\OpenShellSetup.exe'
if (Test-Path $openShell) {
    $p = Start-Process $openShell -ArgumentList '/qn', 'ADDLOCAL=StartMenu' -Wait -PassThru
    Write-Log "Open-Shell instalado (código $($p.ExitCode))."
} else {
    Write-Log 'Instalador do Open-Shell não encontrado; menu clássico não instalado.'
}

# ---------------------------------------------------------------------------
# 4c) Tema dark do Bug: nome do disco C: e a pasta C:\Jogos com ícone de
#     controle (o desktop.ini dentro dela diz ao Windows qual ícone usar).
# ---------------------------------------------------------------------------
try { Set-Volume -DriveLetter C -NewFileSystemLabel 'Robin Bug OS' -ErrorAction Stop; Write-Log 'Disco C: renomeado para "Robin Bug OS".' }
catch { Write-Log "Não renomeei o disco C: $($_.Exception.Message)" }
$jogos = 'C:\Jogos'
New-Item -ItemType Directory -Force $jogos | Out-Null
$ini = Join-Path $jogos 'desktop.ini'
if (-not (Test-Path $ini)) {
    Set-Content $ini @('[.ShellClassInfo]', 'IconResource=C:\Windows\Resources\Themes\RobinBug\pasta-jogos.ico,0', 'InfoTip=Seus jogos moram aqui. Bora jogar, cúmplice!') -Encoding Unicode
    (Get-Item $ini -Force).Attributes = 'Hidden, System'
    (Get-Item $jogos).Attributes = 'Directory, ReadOnly'
}
Write-Log 'Pasta C:\Jogos criada.'

# ---------------------------------------------------------------------------
# 4d) Firewall desligado (confirma o que o Builder gravou na imagem).
# ---------------------------------------------------------------------------
if ($versao -and $versao.SemFirewall) {
    netsh.exe advfirewall set allprofiles state off | Out-Null
    Write-Log 'Firewall do Windows desligado (todos os perfis).'
}

# ---------------------------------------------------------------------------
# 4e) Limpeza automática toda semana (domingo 12h; se o PC estava desligado,
#     roda assim que der). Apaga só lixo: temporários, cache do Update,
#     relatórios de erro, logs antigos. Liga/desliga pelo Toolbox > Limpeza.
# ---------------------------------------------------------------------------
$limpeza = 'C:\RobinBug\limpeza-automatica.ps1'
if (Test-Path $limpeza) {
    try {
        $acao = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$limpeza`""
        $quando = New-ScheduledTaskTrigger -Weekly -DaysOfWeek Sunday -At 12:00
        $config = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Hours 1)
        Register-ScheduledTask -TaskName 'Robin Bug - Limpeza automática' -TaskPath '\RobinBug\' -Action $acao -Trigger $quando -Settings $config `
            -User 'SYSTEM' -RunLevel Highest -Description 'Mantém o Robin Bug OS leve: temporários, cache do Update, relatórios de erro e logs antigos.' -Force | Out-Null
        Write-Log 'Limpeza automática semanal agendada.'
    } catch { Write-Log "Não agendei a limpeza automática: $($_.Exception.Message)" }
}

# ---------------------------------------------------------------------------
# 5) Remove restos do Edge que o instalador às vezes recria.
# ---------------------------------------------------------------------------
Remove-Item "$env:PUBLIC\Desktop\Microsoft Edge.lnk" -Force -ErrorAction SilentlyContinue
Remove-Item "$env:ProgramData\Microsoft\Windows\Start Menu\Programs\Microsoft Edge.lnk" -Force -ErrorAction SilentlyContinue

Write-Log 'Primeiro boot concluído.'
