# Bancada de calibração harmônica (não é produto)

Script recebido do dono em 2026-12-02 para **medir** a extração harmônica por
estilo (Python/librosa/Demucs), e a análise do que adotar está em
[`docs/insights/2026-12-02-analise-do-pipeline-harmonico-por-estilo.md`](../../docs/insights/2026-12-02-analise-do-pipeline-harmonico-por-estilo.md).

**Isto não roda no app.** O produto é Rust + Flutter; o script é a bancada que
gera o relatório de incertezas e a planilha de correção para calibrar o motor.

## Dependências (venv, macOS)

```bash
python3.12 -m venv venv
./venv/bin/pip install librosa scipy soundfile    # analisar --sem-demucs
./venv/bin/pip install demucs basic-pitch openpyxl # stems, checagem por MIDI, avaliar
```

## Uso

```bash
./venv/bin/python tools/bench/pipeline.py analisar "musica.mp3" \
    --estilo gospel --sem-demucs --compassos 32 --inicio 25
./venv/bin/python tools/bench/pipeline.py avaliar planilha_corrigida.xlsx
```

Medido em 2026-12-02 (*Agnus Dei*, gospel, mix): C maior, 4/4, 136 BPM,
confiança global 0,92, primeiras barras `F | F G G Am | Am`. Com `generic`, os
mesmos acordes (o prior mudou 0% das batidas) — o prior de estilo não decide
nada nesta gravação.

## O que falta para fechar o ciclo

O `avaliar` lê uma **planilha .xlsx com cabeçalho na linha 4** (`Batida*`,
`Corrigido*`, `Confian*`) — e o `analisar` escreve **CSV** (`batida1..m`,
`confianca_min`), não a planilha. Sem esse elo, a avaliação exige montar a
planilha à mão. O elo certo é gerar a planilha a partir do **nosso** motor
(`mir --json` → xlsx), para a anotação medir o produto, não a bancada.
