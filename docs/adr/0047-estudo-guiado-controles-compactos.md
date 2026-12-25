# ADR-0047: Estudo guiado — controles de acordes compactos em seletores

**Atualização 2026-12-18 (ADR-0048):** as escolhas de visão, afinação, capotraste e palhetada agora persistem no `ajustes.json`; ver [ADR-0048](0048-estudo-guiado-preferencias-persistidas.md).

**Atualização 2026-12-25 ([ADR-0044](0044-estudo-guiado-acorde-diagramas-rolagem-contagem.md), emenda 1):** visualização, afinação e capotraste (§1) vão para os ajustes do Estudo, com as mesmas opções, quando o player descer (E-016, F4.1).
**Status**: **Aceito pelo dono em 2026-12-18** ("A parte de afinação, diagrama, poderia ser um submenu no ensaio ou serem um select para ocupar menos espaço"). Implementado com seletores compactos.
**Data**: 2026-12-18
**Repositório(s) afetado(s)**: kentron-music
**Relaciona-se com**: [ADR-0046](0046-estudo-guiado-palhetada-e-afinacoes.md) (afinações à vista e palhetada), [ADR-0045](0045-estudo-guiado-teclado-e-ocultar-desenho.md) (visões Violão/Teclado/Ocultar) e [ADR-0044](0044-estudo-guiado-acorde-diagramas-rolagem-contagem.md) (bloco do Estudo guiado).

## Contexto

A ADR-0045 pôs a visão do desenho em `ChoiceChip`s (Violão, Teclado, Ocultar) e a ADR-0046 pôs as quatro afinações também em `ChoiceChip`s (E standard, E♭, Drop D, DADGAD), para torná-las visíveis. O resultado no celular ocupava **quatro fileiras** de controles antes dos diagramas: título, chips de visão, rótulo + chips de afinação (em duas linhas) e rótulo + dropdown de capotraste. Com o cabeçalho fixo (transporte, agora × depois e palhetada), sobrava pouca altura para a cifra.

O dono pediu que a parte de afinação/diagrama fosse **um submenu no Estudo ou um select**, para ocupar menos espaço. A opção por seletores preserva o acesso direto a todas as escolhas e não esconde os diagramas atrás de um toque extra de abertura.

## Decisão

### 1. Três seletores compactos, todos visíveis na mesma linha quando cabem

Na visão **Violão**, o bloco “Diagramas dos acordes” passou a ter, logo abaixo do título, uma **única `Row`** com três `_Seletor` (`Expanded` com flex 3/6/3, rótulo pequeno acima do `DropdownButton` denso e `isExpanded: true`):

- **Visualização** (`estudo-visao`): `DropdownButton<VisaoDeDiagrama>` com **Violão**, **Teclado** e **Ocultar** — substitui os três `ChoiceChip`s. Em Teclado ou Ocultar os seletores de afinação e capotraste somem, como antes.
- **Afinação** (`estudo-afinacao`): `DropdownButton<int>` com as quatro `kAfinacoes` (E standard, Meio tom abaixo (E♭), Drop D, DADGAD / open). Drop D e DADGAD continuam escolhíveis e refazem o desenho pelo motor (posições/Hz); o seletor apenas deixa de listar as quatro opções abertas.
- **Capotraste** (`estudo-capotraste`): `DropdownButton<int>` com **Não** (valor 0) e o **número do traste** (`1`…`7`, valor 1–7). `studyCapoNone` virou `Não`/`None`/`No` e `studyCapoFret` virou `{casa}` (só o número), para o seletor caber na linha e o músico ler o traste direto.

`studyGuidedTuning` passou a se chamar **Afinação** (pt) / **Tuning** (en) / **Afinación** (es) e ganhou-se `studyDiagramView` (**Visualização** / **View** / **Vista**) para o rótulo do primeiro seletor. Os rótulos e valores usam `maxLines: 1`/`TextOverflow.ellipsis` e fonte 14 nos valores; a `Row` **nunca quebra** — os três seletores ficam sempre na mesma linha, inclusive em 390 px (o teste de tela em 390×844 confere o mesmo `dy` dos três). Em Teclado/Ocultar fica só o seletor de Visualização (com `Spacer` para manter a largura compacta).

### 2. Nenhuma mudança de comportamento

- A visão ainda começa em **Violão**, preserva o estado de afinação/capotraste ao alternar Teclado/Ocultar e esconde os seletores do violão fora de Violão; o aviso de capotraste e a nota do teclado continuam.
- Drop D/DADGAD continuam chamando `dicionarioDeAcordes` com as cordas soltas da afinação; o teclado segue concert, sem afinação nem capotraste.
- A palhetada no cabeçalho fixo não muda.
- Não é um submenu nem uma página nova: os três seletores ficam no mesmo bloco, com os diagramas abaixo; se o dono preferir esconder o bloco inteiro num submenu, isso seria outro passo.

## Consequências

**Ganhos**

- O bloco de acordes cai de quatro fileiras de controles para **uma linha** no celular, devolvendo espaço vertical para a cifra e mantendo Drop D/DADGAD a um toque quando o seletor de Afinação abre.
- Menos ruído visual: os seletores mostram só a escolha atual, e o menu abre sob demanda.

**Custos e limites**

- Escolher afinação ou capotraste exige dois toques (abrir o seletor e tocar a opção), contra um toque nos chips anteriores; é o custo de ocupar menos espaço. Em telas muito estreitas, o texto do seletor pode truncar com reticências, mas a linha não quebra.
- O menu de afinação não mostra as quatro opções simultaneamente; quem não abre não vê que Drop D/DADGAD existem — mitigado pelo rótulo “Afinação” e pelos testes/E2E que exercitam os dois.
- Não há submenu nem persistência da escolha (continua estado da tela, como nas ADRs 0045/0046).

## Validação exigida (e feita)

- **Widget:** `study_page_test.dart` atualizado para abrir `estudo-afinacao` e escolher Drop D (73,416 Hz) e DADGAD (293,665 Hz), escolher Teclado/Ocultar/Violão pelo `estudo-visao`, conferir que `estudo-afinacao`/`estudo-capotraste` somem em Teclado/Ocultar e voltam ao Violão; novo teste em **390×844** confere que os três seletores têm o mesmo `dy` (uma linha, sem overflow) e que o Capotraste oferece `Não`, `1`…`7` e grava `2`; o teste de palhetada segue verde.
- **Suíte/gates:** a suíte Flutter fica com **911 verdes (5 pulados)** (um teste de tela novo); `flutter analyze` limpo; `check_arb`, `verificar_l10n`, refs/ADR/docs e `scripts/ci-local.sh` completos verdes.
- **Plataforma:** `integration_test/estudo_guiado_plataforma_test.dart` passou em **Android 16 (API 36, emulador `kentron`)** e **iOS 27.2 (simulador iPhone 18 Pro)** com a ponte Rust real, agora usando os seletores para Teclado, Ocultar, Violão, Drop D, DADGAD e capotraste `2`/`Não`; capturas `estudo-guiado-01-diagramas`…`07-dadgad` regeneradas no layout de uma linha, com o capotraste em número. Dispositivos virtuais encerrados por `scripts/encerrar-dispositivos.sh` (`adb devices`/`simctl list devices booted` vazios).

## Referências

- [ADR-0046](0046-estudo-guiado-palhetada-e-afinacoes.md) · [ADR-0045](0045-estudo-guiado-teclado-e-ocultar-desenho.md) · [ADR-0044](0044-estudo-guiado-acorde-diagramas-rolagem-contagem.md)
- [Insight da execução](../insights/2026-12-18-estudo-guiado-controles-compactos.md) · [PENDING](../PENDING.md) · [CONCLUSION](../CONCLUSION.md) · [CHANGELOG](../../CHANGELOG.md)
- [E-016 — Experiência de uso](../epics/E-016-experiencia-de-uso.md) — a resposta 8 do dono muda o lugar dos três seletores do §1; ver a atualização de 2026-12-25 no topo.
