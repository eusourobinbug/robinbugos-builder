<#
===============================================================================
  ROBIN BUG OS - MONTAR O INSTALADOR PRÓPRIO
  BUG — O Fora da Lei do Código | Robin Bug — @eusourobinbug!
===============================================================================

  O que faz:
    Cria o arquivo Builder\recursos\instalador-robinbug.wim: um WinPE oficial da
    Microsoft (o "mini Windows" que roda do pendrive) com o instalador
    Instalador\instalador.hta abrindo sozinho no boot.

    Depois, o RobinBug-Builder.ps1 usa esse arquivo no lugar do boot.wim da ISO.
    Resultado: ao dar boot pelo pendrive aparecem as telas do Robin Bug, e não
    as da Microsoft. O instalador da Microsoft continua na ISO como plano B
    (botão "Usar o instalador da Microsoft").

  Precisa de (tudo oficial e gratuito, da Microsoft):
    - Windows ADK  -> só o item "Ferramentas de Implantação"
    - Complemento WinPE do ADK
    Download: https://learn.microsoft.com/windows-hardware/get-started/adk-install

  Como rodar (PowerShell como Administrador):
    powershell -ExecutionPolicy Bypass -File .\montar-instalador.ps1

  Passo a passo interno:
    1. Acha o WinPE do ADK (winpe.wim) e copia para uma pasta de trabalho
    2. Monta a imagem e adiciona os componentes opcionais:
         WMI (listar discos), Scripting (comandos), HTA (as telas),
         e o pacote de idioma português (pt-BR) de cada um
    3. Coloca português do Brasil e teclado ABNT2 como padrão
    4. Copia o instalador, as fotos e o unattend.xml para X:\RobinBug
    5. Troca o fundo preto do WinPE por uma foto do Bug
    6. Configura o startnet.cmd para abrir o instalador no boot
    7. Libera PCs sem TPM 2.0/Secure Boot também no plano B (LabConfig)
    8. Desmonta, salva e exporta compactado
===============================================================================
#>

[CmdletBinding()]
param(
    # Pasta temporária (precisa de ~3 GB livres).
    [string]$PastaTrabalho = ''
)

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
if (-not $PastaTrabalho -or -not (Test-Path (Split-Path $PastaTrabalho -Qualifier))) { $PastaTrabalho = Get-PastaTrabalhoBug 'winpe' }

$ErrorActionPreference = 'Stop'
$Raiz      = Split-Path $PSScriptRoot -Parent
$Instalador = Join-Path $Raiz 'Instalador'
$Recursos  = Join-Path $Raiz 'Builder\recursos'
$Saida     = Join-Path $Recursos 'instalador-robinbug.wim'
$Montagem  = Join-Path $PastaTrabalho 'montagem'

function Write-Etapa([string]$t) { Write-Host ''; Write-Host ">> $t" -ForegroundColor Cyan }
function Write-Info([string]$t, [string]$c = 'Gray') { Write-Host "   $t" -ForegroundColor $c }

function Invoke-Dism {
    # Roda o DISM e para tudo se der erro (mostrando a saída).
    param([string[]]$Argumentos)
    $saida = & dism.exe /English @Argumentos 2>&1
    if ($LASTEXITCODE -ne 0) { $saida | Write-Host; throw "DISM falhou (código $LASTEXITCODE): $($Argumentos -join ' ')" }
}

Write-Host ''
Write-Host '  ROBIN BUG OS  ' -BackgroundColor DarkRed -ForegroundColor White -NoNewline
Write-Host '  Montando o instalador próprio  ' -BackgroundColor DarkBlue -ForegroundColor White

# --- Verificações ------------------------------------------------------------
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole('Administrators')) {
    throw 'Rode este script como Administrador.'
}
$adk = "${env:ProgramFiles(x86)}\Windows Kits\10\Assessment and Deployment Kit\Windows Preinstallation Environment\amd64"
$winpe = Join-Path $adk 'en-us\winpe.wim'
$ocs = Join-Path $adk 'WinPE_OCs'
if (-not (Test-Path $winpe)) {
    Write-Host ''
    Write-Host 'Não achei o complemento WinPE do Windows ADK.' -ForegroundColor Yellow
    Write-Host 'Instale (grátis, site oficial da Microsoft):' -ForegroundColor Yellow
    Write-Host '  1) Windows ADK  -> marque só "Ferramentas de Implantação"'
    Write-Host '  2) Complemento Windows PE para o ADK'
    Write-Host '  https://learn.microsoft.com/windows-hardware/get-started/adk-install'
    exit 1
}
foreach ($f in 'instalador.hta', 'img\perfil.png', 'img\robinbug-02.jpg') {
    if (-not (Test-Path (Join-Path $Instalador $f))) { throw "Falta o arquivo Instalador\$f" }
}

# --- 1. Cópia de trabalho ----------------------------------------------------
Write-Etapa 'Preparando a cópia do WinPE'
& dism.exe /Cleanup-Mountpoints | Out-Null
if (Test-Path $Montagem) {
    & dism.exe /English /Unmount-Image /MountDir:$Montagem /Discard 2>&1 | Out-Null
}
New-Item -ItemType Directory -Force $PastaTrabalho, $Montagem | Out-Null
$wim = Join-Path $PastaTrabalho 'winpe.wim'
Copy-Item $winpe $wim -Force
Set-ItemProperty $wim -Name IsReadOnly -Value $false
Invoke-Dism @('/Mount-Image', "/ImageFile:$wim", '/Index:1', "/MountDir:$Montagem")

try {
    # --- 2. Componentes ------------------------------------------------------
    Write-Etapa 'Adicionando componentes (WMI, Scripting, HTA) e o português'
    $pacotes = @('lp.cab')    # pacote de idioma base pt-BR
    foreach ($oc in 'WinPE-WMI', 'WinPE-Scripting', 'WinPE-HTA') {
        $cab = Join-Path $ocs "$oc.cab"
        Invoke-Dism @("/Image:$Montagem", '/Add-Package', "/PackagePath:$cab")
        Write-Info "$oc adicionado"
        $pacotes += "${oc}_pt-br.cab"
    }
    foreach ($p in $pacotes) {
        $cab = Join-Path $ocs "pt-br\$p"
        if (Test-Path $cab) { Invoke-Dism @("/Image:$Montagem", '/Add-Package', "/PackagePath:$cab"); Write-Info "$p adicionado" }
        else { Write-Info "AVISO: não achei pt-br\$p (seguindo em inglês nesse item)" 'Yellow' }
    }

    # --- 3. Idioma e teclado -------------------------------------------------
    Write-Etapa 'Português do Brasil + teclado ABNT2'
    Invoke-Dism @("/Image:$Montagem", '/Set-AllIntl:pt-BR')
    Invoke-Dism @("/Image:$Montagem", '/Set-InputLocale:0416:00010416')
    Invoke-Dism @("/Image:$Montagem", '/Set-TimeZone:E. South America Standard Time')

    # --- 4. Arquivos do instalador -------------------------------------------
    Write-Etapa 'Copiando o instalador Robin Bug'
    $destino = Join-Path $Montagem 'RobinBug'
    New-Item -ItemType Directory -Force $destino | Out-Null
    Copy-Item (Join-Path $Instalador 'instalador.hta') $destino -Force
    Copy-Item (Join-Path $Instalador 'img') $destino -Recurse -Force
    # Respostas automáticas do primeiro boot (usuário, tema, sem perguntas).
    Copy-Item (Join-Path $Raiz 'Builder\autounattend.xml') (Join-Path $destino 'unattend.xml') -Force

    # --- 5. Fundo ------------------------------------------------------------
    $fundo = Join-Path $Montagem 'Windows\System32\winpe.jpg'
    if (Test-Path $fundo) {
        & takeown.exe /f $fundo /a | Out-Null
        & icacls.exe $fundo /grant '*S-1-5-32-544:F' | Out-Null
        Copy-Item (Join-Path $Instalador 'img\robinbug-02.jpg') $fundo -Force
        Write-Info 'Fundo do WinPE trocado'
    }

    # --- 6. Abrir o instalador no boot ---------------------------------------
    Write-Etapa 'Configurando o início automático'
    $startnet = @(
        '@echo off'
        'rem Robin Bug OS - prepara o WinPE e abre o instalador'
        'wpeinit'
        'wpeutil DisableFirewall >nul 2>&1'
        'title Robin Bug OS'
        'echo Carregando o instalador do Robin Bug OS... o Bug esta pegando o cafe.'
        'mshta.exe X:\RobinBug\instalador.hta'
        'echo.'
        'echo Instalador fechado. Para abrir de novo digite:  mshta X:\RobinBug\instalador.hta'
        'echo Para reiniciar digite:  wpeutil reboot'
    ) -join "`r`n"
    $arq = Join-Path $Montagem 'Windows\System32\startnet.cmd'
    & takeown.exe /f $arq /a | Out-Null
    & icacls.exe $arq /grant '*S-1-5-32-544:F' | Out-Null
    [IO.File]::WriteAllText($arq, $startnet + "`r`n", [Text.Encoding]::ASCII)

    # --- 7. LabConfig (plano B: instalador da Microsoft sem exigir TPM) ------
    & reg.exe load 'HKLM\RB_PE' (Join-Path $Montagem 'Windows\System32\config\SYSTEM') | Out-Null
    try {
        foreach ($v in 'BypassTPMCheck', 'BypassSecureBootCheck', 'BypassRAMCheck', 'BypassStorageCheck', 'BypassCPUCheck') {
            & reg.exe add 'HKLM\RB_PE\Setup\LabConfig' /v $v /t REG_DWORD /d 1 /f | Out-Null
        }
    } finally { [GC]::Collect(); & reg.exe unload 'HKLM\RB_PE' | Out-Null }

    # --- 8. Salvar -----------------------------------------------------------
    Write-Etapa 'Salvando a imagem'
    Invoke-Dism @('/Unmount-Image', "/MountDir:$Montagem", '/Commit')
} catch {
    & reg.exe unload 'HKLM\RB_PE' 2>&1 | Out-Null
    & dism.exe /English /Unmount-Image /MountDir:$Montagem /Discard 2>&1 | Out-Null
    throw
}

if (Test-Path $Saida) { Remove-Item $Saida -Force }
Invoke-Dism @('/Export-Image', "/SourceImageFile:$wim", '/SourceIndex:1', "/DestinationImageFile:$Saida", '/Compress:max', '/Bootable')
Remove-Item $wim -Force

Write-Host ''
Write-Host "Pronto! $Saida" -ForegroundColor Green
Write-Host 'Agora rode o RobinBug-Builder.ps1: ele usa esse instalador automaticamente.' -ForegroundColor Green
Write-Host 'Meu plano maligno? Você não pagar nada.' -ForegroundColor Red
Write-Host 'Robin Bug — @eusourobinbug! 🎭🏹' -ForegroundColor Cyan
