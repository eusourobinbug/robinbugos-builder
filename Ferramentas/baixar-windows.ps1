<#
===============================================================================
  ROBIN BUG OS - BAIXAR O WINDOWS 11 OFICIAL, SOZINHO (sem abrir site)
  BUG — O Fora da Lei do Código | Robin Bug — @eusourobinbug! 🎭🏹
===============================================================================
  Faz o mesmo que a "Ferramenta de Criação de Mídia" da Microsoft faz por
  dentro, só que sem perguntas:
   1. baixa o catálogo oficial da Microsoft (products.cab), que lista os
      arquivos do Windows 11 de cada idioma, com o código de verificação
      (SHA-1) de cada um;
   2. baixa o arquivo do Windows 11 em Português (Brasil), x64, direto dos
      servidores da Microsoft (continua de onde parou se a internet cair);
   3. confere o SHA-1: se não bater com o do catálogo, apaga e para;
   4. monta uma ISO de instalação normal (só com a edição Pro, a que o
      Builder usa) com as ferramentas da própria Microsoft (DISM e oscdimg).

  Como usar pelo prompt (PowerShell como administrador):
    & '.\Ferramentas\baixar-windows.ps1'
  Opções:
    -Pasta 'E:\ISOs'           onde salvar a ISO (padrão: pasta acima de RobinBugOS)
    -PastaTrabalho 'D:\temp'   onde montar (padrão: D:\RobinBug_Trabalho, ou o disco com mais espaço)
    -Idioma 'en-us'            outro idioma (padrão: pt-br)
    -SoVer                     só mostra o que a Microsoft oferece, sem baixar
    -Canal Desenvolvedor       versão Insider (abre a página do Insider; veja abaixo)

  Canais:
   - Ultima (padrão): a versão pública mais nova. Desde a 25H2 a Microsoft
     não publica mais um catálogo fixo; quem sabe a lista atual é a própria
     Ferramenta de Criação de Mídia. Então baixamos a ferramenta oficial
     (conferindo a assinatura digital da Microsoft), deixamos ela buscar a
     lista e a fechamos. Se não der, usamos o catálogo fixo (pode ser antigo).
   - Desenvolvedor: builds do Windows Insider. A Microsoft só entrega essas
     ISOs para quem entra com a conta Microsoft na página do Insider. O script
     abre a página no navegador e fica de olho na pasta Downloads: assim que a
     ISO terminar de baixar, ele a usa sozinho.

  A Central do Bug roda este script no botão "Baixar da Microsoft" e lê:
    PROGRESSO: <0-100>|<texto>   -> barra de progresso
    ISO BAIXADA: <caminho>       -> passa a usar essa ISO
===============================================================================
#>
param(
    [string]$Pasta = '',
    [string]$PastaTrabalho = '',
    [string]$Idioma = 'pt-br',
    [ValidateSet('Ultima', 'Desenvolvedor')]
    [string]$Canal = 'Ultima',
    [switch]$SoVer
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

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$inv = [Globalization.CultureInfo]::InvariantCulture

$RaizBug = Split-Path $PSScriptRoot -Parent
if (-not $Pasta) { $Pasta = Split-Path $RaizBug -Parent }
if (-not $PastaTrabalho -or -not (Test-Path (Split-Path $PastaTrabalho -Qualifier))) { $PastaTrabalho = Get-PastaTrabalhoBug }
$Temp = Join-Path $PastaTrabalho 'baixar-windows'

# Catálogo fixo antigo (parou na 24H2) e a Ferramenta de Criação de Mídia.
$Catalogo = 'https://go.microsoft.com/fwlink/?LinkId=2156292'
$LinkMct  = 'https://go.microsoft.com/fwlink/?linkid=2156295'
$PaginaInsider = 'https://www.microsoft.com/software-download/windowsinsiderpreviewiso'

function Stop-ComErro([string]$Texto) { Write-Host "ERRO: $Texto"; exit 1 }
function Write-Progresso([double]$Pct, [string]$Texto) {
    Write-Host ([string]::Format($inv, 'PROGRESSO: {0:0.0}|{1}', $Pct, $Texto))
}
function Test-EnderecoMicrosoft([string]$Url) {
    try { ([Uri]$Url).Host -match '(^|\.)microsoft\.com$' } catch { $false }
}
function Get-LivreBytes([string]$Caminho) {
    (Get-PSDrive (Split-Path $Caminho -Qualifier).TrimEnd(':')).Free
}

New-Item -ItemType Directory -Force $Pasta, $Temp | Out-Null

# Versão de desenvolvedor: a página do Insider pede a conta Microsoft. ----------
if ($Canal -eq 'Desenvolvedor') {
    $downloads = (New-Object -ComObject Shell.Application).NameSpace('shell:Downloads').Self.Path
    if (-not $downloads) { $downloads = Join-Path $env:USERPROFILE 'Downloads' }
    Write-Host '>> Versão de desenvolvedor (Windows Insider)'
    Write-Host '   A Microsoft só entrega as ISOs do Insider para quem entra com a conta Microsoft'
    Write-Host '   (e está inscrito no programa Windows Insider). Abrindo a página no navegador:'
    Write-Host '   entre, escolha a build "Dev" ou "Canary", o idioma e clique em 64-bit Download.'
    Write-Host "   Fico de olho em $downloads e pego a ISO sozinho quando terminar."
    if ($SoVer) { exit 0 }
    Start-Process $PaginaInsider
    $antes = @{}; Get-ChildItem $downloads -Filter '*.iso' -ErrorAction SilentlyContinue | ForEach-Object { $antes[$_.FullName] = $true }
    $limite = (Get-Date).AddHours(6); $visto = @{}
    while ((Get-Date) -lt $limite) {
        Start-Sleep -Seconds 5
        $baixando = Get-ChildItem $downloads -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '\.iso\.(crdownload|part|partial|download)$|^Unconfirmed' }
        foreach ($b in $baixando) { Write-Progresso 0 ([string]::Format($inv, 'O navegador está baixando: {0:0.00} GB até agora...', ($b.Length / 1GB))) }
        foreach ($iso in Get-ChildItem $downloads -Filter '*.iso' -ErrorAction SilentlyContinue) {
            if ($antes[$iso.FullName] -or $iso.Name -like 'RobinBugOS_*') { continue }
            # Espera o tamanho parar de mudar (o navegador terminou de gravar).
            if ($visto[$iso.FullName] -eq $iso.Length -and $iso.Length -gt 1GB) {
                Write-Progresso 100 'ISO do Insider recebida!'
                Write-Host "ISO BAIXADA: $($iso.FullName)"
                exit 0
            }
            $visto[$iso.FullName] = $iso.Length
        }
    }
    Stop-ComErro 'Esperei 6 horas e nenhuma ISO nova apareceu em Downloads. Se baixou em outra pasta, use "Escolher ISO".'
}

# 1) Catálogo -------------------------------------------------------------------
$cab = Join-Path $Temp 'products.cab'
$xmlArq = Join-Path $Temp 'products.xml'
if (Test-Path $xmlArq) { Remove-Item $xmlArq -Force }

function Get-CatalogoDaFerramenta {
    <#
      Baixa a Ferramenta de Criação de Mídia oficial, confere a assinatura da
      Microsoft e a abre aceitando os termos (/Eula Accept). Logo no começo
      ela grava a lista atual (products.xml) em C:\$Windows.~WS\Sources;
      copiamos a lista e fechamos a ferramenta (só ela e o que ela abriu).
    #>
    Write-Host '>> Pegando a lista mais nova com a Ferramenta de Criação de Mídia (Microsoft)'
    $mct = Join-Path $Temp 'MediaCreationTool.exe'
    $r = Invoke-WebRequest -UseBasicParsing -TimeoutSec 180 $LinkMct
    $origem = $r.BaseResponse.ResponseUri
    if ($origem.Scheme -ne 'https' -or -not (Test-EnderecoMicrosoft $origem.AbsoluteUri)) { throw "a ferramenta veio de um endereço inesperado ($origem)" }
    [IO.File]::WriteAllBytes($mct, $r.Content)
    $sig = Get-AuthenticodeSignature $mct
    if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch 'O=Microsoft Corporation') {
        Remove-Item $mct -Force; throw 'a ferramenta baixada não tem a assinatura digital da Microsoft'
    }
    Write-Host "   Ferramenta oficial conferida (assinada pela Microsoft, versão $((Get-Item $mct).VersionInfo.FileVersion))."
    $fontes = Join-Path $env:SystemDrive '$Windows.~WS\Sources'
    $alvo = Join-Path $fontes 'products.xml'
    $inicio = Get-Date
    $lang = if ($Idioma -match '^(\w\w)-(\w\w)$') { "$($Matches[1])-$($Matches[2].ToUpper())" } else { $Idioma }
    $p = Start-Process $mct -ArgumentList "/Eula Accept /Retail /MediaArch x64 /MediaLangCode $lang /MediaEdition Professional" -PassThru -WindowStyle Minimized
    try {
        $fim = (Get-Date).AddMinutes(4)
        while ((Get-Date) -lt $fim) {
            Start-Sleep -Seconds 2
            if ((Test-Path $alvo) -and (Get-Item $alvo).LastWriteTime -ge $inicio.AddSeconds(-5) -and (Get-Item $alvo).Length -gt 10KB) {
                Start-Sleep -Seconds 2
                Copy-Item $alvo $xmlArq -Force
                return
            }
            if ($p.HasExited) { throw 'a ferramenta fechou antes de mostrar a lista' }
        }
        throw 'a ferramenta demorou demais para buscar a lista'
    } finally {
        & "$env:SystemRoot\System32\taskkill.exe" /PID $p.Id /T /F 2>$null | Out-Null
        Remove-Item $mct -Force -ErrorAction SilentlyContinue
    }
}

function Get-CatalogoFixo {
    Write-Host '>> Baixando o catálogo fixo da Microsoft (pode ser de uma versão anterior)'
    try {
        $r = Invoke-WebRequest -UseBasicParsing -TimeoutSec 120 $Catalogo
        $origem = $r.BaseResponse.ResponseUri
    } catch { Stop-ComErro "Não consegui baixar o catálogo da Microsoft. Confira a internet. ($($_.Exception.Message))" }
    # Segurança: o catálogo tem de vir por HTTPS de um endereço da Microsoft
    # (conferido depois dos redirecionamentos) e ser um arquivo .cab de verdade.
    if ($origem.Scheme -ne 'https' -or -not (Test-EnderecoMicrosoft $origem.AbsoluteUri)) {
        Stop-ComErro "O catálogo veio de um endereço inesperado ($origem). Parado por segurança."
    }
    [IO.File]::WriteAllBytes($cab, $r.Content)
    if ([Text.Encoding]::ASCII.GetString($r.Content, 0, 4) -ne 'MSCF') { Stop-ComErro 'O catálogo baixado não é um arquivo .cab válido.' }
    Write-Host "   Origem: $($origem.Host)"
    & "$env:SystemRoot\System32\expand.exe" $cab -F:products.xml $xmlArq | Out-Null
}

try { Get-CatalogoDaFerramenta }
catch { Write-Host "   Não deu pela ferramenta ($($_.Exception.Message)). Usando o catálogo fixo." }
if (-not (Test-Path $xmlArq)) { Get-CatalogoFixo }
if (-not (Test-Path $xmlArq)) { Stop-ComErro 'Não consegui abrir o catálogo (products.xml).' }
[xml]$xml = Get-Content $xmlArq -Raw -Encoding UTF8

# 2) Escolher o arquivo ----------------------------------------------------------
$arquivos = @($xml.SelectNodes('//File'))
$escolhido = $arquivos | Where-Object {
    $_.LanguageCode -eq $Idioma -and $_.Architecture -eq 'x64' -and $_.Edition -eq 'Professional' -and $_.FileName -match 'CLIENTCONSUMER'
} | Select-Object -First 1
if (-not $escolhido) {
    $escolhido = $arquivos | Where-Object { $_.LanguageCode -eq $Idioma -and $_.Architecture -eq 'x64' -and $_.FileName -match '\.esd$' } | Select-Object -First 1
}
if (-not $escolhido) {
    $idiomas = ($arquivos | ForEach-Object { $_.LanguageCode } | Sort-Object -Unique) -join ', '
    Stop-ComErro "O catálogo não tem o idioma '$Idioma' em x64. Idiomas: $idiomas"
}
$nomeEsd = [string]$escolhido.FileName
$url     = [string]$escolhido.FilePath
$sha1    = ([string]$escolhido.Sha1).ToUpper()
$tamanho = [long]$escolhido.Size
$build   = if ($nomeEsd -match '^(\d{5}\.\d+)') { $Matches[1] } else { '?' }
$versao  = if ($nomeEsd -match '(\d{2})[hH](\d)') { "$($Matches[1])H$($Matches[2])" } else {
    @{ '26300' = '26H2'; '26200' = '25H2'; '26100' = '24H2'; '22631' = '23H2' }[$build.Split('.')[0]]
}
if (-not $versao) { $versao = '' }
if (-not (Test-EnderecoMicrosoft $url)) { Stop-ComErro "O catálogo apontou para um endereço fora da Microsoft ($url). Parado por segurança." }
$url = $url -replace '^http://', 'https://'

Write-Host ("   Windows 11 {0} (build {1}) · {2} · {3:N2} GB" -f $versao, $build, $escolhido.Language, ($tamanho / 1GB))
Write-Host "   Arquivo: $nomeEsd"
if ($SoVer) { Write-Host "   Servidor: $(([Uri]$url).Host)"; exit 0 }

# Precisa de administrador para o DISM montar a ISO.
$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $admin) { Stop-ComErro 'Rode como administrador (o DISM precisa para montar a ISO).' }

$nomeIso = "Windows11_${versao}_${build}_Pro_${Idioma}_x64.iso" -replace '__', '_'
$isoFinal = Join-Path $Pasta $nomeIso
if (Test-Path $isoFinal) {
    Write-Host '   Essa ISO já existe. Usando a que está aí.'
    Write-Host "ISO BAIXADA: $isoFinal"
    exit 0
}

# Espaço: o arquivo + a pasta da mídia + a ISO.
if ((Get-LivreBytes $Temp) -lt ($tamanho * 2.4)) {
    Stop-ComErro ("Falta espaço em {0}: precisa de uns {1:N0} GB livres para baixar e montar." -f (Split-Path $Temp -Qualifier), ($tamanho * 2.4 / 1GB))
}
if ((Get-LivreBytes $Pasta) -lt ($tamanho * 1.3)) {
    Stop-ComErro ("Falta espaço em {0} para a ISO: precisa de uns {1:N0} GB livres." -f (Split-Path $Pasta -Qualifier), ($tamanho * 1.3 / 1GB))
}

# 3) Download (continua de onde parou) ---------------------------------------------
$esd = Join-Path $Temp $nomeEsd
$parcial = "$esd.part"
if (-not ((Test-Path $esd) -and (Get-Item $esd).Length -eq $tamanho)) {
    $jaTem = if (Test-Path $parcial) { (Get-Item $parcial).Length } else { 0 }
    if ($jaTem -ge $tamanho) { Remove-Item $parcial -Force; $jaTem = 0 }
    $req = [Net.HttpWebRequest]::Create($url)
    $req.Timeout = 60000; $req.ReadWriteTimeout = 120000
    if ($jaTem -gt 0) { $req.AddRange($jaTem) }
    $resp = $req.GetResponse()
    if ($jaTem -gt 0 -and [int]$resp.StatusCode -ne 206) { $jaTem = 0 }
    Write-Host ('>> Baixando {0:N2} GB dos servidores da Microsoft' -f ($tamanho / 1GB))
    if ($jaTem) { Write-Host ('   Continuando de {0:N2} GB.' -f ($jaTem / 1GB)) }
    $modo = if ($jaTem) { [IO.FileMode]::Append } else { [IO.FileMode]::Create }
    $arq = New-Object IO.FileStream($parcial, $modo, [IO.FileAccess]::Write, [IO.FileShare]::Read, 1MB)
    $fluxo = $resp.GetResponseStream()
    $buf = New-Object byte[] (1MB)
    $feito = $jaTem
    $rel = [Diagnostics.Stopwatch]::StartNew()
    $ultimo = -1000; $base = $feito; $tBase = 0; $vel = 0
    try {
        while (($n = $fluxo.Read($buf, 0, $buf.Length)) -gt 0) {
            $arq.Write($buf, 0, $n); $feito += $n
            $agora = $rel.ElapsedMilliseconds
            if ($agora - $ultimo -ge 1000) {
                if ($agora - $tBase -ge 3000) { $vel = ($feito - $base) / (($agora - $tBase) / 1000); $base = $feito; $tBase = $agora }
                $falta = ''
                if ($vel -gt 0) {
                    $s = ($tamanho - $feito) / $vel
                    $falta = if ($s -ge 3600) { ' · falta ~{0}h{1:00}' -f [int][math]::Floor($s / 3600), [int](($s % 3600) / 60) } else { ' · falta ~{0} min' -f [math]::Max(1, [int][math]::Ceiling($s / 60)) }
                }
                # O download vale 85% da barra; montar a ISO, os outros 15%.
                Write-Progresso (85.0 * $feito / $tamanho) ([string]::Format($inv, 'Baixando o Windows 11 {0}: {1:0.00} de {2:0.00} GB · {3:0.0} MB/s{4}', $versao, ($feito / 1GB), ($tamanho / 1GB), ($vel / 1MB), $falta))
                $ultimo = $agora
            }
        }
    } finally { $arq.Close(); $fluxo.Close(); $resp.Close() }
    if ((Get-Item $parcial).Length -ne $tamanho) { Stop-ComErro 'O download parou antes do fim. Rode de novo: ele continua de onde parou.' }
    if (Test-Path $esd) { Remove-Item $esd -Force }
    Rename-Item $parcial $nomeEsd
}

Write-Host '>> Conferindo o código de verificação (SHA-1) com o do catálogo'
Write-Progresso 86 'Conferindo se o arquivo veio perfeito...'
$hash = (Get-FileHash $esd -Algorithm SHA1).Hash
if ($sha1 -and $hash -ne $sha1) {
    Remove-Item $esd -Force
    Stop-ComErro "O arquivo veio diferente do oficial (SHA-1 $hash, esperado $sha1). Apaguei; rode de novo para baixar outra vez."
}
Write-Host '   Confere com o catálogo da Microsoft.'

# 4) Montar a ISO -------------------------------------------------------------------
function Invoke-DismBug([string[]]$Argumentos) {
    $saida = & "$env:SystemRoot\System32\dism.exe" /English @Argumentos 2>&1
    if ($LASTEXITCODE -ne 0) { throw "DISM falhou ($LASTEXITCODE): $(($saida | Select-Object -Last 5) -join ' ')" }
    return $saida
}
$midia = Join-Path $Temp 'midia'
try {
    if (Test-Path $midia) { cmd.exe /c "rd /s /q `"$midia`"" | Out-Null }
    New-Item -ItemType Directory -Force $midia | Out-Null

    # O arquivo tem várias imagens dentro: os arquivos do pendrive, o WinPE,
    # o programa de instalação e as edições. Achamos cada uma pelo nome.
    $info = Invoke-DismBug @('/Get-WimInfo', "/WimFile:$esd")
    $imagens = @(); $atual = $null
    foreach ($l in $info) {
        if ($l -match '^Index : (\d+)') { $atual = @{ Indice = [int]$Matches[1]; Nome = '' }; $imagens += $atual }
        elseif ($l -match '^Name : (.+)$' -and $atual) { $atual.Nome = $Matches[1].Trim() }
    }
    $iMidia = ($imagens | Where-Object { $_.Nome -match 'Setup Media' } | Select-Object -First 1).Indice
    $iPE    = ($imagens | Where-Object { $_.Nome -match 'Windows PE' } | Select-Object -First 1).Indice
    $iSetup = ($imagens | Where-Object { $_.Nome -match 'Windows Setup' -and $_.Nome -notmatch 'Media' } | Select-Object -First 1).Indice
    $iPro   = ($imagens | Where-Object { $_.Nome -match '^Windows 1\d Pro$' } | Select-Object -First 1).Indice
    if (-not ($iMidia -and $iPE -and $iSetup -and $iPro)) {
        throw "Não reconheci as imagens do arquivo: $(($imagens | ForEach-Object { "$($_.Indice)=$($_.Nome)" }) -join '; ')"
    }

    Write-Host '>> Montando a ISO: arquivos do pendrive'
    Write-Progresso 88 'Montando a ISO: arquivos do pendrive...'
    Invoke-DismBug @('/Apply-Image', "/ImageFile:$esd", "/Index:$iMidia", "/ApplyDir:$midia") | Out-Null

    Write-Host '>> Montando a ISO: programa de instalação (boot.wim)'
    Write-Progresso 90 'Montando a ISO: programa de instalação...'
    $boot = Join-Path $midia 'sources\boot.wim'
    Invoke-DismBug @('/Export-Image', "/SourceImageFile:$esd", "/SourceIndex:$iPE", "/DestinationImageFile:$boot", '/Compress:max') | Out-Null
    Invoke-DismBug @('/Export-Image', "/SourceImageFile:$esd", "/SourceIndex:$iSetup", "/DestinationImageFile:$boot", '/Compress:max', '/Bootable') | Out-Null

    Write-Host '>> Montando a ISO: Windows 11 Pro (install.wim)'
    Write-Progresso 92 'Montando a ISO: Windows 11 Pro (demora uns minutos)...'
    $install = Join-Path $midia 'sources\install.wim'
    Invoke-DismBug @('/Export-Image', "/SourceImageFile:$esd", "/SourceIndex:$iPro", "/DestinationImageFile:$install", '/Compress:max') | Out-Null

    Write-Host '>> Gerando o arquivo .iso'
    Write-Progresso 97 'Gerando o arquivo .iso...'
    $oscdimg = @(
        "${env:ProgramFiles(x86)}\Windows Kits\10\Assessment and Deployment Kit\Deployment Tools\amd64\Oscdimg\oscdimg.exe",
        (Join-Path $RaizBug 'Builder\oscdimg.exe')
    ) | Where-Object { Test-Path $_ } | Select-Object -First 1
    if (-not $oscdimg) { throw 'Não achei o oscdimg.exe (Windows ADK ou Builder\oscdimg.exe). Gere uma ISO no Builder uma vez para ele baixar.' }
    $rotulo = ('CCCOMA_X64FRE_{0}_DV9' -f $Idioma.ToUpper())
    $bootdata = "2#p0,e,b$midia\boot\etfsboot.com#pEF,e,b$midia\efi\microsoft\boot\efisys.bin"
    $parcialIso = "$isoFinal.part"
    & $oscdimg '-m' '-o' '-u2' '-udfver102' "-l$rotulo" "-bootdata:$bootdata" "$midia" "$parcialIso" | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "oscdimg falhou (código $LASTEXITCODE)" }
    Move-Item $parcialIso $isoFinal -Force
} catch {
    Stop-ComErro "Não consegui montar a ISO: $($_.Exception.Message). O arquivo baixado ficou em $Temp; rode de novo para tentar só a montagem."
} finally {
    if (Test-Path $midia) { cmd.exe /c "rd /s /q `"$midia`"" | Out-Null }
}

# Deu tudo certo: apaga o arquivo baixado (a ISO já tem o que importa).
Remove-Item $esd, $cab, $xmlArq -Force -ErrorAction SilentlyContinue
Write-Progresso 100 'Pronto!'
Write-Host ''
Write-Host ("Windows 11 {0} Pro baixado da Microsoft e pronto: {1:N2} GB. Bora, cúmplice!" -f $versao, ((Get-Item $isoFinal).Length / 1GB))
Write-Host "ISO BAIXADA: $isoFinal"
