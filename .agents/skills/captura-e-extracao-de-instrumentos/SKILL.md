---
name: captura-e-extracao-de-instrumentos
description: Como capturar e separar os instrumentos do repertório — o baixo (afinação E2–F2, oitava é classe+afinação, confiança e tom frágeis, stems que não isolam), os samplers/IK Multimedia (DI, amp sim, SampleTank), o violão × guitarra limpa (abstenção) e a guitarra processada (“guitarra elétrica com efeito”), e o que o Demucs 6/SCNet 4/MIMO 2 entregam de stem. Carregar ao gravar, ao escolher o separador por instrumento e ao interpretar a nota do baixo/guitarra.
---

# Captura e extração dos instrumentos

Caso de origem: o repertório do dono (blues/violão/guitarra) e as sessões de
medição de 2026-12-02 — o baixo, os stems que não isolam, os samplers e a
distinção violão × guitarra. Regras que custaram medição.

## Baixo

- **Afinação**: o registro do acervo é **E2–F2** (mediana; pico espectral
  80,7–88,8 Hz em 4 conferidas) — **não é erro de oitava geral**.
- **A oitava é livre**: o baixista brinca entre as ~3 oitavas do instrumento; o
  contrato é **classe + afinação**, não a oitava absoluta. 19/33 dos sintéticos
  mudavam de oitava e **0 de classe**.
- **Confiança é o problema**: mediana **0,47**; só 37% do tempo ≥ 0,5.
- **O tom é frágil**: margem mediana **0,12**; 8 de 27 abaixo de 0,10.
- **O teto fixo em E2 do prior não se sustenta** — o prior é relativo ao acorde.
- **Os stems não isolam o instrumento**: piano a **−48,7 LUFS** (silêncio), voz
  no baixo, guitarra↔piano (o Demucs 6). Medir a precondição no stem antes de
  concluir “o módulo errou”.

## Samplers / IK Multimedia

- **DI** (entrada direta) é a referência limpa; o **amp sim** (AmpliTube) muda o
  timbre e a distinção violão × guitarra.
- **SampleTank/órgãos/pads**: são **timbre de teclado**, não “instrumento
  acústico”; a separação de **órgão/pads/lead** não existe nos stems abertos
  (ver abaixo).
- **A captura**: 44,1 kHz; o app analisa o mix; o **stem** separa para o estudo,
  não para a nota (a nota vem do mix/áudio).

## Violão × guitarra

- **Regra de produto**: **violão × guitarra limpa = abstenção**; **guitarra
  processada** (distorção/efeito) = **“guitarra elétrica com efeito”**.
- **Timbre** decide, não o rótulo da faixa; o **amp sim** e a distorção são o
  sinal.
- **O Demucs 6** dá **guitar/piano**; o **SCNet 4** dá drums/bass/other/vocals;
  o **MIMO** é **2-stem** (vocals/accomp). Nenhum separa **órgão/pads/lead,
  sopro, cordas** — essas famílias não são stems abertos.

## DI limpo × piano e o material abaixo de E2 (2026-12-13)

- **O DI limpo é o caso extremo**: sem amp/cab, o pickup cru nas notas graves
  tem ataque **mais limpo que o piano** (`ataque_flatness` 1e−6 × 1e−5) — a
  feature de ataque **não separa**. O que separa é o **AM** (0,25 × 2,06) e o
  **centroide** (361 × 790 Hz). A regra medida: `ataque < 1e−5` **e**
  `centroide < 500` **e** `AM < 1,0`, fração ≥ 30% → guitarra; o piano (máx.
  11,7%) e o violão (máx. 14,3%) ficam intactos. Ver
  [guitarra B1–E2](../../../docs/insights/2026-12-13-guitarra-b1-e2-e-retreino.md).
- **O material afinado abaixo de E2** (B1, C2, Db2, D2, Eb2, E2) é violão/
  guitarra de verdade: o violão aço deu **5/5 violão** e a guitarra **4/5** no
  modelo antigo (o DI era o erro); o retreino com as 10 notas reais fechou o
  corpus (97,83%) e o material novo (9/10 OOF). O **B1** é reconhecido como
  violão — a regra do 7 cordas manual é de taxonomia, não do material.
- **O pitch por nota**: a autocorrelação erra a oitava (53/87 no SampleTank);
  o **YIN** resolve (45/45 em E2–C6, 0 oitava). A faixa do piano é **A0–C8**
  (27,5–4200 Hz); o YIN acerta A0–B6 (75/75). Em **polifonia** (acorde/arpejo)
  o pitch é ambíguo e o gate por altura **não** serve — use o gate espectral.

## O que os separadores entregam (para escolher por instrumento)

| modelo | stems | licença | custo | onde |
|---|---|---|---|---|
| **htdemucs_6s** (já no app) | drums, bass, other, vocals, guitar, piano | MIT | 136 MB; ~0,8×; ~4,1 GiB | separação local |
| **SCNet** (4 stems) | drums, bass, other, vocals | MIT | 12,9 MB; 4,2 s/30 s | candidato leve/gate |
| **MIMO small2** | vocals, accomp | MIT | 68 MB; 22,7 s; 3,7 GiB | desktop “só voz” |
| **Mel-Band** | vocals/accomp | MIT | 712 MB; ~105 s | melhor ouvido |

**Para o baixo/bateria/acordes**: o **Demucs 6** (já instalado) é o caminho; o
SCNet 4 é o leve; o MIMO não serve (2 stems). **Famílias** (órgão/pads/brass/
strings): **não há modelo aberto** provado — spike multi-target (o BS-RoFormer
multi-source/`n_src` do MIMO, o Mel-Band multi-target) ou modelo próprio.

## Regras

1. **Medir a precondição no stem** (LUFS/energia) antes de culpar o módulo.
2. **O baixo é classe + afinação**; não “corrigir” a oitava.
3. **A confiança e o tom do baixo são declarados**; abaixo do limiar, abstenção.
4. **Violão limpo × guitarra limpa = abstenção**; a processada é “com efeito”.
5. **Stems por instrumento**: Demucs 6 para o que ele entrega; o resto é spike,
   não promessa.

## Ataque/resíduo e a cadeia (2026-12-13)

- **O ataque/resíduo separa piano × violão (AUC 0,93–0,98) e nylon × aço (0,71–0,75)**; a **inarmonicidade B** separa piano (3×10⁻⁴–1×10⁻³) de corda (3×10⁻⁵–7×10⁻⁵) — mas **não** nylon × aço (0,46), e **perde** no topo do sampler (C6/C7, nparc baixo).
- **B** = `f_n = nF√(1 + B n²)`; **AM** = desvio do envelope (batimento). **B é invariante à cadeia** (EQ/amp/cab não movem a frequência); **AM e ataque variam** (amp/cab/pedal/chorus).
- **Dedos/unha/palheta**: a unha **não é “mais ruído” simples** — no B4–A5 subiu o percussivo e baixou a flatness do ataque; no C5–C6 os pares deram idênticos (mesma performance). Palheta é a mais ruidosa no DI. O **mic do Mac** dobra o percussivo; o **DI é a referência**.
- **Guitarra**: o amp/cab clean dobra o >4 kHz; o **distortion** é o mais agudo e cria onsets falsos (alinhar pelo onset do DI); o **fuzz** tem o ataque mais baixo; o **OD** fica no meio.
- **C6**: no violão de 6 cordas é o **20º traste** (limite; soa parcial); o C6 é o topo documentado; acima é limite do instrumento. **O piso do produto é C2/D2** (guitarra em C2, violão em D2; ADR-0019, emenda 2 de 2026-12-13), não E2. O **7 cordas C2/B1** é manual (partitura), mas o **material** continua violão — o descritor reconhece o B1. O gate espectral é em **A1/55 Hz** (abaixo de C2) para não bloquear a guitarra em C.
- **SampleTank cromático** (A0–B7): controle de registro/cadeia; o B acompanha o real até C5 e **falha no C6/C7** (nparc baixo). Não substitui a classe real.
