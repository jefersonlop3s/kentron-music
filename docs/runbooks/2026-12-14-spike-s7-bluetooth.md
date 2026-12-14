# Spike S7 — Bluetooth para descoberta e pareamento da banda

> **Roteiro NÃO executado.** Escrito em 2026-12-14, sem aparelho: nesta máquina o `flutter devices` lista só o macOS, nenhum Android está conectado e nenhum simulador está ligado — e emulador e simulador **não fazem Bluetooth**. Os comandos e critérios abaixo **não foram testados**; o que foi medido sem aparelho está no [S8](../insights/2026-12-14-spike-s8-cripto-e-rede.md). Este documento existe para o S7 começar assim que houver aparelho.

**Origem:** [ADR-0037](../adr/0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md), decisão 8 (Bluetooth só para descoberta e pareamento) e "Validação exigida". **Subtarefa:** [E-006 · F5.13](../epics/E-006-palco-conectado.md).

## 1. O que o spike decide

Uma pergunta, com resposta sim ou não por combinação de aparelhos: **o host consegue anunciar um serviço e receber o handshake Noise `XK` (3 mensagens, 79 + 48 + 64 = 191 B) de um músico, por GATT, em aparelho real?**

- **Sim nas quatro combinações** → a F5.13 segue como está.
- **Não em alguma** → o Bluetooth sai do alpha **naquela combinação** (o pareamento fica só por Wi-Fi) e o motivo vai para a ADR-0037. Corte de escopo é decisão do dono.

## 2. Pré-condições (as do dono)

| Preciso | Para quê |
|---|---|
| **2 Android** reais (Android 12 ou mais novo, de preferência um 13+) | Android × Android e o papel de host Android |
| **2 iPhone** reais | iOS × iOS |
| **1 Android + 1 iPhone** (saem dos de cima) | as duas combinações mistas, trocando quem é o host |
| Conta de desenvolvedor Apple do dono | assinar o app de teste para aparelho; **o simulador não serve** |
| Cabo, depuração USB no Android, Bluetooth ligado, **Wi-Fi desligado** nos dois | provar que o pareamento não depende de Wi-Fi |

**Mínimo útil:** 1 Android + 1 iPhone cobrem as duas combinações mistas; as duas iguais pedem um segundo aparelho do mesmo sistema. Isto é o que a decisão **D2 · aparelhos** do [ROADMAP](../ROADMAP.md) já pergunta.

## 3. O app de teste (a escrever; não está no repositório)

Um app Flutter mínimo **fora do `apps/kentron_app`** (num diretório descartável), com duas telas: **Host** e **Músico**. Pacotes candidatos, todos com licença permissiva (metadados do pub.dev em 2026-12-14; **nenhum provado em aparelho**):

1. `bluetooth_low_energy` 6.2.1 (MIT): central **e** periférico no mesmo pacote. **Começar por ele** (o dono considerou a escolha boa em 2026-12-14; o S7 é que a prova). Já se sabe, pelo [insight de compatibilidade](../insights/2026-12-14-compatibilidade-da-adr-0037-digest-ble-e-aparelhos.md), que ele resolve e **compila** no app real com `minSdk` 24 e iOS 15.0.
2. `universal_ble` 3.4.2 (BSD-3-Clause): central e modo periférico. Plano B.
3. **Não usar** `flutter_blue_plus`: a licença exige licença comercial para organização com fins lucrativos e o pacote é só central.

**Protocolo do teste** (descartável; o definitivo é da F5.13):

- UUID de serviço de 128 bits gerado com `uuidgen` e anotado no relatório; **duas** características: **escrita** (músico → host) e **notificação** (host → músico).
- **Fragmentação:** cada fragmento leva 2 bytes de cabeçalho (índice e "último") + dados até `MTU − 3 − 2`. Registrar o **MTU negociado** de cada par.
- **Carga:** as três mensagens do XK do spike S8 (79, 48 e 64 B), geradas por `tools/spikes/s8-cripto` (`cargo test --release -- --nocapture tamanhos_na_rede` as imprime), ou um preenchimento do mesmo tamanho se a ponte ainda não existir. O teste mede **transporte**; a criptografia já foi coberta no S8.
- **Anúncio:** só o UUID de serviço (o iOS limita o anúncio ao nome local e ao UUID; no Android um nome longo estoura o anúncio, então **não anunciar nome**).

**Permissões do app de teste** (nomes da ADR-0037, decisão 9; **a conferir** na documentação de cada pacote):

- **Android:** `BLUETOOTH_SCAN` com `neverForLocation`, `BLUETOOTH_ADVERTISE` e `BLUETOOTH_CONNECT` (Android 12+); para Android 11 ou anterior, `BLUETOOTH`, `BLUETOOTH_ADMIN` e localização (`maxSdkVersion="30"`). **Conferido no código do pacote (2026-12-14):** o `authorize` do plugin pede, a partir da API 31, `BLUETOOTH_SCAN`+`BLUETOOTH_CONNECT` (central) e `BLUETOOTH_ADVERTISE`+`BLUETOOTH_CONNECT` (periférico); **abaixo da API 31 pede `ACCESS_COARSE_LOCATION` e `ACCESS_FINE_LOCATION` nos dois papéis**. O manifesto do plugin não declara permissão nenhuma: o app de teste declara. Declarar também `uses-feature android.hardware.bluetooth_le` com `required="false"`.
- **iOS:** `NSBluetoothAlwaysUsageDescription` no `Info.plist`. Sem a chave, o app cai ao pedir Bluetooth.

## 4. Roteiro

Repetir para **cada combinação** (host × músico): Android × Android, Android(host) × iPhone, iPhone(host) × Android, iPhone × iPhone.

1. Wi-Fi **desligado** nos dois; Bluetooth ligado; app aberto, **tela acesa** nos dois.
2. No host, tocar "Anunciar". Anotar o instante.
3. No músico, tocar "Procurar". **Anotar o tempo até achar o host** (t₁).
4. O músico conecta, negocia o MTU e escreve a mensagem 1; o host responde com a 2 por notificação; o músico escreve a 3. **Anotar o tempo do início da conexão ao fim da mensagem 3** (t₂) e o **MTU**.
5. Repetir **10 vezes** a partir do passo 2, **derrubando e reabrindo o anúncio** a cada vez; depois mais **3 vezes com o host em segundo plano** e **3 com a tela do host bloqueada** (só para registrar; a ADR não exige).
6. Anotar **cada falha** com o texto exato do erro, o aparelho, o sistema e a versão do pacote. Não resumir.

## 5. Critério e o que registrar

**Proposta de critério (o dono pode mudar):** por combinação, **pelo menos 9 de 10** tentativas concluem as três mensagens, com **mediana de t₂ até 5 s** e **achar o host (t₁) em até 10 s**. Esses números **não vêm de medição**: são o ponto de partida para o dono corrigir, porque a experiência do músico é de "escanear e esperar", e o QR ainda carrega a rota de Wi-Fi.

Registrar, por combinação: aparelhos e versões de sistema, pacote e versão, UUID, MTU negociado, t₁ e t₂ (mínimo, mediana e máximo das 10), as falhas com o texto exato, e **se o iOS ou o Android pediu alguma permissão que o roteiro não previa**.

**Onde registrar:** um insight novo em `docs/insights/` (usar o modelo `docs/templates/INSIGHT.md`), com a ADR-0037 e a F5.13 como destino. **Medido** e **suposto** em colunas separadas.

## 6. Riscos já conhecidos (de fontes; **não medidos**)

- O anúncio do iOS é limitado a nome local e UUID de serviço; dado de fabricante não vai.
- O Android pode recusar o anúncio por permissão, por Bluetooth desligado ou por o aparelho não suportar anúncio (o suporte ao papel periférico depende do aparelho).
- Cobertura do papel periférico por plataforma: **conferido** (README do pacote, 2026-12-14): Android, iOS, macOS e Windows têm; **só o Linux não tem**.
- O plugin devolve `UNSUPPORTED` no estado do periférico se o aparelho não tem BLE ou `isMultipleAdvertisementSupported` é falso: **anotar, por aparelho de teste, o estado que o plugin informa** antes de tentar anunciar (é o que decide se o Bluetooth de host aparece na tela).
- O periférico no iOS **não tem** `connectionStateChanged`, `getCentral` nem `disconnect` (README): em `iOS(host) × Android`, o host não vê a conexão cair nem a derruba; medir o tempo até a ausência de resposta ser percebida **pela aplicação**.
- Android 7 a 11: a busca pede **localização** e, pela documentação do Android, o serviço de localização ligado para devolver resultados (**não medido**): incluir um aparelho dessa faixa, se houver, e registrar o pedido e a recusa.
- Fragmentação por GATT é lenta no MTU mínimo (20 B úteis: 11 escritas para as 3 mensagens); o MTU negociado decide.
- O limite de conexões simultâneas do host (a banda inteira escaneando ao mesmo tempo) **não está no escopo deste spike**: aqui é um músico por vez. Se o P2 (QR reutilizável) for usado como previsto, vale um segundo ensaio com 3 músicos chegando juntos.
