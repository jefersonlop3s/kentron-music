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
voz 256, guitarra 280, harmonia 147 e baixo 500 notas ou acordes. O motor não teve certeza do compasso;
o dono confirmou **4/4**.

## Regra de oitava no MusicXML

`<pitch>` é a **altura que soa**. A clave com `clef-octave-change = -1` muda só o desenho na pauta.
O exemplo somava uma oitava às notas de guitarra e baixo, que tocavam uma oitava acima do lido; corrigido.
O escritor do produto (`notation_bundle::musicxml::write`) grava `midi / 12 - 1`, sem somar.

Conferido no stem do baixo: a fundamental lida (Dó#1 a Dó#2) está presente, junto com o 3º harmônico
(amostra de 117 notas, medianas por altura). Fica abaixo do Mi1 de um baixo de 4 cordas na afinação padrão.
A conferência de ouvido ainda não foi feita.

## Melhorias depois da primeira rodada

- Armadura pelo tom que o motor lê (em "Galileu", Ré bemol) e notas grafadas pela armadura, sem dobrados.
- Voz com o 8 embaixo da clave quando isso a deixa mais dentro da pauta.
- A introdução entra: a grade recua compassos inteiros. "Galileu" passou a 154 compassos, harmonia 153 e
  guitarra 281; a partir do antigo compasso 1, as alturas que soam são as mesmas.

## Comparação com duas referências

Referências do dono, fora do repositório (obra protegida): o MusicXML só do baixo gerado pelo Moises
(145 compassos, uma cifra por compasso) e 16 telas do songscription.ai (até o compasso 58). As duas são
automáticas: concordar com elas não prova que está certo. Nas cifras, coincidem em 45 de 46 compassos.

Três mudanças no exemplo, medidas em "Galileu" contra o Moises:

- **Grade:** andamento pelo período do compasso (116,01; antes 116,32 do `tempo.bpm`) e primeiro tempo
  decidido pelas trocas de nota do baixo (o motor contava o "um" no quarto tempo).
- **Cifra:** um acorde por compasso, com a fundamental do baixo e maior ou menor pelo tom.
- **Notas repetidas:** a nota do leitor de linha é partida nos ataques do stem.

| Medida | Antes | Depois |
|---|---|---|
| Notas do baixo no mesmo compasso, semicolcheia e altura (de 706) | 122 (17%) | 515 (73%) |
| Cifra, fundamental e maior/menor (de 136) | 43% (detector) | 113 (83%) |

Com baixo, a cifra acerta 106 de 109 compassos; sem baixo, 7 de 27. No compasso 44 o songscription escreve
B♭m, mas as notas lidas nos stems são Mi♭, Sol♭, Si♭ e Ré♭, sem Fá: é E♭m7.

O limiar de ataque e o espaçamento mínimo (0,17 s, que ignora semicolcheias repetidas neste andamento) e a
regra da cifra foram ajustados **nesta música**, que não sai do campo do tom. Falta provar em outras.

## Introdução: acordes, harmonia e solo

O dono ouviu a partitura: baixo e voz certos, guitarra certa com espaço para melhorar, acordes errados nos
compassos 5 a 8, harmonia sem a sustentação da música e falta do solo "de flauta" (um teclado). A terceira
referência é a cifra do Cifra Club que ele indicou
(<https://www.cifraclub.com.br/fernandinho/galileu/>, em Sol menor, três semitons abaixo da gravação); a
introdução dela bate com as notas que soam nos stems: Ré♭ parado até o compasso 7 e Si♭m no 8.

- **Acorde sem baixo:** passa a sair das notas lidas nos stems `other`, `piano` e `guitar`, e não do detector.
  Cifra contra o Moises: de 113 para **132 de 136** (109 de 109 com baixo, 23 de 27 sem).
- **Harmonia:** acordes numa oitava fixa, com as notas comuns ligadas; a cifra aparece onde o acorde muda.
- **Solo:** parte nova, lida do stem `other` pela altura que acaba de subir entre Sol 5 e Dó 7. O leitor de
  notas não o pega, porque o Ré♭ parado tem harmônicos nas mesmas alturas. Só entra onde ninguém canta
  (volume do stem vocal abaixo de 500 Hz) e nas notas do tom.

O solo da introdução é reconhecível (Ré♭, Mi♭, Fá, Lá♭ e Si♭, do compasso 4 ao 11), mas com notas repetidas a
mais, algumas espúrias e sem o Ré♭ inicial. Os trechos dos compassos 60 a 62 e 130 a 136 não foram
conferidos. Registro, limiares e critério de canto foram ajustados nesta música.

## Outras três músicas do repertório

"A Ele" e "Incondicional" (Oficina G3) e "Te Adorar" (Diante do Trono), com a cifra do Cifra Club de cada uma
como referência. Elas mostraram duas falhas que "Galileu" escondia: a terça no baixo virava a fundamental
(A/C# saía C#) e o tom decidia maior ou menor por cima do que soava (Fá maior saía Fá menor). A regra nova
pontua as 24 tríades com o que soa, o baixo, o detector e, só como desempate, o tom; escreve o baixo trocado.

Acordes trocados em ordem igual à da referência (F1; em "Galileu", compassos iguais ao Moises):

| Música | Motor do app (mixagem) | Regra anterior do teste | Regra nova |
|---|---|---|---|
| A Ele | 0,69 | 0,61 | 0,69 |
| Incondicional | 0,51 | 0,72 | 0,71 |
| Te Adorar | 0,64 | 0,67 | 0,81 |
| Galileu | 43% | 97% | 94% |

Os pesos foram ajustados **nestas quatro músicas**: em música nova o número tende a ser menor. A medida é pela
ordem, não por compasso, e a cifra de referência não é verdade absoluta.

- **Guitarra:** medida contra as tabs de "A Ele" e "Incondicional", nenhuma leitura ganha nas duas. O limiar solto
  piora o riff distorcido (0,64 para 0,45) e melhora o dedilhado (0,51 para 0,60). Ficou a leitura atual.
- **Introdução:** pad no `other` e piano ainda não viram parte; o solo só é lido no registro agudo de "Galileu".
- **Grade:** em "A Ele" e "Incondicional" o baixo não decidiu o primeiro tempo e valeu o do motor, sem conferência.

## Limites

- A armadura depende do tom do motor, e há uma só para a música inteira (sem modulação).
- A harmonia é um acorde por compasso: falta o ritmo dentro do compasso (violão, teclado). Aqui a referência é
  o songscription.
- O leitor de linha do baixo deixa buracos: depois de partir as repetidas, ainda faltam notas.
- Na primeira rodada nenhuma partitura foi aberta num editor; depois o MuseScore 4 abriu as das quatro músicas.

## A regra levada ao motor (2026-12-27)

A regra de acorde saiu do exemplo para `mir_engine::cifra_harmonica`, e o exemplo passou a usá-la. Decisão,
tabela de resultados e limites na [ADR-0073](../adr/0073-cifra-revista-pelas-notas-um-acorde-por-compasso.md).

Três coisas só apareceram ao medir o caminho do produto, e não o do teste:

- com o compasso escolhido, a barra usava o `tempo.bpm` e derivava cerca de 0,75 s no fim de Galileu;
- a regra recebia o tom do ciclo (Ré menor numa música em Ré maior) e escrevia `Gbm` onde é `F#m`;
- exigir grade confiável deixava Galileu e Te Adorar de fora, embora a revisão ajude nas duas.

## A partitura levada ao motor, com introdução e solo (2026-12-27)

O exemplo virou `mir_engine::partitura_banda`, com botão no app. Decisão, medição e limites na
[ADR-0074](../adr/0074-partitura-da-banda-pelos-stems.md).

- Disputar o trecho inteiro descartava o riff de A Ele, que só ocupa o fim de 23 compassos: a disputa é por
  frases de quatro.
- Contar as frases do começo do trecho fazia a primeira frase de Galileu ser quase toda silêncio e perder a
  entrada do solo: elas contam de onde alguém começa a tocar.
- Worktree e checkout principal dividem a pasta `target`: depois de compilar a `main`, o Cargo tratou como
  atual uma compilação sem o código novo. `touch` nos fontes resolveu.
