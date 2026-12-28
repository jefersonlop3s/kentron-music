---
name: harmonia-tom-e-terca
description: Como decidir o tom e o maior ou menor de um acorde no motor, e como medir uma mudança nisso sem se enganar — a terça tocada, a blue note, o IV e o V do tom menor, a relativa no confronto, o V que alterna na mesma música, e a medição em músicas separadas (antes × depois). Carregar ao mexer em `cifra_harmonica.rs`, `confronto.rs`, no tom fundido ou na partitura da banda, quando o dono disser que um acorde saiu maior/menor ou num tom errado, e antes de criar qualquer regra harmônica.
---

# Tom e terça: a harmonia decide, a medida confere

Decisão: [ADR-0073](../../../docs/adr/0073-cifra-revista-pelas-notas-um-acorde-por-compasso.md).
Números da origem: [insight de 2026-12-28](../../../docs/insights/2026-12-28-tom-e-terca-pela-harmonia.md).

## O que o dono ensinou

- *"A terça maior ou menor acabamos por trazer da melodia quando não temos está
  definição no acorde."*
- *"Não dá pra generalizar só pq não ouviu. Precisa da análise da harmonia"*, e a
  harmonia descobre o tom **e a escala** (natural, harmônica, melódica): cada uma
  trata o IV e o V de um jeito.
- *"Cuidado com blues/bluesy."*
- *"`9#` no grau `V` é exatamente a blue note sobre um acorde maior, ou seja a
  terça menor."* **Terça menor soando não prova acorde menor**, e a maior não
  precisa soar junto para o acorde ser maior. Não conte "compassos com terça
  menor" como prova de V menor num blues.
- Há música em que o solista toca o V ora menor, ora maior.
- **No blues menor, o V menor não é erro:** *"se o acorde soa menor mesmo sem o
  solo, então é menor. Se há choque harmônico (terças menor e maior)
  simultaneamente, sabemos que trata-se de apontar para um lado ou outro e assim
  identificar onde é arranjo/solo/riff e onde é de fato o acorde."* E o blues
  menor resolve do V para o `i`.
- **De palco, o `V#`:** no blues, maior ou menor, o V já tensiona para o `I`/`i`;
  para elevar a tensão aplica-se o `V#` (meio tom acima do V), volta-se ao V e
  resolve-se: `V# → V → I`. Em lá menor, `F → E → Am`.
- **O exemplo dele, 12 compassos em lá:** `A7 A7 A7 A7 | D7 D7 A7 A7 | E7 D7 A7
  E7`; no compasso 12, *"na metade do compasso coloco um F7 e volto para o E7,
  resolvendo em A"*. A tensão dura **parte de um compasso**. (Na teoria, o `F7` é
  o substituto de trítono do `B7`, a dominante do `E7`.)

## A ordem de quem decide o maior ou menor

1. **A terça que soa nos instrumentos**, quando uma pesa ao menos o dobro da
   outra.
2. **A voz.**
3. Exceção aos dois: a ***blue note***. No grau que o campo espera maior, com o
   detector ouvindo maior, a terça menor não muda o acorde.
4. Sem terça: no IV e no V do tom menor, o que a própria música faz (mesmo acorde
   sustentado; mesma função; sexta ou sétima ao redor; o grau sempre igual).
5. O campo do tom.

**No choque**, quem diz o acorde é o acompanhamento, não o solo: transcreva
instrumento por instrumento (veja abaixo). A resolução V → `i` sozinha não faz o
V maior: no vaivém `Am → Em → Am` ele resolve e soa menor.

**Meio-diminuto:** `m7(b5)` só no grau em que o tom tem a quinta diminuta (o
`ii` do menor, o `vii` do maior), com a quinta justa calada e a sétima soando.
Fora dele, a quinta diminuta é *blue note*.

**Sem regra ainda:** o `V# → V → i` com as duas terças soando (o motor decide
pelo baixo, detector e tom) e o `7(#9)`.

**O que soa nunca é uniformizado.** As regras de função e de unanimidade só
preenchem o compasso sem terça; o V que alterna sai como foi tocado.

## Tom

Um campo que "cabe" não basta: a tônica tem de **soar**. A relativa concorre no
confronto; acorde que a música quase não tem não é tom.

## Antes de criar uma regra

- **Uma música não é regra.** "V sem terça é maior em tom menor" valeu numa e
  acertou 36% em sete.
- **Meça escondendo a resposta, e confira o vazamento.** Esconder a terça de um
  compasso e deixar a do vizinho do mesmo acorde inflou 83% para 90%.
- Regra nova tem teste que falha sem ela, e o teste antigo que ela derrubar é uma
  decisão do dono: estreite a regra em vez de reescrever o teste.
- Teoria contestável se confere em fonte publicada, com o link no registro.

## Como medir (antes × depois)

Sem isso, a mudança não está conferida.

```bash
cargo build --release -p mir_engine --example separar_lote --example medir_cifra
target/release/examples/separar_lote models/weights/htdemucs_6s/htdemucs_6s.onnx <audio> <pasta>
echo '{}' > <pasta>/manifest.json   # o app grava; o medir_cifra recusa sem ele
target/release/examples/medir_cifra <audio> <pasta> models/weights/basic_pitch/nmp.onnx > depois.txt
```

O "antes" é o mesmo comando num `git worktree` do commit anterior (copie o
exemplo se ele não existir lá). Guarde os dois; não regrave a base.

Compare, por música: o tom; a porcentagem do tempo em que a cifra mudou; os
compassos em que o acorde escrito contradiz a terça tocada; I, IV e V escritos
menores **num blues em tom maior**; o V num tom menor.

**Para saber se a terça é do acorde ou do solo**, rode uma vez por instrumento:
uma pasta com o `.wav` dele e um silencioso no lugar dos outros dois
(`guitar`, `piano`, `other`). Acompanhamento é teclado e cordas; a guitarra
mistura base e solo.

Rode o conjunto inteiro, não só a música do relato: músicas confirmadas pelo dono
(tom), blues, e tom menor. Onde o dono deu a cifra, a régua é ela; sem cifra, a
régua são as notas que o próprio motor lê, e isso se declara.

**Cifra, letra e áudio de terceiros ficam fora do repositório.**
