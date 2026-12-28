# ADR-0075: batidas e primeiro tempo por um rastreador treinado, com o DSP como reserva

**Status**: **Aceito** pelo dono em 2026-12-28 (*"Aceito"*), com o DSP atual de
reserva.
**Data**: 2026-12-28
**Repositório(s) afetado(s)**: este repositório (`crates/mir_engine`, `models`, `apps/kentron_app`)
**Épico**: [E-009 — Fidelidade da cifra e da análise](../epics/E-009-fidelidade-da-cifra-baixo-harmonia-e-polifonia.md)

## Contexto

O dono quer o BPM certo saindo do motor. O andamento vem da autocorrelação da
novidade (`structure::estimate_tempo`), que não separa um pulso do seu dobro, e o
compasso vem de regras sobre a mesma curva: nas seis músicas do teste, todas
`4/4`, o motor só afirmava o compasso em duas e a barra ficou um tempo fora em
duas partituras.

[Medição](../insights/2026-12-28-beat-this-batidas-e-compasso.md) do
`beat_this` `small0`:

- andamento de 100 a 130 BPM: 93% contra 64% do motor; de 75 a 100: 52% contra
  43%; **abaixo de 75 não melhora** (19% contra 26%);
- 4 tempos nas seis músicas `4/4`; em `6/8`, 3 de 6 contra 0 do motor; `3/4`
  empata;
- o `final0`, dez vezes maior, não paga o tamanho;
- convertido para ONNX, roda no `ort` que o motor já usa, igual ao original.

## Decisão

1. **O `small0` passa a dar as batidas e os primeiros tempos**: o BPM sai do
   intervalo entre batidas e os tempos por compasso, da contagem entre primeiros
   tempos.
2. **Preparo e leitura em Rust**, como no insight, e **só na CPU**.
3. **O DSP atual continua** quando o peso não está instalado.
4. **O compasso só é afirmado quando os compassos concordam**; senão o app
   pergunta, como hoje. O quanto precisam concordar se calibra antes de ligar.
5. **O app deixa dividir e dobrar o BPM** com um toque: nas músicas lentas o
   áudio costuma admitir as duas contagens, e nenhum dos medidos decide.
6. **O peso vai embutido no app** (cerca de 9,5 MB), sem download, com entrada no
   `models/MANIFEST.toml` e a licença MIT junto.

Aceitar reabre, para o compasso, a frente congelada em 2026-12-19
([ADR-0059](0059-sondagem-e-validacao-de-mudancas-de-compasso.md)).

## Alternativas

- **Mais ajuste no DSP:** uma versão que pesava os níveis métricos acertou 23 de
  26 faixas do Harmonix, contra 20, mas só numa faixa estreita de pesos e errando
  o Eu Navegarei. Descartada.
- **`final0`:** 81 MB no formato original, resultado parecido.
- **Baixar o peso em vez de embutir:** exige hospedar o arquivo convertido.

## Consequências

- Um modelo a mais no app e um caminho a mais a manter, com o DSP de reserva.
- **Tempo:** 3 a 6 s por música no Mac medido; no celular não foi medido e deve
  ser maior. Android e iOS não foram testados.
- **Treino:** o projeto avisa que parte das faixas de treino é protegida por
  direito autoral ou tem licença restrita, e deixa a avaliação a quem usa. Os
  pesos são declarados MIT.
- **Música lenta continua ambígua**; o item 5 é o que resolve na prática.
- O reamostrador do motor difere do usado no treino: pequena diferença nas
  batidas (F de 0,91 a 1,00 nas seis).
- A posição do primeiro tempo ainda não foi conferida contra gabarito nem por
  ouvido.
- A conversão depende do exportador antigo do PyTorch.

## Como ficou (implementado em 2026-12-28)

- `mir_engine::batidas`: preparo, blocos, picos e a medida. O peso entra por
  `Opts`; sem ele, o caminho é o de antes.
- **Corte para afirmar o compasso: 0,65** dos compassos com a mesma contagem, em
  3, 4 ou 6 tempos. Nas 23 faixas medidas, o único afirmado diferente do
  anotado foi Nothing Else Matters (6/8 lido como 3/4, como o DSP já lia). O
  corte fica entre 0,61 e 0,69: folga pequena, com pouca amostra.
- **A partitura e a cifra revista seguem as batidas ouvidas**, e não uma grade
  regular no BPM: as gravações flutuam (até 1,3 s numa faixa medida).
  `tempos_s` guarda o instante de cada batida a partir do tempo 1.
- **Metade e dobro:** botões na tela do resultado. A escolha fica na análise
  salva, e a cifra e a partitura a leem.
- A conversão está em [`tools/converter_beat_this.py`](../../tools/converter_beat_this.py)
  e reproduz o arquivo byte a byte.

## Antes de publicar

Ouvir o primeiro tempo nas partituras e medir tempo e memória num celular.
