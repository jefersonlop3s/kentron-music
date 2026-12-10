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

## 5. O ciclo com retrato (2026-12-10): o que a tela mostrou e o olho não via

Instrumento: `test/telas_retrato_test.dart` renderiza as telas reais em 390×844
com as **fontes do app e a fonte de ícones** carregadas, e grava PNG em
`test/goldens/` (`flutter test --dart-define=RETRATO=true --update-goldens`).
Roda só quando pedido: golden depende da máquina e não pode ser portão. Nenhum
áudio toca.

**O primeiro retrato acertou três coisas que eu não teria visto lendo o código:**

1. **Todo ícone virava quadrado vazado** — a fonte `MaterialIcons` não estava
   carregada no harness. Um "design review" sem ela é cego; corrigido antes de
   qualquer julgamento.
2. **A tela de importação saiu em branco**: o retrato capturava o estado vazio.
   Só depois de **tocar** em "Escolher arquivo" o motor aparece.
3. **O cartão do início repetia o texto do corpo**, e a biblioteca abria com a
   barra genérica do Material — as duas "viagens" que o dono apontava, agora
   visíveis.

## 6. O que mudou nesta rodada, tela a tela

| tela | antes | depois |
|---|---|---|
| **início** | `AppBar('Kentron')`, ícone solto, botão solto | marca + barra do kit, marco em caixa, manchete em serifa, cartão de destaque com as etiquetas **andamento · tom · compasso** |
| **biblioteca** | `AppBar` padrão com 3 ícones e 2 tooltips hardcoded | barra do kit com `/ Biblioteca`, tooltips no ARB |
| **importação** | barra padrão, métricas em linha rótulo/valor, contradição "o motor não decidiu" ao lado do cartão `4/4` | barra do kit, métricas em **cartões** (Andamento · Tom · Compasso), compasso manual rotulado **automático**, "Análise salva · Na biblioteca: <obra>" |

## 7. Gaps medidos, ainda abertos (não maquiar)

1. **Erro técnico cru na cara do músico.** O retrato da importação termina com
   `Não foi possível preparar o separador: Bad state: flutter_rust_bridge has not
   been initialized…`. A mensagem humana existe; o **detalhe técnico** não pode
   ter o mesmo peso. Precisa de um "detalhes técnicos" recolhido.
2. **Hierarquia de seção**: "modo avançado" e "Separador de stems" ainda são
   `Text` solto; devem ser `KentronSectionTitle` (mono) como no kit.
3. **Cartões de leitura**: 164 px dão 2 por linha e o terceiro sozinho; três de
   ~112 px cabem lado a lado e leem como painel.
4. **Ajustes** não entrou no harness: a tela lê arquivo via `path_provider` e
   pendurou o `pumpAndSettle` (10 min). Precisa de diretório injetado como as
   outras.
5. **Não feito nesta rodada**: importar as músicas de `~/Music/MP3` de verdade,
   confrontar transcrições com `letras.mus.br`, e a bateria de usabilidade com
   áudio real. O harness hoje usa resumo **fixture**; é o próximo passo, e ele
   exige a ponte (não roda em teste hermético).

## 8. Segunda rodada: ajustes e agenda no ciclo (2026-12-10)

As duas telas entraram no harness. **Ajustes** ganhou a barra do kit e as seções
como kicker mono (`KentronSectionTitle`). **Agenda** ganhou a barra com
`/ Agenda` — o subtítulo é o **destino**, não o título longo: com "Agenda do
culto" ele truncava (`/ Agenda do cul…`), e o print mostrou.

**Dois aprendizados que os testes pegaram, e que são de método:**

1. **`toUpperCase()` no código é dívida de l10n.** `KentronSectionTitle` e
   `KentronMetric` transformavam o texto do ARB em caixa alta — e o teste que
   procura "Idioma da interface" (e "fora do tom") deixou de achar. O ar de
   "ficha" vem do **mono + espaçamento**, não de mudar o texto. Retirado dos dois.
2. **`AreaDeErro` serve dois donos** — erro técnico do núcleo e **mensagem de
   validação** (o editor de agenda passa "dê um nome ao evento" por ele).
   Recolher o detalhe técnico escondeu a validação e **oito testes de agenda
   reprovaram**. Revertido: separar técnico de validação exige um parâmetro
   próprio, e isso ficou registrado em vez de improvisado.

## 9. Fila da identidade (o que ainda não passou pelo ciclo)

1. **Agenda**: a linha ainda é `ListTile`; a data é o dado que o músico procura e
   está no subtítulo. Vira cartão com bloco de data em mono + contagem de músicas
   em etiqueta.
2. **Biblioteca**: cabeçalho de seção com contagem e indicador de "tem gravação"
   legível (hoje são dois ícones crípticos).
3. **Importação**: "detalhes técnicos" recolhido — com o parâmetro próprio que
   separe validação de erro do núcleo.
4. **Leitor/estudo**: não entraram no harness ainda.

## 10. Ajustes: o que o mock pede e o que o produto sabe responder (2026-12-10)

O mock de settings tem **quatro blocos**: cinco eixos de i18n (interface,
**notação**, **idioma da letra**, **modo de projeção**, **fuso**), diagnóstico do
motor (telemetria, cache), instância (reiniciar onboarding) e **sobre**.

O produto só tinha **dois** eixos reais: idioma da interface e acidentes. Antes
de copiar o mock, a regra do próprio projeto: **opção morta é pior que opção
ausente**. Conferido no código:

| bloco do mock | o produto tem? | decisão |
|---|---|---|
| idioma da interface | **sim** (`ControleDeIdioma`) | já existia |
| acidentes (bemóis/sustenidos) | **sim** (`grafia.dart`) | já existia |
| **notação** (comum/Latina/Alemã/Nashville) | **não** — o renderer só tem acidentes | **fora** até o motor suportar |
| **idioma da letra** | não há letra traduzida por obra | **fora** |
| **modo de projeção** (bilíngue × mono) | não há camada bilíngue | **fora** |
| **fuso** (local × UTC) | a agenda usa data local; sem conversão | **fora** |
| diagnóstico do motor | há pesos do separador e Whisper, mas por tela | **próximo**, com injeção |
| reiniciar onboarding | não há onboarding no produto | **fora** |
| **sobre** | versão, núcleo, plataforma e licença são **fatos** | **entrou** |
| **privacidade** | "nada é enviado" já é a promessa do import | **entrou** |

**Entregue:** seções **Sobre** (Versão `0.1.0-alpha.1`, Núcleo `kentron_ffi`,
Plataforma, Licença Apache 2.0) e **Privacidade** ("a análise roda no seu
aparelho; nada é enviado"), com a versão numa **constante única** que se atualiza
junto do `pubspec`.

**O que falta, e o que cada um exige:** notação (o motor precisa gerar cifra em
Latina/Alemã/Nashville), idioma da letra (camada de tradução por obra), projeção
bilíngue (layout de duas linhas) e fuso (conversão na agenda). Nenhum é "só mais
um rádio" — cada um é uma feature.

## 11. Agenda e biblioteca: o dado que o músico procura primeiro (2026-12-10)

**Agenda.** A data — *"quando é?"* — estava no subtítulo, em quarto lugar. A
linha virou **cartão** com bloco de data em mono (`13/12` + ano), o nome do
evento e as etiquetas `culto` / `3 músicas`. E o `ListTile` tinha o `onTap`; o
cartão **não** — a troca perdeu o toque e o teste de agenda pegou antes do
commit. `InkWell` devolvido.

**Biblioteca.** O `IconButton` da esquerda abria a obra (a mesma ação do toque na
linha) e usava ícone críptico (álbum × nota) para dizer "tem gravação". Virou
**monograma** com borda dourada quando há áudio, e a gravação entrou no subtítulo
como palavra: `David Quinlan · áudio`.

**Barra responsiva.** Em 390 px, marca + destino + ações não cabem: `/ Bibliot…`
e `/ Agenda do cul…` saíam truncados. O kit passou a mostrar o destino só a partir
de **430 px** — no telefone fica marca + ações, sem texto cortado.

## 12. Erro técnico recolhido — com o parâmetro que separa validação (2026-12-10)

O print da importação mostrava `Bad state: flutter_rust_bridge…` ocupando a tela.
A primeira tentativa recolheu **tudo** dentro do `AreaDeErro` e escondeu a
**validação** do editor de agenda (8 testes reprovaram). Faltava o parâmetro:

- `AreaDeErro(mensagem, erro:)` — `erro` **visível**, para validação e aviso;
- `AreaDeErro(mensagem, detalheTecnico:)` — texto do núcleo **recolhido** em
  "Detalhes técnicos", mono 11.

A importação e o uso passaram o texto do núcleo por `detalheTecnico`; agenda e
editor seguem no `erro` visível. Achado no caminho: a seção do **separador**
desenhava o próprio `erro` com `'${pesosBaixarFalhou}: $erro'` — um segundo
caminho para o mesmo problema; agora usa o `AreaDeErro` também.

Os testes que provavam o texto do núcleo passaram a **abrir** o detalhe
(`find.byType(ExpansionTile)`) — a asserção continua provando que a mensagem
existe, só não finge que ela é a primeira coisa que o músico lê.

## 13. R1-A: fixtures de acordes e testes de propriedade (2026-12-10)

O item da R1-A dizia *"a nomeação já os cobre"*. As fixtures existem para **provar**
— e acharam **três defeitos** na primeira execução:

| fixture | esperado | medido | causa |
|---|---|---|---|
| `C6/9` + 2 | `D6/9` | **`D6/D`** | a barra era tratada como baixo sem checar se o que segue é nota |
| `F##` + 0 | `F##` / classe G | **`Gb#`** | `raiz_len` assumia **um** acidente |
| `D/F#` | `D/F#` | **`D/Gb`** | grafia neutra não conhece o tom — usa-se `com_baixo_com` com a grafia |

**Consertado:** `tamanho_da_raiz` consome **todos** os acidentes; a barra só é
baixo quando `classe_do_nome(baixo).is_some()`; e `classe_do_nome` passou a ler
acidente **duplo** (antes caía em C, e a transposição de `Bbb` mentia).

**Testes de propriedade:** transpor por `k` e voltar preserva a **classe** (o nome
pode respellar — `C#` volta `Db`, e isso é contrato do módulo); e transpor
preserva a classe da raiz em todas as 12 raízes. A prova de ida-e-volta **por
texto** foi recusada: ela exigiria que a grafia não mudasse, e a respellagem é
intencional — afirmar o contrário seria testar uma ficção.

**O que fica aberto:** o motor **não tem qualidade `6/9`** (o sufixo é preservado
na transposição, mas não há semântica de acorde para ele); e `com_baixo` sem
grafia devolve o enarmônico bemol (`D/Gb`) — o produto usa `com_baixo_com`.
