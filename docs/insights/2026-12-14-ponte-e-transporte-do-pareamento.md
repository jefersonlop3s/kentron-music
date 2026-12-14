# A ponte FFI e o transporte do pareamento da banda: o núcleo chega ao app, ainda sem tela (2026-12-14)

**Data:** 2026-12-14. **Pedido do dono:** "Prossiga" (depois da emenda 1 da [ADR-0037](../adr/0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md)), com o roteiro "a ponte FFI e o transporte do pareamento em Dart, já semeando os pares". Este documento registra a **fatia B**: a segunda do pareamento, depois do [núcleo em Rust](2026-12-14-nucleo-do-pareamento-da-banda.md). **Não é o pareamento inteiro** — ver a seção 6.

## 1. O que foi construído

| Peça | Onde | Papel |
|---|---|---|
| A ponte | `crates/kentron_ffi/src/banda.rs` (≈ 850 linhas com testes) | expõe o `band_link` ao Dart em **objetos opacos** (`AparelhoDaBanda`, `HostDaBanda`, `MusicoEmEntrada`, `FiliacaoDaBanda`, `CifraDaSessao`, `ReceptorDaSessao`) e em dados por valor; bindings regerados (`flutter_rust_bridge` 2.13.0, módulo novo em `rust_input`) |
| O pareamento em Dart | `apps/kentron_app/lib/src/stage/pareamento_da_banda.dart` | `ServidorDePareamento` (líder) e `conversarComOHost`/`entrarNaBanda` (músico): o handshake em **TCP**, com a aprovação do líder |
| A sessão cifrada | `apps/kentron_app/lib/src/stage/transporte_da_banda.dart` | `TransporteDoLider` e `TransporteDoMembro`: a sessão da ADR-0035 em **unicast selado por par**, atrás da mesma interface `TransporteDeSessao` — o `PublicadorDeSessao` e o `SeguidorDeSessao` **não mudaram** |
| As provas | `test/banda_pareamento_test.dart`, `test/transporte_da_banda_test.dart`, `test/suporte/banda_de_teste.dart`, `tools/mutacoes_transporte_da_banda.py` | 21 testes Dart com a ponte real e soquetes de verdade; 21 mutações |

Mudança no núcleo, a única: o `PedidoVisivel` ganhou a **chave pública do aparelho que pede** (já autenticada pelo handshake), para o transporte ligar o endereço de quem pediu ao membro que vai existir.

## 2. As decisões de desenho (as marcadas "minha" são para o dono confirmar ou recusar)

1. **A fronteira.** O estado fica no Rust; o Dart guarda referências. **Segredo só sai por três métodos de nome `para_o_cofre`** (a identidade do aparelho, o estado do host com a chave de cada par, a filiação do músico). Nada na ponte lê o relógio, abre arquivo ou socket: `agora` entra como argumento. Os ids que cruzam são texto hexadecimal (o `u64` do Rust vira `BigInt` no Dart, ruim como chave de mapa). Os métodos são síncronos (custam microssegundos).
2. **O pareamento em TCP, no mesmo número de porta do UDP da sessão (minha decisão).** O QR traz uma rota `host:porta`; o pareamento usa essa porta em **TCP** e a sessão, depois, em **UDP**. Escolhi TCP porque o músico fica **conectado** enquanto o líder decide (até 10 min), a perda de um pacote não obriga o handshake a recomeçar (o host recusa a chave efêmera repetida, então um UDP com retransmissão exigiria cache de respostas nos dois lados) e a queda é visível. O custo: a rota do convite se chama `Rota::Udp`, e o pareamento a usa em TCP; os bytes do protocolo são os mesmos (ADR-0037, item 8), mas a ADR não dizia isso. Se o dono preferir UDP puro, muda o transporte, não a ponte nem o núcleo.
3. **A confirmação de entrega (minha decisão).** Aprovar muda o estado do host (o músico vira membro, com uma chave que só ele deve ter); se a resposta se perde, o líder fica com um membro que nunca recebeu a chave. Por isso o host **grava o estado antes de responder** e só mantém o membro se o músico confirma o recebimento (um quadro de 3 bytes que também diz a porta UDP dele). Sem confirmação, ou com confirmação de forma errada, o host **remove** o membro e regrava. O custo: se só a confirmação se perde, o músico (que tem a chave) volta como não membro e escaneia de novo. A confirmação não é autenticada (A-12 da auditoria).
4. **Por que não "semear o `TransporteUnicast`", como estava no roteiro.** O `TransporteUnicast` envia o **mesmo texto a todos os pares**, aprende o par de **qualquer** remetente que fale o protocolo e leva `String` (UTF-8), não bytes. Com a chave por par um datagrama é selado para **um** membro, então esse transporte não serve de base: seriam N datagramas por publicação, só um abrindo em cada destino, e o endereço aprendido sem autenticar. Os dois transportes novos são **unicast por construção**: o líder sela uma vez por membro e manda só ao endereço dele; o endereço vem da **semente do pareamento** (o músico diz a porta UDP na confirmação) e só se move com um datagrama **autenticado e inédito**; **não há caminho de broadcast**. O `TransporteUnicast` segue para a sessão sem banda e para a tela, até a fatia de telas.
5. **O "olá" do membro.** O membro manda ao host um datagrama selado de presença ao abrir e a cada 3 s (o `PublicadorDeSessao` o ignora, não é `estado` nem `ack`): é como o host aprende e reaprende o endereço dele se a rede mudar.

## 3. O que foi provado, com o que foi medido

- **Testes.** 7 do adaptador Rust (hexadecimal, instante, o pareamento inteiro pela ponte e pelo cofre, entrada ruim sem pânico, o `Debug` do convite) e **21 em Dart** com o `cdylib` real: **pareamento** (11: entra com código conferido, recusa, o músico que some não pode ser aprovado, sem confirmação / confirmação errada / curta o membro sai, lixo no fio, teto de 2 conexões, convite encerrado, QR que não é da banda, renovar/sair/não membro) e **sessão** (10: dois músicos seguem e confirmam, o texto não aparece no datagrama, a semente dá o endereço antes de qualquer "olá", semente de não membro ou do host ignorada, removido não ouve nem fala, forjado/curto/lixo descartados, repetido descartado, selado para outro não abre, membro não se passa pelo host, datagrama de outra banda, a porta do QR serve TCP e UDP).
- **Mutações.** 21 (8 do pareamento e 6 do transporte em Dart, 7 do adaptador em Rust), **todas pegas por asserção**, arquivos restaurados conferidos por hash.
- **Resto da bateria.** `cargo test --workspace` 647 passam, 0 falham, 5 ignorados; `cargo clippy --all-targets -D warnings` e `cargo fmt --check` limpos; `cargo deny check` limpo (o `Cargo.lock` ganhou **uma** linha, a dependência da ponte no `band_link`); `flutter analyze` sem achados; `flutter test` 361 passam, 5 pulados (os de `telas_retrato_test.dart`, que dependem de uma variável de ambiente; não são desta entrega).
- **Os bindings regeram de forma idempotente** (mesmo `shasum` de `frb_generated.rs` e dos `.dart` ao regerar sem mudar a API).

## 4. O que deu errado no caminho

- **Um enum com dados na ponte** (`EfeitoDaMensagem3::{Pedido, Resposta}`) fez o gerador pedir o pacote `freezed` no app. Virou uma struct com dois `Option`, sem dependência nova.
- **`ler_convite` saiu `Future`** (o gerador torna assíncrona toda função livre sem `#[frb(sync)]`); o analisador acusou onde eu a usava como valor. Marcada `sync`.
- **O rustc avisava `unexpected_cfgs` (`frb_expand`)** em cada atributo da ponte; declarado em `check-cfg` no `Cargo.toml` do crate.
- **Um teste meu estava errado, não o código:** esperava 3 descartes por 3 datagramas e viu 2. Medido: o `send` de um datagrama **vazio** devolve 0 e nada chega (macOS, Dart); o teste passou a mandar 1 byte.
- **Revisão achou um vazamento meu:** `ConviteGerado` derivava `Debug` com o texto do QR, que carrega o token do convite. Agora o `Debug` redige; teste e mutação.
- **Um deslize de processo, desfeito antes de entrar em commit:** rodei `dart format` na pasta `test/` inteira e ele reformatou 24 arquivos que não são meus; restaurei todos do `HEAD` antes de commitar (o `git status` só mostra os três arquivos de teste novos). Daqui em diante formato por nome.
- **O PDF do relatório anterior passava 14 pt da margem direita** no bloco das issues (o estilo `Code` do reportlab recua 36 pt). Achei ao medir o novo; corrigi os dois geradores (`leftIndent=0`).

## 5. O que o gate de segurança não via, e passou a ver

O inventário da ponte (`tools/auditoria_seguranca.py`, categoria 3) só lia `bridge.rs`. Com um segundo módulo na ponte (`banda.rs`), um parâmetro `caminho` ali passaria despercebido. O inventário agora percorre **todos** os módulos da ponte.

## 6. O que NÃO está provado nem feito

- **Aparelho físico, rede com isolamento, Bluetooth (S7) e rede em celular (S8).** Tudo aqui rodou no loopback de um Mac.
- **Telas, leitor de QR, câmera, cofre do sistema (`flutter_secure_storage`), permissões** (câmera, rede local, Bluetooth). Os três `para_o_cofre` entregam segredo em claro a quem os chama; **ainda não há quem grave no Keychain/Keystore**.
- **A tela de leitura ainda usa o `TransporteUnicast` em claro** (`song_reader_page.dart:99`): o transporte cifrado existe e está provado, e nenhuma tela o usa (A-13).
- **A descoberta do host por broadcast** (o host trocou de IP) não existe no caminho cifrado: o endereço vem do QR, do pareamento e do "olá".
- **Que nada sai em broadcast** não tem teste: é por construção (não há chamada de broadcast no transporte novo), conferida por leitura.
- **Persistir o contador anti-repetição**, girar a chave do par, **troca de líder** (novo pareamento, v1.1/P8).

## 7. Próximo passo

A **fatia de telas**: líder (gera o convite, mostra o QR, confere o código, aprova ou recusa, vê e remove membros) e músico (lê o QR, mostra o código, espera), com textos nos três ARBs, mais `mobile_scanner`, `qr_flutter` e `flutter_secure_storage`, as permissões e a adoção do transporte cifrado pela tela de leitura. Esses pacotes e permissões são decisão do dono (o `mobile_scanner` custa ≈ +7,2 MB no APK arm64).
