# Ponta a ponta no emulador Android e no simulador iOS (2026-12-14)

**Data:** 2026-12-14. **Pedido do dono:** um teste ponta a ponta com os simuladores e emuladores de iOS e Android. **Aparelhos:** o AVD `kentron` (Android 16, API 36, arm64) e o iPhone 18 Pro (iOS 27.2, arm64), ambos nesta máquina e desligados depois (`scripts/encerrar-dispositivos.sh`; `adb devices` e `simctl list devices booted` vazios). **Nenhum aparelho físico.**

**O que é "ponta a ponta" aqui.** O app real (`lib/main.dart` e o núcleo Rust pela ponte FFI, sem dublê de núcleo) rodando no aparelho virtual, com a suíte `apps/kentron_app/integration_test/`. O **pareamento por QR e Bluetooth da [ADR-0037](../adr/0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md) não tem teste ponta a ponta porque o app não tem esse código**: não há leitor de QR, Bluetooth nem criptografia no app (só o crate do spike, fora do workspace). O que se mediu é o que existe hoje, para que nada dele seja regressão quando o pareamento entrar.

## 1. Resultado por arquivo (`flutter test integration_test/<arquivo> -d <aparelho>`)

| Arquivo | Android 16 arm64 | iOS 27.2 arm64 (simulador) | O que prova |
|---|---|---|---|
| `smoke_plataforma_test` | 1 passou | 1 passou | o app abre e a navegação responde (menu em tela estreita, secundários em Ajustes) |
| `sessao_plataforma_test` | 2 passaram | 2 passaram | pausar, retomar, desligar o sync, reSync e a barra da playlist (dados injetados, sem FFI) |
| `motor_e2e_test` | 4 passaram | 4 passaram | **Dart → FFI → Rust → disco**: o `mir_engine` decodifica e analisa um WAV gerado, em arm64 |
| `links_audio_plataforma_test` | 1 passou | 1 passou | links de áudio (`{audio_*}`, `WOAS`/`WOAF` do ID3) pelo núcleo real |
| `agenda_escala_plataforma_test` | 1 passou | 1 passou | escala por música gravada e relida da agenda real |
| `estudo_audio_plataforma_test` | 1 passou | 1 passou | o player real (`just_audio`) toca e a posição anda: **1505 ms** no Android, **1500 ms** no iOS |
| `mesh_multicast_test` | 1 passou | 1 passou | transporte UDP multicast real, os dois soquetes no mesmo aparelho: o líder publica, o seguidor aplica e devolve o ACK (ver 3); **também passa no macOS e no Windows**, sem pulo |
| `memoria_ios_test` | não se aplica | **reprovou, corrigido** (ver 2) | a guarda de memória do iOS |

Total sem a memória: **11 testes passam em cada plataforma** (os 10 da primeira rodada mais o multicast, que o `skip` escondia), nenhum reprova. Antes, a página inicial do app foi aberta em cada aparelho com `flutter run` (modo debug): a primeira tela (boas-vindas e "Import audio") aparece igual nos dois. Não se percorreu a importação pela interface (o seletor de arquivos do sistema não foi conduzido); o caminho de importação e análise está coberto pelo `motor_e2e_test`.

## 2. Achado: o teste de memória do iOS nunca poderia passar no simulador

`memoria_ios_test` exigia que `os_proc_available_memory()` devolvesse um número, e dizia rodar "em qualquer simulador/aparelho". No iOS 27.2 devolveu `null`. **Hipótese:** a API responde `0` no simulador, e a ponte (`(bytes > 0).then_some(...)`) converte `0` em `None`. **Teste que a refutaria:** um programa C puro, sem o app, compilado para o simulador e executado com `xcrun simctl spawn`. Resultado: `os_proc_available_memory=0`. A hipótese ficou de pé (o resultado seria positivo se a ponte fosse o defeito).

Quando o teste foi escrito (2026-12-01) o app nem abria o núcleo no simulador, então a premissa nunca foi exercitada. A correção deste dia:
- no simulador, `--dart-define=IOS_SIMULADOR=true` pede o ramo que confere o que o simulador faz de fato (`disponivelBytes` nulo, `pode` verdadeiro, sem `motivo`);
- sem o `define`, o teste é o **estrito, o do aparelho**: exige um número positivo e o veredito coerente com o requisito de 4 GiB;
- a variável de ambiente não serve de gatilho: medido, `Platform.environment` vem **vazio** no app de teste do simulador (a primeira versão da correção, por `SIMULATOR_DEVICE_NAME`, reprovou por isso);
- provado nos dois sentidos no simulador: com o `define`, passa; sem ele, reprova com "os_proc_available_memory devia responder no aparelho iOS".

**O que isso não prova:** que a API devolve um número num iPhone. O ramo estrito **ainda não rodou em aparelho físico**; a guarda de memória do iOS segue sem prova de aparelho.

## 3. A sessão ao vivo (multicast) roda nos dois, mas não entre os dois

O `mesh_multicast_test` tinha `skip: true` fixo, com o motivo de 2026-12-11: o ambiente do agente não alcançava a LAN. Sem o `skip`, no simulador iOS e no emulador Android, **passou nas duas**: o líder publicou, o seguidor aplicou o estado `s1` e devolveu o ACK (`emSync=1`), e a posição andou para `indice=1` depois de `proxima()`. É o transporte UDP multicast real (`TransporteMulticast`), mas com **os dois soquetes no mesmo processo, no mesmo aparelho virtual**. Isso **não** prova duas máquinas. O emulador Android roda atrás de uma rede virtual própria (NAT) e, segundo o comentário do próprio teste, pode bloquear multicast (**não medido aqui**); o app só tem o transporte multicast e broadcast, e o unicast (F5.14) não existe, então não montei um líder num aparelho e um seguidor no outro. **Decisão do dono (2026-12-14): sem pulo em plataforma nenhuma, nem macOS nem Windows** (primeiro se tirou o `skip` só dos móveis, depois dos desktops). O teste não tem mais `skip`, e a falha num ambiente sem rota de multicast deve aparecer, não ficar escondida. **Provas:**
- **Android 16 e iOS 27.2** (aparelhos virtuais): passa.
- **macOS** (o Mac do dono, rodado do shell do agente): passa, com `emSync=1` e `indice=1`. O motivo do `skip` de 2026-12-11 (o agente sem rota até a LAN) não se aplica a este teste, que só usa dois soquetes do próprio host; **a causa da falha de 2026-12-11 continua desconhecida**.
- **Windows 11** (a VM, Flutter 3.50.1 e Rust 1.97.1, `flutter test -d windows` numa sessão SSH): passa, com `emSync=1` e `indice=1`; a primeira execução compilou o app em 234,8 s e o teste levou 1 s. Copiei o código do commit `6e49c9b` (mais o `pubspec.lock` e os arquivos de l10n gerados, que o git ignora) para `C:\kentron-e2e` e **apaguei tudo ao fim** (2,5 GB); `C:\kentron` e `C:\kentron-build`, de builds anteriores, ficaram intactos.
- **Reprova se o ACK quebra:** removendo o envio do ACK do seguidor em `sessao_mesh.dart` (restaurado depois, sem diferença no git), o teste reprova no Android e no iOS com "ACK voltou" (esperado ≥ 1, recebido 0). Não repeti a mutação no macOS nem no Windows: o código do ACK é Dart, o mesmo nas quatro plataformas.

## 4. Não coberto

- Pareamento por QR, Bluetooth e sessão cifrada: **não existem no app**.
- Dois aparelhos conversando (unicast, multicast ou Bluetooth), Wi-Fi com isolamento de clientes.
- iPhone e Android **físicos**: câmera, Bluetooth, permissões em tempo de execução, desempenho, memória real, bateria.
- Android abaixo da API 36 (o emulador disponível é o 16) e iOS abaixo do 27.2.
- Importação de áudio pelo seletor de arquivos do sistema e a separação de stems (modelo de ~136 MB).
- Aparência (o que se viu foi só a primeira tela de cada app).

## Encaminhamento

- O medido para a ADR-0035 continua sendo a **LAN real com dois aparelhos** (F5.7): o `mesh_multicast_test` nos móveis prova o transporte e o protocolo dentro de um aparelho, não a rede entre dois. **Atualização do mesmo dia:** a LAN real com o app nas duas pontas (Mac × VM Windows 11) foi medida, [aqui](2026-12-14-sessao-ao-vivo-com-o-app-nas-duas-pontas.md); os celulares seguem sem medição.
- A guarda de memória do iOS e o Bluetooth continuam à espera de aparelho físico (a D2 do ROADMAP).
