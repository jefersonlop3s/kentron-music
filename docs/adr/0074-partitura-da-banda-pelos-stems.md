# ADR-0074: partitura da banda pelos stems, com introdução e solo sem prever o instrumento

**Status**: **Proposto** — implementação pedida pelo dono em 2026-12-27; o
resultado ainda não foi aceito. Integração pedida por ele no mesmo dia
(*"após, integre esta frente"*).
**Data**: 2026-12-27
**Repositório(s) afetado(s)**: este repositório (`crates/mir_engine`, `crates/kentron_ffi`, `apps/kentron_app`, `packages/core_l10n`)
**Épico**: [E-009 — Fidelidade da cifra e da análise](../epics/E-009-fidelidade-da-cifra-baixo-harmonia-e-polifonia.md)

## Contexto

A partitura do app tem uma pauta só (baixo, ou piano). O teste por stems
([insight](../insights/2026-12-26-teste-partitura-por-stems.md)) gerava várias
partes, mas era um exemplo de linha de comando e só lia o solo agudo de uma
música.

Pedidos do dono, em 2026-12-27: *"haverá músicas que terão solos iniciais e não
tenho como prever qual o instrumento fará estes arranjos"*, *"haverá solo de
guitarras, ou teclados, ou baixo, ou bateria, ou arranjos introdutórios"* e *"já
deixar tudo pronto em relação à integração com o motor, tratando solos e
introduções, arranjos para as partituras também"*.

## Decisão

1. **A partitura da banda é do motor** (`mir_engine::partitura_banda`): recebe a
   música, a pasta dos stems e o peso do leitor de notas, e devolve o MusicXML.
   O exemplo passa a ser só a chamada.
2. **Partes:** Voz, Guitarra (a linha), Guitarra base, Solo, Arranjo, Piano/EP,
   Órgão/teclados (só quando há ritmo), Harmonia (o pad, com a cifra da
   [ADR-0073](0073-cifra-revista-pelas-notas-um-acorde-por-compasso.md)), Baixo e
   Bateria. Parte sem nota não aparece. Cada uma declara o instrumento e um nome
   curto, que o editor repete em toda página.
3. **Introdução, instrumental e final** são os trechos de dois compassos ou mais
   em que ninguém canta. Cada um leva uma marca de ensaio na partitura, e a volta
   do canto também.
4. **O solo não se prevê, se disputa.** Guitarra, piano, o stem `other` (nas duas
   leituras) e o baixo concorrem em cada frase de quatro compassos, contadas de
   onde alguém começa a tocar, por presença,
   movimento, ser uma nota por vez, volume e ficar no tom. A marca diz de onde a
   linha saiu; o músico corrige.
5. **A segunda linha forte vira "Arranjo"**, para o músico escolher quando há
   dúvida ou revezamento. O baixo só é solo quando nenhum outro conduz.
6. **Bateria:** na música inteira, com bumbo, caixa, chimbal e prato pelos
   ataques em três faixas. Não é leitura de bateria.
7. **Onde ninguém canta, a parte de Voz fica em pausa.** Seis compassos ou mais
   de altura deslizante são fala: saem como pausa, marcados "Ministração".
8. **Sem certeza do compasso**, o motor devolve essa falha e o músico escolhe.
9. **No app:** com a gravação já separada, "Gerar partitura da banda" entrega o
   arquivo MusicXML, para abrir num editor de partituras. A tela de partitura
   continua mostrando uma pauta só.

## A pauta do solo (2026-12-28)

O dono: *"temos um solo de guitarra que não aparece corretamente na partitura"*.
A linha de quem vence a disputa do item 4 é escrita na pauta Solo (antes, só a
do registro agudo do `other`): a voz de cima do leitor, sem o que fica mais de
uma oitava abaixo dela, e as mesmas notas saem da parte do instrumento. O baixo
fica nas duas. A pauta soa como a guitarra ou o piano quando mais da metade das
notas vem de um deles.

Depois da escuta: a nota da guitarra fora do tom que sobe até a vizinha é escrita
como a vizinha (o bend saía como sustenido), e o solo bem acima do
acompanhamento continua por baixo do canto enquanto a melodia e o volume se
mantêm.

## Ajustes depois da primeira escuta (2026-12-27)

O dono abriu as quatro partituras: harmonia e baixo servem; faltavam ritmo,
bateria e instrumentos, a voz tocava como piano e a ministração virava melodia.

- **Base rítmica:** o ritmo é medido no stem e as alturas vêm da cifra. Onde os
  ataques não caem na grade (órgão, guitarra muito distorcida), o acorde fica
  sustentado.
- **Duas guitarras:** com o stem aberto no estéreo, cada lado vira uma parte.
  Não há como separar violão de guitarra: o separador entrega um stem só.
- **A grade é alinhada também pela bateria.** Só pelo baixo, A Ele saía cerca de
  uma semicolcheia fora.
- **O pad** (parte Harmonia) toca as notas do acorde nas oitavas ouvidas no stem
  dos teclados, só onde ele soa, com a intensidade dele. O dono: *"faça a
  abertura das notas e a entrada com intensidade quando ocorrem na música"*.
- **Mais de um acorde no compasso** (*"temos que ficar atentos"*): a partitura da
  banda escreve dois quando as metades têm fundamentais diferentes, o baixo
  sustenta cada uma e o acorde do compasso inteiro é um dos dois. A cifra do app
  continua com um por compasso ([ADR-0073](0073-cifra-revista-pelas-notas-um-acorde-por-compasso.md)).

## Ajustes depois da segunda escuta (2026-12-27)

O dono: *"O que precisa corrigir é gerar a partitura a partir das stems. A Cifra
parece boa, mas a ritmica está mentirosa, bateria ausente.. linha melódica da
voz está estranha"*, e *"a música é dinamismo, altos e baixos"*. Onde os itens
abaixo divergem da seção anterior, valem estes.

- **Instrumentos:** cada parte traz as notas lidas no próprio stem, no tempo em
  que atacam. Saíram o ritmo com as alturas da cifra, a linha única da guitarra
  e a parte de arranjo. O leitor de notas usa um ajuste próprio (ataque 0,6,
  quadro 0,35), tira harmônicos fracos e emenda a nota que o stem não reatacou.
- **Solo:** vira parte só quando vem do leitor de agudos; nele, a nota curta
  fora do tom é descartada. Os demais solos já estão na parte do instrumento, e
  a marca de seção diz quem conduz.
- **Intensidade:** cada parte marca `p`, `mp`, `mf` ou `f` a cada frase de quatro
  compassos, pelo volume do stem dela.
- **Bateria:** bumbo, caixa, tom e prato são separados por fatoração do espectro
  (NMF), e por isso caixa e bumbo juntos saem os dois. O prato vira chimbal,
  chimbal aberto, condução ou ataque pelo quanto continua soando.
- **Voz:** a altura é seguida quadro a quadro (YIN, com caminho de menor custo),
  e não pelo leitor de notas polifônico.

## Eco no andamento (2026-12-27)

O dono: *"o teclado tem muita ambiência com delay e reverb.. As notas quando não
dá ambiência, vão rebater e voltar, dando a impressão que existem mais notas"*.

- O cepstro médio do stem `other` acusa a cópia atrasada em meio tempo, três
  quartos ou um tempo (pico acima de 20 vezes a mediana). Em *Galileu* há pico em
  0,259 s e 0,517 s (116 bpm); em *A Ele*, *Incondicional* e *Te Adorar*, não.
- Havendo atraso, sai das notas de teclado e do solo a que repete a mesma altura
  um ou dois atrasos depois com até 70% da força.
- No solo de introdução de *Galileu* saem notas dobradas e os quatro Si♭ de um
  compasso viram os dois que o dono ditou; as notas das frases ditadas ficam.
  A parte Solo vai de 116 para 102 notas. Sobram notas a mais.
- Limites: não separa delay de um loop repetido idêntico; não trata a cauda do
  reverb; fora dos teclados não se aplica, porque na guitarra a batida para cima
  repete a altura, mais fraca; limiar ajustado em quatro músicas.

## Fala e desafinação na voz (2026-12-27)

O dono: *"Do compasso 111 ao 129 a algumas notas de voz em Galileu da qual não
fazem parte da música"* e, depois, *"temos que ter essa regra para tudo o que
for \"ao vivo\" ... notas fora da harmonia que soam desafinado"* e *"Aplique isto
apenas aos vocais ou onde podemos perceber vazamento de vocal"*.

Nota **estranha** é a que está fora do tom **e** fora do acorde que soa. O
critério não depende de saber se a gravação é ao vivo (o nome do arquivo de
*Galileu* não diz).

- **Fala entoada:** o que segue um trecho falado, até a voz calar por dois
  compassos, continua sendo ministração quando um quarto das notas é estranho.
- **Frase desafinada**, sem fala antes: sai a frase (sem pausa de meio compasso),
  de quatro notas ou mais, com um quarto de notas estranhas.
- **Nota solta:** a estranha de até uma colcheia sai, e o tempo dela passa à
  nota seguinte quando as duas são ligadas.
- **Vazamento:** nos instrumentos só sai a nota estranha que repete, na mesma
  hora, o que saiu da voz **e** que nenhum outro stem toca.
- Medido: em *Galileu* a ministração toda sai da voz; nas outras três nenhuma
  frase passa de um quinto de notas estranhas. Notas de voz que saem além disso:
  3 em *Galileu*, 16 em *A Ele*, 25 em *Incondicional*, 2 em *Te Adorar*. Nos
  instrumentos, só 2 notas de cada guitarra em *Incondicional*.
- Limites: cromatismo cantado fora do acorde lido é calado; depende da cifra
  estar certa; fala afinada passa. Ainda não ouvido pelo dono.

## Medição

Quatro músicas do repertório, em 4/4:

| Música | Introdução | Quem conduz |
|---|---|---|
| Galileu | compassos 1 a 11 | teclado, do 4 ao 11 |
| A Ele | compassos 1 a 23 | guitarra, do 15 ao 23 |
| Incondicional | compassos 1 a 5 | guitarra, do 2 ao 5 |
| Te Adorar | compassos 1 a 3 | guitarra, no 3 |

Em Galileu o solo traz as notas que o dono ditou, uma terça menor acima (o tom
da gravação), ainda com algumas a mais. Em A Ele, o
compasso 15 traz o começo do riff da tablatura enviada.

Depois da segunda escuta, nas mesmas quatro músicas:

| Medida | Antes | Depois |
|---|---|---|
| Golpes de caixa (Galileu, A Ele, Incondicional, Te Adorar) | 175, 75, 46, 338 | 329, 312, 190, 466 |
| Saltos de sétima ou mais na voz | 19, 17, 10, 5 | 4, 14, 18, 13 |

Não há gabarito de bateria nem de voz: os números mostram o que mudou, e não
quanto está certo.

## Alternativas

- **Prever o instrumento do solo** (a flauta do teclado): foi o teste, e não
  serve para a música seguinte.
- **Escrever todas as linhas de todos os stems:** não diz qual é o solo.
- **Separador com mais fontes** (flauta, cordas, metais): o nosso entrega seis;
  trocar de modelo é outra decisão.

## Consequências

- Flauta, cordas, metais e sintetizador continuam juntos em `other`: dali sai só
  a linha mais forte.
- Solo por baixo da voz fica de fora.
- Os pesos da disputa foram ajustados em poucas músicas, e as notas não foram
  conferidas de ouvido.
- O app não desenha a partitura de várias partes: só a entrega.
- As marcas de seção saem em português em qualquer idioma do app.

## Critério de aceite

O dono abre as partituras das músicas dele e diz se a introdução e os solos
servem para a banda ensaiar.

## A partitura é dado da música (2026-12-28)

Por pedido do dono, a partitura gerada fica na pasta da música
(`partitura_da_banda.musicxml`), separada do `score.musicxml` que vem com a
cifra, e por isso entra no backup e na restauração. O app a mostra com o aviso
de que foi gerada automaticamente e pede revisão num editor de MusicXML. Não há
edição no app.

## O desenho na tela (2026-12-28)

O dono recusou componente web e pediu biblioteca Rust sem GPL/AGPL; depois de
ver Quebrantado desenhada, autorizou a `stand-engraver` (Apache-2.0, versão
presa em 0.6.3). Ela roda no núcleo e devolve SVG, um bloco por linha de
pautas; o app o mostra com o `flutter_svg` (MIT). Para uma parte só, o núcleo
leva junto a cifra e as marcas de ensaio, que o motor escreve numa parte só.
Como a biblioteca desenha apenas as barras que o arquivo marca, o motor passou
a marcá-las: por tempo, passando por cima de pausa curta.

Custo aceito: a biblioteca é nova (uma semana na data) e pouco usada. Sair dela
é trocar o módulo `desenho_da_partitura`; o MusicXML guardado não muda.
