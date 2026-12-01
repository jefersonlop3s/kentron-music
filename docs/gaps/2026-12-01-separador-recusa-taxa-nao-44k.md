# GAP: O separador de stems recusava toda gravação real (taxa ≠ 44,1 kHz)

**Data:** 2026-12-01
**Origem:** Prova em dispositivo da E-005 F3 com o acervo real do dono (`~/Music/MP3/`)
**Severidade:** **Bloqueante** — o separador **não rodava em nenhuma** gravação do acervo (40 de 40 são 48 kHz), travando o critério de saída da F3 (*importar → analisar → **separar** → estudar → cifra*).
**Status:** **Corrigido** no mesmo dia (`crates/mir_engine`); evidência abaixo.

---

## Metodologia

O dono autorizou o uso das gravações de `~/Music/MP3/`. Rodei o pipeline real pelo CLI:

```bash
scripts/baixar-pesos.sh                       # htdemucs_6s.onnx (sha256 conferido)
./target/release/mir "<arquivo>.mp3" --stems onnx --json
```

e conferi a **taxa de amostragem** de todos os arquivos:

```bash
for f in ~/Music/MP3/**/*.mp3; do afinfo "$f" | grep -oE "[0-9]+ Hz" | head -1; done | sort | uniq -c
```

## Achados

### 1. O motor recusa taxa ≠ 44 100 Hz

```
erro na separação ONNX: o modelo ONNX exige 44100 Hz, entrada tem 48000 Hz
```

`stems_onnx::preparar_audio` comparava a taxa e **devolvia erro** — sem re-sample. O `htdemucs_6s` (ONNX) exige 44,1 kHz, mas **as 40 gravações do acervo são 48 kHz** (`25/25` na raiz + as subpastas). Ou seja: o separador **não rodava em nenhuma** gravação real, só nas fixtures sintéticas de 44,1 kHz dos testes.

### 2. (latente) O stem era medido com a taxa do mix

`stems::analisar_com_stems` montava o espectro do `drums.wav` (44,1 kHz) mas chamava `percussao::medir(&spectro_stem, taxa_do_mix, cortes)` — as bandas de Hz caíam nos bins errados (desvio de 48/44,1 ≈ 9%). Só apareceria com mix≠44,1 kHz, que é justamente o caso comum.

## Correção (`crates/mir_engine`)

- **Novo módulo `resample`** — reamostragem por **sinc janelado (Blackman)**, escrita aqui (sem dependência nova, como o resto do DSP). Corte alinhado à Nyquist de **saída** para o anti-alias cortar onde deve; 129 taps (48 kHz e 44,1 kHz são próximas, a transição precisa ser afiada). **7 testes** (identidade, comprimento na razão das taxas, amplitude e frequência preservadas no passband, 23 kHz atenuado acima da nova Nyquist, interpolação ao aumentar a taxa).
- **`stems_onnx::preparar_audio`** passa a **converter** para 44,1 kHz em vez de recusar.
- **`stems.rs`** mede o stem com a **taxa do próprio stem** (`audio.taxa`), não a do mix.

## Evidência (real, após a correção)

```
$ ./target/release/mir ".../Tua Mão-(134k).mp3" --stems onnx --json   # 90,9 s
    stems ONNX: 6 arquivo(s) escrito(s) em /tmp/kentron-stems/...
    mix:       406 bumbo(s) · 285 caixa(s) · período 1,715 s
    com_stems: 573 bumbo(s) ·  41 caixa(s) · período 1,714 s
    dinâmica: vocals −21,5 LUFS · drums −28,1 · guitar −29,4 · bass −32,1 · other −33,6 · piano −60,5
    compasso: 3/4 (relação bumbo×caixa) · barra 1,71 s
```

E no **app em dispositivo** (Android 16 arm64 e iOS 27.2), a gravação real foi analisada: `dur=266,78 s · bpm=70,13 · compasso=3 · tom=G · 106 acordes · 13 seções`.

## O que **não** fecha aqui

- O separador **no dispositivo** (mobile): **medido em 2026-12-01** — o runtime ONNX **já está empacotado** nos três alvos (linkado estaticamente pelo `ort`), o que falta é o **arquivo de pesos** e a distribuição dele. Corrigido o caminho (`<base>/modelos`) e a conferência de sha256; a distribuição é decisão pendente. Ver [GAP dos pesos no aparelho](2026-12-01-stems-sem-pesos-no-aparelho.md).
