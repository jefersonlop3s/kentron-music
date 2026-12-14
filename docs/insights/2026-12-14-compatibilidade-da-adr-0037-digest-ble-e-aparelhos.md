# Compatibilidade da ADR-0037 com o que já existe: digest, pacotes de BLE e aparelhos declarados

**Data:** 2026-12-14. **Escopo:** três perguntas do dono, depois do [spike S8](2026-12-14-spike-s8-cripto-e-rede.md). (1) As bibliotecas de criptografia da [ADR-0037](../adr/0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md) convivem com o `sha2 0.10` e o resto do workspace sem regressão? (2) Os pacotes Flutter do pareamento (BLE, câmera/QR, cofre de chaves) cabem nos pisos de aparelho que o produto declara? (3) A falha de rota de 2026-12-11 até a VM Windows reproduz num terminal real?

**Método.** As medições de 1 e 2 rodaram em **cópias** do repositório no scratchpad da sessão (`git archive` do `HEAD` `1b49bcf`): a cópia **base** é o `HEAD`; a cópia **depois** acrescenta o crate `kentron_banda` (o código do spike S8 como membro do workspace, ligado ao `kentron_ffi`) e, no app, `bluetooth_low_energy` 6.2.1, `mobile_scanner` 7.5.1, `qr_flutter` 4.1.0 e `flutter_secure_storage` 11.2.0. Nenhuma dessas cópias entra no repositório. A única mudança de código que saiu da análise é a correção do iOS de aparelho (item 6, `6486fce`). A rota (item 7) rodou no terminal real do dono, com as ferramentas em [`tools/spikes/s8-rede`](../../tools/spikes/s8-rede).

**Não medido (exige aparelho físico):** qualquer comportamento de BLE; unicast entre celulares e Wi-Fi com isolamento; a execução do app em iPhone ou Android reais; tempo de handshake em celular; Android abaixo da API 36. Os itens que dependem disso estão marcados como **lidos do código** ou **não provados**.

## Aparelhos que o produto declara (do código, 2026-12-14)

| Alvo | Piso e arquitetura | Onde está |
|---|---|---|
| Android | `minSdk` **24** (Android 7.0), só **arm64-v8a**; `targetSdk` 36 | `apps/kentron_app/android/app/build.gradle.kts` (`flutter.minSdkVersion` = 24 no Flutter 3.50.1; `abiFilters`); o `aapt2` do APK medido confirma `minSdkVersion:'24'` |
| iOS | **15.0**, arm64 (aparelho e simulador); o simulador Intel fica fora, porque o `ort-sys` não publica binário `x86_64-apple-ios` | `ios/Runner.xcodeproj/project.pbxproj` (3 ocorrências de `IPHONEOS_DEPLOYMENT_TARGET = 15.0`); [gap fechado](../gaps/2026-12-01-framework-native-assets-invalido.md) |
| macOS | arm64 (desktop do desenvolvimento) | fora do pareamento da banda |

Provado até hoje em aparelho (de [`PENDING.md`](../PENDING.md)): Android 16 arm64 e simulador iOS 27.2. Nada abaixo de Android 16 e nenhum iPhone físico.

## 1. `digest`: nenhuma regressão encontrada (medido na cópia do workspace real)

- **O `Cargo.lock` não mexeu em nada que já existia.** Antes: 180 pacotes; depois: 239. Os 180 pares (nome, versão) da base **continuam todos** no lock novo: **0** mudou de versão e **0** saiu. Os 59 novos são os da cripto e, na maior parte, só constam do lock: a árvore realmente compilada para `aarch64-apple-ios`, `aarch64-linux-android` e `aarch64-apple-darwin` tem **22** crates (contando o próprio `kentron_banda`; 27 no Windows). `ring`, `p256`, `blake3`, `sha2 0.11` e `getrandom 0.2` estão no lock porque são dependências opcionais do `snow`, e **não** são compilados com as features escolhidas (`cargo tree --target …` não os lista em nenhum dos cinco alvos).
- **Onde o `sha2 0.10` é usado:** em dois arquivos, `mir_engine/src/hash.rs` e `kentron_ffi/src/backup.rs`, sempre como `format!("{:x}", hasher.finalize())`. É a identidade de conteúdo (chave de cache, manifesto, integridade de backup). `kentron_banda` **não importa** `sha2` nem `digest` (`grep` vazio); a cripto só troca `&[u8]`, `Vec<u8>` e tipos próprios, então as duas versões nunca trocam tipos.
- **Duplicatas que vão para o binário:** `digest` 0.10.7 + 0.11.3, `block-buffer` 0.10.4 + 0.12.2 e `crypto-common` 0.1.7 + 0.2.2. `cpufeatures` também duplica no lock (0.2.17 + 0.3.2), mas o 0.3.2 só entra em alvos x86 (3 ocorrências em `x86_64-unknown-linux-gnu`, 0 em `aarch64-linux-android`); nos alvos arm64 fica só o 0.2.17. O `md-5` (que usa `digest` 0.10) vem do `flutter_rust_bridge_macros`, um proc-macro que roda na compilação.
- **Os testes que já existiam passam iguais:** `cargo test --workspace --locked --no-fail-fast`: base **571** passaram, 0 falharam, 5 ignorados; depois **581**, 0 falharam, os mesmos 5 ignorados. Por nome de teste: **576** nomes na base, **nenhum sumiu e nenhum mudou de resultado**; os **10** novos são os da cripto. O teste do sha256 de conteúdo conhecido (`hash_de_conteudo_conhecido`) passa nos dois.
- **Gates do projeto:** `cargo deny --workspace check` com o `deny.toml` do projeto: `advisories ok, bans ok, licenses ok, sources ok` nas duas cópias. Avisos de duplicata: base `bitflags`, `hashbrown`, `syn`; depois, esses três **mais** `block-buffer`, `cpufeatures`, `crypto-common` e `digest` (`multiple-versions = "warn"`, não bloqueia). `cargo clippy -p kentron_banda --all-targets -- -D warnings` e `cargo fmt --check` limpos no crate novo, com os lints do workspace (`unsafe_code = "forbid"`).
- **O que refuta "sem regressão" e não apareceu:** o lock mexer em versão existente, um teste existente mudar de resultado, ou a cripto ter de importar tipos do `digest` 0.10. Nenhum ocorreu.

**Limite:** a cópia usou o código do spike, não a implementação real (F5.12). O que fica garantido é o que a **dependência** faz ao workspace; a implementação deve manter a regra "a API pública do crate não expõe tipos de `snow`, `digest` nem `chacha20poly1305`".

## 2. Pacotes Flutter × pisos de aparelho

| Pacote | Versão | Licença | Android (piso do pacote) | iOS (piso do pacote) | Observações |
|---|---|---|---|---|---|
| `bluetooth_low_energy` (+ `_android`, `_darwin`) | 6.2.1 | MIT | `minSdk` 24, `compileSdk` 36 | 13.0 (podspec e Package.swift) | manifesto próprio **sem permissões**; Dart `^3.9.2` |
| `mobile_scanner` | 7.5.1 | BSD-3 | `minSdk` 23 | 12.0 (Vision da Apple) | ML Kit empacotado no Android; o merge adiciona `CAMERA` |
| `qr_flutter` (+ `qr`) | 4.1.0 | BSD-3 | Dart puro | Dart puro | última publicação 2023-05; compila e passa nos builds |
| `flutter_secure_storage` (+ `_darwin`) | 11.2.0 | BSD-3 | `minSdk` 24 | 13.0 | cofre do Keystore/Keychain |

Todos os pisos dos pacotes estão **abaixo ou iguais** aos do produto (Android 24, iOS 15.0): nenhum eleva o piso. O `pub` resolveu com os 4 pacotes e o `pubspec.lock` real do desenvolvedor: 104 → 122 pacotes, **0** versões existentes mudaram. Licenças das dependências novas: todas MIT/BSD-3, **exceto** `bluez` 0.8.3 e `dbus` 0.7.15 (**MPL-2.0**), que o `bluetooth_low_energy_linux` puxa; elas entram só na plataforma Linux (`.flutter-plugins-dependencies`: Android e iOS listam apenas `_android`/`_darwin`), então **não** vão no APK nem no IPA. O MPL-2.0 já é aceito pela [ADR-0001](../adr/0001-licenca-apache-2-0.md) como dependência sem modificação; só entra em `THIRD_PARTY_NOTICES.md` se um dia houver build Linux. O `web/` do app continua listando `mobile_scanner` e `flutter_secure_storage_web`: o `bluetooth_low_energy` **não** tem implementação web, então o uso dele precisa de guarda de plataforma (e o E2E web não pode chamar o BLE).

## 3. Os builds reais com tudo junto

| Medida | Base | Depois | Diferença |
|---|---|---|---|
| APK `release`, arm64 (`flutter build apk --release --target-platform android-arm64`) | 49.443.087 B | 56.691.966 B | **+7,2 MB** |
| `libkentron_ffi.so` (Android arm64) | 25.984.392 B | 26.094.024 B | **+109.632 B** (+107 KB) |
| `kentron_ffi` (iOS arm64, framework) | 23.865.680 B | 23.981.568 B | **+115.888 B** (+113 KB) |
| `Runner.app` iOS, aparelho, sem assinatura | 53,6 MB | 54,7 MB | +1,1 MB |

- **A cripto cabe no pacote:** ≈ +110 KB nos dois sistemas, no `kentron_ffi` **real**, batendo com o +99/+110 KB que o spike mediu num `cdylib` de teste. O símbolo da sonda de medição está exportado nos dois binários (`nm`), ou seja, a cripto foi de fato ligada.
- **O custo grande do APK é a leitura de QR:** o `mobile_scanner` empacota o ML Kit por padrão (`libbarhopper_v3.so` 4,9 MB, mais `libimage_processing_util_jni.so` e `libsurface_util_jni.so`). A alternativa documentada pelo pacote é a versão **não empacotada** (≈ 600 KB, baixada pelo Google Play Services), que **não funciona em aparelho sem Play Services**. A diferença de +7,2 MB não foi decomposta por pacote; o que foi medido é a lista de `.so`.
- **Manifesto Android depois do merge:** `minSdkVersion` 24; a única permissão nova é `CAMERA` (do `mobile_scanner`). O `bluetooth_low_energy` **não** declara nenhuma: o app precisa declarar as de BLE.
- **Info.plist do iOS:** hoje só tem `MinimumOSVersion = 15.0`. **Faltam** `NSCameraUsageDescription`, `NSBluetoothAlwaysUsageDescription` e `NSLocalNetworkUsageDescription`; sem as duas primeiras o iOS encerra o app no primeiro uso da câmera ou do BLE. (Os textos são de implementação; as chaves de uso são localizadas por `InfoPlist.strings`, e a regra do projeto de nascer em ARB vale para as telas.)
- O iOS de aparelho **só compila** depois da correção do item 6; no `HEAD` ele não linkava.

## 4. A cripto roda em ARM de verdade (emulador e simulador, não celular)

Os 10 testes do spike, compilados em `release` para o alvo e executados dentro do sistema:

| Ambiente | Resultado |
|---|---|
| Emulador Android 16 (API 36), arm64, AVD `kentron` | **10/10** |
| O mesmo, com o `getrandom` forçado a usar o `/dev/urandom` (`--cfg getrandom_test_linux_fallback`) | **10/10** |
| Simulador iPhone 18 Pro, iOS 27.2, arm64 | **10/10** |

**Provas no sentido negativo.** (a) Com a trava `getrandom_test_linux_without_fallback` e **sem** forçar o fallback: 10/10, ou seja, na API 36 o RNG usa a chamada nativa. (b) Com a trava **e** o fallback forçado: pânico (`Fallback is triggered with enabled getrandom_test_linux_without_fallback`), ou seja, o binário "fallback" **de fato** entra no caminho do `/dev/urandom`. O RNG é o ponto delicado em `minSdk` 24: o `getrandom` 0.4.3 procura `getrandom` na libc por `dlsym` e cai no `/dev/urandom` se não achar (`linux_android_with_fallback.rs`); segundo a documentação do NDK, a libc só tem `getrandom` a partir da API 28 (**não medido** aqui: não há imagem antiga).

**Limites.** Emulador e simulador usam o hardware do Mac: servem para provar que o código **executa** em arm64 no ambiente de cada sistema, não para medir tempo nem para provar a API 24 a 27 (o caminho `dlsym` ausente foi **forçado** pelo cfg, não observado numa imagem antiga: só existe imagem arm64 da API 36). Tempo de handshake em celular: **não medido**.

## 5. BLE: o que o código do pacote diz (lido, **não executado**)

Lido dos fontes do `bluetooth_low_energy_android` 6.2.1 e do README do pacote:

- **Permissões pedidas em tempo de execução (`authorize`, só Android).** A partir do Android 12 (API 31): central pede `BLUETOOTH_SCAN` + `BLUETOOTH_CONNECT`; periférico pede `BLUETOOTH_ADVERTISE` + `BLUETOOTH_CONNECT`. **Abaixo do Android 12 (API 24 a 30), central e periférico pedem `ACCESS_COARSE_LOCATION` + `ACCESS_FINE_LOCATION`**, mesmo o periférico, que não usa localização. Consequência: quem tem Android 7 a 11 recebe um pedido de **localização** para parear por Bluetooth. A documentação do Android ainda diz que, nessas versões, o resultado da busca depende de o serviço de localização do aparelho estar ligado (**não medido**).
- **Suporte a anunciar:** o plugin devolve `UNSUPPORTED` se o aparelho não tem BLE ou `isMultipleAdvertisementSupported` é falso. Um aparelho assim **não pode ser o host por Bluetooth**; o pareamento dele tem de seguir só pelo Wi-Fi (a ADR-0037 já prevê o QR com dicas de rota). A UI precisa esconder o Bluetooth e dizer por quê, em vez de falhar no meio.
- **Periférico no iOS** (tabela do README): sem `connectionStateChanged`, sem `getCentral`/`disconnect`, sem eventos de descritor. O host iPhone **não vê** quando o músico se conecta ou cai e **não consegue derrubar** a conexão; o protocolo não pode depender de evento de conexão, só de mensagens e prazos da própria aplicação. O anúncio no iOS leva só **nome** e **UUID de serviço** (o desenho da ADR já é assim); segundo a documentação da Apple, o nome não é anunciado com o app em segundo plano (**não medido**), então o pareamento deve exigir o app aberto no host.
- **MTU:** `requestMTU` e `mtuChanged` existem só no Android; `getMaximumWriteLength` existe nos dois. A fragmentação do GATT tem de usar o segundo.
- **Papel do periférico por plataforma:** Android, iOS, macOS e Windows têm; **só o Linux não tem** (resposta ao "conferir quais" do S8).
- **Manutenção:** um mantenedor, última publicação em 2026-01-17 (11 meses antes de hoje). O pacote declara `compileSdk` 36, Gradle Android 8.9.1 e Kotlin 2.1.0 e **compilou** no app (item 3). Mitigação: fixar `6.2.1` exato; `universal_ble` fica como reserva se o S7 reprovar.

## 6. Achado no caminho: o app de aparelho iOS não linkava (corrigido em `6486fce`)

`flutter build ios --release --no-codesign` **reprovava no `HEAD`**, em três contextos: a cópia limpa, este checkout e o `cargo build` direto. Causa medida: o hook de build não repassa o piso do iOS ao cargo, que usa o padrão do alvo (iOS 10.0); aí `___chkstk_darwin` (da libSystem do iOS 13+) fica **indefinido** nos objetos do ONNX Runtime, compilados para iOS 15.1. O simulador arm64 já linkava sem a variável (medido também hoje: `cargo build` do `HEAD` para `aarch64-apple-ios-sim`, sem ela, passa), e a prova de 2026-12-02 foi toda em simulador, então ninguém tinha visto. Com `IPHONEOS_DEPLOYMENT_TARGET=15.0` o `Runner.app` de aparelho compila (53,6 MB) e o alvo `aarch64-apple-ios-sim` continua linkando. A correção passa a variável no hook e um teste (`hook_ios_test.dart`) trava a igualdade com o piso do projeto Xcode; provado nos dois sentidos com duas mutações. **Não provado:** execução em iPhone físico, assinatura e instalação.

## 7. A rota até a VM Windows, num terminal real

O dono avisou que a rota existe a partir do sistema dele e não da sandbox do agente; o teste rodou no **painel de terminal** do app (shell de login do dono, fora da sandbox), de `192.168.6.130` (interface `en0`) para `192.168.6.240:40485`, com a escuta na VM via `ssh windows11` ([`escuta_udp.ps1`](../../tools/spikes/s8-rede/escuta_udp.ps1)) e o envio por [`sonda_udp.py`](../../tools/spikes/s8-rede/sonda_udp.py).

| Variante (3 envios cada) | `sendto` sem erro | Chegaram à VM |
|---|---|---|
| unicast simples | 3/3 | 3/3 |
| unicast com `connect()` | 3/3 | 3/3 |
| unicast preso ao IP local (`bind`) | 3/3 | 3/3 |
| unicast preso à interface (`IP_BOUND_IF`) | 3/3 | 3/3 |
| broadcast `192.168.6.255` | 3/3 | 3/3 |
| multicast `239.255.42.99` | 3/3 | 3/3 |
| TCP 22 (conexão) | 3/3 | n/a |

**18 de 18 datagramas chegaram, inclusive unicast e multicast.** `ping` 2/2 (6,4 a 10,2 ms). A falha de 2026-12-11 (`No route to host` no unicast e no multicast, com o broadcast funcionando) **não reproduziu hoje**.

- **O que isto prova:** nesta máquina, hoje, com esta rede e esta VM, o unicast UDP do Mac à VM funciona, com o `sendto` sem erro **e** o datagrama entregue (a escuta é a prova da entrega).
- **O que isto não prova:** a causa de 2026-12-11. Hipóteses que seguem **não testadas**: a permissão de **Rede local** do macOS para o app responsável pelo processo naquele momento (desta vez o processo é filho do aplicativo que hospeda o painel de terminal, via `zsh`, e a conexão TCP local funcionou); estado transitório de ARP/rota; a rede. Para refutar a primeira seria preciso repetir com e sem a permissão, o que não foi feito. A sonda continua em `tools/spikes/s8-rede`, para repetir **no Terminal.app do dono** (outro processo responsável) ou quando a falha reaparecer, com os dois lados e o `route -n get` registrados.
- **Descarte:** a primeira tentativa de escuta (`ssh … powershell -Command - < arquivo`) terminou sem o rodapé: o PowerShell em modo `stdin` não é confiável para um laço. A versão com `-EncodedCommand` foi a que valeu. Os resultados acima são só os dessa.
- **Para a ADR-0037:** o desenho com unicast depois do pareamento ganha **uma** evidência positiva, só de Mac para uma VM. Celular para celular e AP com isolamento continuam **sem medida**. A implementação deve tratar `EHOSTUNREACH` no `sendto` como erro **visível** (a tela diz "sem rota; confira a permissão de Rede local e a rede"), não como queda silenciosa.

## Alternativas e crítica

- **Trocar o `sha2` do projeto de 0.10 para 0.11 para eliminar as duplicatas (experimento, não adotado).** Numa terceira cópia, `sha2 = "0.11"` em `mir_engine` e `kentron_ffi` **não compila**: a saída de `finalize()` deixou de implementar `LowerHex`, e os cinco pontos de `{:x}` (2 em `hash.rs`, 3 em `backup.rs`) quebram. Conserto é mecânico (codificar os bytes em hex), mas mexe na identidade de conteúdo e na integridade de backup, que precisam sair **idênticas**. Ganho: some o duplicado de `digest`/`block-buffer`/`crypto-common` nos binários móveis; **não** some do lock (o `md-5` do proc-macro segue em 0.10) nem do aviso do `deny`. O ganho de tamanho **não foi medido**. Decisão recomendada: **não agora**; é uma troca à parte, com os vetores de sha256 e os testes de backup como guarda.
- **Aceitar as duplicatas (proposto).** Custo medido: +3 pares de crates pequenos, quatro avisos de `deny` e ≈ +110 KB. O que refutaria: um teste existente mudar de resultado, o lock mexer em versão, ou o tamanho passar do medido. Nenhum ocorreu.
- **Fixar o formato de fio.** Dois aparelhos com versões diferentes do app precisam conversar. A ADR já põe `version` no QR; falta um **teste de resposta conhecida** (chave, nonce e cabeçalho fixos, cifrado esperado em hex) na implementação, para que um `cargo update` de `chacha20poly1305`/`snow` nunca mude o fio em silêncio. Isto é requisito da F5.12, não decisão nova.

## Encaminhamento

- **O que está provado agora:** a cripto não regride o workspace; cabe no pacote (≈ +110 KB); roda em arm64 no Android 16 (emulador) e no iOS 27.2 (simulador), incluindo o caminho do RNG de `minSdk` 24 forçado; os pacotes de BLE, QR e cofre resolvem e compilam no app real com o piso declarado; o iOS de aparelho passou a compilar; o unicast Mac → VM funciona hoje.
- **Refinamentos que entram na implementação** (nenhuma decisão aceita da ADR muda): (1) Android 7 a 11 pede **localização** para o Bluetooth; declarar as permissões herdadas com `maxSdkVersion="30"`, `BLUETOOTH_SCAN` com `neverForLocation`, e `uses-feature bluetooth_le required="false"` para não excluir aparelhos na loja; tratar a recusa com mensagem e saída pelo Wi-Fi. (2) Esconder o Bluetooth de host quando o plugin devolve `UNSUPPORTED`. (3) Host iPhone: prazos de aplicação, sem depender de evento de conexão. (4) `Info.plist` com as três chaves de uso, localizadas. (5) Teste de resposta conhecida do fio. (6) Guarda de plataforma para o BLE no web. (7) Decidir o ML Kit empacotado ou não (+7,2 MB no APK contra exigir Play Services): decisão do dono, com o custo acima.
- **Segue aberto, e só aparelho fecha:** BLE de fato (S7, [roteiro](../runbooks/2026-12-14-spike-s7-bluetooth.md)); unicast entre celulares e com isolamento; a cripto em celular real (tempo, Android 7 a 15); instalar e abrir o app em iPhone físico; a causa da falha de 2026-12-11.
- **Insight não decide:** a escolha final dos pacotes é da implementação (F5.11 a F5.14); o `bluetooth_low_energy` segue como o candidato principal, com o S7 como prova.
