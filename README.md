# RobinBugOS Builder — Central do Bug 🛠️

🎭 O Robin Bug cria. 🤖 O Bugzinho explica. 💻 Você usa de graça.

O **RobinBugOS Builder** (a **Central do Bug**) é o aplicativo que gera uma
ISO personalizada do Windows 11 — mais leve, com a cara do Robin Bug — **a
partir da ISO oficial que você fornece**. Meu plano maligno? Você não pagar
nada.

> Aprendi uma coisa! Vem que eu te mostro. — Bugzinho

## Status atual: beta, código-fonte publicado, download em preparação 🚧

Este repositório traz o **código do gerador** (Central do Bug + Builder +
Toolbox), em beta. **Não há ISO pronta para baixar aqui — e não vai haver:**
distribuir ISO do Windows modificada não é o nosso plano. Também ainda não há
instalador testado do Builder; quando houver, ele aparece na página
**Releases** deste repositório, com hashes de verificação. Sem prometer data.

## O que NÃO vem neste pacote (de propósito)

- ❌ Nenhuma ISO ou WIM do Windows — **você fornece a sua ISO oficial**,
  baixada da Microsoft, e usa a **sua licença** do Windows.
- ❌ Nenhuma ferramenta de ativação e nenhuma chave de produto. Este projeto
  **não ativa o Windows**.
- ❌ Nenhum `oscdimg.exe` embutido: o Builder usa o do Windows ADK ou baixa
  do servidor oficial da Microsoft conferindo assinatura/hash.
- ❌ Nenhum instalador de terceiros embutido (Open-Shell, runtimes, apps):
  são opcionais, desligados no padrão, e baixados das fontes oficiais se
  você ligar as opções avançadas.

## Padrão seguro (o que vem ligado)

- **Lite** (mantém o Windows Update e as atualizações de segurança)
- **Com Defender** (antivírus do Windows ligado)
- **Firewall ligado** e **UAC normal** (avisando como o Windows faz)
- Instalador da Microsoft, sem runtimes/apps embutidos

## Modo avançado (separado, por sua conta e risco)

Sem Defender, nível Extremo (sem Windows Update), firewall desligado, UAC
"nunca notificar", instalador próprio e runtimes/apps embutidos são opções
**avançadas e desligadas por padrão**. Elas deixam o PC sem proteções
importantes: use só para teste em **máquina virtual**, nunca como sistema do
dia a dia conectado à internet.

## Antes de gerar qualquer ISO

1. **Backup obrigatório**: gerar/instalar sistema apaga disco. Salve seus
   arquivos em outro lugar e confira o backup.
2. Baixe a **ISO oficial** do Windows 11 no site da Microsoft (a Central tem
   um botão que ajuda, usando as ferramentas da própria Microsoft).
3. Rode primeiro em **simulação** (`-Simular`) e teste a ISO gerada numa
   **máquina virtual** (Hyper-V ou VirtualBox) antes de pensar em PC real.
4. A ISO gerada é para **uso pessoal/estudo**: não redistribua.
5. Requisitos práticos: Windows x64, PowerShell como administrador e cerca
   de 40 GB livres para a pasta de trabalho.

Guia completo, com todas as opções e avisos: [`GUIA.md`](GUIA.md).

## Como o código está organizado

| Pasta | O que é |
|---|---|
| `App/` | A Central do Bug (janela) e o lançador |
| `Builder/` | O gerador da ISO, primeiro boot, boas-vindas, tema e recursos de arte |
| `Toolbox/` | Ajustes reversíveis depois de instalado |
| `Ferramentas/` | Baixar ISO oficial/runtimes, gerar imagens/tema, montar instalador opcional |
| `Instalador/` | Telas do instalador próprio opcional (modo avançado) |
| `imagens/` | Artes originais do Bug (papéis de parede e perfil) |

## Licença

O código do RobinBugOS Builder é **MIT** — veja [`LICENSE`](LICENSE). O nome
RobinBugOS/Robin Bug, o personagem e as artes não estão incluídos nessa
licença. Windows é marca da Microsoft; este é um projeto independente, sem
afiliação com a Microsoft. Componentes de terceiros opcionais mantêm as
próprias licenças: [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md).

## Problemas e sugestões

Achou um erro ou tem uma ideia? Abra uma conversa na aba **Issues**,
contando a variante/nível usados e se testou em máquina virtual. Sem vergonha
de perguntar: ninguém nasce sabendo. 💙

🌎 Vamos fazer do mundo um BUG melhor!
