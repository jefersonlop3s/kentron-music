# O núcleo do pareamento da banda (`band_link`): convite por QR, aprovação do líder e sessão cifrada, só em Rust e provado sem aparelho (2026-12-14)

**Data:** 2026-12-14. **Pedido do dono:** "Pareamento por QR" (depois de aceitar a [ADR-0037](../adr/0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md) e a emenda 2 da ADR-0035). Este documento registra **a primeira fatia**: o núcleo Rust (`crates/band_link`). **Não é o pareamento inteiro** — ver a seção 5.

**Atualizado depois da emenda 1 (2026-12-14, "Aceitar emenda 1"):** a primeira versão deste núcleo usava uma chave de sessão de grupo com época; a auditoria achou que isso deixava o remetente forjável por qualquer membro (A-1), e o dono aceitou a chave **por par** host–membro. O texto abaixo já descreve o núcleo **depois** da emenda; a seção 4 conta o que mudou e o que custou.

## 1. O que foi construído

Um crate novo, `crates/band_link` (≈ 4,0 mil linhas com testes), **puro**: recebe bytes e o instante (`agora`, em segundos Unix) e devolve bytes; não toca disco, rede, relógio nem processo. Quem guarda e quem transporta é a camada de cima. `unsafe` continua proibido (`unsafe_code = forbid` do workspace).

| Módulo | Papel |
|---|---|
| `identidade` | par X25519 do aparelho (chave estática do Noise), chave Ed25519 da banda, `Segredo` (zera ao descartar, `Debug` redigido), ids derivados |
| `convite` | o convite e o texto do QR (`kentron://banda/1/<base64url>`, menos de 200 caracteres, testado), validade, rotas (UDP ou BLE) |
| `host` | a banda no aparelho do líder: gera o convite, recebe o handshake, mostra o pedido, **aprova/recusa/remove**, guarda a chave de cada par, sela (`selar_para`) e abre (`abrir`) a sessão por membro, grava o estado durável |
| `musico` | escaneia, faz o handshake, espera o líder, **confere a resposta** e guarda a `Filiacao` |
| `banda` | a credencial: lista de membros assinada pela chave da banda |
| `sessao` | datagrama AEAD (XChaCha20-Poly1305) sob a chave **do par**, com cabeçalho autenticado e janela anti-repetição por execução do remetente |
| `protocolo` | as mensagens que viajam dentro do Noise (intenção do músico, resposta do host) e o código de 4 dígitos |

Fluxo (todos os passos testados pela API pública, só por bytes): o líder chama `convidar` → o QR → o músico chama `Musico::iniciar` (mensagem 1) → o host responde (mensagem 2) → o músico envia a mensagem 3 e mostra o **código de 4 dígitos** → só aqui o líder vê o pedido (`Efeito::Pedido`) → `aprovar` gera uma chave de 256 bits só daquele membro e devolve, cifrado pelo canal do handshake, a credencial e essa chave → o músico guarda a `Filiacao` (permanente, sem depender do QR). **Renovar** (pedir a chave e a lista atuais) e **sair** são handshakes novos do próprio membro, autenticados pela chave estática dele, sem token. **Remover** apaga a chave do par daquele membro (e o estado volátil dele) e sobe a versão da lista; os outros membros não trocam nada. Depois, o host não sela para o removido nem abre o que ele manda.

## 2. Refinamentos do desenho (nenhum muda uma decisão aceita da ADR-0037)

- **`band_id` autocertificado:** os 16 primeiros bytes de SHA-256("kentron-band-id-v1" ‖ chave pública Ed25519 da banda). Com isso o QR fixa a chave da banda sem campo extra, e a credencial recebida só passa se o `band_id` for o hash da chave que a assinou. Uma conferência separada "a chave da banda mudou" ficou **redundante** e foi removida (a mutação que a desligava escapou na primeira rodada, o que provou a redundância; seção 3).
- **Id do aparelho (u64):** 8 bytes de SHA-256("kentron-device-id-v1" ‖ chave X25519). Vai no cabeçalho da sessão e no nonce.
- **Prólogo do Noise:** `kentron-band/1` ‖ `band_id`. Um QR adulterado ou de outra banda não conclui nem a mensagem 1 (testado).
- **Intenções no payload da mensagem 1:** ingresso (token + nome) / renovação / saída; respostas do host dentro do canal: aprovado, recusado, renovado, não-membro, saiu. O músico exige que o tipo da resposta corresponda ao pedido (testado com um host escrito à mão, que fala certo no canal e responde errado).
- **Limites (constantes públicas):** validade do convite 10 min (padrão) a 24 h (máximo); 8 pedidos pendentes; 64 inícios por convite; 16 handshakes em curso; handshake vence em 60 s; pedido pendente vence em 10 min; 32 membros; 512 chaves efêmeras lembradas para recusar repetição; janela de 64 por execução do remetente, até 256 janelas por receptor.
- **Convite:** um ativo por banda (gerar outro derruba o anterior **e os handshakes de ingresso em curso**; pedidos que já passaram da mensagem 3 continuam à espera do líder). Encerrar não apaga pedidos pendentes.
- **Aprovar e remover são atômicos:** tudo que pode falhar (o contador da versão e, ao aprovar, a entropia da chave do par) vem **antes** de mexer na lista; o contador usa `checked_add` e, no teto, recusa sem mudar nada. Cada aprovação gera chave **nova**, inclusive para o aparelho que volta.
- **Receptor:** um por par; guarda a chave do par e **um só remetente esperado** (o host, no músico; o membro, no host), conferido **antes** de decifrar. A janela só é tocada **depois** do AEAD passar. O host acha o membro **na lista** pelo remetente do cabeçalho e usa o receptor daquele membro; remetente fora da lista dá `Desconhecido`.
- **Estado durável × volátil:** `Host::codificar`/`Filiacao::codificar` saem para o cofre do sistema; convite, handshakes e pedidos **não** são gravados (reabrir o app encerra o convite).

## 3. Provas

- **71 testes** do crate (42 unitários + 29 de integração pela API pública; eram 65 antes da emenda 1), todos verdes; `cargo clippy --all-targets -D warnings` e `cargo fmt --check` limpos. O restante do workspace não regrediu (`cargo test --workspace --exclude band_link`): **571 testes verdes, 0 falhas** — `kentron_ffi` 127, `mir_engine` 279, `notation_bundle` 165 — e 5 ignorados que já eram.
- **Os testes que a ADR-0037 exige:** QR vencido, encerrado e de outro token recusados; reutilizado dentro do prazo gera pedidos separados; recusado não grava nada; removido não fala nem ouve (o host apaga a chave do par: com ela na mão, o que ele manda não abre e o host não sela mais para ele) e quem ficou segue na sessão sem renovar; o aparelho que volta ganha chave nova e a velha deixa de abrir; membro que sela como o líder ou como outro membro não decifra no destino; pacote repetido e de outra banda descartados; duas bandas na mesma rede não se misturam; fechar e reabrir mantém a banda e o membro continua podendo renovar depois do prazo do QR; o pedido só aparece ao líder depois da mensagem 3; chave efêmera repetida é descartada; host de outra banda e host falso não concluem.
- **Mutações:** `tools/mutacoes_band_link.py` desliga **38** regras de segurança, uma por vez, e exige reprovação por asserção; **38/38 pegas** na rodada depois da emenda 1 (eram 31: seis saíram junto com a época e treze entraram para a chave por par — apagar a chave ao remover, o estado volátil, a chave nova a cada aprovação, a mesma chave para todos, o remetente achado pela lista, a banda do datagrama no host, o remetente esperado do receptor, o teto da versão ao remover, o cofre que guarda as chaves e a filiação que só sela para quem está na lista); a suíte volta a verde com os arquivos restaurados e conferidos por hash. **Na primeira versão (antes da emenda), na primeira rodada, uma escapou** (a conferência redundante acima) e **quatro âncoras** deixaram de casar depois de um endurecimento — o script acusa as duas coisas em vez de passar em silêncio; as âncoras foram atualizadas e a redundante, removida. Uma mutação que não tinha teste real (a do tipo de resposta) revelou que o teste correspondente só exercia o caminho feliz; foi reescrito com o host manual.
- **Resposta conhecida do fio** (`sessao.rs`): os bytes de um datagrama cifrado (**de novo, para o fio v2**: cabeçalho de 41 bytes, sem época) foram **recalculados por uma implementação independente** — HChaCha20 em Python puro mais o ChaCha20-Poly1305 de outra biblioteca (`cryptography`), com a própria referência validada antes contra o vetor do rascunho IETF do XChaCha20-Poly1305 — e o crate produz exatamente esses bytes. Se um `cargo update` mudar o fio, o teste reprova.
- **Cadeia de suprimentos:** `cargo deny check` verde (advisories, bans, licenças, fontes). **Achado no caminho:** o `ed25519-dalek` 2.2.0 puxa o `curve25519-dalek` 4.1.3, que o banco de avisos marca com RUSTSEC-2026-0620 (backend AVX-512; só afeta compilação em nightly, que o projeto não usa). Em vez de ignorar o aviso, o crate usa o `ed25519-dalek` 3.0.0, que usa o `curve25519-dalek` 5.1.0 já presente por causa do `snow`; resultado: **uma só versão** da curva e do `digest 0.11` na árvore do crate, e nenhum `ignore` novo no `deny.toml`. O `Cargo.lock` só ganhou pacotes (nenhuma versão existente mudou).
- **Auditoria de segurança** ([relatório](../audit/2026-12-14-pareamento-da-banda.pdf), regra 5 do AGENTS): na primeira versão, 0 críticos, 0 altos, **1 média** (A-1), 3 baixas e 5 informativas; **reauditoria depois da emenda 1: 0 críticos, 0 altos, 0 médias em aberto (A-1 corrigido), 3 baixas e 6 informativas** (A-10 é novo); ver a seção 4.

## 4. O que a auditoria achou (e que pede decisão)

**A-1 (média): o remetente era uma alegação dentro da banda — fechado pela emenda 1.** Na primeira versão todos os membros compartilhavam a chave da época (decisão da ADR-0037, item 7): o AEAD provava "veio de alguém da banda", não "veio deste membro", e um membro aprovado (ou o cofre de um membro comprometido) escrevia o cabeçalho com o remetente que quisesse, **inclusive o do líder**. Não era defeito de implementação, era consequência do desenho, então a correção alterou o desenho aceito e foi **decisão do dono**: a hipótese que o relatório anterior deixou (uma chave **por par**, que cobriria os dois sentidos e dispensaria a chave de grupo) foi aceita em 2026-12-14 ("Aceitar emenda 1") e implementada.

**O que mudou:** (1) o host gera uma chave aleatória de 256 bits por membro na aprovação e a entrega dentro do canal Noise — **não derivada** do hash do handshake, porque esse hash é público para quem observa; (2) a mesma chave vale nos dois sentidos, e o nonce (remetente, execução, contador) não repete porque os remetentes diferem; (3) **sem época e sem chave de grupo**: a credencial e a entrega perderam o campo, e o fio e os estados do host e da filiação foram à versão 2 (nada tinha sido publicado); (4) `Host::selar_para`/`Host::abrir` por membro e `Filiacao::cifra`/`receptor` no lugar do par `cifra`/`receptor` único do host; (5) remover é apagar a chave do par, sem trocar nada para os outros; (6) o teste do limite conhecido (`limite_conhecido_o_remetente_e_uma_alegacao_dentro_da_banda`) saiu e entraram testes que provam a recusa da forja.

**O que custou (registrado na ADR, seção Emenda 1):** a **troca de líder** da ADR-0035 passa a exigir novo pareamento (no alpha o host é o líder, P3; a transferência é depois do alpha, P8; **revistos pela emenda 2**) e o **broadcast não pode levar estado cifrado**, porque um datagrama é selado para um membro só (novo achado **A-10**): o broadcast fica só para a descoberta, e o transporte do pareamento precisa **semear os pares**. O host passa a guardar até 32 chaves de par no estado durável, no mesmo cofre da semente da banda. Sem sigilo de encaminhamento enquanto o par existir (a renovação devolve a mesma chave).

Os demais achados são de interface (o nome do pedido é livre; só o código de 4 dígitos amarra o pedido ao aparelho; o convite é portador e pode ser usado para ocupar a fila), de armazenamento (`codificar()` devolve segredo em claro; só o cofre do sistema serve) e de persistência (a janela anti-repetição fica na memória: depois de reiniciar o app, um datagrama capturado pode ser repetido uma vez, e o `seq` do app é a segunda barreira).

## 5. O que NÃO foi feito (e por isso F5.11 e F5.12 seguem abertas)

- **Ponte FFI** (`flutter_rust_bridge`) e o **Dart**: nada do núcleo é chamável pelo app ainda; os bindings não foram regerados.
- **Transporte do pareamento** (o handshake por UDP/TCP) e a **semeadura dos pares** do `TransporteUnicast` — sem ela o iOS físico ainda precisa do entitlement de multicast para descobrir.
- **Cifrar os datagramas da sessão no app** (hoje o JSON trafega em claro; o `Cifra`/`Receptor` existem e estão provados, mas não estão ligados).
- **Telas** (host: convite/QR/pedidos/membros/remover; músico: escanear/nome/espera), **textos** nos três ARBs, **pacotes** (`mobile_scanner`, `qr_flutter`, `flutter_secure_storage`), **permissões** (`Info.plist`, `AndroidManifest`) e o **cofre do sistema**.
- **Bluetooth** (S7, sem aparelho) e a **rede em celulares** (S8).
- **Medição de custo** do handshake e do tamanho do pacote no crate final (o spike mediu ≈ 0,23 ms e ≈ 99–110 KB com as mesmas bibliotecas; o crate novo acrescenta Ed25519 e não foi medido de novo).
- **Fuzzing:** a robustez dos parsers está provada por testes dirigidos (credencial com cada byte virado, cortada, com sobra), não por exploração aleatória.
- **Troca de líder:** não existe (custo da emenda 1); e o **transporte unicast por par** — selar para cada membro, nunca um datagrama para todos — ainda não foi escrito.
- **Aparelho real:** nada disso rodou em celular; os testes simulam as duas pontas num processo, trocando bytes.

## 6. Encaminhamento

1. **Decidido:** a emenda 1 da ADR-0037 (aceita em 2026-12-14) e implementada no núcleo; o A-1 está fechado.
2. **Próxima fatia (não iniciada; depende de o dono mandar):** a ponte FFI (regerar os bindings; skill `empacotamento-rust-flutter`) e o transporte do pareamento em Dart, com a semeadura dos pares e o broadcast só para descobrir (A-10); depois as telas e o cofre.
3. Relatório próprio de auditoria quando a ponte, o transporte, as telas e o Bluetooth existirem.
