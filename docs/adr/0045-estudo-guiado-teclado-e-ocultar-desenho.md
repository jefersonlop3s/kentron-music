# ADR-0045: Estudo guiado — visualização para teclado e opção de ocultar os desenhos do acorde

**Status**: **Aceito pelo dono em 2026-12-18** ("prossiga. Adicione opção de ocultar desenho do acorde e também visualização para teclado", logo depois da primeira fatia da ADR-0044). Implementado.
**Data**: 2026-12-18
**Repositório(s) afetado(s)**: kentron-music
**Relaciona-se com**: [ADR-0044](0044-estudo-guiado-acorde-diagramas-rolagem-contagem.md) (o bloco de acordes do Estudo guiado), [ADR-0026](0026-afinador-por-corda.md) (o dicionário e as afinações), [E-005](../epics/E-005-integracao-do-motor-no-app.md) (F3/F5).

## Contexto

A ADR-0044 entregou no Estudo guiado os diagramas dos acordes distintos do relatório, desenhados pelo `dicionarioDeAcordes` no braço do violão, com seletor de afinação e capotraste. O dono pediu, na sequência, duas coisas que o bloco ainda não cobria:

- **ocultar o desenho do acorde** quando o músico só quer a cifra e a faixa agora × depois, sem o braço ocupando a tela;
- **visualização para teclado** — o tecladista precisa ver quais notas do acorde tocar, e o braço do violão não serve para ele.

O motor já entrega a composição do acorde (`AcordeComPosicoes.notas`: fundamental, terça, quinta, extensões, com o grau de cada nota), o que permite desenhar o teclado sem inventar note names nem voicings. O capotraste, porém, é uma transposição de **forma** do braço: no teclado, o acorde que soa é o acorde **escrito** (concert).

## Decisão

### 1. Três visões no bloco de acordes: Violão, Teclado e Ocultar

O `EstudoGuiado` ganhou o enum `VisaoDeDiagrama { braco, teclado, oculto }` e um seletor de `ChoiceChip`s (`estudo-visao-braco`, `estudo-visao-teclado`, `estudo-visao-oculto`) acima dos seletores de afinação/capotraste.

- **Violão** (padrão): comportamento da ADR-0044 — braço do violão, afinação e capotraste visíveis e aplicados.
- **Teclado**: mostra o teclado do acorde; **afinação e capotraste não aparecem** e não são aplicados — o motor recebe o acorde escrito, não a forma transposta. Um texto curto (`studyKeyboardNote`) diz que as teclas mostram as notas do acorde escrito e que afinação e capotraste valem para o braço.
- **Ocultar**: esconde o desenho (braço ou teclado), os seletores e o progresso; ficam só o título “Diagramas dos acordes” e o seletor de visão. O estado de afinação/capotraste e a última visão ficam em memória: voltar ao violão restaura o que estava escolhido. A escolha não é persistida em `ajustes.json` (fora desta fatia).

Sem acordes no relatório, o bloco continua não aparecendo (regra da ADR-0044).

### 2. O teclado mostra as notas do motor, em uma oitava

- Novo `teclado_do_acorde.dart`: `classeDeNota` (C–B com `#`/`b`/`♯`/`♭`, `0–11`, `null` fora do formato) e `TecladoDoAcorde`.
- O teclado desenha **uma oitava** (C4–B4: 7 teclas brancas e 5 pretas). A **fundamental** (`AcordeComPosicoes.raiz`) usa `secondary` (dourado), as **demais notas do acorde** (`AcordeComPosicoes.notas`) usam `primary` (verde); teclas fora do acorde ficam neutras. Notas pretas do acorde exibem a grafia do motor (`Db`, `Bb`), não a grafia enarmônica da tecla.
- O teclado é **classes de altura**, não um voicing: não escolhe oitava, inversão nem duplicação — a tela não afirma o que o motor não entregou. Abaixo dele, o cartão lista as notas (`C · E · G`).
- Acorde com `motivo` (sufixo desconhecido) ou sem `notas` mostra a **abstenção** do motor, como o braço. Um acorde reconhecido continua no teclado mesmo que o braço abstenha por causa da afinação (a composição não depende da afinação).
- O cartão do teclado é mais largo (188 px contra 124 px do braço) e a fileira continua rolando na horizontal; o acorde ativo mantém o destaque e a chave `estudo-diagrama-ativo`.

## Consequências

**Ganhos**

- O tecladista estuda com a mesma cifra e a mesma faixa agora × depois, vendo as notas do acorde sem precisar traduzir o braço do violão.
- Quem quer só a cifra pode ocultar o desenho e recuperar espaço na tela; a escolha de violão, afinação e capotraste não se perde ao alternar.
- A composição continua sendo a do motor (`AcordeComPosicoes.notas`); a tela não calcula intervalos nem inventa teclas.

**Custos e limites declarados**

- O teclado é uma **oitava de classes de altura**, não a posição exata das mãos nem uma redução de harmonia complexa em voicing; extensões (9, 11) aparecem como notas do acorde, sem escolher oitava.
- Afinação e capotraste são do braço; no teclado o acorde é o **escrito** (concert). O capotraste continua sem transpor cifra nem áudio (limite da ADR-0044).
- Ocultar não persiste entre aberturas do Estudo nem entre telas.
- A visualização de teclado não foi levada ao `ChordDictionaryPage` nesta fatia; o widget é reutilizável, mas a página do dicionário segue só com o braço.
- Aparelhos físicos seguem em N-4/D2; a prova foi em emulador e simulador, cada um separadamente.

## Validação exigida (e feita)

- **Unitários/widget:** `teclado_do_acorde_test.dart` (3: `classeDeNota`, fundamental/notas destacadas na oitava, grafia de bemol em tecla preta) e `estudo_guiado_test.dart` (inalterado); `study_page_test.dart` ganhou 1 teste de tela que troca Violão → Teclado → Ocultar → Violão e confere chamadas ao motor (teclado recebe o acorde escrito, não a forma do capo), ausência dos seletores no teclado/oculto, notas listadas, desaparecimento dos dois desenhos e volta do capotraste.
- **Mutações (provas negativas):** fazer o teclado usar `_formas` reprova o teste de tela (esperava `C, G`, recebe `Bb, F`); manter o desenho visível em `oculto` (remover o curto-circuito e a guarda) reprova o teste de tela. Restaurados, os testes passam.
- **Plataforma:** `integration_test/estudo_guiado_plataforma_test.dart` passou em Android 16 (API 36, emulador `kentron`) e iOS 27.2 (simulador iPhone 18 Pro) com a ponte Rust real, cobrindo agora também Teclado (4 `TecladoDoAcorde`, `C · E · G` sem afinação/capotraste) e Ocultar; capturas novas `estudo-guiado-04-teclado` e `estudo-guiado-05-oculto`. Dispositivos virtuais encerrados por `scripts/encerrar-dispositivos.sh` (`adb devices` e `simctl list devices booted` vazios).
- **Suíte/gates:** `flutter analyze` limpo; suíte Flutter **904 verdes (5 pulados)**; ARBs/l10n, refs/ADR/docs e `scripts/ci-local.sh` completo verdes.

## Referências

- [ADR-0044](0044-estudo-guiado-acorde-diagramas-rolagem-contagem.md) · [ADR-0046](0046-estudo-guiado-palhetada-e-afinacoes.md) (palhetada e afinações à vista) · [ADR-0026](0026-afinador-por-corda.md)
- [E-005 · Integração do motor no app](../epics/E-005-integracao-do-motor-no-app.md)
- [Insight da execução](../insights/2026-12-18-estudo-guiado-teclado-e-ocultar.md) · [PENDING](../PENDING.md) · [CONCLUSION](../CONCLUSION.md) · [CHANGELOG](../../CHANGELOG.md)
