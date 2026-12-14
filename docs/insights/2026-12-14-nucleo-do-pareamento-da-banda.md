# O núcleo do pareamento da banda (`band_link`): convite por QR, aprovação do líder e sessão cifrada, só em Rust e provado sem aparelho (2026-12-14)

**Data:** 2026-12-14. **Pedido do dono:** "Pareamento por QR" (depois de aceitar a [ADR-0037](../adr/0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md) e a emenda 2 da ADR-0035). Este documento registra **a primeira fatia**: o núcleo Rust (`crates/band_link`). **Não é o pareamento inteiro** — ver a seção 5.

## 1. O que foi construído

Um crate novo, `crates/band_link` (3,8 mil linhas com testes), **puro**: recebe bytes e o instante (`agora`, em segundos Unix) e devolve bytes; não toca disco, rede, relógio nem processo. Quem guarda e quem transporta é a camada de cima. `unsafe` continua proibido (`unsafe_code = forbid` do workspace).

| Módulo | Papel |
|---|---|
| `identidade` | par X25519 do aparelho (chave estática do Noise), chave Ed25519 da banda, `Segredo` (zera ao descartar, `Debug` redigido), ids derivados |
| `convite` | o convite e o texto do QR (`kentron://banda/1/<base64url>`, menos de 200 caracteres, testado), validade, rotas (UDP ou BLE) |
| `host` | a banda no aparelho do líder: gera o convite, recebe o handshake, mostra o pedido, **aprova/recusa/remove**, troca a época, grava o estado durável |
| `musico` | escaneia, faz o handshake, espera o líder, **confere a resposta** e guarda a `Filiacao` |
| `banda` | a credencial: lista de membros assinada pela chave da banda |
| `sessao` | datagrama AEAD (XChaCha20-Poly1305) com cabeçalho autenticado e janela anti-repetição por remetente |
| `protocolo` | as mensagens que viajam dentro do Noise (intenção do músico, resposta do host) e o código de 4 dígitos |

Fluxo (todos os passos testados pela API pública, só por bytes): o líder chama `convidar` → o QR → o músico chama `Musico::iniciar` (mensagem 1) → o host responde (mensagem 2) → o músico envia a mensagem 3 e mostra o **código de 4 dígitos** → só aqui o líder vê o pedido (`Efeito::Pedido`) → `aprovar` devolve, cifrado pelo canal do handshake, a credencial e a chave da época → o músico guarda a `Filiacao` (permanente, sem depender do QR). **Renovar** (pedir a chave e a lista atuais) e **sair** são handshakes novos do próprio membro, autenticados pela chave estática dele, sem token. **Remover** sobe a época e troca a chave de sessão.

## 2. Refinamentos do desenho (nenhum muda uma decisão aceita da ADR-0037)

- **`band_id` autocertificado:** os 16 primeiros bytes de SHA-256("kentron-band-id-v1" ‖ chave pública Ed25519 da banda). Com isso o QR fixa a chave da banda sem campo extra, e a credencial recebida só passa se o `band_id` for o hash da chave que a assinou. Uma conferência separada "a chave da banda mudou" ficou **redundante** e foi removida (a mutação que a desligava escapou na primeira rodada, o que provou a redundância; seção 3).
- **Id do aparelho (u64):** 8 bytes de SHA-256("kentron-device-id-v1" ‖ chave X25519). Vai no cabeçalho da sessão e no nonce.
- **Prólogo do Noise:** `kentron-band/1` ‖ `band_id`. Um QR adulterado ou de outra banda não conclui nem a mensagem 1 (testado).
- **Intenções no payload da mensagem 1:** ingresso (token + nome) / renovação / saída; respostas do host dentro do canal: aprovado, recusado, renovado, não-membro, saiu. O músico exige que o tipo da resposta corresponda ao pedido (testado com um host escrito à mão, que fala certo no canal e responde errado).
- **Limites (constantes públicas):** validade do convite 10 min (padrão) a 24 h (máximo); 8 pedidos pendentes; 64 inícios por convite; 16 handshakes em curso; handshake vence em 60 s; pedido pendente vence em 10 min; 32 membros; 512 chaves efêmeras lembradas para recusar repetição; janela de 64 por (remetente, execução), até 256 janelas.
- **Convite:** um ativo por banda (gerar outro derruba o anterior **e os handshakes de ingresso em curso**; pedidos que já passaram da mensagem 3 continuam à espera do líder). Encerrar não apaga pedidos pendentes.
- **Remover é atômico:** tudo que pode falhar (contadores, entropia da chave nova) vem **antes** de mexer na lista; remover sem trocar a chave seria pior do que não remover. Contadores de versão e época usam `checked_add`.
- **Receptor:** guarda só a chave da época atual; época maior que a dele devolve "época nova" (dica para renovar), menor, "época antiga". A janela só é tocada **depois** do AEAD passar.
- **Estado durável × volátil:** `Host::codificar`/`Filiacao::codificar` saem para o cofre do sistema; convite, handshakes e pedidos **não** são gravados (reabrir o app encerra o convite).

## 3. Provas

- **65 testes** do crate (37 unitários + 28 de integração pela API pública), todos verdes; `cargo clippy --all-targets -D warnings` e `cargo fmt --check` limpos. O restante do workspace não regrediu (`cargo test --workspace --exclude band_link`): **571 testes verdes, 0 falhas** — `kentron_ffi` 127, `mir_engine` 279, `notation_bundle` 165 — e 5 ignorados que já eram.
- **Os testes que a ADR-0037 exige:** QR vencido, encerrado e de outro token recusados; reutilizado dentro do prazo gera pedidos separados; recusado não grava nada; removido não decifra a época nova (inclusive forçando a chave velha numa época nova); pacote repetido e de outra banda descartados; duas bandas na mesma rede não se misturam; fechar e reabrir mantém a banda e o membro continua podendo renovar depois do prazo do QR; o pedido só aparece ao líder depois da mensagem 3; chave efêmera repetida é descartada; host de outra banda e host falso não concluem.
- **Mutações:** `tools/mutacoes_band_link.py` desliga **31** regras de segurança, uma por vez, e exige reprovação por asserção; **31/31 pegas** e a suíte volta a verde com o arquivo restaurado e conferido por hash. Na primeira rodada **uma escapou** (a conferência redundante acima) e **quatro âncoras** deixaram de casar depois de um endurecimento — o script acusa as duas coisas em vez de passar em silêncio; as âncoras foram atualizadas e a redundante, removida. Uma mutação que não tinha teste real (a do tipo de resposta) revelou que o teste correspondente só exercia o caminho feliz; foi reescrito com o host manual.
- **Resposta conhecida do fio** (`sessao.rs`): os bytes de um datagrama cifrado foram **recalculados por uma implementação independente** — HChaCha20 em Python puro mais o ChaCha20-Poly1305 de outra biblioteca (`cryptography`), com a própria referência validada antes contra o vetor do rascunho IETF do XChaCha20-Poly1305 — e o crate produz exatamente esses bytes. Se um `cargo update` mudar o fio, o teste reprova.
- **Cadeia de suprimentos:** `cargo deny check` verde (advisories, bans, licenças, fontes). **Achado no caminho:** o `ed25519-dalek` 2.2.0 puxa o `curve25519-dalek` 4.1.3, que o banco de avisos marca com RUSTSEC-2026-0620 (backend AVX-512; só afeta compilação em nightly, que o projeto não usa). Em vez de ignorar o aviso, o crate usa o `ed25519-dalek` 3.0.0, que usa o `curve25519-dalek` 5.1.0 já presente por causa do `snow`; resultado: **uma só versão** da curva e do `digest 0.11` na árvore do crate, e nenhum `ignore` novo no `deny.toml`. O `Cargo.lock` só ganhou pacotes (nenhuma versão existente mudou).
- **Auditoria de segurança** ([relatório](../audit/2026-12-14-pareamento-da-banda.pdf), regra 5 do AGENTS): 0 críticos, 0 altos, **1 média**, 3 baixas, 5 informativas; ver a seção 4.

## 4. O que a auditoria achou (e que pede decisão)

**A-1 (média): o remetente é uma alegação dentro da banda.** Todos os membros compartilham a chave da época (decisão da ADR-0037, item 7); o AEAD prova "veio de alguém da banda", não "veio deste membro". Um membro aprovado, ou o cofre de um membro comprometido, escreve o cabeçalho com o remetente que quiser, **inclusive o do líder**. Não é defeito de implementação; é consequência do desenho. Está **executável** no teste `limite_conhecido_o_remetente_e_uma_alegacao_dentro_da_banda`. **Antes de a sessão cifrada governar o palco** é preciso autenticar o que só o líder pode mandar (chave por par derivada na aprovação, ou assinatura do líder) e fazer a tela ignorar o remetente alegado. Isso **altera o desenho aceito**, então é **decisão do dono** (emenda 1 da ADR-0037); nada foi alterado sozinho. **Hipótese a avaliar, não testada:** como o v1 é uma estrela em unicast com o host como líder (P3 da ADR-0037, ADR-0035 emenda 2), uma chave **por par** (host–membro, derivada do handshake da aprovação) cobriria as duas direções e **dispensaria a chave de grupo**; remover um membro seria apagar a chave dele, sem trocar a época dos demais. O custo é a troca de líder (que a ADR-0035 prevê) passar a exigir novo pareamento ou uma chave de grupo só para esse caso; isso precisa ser pesado na emenda. Os demais achados são de interface (o nome do pedido é livre; só o código de 4 dígitos amarra o pedido ao aparelho; o convite é portador e pode ser usado para ocupar a fila), de armazenamento (`codificar()` devolve segredo em claro; só o cofre do sistema serve) e de persistência (a janela anti-repetição fica na memória: depois de reiniciar o app, um datagrama capturado pode ser repetido uma vez, e o `seq` do app é a segunda barreira).

## 5. O que NÃO foi feito (e por isso F5.11 e F5.12 seguem abertas)

- **Ponte FFI** (`flutter_rust_bridge`) e o **Dart**: nada do núcleo é chamável pelo app ainda; os bindings não foram regerados.
- **Transporte do pareamento** (o handshake por UDP/TCP) e a **semeadura dos pares** do `TransporteUnicast` — sem ela o iOS físico ainda precisa do entitlement de multicast para descobrir.
- **Cifrar os datagramas da sessão no app** (hoje o JSON trafega em claro; o `Cifra`/`Receptor` existem e estão provados, mas não estão ligados).
- **Telas** (host: convite/QR/pedidos/membros/remover; músico: escanear/nome/espera), **textos** nos três ARBs, **pacotes** (`mobile_scanner`, `qr_flutter`, `flutter_secure_storage`), **permissões** (`Info.plist`, `AndroidManifest`) e o **cofre do sistema**.
- **Bluetooth** (S7, sem aparelho) e a **rede em celulares** (S8).
- **Medição de custo** do handshake e do tamanho do pacote no crate final (o spike mediu ≈ 0,23 ms e ≈ 99–110 KB com as mesmas bibliotecas; o crate novo acrescenta Ed25519 e não foi medido de novo).
- **Fuzzing:** a robustez dos parsers está provada por testes dirigidos (credencial com cada byte virado, cortada, com sobra), não por exploração aleatória.
- **Aparelho real:** nada disso rodou em celular; os testes simulam as duas pontas num processo, trocando bytes.

## 6. Encaminhamento

1. **Decisão do dono:** a emenda 1 da ADR-0037 para o A-1 (autenticar o que só o líder manda).
2. **Próxima fatia:** a ponte FFI (regerar os bindings; skill `empacotamento-rust-flutter`) e o transporte do pareamento em Dart, com a semeadura dos pares; depois as telas e o cofre.
3. Relatório próprio de auditoria quando a ponte, o transporte, as telas e o Bluetooth existirem.
