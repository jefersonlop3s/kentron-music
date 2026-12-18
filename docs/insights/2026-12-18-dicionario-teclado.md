# Dicionário de acordes com teclado — notas do motor e abstenção honesta

**Data:** 2026-12-18. **Pedido do dono:** "Prossiga nestas fatias", sobre a opção 1 da proposta depois da ADR-0049 (delta E-005 da prévia: dicionário com piano/teclado e voicings).

## O que entrou

- **`VisaoDoDicionario { braco, teclado }`** no `ChordDictionaryPage`; a visão é da sessão (não persiste).
- **Controles compactos em uma linha** (`Row` com `Expanded` 3/7): `dicionario-visao` (Violão/Teclado) e, só no Violão, `dicionario-afinacao` (E standard, E♭, Drop D, DADGAD), ambos `DropdownButton` densos com `isExpanded` — substituem os `ChoiceChip`s de afinação.
- **Visão Teclado:** cada cartão desenha `TecladoDoAcorde(notas: acorde.notas, raiz: acorde.raiz, largura: 240, altura: 120)` e esconde a afinação; a nota `dicionarioKeyboardNote` (pt/en/es + override `pt_PT`) explica que as teclas mostram as notas que o motor entrega para o acorde escrito e a afinação vale para o violão.
- **Sem refetch ao alternar a visão:** o resultado do motor já traz notas e posições; trocar de visão não chama `dicionarioDeAcordes` de novo. Trocar a afinação (Violão) continua refazendo a chamada.
- **Abstenção:** `motivo` do motor → `dicionarioAbstain(motivo)` nas duas visões; no Teclado, sem `motivo` e sem notas → `dicionarioAbstain(afinacaoAbstain)`, sem desenhar teclado vazio. A vista Violão ganhou `Key('dicionario-posicoes')` no `Wrap` das posições (gancho de teste; o dicionário desenha `_PosicaoNoBraco` com `CustomPaint`, não o compacto `DiagramaDoBraco` do Estudo).
- **Voicings seguem fora:** uma oitava de classes de altura não é voicing/registro; o motor não entrega oitava/inversão/dobra e a tela não inventa. Delta E-005 atualizado: braço e teclado entregues; voicings abertos.

## Provas

- `chord_dictionary_page_test.dart`: 5 anteriores ajustados aos seletores (abrir e escolher "Drop D") + 2 novos:
  - visão Teclado desenha `TecladoDoAcorde` com `teclado-nota-C/E/G`, esconde leitura do braço (`x 3 2 0 1 0`) e `dicionario-afinacao`, mostra a nota, **não** refaz o motor (contador de chamadas = 1) e voltar a Violão restaura a afinação sem teclado;
  - acorde sem notas no Teclado mostra "Sem posição: abstenção (sem evidência)".
- **Mutações:** sem o ramo do Teclado → teste (a) reprova; afinação visível no Teclado → teste (a) reprova. Restaurados, verdes.
- **E2E `integration_test/dicionario_plataforma_test.dart`** com a ponte Rust real: o braço (`dicionario-posicoes` ×3) e o teclado (×3 `TecladoDoAcorde`, sem `dicionario-afinacao`) vêm do motor; capturas `dicionario-01-braco`/`dicionario-02-teclado` em Android 16 (API 36) e iOS 27.2; dispositivos virtuais encerrados.
- `flutter analyze`, `check_arb`, `verificar_l10n --arquivo`, refs/ADR/docs e Flutter **932 verdes (5 pulados)**; `scripts/ci-local.sh` completo verde.

## Limites

- Sem voicings (mão/registro/inversão) nem áudio de prévia; teclado em classes de altura numa oitava (ADR-0045).
- Visão não persiste; `pt_PT` só precisa de override (nota usa "viola").
- O dicionário desenha o braço detalhado (`_PosicaoNoBraco`), não o `DiagramaDoBraco` compacto do Estudo — o teste E2E não pode procurar `DiagramaDoBraco` aqui.
- Aparelhos físicos/LAN em N-4/D2.

## Referências

- [ADR-0050](../adr/0050-dicionario-de-acordes-com-teclado.md) · [ADR-0045](../adr/0045-estudo-guiado-teclado-e-ocultar-desenho.md) · [ADR-0026](../adr/0026-afinador-por-corda.md)
- [PENDING](../PENDING.md) · [CONCLUSION](../CONCLUSION.md) · [CHANGELOG](../../CHANGELOG.md)
