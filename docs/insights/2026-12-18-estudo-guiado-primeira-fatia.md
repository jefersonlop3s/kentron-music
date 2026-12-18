# Estudo guiado — primeira fatia: acorde ativo, diagramas, rolagem e contagem

**Data:** 2026-12-18. **Pedido do dono:** depois das ideias para o Estudo ("principalmente estudo, não pra ficar igual, pois o nosso player fica em cima"), a primeira fatia foi aprovada com "Manda ver".

## O que entrou

- **Player fixo:** `StudyPage` virou `Column` com o transporte (e a faixa **agora × depois**) no topo fixo; o corpo é um `SingleChildScrollView` vertical. O transporte usa `Wrap` para não estourar na largura de celular.
- **Acorde ativo na cifra:** `estudo_guiado.dart` acha as marcas da cifra (`achatarMarcasDaCifra`), alinha os trechos do motor em marcha monotônica (`alinharAcordesComCifra` — o que não casa fica `null`) e `CifraRenderizada` aceita `indiceAtivo`/`chavesDeLinha`; `chord_line.dart` devolve a faixa de cada acorde (`montarLinhaDeAcordes`) para acender **só** o acorde que soa. Sem índice, o `Text` é o de sempre.
- **Diagramas inline:** `EstudoGuiado` chama `dicionarioDeAcordes` (injetável; default a ponte) para os acordes distintos do relatório, desenha `DiagramaDoBraco` (extraído do dicionário) e deixa o ativo em destaque; sem posição, mostra a abstenção do motor.
- **Afinação e capotraste:** seletor com `kAfinacoes` recarrega o dicionário com as cordas soltas em Hz; capotraste 0–7 envia `transporAcorde(acorde, -capo)` ao motor (ex.: `C/E` com capo 2 → `Bb/D`) e mostra a forma no cartão. A gravação **não** muda de tom; a tela avisa.
- **Auto-rolagem:** quando o acorde ativo muda de linha, o `StudyPage` anima a rolagem vertical até a linha (margem 72 px, pós-frame; `SingleChildScrollView` mantém todas as linhas montadas para alcançar as distantes). Não mexe na rolagem horizontal da cifra.
- **Contagem:** um compasso antes de retomar depois de uma busca ou com loop A–B válido; pulsos do numerador de `cifra.time` (sem compasso legível, 4 pulsos só para a chamada), intervalo `60/bpmEfetivo`, número no cabeçalho; clique audível só com o metrônomo ligado; play de novo cancela. `PlayerEngine` não mudou.
- **ARBs:** `studyGuidedChords`, `studyGuidedTuning`, `studyGuidedDiagramsError`, `studyCapoTitle`, `studyCapoNone`, `studyCapoFret`, `studyCapoShape`, `studyCapoShapeNote`, `studyCountIn` em pt/en/es.
- **Extraído:** `DiagramaDoBraco` em `chord_dictionary_page.dart` e `nomeDaAfinacao` em `afinacoes.dart` para o Estudo e o Dicionário usarem o mesmo desenho/rótulo.

## Provas

- **Unitários:** `estudo_guiado_test.dart` (5 casos) e `acordes_no_tempo_test.dart` (+1).
- **Widget:** `study_page_test.dart` (+3: diagramas e recarga por afinação/capotraste; acorde ativo + rolagem; contagem com clique), `cifra_renderizada_test.dart` (+1: `Text.rich` com destaque e chave de linha), `chord_dictionary_page_test.dart` (os 5 existentes seguem verdes).
- **Mutações:** `transporAcorde(acorde, 0)` no lugar de `-_capo` → reprova o teste de diagramas; comentar `_agendarRolagem()` → reprova o de rolagem; desligar a condição de contagem → reprova o de count-in. Restaurados, verdes.
- **Plataforma:** `integration_test/estudo_guiado_plataforma_test.dart` com a ponte Rust real desenhou 4 diagramas (`C`, `G`, `Am`, `F`), acendeu `G` com a posição em 5 s e trocou para capo 2 (`forma Bb`/`forma F`) em **Android 16 (API 36, emulador `kentron`)** e **iOS 27.2 (simulador iPhone 18 Pro)**; capturas `estudo-guiado-01-diagramas`, `02-acorde-ativo` e `03-capotraste`. Dispositivos virtuais encerrados com `scripts/encerrar-dispositivos.sh` (`adb devices` e `simctl list devices booted` vazios).
- **Host:** `flutter analyze` limpo; suíte Flutter **900 verdes (5 pulados)**; `scripts/ci-local.sh` completo verde.

## Limites

- O alinhamento compara o **texto** do acorde em marcha monotônica; cifra em forma de capotraste (ou grafia diferente do relatório) não casa — fica sem destaque/rolagem. O capotraste do Estudo é de **diagrama**, não transpõe a cifra nem o áudio.
- O loop automático do `just_audio` não avisa a tela a cada volta: a contagem acontece no play/retomada com loop, não em cada repetição automática do mesmo play.
- Sem acordes no relatório, os diagramas não aparecem mesmo com acordes escritos na cifra (o bloco só mostra o que o motor decidiu).
- Aparelhos físicos e a medição visual em tamanhos reais seguem no guarda‑chuva de N‑4/D2; a validação foi em emulador e simulador, cada um separadamente.

## Referências

- [ADR-0044](../adr/0044-estudo-guiado-acorde-diagramas-rolagem-contagem.md) · [PENDING](../PENDING.md) · [CONCLUSION](../CONCLUSION.md) · [CHANGELOG](../../CHANGELOG.md)
