# Violão afinado em B1–E2: o material novo e o que ele mediu (2026-12-13)

**Status:** medido. O violão de aço afinado abaixo de E2 (B1, C2, Db2, D2, D#2)
é reconhecido como **violão** pelo pipeline atual — 5/5 arquivos, sem piano,
guitarra ou abstenção.

## O material

Em `~/Music/kentron-amostras/violao_capturas/`:

| arquivo | duração | captação |
|---|---|---|
| `Violão_B1,C2,Db2,E2_dedos_unhas_palheta.wav` | 266 s | **DI**, mesmo take, dedos → unhas → palheta |
| `Violão_B1-F2_MicMac_dedos_unhas_palheta.wav` | 77 s | mic do Mac, individualizado |
| `Violão_C2-E2_MicMac_dedos_unhas_palheta.wav` | 58 s | mic do Mac |
| `Violão_D2-F2_MicMac_dedos_unhas_palheta.wav` | 46 s | mic do Mac |
| `Violão_Dsustenido2-Fsustenido2_MicMac_dedos_unhas_palheta.wav` | 41 s | mic do Mac |

44,1 kHz / 24 bits / 2 canais. O **DI** cobre a faixa cromática **B1–E2**
(B1, C2, Db2, D2, **Eb2**, E2); o **B1** tem notas a mais. As do MicMac são
mais individualizadas por faixa (B1–F2, C2–E2, D2–F2, Eb2–F#2); o DI é o take
contínuo. O rótulo "Db2" do nome do arquivo convive com o **Eb2**: a análise
por nota do DI acha **37 (Db2), 39 (Eb2) e 40 (E2)** — o áudio tem a faixa
inteira, independente do rótulo.

**Distribuição por nota no DI** (71 notas isoladas, MIDI arredondado):
B1 **4** · C2 **3** · Db2 **4** · D2 **10** · Eb2 **12** · E2 **15** · F2 **9** ·
F#2 **7** · G2 **3**; dois outliers em 23 e dois em 54 (nota isolada/gesto fora
da faixa).

## O que a medição deu

Rodando o pipeline real (`notas_isoladas` + 50 features + dois ONNX + gate
espectral) nos 5 arquivos:

| arquivo | decisão | p(violão) | notas |
|---|---|---|---|
| DI (B1–E2) | **violão** | 0,851 | 71 |
| MicMac B1–F2 | **violão** | 0,791 | 24 |
| MicMac C2–E2 | **violão** | 0,764 | 17 |
| MicMac D2–F2 | **violão** | 0,813 | 14 |
| MicMac D#2–F#2 | **violão** | 0,779 | 15 |

**5/5 violão**, 0 piano, 0 guitarra, 0 abstenção. O **gate espectral (A1/55 Hz)
não bloqueou** o B1 (61,7 Hz): o gate só remove evidência abaixo de A1, e o B1
está acima. O **B1 está abaixo do piso C2** do produto, mas o **material** é
violão; o modelo o reconhece. A regra do **7 cordas C2/B1 manual** é de
taxonomia/produto, não do descritor de material.

## A observação de afinação (para o corpus)

Nas afinações **B1, C2 e D2**, as demais notas no traste podem subir um pouco
(a corda fica mais frouxa e a tensão ao longo do braço muda); **ao final do 12º
traste a sequência cromática está correta**. O dono gravou só o que importava
(as notas da faixa), não a escala inteira. Isso é **dado de captura**, não
defeito: o `midi`/as features vêm do áudio, e a referência de altura do corpus
deve seguir a nota tocada, não a posição teórica no braço.

## Próximo

- O dono **segue com a guitarra** (mesmo protocolo).
- Com as notas reais (violão e guitarra), o retreino da ADR-0036 substitui o
  stopgap do pitch bend e valida o C2 do braço.

## Referências

- [Validação externa](2026-12-13-validacao-externa-ana-e-mixes.md).
- [Port e onsets](2026-12-13-port-invariantes-e-app-onsets.md).
- [ADR-0036](../adr/0036-notas-abaixo-de-e2-captura.md) (as 4 notas).
