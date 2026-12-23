<#
===============================================================================
  ROBIN BUG OS - APPS DO BUG QUE JÁ VÊM INSTALADOS
  BUG — O Fora da Lei do Código | Robin Bug — @eusourobinbug!
===============================================================================

  Junta em Builder\recursos\apps os instaladores dos apps do Robin Bug que a
  ISO já traz instalados:
    - Robin Bug Browser  (pasta do navegador, dist\RobinBugBrowser-Setup.exe)
    - BugTorrent         (pasta do BugTorrent, dist\BugTorrent Setup x.y.z.exe)

  O Builder põe essa pasta dentro da ISO e o primeiro-boot.ps1 instala os dois
  em silêncio, para todos os usuários (em C:\Program Files), com atalho na
  Área de Trabalho e no menu Iniciar.

  Se você gerar uma versão nova de um dos apps, rode este script de novo
  antes do Builder. Se o BugTorrent ainda não tiver instalador, acrescente
  -CompilarTorrent (precisa do Node.js; roda "npm run dist" na pasta dele).

     powershell -ExecutionPolicy Bypass -File .\preparar-apps.ps1
===============================================================================
#>
param(
    [string]$Navegador = (Join-Path (Split-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) -Parent) 'navegador do bug'),
    [string]$Torrent   = (Join-Path (Split-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) -Parent) 'Torrent'),
    [switch]$CompilarTorrent
)

$ErrorActionPreference = 'Stop'
$destino = Join-Path (Split-Path $PSScriptRoot -Parent) 'Builder\recursos\apps'
New-Item -ItemType Directory -Force $destino | Out-Null
Write-Host ''
Write-Host '  ROBIN BUG OS - apps do Bug para a ISO' -ForegroundColor Red

$apps = @()

# --- Robin Bug Browser -------------------------------------------------------
$nav = Get-ChildItem (Join-Path $Navegador 'dist'), (Join-Path $Navegador 'artifacts\setup') -Filter 'RobinBugBrowser-Setup.exe' -ErrorAction SilentlyContinue |
    Sort-Object LastWriteTime -Descending | Select-Object -First 1
if ($nav) {
    Copy-Item $nav.FullName (Join-Path $destino 'RobinBugBrowser-Setup.exe') -Force
    $apps += [ordered]@{ Nome = 'Robin Bug Browser'; Arquivo = 'RobinBugBrowser-Setup.exe'; Tipo = 'navegador'
                         Pasta = 'C:\Program Files\Robin Bug Browser'; Exe = 'RobinBugBrowser.exe' }
    Write-Host ("  [ok] Robin Bug Browser  ({0:N0} MB, de {1:dd/MM/yyyy})" -f ($nav.Length / 1MB), $nav.LastWriteTime) -ForegroundColor Green
} else { Write-Host "  [!]  Não achei o RobinBugBrowser-Setup.exe em $Navegador\dist" -ForegroundColor Yellow }

# --- BugTorrent -------------------------------------------------------------
function Get-SetupTorrent { Get-ChildItem (Join-Path $Torrent 'dist') -Filter 'BugTorrent Setup *.exe' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1 }
$tor = Get-SetupTorrent
if (-not $tor -and $CompilarTorrent) {
    Write-Host '  Gerando o instalador do BugTorrent (npm run dist)...' -ForegroundColor Cyan
    Push-Location $Torrent
    try { if (-not (Test-Path node_modules)) { npm install }; npm run dist } finally { Pop-Location }
    $tor = Get-SetupTorrent
}
if ($tor) {
    Copy-Item $tor.FullName (Join-Path $destino 'BugTorrent-Setup.exe') -Force
    $apps += [ordered]@{ Nome = 'BugTorrent'; Arquivo = 'BugTorrent-Setup.exe'; Tipo = 'nsis'
                         Pasta = 'C:\Program Files\BugTorrent'; Exe = 'BugTorrent.exe' }
    Write-Host ("  [ok] BugTorrent  ({0:N0} MB, de {1:dd/MM/yyyy})" -f ($tor.Length / 1MB), $tor.LastWriteTime) -ForegroundColor Green
} else { Write-Host "  [!]  Não achei o instalador do BugTorrent em $Torrent\dist (use -CompilarTorrent)" -ForegroundColor Yellow }

$apps | ConvertTo-Json | Set-Content (Join-Path $destino 'apps.json') -Encoding UTF8
Write-Host "  Lista gravada em $destino\apps.json" -ForegroundColor DarkGray
Write-Host '  Robin Bug — @eusourobinbug!' -ForegroundColor Cyan
