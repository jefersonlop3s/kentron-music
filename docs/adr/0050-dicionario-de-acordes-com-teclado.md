# ADR-0050: Dicionário de acordes com teclado — notas do motor e abstenção honesta

**Status**: **Aceito pelo dono em 2026-12-18** ("Prossiga nestas fatias", sobre a opção 1 proposta depois da ADR-0049: dicionário de acordes com piano/teclado e voicings). Implementado.
**Data**: 2026-12-18
**Repositório(s) afetado(s)**: kentron-music
**Relaciona-se com**: [ADR-0026](0026-afinador-por-corda.md) (dicionário pelo motor na afinação), [ADR-0045](0045-estudo-guiado-teclado-e-ocultar-desenho.md) (`TecladoDoAcorde`), [ADR-0049](0049-score-player-compasso-cursor-autorolagem.md) (mesma fila de entregas) e [E-005](../epics/E-005-integracao-do-motor-no-app.md).

## Contexto

O delta da E-005 medido na prévia F8.2 dizia: **(c) Dicionário — piano/voicings (não construído; o braço por afinação da F5.2 existe)**. O `ChordDictionaryPage` desenhava, para cada acorde da análise, só o **braço do violão/baixo** na afinação escolhida (`ChoiceChip`s), com notas/grau, leitura linear, dedos e pestana. O `TecladoDoAcorde` já existia desde a ADR-0045 (oito teclas brancas e cinco pretas em uma oitava, com as classes de altura de `AcordeComPosicoes.notas`), mas só era usado no bloco do Estudo guiado — o dicionário não oferecia teclado, e um acorde sem notas não tinha como se apresentar ao tecladista.

O motor entrega `AcordeComPosicoes.notas` (nota + grau) e `raiz`, mas **não** entrega voicings nem registro (oitava/inversão/duplicação): qualquer desenho de mão esquerda/direita seria invenção da tela.

## Decisão

### 1. Visão no dicionário: braço ou teclado

- Novo enum `VisaoDoDicionario { braco, teclado }`, estado local da tela (não persiste).
- O topo da tela troca os `ChoiceChip`s de afinação por **uma linha compacta de seletores** no padrão da ADR-0047: `dicionario-visao` (**Violão** / **Teclado**, rótulo `studyDiagramView`) e, **só na visão Violão**, `dicionario-afinacao` (as quatro afinações de `kAfinacoes`, rótulo `studyGuidedTuning`), com `DropdownButton` denso e `isExpanded`.
- **Teclado** mostra `TecladoDoAcorde(notas: acorde.notas, raiz: acorde.raiz)` em cada cartão (240×120) e esconde a afinação; uma nota sob o seletor (`dicionarioKeyboardNote`, pt/en/es e override `pt_PT`) explica que as teclas mostram as notas que o motor entrega para o acorde escrito e que a afinação vale para o violão.
- Trocar de visão **não refaz a chamada ao motor**: as notas já vieram com a posição, e a tela guarda o resultado da última execução. Trocar a afinação na visão Violão continua refazendo a chamada (as posições mudam com a afinação) e o resultado passa a valer para a próxima ida ao teclado.
- Acorde com `motivo` (abstenção do motor) continua mostrando `dicionarioAbstain(motivo)` nas duas visões. Na visão Teclado, um acorde sem `motivo` mas **sem notas** mostra `dicionarioAbstain(afinacaoAbstain)` em vez de desenhar um teclado vazio.

### 2. Voicings ficam declarados como fora desta fatia

O teclado mostra **classes de altura em uma oitava** (o mesmo contrato da ADR-0045), não um voicing. Um voicing exige o motor entregar registro/inversão/dobra — a tela não inventa oitava nem distribuição de mãos. O delta "(c) piano/voicings" passa a ter o **braço e o teclado** entregues; **voicings permanecem abertos** na E-005/PENDING até uma fatia do motor.

## Consequências

**Ganhos**

- O tecladista que abre o dicionário vê as notas do acorde no teclado, na mesma linguagem visual do Estudo guiado (fundamental em `secondary`, demais notas em `primary`).
- O dicionário deixa de depender de afinação para quem só quer ver as notas: a visão Teclado esconde um controle que não se aplica.
- A linha de controles fica compacta e consistente com a ADR-0047, liberando espaço vertical para o primeiro acorde.
- Reutiliza `TecladoDoAcorde` e os rótulos do Estudo (`studyDiagramView`, `studyDiagramFretboard`, `studyDiagramKeyboard`, `studyGuidedTuning`) — sem duplicar ARB além de `dicionarioKeyboardNote`; a chamada ao motor não é refeita ao alternar a visão.

**Custos e limites declarados**

- **Sem voicings**: uma oitava de classes de altura, não a mão do pianista; extensões aparecem como notas do acorde, sem oitava escolhida.
- A visão do dicionário **não persiste** entre aberturas (diferente das preferências do Estudo, ADR-0048).
- Sem áudio de prévia do acorde; sem digitação/posição de mãos.
- Aparelhos físicos/LAN seguem em N-4/D2.

## Validação exigida (e feita)

- **Widget:** `chord_dictionary_page_test.dart` — os 5 testes anteriores ajustados ao seletor de afinação (dois toques) e **+2**: (a) a visão Teclado desenha `TecladoDoAcorde` com as teclas do motor (`teclado-nota-C/E/G`), esconde a leitura do braço e a afinação, explica a nota e **não** chama o motor de novo; voltar a Violão restaura a afinação sem teclado; (b) acorde sem notas no Teclado mostra a abstenção. `TecladoDoAcorde` coberto por `teclado_do_acorde_test.dart` (ADR-0045).
- **Mutações:** remover o ramo do Teclado reprova o teste (a): sem teclado desenhado; manter a Afinação visível no Teclado reprova o teste (a).
- **Plataforma:** `integration_test/dicionario_plataforma_test.dart` com a ponte Rust real em Android 16 (API 36) e iOS 27.2, capturas `dicionario-01-braco`/`dicionario-02-teclado`; dispositivos virtuais encerrados (`adb devices`/`simctl list devices booted` vazios).
- **Gates:** `flutter analyze`, `check_arb`, `verificar_l10n --arquivo`, refs/ADR/documentação e `scripts/ci-local.sh` completos.

## Referências

- [ADR-0026](0026-afinador-por-corda.md) · [ADR-0045](0045-estudo-guiado-teclado-e-ocultar-desenho.md) · [ADR-0049](0049-score-player-compasso-cursor-autorolagem.md)
- [Insight da execução](../insights/2026-12-18-dicionario-teclado.md) · [PENDING](../PENDING.md) · [CONCLUSION](../CONCLUSION.md) · [CHANGELOG](../../CHANGELOG.md)
