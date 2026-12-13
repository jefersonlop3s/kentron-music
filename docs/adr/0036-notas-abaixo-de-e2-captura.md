# ADR-0036: As 4 notas abaixo de E2 (C2–D#2) — protocolo de captura e o que já sabemos

**Status**: Aceito pelo dono em 2026-12-13 (a gravação fica para quando o roteiro for executado; não agora)
**Data**: 2026-12-13
**Repositório(s) afetado(s)**: kentron-music

## Contexto

O descritor de material (ADR-0019, emenda 2 de 2026-12-13) desceu o piso do
produto para **C2** na guitarra elétrica e **D2** no violão. Isso é real: bandas
afinam em **Eb/D/C** (a guitarra desce a C2) e o violão em **DADGAD** ou um tom
abaixo desce a D2. O material do dono inclui o Oficina G3, cuja guitarra é
afinada em C.

O corpus de treino, porém, **não tem essas 4 notas gravadas**. O que existe hoje
é um **stopgap medido**: o material de guitarra foi descido por **pitch bend**
em 1–4 semitons (D#2/D2/C#2/C2) e entrou no treino. Resultado: os 92 originais
ficam em **97,83% OOF** e as versões desafinadas viram **guitarra** (8/8
in-sample; **11/12 no OOF**). A única exceção é a **escala de braço em C2**, que
fica `Indefinido` no OOF.

O pitch bend desloca os formantes: é uma aproximação, não a nota real. A
gravação das 4 notas fecha essa lacuna e valida o que o modelo aprendeu.

## Decisão

Gravar, com o **mesmo protocolo do `Registro_Grave_Guitarra_Notas_*`**, as
**4 notas abaixo de E2** mais a **E2 de referência**, para guitarra elétrica e
violão:

| nota | MIDI | Hz | uso |
|---|---|---|---|
| **C2** | 36 | 65,41 | guitarra em C (Oficina G3); violão em C (raro) |
| **C#2** | 37 | 69,30 | guitarra em C#/Db |
| **D2** | 38 | 73,42 | guitarra em D; violão DADGAD/D |
| **D#2** | 39 | 77,78 | guitarra em Eb; violão Eb |
| **E2** | 40 | 82,41 | referência (piso antigo; já existe) |

- **Guitarra elétrica:** braço e ponte (como o `Registro_Grave`), **DI/clean**;
  as afinações **Eb, D e C** (standard e drop).
- **Violão:** aço e nylon; **DADGAD**, **D standard** e **Eb**.
- **Cadeia:** interface como referência; o mic do Mac como comparação (o mic
  dobra o percussivo — medido em 2026-12-13).
- **Formato:** WAV 48 kHz/24 bits, sem backtrack, sem reverb, pico ≤ −3 dBFS,
  mesma duração de take do `Registro_Grave`.
- **Material:** próprio do dono, treino interno; **não se publicam** dados nem
  nomes de obras.

## Considerações já conhecidas (o que sabemos antes de gravar)

1. **A faixa é física e curta:** C2–D#2 são 4 semitons; a guitarra em C e o
   violão em D/DADGAD são os casos de produto. O 7 cordas C2/B1 continua
   **manual** (partitura), não regra automática.
2. **O gate não bloqueia:** o gate espectral (energia abaixo de **A1/55 Hz**)
   remove evidência de corda só de baixo/contrabaixo; **C2 (65,4) e D2 (73,4)
   ficam livres** (in-sample 92/92). A gravação não muda essa regra.
3. **O estimador de altura cobre a faixa:** o YIN foi alargado para **A0–C8**
   (27,5–4200 Hz); no SampleTank, A0–B6 = **75/75**, 0 erro de oitava. As 4
   notas estão dentro da faixa.
4. **O modelo é pitch-free na inferência:** as 50 features + scaler global; o
   MIDI do YIN entra só no **peso de balanceamento** (classe × oitava) e no
   **gate**. A gravação alimenta o treino, não muda a arquitetura.
5. **O que o pitch bend não prova:** o C2 do **braço** é o único caso que o OOF
   não generalizou. A nota real do braço em C2 é o teste que falta.
6. **A calibração é independente:** a confiança pública está calibrada
   (ECE 0,131 → 0,010); a gravação não muda os coeficientes, mas o modelo pode
   ser retreinado com as notas reais e a calibração refeita.
7. **O corpus é do dono:** o rótulo é o instrumento; covers/interpretações
   ficam com referência só local e o nome não sai.

## Consequências

- **Ganho:** substitui o stopgap por nota real; valida o C2 do braço; fecha a
  lacuna de coleta do piso C2/D2; permite retreinar o modelo com as 4 notas.
- **Custo:** uma sessão de captura (guitarra e violão, braço/ponte, Eb/D/C e
  DADGAD/D); o roteiro e a ingestão (`tools/ingerir_lote.py`) já existem.
- **Risco assumido:** o modelo pode **não** generalizar do pitch bend para a
  nota real (formantes diferentes); se isso acontecer, o retreino com as notas
  reais é obrigatório, e o OOF pode cair antes de subir.
- **Não muda:** o piso C2/D2, o gate espectral, a calibração e a inferência
  pitch-free. A gravação é **dado**, não nova regra.

## Critérios de aceite

1. As 4 notas reais (C2, C#2, D2, D#2) classificadas como **guitarra** (elétrica)
   ou **violão** (aço/nylon), com o gate sem bloquear.
2. O **C2 do braço** deixa de ser `Indefinido` no OOF.
3. O OOF dos 92 originais **não regride** (≥ 97,83%).
4. A calibração pública é refeita com o modelo retreinado (ECE ≤ 0,05).
5. O `MANIFEST`/model card registram o novo treino e o sha256 dos pesos.

## Referências

- [ADR-0019 — identidade de instrumento](0019-identidade-de-instrumento.md)
  (emenda 2: piso C2/D2).
- [Insight do port e dos onsets do app](../insights/2026-12-13-port-invariantes-e-app-onsets.md)
  (§7 gate espectral, §8 piso C2/D2, §9 calibração).
- [Model card do piano](../insights/2026-12-13-model-card-piano.md) e
  [do material](../insights/2026-12-12-model-card-identidade.md).
- Commit do aumento por pitch bend (`9c6aec4`) e do gate espectral (`d73f8ea`).
- Protocolo de captura de referência: `Registro_Grave_Guitarra_Notas_*`
  (braço/ponte, interface × mic, 2026-12-13).
