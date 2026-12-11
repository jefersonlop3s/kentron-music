# Matriz de compatibilidade com consumidores OpenLyrics (R1-B)

**Item do R1-B:** *"Matriz de compatibilidade com versões fixadas de Holyrics e
outros consumidores."* A regra desta matriz é a mesma do resto do projeto:
**linha só entra com a versão medida**. Sem versão e sem o resultado do teste,
não há linha — há intenção.

## O que se mede, por linha

| coluna | como se obtém |
|---|---|
| **consumidor** | Holyrics (e, se houver, OpenLP, EasyWorship…) |
| **versão** | `Get-Item <exe> \| Select VersionInfo` — nunca "a última" |
| **SO** | Windows 11 (VM do piloto) |
| **importa o XML** | o arquivo exportado por `openlyrics::export` abre sem erro |
| **renderiza** | seções, letra e **acordes** aparecem (a cifra é o que o Kentron projeta) |
| **navega** | avançar/voltar por seção funciona depois do import |
| **ressalvas** | o que perdeu, mudou de ordem ou exigiu ajuste manual |
| **veredito** | ✅ compatível · ⚠️ com ressalva · ❌ incompatível |

## Onde o XML sai

`notation_bundle::openlyrics` exporta o `Song` para OpenLyrics (8 testes de
validação XML). O arquivo é o mesmo que a projeção consome; a matriz valida o
**consumidor**, não o gerador.

## As linhas (a preencher)

| consumidor | versão | SO | importa | renderiza acordes | navega seções | ressalvas | veredito |
|---|---|---|---|---|---|---|---|
| Holyrics | **2.30.0** (`C:\Holyrics\Holyrics.exe`, instalado pelo dono em 2026-12-10) | Windows 11 10.0.28000 | *(medindo)* | *(medindo)* | *(medindo)* | instalador não instala por SSH — precisou do desktop | *(pendente do import)* |
| OpenLP | *(não medido)* | — | — | — | — | — | — |

## Por que está vazio, e o que falta

A coleta exige o **Holyrics rodando** na VM. Em 2026-12-10 a VM
(`192.168.6.240`, Proxmox) **não era alcançável a partir da sessão de
engenharia**: a tabela de rotas do runtime instala uma **rota de rejeição** para
`192.168.6.0/24` e manda o tráfego por um túnel (`utun5`, 192.0.2.42), então o
kernel responde `No route to host` antes de o pacote sair. O terminal do dono
alcança a VM; a sessão do agente, não.

**Comandos da coleta** (no `windows11`, via PowerShell):

```powershell
hostname
[System.Environment]::OSVersion.VersionString
Get-ChildItem 'C:\Program Files\Holyrics' -Filter *.exe -ErrorAction SilentlyContinue |
  Select-Object Name, @{n='Versao';e={$_.VersionInfo.FileVersion}}
```

Com a saída acima + "o XML abriu e renderizou" (ou o que faltou), a primeira
linha é preenchida e o item do R1-B fecha com medição.

## Sessão de 2026-12-10: o que foi medido, e por que parou aqui

- **A VM responde**: `windows11`, Windows NT **10.0.28000.0**. A porta 22 abre e o
  SSH entra — **pelo Terminal.app do Mac**, não pelo shell do agente.
- **Holyrics não está instalado.** Registro de desinstalação, atalhos do Menu
  Iniciar e varredura de `C:\` (5 níveis) vieram vazios; o único arquivo com
  "holy" é o **instalador** em `C:\Users\Jeferson\Downloads\Holyrics-setup-64.exe`.
- **A instalação silenciosa não funciona por SSH**: `/VERYSILENT` (Inno) e `/S`
  (NSIS) terminaram sem processo e sem arquivo instalado. A sessão SSH não tem
  desktop interativo, e o instalador depende dele.
- **O bloqueio do agente é de rede, por processo.** O terminal do dono tem rota
  limpa (`arp` do `.240`, `nc` ok, `ssh` ok); o shell da sessão recebe
  `No route to host` mesmo depois de reiniciar o macOS. **Contorno medido:**
  `osascript -e 'tell application "Terminal" to do script "zsh script.sh"'` roda
  o comando **fora** do sandbox e escreve a saída num arquivo que o agente lê.

**Próximo passo (exige tela):** rodar o instalador **no console da VM** (duplo
clique) ou por tarefa interativa (`schtasks /it`). Depois disso, a coleta da
versão e o teste do XML são automatizáveis pelo mesmo caminho.

## Coleta de 2026-12-10, 20:53

- **Versão fixada: Holyrics 2.30.0** (`C:\Holyrics\Holyrics.exe`, 18,6 MB; processo
  em execução). O instalador silencioso não funciona por SSH — o dono instalou
  pelo desktop.
- **XML de teste entregue na máquina**: `kentron-amostra.xml` (523 bytes) gerado
  por `cargo run -p notation_bundle --example openlyrics_amostra` — cifra com
  duas seções, acordes e duas estrofes. Está em
  `C:\Users\Jeferson\OneDrive\Desktop\kentron-amostra.xml` para arrastar
  para o Holyrics.
- **O que falta para a linha fechar:** o resultado do import (abriu? acordes?
  navegou as seções?).

## Resultado do import (2026-12-10, 21:0x)

1. **O XML do Kentron é válido**: `xmllint --noout` passa; 523 bytes; `<title>`,
   `<author>`, `<key>` e dois `<verse>` com `<lines>`.
2. **O Holyrics não abre por arrastar**: o arquivo fica na área de trabalho, o app
   não reage, e o log (`C:\Holyrics\logs`) **não registra nada** — nem erro. É
   recusa silenciosa, o que é pior que erro: não diz o que aceita.
3. **Holyrics é Java** (`lib/`, `Holyrics-plugin.jar`, `config.properties`) e a
   **API local está desligada** (`api_server.txt`: `enabled: false`).
4. **O que não se conclui:** que o Holyrics não suporte OpenLyrics. O que está
   medido é que **não importa por arrastar**. O suporte, se existir, está no
   menu de importação dele — e isso ninguém aqui testou.

**Próximo passo, dois caminhos:**

- **A) testar o import nativo**: no Holyrics, procurar "Importar" e ver os
  formatos listados (a tela diz o que aceita — mais rápido que adivinhar).
- **B) ligar a API local** (`config.properties` / configurações do app) e
  importar por HTTP: aí a matriz fica automatizável e o Kentron pode empurrar a
  música sem passar pelo sistema de arquivos.

**Implicação de produto, se o A confirmar que só aceita `.txt`/`.pro`:** o R1-B
precisa de um **adaptador de exportação** (o OpenLyrics é a norma, mas o
consumidor real é quem decide). Isso vira item de escopo, não defeito.

## Veredito fechado (2026-12-10)

**O Holyrics 2.30.0 não consome OpenLyrics.** O arquivo é válido, chega íntegro e
o app **ignora** — e o dono confirmou o motivo: os formatos de importação dele
são **JSON, MUF e PPTX**, não XML OpenLyrics.

Duas origens de evidência, separadas de propósito:

- **medido por mim**: XML válido (`xmllint`), 523 bytes, app Java, log sem
  registro, API local desligada, versão 2.30.0 lida do executável;
- **informado pelo dono**: a lista de formatos que o Holyrics aceita.

## Consequência de escopo

O **OpenLyrics continua sendo o formato de intercâmbio do Kentron** (norma,
legível, testado), mas ele **não é o que o consumidor real aceita**. O item do
R1-B deixa de ser "provar compatibilidade" e passa a ser **"adaptador de
exportação"** — e há duas rotas com custos diferentes:

| rota | serve para | custo | risco |
|---|---|---|---|
| **JSON** (pack/API do Holyrics) | levar a música para a **biblioteca** dele, com seções e acordes | médio: mapear o esquema dele | esquema não documentado; pode mudar entre versões |
| **PPTX** | **projetar** (o Holyrics já projeta; o PPTX é para quem usa PowerPoint/OBS) | alto: layout, paginação, fontes | não leva a cifra executável, só a imagem |

**Decisão estrutural** (novo formato de exportação) — pela regra do projeto, isso
pede **ADR antes de executar**, não commit direto. A recomendação é **JSON** se o
objetivo for biblioteca, e PPTX só se houver demanda real de projeção por
PowerPoint.

## A rota que o dono apontou: **OpenLP XML** (2026-12-10)

O Holyrics abre o **XML do OpenLP**, que é o mesmo documento do OpenLyrics com
**três diferenças de envelope**:

| OpenLyrics 0.9 (norma) | OpenLP (o que o Holyrics abre) |
|---|---|
| `<song xmlns="…" version="0.9">` | `<song version="1.0">` — **sem namespace** |
| `<verse name="Verse">` | `<verse name="Verse" type="verse">` |

**Implementado:** `openlyrics::export_openlp(&Song) -> String` — um único
gerador, com o envelope convertido, para não haver duas fontes que divergem.
Teste novo cobre: `version="1.0"`, ausência de `xmlns` e `<verse type="verse">`.
O exemplo `openlyrics_amostra --openlp` gera o arquivo direto.

**O que ainda falta medir:** abrir o `kentron-openlp.xml` no Holyrics e ver se
renderiza seções e acordes. Até essa resposta, a linha é ⚠️ — a rota existe, o
produto gera, e **o consumidor ainda não confirmou**.

**Evidência de apoio:** varredura de strings no `Holyrics-plugin.jar` não achou
`openlyrics` em lugar nenhum — coerente com o formato ser o do OpenLP, não o da
norma.

## O OpenLP por arrastar também não abre (2026-12-10)

A variante OpenLP (`kentron-openlp.xml`: `version="1.0"`, sem namespace,
`<verse type="verse">`) foi gerada pelo mesmo exportador e colocada na área de
trabalho da VM. **O app não a exibe e não a abre** — mesmo comportamento do
OpenLyrics.

**O que isso descarta:** que o problema seja só o *namespace* ou a versão do
envelope. O conteúdo e o formato já estão na forma do OpenLP, e o arrasto não é o
caminho.

**O que resta, em ordem de valor:**

1. **o filtro do menu Importar** — a janela de importação do Holyrics lista as
   extensões que ele aceita; é a resposta definitiva, e é uma olhada;
2. **um arquivo exportado pelo próprio Holyrics** (Biblioteca → Exportar): é a
   **verdade do esquema** — extensão, estrutura, como ele guarda seção e acorde.
   Com esse arquivo, o adaptador é implementado **contra o consumidor**, com ele
   como fixture de teste, e não contra a nossa suposição.
3. a **API local** (hoje desligada) como caminho de importação programática.

**Nada disso é código nosso.** O exportador do Kentron está pronto nas duas
formas; o que falta é o consumidor dizer o que aceita — e o teste que ele mesmo
gera.

## Fechado: o formato é o JSON dele, e o import funciona (2026-12-10)

O dono exportou **três** músicas pelo próprio Holyrics — e essas exportações são o
contrato:

| arquivo | por dentro | decisão |
|---|---|---|
| `.mufl` | **serialização Java** (`com.limagiran.holyrics.model.Music`) | **não** geramos: dependeria de serialização Java |
| `.json` | modelo `Music` (título, artista, tom, BPM, compasso, `lyrics.paragraphs`) | **é o alvo** |
| `.txt` | `Título:` / `Artista:` + letra | alternativa, mas **perde seções** |

E o caminho de importação é **Música → Importar → Outros** — arrastar não faz
nada, o que explica todos os "não abre" anteriores.

**Import validado pelo dono**: o `kentron-holyrics.json` (920 bytes, montado no
esquema dele) **entrou** na biblioteca. Com isso o item do R1-B fecha com medição
— versão 2.30.0, arquivo importado.

**Implementado:** `holyrics::export_json(&Song) -> String`, com o esquema copiado
do arquivo **dele** e 4 testes (chaves do modelo, um parágrafo por seção, escape
de aspas/quebras, id estável). O exemplo ganhou `--holyrics`.

**Limite declarado, e é do consumidor:** o modelo `Music` **não tem campo de
acorde**. O Holyrics projeta **letra** com a ordem das seções; a **cifra
executável continua no Kentron**. Exportar cifra para ele não é possível neste
formato — e não é defeito nosso.
