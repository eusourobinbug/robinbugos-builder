# Avisos de terceiros — RobinBugOS Builder

O código deste projeto é MIT (veja `LICENSE`), com nome, personagem e artes
do Robin Bug protegidos separadamente. **Nenhum componente de terceiros vem
embutido neste repositório.** Os itens abaixo são opcionais, desligados no
padrão seguro, e só entram se você ligar a opção correspondente — baixados
das fontes oficiais, com conferência de assinatura/hash quando o código faz
essa verificação.

| Componente | Para quê | Como entra | Licença/termos |
|---|---|---|---|
| Windows 11 (ISO oficial) | Base da ISO gerada | Você fornece a sua ISO e a sua licença | Termos da Microsoft; não redistribuir a ISO gerada |
| oscdimg.exe / Windows ADK / DISM | Gerar ISO inicializável e editar a imagem | ADK instalado por você ou download do servidor oficial da Microsoft com conferência | Ferramentas da Microsoft, nos termos dela |
| Open-Shell (menu Iniciar clássico) | Menu estilo Windows 7 | Opcional: você coloca o instalador oficial em `Builder/recursos/`; o Builder confere o SHA-256 da v4.4.198 e para se não conferir | Licença do projeto Open-Shell (código aberto); conferir no repositório oficial antes de redistribuir |
| Runtimes de jogos (Visual C++, DirectX, .NET, XNA, WebView2) | Jogos antigos/novos no primeiro boot | Opção avançada `-IncluirRuntimes`; `Ferramentas/baixar-runtimes.ps1` baixa via winget/Microsoft e confere assinatura da Microsoft | Termos da Microsoft para cada runtime |
| Apps do Robin Bug (Browser, BugTorrent) | Já instalados na ISO gerada | Opção avançada `-IncluirApps`; `Ferramentas/preparar-apps.ps1` junta instaladores que você mesmo gerou | Projetos do Robin Bug, licenças próprias |

Artes em `imagens/`, `Builder/recursos/`, `Instalador/img/` e `Toolbox/img/`
são do Robin Bug e ficam fora da licença MIT do código.
