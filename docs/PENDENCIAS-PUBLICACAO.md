# Pendências de publicação — RobinBugOS Builder

Estado: staging limpo pronto para criar o repositório `robinbugos-builder`
(código-fonte beta). **Sem ISO, sem download testado, sem release.**

## Já feito neste pacote

- Só lista de permissão a partir de `RobinBugOS/`: código da Central, Builder,
  Toolbox, Ferramentas, Instalador (telas) e artes próprias.
- **Fora do pacote**: as duas ISOs da pasta original (oficial e gerada
  Extremo/SemDefender), `instalador-robinbug.wim`, `oscdimg.exe` (duas
  cópias), `OpenShellSetup.exe`, instaladores embutidos
  (`BugTorrent-Setup.exe`, `RobinBugBrowser-Setup.exe`), o executável já
  compilado da Central, `runtimes/` e `logs/` (vazias), e a pasta antiga
  `RobinHood/` (versão anterior/duplicada do mesmo gerador).
- **Ativação/chaves**: nenhuma ferramenta de ativação, KMS ou chave de
  produto no código. O `autounattend.xml` tem `<Key></Key>` vazio e o Builder
  avisa "NÃO ativa o Windows; use a sua licença".
- **Padrão seguro aplicado no código** (antes era o contrário): Builder e
  Central agora nascem em **Lite + Com Defender + firewall ligado + UAC
  normal**, instalador próprio/runtimes/apps desligados. Sem Defender,
  Extremo, sem firewall e UAC sem avisar viraram modo avançado rotulado.
- Open-Shell virou opcional de verdade: sem o instalador, o build segue com
  o menu do Windows; com ele, o hash oficial continua sendo conferido.
- `App/central.json` sanitizado (tinha o caminho local da ISO do PC do
  Robin) e `Builder/recursos/apps/apps.json` esvaziado (apontava para
  instaladores embutidos que não vão no pacote).
- README/GUIA com beta honesto, backup obrigatório e teste em VM;
  LICENSE MIT (marca/artes separadas), THIRD_PARTY_NOTICES, .gitignore.

## Antes de qualquer download/release

1. **Testes em máquina virtual** do padrão seguro: gerar ISO Lite/Com
   Defender a partir de ISO oficial, instalar em VM (Hyper-V/VirtualBox),
   conferir primeiro boot, Defender/firewall/UAC ligados, Windows Update,
   Toolbox e desinstalação/retorno. Registrar build da ISO oficial usada.
2. Testar a Central do Bug compilada a partir deste staging
   (`App/lancador/compilar.ps1`) e o fluxo "baixar da Microsoft".
3. Conferir o caminho sem Open-Shell/runtimes/apps (padrão) e, separado, o
   modo avançado completo em VM — sem transformar avançado em padrão.
4. Revisar `autounattend.xml` (usuário local sem senha + login automático:
   documentar o risco e oferecer senha na tela de boas-vindas).
5. Hashes SHA-256 de qualquer arquivo de release e notas em português.
6. Só então divulgar (texto pronto em
   `divulgacao-robinbugos-builder-pronta.md`, fora do repositório).
