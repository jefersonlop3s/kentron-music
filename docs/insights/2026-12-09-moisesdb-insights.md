# MoisesDB: o que o paper valida e o que ele muda (2026-12-09)

**Paper:** *MoisesDB: A Dataset for Source Separation beyond 4-Stems*
(arXiv 2307.15913, Pereira, Araújo, Korzeniowski, Vogl). 240 faixas, 45 artistas,
12 gêneros, >14 h, com **fontes individuais** organizadas em **taxonomia
hierárquica de dois níveis**. Baselines de 4, 5 e 6 stems com modelos abertos
(HT-Demucs, Spleeter) e oráculos (IBM, IRM, MWF).

**Licença:** o **paper** é CC BY 4.0; o **dataset** é "non-commercial research
use only" (a ficha no Hugging Face diz `license: other`). **Medição, não
produto** — a mesma regra do SampleTank/YouTube.

Lido por observação; **nenhum código nem dado foi copiado**.

## 1. A validação que interessa: papel, não produção física

O paper critica o **MedleyDB** exatamente no ponto que discutimos:

> os instrumentos são agrupados "according to how they physically produce their
> sound, rather than their role in the mix"; por isso a "drum machine" cai junto
> com o "electric piano" em `electric → electronic`.

A MoisesDB organiza por **necessidade da separação** — o **papel** do stem na
música. É a mesma decisão da [ADR-0033](../adr/0033-separacao-em-dois-niveis.md):
"teclado" e "cordas" são papéis, não famílias acústicas. **A literatura confirma
a escolha**, e o insight do dono (o tecladista responde por órgão, piano, pads e
strings) está alinhado com o estado da arte.

## 2. A árvore de dois níveis é o padrão

O nível 1 entrega stems amplos; o nível 2 subdivide cada um. É o nosso desenho
(nível 1 = cinco stems; nível 2 = piano/órgão/pads e guitarra/violão/cordas
friccionadas). A MoisesDB dá **os nomes do nível 2** que faltavam ao plano:

- **guitarra** — acústica, elétrica limpa, elétrica distorcida (e "outros");
- **piano** — acústico, elétrico;
- **cordas** — friccionadas (violino, violoncelo…), nos stems de "outros";
- **sopros** — madeiras e metais, também em "outros".

É a árvore que o dono descreveu ("separar guitarra clean/overdrive/violão/violino;
piano/órgão/pads; sopros em outros").

## 3. Como eles medem (e o que podemos reaproveitar)

- **SDR por stem, em três granularidades (4, 5 e 6)** — a pergunta "quanto custa
  subdividir" medida, não estimada.
- **Oráculos IBM/IRM/MWF** como teto — a mesma ideia do nosso "oráculo" (máscara
  de Wiener com a verdade), que já usamos.
- **Fontes individuais**, não stems agrupados — é o que permite medir cada
  subclasse.

**O que isso nos dá:** o protocolo para medir o nível 2 quando ele existir — SDR
por stem em 4/5/6, com oráculo, **na MoisesDB** (ou com o dono como ouvinte, como
já fazemos). E a confirmação de que o custo de granularidade é real — o que as
nossas dobras já mostravam (nível 1 positivo; nível 2 na fronteira).

## 4. O que NÃO muda

- **A licença**: MoisesDB é pesquisa; não entra em peso publicável nem em teste
  de produto. Para medir, é a melhor base aberta que existe hoje.
- **A promessa do nível 1**: cinco stems, com portão e ganho — o paper não muda
  isso; ele confirma o desenho.
- **O nível 2 continua condicionado a dado**: a MoisesDB dá a régua, não o
  modelo. Os modelos que separariam essas subclasses (BS-RoFormer SW, Mega 53)
  são **NC** — pesquisa.

## 5. Próximo uso prático

Quando o nível 2 for atacado: medir na MoisesDB (SDR por subclasse, 4/5/6), com o
oráculo como teto, e só então decidir se a subclasse entra no produto. Até lá, a
MoisesDB serve para **calibrar a expectativa**, não para treinar o que se entrega.
