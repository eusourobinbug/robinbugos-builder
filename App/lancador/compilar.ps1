<#
  ROBIN BUG OS - compila o "Robin Bug Central.exe"
  BUG — O Fora da Lei do Código | Robin Bug — @eusourobinbug! 🎭🏹

  Usa o compilador C# que já vem no Windows (.NET Framework 4), então não
  precisa baixar nada. Gera RobinBugOS\Robin Bug Central.exe com o ícone do Bug.
  Só precisa rodar de novo se mudar o RobinBugCentral.cs.
#>
$ErrorActionPreference = 'Stop'
$aqui  = $PSScriptRoot
$raiz  = Split-Path (Split-Path $aqui -Parent) -Parent
$csc   = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
$saida = Join-Path $raiz 'Robin Bug Central.exe'
$icone = Join-Path $raiz 'Builder\recursos\robinbug.ico'

if (-not (Test-Path $csc)) { throw "Compilador C# não encontrado: $csc" }
& $csc /nologo /target:winexe /optimize+ /codepage:65001 "/out:$saida" "/win32icon:$icone" "/win32manifest:$aqui\app.manifest" `
       /reference:System.Windows.Forms.dll "$aqui\RobinBugCentral.cs"
if ($LASTEXITCODE -ne 0) { throw "A compilação falhou (código $LASTEXITCODE)." }
Write-Host "Pronto: $saida" -ForegroundColor Green
