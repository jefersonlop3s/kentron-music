# ADR-0037: Pareamento da banda por QR com aprovação do líder e sessão cifrada

**Status**: **ACEITA pelo dono em 2026-12-14**, com as recomendações de P1 a P8 (proposta em 2026-12-13). **Implementado até aqui só o núcleo Rust** (ver "Resultados da implementação do núcleo"); o resto segue em aberto. **Emenda 1 ACEITA pelo dono em 2026-12-14** ("Aceitar emenda 1"): chave de sessão **por par** host–membro, sem chave de grupo nem época — ver a seção "Emenda 1". **Emenda 2 ACEITA pelo dono em 2026-12-14** ("Aceitar emenda 2"; host, condutor e autoridade separados; sucessão do host): P3 e P8 deixam de ficar para depois do alpha e vêm **antes das telas** — ver a seção "Emenda 2"; a **fatia C (núcleo Rust) está feita** (ver "Resultados da fatia C"); a D (transporte) e a E (telas) não.
**Emenda de escopo do alpha (2026-12-24, [ADR-0070](0070-portao-e-escopo-do-alpha-da-banda.md)):** o Bluetooth fica **fora do alpha**; o pareamento usa **Wi-Fi** (iPhone, quando compatível, 100% Wi-Fi; Android pode ter a opção Bluetooth depois, sem obrigação agora).
**Emenda 3 (decisão do dono, 2026-12-27):** o **convidado** é temporário: entra para um evento e sai sozinho da banda no fim dele. Para os outros, quem entrou continua permanente até sair ou ser removido. Origem: [ADR-0038](0038-funcao-do-musico-perfil-evento-e-lider.md), emenda 2, resposta 9. Não implementada; o gatilho do fim do evento está em aberto lá.
**Data**: 2026-12-13
**Repositório(s) afetado(s)**: kentron-music
**Épico**: [E-006 · F5](../epics/E-006-palco-conectado.md)
**Revisa:** a decisão 6 da [ADR-0035](0035-sessao-ao-vivo-na-lan.md) ("sem criptografia no v1", ingresso aberto na rede) e o "ticket de uso único" da emenda de 2026-11-30 da [ADR-0022](0022-identidade-sincronizacao-e-backup.md). O resto das duas continua valendo.

## Contexto

**Requisito do dono (2026-12-13):**

1. pareamento por **Wi-Fi e Bluetooth**, funcional;
2. a banda se conecta a partir de um **host** que mostra o **QR**; o QR é **por banda**;
3. quem escaneia **ingressa com a aprovação do líder** que gerou o QR;
4. o QR é **temporário**; quem já entrou fica **permanente** até **sair** ou ser **removido**;
5. **criptografia**, "para não termos problemas com dados e com as lojas".

**Leitura adotada do item 4:** escanear sozinho não faz ninguém membro; o que torna alguém permanente é a **aprovação** do líder. O dono aceitou a ADR com essa leitura (2026-12-14).

**O que existe hoje (medido em 2026-12-13):**

- A sessão da ADR-0035 trafega JSON **em claro** por broadcast UDP (`MensagemDeSessao.codificar` é um `jsonEncode`), e o seguidor aceita qualquer datagrama com `seq` maior, sem autenticar quem mandou. Qualquer aparelho na mesma rede lê e pode injetar posição; medido em [E-006 F5.3](../epics/E-006-palco-conectado.md): duas sessões na mesma rede se misturam e um líder novo é ignorado.
- **Nenhuma criptografia declarada** no workspace Rust (o `Cargo.lock` só tem `sha2`, `getrandom` e `zeroize`, trazidos por outras dependências) e **nenhum pacote** de QR, câmera, Bluetooth ou cofre de chaves no `pubspec.yaml` do app.
- Permissões: `AndroidManifest.xml` só com `INTERNET`; `Info.plist` sem nenhuma chave `NS*UsageDescription` (câmera, Bluetooth e rede local incluídas).
- A ADR-0022 já aceitou "ingresso por QR com aprovação do admin" e "Bluetooth só para descoberta e pareamento", mas com **ticket de uso único**, pela via Iroh/Matrix, e sem implementação. A ADR-0035 deixou criptografia e ingresso "para a fase de ingresso".

**Fatos externos que moldam o desenho** (consulta de 2026-12-13; **não é parecer jurídico** e o que vale é o que a Apple e a Google pedem na submissão):

- **Apple, broadcast e multicast:** pela orientação da Apple nos [fóruns de desenvolvedores](https://developer.apple.com/forums/thread/663271), enviar ou receber multicast ou broadcast no iOS exige o entitlement `com.apple.developer.networking.multicast`, que a Apple precisa aprovar; UDP **unicast** não exige. Logo, o transporte por **broadcast** da ADR-0035 é um risco de loja no iOS.
- **Apple, criptografia:** criptografia **dentro do sistema operacional** não pede documentação no App Store Connect; algoritmo padrão de mercado **fora** do SO pede ([export compliance](https://developer.apple.com/help/app-store-connect/reference/app-information/export-compliance-documentation-for-encryption/)); a declaração francesa vale só para distribuição na França. A chave `ITSAppUsesNonExemptEncryption` e as respostas são do dono da conta.
- **Google Play:** o formulário [Data safety](https://support.google.com/googleplay/android-developer/answer/10787469) pergunta se os dados coletados vão cifrados em trânsito; "cifrado" é ilegível por qualquer intermediário, inclusive o desenvolvedor. Dado que fica entre os aparelhos e nunca chega ao desenvolvedor não é "coletado"; a resposta final é do dono.
- **BLE no Flutter:** `flutter_blue_plus` é só central; para **anunciar** (papel de periférico) há `bluetooth_low_energy` e `ble_peripheral_plus`, cuja cobertura por plataforma **não foi confirmada**. O anúncio no iOS é limitado (nome local e UUID de serviço, sem dado de fabricante), no Android um nome longo estoura o anúncio, e **emulador não faz BLE**: o teste exige aparelho.

## Decisão

> **Emendada em 2026-12-14 (Emenda 1, abaixo):** os itens 5, 6 e 7 passam a usar a chave de sessão **por par** host–membro, sem chave de grupo e sem época. O texto desses itens é o da decisão original, preservado; onde diferir, vale a Emenda 1.

1. **Papéis.** Dois por banda: o **host** — o aparelho do líder que criou a banda; gera o QR, aprova e remove — e o **músico**. Por padrão o host também é o **líder da sessão** (quem publica a posição). Separar "líder da banda" de "líder da sessão" fica para depois (P3).
2. **Identidade e chaves.** Cada aparelho gera no primeiro uso uma chave X25519. A banda tem um par Ed25519, criado no host, que assina a lista de membros. Chave privada **só no cofre do sistema** (Keychain no iOS e no macOS, Keystore no Android) — nunca no repositório, no log nem no Backup em claro (ADR-0034).
3. **O QR.** Um por banda, com: versão, `band_id`, nome da banda, chave pública do host, um **token aleatório de 128 bits**, a **validade** e dicas de rota (endereço e porta; UUID do serviço Bluetooth).
   - **Temporário:** vale até o prazo (padrão proposto: 10 minutos, escolhido pelo líder; P1); o líder pode **encerrar o convite** antes. Só **um convite ativo por banda**; gerar outro invalida o anterior.
   - **Reutilizável dentro do prazo**, para a banda inteira escanear o mesmo QR (P2): cada leitura vira um **pedido pendente** que o líder aprova ou recusa; há limite de pedidos pendentes e de tentativas por token.
   - **Não carrega segredo de acesso:** a foto do QR só dá direito a **pedir** entrada. A chave de sessão nunca está no QR.
4. **Pareamento (Noise `XK`).** O músico escaneia e passa a conhecer a chave do host **por fora do ar**; o handshake é o padrão Noise `XK` (`Noise_XK_25519_ChaChaPoly_BLAKE2s`), sem alterar o padrão. O token e o nome do aparelho vão **dentro** do payload cifrado. Resultado: o músico autentica o host pelo QR (host falso não passa), o host conhece a chave do músico, e há sigilo e sigilo futuro. Os dois aparelhos mostram o mesmo **código de confirmação de 4 dígitos**, derivado do hash do handshake, para o líder aprovar o aparelho certo quando vários escaneiam juntos (P4).
5. **Aprovação e permanência.** Aprovado, o host envia ao músico, pelo canal cifrado, a **credencial** (`band_id` e a lista de membros assinada pela chave da banda) e a **chave de sessão da banda** (256 bits, com número de **época**). O músico grava tudo no cofre e **a partir daí é permanente**: não expira e não depende do QR. Recusado, nada é gravado.
6. **Sair e remover.**
   - **Sair:** o músico apaga credencial e chaves e avisa o host, se ao alcance.
   - **Remover:** o host marca o membro como removido, sobe a **época**, gera **nova chave de sessão** e a entrega a cada membro restante pelo canal individual. Quem foi removido guarda só as épocas antigas e **não lê nada novo**. Quem estava offline na troca recebe a chave nova no próximo contato com o host e fica "sem sync" até lá.
7. **Sessão cifrada.** Os datagramas da ADR-0035 passam a ser cifrados com AEAD (XChaCha20-Poly1305) sob a chave da época; o cabeçalho (banda, época, remetente, id da execução e contador) é autenticado; o receptor descarta quem não decifra, época antiga e repetição, com **janela por remetente**. Isso fecha de raiz dois defeitos medidos (E-006 F5.3): duas bandas na mesma rede não se misturam (chaves diferentes) e um líder novo deixa de ser ignorado (contador por remetente, não global). O **ACK honesto** (a obra abre, ou o seguidor diz que falta) continua sendo outra correção.
8. **Transportes.** O protocolo é **independente do transporte**: os mesmos bytes seguem por UDP ou por Bluetooth.
   - **Wi-Fi (pareamento e sessão):** o host escuta numa porta própria enquanto o convite estiver ativo; o músico fala com o endereço do QR ou com o achado por descoberta na rede (Bonjour no iOS e no macOS, NSD no Android). Depois do pareamento o líder publica a sessão em **unicast** para cada membro (a banda é pequena), o que **dispensa o entitlement de multicast da Apple**. O broadcast da ADR-0035 vira opcional e, onde existir, cifrado. A permissão de **rede local** do iOS continua necessária (a confirmar no S8).
   - **Bluetooth (descoberta e pareamento; não sessão):** o host anuncia um UUID de serviço enquanto o convite estiver ativo e o handshake Noise trafega por características GATT fragmentadas. Serve quando não há Wi-Fi em comum ou a rede isola clientes. A sessão por Bluetooth fica fora (limite de conexões e de vazão, como a ADR-0022 já registrou).
9. **Lojas e dados** (o desenho para passar na submissão; as respostas são do dono). Textos de uso e permissões de **câmera**, **Bluetooth** e **rede local** no iOS; `CAMERA`, `BLUETOOTH_SCAN` (com `neverForLocation`), `BLUETOOTH_ADVERTISE`, `BLUETOOTH_CONNECT` e as de rede local no Android (as de Android 12+ já listadas na ADR-0022; a conferir na implementação). Declaração de criptografia no App Store Connect e no Data safety **antes da primeira submissão**. Nenhum servidor do projeto guarda dado da banda; o nome do aparelho do músico fica só nos aparelhos da banda. Para a LGPD, "exportar e apagar" é **sair da banda**. A Política de Privacidade, que o [termo de uso](../legal/termo-de-uso.md) (§12.1) ainda marca como **a criar**, precisa nascer já com a banda e o nome do aparelho.
10. **Fora desta ADR:** Matrix e conta (a ADR-0022 segue valendo para o plano persistente; o convite online é outra emenda), Iroh, sessão por Bluetooth, mais de um host, sucessão do host e o web.

## Alternativas rejeitadas

- **Sem criptografia** (v1 da ADR-0035): rejeitada pelo dono.
- **Segredo compartilhado (PSK) no QR:** a foto do QR vira acesso permanente — o que a própria ADR-0022 já rejeitava.
- **Iroh agora:** QUIC com TLS e chave de nó resolveria o Wi-Fi, mas **não** o Bluetooth, traz um runtime assíncrono e dependências grandes ao núcleo Rust, e a ADR-0035 o adiou. Segue como caminho do plano persistente (P6).
- **TLS com certificado autoassinado:** serve TCP, não UDP nem GATT.
- **Nearby Connections (Google) e MultipeerConnectivity (Apple):** cada um numa plataforma só, e o primeiro depende dos Google Play Services (conflita com a F-Droid prevista para a R5).
- **Criptografia pelas APIs de cada sistema:** evita a documentação de exportação na Apple, mas são **três implementações** do mesmo protocolo (Swift, Kotlin e Dart) — mais superfície de erro. Em aberto (P5).

## Consequências

- **Ganho:** a banda inteira cifrada, sem servidor nem conta; foto do QR inofensiva; membro permanente sem depender do QR; removido não lê o que vem depois; os dois defeitos de sessão (F5.3 a e b) saem pela raiz; no iOS, sem o entitlement de multicast se o unicast se provar.
- **Custo:** uma biblioteca Noise e outra de AEAD no núcleo Rust (**candidatas**, não escolhidas: `snow` e `chacha20poly1305` — a passar no `cargo deny` e a medir em tamanho nos alvos); pacotes de QR, câmera, Bluetooth e cofre de chaves no app; permissões novas por plataforma; telas de convite, aprovação e membros.
- **Riscos:**
  - **O protocolo é nosso.** Mitigação: padrão Noise sem variações e biblioteca mantida, vetores de teste, testes negativos e **auditoria de segurança** (skill `auditoria-de-seguranca`) **antes** de entregar o alpha a qualquer testador.
  - **Perda do aparelho do host:** a banda fica sem quem aprove ou remova. No alpha, recriar a banda; sucessão é P8.
  - **Bluetooth multiplataforma não está provado** (S7).
  - **Unicast pode falhar:** em rede com isolamento de clientes (o broadcast também falha) e, na medição de 2026-12-11, o unicast UDP **falhou do host macOS para a VM Windows** (`No route to host`, com `ping` de 4,3 ms; causa **não diagnosticada**). O S8 refaz a medida com celulares.
- **Reversibilidade:** o protocolo é versionado (`v`); trocar o transporte por Iroh não muda a UX nem o modelo de banda.

## Validação exigida (ao implementar)

- **Spike S7 · Bluetooth:** o host anunciando e dois músicos, handshake completo, em **Android × Android, Android × iOS e iOS × iOS**, em aparelhos reais; tempo de pareamento medido.
- **Spike S8 · Criptografia e rede:** a biblioteca Noise e a de AEAD no núcleo com `cargo deny` limpo, **tamanho do pacote** nos alvos arm64 Android e iOS e vetores de teste; **unicast UDP** entre três celulares na mesma Wi-Fi e numa Wi-Fi com isolamento (esperado: falhar dizendo "sem sync").
- **Testes:** QR vencido, encerrado ou de outra banda recusado; QR reutilizado dentro do prazo gera pedidos separados; pedido recusado não grava nada; **removido não decifra a época nova** (negativo); pacote repetido ou de outra banda descartado; duas bandas na mesma rede não se misturam; fechar e reabrir mantém a banda.
- **Lojas:** checklist do App Store Connect e do Data safety preenchido e guardado em `docs/` antes da primeira submissão; relatório da skill `auditoria-de-seguranca`.

## Resultados dos spikes (2026-12-14)

- **S8, a parte que roda sem aparelho: feita** ([insight](../insights/2026-12-14-spike-s8-cripto-e-rede.md)). `snow` 0.10.3 e `chacha20poly1305` 0.11.0 (as duas `Apache-2.0 OR MIT`) passam nos dois critérios que esta ADR pôs: `cargo deny` do projeto limpo e tamanho medido nos alvos (≈ 99 KB no iOS e ≈ 110 KB no Android, ≈ 47 e 52 KB compactados, num `cdylib` de teste); passam também nos vetores públicos (Noise: 3 testes, com 1 vetor do protocolo escolhido em cada um de 2 arquivos; AEAD: 11 testes, com Wycheproof) e nos 10 testes do desenho (`tools/spikes/s8-cripto`). Handshake completo em ≈ 0,23 ms num Mac. **A escolha final das bibliotecas é da F5.12**, a confirmar no workspace real (duplicatas de `digest` e afins; tamanho no `kentron_ffi`).
- **S8, a parte de rede: NÃO feita para celulares.** Unicast entre celulares e numa Wi-Fi com isolamento exigem aparelho. **Mac → VM Windows, medido em terminal real (2026-12-14): 18 de 18 datagramas chegaram, inclusive unicast e multicast**; a falha de 2026-12-11 **não reproduziu** e a causa segue **desconhecida** ([insight de compatibilidade](../insights/2026-12-14-compatibilidade-da-adr-0037-digest-ble-e-aparelhos.md), item 7). **Depois, com o app e com UDP cru nos dois sentidos (Mac × VM, 2026-12-14):** o unicast chegou 60 de 60 com mediana de 7,7 a 10,8 ms, enquanto o broadcast, também entregue por inteiro, teve mediana de 172,5 a 326,7 ms — o que sustenta o unicast depois do pareamento e a dispensa do broadcast (P7); ver [a medição](../insights/2026-12-14-sessao-ao-vivo-com-o-app-nas-duas-pontas.md). **Depois, com o `TransporteUnicast` no app e o aceite de 200 ms refeito sobre ele (Mac × VM, 83 mudanças por rodada):** passou nos dois sentidos (p95 de 30,2 a 40,1 ms e de 101,6 a 104,9 ms), enquanto o broadcast com a VM liderando passou de 200 ms ([insight](../insights/2026-12-14-transporte-unicast-da-sessao-ao-vivo.md)). **O P7 segue aberto para o iOS físico:** o unicast ainda descobre por broadcast, e só o pareamento (que semeia os pares) o dispensa; celulares e Wi-Fi com isolamento seguem sem medida.
- **S7: NÃO feito.** Sem aparelho; o roteiro está em [runbooks](../runbooks/2026-12-14-spike-s7-bluetooth.md). `flutter_blue_plus` fica **fora** (a licença exige licença comercial); candidatos: `bluetooth_low_energy` (MIT) e `universal_ble` (BSD-3-Clause). O dono considerou boa a escolha do `bluetooth_low_energy` (2026-12-14, no chat); a decisão final fica com o S7 em aparelho.
- **Refinamentos de implementação** (nenhuma decisão aceita muda): (1) o pedido **só aparece ao líder depois da mensagem 3** do handshake, e o host descarta chave efêmera repetida por token (a mensagem 1 do Noise `XK` é repetível); (2) a tela de aprovação manda **conferir o código de 4 dígitos no aparelho de quem pede**, porque o nome do aparelho é livre e a foto do QR basta para criar um pedido; (3) o payload da mensagem 1 (token e nome) não tem sigilo futuro, aceitável porque o token vale minutos.
- **Compatibilidade com o que já existe, medida em cópias do workspace e do app reais ([insight](../insights/2026-12-14-compatibilidade-da-adr-0037-digest-ble-e-aparelhos.md)).** (a) **`digest`:** nenhuma regressão: os 180 pares do `Cargo.lock` continuam, 576 testes existentes passam iguais, `cargo deny` limpo (4 avisos novos de duplicata: `digest`, `block-buffer`, `crypto-common`, `cpufeatures`); o `sha2 0.10` do projeto só aparece em `hash.rs` e `backup.rs` e a cripto não o importa. (b) **Pisos:** os quatro pacotes Flutter (`bluetooth_low_energy`, `mobile_scanner`, `qr_flutter`, `flutter_secure_storage`) resolvem e compilam com Android `minSdk` 24 (arm64) e iOS 15.0, sem mudar versão existente. (c) **Tamanho no `kentron_ffi` real:** ≈ +107 KB (Android) e +113 KB (iOS); o APK cresce ≈ +7,2 MB, dos quais 4,9 MB são a `libbarhopper_v3.so` do ML Kit empacotado pelo `mobile_scanner` (o resto não foi decomposto; decisão do dono: empacotar, ou exigir Play Services). (d) **A cripto roda** em arm64 no Android 16 (emulador, inclusive com o RNG forçado ao `/dev/urandom` de `minSdk` 24) e no iOS 27.2 (simulador): 10 de 10 testes; **não** em celular. (e) **Achado:** o app de aparelho iOS não linkava no `HEAD` (piso do iOS não passado ao cargo); corrigido em `6486fce`.
- **Refinamentos de implementação que a compatibilidade acrescenta** (nenhuma decisão aceita muda): (1) **Android 7 a 11 pede localização** para o Bluetooth (central e periférico), então declarar as permissões herdadas com `maxSdkVersion="30"`, `BLUETOOTH_SCAN` com `neverForLocation` e `uses-feature bluetooth_le` com `required="false"`, e tratar a recusa saindo pelo Wi-Fi; (2) **esconder o Bluetooth de host** quando o plugin informar `UNSUPPORTED` (sem anúncio múltiplo, o aparelho só pareia pelo Wi-Fi); (3) **host iPhone sem evento de conexão:** o protocolo usa prazos e mensagens da aplicação, não a conexão; (4) `Info.plist` com `NSCameraUsageDescription`, `NSBluetoothAlwaysUsageDescription` e `NSLocalNetworkUsageDescription` (hoje o app não tem nenhuma); (5) **teste de resposta conhecida do fio** (chave, nonce e cabeçalho fixos) para que um `cargo update` nunca mude o fio em silêncio entre versões do app; (6) erro de `sendto` (`EHOSTUNREACH`) **visível** na tela; (7) guarda de plataforma para o BLE no web.

## Resultados da implementação do núcleo (2026-12-14)

*Estado antes da Emenda 1: os números e a troca de época abaixo são os da primeira versão do núcleo; os de agora estão na Emenda 1.*

- **O núcleo Rust está feito e provado sem aparelho** ([insight](../insights/2026-12-14-nucleo-do-pareamento-da-banda.md)): o crate `crates/band_link` (convite por QR, Noise `XK` com a chave do host vinda do QR, aprovação do líder com código de 4 dígitos, credencial assinada, sair/remover com troca de época, AEAD com janela por remetente), **65 testes**, **31 mutações** das regras de segurança todas pegas, resposta conhecida do fio recalculada por implementação independente, `cargo deny` limpo. **Escolha final das bibliotecas:** `snow` 0.10.3 e `chacha20poly1305` 0.11.0 (fixadas com `=`), `ed25519-dalek` 3.0.0 (a 2.2.0 puxa o `curve25519-dalek` 4.1.3, com o aviso RUSTSEC-2026-0620; a 3.0.0 usa o 5.1.0, que o `snow` já trazia) e `sha2` 0.11 — uma só versão da curva e do `digest` na árvore do crate.
- **Refinamentos de implementação** (não mudam nenhuma decisão aceita): `band_id` autocertificado (hash da chave da banda), prólogo do Noise com o `band_id`, renovação e saída como handshakes do próprio membro (sem token), limites explícitos (10 min a 24 h; 8 pedidos; 64 inícios por convite; 32 membros), remoção atômica.
- **Auditoria de segurança** ([relatório](../audit/2026-12-14-pareamento-da-banda.pdf)): 0 críticos, 0 altos, **1 média**. **A-1 — o remetente é uma alegação dentro da banda:** com a chave de época única (item 7 da Decisão), um membro aprovado forja o cabeçalho, inclusive o do líder. **Fechado pela Emenda 1** (abaixo, aceita pelo dono em 2026-12-14): a chave passou a ser por par e o teste do limite conhecido foi trocado por testes que provam a recusa da forja.
- **Não feito (nesta fatia, a do núcleo):** ponte FFI, transporte do pareamento, ligação da cifra à sessão do app, telas, pacotes de QR/câmera/cofre, permissões, Bluetooth (S7) e rede em celulares (S8). A ponte, o transporte e a ligação da cifra ao transporte da sessão **saíram na fatia B** (seção "Resultados da fatia B", abaixo); o resto segue sem existir. A ADR continua aceita e **não implementada por inteiro**.

## Emenda 1 (2026-12-14) — chave de sessão por par (host–membro)

**Por quê.** A auditoria do núcleo ([relatório](../audit/2026-12-14-pareamento-da-banda.pdf)) achou o **A-1**: com a chave de época única do item 7, o AEAD prova "veio de alguém da banda", não "veio deste membro", e um membro aprovado forja o cabeçalho, inclusive o do líder. Como o alpha é uma **estrela em unicast com o host como líder** (P3; ADR-0035, emenda 2), a chave pode ser **por par**.

**Decisão** (substitui os itens 5, 6 e 7 onde diferirem; o resto da ADR vale):

1. **Uma chave por par.** Ao aprovar, o host gera uma chave de **256 bits aleatória e só daquele membro** e a entrega dentro do canal Noise da aprovação, junto com a credencial. Ela **não é derivada** do hash do handshake: esse hash é público para quem observa o handshake, então uma chave dele não seria segredo. Toda aprovação gera chave **nova** (quem sai e volta não reaproveita a velha).
2. **A mesma chave vale nos dois sentidos do par** (o que o líder manda e o ACK do membro). O nonce de 24 bytes continua sendo remetente ‖ execução ‖ contador, e os dois lados têm remetentes diferentes, então não há nonce repetido. **Não há chave de grupo nem época:** a credencial e a entrega perdem o campo.
3. **Quem confere o quê.** O host acha o membro **na lista** pelo remetente do cabeçalho e decifra com a chave do par dele; o músico só aceita o **host** como remetente. Um membro que sela como o líder, ou como outro membro, **não decifra no destino** (testado nos testes do host e da sessão, com chaves de teste; as chaves de par de verdade vêm de handshakes reais e saem **distintas por membro**, o que o teste de integração confere). A tela deixa de depender de remetente alegado: quem manda é quem decifra.
4. **Sair e remover.** **Remover apaga a chave do par** (e o estado volátil dele) e sobe a versão da lista; o host deixa de selar para o removido e de abrir o que ele manda, e **os demais membros não trocam nada** — a chave de cada um é só dele. Sair é o mesmo apagamento, pedido pelo próprio músico. Renovar devolve a lista atual e a **mesma** chave do par.
5. **Estado.** O host guarda **N chaves de par** (≤ 32) no estado durável, no mesmo cofre que já guarda a semente da banda; o músico guarda **só a dele**. Fio e formatos do estado passam à **versão 2** (nada tinha sido publicado, sem migração).

**Consequências.**

- **Ganho:** A-1 fechado; remover é só apagar uma chave (sem rodar chave para os outros); membro comprometido compromete **só o próprio par**, e não a banda.
- **Custo 1 — troca de líder.** A ADR-0035 prevê "líder novo assume". Sem chave de grupo, quem assume não tem chave com ninguém: a troca passa a exigir **novo pareamento** (ou uma chave de grupo só para esse caso, que não existe). No alpha o host é o líder (P3) e a transferência é depois do alpha (P8; **revistos pela emenda 2**); fica registrado como custo aceito.
- **Custo 2 — o broadcast não leva estado cifrado.** Um datagrama é selado **para um membro**; um datagrama só não vale para N. O broadcast do transporte passa a servir **só à descoberta** (sem segredo), e a **semeadura dos pares** pelo pareamento (F5.14) vira requisito, não otimização. Quem tentar o broadcast com estado cifrado falha fechado (ninguém abre).
- **Sem sigilo de encaminhamento** enquanto o par existir (a renovação não gira a chave): igual ao que havia, aceito pelo conteúdo do tráfego (posição e ACK); girar na renovação fica como melhoria.

**Alternativas rejeitadas.** (a) **Assinatura Ed25519 do líder em cada datagrama:** 64 bytes e uma verificação por pacote, e só autentica um sentido (o ACK do membro continuaria sem autor). (b) **Chave de grupo mais chave por par só para o que o líder manda:** duas chaves, duas rotações e mais superfície, para ganhar a troca de líder que o alpha não usa. (c) **Derivar a chave do hash do handshake:** público.

**Provas** ([insight](../insights/2026-12-14-nucleo-do-pareamento-da-banda.md)): **71 testes** do crate (42 unitários + 29 de integração), com a forja do líder e de outro membro recusada, removido que não fala nem ouve, quem ficou que segue sem renovar, aparelho que volta com chave nova e estado reaberto que mantém as chaves; **38 mutações** das regras de segurança, todas pegas; resposta conhecida do fio v2 recalculada por implementação independente; `cargo deny` limpo; auditoria refeita ([relatório](../audit/2026-12-14-pareamento-da-banda.pdf)): **0 críticos, 0 altos, 0 médios em aberto**, A-1 corrigido, A-10 novo (requisito do transporte).

**Status da emenda:** **ACEITA pelo dono em 2026-12-14** ("Aceitar emenda 1"). A leitura que o dono aceitou, exposta no relatório da fatia anterior: a chave por par cobre **os dois sentidos**, **dispensa** a chave de grupo e a época, e custa a troca de líder sem novo pareamento. Implementada no núcleo no mesmo dia; **não tocou** a ponte FFI, o transporte, as telas nem o Bluetooth.

## Resultados da fatia B (2026-12-14) — ponte FFI e transporte do pareamento

- **Feito** ([insight](../insights/2026-12-14-ponte-e-transporte-do-pareamento.md); commits `6498d0f` e `03d60f1`): a ponte do `band_link` (`crates/kentron_ffi/src/banda.rs`: objetos opacos, segredo só por três métodos `para_o_cofre`, bindings regerados), o **pareamento em Dart** (`ServidorDePareamento` do líder, `entrarNaBanda`/`conversarComOHost` do músico) e a **sessão cifrada em unicast por par** (`TransporteDoLider`/`TransporteDoMembro`) atrás da mesma interface `TransporteDeSessao`, sem mudar o `PublicadorDeSessao` nem o `SeguidorDeSessao`. O requisito **A-10** (a sessão por par só viaja em unicast; o broadcast não leva estado cifrado; o pareamento semeia os pares) está **atendido no transporte novo**: não há caminho de broadcast nele e o endereço do membro vem da semente do pareamento e só se move por datagrama autenticado e inédito.
- **Decisões de implementação que esta ADR não tinha** (o dono pode recusar; muda o transporte, não o núcleo nem a ponte): (1) o pareamento usa a **porta do QR em TCP** (a rota do convite se chama `Rota::Udp` e a sessão usa a mesma porta em UDP; os bytes do protocolo são os mesmos, item 8 da Decisão); (2) a **confirmação de entrega**: o host grava o estado antes de responder e só mantém o membro se o músico confirma que recebeu a chave (um quadro de 3 bytes com a porta UDP dele); sem confirmação, ou com confirmação de forma errada, o membro é removido; (3) a sessão cifrada tem **transporte próprio**, em vez de "semear o `TransporteUnicast`": aquele envia o mesmo texto a todos os pares e aprende o par de qualquer remetente, o que a chave por par não admite.
- **Auditoria** ([relatório](../audit/2026-12-14-ponte-e-transporte-da-banda.pdf)): 0 críticos, 0 altos, 0 médios; **uma baixa achada e corrigida na própria entrega** (o `Debug` do convite mostrava o texto do QR, que leva o token); em aberto **A-11** (baixa: o ouvinte TCP deveria viver só enquanto houver convite) e **A-12 a A-15** (informativos), mais **A-13**: a tela de leitura ainda usa o transporte em claro.
- **Provas:** 7 testes do adaptador Rust e 21 em Dart com a ponte real e soquetes de verdade (pareamento: entrada com código conferido, recusa, músico que some, entrega sem confirmação, lixo no fio, teto de conexões, convite encerrado, renovar/sair; sessão: seguir e confirmar, removido, forjado, repetido, selado para outro, membro fingindo ser o host, outra banda); **21 mutações** pegas; `cargo test --workspace` 647 verdes, `clippy -D warnings`, `cargo deny` e `flutter analyze` limpos.
- **Não feito:** telas (líder e músico), leitor de QR, câmera, cofre do sistema, permissões, Bluetooth (S7), rede em celulares (S8), a descoberta do host por broadcast no caminho cifrado e **a adoção do transporte cifrado pela tela de leitura**. A ADR continua aceita e **não implementada por inteiro**.

## Emenda 2 (2026-12-14) — host, condutor e autoridade separados; sucessão do host (P3 e P8 sobem)

**Status da emenda: ACEITA pelo dono em 2026-12-14** ("Aceitar emenda 2"), como foi escrita. O núcleo **não nomeia cargos**: o sucessor é designado por quem tem a capacidade `Nomear`, e quem a recebe é o ponto 8 da [ADR-0038](0038-funcao-do-musico-perfil-evento-e-lider.md). A **prioridade** já era decisão dele ("Sim, subir P3 e P8", em resposta à pergunta de a liderança plural da ADR-0038 empurrar os dois): **P3 e P8 deixam de ficar para depois do alpha e vêm antes das telas de pareamento.** Ele pediu também **o máximo possível**, por estabilidade e por funções (e decidiu depois que **tudo o que precisamos será entregue na V1 produtiva**, sem "V2" definida; ver o vocabulário abaixo). A implementação começa pela fatia C (abaixo).

**Vocabulário de versões (correção do dono, 2026-12-14): a V1 produtiva é diferente de qualquer versão alpha.** Segundo a [ADR-0021](0021-estagios-de-entrega-build-alpha-release.md): **alpha** é `0.1.0-alpha.N`, para testadores nomeados; a **V1 produtiva** é a release pública `1.0.0`; **não há "V2" definida**: o dono **não confirmou** a minha leitura de que seria a versão seguinte à V1 produtiva, e decidiu que **tudo o que precisamos será entregue na V1 produtiva** (alpha é alpha, produção é produção). Nesta ADR e na ADR-0038, os "v1" e "v1.1" que significavam "o primeiro corte" foram escritos antes da correção: leia **"o alpha"** e **"depois do alpha"**. **Nada que foi aceito "para o alpha" vale por padrão como decisão da V1 produtiva**, e eu tinha lido "V2" como a R2 mais o que o alpha puxa, o que estava errado. **Consequência para esta ADR:** o que a emenda 2 e as fatias C, D e E entregam é requisito da **V1 produtiva**, não de um "depois".

**Por que sobem.** Com vários líderes (ADR-0038), o aparelho que gera o QR, aprova e publica a sessão deixa de ser "o líder". E com 7 ou 8 aparelhos num evento, **um único aparelho do qual tudo depende** é o ponto de falha mais caro: sem o host, ninguém aprova, remove nem publica, e recriar a banda custa 7 escaneamentos e a identidade dela (P8, "recriar no alpha").

### Decisão proposta

1. **Três coisas que o alpha junta num aparelho passam a ser separadas:**

| Coisa | O que é | Muda? |
|---|---|---|
| **Âncora** (o host de hoje) | o **aparelho** que guarda a chave da banda e a chave de cada par, e **retransmite** a sessão. É técnico, não é uma pessoa | pode ser **trocado** (sucessão, ponto 5) |
| **Condutor** (o "líder da sessão" da ADR-0035) | o **membro** que, agora, publica a posição (avançar, pausar) | pode **mudar a qualquer momento**, sem tocar em chaves (ponto 3) |
| **Autoridade** (os líderes da ADR-0038) | **quem pode** aprovar entrada, remover, criar evento, definir função, nomear | uma **tabela** guardada na âncora (ponto 4) |

2. **A estrela fica.** Cada membro continua com **uma só chave, a do par com a âncora** (emenda 1): ninguém fala como outro, remover é apagar uma chave, **não há chave de grupo nem época**. Nada do que está implementado precisa ser desfeito; o alpha atual é o **caso particular** em que âncora, condutor e líder são o mesmo aparelho.
3. **P3 — a âncora é o relé.** O condutor manda a posição **à âncora**, selada com a chave do par dele; a âncora confere que quem mandou é o condutor, e **sela de novo para cada membro** (o que o `TransporteDoLider` já faz hoje). Os ACKs voltam à âncora, que informa ao condutor quantos estão em sincronia. Como a âncora está viva, **trocar de condutor não exige chave nova**: ela só passa a aceitar outro. Isso torna possível o failover do condutor em **menos de 800 ms** (F2.3, o número do dono) sem novo pareamento, o que a ADR-0037 dizia exigir novo pareamento ("Custo 1").
4. **Autoridade.** A âncora guarda **quem tem qual liderança, com qual escopo** (ADR-0038). Um líder que não é a âncora age **mandando um comando selado à âncora**; ela sabe de quem veio (pela chave do par), confere a tabela e executa. Na aprovação de entrada, o pedido pendente e o código de 4 dígitos vão ao(s) líder(es) com a responsabilidade, e a decisão volta à âncora; **quem confere o código continua sendo uma pessoa**. Os membros confiam na **âncora**, que é a raiz de confiança desde o QR, **não** nos outros membros.
5. **P8 — sucessor designado, com a cópia do estado.** A âncora mantém, **em um ou mais membros designados como sucessores**, uma **cópia cifrada do seu estado** (a mesma que `Host::codificar()` já produz para o cofre: a chave do aparelho, a semente da banda, os membros e a chave de cada par), atualizada a cada mudança de membros. Se a âncora some, o sucessor **assume com o mesmo `band_id` e as mesmas chaves** e os membros **não repareiam**. A **transferência planejada** ("passar o bastão") é o mesmo mecanismo, disparado de propósito com a âncora viva.
6. **Geração.** O estado da banda ganha uma **geração**, que sobe a cada tomada. Os membros aceitam a **mais alta** e a âncora antiga, ao ver uma geração maior, **se rebaixa** e para de publicar. Isso contém o caso de a âncora velha voltar com a nova já de pé.
7. **A tomada da âncora é manual no primeiro corte** (um toque, com confirmação, no aparelho do sucessor). O automático do **condutor** vale (ponto 3), porque a âncora está viva; o automático da **âncora** fica para depois de medir, porque uma queda de rede entre dois aparelhos vivos pode fazer os dois assumirem (**split-brain**).
8. **Girar a chave do par vira requisito.** O sucessor tem cópia de **todas** as chaves; se ele sai da banda, é removido ou é perdido, as chaves dos demais precisam ser **giradas** (hoje `renovar` entrega a **mesma** chave; a emenda 1 deixou girar como melhoria). Sem rotação, designar sucessor é abrir mão de poder remover alguém com segurança.

### O que o código de hoje já dá (conferido)

- `Host::codificar()` já guarda tudo o que um sucessor precisa (`host.rs`: aparelho, semente da banda, membros e a chave de cada par); a cópia **não pede formato novo**, só o canal e a política.
- A sessão tem **janela anti-repetição e contador por execução** (`sessao.rs`): uma âncora que assume abre uma **execução nova** e não colide com a da anterior.
- O `TransporteDoLider` já **sela por membro** e já abre cada datagrama com `host.abrir`, que devolve **de qual membro veio**: é o embrião do relé, e permite à âncora **carimbar o autor do ACK** pela chave do par em vez de confiar no campo `device` do pacote (**fecharia o A-14** da auditoria).
- **Não existe:** a tabela de autoridade, o relé com condutor, a cópia replicada ao sucessor, a geração, a rotação do par e a descoberta do sucessor pelos membros.

### Alternativas rejeitadas

- **Voltar à chave de grupo**, mesmo com assinatura por líder: reabre o A-1 (um membro fala como outro) ou obriga a **trocar a chave do grupo a cada remoção** (a época, que a emenda 1 tirou de propósito).
- **Malha completa** (uma chave entre cada par de membros): com 8 membros são **28 pares** e, no teto de 32, **496**, cada um com o seu handshake, e deixa de haver uma raiz única de confiança.
- **Failover automático da âncora desde já:** o split-brain acima.
- **Recriar a banda** como sucessão: foi o padrão do alpha e é o custo que o dono quer tirar.

### Consequências

- **Ganhos:** a banda **sobrevive à perda do aparelho da âncora**; o condutor troca sem chaves e rápido; vários líderes sem tocar na criptografia do par; o relé fecha o A-14 por construção.
- **Salto extra, não medido.** A posição passa a ir condutor → âncora → membros: **uma ida de rede a mais**. O aceite da ADR-0035 (volta < 200 ms) e o número do checklist do dono (ACK < 2 ms na LAN) precisam ser **medidos de novo**, com 2 nós e com 7 ou 8 (S8). Se o salto extra estourar, o condutor pode ser a própria âncora no show (o caso de hoje).
- **A âncora é o aparelho mais exigido** (um celular servindo 7 ou 8 membros: bateria, rede, tela bloqueada). A decisão de **qual aparelho** é âncora (o celular de um líder ou um aparelho dedicado, como um tablet ou um computador de palco) fica com a banda; nada no desenho impede o dedicado.
- **O sucessor tem confiança total** (cópia de todas as chaves; é um co-host): **quem pode designá-lo** é decisão a registrar (hipótese: o líder do grupo, com confirmação no aparelho do sucessor), e remover um sucessor **exige a rotação** do ponto 8.
- **A cópia pode estar atrasada.** Se a âncora cai logo depois de aprovar alguém e antes de a cópia chegar, o membro novo some e escaneia de novo. Alternativa mais segura e mais lenta: a âncora só **confirma** a aprovação depois de a cópia chegar ao sucessor (quando há sucessor online).
- **Descoberta do sucessor.** Os membros precisam saber onde procurá-lo (a âncora o anuncia pela sessão: "se eu sumir, procurem em X") e o sucessor aprende os endereços pelo "olá" dos membros; o broadcast de descoberta de IP continua **fora** (ADR-0037, Custo 2).

### Validação exigida (ao implementar)

Testes **negativos**: membro que não é condutor publica (descartado); comando de líder sem a responsabilidade (recusado); geração antiga rejeitada; âncora antiga se rebaixa; sucessor com cópia velha; chave girada invalida a antiga; remover sucessor gira os demais; ACK carimbado pelo par, não pelo campo do pacote. **Mutações** de cada regra. **Medição** do salto extra com a ponte real em dois nós (Mac × VM Windows) e a 8 aparelhos (S8). **Auditoria** refeita (toca segredos e FFI).

### Fatias e ordem (proposta)

| Fatia | O quê | Aparelho? |
|---|---|---|
| **C · núcleo (Rust)** | tabela de autoridade e comandos autorizados; geração; cópia do estado para o sucessor; rotação da chave do par | não |
| **D · transporte (Dart)** | relé e condutor (handover manual e failover do condutor < 800 ms), sucessor e tomada manual, a medição do salto extra | só a medição final |
| **E · telas** | pareamento, líderes, função (ADR-0038) e sucessor, já sobre o modelo certo | sim |

As telas de pareamento **passam a depender de C e D** (decisão do dono: P3 e P8 antes das telas). Os **pacotes** de QR, câmera e cofre e as **permissões** continuavam sendo decisão do dono, para a fatia E; **a fatia E os escolheu sob a delegação do dono ("De prosseguimento"), reversíveis** (ver os resultados da fatia E).

## Resultados da fatia C (2026-12-14) — autoridade, condutor, geração e sucessão no núcleo

- **Feito** ([insight](../insights/2026-12-14-autoridade-e-sucessao-da-banda.md); commits `bf117e6`, `2895fd6` e `053c5d1`): capacidades por membro e comandos que a âncora confere, condutor com reemissão selada por par, geração da âncora no cabeçalho autenticado (fio 3), sucessor com cópia do estado e tomada com geração maior, rotação da chave do par (a cada renovação e quando o sucessor é trocado, desfeito ou removido). Estado do host e filiação em versão 3.
- **Provas:** o crate `band_link` foi de 71 para 126 testes (702 no workspace); **87 mutações** das regras, todas pegas (a primeira rodada deixou escapar 3, corrigidas); resposta conhecida do fio 3 recalculada fora do Rust; testes Dart de pareamento e transporte verdes contra o núcleo recompilado.
- **Mudou em relação ao texto da emenda (ponto 6, "Geração"):** a âncora antiga **não** se rebaixa mais ao ver uma geração maior no cabeçalho, porque essa geração é a que quem manda escreve e **um membro sem capacidade nenhuma derrubava a âncora com um número inventado** (achado C-1 da auditoria, provado por teste vermelho antes da correção). Agora ela só se rebaixa diante de uma **prova assinada pela chave da banda** (`prova_de_geracao`/`observar_geracao`); a geração do cabeçalho é só dica ao transporte. Também: `renovar` agora **troca** a chave do par (antes devolvia a mesma), o que interrompe a sessão do membro até a troca de cifra e receptor, e a antiga âncora que volta não tem lugar de músico e entra de novo por QR.
- **Auditoria** ([relatório](../audit/2026-12-14-autoridade-e-sucessao-da-banda.pdf)): 0 críticos e 0 altos; o médio **C-1 corrigido na entrega**; **1 médio em aberto, o C-4** (o sucessor leva a identidade da âncora e a semente da banda: decisão do dono entre manter e uma delegação assinada; um ex-sucessor hostil ainda assina provas de geração) e 1 baixo (C-5, cópia atrás da lista).
- **Não provado:** o salto extra pela âncora (não medido), aparelho físico, rede, Bluetooth; relé, condutor em campo, sucessor e entrega da prova de geração à âncora antiga no transporte (fatia D).

## Resultados da fatia D (2026-12-14) — o relé, o condutor e a sucessão no transporte

- **Feito** ([insight](../insights/2026-12-14-resolucao-dos-gaps-da-banda.md); commits `65400f4`, `7937d79`, `680be72`, `1254999`, `a8fbbe3`, `15ec8d8`, `ee66add`, `ce2b120`, `4f1b0ca`, `40374e7`, `95306d8`, `3638ff5`, `4715411`, `f8008d9`, `dbf1ec9` e `3899aae`): a âncora é um objeto só (UDP da sessão e TCP do pareamento na mesma porta) e retransmite o que o condutor publica; o que um membro manda é interpretado pelo `band_link` (texto da sessão, comando com a autoridade do autor, batida do condutor); a vigília passa a condução ao próximo que pode conduzir quando o condutor cala além de 500 ms (conferida a cada 100 ms); o membro troca a chave do par sem derrubar a sessão, renova ao perceber o silêncio da âncora e escuta o farol da âncora nova; o sucessor pede a cópia só se o estado mudou e a mantém por sondagem; a sucessora assume com farol e prova de geração à antiga. A mensagem 1 do handshake tem tamanho fixo (64 bytes de intenção).
- **O que a auditoria achou e a entrega corrigiu:** no Windows o `send` do UDP devolve 0 para o datagrama que vem logo depois de outro, e o código esquecia o destino (medido em VM Windows 11: 582 de 900 envios; destinos que receberam 4 e 14 de 300); uma fila (`envio_udp.dart`) espera o aviso de escrita. Era pré-existente (transporte da fatia B e `TransporteUnicast`) e só aparecia com mais de um destino. Também: uma segunda decisão para um pedido em entrega tirava da lista quem recebia a chave.
- **Decisões minhas, sob a delegação do dono ("trabalhe na resolução dos gaps"):** **C-4, manter** a confiança total do sucessor (a tela de designação avisa; reversível), porque reduzi-la exige que os membros aceitem uma segunda chave com certificado, uma mudança de fio e de handshake sem ganho enquanto o dono escolhe quem designa. O sucessor tem a mesma confiança que o aparelho do líder.
- **Mudou em relação ao texto da emenda:** a confirmação de entrega do pareamento é um datagrama **selado** com a chave do par (antes, o quadro em claro), e o endereço de um membro (e o da âncora, para o membro) só muda com **dois datagramas autênticos seguidos** do lugar novo.
- **Provas:** `band_link` com 133 testes, 717 no workspace, 409 no app; 98 mutações do núcleo e 85 do transporte, todas pegas. **Em dois aparelhos** (Mac como âncora, VM Windows com dois músicos, mesma LAN, quatro rodadas): sem perda, relé com mediana de 8 a 9 ms e p95 de 14 a 18 ms (o eco cru: mediana de 6 ms), passagem do condutor de 388 a 600 ms (critério da ADR-0035: < 800 ms; relé < 200 ms).
- **Auditoria** ([relatório](../audit/2026-12-14-resolucao-dos-gaps-da-banda.pdf)): 0 críticos e 0 altos; 11 gaps fechados, **A-11 mitigado, não fechado**, C-4 decidido, A-2, A-3, A-5 e A-13 para a fatia E.
- **Não provado:** oito aparelhos físicos, Wi-Fi com ponto de acesso, iOS e Android reais na banda, as telas, o cofre do sistema e as permissões.

## Resultados da fatia E (2026-12-14) — a banda na mão do músico

- **Feito** ([insight](../insights/2026-12-14-telas-e-cofre-da-banda.md); commits `1ee22cf`, `8dfbbe2`, `9ba2ff9`, `19f1512`, `bb3be76`, `7845447`, `5281a64`, `0b13b2d`, `3ba13b6` e `dad9719`): a tela Banda (criar, convidar por QR, decidir pedidos com o código de confirmação em destaque, conduzir, designar o sucessor com o aviso de confiança, sair), o cofre do sistema (`flutter_secure_storage`: Keychain e Keystore; **sem cofre a banda não nasce**, sem plano B em arquivo), o leitor de QR (`mobile_scanner`) com o texto do convite colado para quem não tem câmera, o desenho do QR (`qr_flutter`), as permissões (câmera opcional no Android, chaves de uso no iOS, sandbox do macOS com rede e câmera, e o backup do Android sem o cofre) e a tela de leitura seguindo a banda cifrada (o `TransporteUnicast` deixa de ser o caminho do app). **Sem mudança no Rust.**
- **O que a auditoria achou e a entrega corrigiu:** o backup automático do Android restauraria as preferências do cofre sem a chave do Keystore (N-5); o limite dos nomes conta bytes e a tela não o respeitava (N-6); o convite vencido seguia na tela (N-7).
- **Decisões minhas, sob a delegação do dono ("De prosseguimento"):** os três pacotes (reversíveis; o leitor é injetável, e trocar o `mobile_scanner` é uma mudança isolada); copiar o convite fica como a saída de quem não tem câmera.
- **Corrige a fatia D:** o **A-11** não fecha com o servidor só enquanto houver convite ativo, porque o mesmo ouvinte TCP atende a renovação, a saída e a cópia do sucessor dos membros. Segue mitigado.
- **Provas:** 510 testes no app, 211 numa VM Windows 11, 86 mutações novas (todas pegas), binários montados conferidos, e o pareamento feito pela tela entre o simulador iOS e o emulador Android.
- **Auditoria** ([relatório](../audit/2026-12-14-telas-e-cofre-da-banda.pdf)): 0 críticos, 0 altos e 0 médios em aberto; A-13, A-5, A-7, C-4 e A-2/A-3 fechados.
- **Não provado:** aparelho físico com câmera, oito aparelhos, Wi-Fi com ponto de acesso, a sessão de leitura entre dois aparelhos pela tela, o Bluetooth. O Android 17 com `targetSdk` 37 exige `ACCESS_LOCAL_NETWORK`; hoje o alvo é 36. **Medido em 2026-12-19:** Keystore real e backup/restauração reais no Android físico (motorola edge 50 neo), e unicast da sessão ao vivo com o app nas duas pontas entre Android físico (líder) e macOS (seguidor) na mesma Wi-Fi (mudanças p95 22,3 ms, 5/5 periódicos); Keychain real do iOS só em simulador (decisão do dono: iPhone físico fora).

## Resultados do fechamento dos gaps (2026-12-15) — o ouvinte, os nomes e o músico removido

- **Feito** ([insight](../insights/2026-12-15-fechamento-dos-gaps-da-banda.md)): o ouvinte TCP do pareamento corta a conexão calada em 3 s, devolve a vaga do handshake que a conexão larga (`Host::abandonar`) e recusa por 60 s o endereço que acumula 8 conexões sem desfecho; os nomes de fora recusam o formato invisível do Unicode 17.0.0 (menos U+200C e U+200D) e o nome só de junções, e o que já foi gravado abre como antes; o N-12 foi retratado por medição.
- **Corrige a fatia E:** o **N-12** estava errado: o músico removido descobre em cerca de 10 s (o olá de 3 s e o silêncio de 10 s da âncora disparam a renovação), medido em 9,9 a 11,8 s. E o critério do **A-11** mudou: o "teto por membro" não existe antes da mensagem 3 (o host só aprende a chave do músico ali); vale o endereço de origem e o tempo.
- **Auditoria** ([relatório](../audit/2026-12-15-fechamento-dos-gaps-da-banda.pdf)): 0 críticos, altos e médios; resíduos informativos N-13 (vários endereços), N-14 (junções invisíveis) e N-15 (banda antiga com formato no nome).
- **Não provado:** o simulador iOS nesta rodada, aparelho físico com câmera, oito aparelhos e Wi-Fi com ponto de acesso.

## Pontos decididos pelo dono (2026-12-14: aceitas as recomendações)

| Ponto | Opções | Decisão (a recomendação aceita) |
|---|---|---|
| **P1 · Validade do QR** | 5 min · 10 min · 1 h · 24 h | 10 min, escolhida pelo líder ao gerar (máximo 24 h) |
| **P2 · QR reutilizável no prazo** | uso único (ADR-0022) · reutilizável, com aprovação por pedido | reutilizável: a banda inteira lê o mesmo QR e cada pedido é aprovado à parte |
| **P3 · Host × líder da sessão** | o mesmo aparelho · separar (o admin delega a publicação) | o mesmo no alpha; separar na v1.1 — **revisto em 2026-12-14: sobe, antes das telas (emenda 2, aceita)** |
| **P4 · Como o líder reconhece quem pede** | nome do aparelho + código de 4 dígitos · só o nome | nome + código |
| **P5 · Onde mora a criptografia** | núcleo Rust (uma implementação; pede documentação de exportação na Apple) · APIs de cada sistema (sem essa documentação, três implementações) | núcleo Rust |
| **P6 · Iroh** | agora · depois (plano persistente) | depois |
| **P7 · Broadcast no iOS** | dispensar, usando unicast · pedir o entitlement à Apple | dispensar; pedir só se o S8 mostrar que o unicast não serve |
| **P8 · Perda do aparelho do host** | recriar a banda · transferir a banda a um membro antes · guardar cópia da chave da banda | recriar no alpha; transferência explícita na v1.1 — **revisto em 2026-12-14: sobe, antes das telas; a recomendação passa a ser o sucessor designado com cópia do estado (emenda 2, aceita)** |

## Referências

- [ADR-0022](0022-identidade-sincronizacao-e-backup.md) — identidade, Matrix e a emenda de ingresso por QR.
- [ADR-0035](0035-sessao-ao-vivo-na-lan.md) — a sessão ao vivo que esta ADR cifra.
- [ADR-0034](0034-backup-restauracao-e-agenda-no-calendario.md) — as chaves não entram no Backup em claro.
- [Termo de uso](../legal/termo-de-uso.md) — §12.1 prevê a Política de Privacidade (a criar).
- [E-006 · F5](../epics/E-006-palco-conectado.md) — as subtarefas do alpha da banda.
- [E-012 — Banda: membros, funções, liderança e compartilhamento](../epics/E-012-banda-membros-funcoes-lideranca-e-compartilhamento.md) — vínculo criado na triagem do PENDING de 2026-12-19.
