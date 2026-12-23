# Robin Bug OS — Guia completo

> 🚧 **BETA — leia antes:** este pacote é o **aplicativo gerador** (Central do Bug + Builder + Toolbox), **sem ISO do Windows, sem WIM, sem oscdimg e sem instaladores de terceiros embutidos**. Você fornece a sua ISO oficial do Windows 11 e a sua licença; nada aqui ativa o Windows. **Padrão seguro:** Lite + Com Defender + firewall ligado + UAC normal, sem runtimes/apps embutidos. Sem Defender, Extremo, sem firewall e UAC sem avisar são **modo avançado**, só para teste em máquina virtual. Faça **backup** antes e teste em VM. Trechos antigos deste guia que falam em firewall desligado/UAC sem avisar/apps já instalados descrevem o modo avançado, não o padrão.

**BUG — O Fora da Lei do Código** 🃏
Um criador anônimo, mascarado, debochado e movido a café, que transforma problemas do dia a dia em ferramentas gratuitas.

> 🃏 *"Meu plano maligno? Você não pagar nada."*

Projeto de estudo com ferramentas em PowerShell para criar e ajustar um **Windows 11 Pro leve, focado em jogos**, com a cara do Robin Bug:

| Ferramenta | Arquivo | Quando usar |
|---|---|---|
| **Gerador de imagens** | `Ferramentas\gerar-imagens.ps1` | Quando trocar ou acrescentar fotos do Bug. |
| **Builder** | `Builder\RobinBug-Builder.ps1` | **Antes de instalar.** Pega a ISO oficial e gera a ISO do Robin Bug OS. |
| **Toolbox** | `Toolbox\RobinBug-Toolbox.ps1` + `janela.ps1` | **Depois de instalado.** Janela no Estilo Bug com ajustes que podem ser desfeitos. |

> 🆕 **Instalação em um passo:** no pendrive, a única coisa que você escolhe é o **disco**. Todo o resto é sozinho: partições,
> cópia, usuário, **tema do Bug já aplicado**, **runtimes de jogos** (Visual C++ 2005–2022, DirectX, .NET 8/9, XNA, WebView2),
> **Robin Bug Browser** e **BugTorrent** já instalados.

> ⚠️ **Regras do projeto:** não ativa o Windows (use a sua licença), não baixa nada de sites desconhecidos e a ISO gerada é para uso pessoal — não redistribua.

---

## 1. Estrutura das pastas

```
win 11 mod\
├── Windows11_Client_x64_pt-br_26300_9457.iso   ← ISO oficial (nunca é alterada)
└── RobinBugOS\
    ├── Robin Bug Central.exe        ← O APLICATIVO: dois cliques e pronto (veja 4.1)
    ├── App\
    │   ├── RobinBug-Central.ps1     ← a janela da Central do Bug
    │   └── lancador\                ← código do .exe (compilar.ps1 recria o .exe)
    ├── GUIA.md                      ← este guia
    ├── marca.json                   ← nome, assinatura, bordão e links das redes
    ├── imagens\                     ← fotos ORIGINAIS do Bug (01-rosto, 02-telhado...)
    ├── Ferramentas\
    │   ├── baixar-windows.ps1       ← baixa o Windows 11 oficial sozinho (última versão ou Insider)
    │   ├── gerar-imagens.ps1        ← cria papéis de parede, foto, ícone, botão...
    │   ├── gerar-tema.ps1           ← desenha os ícones e ponteiros do mouse do tema dark
    │   ├── gerar-icone-toolbox.ps1  ← ícone do Toolbox + banner dos Canais (Toolbox\img)
    │   ├── baixar-runtimes.ps1      ← baixa os runtimes de jogos oficiais (recursos\runtimes)
    │   ├── preparar-apps.ps1        ← junta o Robin Bug Browser e o BugTorrent (recursos\apps)
    │   └── montar-instalador.ps1    ← põe o instalador do Bug dentro do WinPE
    ├── Instalador\
    │   ├── instalador.hta           ← as telas do instalador próprio
    │   └── img\                     ← fotos usadas nas telas
    ├── Builder\
    │   ├── RobinBug-Builder.ps1     ← cria a ISO
    │   ├── primeiro-boot.ps1        ← roda sozinho no fim da instalação
    │   ├── boas-vindas.ps1          ← tela divertida do primeiro login
    │   ├── robinbug.theme           ← tema escuro + papéis de parede em sequência
    │   ├── autounattend.xml         ← instalação sem perguntas
    │   ├── oscdimg.exe              ← ferramenta da Microsoft que gera a ISO
    │   └── recursos\                ← gerado pelo gerar-imagens + Open-Shell + runtimes\ + apps\
    └── Toolbox\                     ← vai para C:\RobinBug
        ├── RobinBug-Toolbox.ps1     ← as funções (o que cada botão faz) e o modo texto (-Console)
        ├── janela.ps1               ← a janela no Estilo Bug
        └── img\                     ← toolbox.ico e robin-bug.jpg (banner dos Canais)
```

---

## 2. A marca dentro do Windows

| Onde | O que aparece |
|---|---|
| **Instalador** (tela de boot do pendrive) | **Instalador próprio do Robin Bug** (veja a seção 4.9): telas do Bug, fotos passando e frases durante a cópia. Sem ele, o instalador da Microsoft com o fundo do Bug. |
| **Usuário** | Conta local **RobinBug**, que aparece como **Robin Bug OS**, sem senha e com login automático. |
| **Foto de perfil** | O retrato do rosto mascarado (`01-rosto`). |
| **Primeiro login** | Tela cheia com os 12 papéis de parede passando e frases do Bug, depois o cartão de boas-vindas com os canais. O tema do Bug é aplicado de novo nesse momento (veja 3.2). |
| **Apps do Bug** | **Robin Bug Browser** e **BugTorrent** já instalados em `C:\Program Files`, com atalho na Área de Trabalho e no menu Iniciar. |
| **Runtimes de jogos** | Visual C++ 2005–2022 (x86 e x64), DirectX jun/2010, .NET Desktop 8 e 9, XNA 4.0 e WebView2, instalados no primeiro boot sem internet. |
| **Firewall** | **Ligado** no padrão seguro (desligado só no modo avançado `-SemFirewall $true`) (perfis Domínio, Privado e Público), sem o aviso da Segurança do Windows. Religa em Toolbox → Segurança. |
| **UAC** | **Normal** no padrão seguro ("nunca notificar" só no modo avançado): programas que pedem administrador abrem direto. O UAC não é desligado por completo (isso quebraria a Store). |
| **Limpeza automática** | Tarefa "Robin Bug - Limpeza automática", todo domingo 12h: temporários, cache do Update, relatórios de erro, logs antigos. Registro em `C:\RobinBug\logs\limpeza.log`. |
| **Área de Trabalho** | 12 papéis de parede com a marca, trocando sozinhos a cada 10 minutos. Modo escuro e cor vermelha. |
| **Tela de bloqueio** | O Bug no telhado. |
| **Menu Iniciar** | Clássico do **Windows 7** (Open-Shell), tema escuro e **botão Iniciar com o rosto do Bug**. |
| **Configurações → Sistema → Sobre** | Logo do Bug, fabricante "Robin Bug OS" e link de suporte para o YouTube. |
| **Nome do PC** | `ROBINBUG-PC`. |
| **Ponteiro do mouse** | Esquema **"Robin Bug OS"**: seta preta com contorno vermelho neon, mão azul nos links, **mira de FPS** no modo precisão e um anel vermelho e azul girando quando o PC está ocupado. |
| **Pastas** | Todas as pastas viram pastas escuras com neon vermelho e azul e o rosto do Bug. Documentos, Downloads, Músicas, Imagens, Vídeos e Área de Trabalho ganham um símbolo próprio no meio. |
| **Nomes** | "Este Computador" vira **QG do Bug**, a Lixeira vira **Lixeira do Bug** e o disco C: se chama **Robin Bug OS**. Os dois primeiros aparecem na Área de Trabalho. |
| **Pasta de jogos** | `C:\Jogos`, com ícone de controle e fixada no Acesso rápido. |
| **Atalhos** | "Robin Bug Toolbox" e "Robin Bug - Canais", com o ícone do Bug. |

**Assinatura:** Robin Bug — @eusourobinbug! 🎭🏹

**Canais (todos @eusourobinbug):** YouTube, Instagram, TikTok, Facebook, Kwai e X.
**Fóruns e comunidades:** Reddit, Discord, GitHub e TabNews.

Os links ficam em `marca.json`. Para trocar um link (por exemplo, colocar o convite do Discord), edite esse arquivo e gere a ISO de novo.

> 💡 O navegador que vem instalado é o **Robin Bug Browser**. Clicar num canal na tela de boas-vindas **copia o link**; no Toolbox, o clique abre no navegador e também copia.

---

## 3. Gerador de imagens

Pega as fotos de `imagens\` e cria tudo em `Builder\recursos\`:

| Arquivo | Uso |
|---|---|
| `papeis-de-parede\robinbug-01..12.jpg` | 1920×1080 com a marca no canto. As fotos quadradas ganham um fundo desfocado para virar tela larga. |
| `tela-de-bloqueio.jpg` | Foto `02-telhado`. |
| `instalador.bmp` | Fundo do instalador do Windows. |
| `fotos-de-perfil\user*.png` | Foto de perfil nos tamanhos que o Windows usa (32, 40, 48, 192, 448). |
| `logo-oem.bmp` | Logo em Configurações → Sobre. |
| `botao-iniciar.png` | Botão Iniciar redondo com o rosto do Bug (normal, mouse em cima e clicado). |
| `robinbug.ico` | Ícone dos atalhos. |

**Como rodar** (precisa ser o Windows PowerShell, com `-STA`):
```
cd "D:\Claude\win 11 mod\RobinBugOS\Ferramentas"
powershell -STA -ExecutionPolicy Bypass -File .\gerar-imagens.ps1
```
Para acrescentar um papel de parede, coloque a foto em `imagens\` (webp, jpg ou png) e rode de novo. A ordem segue o nome do arquivo. O `01-...` é sempre a foto de perfil e o `02-...` a tela de bloqueio.

### 3.1 Tema dark: ícones e ponteiros (`gerar-tema.ps1`)

Desenha do zero, com as cores do Bug (preto azulado, vermelho e azul neon), tudo em vetor, nítido em qualquer tamanho:

| Saída (`Builder\recursos\tema\`) | O que é |
|---|---|
| `icones\pasta.ico`, `pasta-aberta.ico` | Ícone de **todas** as pastas, com o rosto do Bug |
| `icones\pasta-documentos/-downloads/-musicas/-imagens/-videos/-area-de-trabalho.ico` | Pastas do usuário, cada uma com seu símbolo |
| `icones\pasta-jogos.ico` | `C:\Jogos`, com um controle |
| `icones\este-pc.ico` | QG do Bug: monitor com o Bug na tela |
| `icones\lixeira-vazia.ico`, `lixeira-cheia.ico` | Lixeira do Bug |
| `icones\disco.ico` | Discos |
| `cursores\*.cur`, `*.ani` | Ponteiros: seta, ajuda, mão, texto, mira, proibido, redimensionar (4), mover, e os animados **ocupado** e **trabalhando** |
| `previa.png` | Folha com tudo, para conferir |

Os ponteiros caneta, seta para cima, alfinete e pessoa (quase nunca aparecem) usam os pretos do próprio Windows.

```
powershell -STA -ExecutionPolicy Bypass -File .\gerar-tema.ps1
```

Onde cada coisa é aplicada:
- **Builder:** copia os ícones para `C:\Windows\Resources\Themes\RobinBug` e os ponteiros para `C:\Windows\Cursors\RobinBug`. Grava o esquema de ponteiros, o ícone de todas as pastas (`Shell Icons`), o ícone do disco C: e os nomes QG do Bug e Lixeira do Bug.
- **`robinbug.theme`:** ponteiros e ícones da Área de Trabalho fazem parte do tema, então reaplicar o tema traz tudo de volta.
- **`primeiro-boot.ps1`:** dá o nome "Robin Bug OS" ao disco C: e cria `C:\Jogos`.
- **`tema-usuario.ps1`** (primeiro login): aplica o tema inteiro de novo, confere e corrige o que faltar, ícones das pastas do usuário, `C:\Jogos` no Acesso rápido, QG do Bug e Lixeira na Área de Trabalho.

### 3.2 Por que o tema não aparecia (e como ficou)

No primeiro login o Windows aplicava o tema padrão dele (`aero.theme`) **por cima** do perfil que o Builder tinha preparado:
papel de parede, cor e ponteiros voltavam ao normal. Agora são três camadas:

1. **Tema padrão do Windows = tema do Bug:** o Builder grava `InstallTheme`/`DefaultTheme` apontando para `robinbug.theme`, e o `CurrentTheme`, a cor de destaque e o modo escuro no perfil padrão.
2. **`tema-usuario.ps1` no login:** espera a Área de Trabalho abrir, aplica o `robinbug.theme` (como um clique duplo nele, fechando a tela de Personalização sozinho) e **confere** ponteiros, papel de parede e modo escuro. O que não entrou é gravado direto e o Windows é avisado na hora.
3. **Tenta até dar certo:** ele fica em `HKCU\...\Run` (não `RunOnce`) e só sai de lá quando a conferência passa. Registro em `C:\RobinBug\logs\tema.log`.

### 3.3 Ícone do Toolbox e banner (`gerar-icone-toolbox.ps1`)

Ícone exclusivo do Toolbox (família Bug): olhos de **porcas sextavadas azuis** e sorriso de **chave de boca vermelha**. O banner
dos Canais é convertido de WebP para JPG, porque o Robin Bug OS vem sem o leitor de WebP. Usa o FFmpeg se o Windows não tiver o leitor.
```
powershell -STA -ExecutionPolicy Bypass -File .\gerar-icone-toolbox.ps1
```

### 3.4 Runtimes e apps do Bug

| Script | O que faz |
|---|---|
| `baixar-runtimes.ps1` | Baixa pelo **winget** (repositório oficial, confere o SHA-256) e o DirectX completo do `download.microsoft.com`. Cada arquivo tem a **assinatura digital da Microsoft** conferida; o que não for assinado é apagado. Gera `recursos\runtimes\runtimes.json`. `-Atualizar` baixa as versões novas. |
| `preparar-apps.ps1` | Copia `navegador do bug\dist\RobinBugBrowser-Setup.exe` e `Torrent\dist\BugTorrent Setup x.y.z.exe` para `recursos\apps`. Gerou versão nova de um deles? Rode de novo. `-CompilarTorrent` roda o `npm run dist` do BugTorrent. |

O Builder roda os dois sozinho se as pastas ainda não existirem. No primeiro boot, o `primeiro-boot.ps1` instala tudo em silêncio e apaga os instaladores.

---

## 4. Builder — passo a passo

### 4.1 Como rodar: Central do Bug (o aplicativo)

Dois cliques em **`Robin Bug Central.exe`**, na pasta `RobinBugOS`. O Windows pede permissão de administrador; clique em **Sim**. Não precisa digitar nenhum comando.

| Parte da janela | O que faz |
|---|---|
| **Unidade de trabalho** 🆕 | Lista **todas** as unidades do PC (C, D, E, F, G, H... e pendrives/HDs externos), com o espaço livre de cada uma e um aviso quando falta espaço (gerar a ISO pede uns 40 GB; baixar o Windows, uns 11 GB). A Central monta tudo em `<unidade>:\RobinBug_Trabalho`. **Automático** usa o D: se existir; senão, o disco com mais espaço livre fora o do Windows. A escolha fica salva em `App\central.json`, e a lista se atualiza quando você liga um HD externo. |
| **ISO do Windows 11** 🆕 | Mostra qual ISO oficial vai ser usada (nome, versão, tamanho, pasta). **📂 Escolher ISO...** usa uma ISO que você já tem, em qualquer pasta (a escolha fica salva em `App\central.json`). **⬇ Baixar da Microsoft** baixa sozinho, com barra de progresso, escolhendo a versão: **Última versão** (a pública mais nova, ex.: 26H2): a Central descobre a versão mais nova com a Ferramenta de Criação de Mídia oficial (abre minimizada por alguns segundos, com a assinatura da Microsoft conferida), baixa o Windows 11 Pro pt-BR dos servidores da Microsoft, confere o SHA-1, monta a ISO e já passa a usá-la. Se a internet cair, clique de novo: continua de onde parou. **Desenvolvedor (Insider)**: a Microsoft só entrega essas ISOs para quem entra com a conta Microsoft inscrita no Windows Insider; a Central abre a página do Insider, você entra e clica em baixar, e ela pega a ISO sozinha da pasta Downloads quando o download termina. |
| **Gerar a ISO** | Escolha a variante (as duas, com ou sem Defender), o nível (Extremo ou Lite) e as opções. Depois clique em **▶ GERAR ISO**. Marque **"Só simular"** para testar sem alterar nada. |
| **Cancelar com segurança** | Para o build e limpa sozinho: descarta a imagem em edição, solta os registros e ejeta a ISO. As ISOs já prontas não são apagadas. |
| **Situação** | Confere a ISO oficial (com a versão, ex.: 26H2), o instalador do Bug, o tema, o espaço no C: e no D:, e se sobrou imagem montada. Mostra as últimas ISOs geradas. |
| **Etapa e tempo** | A etapa atual do Builder e há quanto tempo está rodando. |
| **Registro** | Tudo o que o Builder escreve. **Copiar registro** copia o texto para você mandar se der erro. |
| **Limpar montagens travadas** | Use se um build parou no meio (queda de luz, janela fechada). |
| **Gerar tema** | Recria os ícones e ponteiros do tema dark (`gerar-tema.ps1`). |
| **Recriar instalador do Bug** | Recria o WinPE com as telas do Bug (`montar-instalador.ps1`; precisa do Windows ADK). |
| **Abrir pasta das ISOs, último log e guia** | Atalhos rápidos. |

> 💡 Pelo prompt (PowerShell como administrador): `& '.\Ferramentas\baixar-windows.ps1'` baixa a última versão; `-Canal Desenvolvedor` faz o caminho do Insider; `-SoVer` só mostra qual versão a Microsoft oferece; `-Idioma en-us` troca o idioma. Precisa de uns 11 GB livres na pasta de trabalho e 6 GB na pasta das ISOs. A pasta de trabalho é a da lista **Unidade de trabalho**; no automático, `D:\RobinBug_Trabalho` ou, sem D:, o disco com mais espaço livre fora o do Windows (ex.: `E:\RobinBug_Trabalho`). O projeto funciona em qualquer unidade onde a pasta `RobinBugOS` estiver; as ISOs geradas ficam na pasta acima dela.

Enquanto um build roda, **o PC não entra em suspensão**. Pode minimizar a janela e usar o computador. Se fechar a Central no meio, ela pergunta antes e limpa tudo.

> 💡 Se o antivírus reclamar do `.exe`: ele foi compilado no seu próprio PC pelo `App\lancador\compilar.ps1`, com o compilador que já vem no Windows. Ele só abre o `App\RobinBug-Central.ps1`.

#### Pelo PowerShell (modo antigo, ainda funciona)

```powershell
powershell -ExecutionPolicy Bypass -File "D:\Claude\win 11 mod\RobinBugOS\Builder\RobinBug-Builder.ps1"
```

Rode como Administrador. Adicione `-Simular` para testar. **Não clique dentro da janela** enquanto roda: o clique congela o script. Se isso acontecer, aperte **Esc**.

As ISOs ficam em `D:\Claude\win 11 mod\`:
- `RobinBugOS_Win11_Pro_Extremo_ComDefender.iso`
- `RobinBugOS_Win11_Pro_Extremo_SemDefender.iso`

Tempo estimado: 40–90 minutos por variante (a compactação ESD é a parte mais demorada).

### 4.2 Parâmetros

| Parâmetro | Valores | Padrão | O que faz |
|---|---|---|---|
| `-Iso` | caminho | procura sozinho | ISO oficial de origem (a Central passa a que você escolheu) |
| `-Defender` | `ComDefender`, `SemDefender`, `Ambas` | `ComDefender` | Quais versões gerar |
| `-Nivel` | `Lite`, `Extremo` | `Lite` | Quanto remover (veja 4.3) |
| `-PastaTrabalho` | caminho | `D:\RobinBug_Trabalho` | Pasta temporária (~40 GB) |
| `-PastaSaida` | caminho | pasta da ISO | Onde salvar a ISO final |
| `-AtivarNet35` | `$true`/`$false` | `$true` | Liga o .NET 3.5 (jogos antigos). **Só no Lite** (veja o aviso abaixo) |
| `-CompactarESD` | `$true`/`$false` | `$true` | ISO menor, mas demora mais |
| `-InstaladorProprio` | `$true`/`$false` | `$false` | Usa as telas do Bug no boot (precisa do `montar-instalador.ps1`, veja 4.9) |
| `-IncluirRuntimes` | `$true`/`$false` | `$false` | Já instala os runtimes de jogos no primeiro boot (veja 3.4) |
| `-IncluirApps` | `$true`/`$false` | `$false` | Já instala o Robin Bug Browser e o BugTorrent (veja 3.4) |
| `-SemFirewall` | `$true`/`$false` | `$false` | Avançado: firewall desligado (padrão: ligado) |
| `-UACNuncaNotificar` | `$true`/`$false` | `$false` | Avançado: UAC em "Nunca notificar" (padrão: normal) |
| `-Simular` | — | — | Só mostra, não altera |

### 4.3 Lite × Extremo

| | **Lite** | **Extremo** |
|---|---|---|
| Apps, Edge, OneDrive, pacotes removidos | ✅ | ✅ |
| Ajustes de registro e marca Robin Bug | ✅ | ✅ |
| Pasta WinSxS reduzida ao mínimo | ❌ | ✅ (vários GB a menos) |
| WinRE (recuperação) removido | ❌ | ✅ (~600 MB a menos) |
| Recebe atualizações do Windows | ✅ | ❌ (desligado) |
| Instalar idiomas / recursos opcionais depois | ✅ | ❌ |
| "Restaurar o PC" / reparo automático | ✅ | ❌ (use pendrive) |
| .NET 3.5 já ativado | ✅ | ❌ (instale depois pelo Toolbox) |

> ⚠️ **Por que o .NET 3.5 ficou só no Lite (era o erro nos 50%):** ligar o .NET 3.5 com a imagem desmontada deixa uma operação "pendente" para o Windows terminar durante a instalação. No Extremo, o WinSxS reduzido apaga o que essa operação precisa, e a instalação travava em ~50%. Agora o Extremo pula o .NET 3.5, e o Builder confere se sobrou alguma pendência antes de reduzir o WinSxS. **ISOs geradas antes dessa correção devem ser refeitas.**

### 4.4 O que cada função do Builder faz

| Função | Explicação |
|---|---|
| `Test-Administrador` | Confere se o PowerShell está como Administrador. |
| `Invoke-Dism` | Roda o **DISM** (ferramenta oficial da Microsoft para editar imagens), com saída em inglês para o script conseguir ler. |
| `Grant-AcessoTotal` | Toma posse de arquivos do "TrustedInstaller" e dá controle aos Administradores (SID `S-1-5-32-544`, que funciona em qualquer idioma). |
| `Remove-Caminho` | Apaga um arquivo ou pasta da imagem, tomando posse antes. |
| `Mount-Hives` / `Dismount-Hives` | Carregam os arquivos de registro da imagem em `HKLM\RB_*` para edição e depois descarregam. |
| `Set-RegOffline` / `Remove-RegOffline` | Gravam ou apagam valores no registro da imagem. |
| `Set-ServicoOffline` | Muda como um serviço inicia (2 automático, 3 manual, 4 desativado). |
| `Get-Oscdimg` | Acha o `oscdimg.exe`. Se baixar do servidor da Microsoft, só aceita se tiver assinatura da Microsoft **ou** o SHA-256 oficial. |
| `Copy-BaseDaIso` | Copia a ISO para a pasta de trabalho, menos o `install.wim`. |
| `Get-IndicePro` / `Get-InfoWim` | Acham o índice do Windows 11 **Pro** pelo nome da edição e leem idioma e versão. |
| `Remove-AppsProvisionados` | Remove apps modernos por **lista branca** (`$AppsParaManter`). |
| `Remove-PacotesSistema` | Remove IE, Media Player antigo, Gravador de Passos, voz/escrita/OCR, Hello facial, PowerShell ISE etc. |
| `Remove-ArquivosDefender` | (SemDefender) Apaga as pastas do Defender, que nesta build não é pacote removível. |
| `Remove-EdgeOneDrive` | Apaga Edge, atualizador, WebView2 do sistema e instalador do OneDrive. |
| `Remove-WinRE` / `Reduce-WinSxS` | (Extremo) Tiram a recuperação e reduzem o WinSxS ao mínimo. |
| `Set-AjustesRegistro` | Todos os ajustes de registro, incluindo a marca (veja 4.5). |
| `Set-ArquivosExtras` | Copia Toolbox, `marca.json`, boas-vindas, ícone, botão, Open-Shell, papéis de parede, tema, tela de bloqueio e fotos de perfil. Também cria o `SetupComplete.cmd` e coloca o `autounattend.xml`. |
| `Edit-BootWim` | Ajusta o **instalador**: aceita PCs sem TPM 2.0/Secure Boot e troca o fundo pela imagem do Bug. |
| `New-Iso` | Gera a ISO, que dá boot em BIOS antigo e em UEFI. |
| `Build-Variante` | Junta tudo para uma variante. |

Antes de começar, o Builder confere se todos os arquivos de `recursos\` existem e se o `OpenShellSetup.exe` é o oficial (SHA-256 da versão 4.4.198 publicada no GitHub).

### 4.5 O que é removido, o que fica e os ajustes

**Apps que FICAM:** winget (instala programas **sem navegador**), Bloco de Notas e, só na ComDefender, a Segurança do Windows.

**Apps que SAEM:** Store, Xbox, Copilot, Outlook novo, Teams, Clipchamp, Notícias, Clima, Mapas, Fotos, Câmera, Calculadora, Paint, Captura, Gravador de Som, Relógio, Dicas, Vincular ao Celular, Solitaire, To Do, Power Automate, Família, Terminal, Widgets e outros. Tudo pode voltar pelo Toolbox (seções Programas e Store e Xbox).

**Também saem:** Edge, WebView2 do sistema, OneDrive, IE, Media Player antigo, WordPad, Gravador de Passos, voz/escrita/OCR, Hello facial, PowerShell ISE e papéis de parede extras.

| Grupo | O que faz |
|---|---|
| Requisitos de hardware | Instala sem TPM 2.0, Secure Boot, CPU suportada, 4 GB de RAM ou 64 GB de disco. |
| Conta local | `BypassNRO`: sem conta Microsoft e sem internet. |
| Sem propaganda | Sem apps patrocinados, sugestões, Spotlight na tela de bloqueio e ícones de propaganda. |
| Sem reinstalação | Impede que o Windows reinstale Outlook, DevHome, Teams e Edge. |
| IA e extras | Copilot, Recall, Widgets, Chat e Bing na pesquisa desligados. |
| Telemetria | Mínima, sem ID de anúncio e sem relatório de erros. |
| Espaço | Sem armazenamento reservado e sem hibernação. |
| Jogos | HAGS, Modo de Jogo, Game DVR desligado, prioridade MMCSS, mouse sem aceleração. |
| **Marca Robin Bug** | Logo e fabricante em "Sobre", tela de bloqueio, papel de parede, modo escuro, sem a animação "Olá" (entra a tela do Bug) e boas-vindas no primeiro login. |
| **Menu clássico** | Configurações do Open-Shell no perfil padrão: estilo Win7, tema "Midnight", botão do Bug e sem a janela de configuração na primeira vez. |
| SemDefender | Defender e SmartScreen desligados, página escondida. |
| Extremo | Windows Update desligado, mas **só no primeiro boot** (veja 4.6). Desligado dentro da imagem, ele travava a tela de configuração inicial em "Por que meu computador foi reiniciado?". |
| Lite | Update continua, mas não troca seus drivers. |

### 4.6 `primeiro-boot.ps1` (roda sozinho, uma vez, antes do primeiro login)

1. Ativa o plano **Desempenho Máximo** e desliga a hibernação.
2. Desativa as tarefas agendadas de telemetria (e as do Defender, na SemDefender). A `CreateObjectTask` **não** é desativada, porque a configuração inicial do Windows depende dela.
3. **Só no Extremo:** desliga o Windows Update (serviços `wuauserv`, `UsoSvc` e `WaaSMedicSvc`, mais as políticas). Isso fica aqui porque este script roda **depois** da tela de configuração inicial. Desligado antes, a etapa "ZDP" dessa tela falhava com "A tarefa está desabilitada" e reiniciava em loop.
4. Cria os atalhos **"Robin Bug Toolbox"** (abre a janela, como administrador, com o ícone próprio do Toolbox) e **"Robin Bug - Canais"**.
4a. Instala os **runtimes de jogos** que vieram na ISO (Visual C++, DirectX, .NET, XNA, WebView2), sem internet.
4b. Instala o **Robin Bug Browser** e o **BugTorrent** em `C:\Program Files`, com atalhos para todos os usuários.
4c. Desliga o firewall (se a ISO foi gerada com `-SemFirewall`) e agenda a **limpeza automática** semanal.
5. Instala em silêncio o **Open-Shell** (só o menu Iniciar).
6. Tema dark: renomeia o disco C: para "Robin Bug OS" e cria `C:\Jogos` com o ícone de controle.
7. Remove atalhos do Edge que sobrarem.

Registro em `C:\Windows\Setup\Scripts\primeiro-boot.log`.

### 4.7 `boas-vindas.ps1` (primeiro login)

1. **Tela cheia** com os papéis de parede se dissolvendo um no outro e frases na pegada do Bug ("Expulsando o Edge... sem ressentimentos.", "Telemetria? Aqui não, parceiro.", "Se der erro, o nome é BUG mesmo." ...). Tem botão **Pular** e a tecla **Esc**.
2. **Cartão de boas-vindas:** foto, o recado de que *este Windows foi pensado para os games*, os botões de cada canal, **Abrir o Toolbox** e **Bora jogar!**, o bordão e a assinatura.

Pelo atalho "Robin Bug - Canais" (ou Toolbox → **Canais do Bug**), abre só o cartão, numa janela normal.

### 4.8 `autounattend.xml` — instalação sem perguntas

Idioma, teclado ABNT2 e fuso pt-BR; aceita a licença; instala o Pro; não pede chave (ative depois com a sua); cria o usuário **RobinBug** ("Robin Bug OS") sem senha e com login automático; pula as telas de conta Microsoft, rede e privacidade; aplica o tema Robin Bug.

**A única pergunta que continua é "Onde instalar o Windows?"**, de propósito: assim ninguém apaga o disco errado. Para mudar o nome mostrado na tela, troque o `<DisplayName>`.

### 4.9 Instalador próprio Robin Bug

No lugar das telas azuis da Microsoft, o pendrive abre o instalador do Bug (`Instalador\instalador.hta`), que roda num **WinPE oficial** da Microsoft.

**As telas (a única pergunta é o disco):**
1. **"Onde o Bug vai morar?"**: abre **direto** nesta tela. Lista os discos com modelo e tamanho; o próprio pendrive não aparece, discos USB ganham um selo (e pedem confirmação) e discos com menos de 40 GB são recusados. Clique no disco e no botão **"Apagar o Disco N e instalar"**. Embaixo: *Instalador da Microsoft* (plano B), Reiniciar, Desligar e Prompt de comando.
2. **Instalando**: fotos passando, frases do Bug, barra de progresso real e as 4 etapas.
3. **"Missão cumprida!"**: pede para tirar o pendrive e reinicia sozinho em 15 segundos.
- Se algo falhar, aparece **"Deu BUG. Literalmente."** com o motivo, o final do registro e os botões *Tentar de novo* e *Usar o instalador da Microsoft*.

**O que ele faz por baixo, em ordem:**

| Etapa | Comando | Detalhe |
|---|---|---|
| Preparar o disco | `diskpart` | **Apaga o disco inteiro.** UEFI: partições EFI (300 MB) + MSR (16 MB) + Windows. BIOS antigo: uma partição ativa. Detecta sozinho qual é o seu caso. |
| Copiar o Windows | `dism /Apply-Image` | Aplica o `sources\install.esd` do pendrive. |
| Criar a inicialização | `bcdboot` | Usa o bcdboot do próprio Windows instalado. |
| Respostas automáticas | cópia | Coloca o `unattend.xml` em `Windows\Panther`, para o primeiro boot criar o usuário e aplicar o tema sem perguntar nada. |

> Precisa manter outras partições ou instalar ao lado de outro sistema? Use o botão **"Usar o instalador da Microsoft"**, que deixa escolher partições.

**Como montar (uma vez só):**
1. Instale o **Windows ADK** (marque só *Ferramentas de Implantação*) e o **Complemento Windows PE**. São gratuitos, do site oficial: <https://learn.microsoft.com/windows-hardware/get-started/adk-install>
2. PowerShell como Administrador:
   ```
   cd "D:\Claude\win 11 mod\RobinBugOS\Ferramentas"
   powershell -ExecutionPolicy Bypass -File .\montar-instalador.ps1
   ```
   Isso cria `Builder\recursos\instalador-robinbug.wim`, um WinPE com WMI, Scripting, HTA, português e teclado ABNT2, o fundo do Bug e o instalador abrindo sozinho.
3. Rode o Builder normalmente: ele troca o `boot.wim` da ISO por esse arquivo **e atualiza dentro dele** o `instalador.hta`, as fotos e o `unattend.xml`. Mudou só as telas? Não precisa recriar o WinPE: o próximo build já leva a versão nova.

**Testar as telas sem risco:** dê dois cliques em `Instalador\instalador.hta` no seu Windows. Fora do WinPE ele entra em **MODO DEMONSTRAÇÃO**: mostra discos de exemplo e simula a instalação sem tocar em nada.

---

## 5. Toolbox — a janela do Bug

Abra pelo atalho **"Robin Bug Toolbox"** da Área de Trabalho. Abre uma **janela no Estilo Bug** (escura, vermelho e azul neon):

| Parte | O que tem |
|---|---|
| **Menu lateral** | Início, Desempenho, Programas, Rede, Aparência, Privacidade, Limpeza, Windows Update, Segurança, Store e Xbox, Sistema e Canais do Bug. |
| **Cartões** | Cada ajuste tem um cartão com a explicação completa e os botões (ex.: *Ligar* / *Desligar*). O botão azul é o recomendado; o vermelho de contorno pede confirmação antes. |
| **Selos** | Dizem de bater o olho o que é cada ajuste: **Bom para jogos**, **Reinicie depois**, **Menos segurança**, **Só apaga lixo**, **Precisa de internet** e **Já vem assim no Bug OS**. |
| **Registro** (embaixo) | Mostra tudo o que está acontecendo, com o tempo. *Parar* interrompe uma tarefa longa; *Copiar* copia o texto para mandar se der erro. Também fica salvo em `C:\RobinBug\logs`. |
| **Canais do Bug** | Banner, redes e fóruns do @eusourobinbug. O clique abre no navegador (ou no Robin Bug Browser) e copia o link. |

Tudo roda em segundo plano: a janela não trava enquanto o winget baixa algo.

| Seção | O que faz |
|---|---|
| **Início** | **Perfil Jogos (um clique)**: ponto de restauração, Desempenho Máximo, Modo de Jogo sem gravação, HAGS, prioridade de jogos, mouse sem aceleração, telemetria mínima, sem sugestões e Copilot, limpeza de temporários. Não mexe no VBS nem no Defender. Também: dados do PC com a **versão do Windows** (ex.: *Windows 11 Pro · 26H2 · build 26300.9457*, lida do próprio Windows e atualizada sozinha; também aparece no topo da janela), abrir o Robin Bug Browser e o BugTorrent, limpeza rápida e ponto de restauração. |
| **Desempenho** | Plano de energia, hibernação, paginação, HAGS, Game DVR, **otimizações de tela cheia** 🆕, mouse, prioridade, efeitos visuais, **apps em segundo plano** 🆕, SysMain, VBS (⚠️ alguns anti-cheats exigem ligado) e **programas que abrem com o Windows** 🆕. |
| **Apps para games** | Marque e instale pelo winget, sem navegador, com os games primeiro: lojas (Steam, Epic, EA, Ubisoft, GOG, Battle.net, Amazon, Minecraft), **organizar a biblioteca** (Playnite, Heroic), **FPS e temperatura** (RivaTuner, Afterburner, HWiNFO, CPU-Z, GPU-Z, CrystalDiskInfo, Process Lasso), **controles e jogar à distância** (DS4Windows, Parsec, Moonlight), **gravar e falar** (Discord, OBS, ShareX, TeamSpeak), **emuladores** (RetroArch, PCSX2, Dolphin, PPSSPP), apps para o navegador e o BugTorrent (yt-dlp, FFmpeg, VLC), runtimes e navegadores. *Atualizar todos* e busca por nome/Id. |
| **Rede** 🆕 | DNS rápido (Cloudflare, Google ou automático), teste de ping, limpar cache de DNS e redefinir a rede. |
| **Aparência** | Tema do Bug (aplicar/desfazer), ícone do Bug nas pastas, menu Iniciar clássico, menu do botão direito, modo escuro, barra de tarefas, Explorer prático. |
| **Privacidade** | Telemetria, Copilot/Recall, anúncios, Bing. |
| **Limpeza** | **Limpeza automática semanal** (liga/desliga), **limpeza rápida** e **profunda** agora (a profunda também apaga Lixeira, shaders, miniaturas, Windows.old e roda o DISM no Lite), além de cada limpeza separada. Nunca apaga seus arquivos. |
| **Windows Update** | Pausar N dias, despausar, serviços, drivers. No Extremo, **não** religue. |
| **Segurança** | **Firewall** e **UAC** (ligar/voltar ao padrão), status do Defender, definições, verificação rápida, tempo real, exclusão da pasta de jogos, SmartScreen. |
| **Store e Xbox** | Store, Gaming Services, Xbox, Identity Provider e Game Bar. |
| **Sistema** | Informações, ponto de restauração, **consertar arquivos do Windows (SFC)** 🆕, **relatório da bateria** 🆕, Gerenciador de Dispositivos, reiniciar. |
| **Restaurar** 🆕 | Traz de volta o que a ISO tirou, direto da Microsoft: **Store**, Calculadora, Paint, Fotos, Ferramenta de Captura, Terminal, Media Player, Câmera, Relógio, Gravador de Som, Clima, **Edge**, **OneDrive** e o **.NET 3.5** (só no Lite). Explica também onde religar Update, firewall e UAC, e por que o Defender não volta na ISO SemDefender. |

**Modo texto (antigo):** `powershell -ExecutionPolicy Bypass -File C:\RobinBug\RobinBug-Toolbox.ps1 -Console`. Tem as mesmas opções
(menu **R** = Rede e extras) e o `?N` para ler a explicação. Se a janela não abrir, o Toolbox abre o modo texto sozinho e grava o motivo em `C:\RobinBug\logs\janela-erro.log`.

---

## 6. Ordem recomendada depois de instalar

1. Instale o **driver de vídeo**: Toolbox → **Programas** → buscar "NVIDIA" ou "AMD", ou leve o instalador num pendrive.
2. Os runtimes de jogos **já vêm instalados**. Só se um jogo reclamar: Toolbox → Programas → *Marcar todos os runtimes*.
3. Toolbox → Início → **Perfil Jogos** → reinicie.
4. Toolbox → Programas → instale a sua loja (Steam, Epic…).
5. Ative o Windows com a **sua** licença: Configurações → Sistema → Ativação.

## 7. Avisos importantes

- **Teste primeiro numa máquina virtual** (Hyper-V ou VirtualBox).
- **Sem senha + login automático** é prático num PC de jogos, mas qualquer pessoa que ligar o PC entra. Se quiser, crie uma senha em Configurações → Contas.
- **Versão SemDefender:** o PC fica sem antivírus. Só baixe de fontes oficiais.
- **Firewall desligado e UAC em "nunca notificar":** práticos para jogar e hospedar servidores, mas nada barra conexões nem pede confirmação para virar administrador. Em Wi-Fi público, religue o firewall (Toolbox → Segurança).
- **Versão Extremo:** sem atualizações de segurança. Para uso diário com internet, o **Lite** é mais seguro.
- **Anti-cheat:** Valorant (Vanguard), FACEIT e outros exigem TPM 2.0 e Secure Boot **ligados na BIOS**.
- **Open-Shell:** atualizações grandes do Windows às vezes quebram o menu clássico por uns dias. Toolbox → Aparência → "Voltar ao do Windows 11" volta o menu normal.
- A ISO é uma build **Insider (26300 / 26H2)**: pode ter bugs próprios e data de expiração.

---

Tem uma ideia? Um problema chato? Chega mais, cúmplice. Pode virar o próximo projeto. 🃏

**Robin Bug — @eusourobinbug! 🎭🏹**
