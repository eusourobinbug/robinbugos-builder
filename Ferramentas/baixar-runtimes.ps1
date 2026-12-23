<#
===============================================================================
  ROBIN BUG OS - BAIXAR OS RUNTIMES DE JOGOS
  BUG — O Fora da Lei do Código | Robin Bug — @eusourobinbug!
===============================================================================

  Baixa UMA vez, no seu PC, os instaladores dos runtimes que os jogos pedem
  (Visual C++ 2005 a 2022, DirectX, .NET 8 e 9, XNA e WebView2) e guarda em
  Builder\recursos\runtimes. O Builder põe essa pasta dentro da ISO e o
  primeiro-boot.ps1 instala tudo sozinho, SEM internet, antes do primeiro
  login. Assim o Windows já nasce pronto para jogar.

  DE ONDE VEM:
   - Pelo winget (repositório oficial da Microsoft): ele baixa do site de
     cada fabricante e confere o SHA-256 de cada arquivo.
   - O DirectX (versão completa, que funciona sem internet) vem direto do
     download.microsoft.com.
   - Depois de baixar, cada arquivo tem a ASSINATURA DIGITAL conferida: só
     fica o que for assinado pela Microsoft. O resto é apagado.

  COMO RODAR (PowerShell normal, não precisa de Administrador):
     powershell -ExecutionPolicy Bypass -File .\baixar-runtimes.ps1
  Para baixar tudo de novo (versões novas): acrescente -Atualizar
===============================================================================
#>
param([switch]$Atualizar)

$ErrorActionPreference = 'Stop'
$raiz    = Split-Path $PSScriptRoot -Parent
$destino = Join-Path $raiz 'Builder\recursos\runtimes'
$tmp     = Join-Path $env:TEMP 'robinbug-runtimes'

# Ordem de instalação | Id do winget | arquitetura | argumentos silenciosos
$lista = @(
    @{ Nome = 'Visual C++ 2005 x86';        Id = 'Microsoft.VCRedist.2005.x86';      Args = '/q' }
    @{ Nome = 'Visual C++ 2005 x64';        Id = 'Microsoft.VCRedist.2005.x64';      Args = '/q' }
    @{ Nome = 'Visual C++ 2008 x86';        Id = 'Microsoft.VCRedist.2008.x86';      Args = '/q' }
    @{ Nome = 'Visual C++ 2008 x64';        Id = 'Microsoft.VCRedist.2008.x64';      Args = '/q' }
    @{ Nome = 'Visual C++ 2010 x86';        Id = 'Microsoft.VCRedist.2010.x86';      Args = '/q /norestart' }
    @{ Nome = 'Visual C++ 2010 x64';        Id = 'Microsoft.VCRedist.2010.x64';      Args = '/q /norestart' }
    @{ Nome = 'Visual C++ 2012 x86';        Id = 'Microsoft.VCRedist.2012.x86';      Args = '/install /quiet /norestart' }
    @{ Nome = 'Visual C++ 2012 x64';        Id = 'Microsoft.VCRedist.2012.x64';      Args = '/install /quiet /norestart' }
    @{ Nome = 'Visual C++ 2013 x86';        Id = 'Microsoft.VCRedist.2013.x86';      Args = '/install /quiet /norestart' }
    @{ Nome = 'Visual C++ 2013 x64';        Id = 'Microsoft.VCRedist.2013.x64';      Args = '/install /quiet /norestart' }
    @{ Nome = 'Visual C++ 2015-2022 x86';   Id = 'Microsoft.VCRedist.2015+.x86';     Args = '/install /quiet /norestart' }
    @{ Nome = 'Visual C++ 2015-2022 x64';   Id = 'Microsoft.VCRedist.2015+.x64';     Args = '/install /quiet /norestart' }
    @{ Nome = '.NET Desktop Runtime 8';     Id = 'Microsoft.DotNet.DesktopRuntime.8'; Arq = 'x64'; Args = '/install /quiet /norestart' }
    @{ Nome = '.NET Desktop Runtime 9';     Id = 'Microsoft.DotNet.DesktopRuntime.9'; Arq = 'x64'; Args = '/install /quiet /norestart' }
    @{ Nome = 'XNA Framework 4.0';          Id = 'Microsoft.XNARedist';              Args = '/qn /norestart' }
    @{ Nome = 'WebView2 (launchers usam)';  Id = 'Microsoft.EdgeWebView2Runtime';    Arq = 'x64'; Args = '/silent /install' }
)
# DirectX completo (offline). O "Microsoft.DirectX" do winget é o instalador
# pela internet, que não funciona no primeiro boot (ainda sem rede).
$directX = @{ Nome = 'DirectX (runtime de jun/2010)'; Pasta = 'DirectX'; Arquivo = 'directx_Jun2010_redist.exe'
              Url = 'https://download.microsoft.com/download/8/4/A/84A35BF1-DAFE-4AE8-82AF-AD2AE20B6B14/directx_Jun2010_redist.exe' }

function Test-AssinadoMicrosoft([string]$Arquivo) {
    <# Só aceita arquivo com assinatura digital válida da Microsoft. #>
    $s = Get-AuthenticodeSignature $Arquivo
    return ($s.Status -eq 'Valid' -and $s.SignerCertificate.Subject -match 'O=Microsoft Corporation')
}

Write-Host ''
Write-Host '  ROBIN BUG OS - runtimes de jogos para a ISO' -ForegroundColor Red
Write-Host "  Destino: $destino" -ForegroundColor DarkGray
if (-not (Get-Command winget.exe -ErrorAction SilentlyContinue)) {
    throw 'O winget não está instalado neste PC. Instale o "Instalador de Aplicativo" da Microsoft e rode de novo.'
}
New-Item -ItemType Directory -Force $destino, $tmp | Out-Null

$itens = @()
$ordem = 0
foreach ($r in $lista) {
    $ordem++
    $pasta = Join-Path $destino ('{0:D2}-{1}' -f $ordem, ($r.Id -replace '[^\w\.+-]', '_'))
    $existente = Get-ChildItem $pasta -File -Include *.exe, *.msi -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($existente -and -not $Atualizar) {
        Write-Host "  [já tem] $($r.Nome)" -ForegroundColor DarkGray
    } else {
        Write-Host "  [baixa ] $($r.Nome)  ($($r.Id))" -ForegroundColor Cyan
        Remove-Item $pasta -Recurse -Force -ErrorAction SilentlyContinue
        $baixa = Join-Path $tmp ([guid]::NewGuid().ToString('N'))
        $a = @('download', '--id', $r.Id, '--exact', '--source', 'winget', '--download-directory', $baixa,
               '--accept-package-agreements', '--accept-source-agreements', '--skip-dependencies')
        if ($r.Arq) { $a += @('--architecture', $r.Arq) }
        & winget.exe @a | Out-Null
        $arq = Get-ChildItem $baixa -File -Include *.exe, *.msi -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
        if (-not $arq) { Write-Host "           não baixou (winget código $LASTEXITCODE). Pulei." -ForegroundColor Yellow; continue }
        if (-not (Test-AssinadoMicrosoft $arq.FullName)) {
            Write-Host "           assinatura não é da Microsoft. Apaguei e pulei." -ForegroundColor Yellow
            Remove-Item $baixa -Recurse -Force -ErrorAction SilentlyContinue; continue
        }
        New-Item -ItemType Directory -Force $pasta | Out-Null
        Move-Item $arq.FullName $pasta -Force
        Remove-Item $baixa -Recurse -Force -ErrorAction SilentlyContinue
        $existente = Get-ChildItem $pasta -File | Select-Object -First 1
    }
    $itens += [ordered]@{ Nome = $r.Nome; Arquivo = (Join-Path (Split-Path $pasta -Leaf) $existente.Name); Args = $r.Args
                          Tipo = $(if ($existente.Extension -eq '.msi') { 'msi' } else { 'exe' }) }
}

# DirectX completo.
$pDx = Join-Path $destino ('{0:D2}-{1}' -f ($ordem + 1), $directX.Pasta)
$fDx = Join-Path $pDx $directX.Arquivo
if (-not (Test-Path $fDx) -or $Atualizar) {
    Write-Host "  [baixa ] $($directX.Nome)" -ForegroundColor Cyan
    New-Item -ItemType Directory -Force $pDx | Out-Null
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    try {
        Invoke-WebRequest $directX.Url -OutFile $fDx -UseBasicParsing
        if (-not (Test-AssinadoMicrosoft $fDx)) { Remove-Item $fDx -Force; Write-Host '           assinatura não é da Microsoft. Apaguei.' -ForegroundColor Yellow }
    } catch { Write-Host "           falhou: $($_.Exception.Message)" -ForegroundColor Yellow }
} else { Write-Host "  [já tem] $($directX.Nome)" -ForegroundColor DarkGray }
if (Test-Path $fDx) {
    $itens += [ordered]@{ Nome = $directX.Nome; Arquivo = (Join-Path (Split-Path $pDx -Leaf) $directX.Arquivo); Args = ''; Tipo = 'directx' }
}

# Lista que o primeiro-boot.ps1 lê para instalar, na ordem.
$itens | ConvertTo-Json | Set-Content (Join-Path $destino 'runtimes.json') -Encoding UTF8
Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue

$total = (Get-ChildItem $destino -Recurse -File | Measure-Object Length -Sum).Sum / 1MB
Write-Host ''
Write-Host ("  Pronto: {0} de {1} runtimes, {2:N0} MB." -f $itens.Count, ($lista.Count + 1), $total) -ForegroundColor Green
Write-Host '  Robin Bug — @eusourobinbug!' -ForegroundColor Cyan
