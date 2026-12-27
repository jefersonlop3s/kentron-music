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
2. **Partes:** Voz, Guitarra, Solo, Arranjo, Harmonia (com a cifra da
   [ADR-0073](0073-cifra-revista-pelas-notas-um-acorde-por-compasso.md)), Baixo e
   Bateria.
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
6. **Bateria:** só nos trechos sem canto, com bumbo, caixa e chimbal pelos
   ataques em três faixas. Não é leitura de bateria.
7. **Onde ninguém canta, a parte de Voz fica em pausa.**
8. **Sem certeza do compasso**, o motor devolve essa falha e o músico escolhe.
9. **No app:** com a gravação já separada, "Gerar partitura da banda" entrega o
   arquivo MusicXML, para abrir num editor de partituras. A tela de partitura
   continua mostrando uma pauta só.

## Medição

Quatro músicas do repertório, em 4/4:

| Música | Introdução | Quem conduz |
|---|---|---|
| Galileu | compassos 1 a 11 | teclado, do 4 ao 11 |
| A Ele | compassos 1 a 23 | guitarra, do 15 ao 23 |
| Incondicional | compassos 1 a 5 | guitarra, do 2 ao 5 |
| Te Adorar | compassos 1 a 3 | guitarra, no 3 |

Em Galileu o solo traz as notas do teclado (Ré♭, Mi♭, Fá, Lá♭ e Si♭) com
algumas a mais. Em A Ele, as primeiras notas lidas são as do começo do riff da
tab publicada. Nas outras duas não houve gabarito.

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
