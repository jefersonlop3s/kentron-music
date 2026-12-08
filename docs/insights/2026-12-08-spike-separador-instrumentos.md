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
