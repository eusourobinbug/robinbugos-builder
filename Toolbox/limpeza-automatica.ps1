<#
===============================================================================
  ROBIN BUG OS - LIMPEZA AUTOMÁTICA
  BUG — O Fora da Lei do Código | Robin Bug — @eusourobinbug!
===============================================================================

  Mantém o Windows leve SEMPRE, sem você lembrar. Roda sozinho toda semana
  (domingo às 12h, ou no próximo login se o PC estava desligado) pela tarefa
  agendada "Robin Bug - Limpeza automática", que o primeiro boot cria.
  Ligar/desligar: Toolbox > Limpeza > Limpeza automática.

  O QUE APAGA (só lixo; nada seu):
   - Temporários do Windows e de todos os usuários (mais velhos que 2 dias,
     para não mexer em instalação que está rodando agora);
   - Downloads antigos do Windows Update e da Otimização de Entrega;
   - Relatórios de erro do Windows (WER) e despejos de memória de travamentos;
   - Logs antigos do Windows (CBS/DISM) e do próprio Robin Bug (> 30 dias).

  -Profunda (botão "Limpeza profunda" do Toolbox) apaga TAMBÉM:
   - a Lixeira, o cache de shaders (DirectX/NVIDIA/AMD), o cache de
     miniaturas, a pasta Windows.old (Windows antigo depois de atualizar) e,
     na ISO Lite, roda a limpeza de componentes do DISM.

  Não apaga: Downloads, Documentos, jogos, saves, nada dos seus arquivos.
  Registro: C:\RobinBug\logs\limpeza.log
===============================================================================
#>
param([switch]$Profunda)

$ErrorActionPreference = 'SilentlyContinue'
$log = 'C:\RobinBug\logs\limpeza.log'
New-Item -ItemType Directory -Force (Split-Path $log) | Out-Null
function Write-Log([string]$t) { $l = "[{0:dd/MM HH:mm}] {1}" -f (Get-Date), $t; Add-Content $log $l -Encoding UTF8; Write-Host "  $t" }

$script:total = 0
function Clear-Lixo {
    <# Apaga o conteúdo de uma pasta (arquivos mais velhos que N dias) e soma o espaço liberado. #>
    param([string]$Pasta, [string]$Nome, [int]$Dias = 0)
    if (-not (Test-Path $Pasta)) { return }
    $limite = (Get-Date).AddDays(-$Dias)
    $arqs = @(Get-ChildItem $Pasta -Recurse -Force -File | Where-Object { $_.LastWriteTime -lt $limite })
    $mb = ($arqs | Measure-Object Length -Sum).Sum / 1MB
    $arqs | Remove-Item -Force
    # Pastas que ficaram vazias.
    Get-ChildItem $Pasta -Recurse -Force -Directory | Sort-Object { $_.FullName.Length } -Descending |
        Where-Object { -not (Get-ChildItem $_.FullName -Force) } | Remove-Item -Force
    $script:total += $mb
    if ($mb -ge 0.1) { Write-Log ("{0}: {1:N1} MB" -f $Nome, $mb) }
}

Write-Log ("Limpeza {0} começou" -f $(if ($Profunda) { 'PROFUNDA' } else { 'automática' }))

# --- Temporários ---------------------------------------------------------------
Clear-Lixo "$env:WINDIR\Temp" 'Temp do Windows' 2
foreach ($u in Get-ChildItem 'C:\Users' -Directory -Force) {
    Clear-Lixo "$($u.FullName)\AppData\Local\Temp" "Temp de $($u.Name)" 2
    Clear-Lixo "$($u.FullName)\AppData\Local\CrashDumps" "Despejos de $($u.Name)"
    Clear-Lixo "$($u.FullName)\AppData\Local\Microsoft\Windows\WER" "Relatórios de erro de $($u.Name)"
}

# --- Windows Update e Otimização de Entrega -----------------------------------
$wu = Get-Service wuauserv
$estavaRodando = $wu.Status -eq 'Running'
Stop-Service wuauserv, bits, dosvc -Force
Clear-Lixo "$env:WINDIR\SoftwareDistribution\Download" 'Downloads do Windows Update'
Clear-Lixo "$env:WINDIR\ServiceProfiles\NetworkService\AppData\Local\Microsoft\Windows\DeliveryOptimization\Cache" 'Otimização de Entrega'
if ($estavaRodando) { Start-Service wuauserv }
Start-Service bits

# --- Relatórios de erro, despejos de memória e logs ---------------------------
Clear-Lixo "$env:ProgramData\Microsoft\Windows\WER\ReportArchive" 'Relatórios de erro (arquivo)'
Clear-Lixo "$env:ProgramData\Microsoft\Windows\WER\ReportQueue" 'Relatórios de erro (fila)'
Clear-Lixo "$env:WINDIR\Minidump" 'Minidumps de tela azul' 7
if (Test-Path "$env:WINDIR\MEMORY.DMP") { $script:total += (Get-Item "$env:WINDIR\MEMORY.DMP").Length / 1MB; Remove-Item "$env:WINDIR\MEMORY.DMP" -Force; Write-Log 'MEMORY.DMP apagado' }
Clear-Lixo "$env:WINDIR\Logs\CBS" 'Logs CBS' 14
Clear-Lixo "$env:WINDIR\Logs\DISM" 'Logs DISM' 14
Clear-Lixo 'C:\RobinBug\logs' 'Logs antigos do Robin Bug' 30

if ($Profunda) {
    foreach ($u in Get-ChildItem 'C:\Users' -Directory -Force) {
        $l = "$($u.FullName)\AppData\Local"
        Clear-Lixo "$l\D3DSCache" "Cache DirectX de $($u.Name)"
        Clear-Lixo "$l\NVIDIA\DXCache" "Cache NVIDIA DX de $($u.Name)"
        Clear-Lixo "$l\NVIDIA\GLCache" "Cache NVIDIA GL de $($u.Name)"
        Clear-Lixo "$l\AMD\DxCache" "Cache AMD DX de $($u.Name)"
        Clear-Lixo "$l\AMD\DxcCache" "Cache AMD DXC de $($u.Name)"
        Clear-Lixo "$l\AMD\VkCache" "Cache AMD Vulkan de $($u.Name)"
        Get-ChildItem "$l\Microsoft\Windows\Explorer" -Filter 'thumbcache_*.db' -Force | Remove-Item -Force
    }
    Clear-RecycleBin -Force
    Write-Log 'Lixeira esvaziada'
    if (Test-Path 'C:\Windows.old') {
        & takeown.exe /F 'C:\Windows.old' /R /A /D Y | Out-Null
        & icacls.exe 'C:\Windows.old' /grant '*S-1-5-32-544:F' /T /C /Q | Out-Null
        Remove-Item 'C:\Windows.old' -Recurse -Force
        Write-Log 'Windows.old apagado'
    }
    $versao = $null
    try { $versao = Get-Content 'C:\RobinBug\versao.json' -Raw | ConvertFrom-Json } catch { }
    if (-not $versao -or $versao.Nivel -ne 'Extremo') {
        Write-Log 'Limpeza de componentes do Windows (DISM)...'
        & dism.exe /Online /Cleanup-Image /StartComponentCleanup /Quiet | Out-Null
    }
}

Write-Log ("Fim. Liberado: {0:N0} MB" -f $script:total)
