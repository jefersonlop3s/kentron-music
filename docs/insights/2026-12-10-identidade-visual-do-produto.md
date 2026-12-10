# Identidade visual: do tema promovido ao kit usado (2026-12-10)

**Queixa do dono:** *"vejo o app e está muito genérico perto das telas de mock…
quero algo com identidade"*. A revisão encontrou uma causa só, e não é o tema.

## 1. O que a prévia (ADR-0024) tem e o produto não tinha

O **tema** já era do produto (`src/design/kentron_theme.dart`, tokens do
*Acoustic Precision*: Slate Ink, Sovereign Emerald, Vibrant Gold, IBM Plex +
JetBrains Mono). O que ficou preso na prévia foi o **kit de widgets**
(`preview/widgets/common.dart`, 15 classes): `KentronLogo`, uma barra de topo com
marca + `/ destino` em mono, `SectionTitle` (kicker em caixa alta), `MetricTile`,
`Pill`, `Fader`, `MeterBar`, `ChordCard`…

Sem o kit, cada tela de produto montou o seu: `AppBar(title: Text('Kentron'))`,
cabeçalho de menu refeito à mão, métricas em `Text` solto. **Tema bom dentro de
tela genérica continua parecendo genérico** — é a diferença entre ter a paleta e
ter a linguagem.

## 2. As "viagens" encontradas

| viagem | onde | o que era |
|---|---|---|
| barra de topo refeita por tela | `home_page`, e o resto com `AppBar` default | título de texto puro, sem marca, sem destino, sem a borda sutil |
| marca desenhada duas vezes | `menu_principal` | `Icon(graphic_eq)` + `Text('Kentron')` copiados à mão |
| métrica própria | `audio_import_page` (`_Metrica`) | cada tela com o seu par rótulo/valor |
| cartões ad-hoc | `grupos_de_stems`, agenda | `ListTile` e `Container` sem raio/borda do design |

## 3. O que foi entregue agora

`src/design/kentron_widgets.dart` — o kit do **produto** (a prévia é descartável
e não pode ser dependência): `KentronLogo`, `KentronAppBar` (marca, `/ destino`
em mono, botão de menu), `KentronSectionTitle`, `KentronCard` (com
`destaque`), `KentronMetric`, `KentronEmptyMark`.

Adotado em: **início** (estado vazio com marco, manchete em serifa e cartão de
destaque para a importação), **menu principal** (logo do kit, itens com raio e
cor de seleção do tema) e **ajustes** (barra do kit).

**O que os testes pegaram** (e a prévia escondia): trocar o `AppBar` por uma
barra própria **removeu o botão do menu** — o `DrawerButton` tem de vir no kit;
e o cartão duplicava o rótulo do botão, aparecendo duas vezes na tela. Os dois
foram corrigidos antes do commit.

## 4. O que falta (a fila da identidade)

1. **`audio_import_page`**: trocar `_Metrica` por `KentronMetric` e as seções por
   `KentronSectionTitle` — é a tela onde o motor aparece, e é a que mais ganha.
2. **Biblioteca e agenda**: cabeçalho e cartões do kit; hoje são listas padrão.
3. **Modo estúdio/palco** (chip da prévia): o produto não tem o conceito — é
   decisão de produto, não de estilo, e fica fora até existir palco.
4. **Regra a valer**: nenhuma tela nova sem o kit; se um estilo não existe no
   kit, ele entra no kit antes de entrar na tela (a mesma regra da prévia).
