# ADR-0048: Estudo guiado — preferências persistidas no `ajustes.json`

**Status**: **Aceito pelo dono em 2026-12-18** ("Sim" à proposta de persistir visão, afinação, capotraste e padrão de palhetada do Estudo). Implementado.
**Data**: 2026-12-18
**Repositório(s) afetado(s)**: kentron-music
**Relaciona-se com**: [ADR-0044](0044-estudo-guiado-acorde-diagramas-rolagem-contagem.md), [ADR-0045](0045-estudo-guiado-teclado-e-ocultar-desenho.md), [ADR-0046](0046-estudo-guiado-palhetada-e-afinacoes.md), [ADR-0047](0047-estudo-guiado-controles-compactos.md) e [E-005](../epics/E-005-integracao-do-motor-no-app.md).

## Contexto

As ADRs 0045, 0046 e 0047 deixaram registrado o mesmo limite: a visão do bloco de acordes (**Violão/Teclado/Ocultar**), a **afinação** (E standard/E♭/Drop D/DADGAD), o **capotraste** (Não/1…7) e o **padrão de palhetada** viviam só no estado da tela. Ao sair e reabrir o Estudo, o músico reencontrava os padrões — e reconfigurar tudo a cada abertura atrapalha justamente quem usa Drop D, capotraste ou teclado com frequência.

O app já tem um arquivo de ajustes único, o `ajustes.json` (idioma, sistema de notação, acidentes, opção da banda, modelo do Whisper), com o padrão de **preservar as outras chaves** em cada gravação. As preferências do Estudo são a mesma natureza de dado: escolha local do músico, não dado da obra.

## Decisão

### 1. Quatro chaves no `ajustes.json`, com valores estáveis

Novo `apps/kentron_app/lib/src/stage/preferencias_do_estudo.dart`:

| Chave | Valores | Padrão |
|---|---|---|
| `estudo_visao` | `violao` · `teclado` · `oculto` | `violao` |
| `estudo_afinacao` | id de `kAfinacoes`: `e_standard` · `eb` · `drop_d` · `dadgad` | `e_standard` |
| `estudo_capotraste` | inteiro `0`–`7` (`0` = **Não**) | `0` |
| `estudo_palhetada` | `down` · `alternate` · `syncopated` | `down` |

- A afinação é gravada pelo **id** (não pelo índice), para não trocar de significado se o catálogo mudar de ordem; `PreferenciasDoEstudo` guarda o índice para a tela e expõe `afinacaoId`.
- `carregarPreferenciasDoEstudo({String? raiz})` valida cada campo individualmente: arquivo ausente, JSON inválido ou valor fora do catálogo caem no **padrão daquele campo**, sem derrubar o Estudo. Um ajuste corrompido não pode impedir o músico de estudar.
- `salvarPreferenciasDoEstudo(PreferenciasDoEstudo, {String? raiz})` faz I/O síncrono de arquivo pequeno, relê o mapa existente e preserva todas as outras chaves (`idioma`, `sistema`, `acidentes`, `banda_aceita_atualizacao`, `modelo_whisper`…). Se a gravação falhar (disco/permissão), a exceção **sobe** — não há fallback silencioso.
- `StudyPage` ganhou `raiz` injetável (`null` = pasta real de dados do app). No `initState` carrega as preferências e as repassa como valores iniciais ao `EstudoGuiado` (visão/afinação/capotraste) e ao `PalhetadaDoEstudo` (padrão); também passa `raiz` ao `carregarSistema`, mantendo os testes herméticos.

### 2. A tela avisa a mudança e grava; a sessão não depende do disco

- `EstudoGuiado` ganhou `visaoInicial`/`afinacaoInicial`/`capoInicial` e os callbacks `aoMudarVisao`/`aoMudarAfinacao`/`aoMudarCapo`; `PalhetadaDoEstudo` ganhou `padraoInicial`/`aoMudarPadrao`. Os estados internos continuam existindo para a tela reagir na hora, e cada troca chama o callback do `StudyPage`.
- O `StudyPage` atualiza `_preferencias` e chama `salvarPreferenciasDoEstudo` **a cada mudança**. Se a gravação falhar, mostra uma `SnackBar` com `studyPrefsSaveFailed` e o erro, e mantém a escolha **nesta sessão** (fail-loud, como os outros ajustes).
- Fechar e reabrir a tela (ou o app) sobre a mesma raiz carrega as quatro escolhas. Como no `Ocultar`, se a visão salva for `oculto`, o Estudo já reabre com o desenho escondido.

## Consequências

**Ganhos**

- O músico não reconfigura visão, afinação, capotraste nem palhetada a cada visita: Drop D/DADGAD, capotraste e teclado ficam como deixou.
- Nenhum arquivo novo e nenhuma migração: o `ajustes.json` já era o lugar das preferências locais; as outras chaves continuam intactas.
- Testes herméticos: `StudyPage(raiz: temp)` não lê nem grava o `ajustes.json` real; o `Estudo` de produção usa `raiz: null` (pasta de dados do app).

**Custos e limites declarados**

- **Global, não por obra:** as preferências valem para o Estudo inteiro. Escolher Drop D numa música deixa Drop D na próxima; preferência por obra/seção continua fora desta fatia.
- A gravação é síncrona no arquivo pequeno a cada troca; não há debounce nem escrita em lote (o custo é o mesmo dos outros ajustes).
- `padraoDePalhetada = syncopated` em uma obra cujo `{time}` não tem 3, 4 ou 6 pulsos cai no primeiro padrão disponível na tela (a preferência gravada continua `syncopated`; ela volta a valer quando o compasso a aceita).
- Valores inválidos voltam ao padrão em silêncio de propósito (ajuste corrompido não impede o Estudo); só a **falha de gravação** é exibida ao músico.
- Não foi medido o comportamento em aparelho físico nem com `ajustes.json` grande (o arquivo é pequeno e já existe); aparelhos físicos/LAN seguem em N-4/D2.

## Validação exigida (e feita)

- **Unitários:** `preferencias_do_estudo_test.dart` (**3**): sem arquivo devolve padrões; grava e lê as quatro preferências preservando `idioma`/`sistema`; valores inválidos caem no padrão (e um válido sobrevive), JSON corrompido devolve padrões.
- **Widget:** `study_page_test.dart` (**+3**): carrega visão/afinação/capotraste/palhetada salvos e chama o motor com DADGAD (73,416 Hz) e capo 3 (formas `A`/`E`); muda as quatro opções, confere o `ajustes.json` (com `idioma` preservado) e reabre o Estudo sobre a mesma raiz com as escolhas de volta; com a raiz apontando para um arquivo (gravação impossível) mostra a `SnackBar` de falha e mantém a escolha na sessão.
- **Mutações:** remover a chamada de `salvarPreferenciasDoEstudo` reprova o teste de gravação/reabertura; forçar `carregarPreferenciasDoEstudo` a devolver padrões reprova o teste de carga; trocar a releitura preservadora por `json = {}` reprova o teste de preservação das outras chaves. Restaurados, os testes passam.
- **Plataforma:** `integration_test/estudo_guiado_plataforma_test.dart` passou em **Android 16 (API 36, emulador `kentron`)** e **iOS 27.2 (simulador iPhone 18 Pro)** com a ponte Rust real, usando raiz temporária e lendo o `ajustes.json` gravado no aparelho para conferir `estudo_visao=violao`, `estudo_afinacao=dadgad`, `estudo_capotraste=0` e `estudo_palhetada=down`; dispositivos virtuais encerrados por `scripts/encerrar-dispositivos.sh` (`adb devices`/`simctl list devices booted` vazios).
- **Suíte/gates:** Flutter **917 verdes (5 pulados)**; `flutter analyze` limpo; `check_arb`, `verificar_l10n`, refs/ADR/docs e `scripts/ci-local.sh` completos verdes.

## Referências

- [ADR-0047](0047-estudo-guiado-controles-compactos.md) · [ADR-0046](0046-estudo-guiado-palhetada-e-afinacoes.md) · [ADR-0045](0045-estudo-guiado-teclado-e-ocultar-desenho.md) · [ADR-0044](0044-estudo-guiado-acorde-diagramas-rolagem-contagem.md)
- [Insight da execução](../insights/2026-12-18-estudo-guiado-preferencias-persistidas.md) · [PENDING](../PENDING.md) · [CONCLUSION](../CONCLUSION.md) · [CHANGELOG](../../CHANGELOG.md)
