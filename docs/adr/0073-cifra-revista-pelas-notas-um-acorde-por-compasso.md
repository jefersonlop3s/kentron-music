# ADR-0073: cifra revista pelas notas — um acorde por compasso, com o detector como reserva

**Status**: **Aceito pelo dono em 2026-12-27** (*"Aceito"*), com a exceção ao
item 4 da ADR-0030 descrita abaixo. Implementado.
**Data**: 2026-12-27
**Repositório(s) afetado(s)**: este repositório (`crates/mir_engine`, `crates/kentron_ffi`, `apps/kentron_app`)
**Épico**: [E-009 — Fidelidade da cifra e da análise](../epics/E-009-fidelidade-da-cifra-baixo-harmonia-e-polifonia.md)

## Contexto

O detector de acordes lê o croma da mixagem. Em quatro músicas do repertório do
dono, comparadas com cifras de referência, a média foi **58**. Um teste de
partitura por stems ([insight](../insights/2026-12-26-teste-partitura-por-stems.md))
mostrou que juntar as notas lidas pelo Basic Pitch e a linha do baixo ao
detector melhora o resultado.

Pedidos do dono, em 2026-12-26: *"Leve para o motor"*, para músicas já
separadas, e depois *"Conseguimos deixar a cifra do motor atual como fallback e
ter uma melhoria sobre este fallback?"*.

Em 2026-12-27, sobre as cores que a primeira versão perdia: *"O ideal é não
perder cores (…) O motor atual extrai com as cores. O novo motor a nota com sua
inversão (…) vencendo sempre [o] novo motor, acrescido do baixo e o colorido do
primeiro motor. (…) Mas, precisa ver se não teremos incoerência em relação aos
acordes"*.

## Decisão

1. **Três níveis**, do melhor para a reserva:
   - gravação já separada: notas dos stems `other`, `piano` e `guitar`, baixo do
     stem `bass`;
   - não separada: notas lidas da mixagem, baixo da análise;
   - sem o leitor de notas instalado, com métrica instável ou em erro: a cifra
     do detector, sem mudança.
2. **Um acorde por compasso.** A nota (entre as 24 tríades) soma o que soa, o
   baixo, o que o detector ouviu e, como desempate, o tom fundido.
3. **A cor é a do detector**, por cima dessa nota: a qualidade que ele mais ouviu
   **na mesma fundamental** (sétima, nona, sexta, `sus`, `dim`). Travas contra
   incoerência: não contradiz a terça; `sus` só onde a nota dele soa mais que a
   terça; `dim` só sobre menor e com a quinta diminuta soando mais que a justa.
   A potência (`5`) não é cor: é terça não ouvida.
4. **O baixo escreve a barra** quando é a terça, a quinta ou a própria cor
   (`C9/D`).
5. **A regra roda mesmo com pouca confiança no compasso.** Agrupar os acordes
   não desenha barra: a barra continua exigindo grade confiável.
6. **O primeiro tempo** passa a ser o que as trocas do baixo indicam, quando um
   tempo tem o dobro dos votos dos outros.
7. **Compasso escolhido pelo músico:** a barra usa o período medido da grade, e
   não o `tempo.bpm` arredondado, que deslocava a grade quase um segundo em
   quatro minutos.
8. **Onde vale:** na geração da cifra (com letra e a partir da análise salva). O
   detector e a tela de análise não mudam.

O peso do Basic Pitch é o da [ADR-0041](0041-transcricao-polifonica-basic-pitch-onnx.md),
no mesmo lugar e com a mesma conferência de hash. Este é um uso novo dele.

## O que ainda contraria a ADR-0030

A [ADR-0030](0030-nomenclatura-de-acorde-por-tonalidade.md) está aceita. O seu
**item 4** diz que *"o baixo decide a inversão, nunca a raiz"*; aqui a nota do
baixo é o indício de maior peso para a raiz, e sem isso o resultado medido
piora. O aceite de 2026-12-27 inclui essa exceção, só para a cifra revista.

## Medição

Percentual de acerto contra as referências (Galileu: compassos iguais aos da
transcrição do baixo; demais: sequência de trocas contra a cifra publicada).

| Cifra | Galileu | A Ele | Incondicional | Te Adorar | Média |
|---|---|---|---|---|---|
| Detector (antes) | 49 | 69 | 51 | 64 | 58 |
| Revista, sem separar | 76 | 65 | 63 | 80 | 71 |
| Revista, separada | 94 | 69 | 71 | 81 | 79 |
| Sem separar, 4/4 escolhido | 76 | 58 | 63 | 80 | 69 |
| Separada, 4/4 escolhido | 94 | 62 | 71 | 81 | 77 |

Cores na cifra revista, com os stems (acordes com cor, sobre o total; a potência
não conta):

| | Galileu | A Ele | Incondicional | Te Adorar |
|---|---|---|---|---|
| Detector | 62 de 153 | 22 de 125 | 0 de 138 | 0 de 189 |
| Revista | 31 de 133 | 16 de 175 | 0 de 63 | 0 de 144 |

Parte das cores some porque o detector ouviu outra fundamental. Onde ele não
escreve cor, não há o que manter. Em A Ele, 12 das cores são `maj7`, e a cifra
publicada não tem nenhum: é o ornamento que a ADR-0030 manda derrubar.
Ler a cor das notas foi testado e não bateu com as cifras publicadas.

Tempo a mais na geração, em um Mac: de 3 a 6 s sem separar, de 12 a 18 s com os
stems.

## Alternativas consideradas

- **Manter só o detector:** sem custo, média 58.
- **Revisar só músicas separadas:** primeiro pedido; deixava quem não separou sem
  ganho, e o dono pediu a melhoria também sobre a reserva.
- **Exigir grade confiável:** Galileu e Te Adorar ficariam sem a revisão.
- **Modelo de acordes treinado:** exige modelo, licença e gabarito que não há.

## Consequências

**Positivas:** a cifra acerta mais nas quatro músicas medidas, exceto A Ele sem
separar (de 69 para 65) e com 4/4 escolhido.

**Negativas e limites:**

- os pesos foram ajustados **nestas quatro músicas**: em música nova o ganho
  tende a ser menor;
- perde as extensões e os `sus` descritos acima;
- um acorde por compasso: trocas no meio do compasso somem;
- a análise salva não diz se a métrica é instável; nesse caminho a revisão roda
  mesmo assim;
- a tela não diz qual dos três níveis gerou a cifra;
- o peso das notas continua sendo baixado pela tela de partitura (os Ajustes só
  mostram se está instalado); sem ele, nada muda.

## A conferir

O dono compara a cifra revista com a do detector em músicas fora das quatro,
pela tela do app, e ouve os `maj7`.

## Emenda (2026-12-28): a bateria fora dos acordes e a terça da voz

Pedido do dono, ao ver `Bm` no começo de Pai Nosso: *"o detector de acordes não
deve ler a bateria"*, e *"a terça maior ou menor acabamos por trazer da melodia
quando não temos está definição no acorde"* (a regra é a
[de 2026-12-02](../insights/2026-12-02-terca-pela-melodia-e-presets-por-parametros.md)).

**A causa.** O teclado tocava si, fá# e dó#, sem terça; um tambor afinado em ré
(74 e 148 Hz) soava 16 dB acima dele, o detector escrevia `Bm/D` e a revisão não
tinha nota que o contrariasse.

**O que muda**, onde esta ADR vale e na partitura da banda:

1. Com os stems, o detector ouve a **soma dos outros, sem a bateria** (acordes,
   inversão e, na cadeia, o tom fundido). A análise salva antes da separação é
   ouvida de novo ao gerar a cifra.
2. A terça que os instrumentos não tocam vem da **voz** (stem `vocals`).
3. Sem terça em camada nenhuma, o modo é o do **tom**; a quinta e o `sus` do
   detector deixam de contar como voto para maior.
4. *(Substituída no mesmo dia pela emenda abaixo.)*
   **No tom menor, o quinto grau é maior** (`D#` em sol# menor). Dono: *"Cadência,
   mistura de escalas menor harmônica e menor natural, e por isso o quinto grau
   soa maior"*.

**Medido sobre as regras 2 a 4**, nas seis músicas, contra os compassos em que
os instrumentos tocam a terça: o grau do tom acerta 97% (sempre maior acertaria
59%), e a voz concorda nos 132 compassos com as duas. Os erros do grau estavam
todos no quinto grau de Eu Navegarei; os 63 compassos de `D#` dela resolvem em
`G#m`. Com a regra 4, 77 s dessa música passam de `D#m` a `D#`, e as outras
cinco não mudam. A regra depende de o tom ser estimado como menor; a régua são
as notas lidas pelo motor, e o empréstimo modal ficou sem medida (3 compassos).

**Medido nas seis músicas do teste** (contra a versão anterior): Pai Nosso,
Infinitamente Mais, Em Teus Braços e Quebrantado mudam 3% do tempo ou menos;
Filho do Deus Vivo, 12%, quase tudo cor do acorde; Eu Navegarei, 41%, porque o
tom passa de dó# menor para sol# menor (nenhum instrumento nem a voz tocam lá
natural). Nas trocas entre maior e menor de Eu Navegarei com terça audível, a
nova concorda em 11 e a antiga em 2; em 18 ninguém toca a terça.

**Limites.** Sem separar, o detector continua ouvindo a bateria (o filtro
harmônico não a tira: medido); a regra 3 cobre a troca de terça na cifra por
compasso. A voz não é separada da fala da ministração: o piso é meio tempo. A
regra de 2026-12-02 também diz que o acorde sem terça *"fica 5"*; o dono quer
isso no modo avançado, com o simples como padrão (ainda não implementado).

## Emenda (2026-12-28): o tom que soa e o IV e o V pela harmonia

A regra 4 acima veio de uma música. Em sete músicas em tom menor ela acertava 36%
dos compassos de V com terça audível. Dono: *"não dá pra generalizar só porque não
ouviu; precisa da análise da harmonia"*, e *"a harmonia descobre-se o tom e a
escala utilizada"*. O dono mostrou o caso com a cifra de *Deus da Minha Vida*: ré
menor, sem `F`, com `G` maior no pré-refrão, onde o motor escrevia tom `F` e `Gm`.

**O que muda:**

1. **Tom.** No confronto, a relativa de cada candidato também concorre e, entre os
   que explicam quase o mesmo (menos de 0,05), vence a tônica que **soa**. O campo
   menor passa a ter o `iv` menor, que faltava (`Gm` em ré menor era marcado como
   empréstimo).
2. **A terça tocada vale mais que o tom e o detector**, quando uma pesa ao menos o
   dobro da outra. **Menos a *blue note*** (dono: *"cuidado com blues/bluesy"*):
   no grau que o campo espera maior e com o detector ouvindo maior, a terça menor
   tocada ou cantada não muda o acorde. Sem o detector afirmar, a melodia decide,
   como na regra de 2026-12-02. Fontes: no blues a terça menor soa sobre o acorde
   maior, e o acorde continua maior
   ([Open Music Theory](https://viva.pressbooks.pub/openmusictheory/chapter/blues-melodies-and-the-blues-scale/),
   [Wikipedia](https://en.wikipedia.org/wiki/Blue_note)).
3. **IV e V do tom menor sem terça**, nesta ordem: a terça ouvida no mesmo acorde
   sustentado; a **função** (o mesmo grau, com os mesmos vizinhos, em outro ponto)
   e a sexta ou sétima que soa em volta; se as duas se contradizem ou calam, o
   modo que o grau tem sempre que se ouve na música; por fim o campo do tom.

**Medido.** Tom, em 11 músicas de tom confirmado pelo dono: de 7 para 8 (*Deus da
Minha Vida* passa a `Dm`); seguem erradas *Faz Chover* (`Bm` em vez de `D`),
*Mountain Climbing* e *Ressuscita* (`D` em vez de `Gm` e `Bm`). IV e V, com a
terça escondida em sete músicas em tom menor, simulando a regra 3: V 83% e IV 93%
(o campo sozinho: 64% e 93%). Cifra contrária à terça tocada: de 69 para 25 de
2648 compassos (14 sem a exceção da *blue note*, que passa a escrever maior de
propósito).

**Blues em tom maior**, I, IV e V escritos menores, contra a versão anterior:
*Texas Roadhouse Blues* 0 → 0 compassos; *Juke Joint Stomp* 9 → 13 de 131. Sem a
exceção eram 17 e 21.
*Deus da Minha Vida*: o pré-refrão sai `Dm`, `G`; o tempo em acordes que a cifra
do dono não tem cai de 21% para 17%.

**O V que alterna.** Dono: há música em que o solista toca o quinto grau ora
menor, ora maior. Cada compasso com terça audível sai como soa; as regras de
função e de unanimidade só preenchem o que não soa. Com uma exceção aberta: em
tom maior, um V menor de verdade com o detector ouvindo maior seria tomado por
*blue note*.

**Limites.** As duas faixas de blues não têm cifra publicada: a régua é a versão
anterior. No blues menor o V é maior (dominante); em *I Love You More Than You'll
Ever Know* o motor ainda escreve `Gm` onde soa o si bemol, que pode ser um
`G7(#9)`: o `#9` é a própria *blue note* (dono), e a exceção da regra 2 não
alcança o V do tom menor. A régua do IV e do V são as notas lidas pelo motor, e a ordem da
regra 3 foi escolhida nessas mesmas músicas. O V ainda erra um em cada seis. A
regra 3 só vale no tom menor; o `sus`, o diminuto e o empréstimo modal não foram
tratados.

## Emenda (2026-12-28): o meio-diminuto, e o que a medição anterior não viu

**Meio-diminuto.** Medido em *Still Got the Blues* (Gary Moore): onde saía `Bm`,
96% do que soava na quinta era fá, e a cifra publicada tem `Bm7(b5)`. A cifra por
compasso passa a escrevê-lo quando a quinta diminuta soa no lugar da justa e a
sétima soa, **só no grau em que o tom tem essa quinta** (o `ii` do menor, o `vii`
do maior): fora dele ela é *blue note*. O detector por croma não muda. Nas 24
músicas medidas, aparece em três: *Still Got the Blues* (`Bm7(b5)`, 9 trechos),
*Abraça-me* (`F#m7(b5)`, 2) e *Meus Passos* (`Gm7(b5)`, 1), as duas últimas sem
cifra para conferir.

**O V menor no blues menor não é falha** (dono: *"se o acorde soa menor mesmo sem
o solo, então é menor"*). Separando os instrumentos nessa música, o teclado e as
cordas tocam sol sustenido em 6 das 8 cadências e sol natural nas 5 voltas
`Am → V → Am`; o motor os acompanhou em 15 de 16 trechos claros. Fica aberto o
`V# → V → i` (dono) quando as duas terças soam.

**Correção dos números de blues e de *Deus da Minha Vida*.** A ferramenta de
medição não criava o `manifest.json`, e o detector ouvia a bateria, o que o app
não faz. Do jeito do app: *Deus da Minha Vida* fica com 14% do tempo fora da
cifra do dono (não 17%); *Texas* não muda; *Juke Joint Stomp* é lida em `C`, e o
9 → 13 acima, medido em `G`, não vale para o app.
