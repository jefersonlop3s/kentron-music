# Estudo guiado — preferências persistidas no `ajustes.json`

**Data:** 2026-12-18. **Pedido do dono:** depois de mim propor a persistência como próxima etapa, respondeu **"Sim"**.

## O que entrou

- Novo `apps/kentron_app/lib/src/stage/preferencias_do_estudo.dart`:
  - `PreferenciasDoEstudo { visao, afinacao, capo, padraoDePalhetada }` (com `copyWith`, `afinacaoId` e igualdade);
  - chaves no `ajustes.json`: `estudo_visao` (`violao`/`teclado`/`oculto`), `estudo_afinacao` (id de `kAfinacoes`), `estudo_capotraste` (0–7), `estudo_palhetada` (`down`/`alternate`/`syncopated`);
  - `carregarPreferenciasDoEstudo` valida campo a campo (ausente/inválido/corrompido cai no padrão daquele campo); `salvarPreferenciasDoEstudo` relê e preserva as outras chaves do `ajustes.json`, I/O síncrono, falha de gravação propaga.
- `StudyPage` ganhou `raiz` injetável (os testes usam pasta temporária; produção usa `null` = pasta do app), carrega as preferências no `initState` e passa `raiz` também ao `carregarSistema`. `EstudoGuiado` e `PalhetadaDoEstudo` recebem valores iniciais e callbacks; cada troca grava e, se falhar, mostra `SnackBar` com `studyPrefsSaveFailed` e mantém a escolha na sessão.
- ARB: nova `studyPrefsSaveFailed` em pt/en/es.
- Testes de todos os `StudyPage(...)` agora injetam `raiz` temporária (hermeticidade); o E2E usa raiz temporária e confere o arquivo gravado no aparelho.

## Provas

- `preferencias_do_estudo_test.dart` (**3**): padrões sem arquivo; round-trip preservando `idioma`/`sistema`; inválidos → padrões e JSON corrompido → padrões.
- `study_page_test.dart` (**+3**): carrega prefs salvas (DADGAD 73,416 Hz, capo 3 → formas `A`/`E`, palhetada `Alternado`); muda as quatro opções, grava preservando `idioma` e reabre com elas; falha de gravação mostra a `SnackBar` e não desfaz a escolha.
- **Mutações:** comentar `salvarPreferenciasDoEstudo` reprova o teste de gravação/reabertura; forçar `carregarPreferenciasDoEstudo` a devolver padrões reprova o de carga; trocar a releitura por `json = {}` reprova a preservação. Restaurados, verdes.
- **E2E real:** `integration_test/estudo_guiado_plataforma_test.dart` passou em **Android 16 (API 36, emulador)** e **iOS 27.2 (simulador iPhone 18 Pro)** com ponte Rust e raiz temporária, lendo `ajustes.json` no aparelho (`estudo_visao=violao`, `estudo_afinacao=dadgad`, `estudo_capotraste=0`, `estudo_palhetada=down`). Dispositivos virtuais encerrados (`adb devices`/`simctl booted` vazios).
- **Host:** `flutter analyze` limpo; Flutter **917 verdes (5 pulados)**; `scripts/ci-local.sh` completo verde.

## Limites

- Preferência **global do Estudo**, não por obra/seção.
- Gravação síncrona a cada troca (arquivo pequeno, como os outros ajustes).
- `syncopated` salvo em compasso sem 3/4/6 pulsos cai no primeiro padrão disponível na tela; o valor gravado permanece.
- Valor inválido cai no padrão em silêncio; só falha de gravação é exibida.
- Não medido em aparelho físico; físicos/LAN em N-4/D2.

## Referências

- [ADR-0048](../adr/0048-estudo-guiado-preferencias-persistidas.md) · [ADR-0047](../adr/0047-estudo-guiado-controles-compactos.md) · [ADR-0046](../adr/0046-estudo-guiado-palhetada-e-afinacoes.md) · [PENDING](../PENDING.md) · [CONCLUSION](../CONCLUSION.md) · [CHANGELOG](../../CHANGELOG.md)
