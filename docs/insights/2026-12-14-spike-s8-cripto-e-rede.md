# Spike S8 (ADR-0037) — criptografia e rede: o que se mediu sem aparelho

**Data:** 2026-12-14. **Escopo:** a metade do S8 que roda numa máquina de desenvolvimento. **Questão:** as bibliotecas candidatas da [ADR-0037](../adr/0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md) (`snow` para o handshake Noise `XK`, `chacha20poly1305` para a sessão) passam nos gates do projeto, reproduzem os vetores de teste, comportam-se como a ADR supõe e cabem no pacote?

**Não medido (exige aparelho, ver [S7](../runbooks/2026-12-14-spike-s7-bluetooth.md) e o fim deste documento):** unicast UDP entre celulares, Wi-Fi com isolamento, handshake e AEAD **em celular**, tamanho no `kentron_ffi` **real**, e `cargo deny` no workspace **real**. *(Atualização no mesmo dia: o tamanho no `kentron_ffi` real, o `deny` e as duplicatas no workspace real, a rota Mac → VM e a cripto em emulador/simulador foram medidos depois, no [insight de compatibilidade](2026-12-14-compatibilidade-da-adr-0037-digest-ble-e-aparelhos.md). Continuam sem medida os itens que só aparelho físico resolve.)*

O código do spike está em [`tools/spikes/s8-cripto`](../../tools/spikes/s8-cripto) e [`tools/spikes/s8-tamanho`](../../tools/spikes/s8-tamanho): fora do workspace de propósito (cada um tem o seu `[workspace]`), com versões exatas, sem `Cargo.lock`, e não entram no app.

## Evidências e hipóteses

### 1. As bibliotecas e os gates (medido)

| Item | Resultado |
|---|---|
| `snow` 0.10.3 | `Apache-2.0 OR MIT`; atualizada em 2026-12-01; 35 milhões de downloads (crates.io, 2026-12-14) |
| `chacha20poly1305` 0.11.0 | `Apache-2.0 OR MIT`; atualizada em 2026-08-05; 140 milhões de downloads |
| Features mínimas para `Noise_XK_25519_ChaChaPoly_BLAKE2s` | `default-features = false` + `default-resolver`, `use-chacha20poly1305`, `use-blake2`, `use-curve25519`, `use-getrandom`, `std`: **sem** AES-GCM nem SHA-2 |
| Grafo | **29 crates**, incluindo `syn`, `quote` e `rustc_version` do build (`cargo deny list`) |
| `cargo deny check` com o `deny.toml` **do projeto** | `advisories ok, bans ok, licenses ok, sources ok` (`cargo deny` 0.21.0) |
| Licenças fora da lista do projeto | `curve25519-dalek` e `subtle` são `BSD-3-Clause` (permitida); `r-efi` e `fiat-crypto` trazem `LGPL`/`BSD-1-Clause` **só como alternativa** de uma expressão `OR` com MIT/Apache, que o `deny` satisfaz |

**Duplicatas de versão (medido no `Cargo.lock` do projeto contra o do spike):** o projeto tem `digest 0.10.7`, `block-buffer 0.10.4`, `crypto-common 0.1.7` e `cpufeatures 0.2.17` (via `sha2 0.10.9`); as bibliotecas pedem `digest 0.11.3`, `block-buffer 0.12.2`, `crypto-common 0.2.2` e `cpufeatures 0.3.2`. Integrar traria **duas versões** de cada uma. O `deny.toml` está em `multiple-versions = "warn"`, então avisa e não reprova. **A medir no workspace real** (a tabela do item 5 mede as bibliotecas sozinhas, sem essas duplicatas).

### 2. Vetores de teste (medido, com o limite dito)

- **Noise (`snow`):** a suíte do próprio `snow`, rodada de uma cópia da fonte publicada, com `--features vector-tests`: **3 testes passaram** (`cacophony`, `snow`, `snow-extended`). O protocolo exato escolhido aparece **1 vez** em `cacophony.txt`, **1** em `snow.txt` e **0** em `snow-extended.txt`. Rodou com as features **padrão** da biblioteca, não com as reduzidas; o código de X25519, ChaCha20-Poly1305 e BLAKE2s é o mesmo nos dois casos.
- **AEAD (`chacha20poly1305`):** a suíte do próprio pacote, **11 testes**, incluindo os vetores **Wycheproof** de aprovação e de falha para `ChaCha20Poly1305` e `XChaCha20Poly1305`: todos passaram.

### 3. Testes do desenho da ADR (medido)

Dez testes em `tools/spikes/s8-cripto/src/lib.rs`, todos verdes:

- **Caminho feliz:** as 3 mensagens do XK fecham; o host leu token e nome na mensagem 1; **o hash do handshake é igual nos dois lados e gera o mesmo código de 4 dígitos**; o host só conhece a chave do músico depois da mensagem 3, e o músico usa a chave do host que veio "do QR".
- **Host falso:** quem responde com **outra** chave estática **não consegue ler** a mensagem 1.
- **Mensagem 1 adulterada** (1 bit): recusada.
- **Sessão:** cifrar e decifrar com cabeçalho autenticado; **outra banda, outra época, outro remetente, outro contador, bit virado e pacote cortado** são todos recusados.
- **Removido não decifra a época nova:** com a chave da época 1 não se lê o pacote da época 2, nem fingindo a época 1 no cabeçalho.
- **Nonce:** não repete entre contadores, execuções e remetentes.
- **O código muda a cada pareamento:** em 50 pareamentos saíram mais de 40 códigos distintos (mede variedade, não a conferência).

**Prova de que o teste reprova** (mutação manual, numa cópia): remover o cabeçalho autenticado derrubou `sessao_rejeita_cabecalho_chave_e_corte`; tornar o nonce constante derrubou `nonce_nao_repete_entre_contadores_e_execucoes`; trocar a chave do host por uma errada derrubou o caminho feliz. O teste do nonce **passava com o nonce constante** na primeira versão (o texto cifrado diferia só pelo cabeçalho) e foi reforçado para comparar o nonce e o fluxo de cifra.

### 4. Três achados que mudam a implementação (medido)

1. **A mensagem 1 do XK pode ser repetida** (propriedade do padrão Noise). Medido: o host **aceita** a mensagem 1 gravada e reenviada, mas **não conclui** o handshake com uma mensagem 3 forjada. Limite: o teste usou lixo do tamanho certo; ele mostra que não conclui sem mensagem 3 válida, não prova nada contra quem tenha as chaves. **Consequência:** o pedido **só pode aparecer ao líder depois da mensagem 3** (handshake completo), e o host descarta chave efêmera repetida por token, senão uma repetição enche a fila de pedidos.
2. **A foto do QR dá o direito de pedir, e o nome do aparelho é livre.** Quem fotografa o QR tem a chave do host e o token, completa o handshake e cria um pedido pendente, que pode se chamar "Violão do João". O que distingue o pedido verdadeiro do falso é o **código de 4 dígitos**: o líder precisa **conferi-lo na tela de quem está na frente dele**. Sem essa conferência, nome falso passa. A tela de aprovação tem de dizer isso.
3. **A mensagem 1 não tem sigilo futuro** (o payload com token e nome vai cifrado sob a chave estática do host: protege de quem escuta, mas quem obtiver a chave do host depois lê o que foi gravado). Aceitável: o token vale minutos e o nome não é segredo.

### 5. Tamanhos e tempos (medido)

- **Mensagens do XK:** 79 B (31 B de payload), 48 B e 64 B: **191 B** no total. Cada uma cabe num datagrama. Por Bluetooth com o MTU mínimo (20 B úteis) seriam cerca de 4 + 3 + 4 escritas; com MTU negociado, uma por mensagem.
- **Pacote de sessão:** cabeçalho em claro de 44 B (banda 16, época 4, remetente 8, execução 8, contador 8) + payload + **tag de 16 B**. O nonce de 24 B sai do cabeçalho e **não viaja**. Acréscimo: **60 B por pacote**.
- **Tempo, num Mac Apple Silicon** (`--release`, 2 000 repetições): handshake completo (os dois lados e a geração das duas chaves) **232–245 µs**; cifrar + decifrar 120 B **≈ 1,07 µs**. **Em celular não foi medido.**
- **Tamanho** (`cdylib` mínimo com `std`, perfil release do workspace, `strip` depois; baseline com e sem as bibliotecas): 

| Alvo | sem | com | acréscimo | acréscimo com `gzip -9` |
|---|---|---|---|---|
| iOS arm64 | 299 536 B | 398 200 B | **≈ 99 KB** | ≈ 47 KB |
| Android arm64 | 307 736 B | 418 200 B | **≈ 110 KB** | ≈ 52 KB |

Limites: um `cdylib` de teste, não o `kentron_ffi`; sem LTO, como o workspace; a primeira medida (baseline **sem** `std`) deu +365 KB no iOS e foi **descartada**, porque comparava o programa com e sem o runtime.

### 6. Rede (parcial)

- Um datagrama UDP **unicast** enviado por um processo Python desta máquina ao **gateway**, ao **próprio Mac** e ao **localhost** (porta 40485) **não deu erro** no `sendto`. Isso **não diagnostica** a falha de 2026-12-11 (macOS → VM Windows, `No route to host` com `ping` funcionando) e `sendto` sem erro não prova entrega.
- **Hipótese não testada:** a permissão de **rede local** do macOS do processo que enviou (`EHOSTUNREACH` é o sintoma conhecido quando ela falta). **O que a refutaria:** repetir o envio da mesma máquina à VM com um binário que tenha a permissão e outro que não tenha, com `tcpdump` na VM. Enquanto isso, o risco do unicast **continua aberto**.
- **Atualização (2026-12-14, terminal real do dono):** a sonda do Mac à VM (`tools/spikes/s8-rede`) **não reproduziu** a falha: 18 de 18 datagramas chegaram (unicast em quatro variantes, broadcast e multicast) e o TCP local funcionou. A causa de 2026-12-11 segue **desconhecida**; a hipótese acima **não foi testada** (não se repetiu com e sem a permissão). Detalhes e limites no [insight de compatibilidade](2026-12-14-compatibilidade-da-adr-0037-digest-ble-e-aparelhos.md), item 7.

### 7. Pacotes Flutter que o S7 vai exercitar (metadados públicos do pub.dev em 2026-12-14; **não provados em aparelho**)

| Pacote | Versão | Licença | Papéis | Plataformas declaradas |
|---|---|---|---|---|
| `bluetooth_low_energy` | 6.2.1 | MIT | central **e** periférico | Android, iOS, macOS, Windows, Linux (o periférico em **quatro** das cinco: **só o Linux não tem**, conferido no README em 2026-12-14) |
| `universal_ble` | 3.4.2 | BSD-3-Clause | central e modo periférico | Android, iOS, macOS, Windows |
| `ble_peripheral_plus` | 2.5.4 | MIT | só periférico | Android, iOS, macOS, Windows |
| `flutter_blue_plus` | 2.3.17 | **licença própria: uso comercial pede licença paga** | só central | — |

**`flutter_blue_plus` está fora:** a página do pacote diz que o uso por organização com fins lucrativos exige uma **licença comercial**, o que não cabe num projeto Apache-2.0 e fica fora da política de licenças da [ADR-0001](../adr/0001-licenca-apache-2-0.md). A ADR-0037 só o citava como exemplo de pacote que é central apenas.

Para a leitura do QR e o cofre de chaves, também no pub.dev: `mobile_scanner` 7.5.1 (BSD-3, Android/iOS/macOS), `qr_flutter` 4.1.0 (BSD-3, **última publicação em 2023-05**) e `flutter_secure_storage` 11.2.0 (BSD-3, Android/iOS/macOS/Windows/Linux). A escolha é da implementação.

## Alternativas e crítica

- **Aceitar `snow` + `chacha20poly1305` como estão (proposto).** Ganho: padrão sem variação, vetores públicos, licenças compatíveis, +50 KB compactados. Custo: duas versões de `digest` e afins no workspace. **O que refutaria:** o `cargo deny`/`cargo tree` do workspace real mostrar conflito de versão que não se resolva, ou o tamanho no `kentron_ffi` real passar muito do medido. **Resultado (mesmo dia, em cópia do workspace real): não refutou** (nenhuma versão existente mudou; +≈110 KB; testes existentes iguais): [insight de compatibilidade](2026-12-14-compatibilidade-da-adr-0037-digest-ble-e-aparelhos.md).
- **Usar só `chacha20poly1305` e escrever o handshake à mão.** Rejeitada: é exatamente o que a ADR-0037 evita ("padrão Noise sem variação").
- **Medir o tamanho no `kentron_ffi` agora.** Seria mais fiel, mas exige mexer no `Cargo.toml` do workspace antes do aceite da implementação e compilar o núcleo inteiro (ONNX incluído) para dois alvos; fica para a F5.12.

## Encaminhamento

- **O que o spike resolve:** as duas bibliotecas passam no `deny` do projeto e nos vetores públicos; o desenho da ADR se comporta como dito nos 10 testes; o custo de pacote é ≈ 100 KB.
- **O que continua aberto:** unicast entre celulares e numa Wi-Fi com isolamento; handshake e AEAD em celular. Exigem aparelho: o S8 de rede só fecha com ele. (Duplicatas, tamanho e `deny` no workspace real, a cripto em emulador/simulador e a rota Mac → VM foram tratados no insight de compatibilidade; a causa da falha de 2026-12-11 segue desconhecida.)
- **Aparelhos nesta máquina (2026-12-14):** `flutter devices` lista só o macOS; nenhum Android conectado. Existem o AVD `kentron` (Android 16 arm64) e simuladores iOS 27.2, **desligados** (usados depois para rodar a cripto, e encerrados). Emulador e simulador não fazem BLE e não são aparelho físico.
- **Refinamentos que entram na implementação** (registrados na ADR-0037, seção "Resultados dos spikes"; nenhuma decisão aceita muda): o pedido só aparece depois da mensagem 3; chave efêmera repetida é descartada; a tela de aprovação manda conferir o código no aparelho de quem pede.
- **Insight não decide:** a escolha final das bibliotecas e dos pacotes Flutter é da implementação (F5.11 a F5.14), com este documento como entrada.
