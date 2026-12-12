# Corpus de violões — revisão da pasta e subpastas (2026-12-12)

**Fonte:** `~/Music/kentron-registros/`, revisada em 2026-12-12.
**O que mudou:** além dos 30 WAV do primeiro lote, a pasta ganhou **77 arquivos
`.m4a`** (262 min, 257,7 MB) — em boa parte **violões reais de aço e nylon**,
Yamaha, em demonstrações solo. É o maior conjunto de violão real que o E-002 já
teve. **Não é material bruto**: são registros **próprios do dono**, em AAC 127 kbps,
44,1 kHz.

---

## 1. O que existe

| pasta | arquivos | o que é |
|---|---|---|
| raiz | **30 WAV** | o material bruto do E-002: 8 notas limpas, 1 progressão limpa, 15 efeitos, 2 avulsos + **4 novos** (2 violão de aço em DI, 2 cadeias phaser) |
| `amostras_violões/` | **4 m4a** | 3 violões nylon (C45, CG122MC, CGX122MC em DI) + 1 guitarra lead (Valère Coignet) |
| `amostras_violões/ヤマハアコースティックギター関連動画まとめ/` | **66 m4a** | **52 demonstrações solo** de violão (nylon e aço) + **13 falas/aulas/voice** + **1 mix** (02, amp com piano) |
| `amostras_pianos_teclados/` | **5 m4a** | escalas cromáticas em piano/teclado — a **classe negativa** que faltava |
| `diferenças/` | **2 m4a** | 1 guitarra (Pablo Cardona) + 1 duplicata do Valère |

**Formato dos m4a:** AAC, 44,1 kHz, estéreo, ~127 kbps; total **262 min**. Não
passam no `ingerir_lote.py` (que exige WAV PCM); para analisar, é preciso converter
— e a conversão é uma **cópia derivada com perda**, não material bruto.

## 2. Catálogo do que serve e do que não serve

### 2.1 Violão solo — nylon (o que o dono disse que não tinha)

| grupo | arquivos | conteúdo |
|---|---|---|
| CGX122MS (tampo spruce) | 01, 02 | 01 **cru, solo** (voz 0,3%); 02 **no amp, mix** (piano 38% + guitarra 50%) — a triagem pegou o backing |
| CGX122MC (tampo cedro) | 04 (+ raiz `Yamaha Japan` cru) | cru e no amp |
| CG-TA / transacoustic nylon | 07, 52, 67 | demo solo |
| Nylon elétrico NCX/NTX/CGX | 49, 50, 51, 54 | demo solo |
| Silent guitar SLG200NW | 53 | demo solo |
| Nylon clássico (C45, CG122MC) | raiz | 2 demos solo (114 s e 26 s) |

### 2.2 Violão solo — aço

| grupo | arquivos | conteúdo |
|---|---|---|
| L series LL/LJ/LS 56/36/26 | 09–26 | **18** comparações: **stroke** e **arpejo** de cada modelo |
| FG/FS Red Label (FG5…FSX3) | 28–43 | **16** comparações: stroke e arpejo |
| TransAcoustic CSF-TA / LL-TA | 55, 56, 58, 59 | demos |
| L series LL86/LL36 | 62, 63, 64 | comparações |
| CSF small size | 61 | demo |
| A series / CG-TA | 60, 67 | demo |

### 2.3 O que **não** é fonte solo (13 na pasta japonesa + 2 na raiz)

- **Falas/entrevistas:** 05, 08, 27, 44, 47, 60 (parte) — voz, sem guitarra solo;
- **Aulas/seminários:** 45, 46, 57 — voz + guitarra;
- **Voz + guitarra:** 06 e 48 (dois vídeos de canção com violão; sem publicar nomes);
- **Troca de cordas:** 65, 66 — fala + guitarra;
- **Valère Coignet** — guitarra lead (Vivaldi), não violão; duplicado em `diferenças/`.

### 2.4 Piano/teclado — a classe negativa

5 vídeos curtos (10–34 s) de **escala cromática** em piano/teclado: Beth Tomlin,
Digo Brites, Eneas Rezende, Is The Sheet Music e BPM Calc. A triagem mostrou que
**nem todos são solo**:

- **3 solo** (voz 0,1%): BPM Calc, Beth Tomlin, Is The Sheet Music — são a
  **classe negativa real** que o E-002 não tinha;
- **2 mix**: Digo Brites (voz 12,6%, canção com seção rítmica) e Eneas Rezende
  (piano 66% + guitarra 32%, dois instrumentos sem voz). Servem para **validar a
  triagem**, não como fonte.

## 3. O que a regra de identidade faz neste corpus (amostra de 18)

Converti 18 arquivos para WAV (44,1 kHz/16 bits, derivado) e rodei
`identidade_dump`. O resultado é o retrato que faltava:

| arquivo | tipo | família | flatness | modulação | retenção |
|---|---|---|---|---|---|
| 01 CGX122MS cru, solo | nylon | **Teclado** | 0,0002 | 11 | 0,53 |
| 02 CGX122MS amp, **mix** | nylon | **Teclado** | 0,0002 | 10 | 0,54 |
| 09 LL56 stroke | aço | **Corda** | 0,0772 | 13 | 0,42 |
| 10 LL56 arpejo | aço | **Indefinido** | 0,0023 | 7 | 0,68 |
| 28 FG5 stroke | aço | **Corda** | 0,0182 | 9 | 0,48 |
| 29 FG5 arpejo | aço | **Indefinido** | 0,0023 | 22 | 0,62 |
| 49 NCX/NTX nylon elétrico | nylon | **Corda** | 0,0025 | 71 | 0,47 |
| 52 CG-TA nylon | nylon | **Corda** | 0,0005 | 52 | 0,48 |
| 55 CSF-TA | transacoustic | **Corda** | 0,0037 | 23 | 0,66 |
| 58 CSF-TA intro | transacoustic | **Corda** | 0,0020 | 96 | 0,37 |
| 62 LL86 stroke | aço | **Corda** | 0,0044 | 8 | 0,52 |
| 67 CG-TA | nylon | **Indefinido** | 0,0022 | 27 | 0,67 |
| Beth Tomlin, escala | piano | **Teclado** | 0,0000 | 4 | 0,36 |
| Digo Brites, escala | piano | **Teclado** | 0,0000 | 15 | 0,31 |
| Eneas Rezende, escala | piano | **Teclado** | 0,0006 | 3 | 0,64 |
| BPM Calc | piano | **Indefinido** | 0,0003 | 52 | 0,97 |
| Is The Sheet Music | piano | **Indefinido** | 0,0028 | 8 | 0,69 |
| Pablo Cardona | guitarra | **Indefinido** | 0,0025 | 16 | 0,48 |

**Contagem:** 7 `Corda`, 5 `Teclado`, 6 `Indefinido` em 18.
- `Corda` **7 de 7 são instrumentos de corda** — a classe é **específica**: nenhum
  piano virou `Corda`.
- Mas a **recall é baixa**: dos 12 violões, **7** são `Corda`; o **nylon solo 01**
  vira `Teclado` (e o 02, que é mix, também) e **3** são `Indefinido`.
- **As 5 faixas de piano não viraram `Corda`** (3 `Teclado`, 2 `Indefinido`) —
  mesmo as 2 que a triagem marcou como mix. A classe negativa funciona para provar
  que `Corda` não é um chute; para a régua limpa, usar as **3 solo**.
- **O nylon é o furo previsto:** o CGX122MS **cru e solo** (01, voz 0,3%) dá
  `Teclado`; o 02 (amp) também, mas é **mix**. O nylon só vira `Corda` quando há
  **modulação/efeito** (elétrico 71 cents; transacoustic 52–96 cents) — ou seja,
  o rótulo está medindo o efeito, não a corda.
- **O toque muda o rótulo (agora em fonte solo):** o LL56 stroke (09) é `Corda`
  e o arpejo (10) é `Indefinido` — os dois passaram na triagem com **0,0% e 0,1%
  de voz**. A invariância ao toque, que o aceite (b)/(c) pede, **não se sustenta**.

## 3.1 Validação completa: 55 violões + 3 piano

Depois da amostra, converti **todo** o conjunto solo para WAV (44,1 kHz/24 bits) e
rodei a identidade em **58 arquivos**: 41 de aço, 14 de nylon e 3 de piano solo.

| grupo | n | `Corda` | `Teclado` | `Indefinido` | flatness p50 |
|---|---|---|---|---|---|
**Regra anterior (2026-12-08):**

| grupo | n | `Corda` | `Teclado` | `Indefinido` | flatness p50 |
|---|---|---|---|---|---|
| **aço — stroke** | 19 | **19** | 0 | 0 | **0,0191** |
| **aço — arpejo** | 18 | 6 | **7** | 5 | 0,0023 |
| **nylon** (cru, amp, efeito) | 14 | 8 | **5** | 1 | 0,0018 |
| **piano solo** | 3 | **0** | 1 | 2 | 0,0003 |
| **total** | **58** | **37** | **13** | **8** | — |

**Mas 12 dos 13 `Teclado` eram cordas** (7 arpejos de aço + 5 nylon); o único
teclado era 1 dos 3 pianos. O `Teclado` era o balde do ataque baixo, não um
diagnóstico de teclado.

**Regra abstinente (2026-12-12, aplicada ao motor):**

| grupo | n | `Corda` | `Teclado` | `Indefinido` |
|---|---|---|---|---|
| aço | 41 | 29 | **0** | **12** |
| nylon | 14 | 8 | **0** | **6** |
| piano | 3 | **0** | 1 | 2 |
| **total** | **58** | **37** | **1** | **19** |

- **0 cordas → `Teclado`; 0 piano → `Corda`.** O falso positivo de `Teclado` em
  corda **desapareceu**.
- O custo está declarado: o **recall de teclado cai para 1/3** (2 pianos abstêm)
  e **19 dos 58** ficam `Indefinido` — o que a ADR-0019 aceita como resultado
  legítimo (“sem evidência, o motor não afirma”).
- **`Corda` continua 37/37 cordas; nenhum piano (0/3).** A especificidade se
  mantém.
- **A faixa que o novo `Teclado` exige** é ataque ≤ 0,0005, modulação ≤ 8 cents
  e retenção ≤ 0,60; o piano de sampler passa, o nylon cru (0,0002/11) e o
  arpejo de aço (0,0023/7) **não**.
- **Limite conhecido:** o piano real no microfone antigo (0,0074 de flatness)
  cai em `Corda` pelo ramo do ataque ruidoso; ele não está neste corpus de 58 e
  é o próximo alvo da feature (inarmonicidade/decaimento), não um ajuste de
  limiar.

O conjunto derivado está em `~/Music/kentron-amostras/validacao-violaos/`
(58 WAV, 44,1 kHz/24 bits, 1,1 GB, `manifest.tsv` com grupo e título). Ele é
**validação e candidato a treino**: a fonte é AAC 127 kbps (limitação técnica, não
de licença).

## 4. O que isso significa para o E-002

1. **O corpus é a validação externa que faltava:** violões reais, nylon e aço,
   modelos diferentes, cru × amp, stroke × arpejo, transacoustic, silent, nylon
   elétrico — e uma classe negativa de piano/teclado. A validação completa (58)
   está no §3.1.
2. **A regra abstinente (2026-12-12) é específica e abstém:** quando diz
   `Corda`, acerta (37/37); quando o violão é nylon cru ou toca arpejo, ela
   **não inventa `Teclado`** — devolve `Indefinido` (0 cordas → `Teclado`). O
   produto ganhou a abstenção que a ADR-0019 já pedia.
3. **`Teclado` deixou de ser o balde:** na regra anterior ele continha piano,
   **nylon**, **guitarra limpa** e **7 arpejos de aço**; na regra abstinente, só
   1 piano com evidência forte. O que resta é a **cobertura**: 19 `Indefinido`
   (nylon/arpejo/piano no microfone) que uma feature nova pode recuperar.
4. **O toque e a produção dominam:** **19/19 strokes são `Corda`**; os arpejos
   se dividem. Cru × amp, phaser × distorção — o rótulo segue a articulação/efeito,
   não o instrumento.
5. **A classe negativa de piano é útil:** 0/5 viraram `Corda`; ela mede o falso
   positivo de `Teclado` e a fronteira da abstenção.

## 5. Procedência e uso

**O material é próprio do dono** — ele confirmou em 2026-12-12: *“o material
público é meu próprio material”*. A fonte é AAC 127 kbps; a titularidade é a
declaração do dono.

**Política de uso (decisão do dono, 2026-12-12):** **não se publicam dados nem
nomes de obras**; o corpus serve **apenas para treino**, com amostras do dono. O
rótulo de treino é **instrumento x**; se a amostra for **cover/interpretação da
obra y**, ela entra como cover/interpretação **somente se houver referência**, e
o nome da obra **não é publicado**. O `manifest.tsv` é local e não é
redistribuído. Se o modelo for publicado, ele declara **apenas as classes de
instrumento**, nunca obras ou amostras.

A ressalva que fica é **técnica**: AAC é **lossy** e são masters de vídeo, então
um modelo treinado neles aprende a **compressão/fonte**; para **validação** o
corpus é excelente, e para **treino** o lote próprio (runbook) continua sendo o
material limpo — por áudio, não por licença.

## 6. O que fazer com ele (próximo passo)

1. **Converter o conjunto solo para WAV** (48 kHz/24 bits, derivado) e rodar a
   identidade e a triagem por grupo: nylon × aço, cru × amp, stroke × arpejo,
   transacoustic × silent. São **52 demonstrações solo** (o 02 é mix) + **3
   piano solo**; ~3 h de áudio.
2. **Usar os 3 piano solo como classe negativa** na validação da nova regra:
   medir quantos violões caem em `Teclado` e quantos pianos caem em `Corda` (hoje:
   0/5 no conjunto, 0/3 solo). Os 2 mix (Digo com voz; Eneas piano+guitarra)
   validam a triagem.
3. **Usar as 13 falas/aulas** para validar o gate vocal/triagem (elas têm voz;
   as demonstrações solo não).
4. **Treino interno (material próprio do dono):** usar o conjunto derivado com
   rótulo de **instrumento**; se houver cover/interpretação, registrar a
   referência **só no manifesto local**. Não publicar dados, amostras ou nomes de
   obras; o modelo, se publicado, só declara as classes de instrumento. O lote
   próprio (runbook) continua preferível pelo áudio limpo, não por licença.
5. **Levar o corpus para a ADR-0019** como o conjunto de validação externa que
   decide entre abstenção, feature nova (inarmonicidade/decaimento) ou modelo.

## 7. Resumo em uma linha

**O corpus é ótimo para validar e péssimo para treinar:** ele mostra que a regra
atual acerta quando diz `Corda` (7/7), mas **erra o nylon** (2/2 `Teclado`) e
**muda com o toque** (stroke `Corda` × arpejo `Indefinido`), e que o piano não
vira `Corda` (0/5) — o que dá à ADR-0019 a régua externa que faltava.
