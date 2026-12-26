# Teste de partitura por stems em música real (2026-12-26)

**Ler ao preparar a próxima release** e antes das ADRs de riffs na cifra e de partitura.

O exemplo `crates/mir_engine/examples/partitura_stems.rs` separa os stems e escreve um MusicXML com voz,
guitarra, harmonia e baixo, mais WAVs de conferência (stem à esquerda, o lido à direita). É teste: não entra
no produto nem nos artefatos da release, e por isso não tem linha no `CHANGELOG.md`.

## Como rodar

```bash
scripts/baixar-pesos.sh
scripts/baixar-peso-basic-pitch.sh
cargo run --release -p mir_engine --example partitura_stems -- "musica.mp3" saida/ [--compasso 4/4] [--bpm 72]
```

Sem certeza do compasso, o motor pergunta. Os stems gravados em `saida/stems/` são reaproveitados.

## Primeira rodada

"Galileu" (Fernandinho), num Mac, em Release: cerca de 2 min, pico de memória de 5,4 GB
(`peak memory footprint`; 3,1 GB de RSS máximo). 116 BPM, primeiro compasso em 10,87 s, 148 compassos;
voz 256, guitarra 280, harmonia 147 e baixo 500 notas ou acordes. O compasso **4/4 foi suposto**: o motor
não teve certeza e o dono ainda não confirmou.

## Regra de oitava no MusicXML

`<pitch>` é a **altura que soa**. A clave com `clef-octave-change = -1` muda só o desenho na pauta.
O exemplo somava uma oitava às notas de guitarra e baixo, que tocavam uma oitava acima do lido; corrigido.
O escritor do produto (`notation_bundle::musicxml::write`) grava `midi / 12 - 1`, sem somar.

Conferido no stem do baixo: a fundamental lida (Dó#1 a Dó#2) está presente, junto com o 3º harmônico
(amostra de 117 notas, medianas por altura). Fica abaixo do Mi1 de um baixo de 4 cordas na afinação padrão.
A conferência de ouvido ainda não foi feita.

## Limites vistos no exemplo

- Grafia fixa de acidentes e sem armadura: cifras em bemol (Gb, Db) saem com notas em sustenido e bemol misturados.
- Voz na clave de Sol sem o 8 embaixo: voz masculina gera muitas linhas suplementares.
- O que soa antes do primeiro compasso fica fora da partitura.
- Nenhuma partitura foi aberta num editor (MuseScore não encontrado em `/Applications`).
