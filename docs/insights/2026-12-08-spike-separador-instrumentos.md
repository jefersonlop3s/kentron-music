# Spike do separador de instrumentos — SDR no MUSDB18 (2026-12-08)

**Status:** braço 1 medido (o que existe). As famílias (teclado/sopro/cordas) seguem
como pesquisa.

## O que foi medido

**SCNet 4** (int8, 12,9 MB, MIT) no **MUSDB18 7 s sample** (50 faixas, 4 stems com
referência isolada: drums/bass/other/vocals). SDR via `mir_eval`, mono, 3 faixas:

| faixa | drums | bass | other | vocals |
|---|---|---|---|---|
| AM Contra | 7,17 | **3,59** | −1,24 | 9,26 |
| Al James | 5,74 | **8,51** | 3,00 | 8,66 |
| Angels | 6,74 | **6,83** | 4,98 | 8,94 |

**Leitura:** o **vocal** é o forte (8,7–9,3); o **baixo** é **variável**
(3,6–8,5); o **other** (onde caem teclado/sopro/cordas) é o fraco (−1,2–5,0). O
`other` é exatamente a família que o dono quer separar — e é o pior stem.

## O que ainda falta (e é o ponto)

- **Demucs 6** (o app) no mesmo teste: comparar drums/bass/other/vocals; o
  guitar/piano do Demucs não têm referência no MUSDB18 (caem no `other`).
- **SI-SDR** além do SDR (o `mir_eval` dá SDR; o SI-SDR é o número do paper).
- **Famílias** (órgão/pads/lead, sopro, cordas): **não há stem aberto**; o
  `other` do SCNet/Demucs é um saco. O caminho é um **multi-target** (o
  `MultiSourceBSRoformer`/`n_src` do MIMO, ou o Mel-Band multi-target) treinado
  nas famílias, com pesos de licença limpa — **spike de pesquisa**, não entrega.
- **Licença**: o MUSDB18 é **research**; o uso aqui é medição local, não
  distribuição. O mesmo rigor da ADR-0031 para os pesos.

## O que já se sabe (2026-12-02)

- Os stems **não isolam instrumento**: piano −48,7 LUFS, voz no baixo,
  guitarra↔piano no Demucs 6. Medir a precondição no stem antes de concluir.
- O baixo é **classe + afinação**; a oitava é livre.

## Próximo

1. Rodar o **Demucs 6** no mesmo MUSDB 7 s e comparar o SDR por stem.
2. Se o `other` for o gargalo, o spike das **famílias** (multi-target) é o único
   caminho — sem promessa de modelo aberto.

## Demucs 6 no mesmo teste — **inválido** (2026-12-08)

O `htdemucs_6s` (o do app) no MUSDB 7 s devolveu stems **quebrados**:

| faixa | vocals RMS | guitar RMS | piano RMS |
|---|---|---|---|
| AM Contra | **0,0002** | 0,0124 | 0,0002 |
| Al James | 0,0547 | 0,0035 | 0,0002 |
| Angels | **0,0043** | **0,0924** | 0,0002 |

O SDR foi **−17 a −38** — não é “pior que o SCNet”, é **stem no lugar errado**
(voz na guitarra, piano mudo). É a mesma família do achado de 2026-12-02 (os
stems não isolam: piano −48,7 LUFS, voz no baixo, guitarra↔piano). **A
comparação Demucs 6 × SCNet 4 no MUSDB 7 s não vale** com esse modelo; o número
do SCNet 4 (drums 5,7–7,2 · bass 3,6–8,5 · other −1,2–5,0 · vocals 8,7–9,3)
permanece o único válido.

**Consequência:** para o spike dos instrumentos, o **SCNet 4** é a referência
medida; o Demucs 6 precisa de uma execução correta (o modelo de 6 stems no app
pode estar com o peso/precisão errado, ou o `stems_onnx` no clipe de 6,8 s
troca os stems). **Não** usar o Demucs 6 como régua até resolver.

## Paridade e estéreo — o que separou bug de limite (2026-12-08)

**Referência** (`StemSplitio` `infer.py`, estéreo real, overlap 25%) × **app**
(`stems_onnx`, mono duplicado), no mesmo clipe de 30 s (`bench15/15`):

| stem | ref RMS | app RMS | correlação |
|---|---|---|---|
| drums | 0,1470 | 0,1468 | **−0,002** |
| bass | 0,1189 | 0,0667 | **−0,017** |
| other | 0,0171 | 0,0533 | **0,005** |
| vocals | 0,1034 | 0,0536 | **0,003** |
| guitar | 0,1003 | 0,0698 | **−0,011** |
| piano | 0,0476 | **0,0004** | 0,004 |

**Correlação ~0 em tudo**: o app **não** é a referência. Não é só o mono.

**Estéreo × mono na mesma referência** (isola o efeito do mono):

| stem | estéreo RMS | mono RMS | corr |
|---|---|---|---|
| drums | 0,1373 | 0,1310 | 0,966 |
| bass | 0,1188 | 0,1308 | 0,965 |
| other | 0,0162 | 0,0179 | **0,172** |
| vocals | 0,0920 | 0,0849 | 0,931 |
| guitar | 0,0938 | 0,0985 | 0,880 |
| **piano** | **0,0365** | **0,0005** | **0,277** |

**Leitura:**
- O **mono explica o piano** (0,0005 × 0,0365) e parte do `other`; drums/bass/
  vocals/guitar ficam próximos (0,88–0,97). O estéreo real é ganho **barato** e
  necessário.
- O **app tem um defeito próprio** (correlação 0 com a referência): o
  `stems_onnx` (chunking/overlap-add/mono) não reproduz a referência. É o
  primeiro conserto, antes de culpar o modelo.
- O **Demucs 6 inválido** no MUSDB vinha, portanto, de **dois** fatores: o mono
  (piano) e o `stems_onnx` (alinhamento). A **régua** (guitarra/piano) só existe
  depois da paridade.

## Fix do estéreo (2026-12-08) — entregue; a paridade do `stems_onnx` não

**O que entrou:** `wav::ler_estereo` (devolve os canais intercalados quando há
dois), `decode::abrir_estereo`/`decodificar_estereo`, `preparar_audio(audio,
estereo)` usando os canais reais, `stems_onnx::separar_para_diretorio_estereo`,
a ponte e o `mir --stems onnx` passando o estéreo. O `Audio` continua mono; o
resto do motor não muda.

**O que **não** mudou:** a correlação app × referência continua **0** em todos os
stems; o piano segue 0,0007. Nomear a entrada (`"mix"`) também não mudou. **O
`stems_onnx` tem um defeito próprio na saída** (mapeamento/overlap-add), além do
mono. O estéreo removeu a causa do **piano** na referência (0,0005 × 0,0365), mas
o app ainda não reproduz a referência.

**Próximo:** depurar a saída do `stems_onnx` (o `saida["stems"]` — o
`dims`/`n_s`/`n_c`/`off`; o overlap-add) com um clipe de 1 chunk (7,8 s) para
isolar do chunking; só depois a régua do Demucs 6.

## Causa raiz da paridade 0 — o layout da **entrada** (2026-12-08)

O `stems_onnx` montava o segmento **intercalado** (`L,R,L,R,…`) num tensor
declarado `[1, 2, N]`, que é **planar** (`L` inteiro, depois `R` inteiro). O canal
0 recebia `L,R,L,R…` da primeira metade e o canal 1 a metade seguinte — o modelo
rodava em material trocado, e a saída saía com **correlação 0** mesmo com o
modelo e a extração corretos.

**Prova (2026-12-08):** o mesmo buffer de entrada despejado pelo Rust
(`examples/stems_dump`) e alimentado no `numpy` deu saída **corr 1,0000** com a
do app nos seis stems; e o dump da entrada mostrou `maxdiff 0,0` contra o
arquivo (o áudio estava certo, o **layout** não).

**Fix:** `montar_chunk` monta a entrada planar (teste
`a_entrada_do_modelo_e_planar_por_canal`, que falha se voltar a intercalar).
Um clipe de **1 chunk** (7,8 s) também dava 0 antes: não era o overlap-add.

**Paridade depois do fix** (app = `mir --stems onnx`, referência = `infer.py` do
StemSplit, estéreo real, overlap 25%):

| material | corr | SDR |
|---|---|---|
| clipe 7,8 s (1 segmento efetivo) | **1,0000** nos 6 stems | **69–79 dB** (`other` 23,6 dB: RMS 0,0003, ruído de quantização) |
| clipe 30 s (chunking completo) | **1,0000** nos 6 stems | **58–77 dB** |

## A régua do Demucs 6 — agora válida (MUSDB-HQ, 8 faixas × 7 s)

Antes: `vocals 0,0002` (inválido). Depois do fix, SDR/SI-SDR por stem contra o
ground truth do MUSDB (drums/bass/other/vocals):

| stem | SDR médio | SI-SDR médio | SDR min..max |
|---|---|---|---|
| drums | **7,56** | 6,76 | 5,73..9,57 |
| bass | **8,35** | 7,67 | 1,88..14,10 |
| other | **0,27** | −11,68 | 0,00..0,82 |
| vocals | **9,33** | 8,71 | 5,88..11,68 |
| other+guitar+piano | **4,28** | 0,96 | 0,34..6,67 |

**Leitura:**
- O modelo **é válido**: drums/bass/vocals ficam na faixa conhecida de um
  Demucs no MUSDB (7–9 dB), e o vocal é o melhor stem.
- O **`other` baixo (0,27) não é defeito**: o modelo de **6 stems** quebra o
  "other" do MUSDB em **other + guitar + piano**. A **soma** `other+guitar+piano`
  reaparece a **4,28 dB** — o conteúdo está lá, só distribuído. Medido em 3
  faixas: guitarra+piano carregam **89% e 100%** do RMS do "other" em duas delas;
  na primeira (AM Contra) o modelo **perdeu** o material (`soma` 0,34) — falha
  do modelo, não do pipeline.
- **Limite que fica:** para **guitarra e piano sozinhos** o MUSDB **não tem
  ground truth** (eles moram dentro de "other"). A régua do Demucs 6 existe para
  drums/bass/vocals; para guitarra/piano o máximo que se mede é a soma. A
  abstenção do produto (violão × guitarra limpa) segue justificada.

## A consequência na ADR-0031: "Demucs 6s reprovado" foi medido quebrado

A ADR-0031 registra **"Demucs 6s: reprovado (vocal inutilizável para ASR)"**
("O que é isso?" / "A CIDADE NO BRASIL"). Aquela medição saiu do **caminho
quebrado** (entrada intercalada), não do modelo.

**Re-checagem qualitativa (2026-12-08, `whisper-cli` large-v3-turbo, 4 clipes,
uma passada cada):** o vocal do 6-stem agora transcreve **texto utilizável** e
**empata ou corrige** o mix — 05 "I cared" × "came" (erro do mix), 08
"leave my **home**" × "Leave my **own**" e "**owner** of the valley" ×
"corner", 11 "**part** of my life" × "power" (a leitura que o MIMO também fez),
15 igual ao mix em uma palavra ("vindo" × "vivo"). A alucinação "A CIDADE NO
BRASIL" vinha das janelas **sem letra** (03/06/07/09) — ASR sobre silêncio, que
o **gate vocal** já rejeita.

**O que isso muda e o que não muda:** o veredito da ADR sobre o **BS** (licença)
e o **mix + large** (custo) não dependem disto. O que **cai** é a premissa "o
vocal do 6s é inutilizável" — e com ela a leitura de que separar não paga. O
**WER das 9 letras com o vocal do 6s corrigido** ainda **não** foi medido (a
régua antiga, `ft 0,145`, é de outro modelo — `htdemucs_ft`, não o 6s do app).

## O custo do fix é zero; a pergunta é a escuta (2026-12-08)

**O fix não custa nada:** mesmo modelo (136 MB), mesmo download, mesma memória.
Medido no host, build corrigido, clipe de 30 s: **pico de 2,64 GiB**
(2.836.987.904 bytes de RSS máximo) e **24,9 s** de CLI completo (sob carga de
ASR, então é teto de tempo). No aparelho nada muda: a ADR-0028 já mediu
**4,15 GiB de PSS** e **136 s para 168 s** de áudio, com a guarda de **4 GiB
livres**. Ou seja: **o mobile ganha a qualidade que estava quebrada, não o
custo** — quem decide continua sendo a RAM disponível.

**Escuta preparada** (nível equalizado, RMS igual, rótulos sorteados 3/3):
`~/Music/kentron-6s/` — `escutar.html` (pares A/B), `ouvir/` (mix × voz com
nome), `instrumentos/` (os 6 stems de 08 e 11) e `mapa.json` (abra **depois**
de ouvir).

**Auditoria palavra a palavra** (9 letras, `large-v3-turbo`, `-tp 0.4`, mesmo
ASR nos dois braços, conferida contra o PDF):

| # | a voz corrigiu | o mix estava certo | veredito |
|---|---|---|---|
| 02 | — | — | empate (“Quanta” × “Quanto a”) |
| 04 | **removeu “Amor” alucinado no início** | — | **voz** |
| 05 | — | — | empate (ambos erram “cared”: “came” × “can't”) |
| 08 | — | **“Restless night… wind sing”** (a voz virou “I'm a massive knife”) | **mix** |
| 10 | — | — | idênticos |
| 11 | **“part of my life”** (o mix: “power”) | “But still” (a voz: “What is still”) | empate técnico |
| 12 | — | — | idênticos |
| 13 | **“Quando”** (o mix: “Onde”) | — | **voz** |
| 15 | — | **“Mandaste Jesus”** (a voz: “Levaste Jesus”) | **mix** |

**Não há ganho sistemático** — 2 para a voz, 2 para o mix, 5 empates. O que
muda de verdade é que o texto **deixou de ser lixo**: antes o caminho devolvia
stem trocado; agora ele empata com o mix e, em duas faixas, corrige.

**Limite declarado:** o WER de 2026-12-07 **não foi reproduzido** nesta sessão
(o harness daquele dia não ficou salvo) e o instrumento refeito não fecha os
mesmos absolutos — então **não se publica WER novo**. O que fica medido é o
**SDR no MUSDB** (vocals 9,33), esta **auditoria por palavra** e a **escuta**,
que é o critério de "só voz" (skill `teste-cego-de-audio`). Refazer o WER com o
harness documentado é tarefa separada, registrada na PENDING.
