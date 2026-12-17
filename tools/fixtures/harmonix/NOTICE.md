# Fixtures do Harmonix Set

Recortes **mínimos** das anotações do [Harmonix Set](https://github.com/urinieto/harmonixset)
(© 2019 Oriol Nieto, licença **MIT**), usados só para provar o leitor da régua.

- `segments/0004_abc.txt` — frontieras e rótulos funcionais da faixa `0004_abc`
  (*ABC*, The Jackson 5), **completos**;
- `beats_and_downbeats/0004_abc.txt` — as **12 primeiras** batidas (de 280);
- `metadata.csv` — só a linha da faixa (BPM 94, `4|4`);
- `grade_golden.json` — batidas/downbeats das **30 faixas** da seleção
  estratificada (`selecao.tsv`), só com id/duração/BPM/compasso/tempos e a
  posição na barra (sem título, artista, letra ou áudio). É a verdade externa
  do golden set beat-a-tatum de `tools/regua_grade.py`; o tatum de referência é
  **derivado** dessas batidas (metade do intervalo até a próxima), não uma
  anotação independente;
- `grade_alinhamento_croma.json` — deslocamento de fase (mod barra) do áudio
  baixado do YouTube em relação ao tempo das anotações, estimado só pela
  inovação de croma nos downbeats (`tools/bench/alinhar_harmonix_croma.py`).
  Não é o DTW oficial do Harmonix (o áudio original não é distribuído); corrige
  o offset de entrada do download, não o nível de beat.

O áudio **não** é distribuído pelo conjunto (o repositório dá espectrogramas mel
sob acordo de pesquisa e as URLs do YouTube). Fixture sem áudio serve para o
**leitor**; o número real exige áudio obtido localmente, pela regra do projeto
(mede, não embarca).
