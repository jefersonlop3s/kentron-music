# ADR-0021 · Estágios de entrega: build de desenvolvimento, alpha e release

- **Status:** aceito (2026-11-29)
- **Decisão do dono:** *"não lançamos nenhuma release até ter o produto funcional em nossos testes"*; o alpha é instalável, mas **não é release**. **Portão/escopo do alpha da banda:** [ADR-0070](0070-portao-e-escopo-do-alpha-da-banda.md) (2026-12-24) — ensaio assistido com a banda em LAN real; cifra+tom; projeção Holyrics/OBS fora; Bluetooth fora do alpha.

## Contexto

O vocabulário do projeto confundia três coisas diferentes: o **build que o desenvolvedor instala por `adb`**, o **pacote que o dono e a banda usam para testar** e a **release pública**. A confusão apareceu medida:

- A ADR-0009 chama o ensaio assistido de **alpha** (R1-C) e a ADR-0010 chama o piloto automatizado de **portão de release** (R1-D). O `CHANGELOG.md` registra *"R1 completa"* e o `ROADMAP` marca R1-C como `[x]`, mas **nenhum alpha foi executado** e o app **não tem pacote instalável que abra**.
- O `v0.0.0` nos dois manifestos não distingue build de desenvolvimento de alpha nem de release.
- O pacote Android está quebrado em três pontos: o build com todos os ABIs falha porque o `ort` não tem binário para `armeabi-v7a`; o app não abre porque `libkentron_ffi.so` depende de `libc++_shared.so`, que não é empacotada; e a persistência usa `Platform.environment['HOME'] ?? '/tmp'`, que não existe no Android e gera `Permission denied`.

Sem estágios nomeados, o pacote consertado vira "release" por acidente, e a release deixa de significar o que a ADR-0002/ADR-0010 definem.

## Decisão

1. **Três estágios, com portões distintos:**

| Estágio | O que é | Versão | Portão | Distribuição |
|---|---|---|---|---|
| **Build de desenvolvimento** | instalação por `adb`/`flutter run`; sem promessa de estabilidade | `0.0.0-dev` | nenhum | só o desenvolvedor |
| **Alpha** | pacote instalável para o dono e a banda testarem; **não é release** | `0.1.0-alpha.N` | R1-C (ensaio assistido) + R1-D (piloto automatizado) | testadores nomeados |
| **Release** | distribuição pública | `1.0.0` | R1-D + uso ao vivo depois (ADR-0010) | pública |

2. **O `v0.1.0` do item 1 é o alpha**, não a release. O item 1 entrega o pacote instalável com a versão `0.1.0-alpha.1`; a release só existe depois do R1-D.

3. **ABI única:**
   - Android: **`arm64-v8a`** apenas. `armeabi-v7a` **nunca** entra: aparelhos 32-bit-only são de ~2016/2017 para trás (Android 10 exige 64 bits; o Google Play exige 64 bits desde ago/2019), e esses aparelhos não têm capacidade para ASR/MIR/inferência. A exceção "modo repertório pronto" fica registrada: se um dia for demandada, ela reabre com build `v7a` **sem** as libs de inferência.
   - Apple: **`arm64`** (iOS dispositivo, simulador Apple Silicon, macOS). `x86_64` Apple sai.
   - O `rust-toolchain.toml` (raiz e `crates/kentron_ffi`) lista só os alvos `aarch64-apple-darwin`, `aarch64-apple-ios`, `aarch64-apple-ios-sim` e `aarch64-linux-android`.

4. **Consequências técnicas do pacote:**
   - `libc++_shared.so` é copiada do NDK para o `jniLibs` do APK (o Gradle registra a tarefa `copiarLibCppShared`); sem ela o `dlopen` falha.
   - A persistência usa `path_provider` (`getApplicationDocumentsDirectory`), não `HOME`/`/tmp`.
   - O gate do app **não é build release**: `flutter analyze` + `flutter test` + build **debug** `arm64`, escopado a `apps/**`/`crates/**`; a versão é conferida nos dois manifestos.

5. **A release não muda de portão:** continua sendo o R1-D da ADR-0010 (piloto automatizado em ambiente controlado), com o uso ao vivo depois. O que muda é o nome do que vem antes: alpha instalável, não release.

## Consequências

- **Ganho:** o dono e a banda testam um pacote instalável sem que isso seja uma release; a release deixa de ser um acidente de build; o gate do app passa a ver o defeito que a `main` não viu.
- **Custo:** o alpha depende de um ensaio do dono (ADR-0009) e de um pacote que ainda não existe; o `v7a` fica de fora por decisão, não por esquecimento.
- **Risco assumido:** o alpha em ensaio não substitui evidência de culto; a release continua dependendo do R1-D.
- **Dívida:** o `CHANGELOG.md` e o `ROADMAP` precisam parar de dizer "R1 completa" e de marcar R1-C como concluída; o `PENDING` precisa reclassificar o bloco "R0".

## Referências

- [ADR-0002](0002-primeira-release-cifra-e-projecao.md) — portão de release da R1.
- [ADR-0009](0009-portao-inicial-da-r1-alpha-antes-do-piloto.md) — R1-C, alpha assistido.
- [ADR-0010](0010-piloto-automatizado-antes-do-uso-ao-vivo.md) — R1-D, piloto automatizado.
- [ADR-0018](0018-presenca-web-do-produto.md) — presença web (frente separada).
- [ROADMAP](../ROADMAP.md) — sequência R1-C/R1-D.
- [PENDING](../PENDING.md) — pacote Android, persistência e registros.
- [E-011 — Prontidão de entrega](../epics/E-011-prontidao-de-entrega-conformidade-e-registro.md) — vínculo criado na triagem do PENDING de 2026-12-19.
