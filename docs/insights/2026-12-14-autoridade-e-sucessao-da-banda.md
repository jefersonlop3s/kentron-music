# A autoridade, o condutor e a sucessão da âncora no `band_link`: o núcleo da emenda 2, provado sem aparelho (2026-12-14)

**Data:** 2026-12-14. **Pedido do dono:** "Aceitar emenda 2.. e uma correção.. a V1 produtiva é diferente de qualquer versão alpha". Este documento registra a **fatia C** da [emenda 2 da ADR-0037](../adr/0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md): o núcleo Rust, sem rede, sem tela e sem aparelho. O transporte (relé, condutor em campo, sucessor, medição) é a fatia D.

## 1. O que foi construído

- **Capacidades por membro** (`autoridade.rs`): `Aprovar`, `Remover`, `Conduzir`, `Nomear`. A âncora tem todas e não perde nenhuma. O núcleo **não nomeia cargos**: "líder de vocais" ou "vice do evento" (ADR-0038) são decisões do app sobre quais capacidades conceder.
- **Comandos conferidos pela âncora** (`Host::executar`): listar e decidir pedidos, remover, conceder, revogar, definir o condutor, designar o sucessor (oito tipos). O membro manda o comando **selado com a chave do par**; a âncora sabe de quem veio pela chave, não pelo texto. Regras conservadoras até o dono decidir os pontos 6 a 8 da ADR-0038: só se concede o que se tem; só se mexe em quem tem **estritamente menos**; ninguém mexe na âncora; qualquer um abdica do que tem; remover o sucessor exige `Nomear`.
- **Condutor** (`publicar`, `reemitir`): a âncora refaz o selo para cada outro músico, com a chave do par de cada um; só o condutor publica; trocar o condutor **não toca nas chaves**.
- **Geração da âncora** no cabeçalho autenticado do fio (versão 3 do fio, +4 bytes): o membro descarta o que vier de geração mais velha que a já vista. A âncora antiga **só se rebaixa diante de uma prova assinada pela chave da banda** (`prova_de_geracao` / `observar_geracao`) e então recusa tudo (`Superado`); a geração que um membro escreve no cabeçalho é só dica ao transporte (ver o C-1, abaixo).
- **Sucessor**: `designar_sucessor`, `copia_para_sucessor` (o estado selado com a chave do par dele, em `Controle::Copia`), `Host::assumir` (mesma banda, mesmas chaves de par, geração+1, o lugar do sucessor na lista passa a ser o da âncora) e `conferir_copia`. Se o sucessor já viu uma credencial mais nova que a cópia, **quem saiu da lista não volta**.
- **Rotação da chave do par**: cada renovação sorteia chave nova; trocar ou desfazer o sucessor, ou removê-lo, gira as chaves de todos os pares (quem guardava a cópia tinha todas).
- Estado do host e filiação passam à **versão 3** (geração, capacidades, condutor, sucessor).

## 2. Provas

- **702 testes no workspace** (era 647); o crate `band_link` foi de 71 para **126** (58 unitários, 39 de autoridade e sucessão, 29 de pareamento).
- **87 mutações** (`tools/mutacoes_band_link.py`, 38 antigas com âncoras atualizadas e 49 novas), todas pegas, arquivos restaurados conferidos por hash. O script agora **valida todas as âncoras antes de rodar** qualquer coisa. Na primeira rodada **3 escaparam** (82/85): um teste olhava só a variante do erro; um caso de "cópia de outra banda" não isolava a conferência certa (a do sucessor recusava antes); e uma linha era redundante (mutante equivalente, removida). Corrigidos e rodados de novo.
- O **fio 3 foi recalculado fora do Rust** (HChaCha20 em Python mais ChaCha20-Poly1305 de outra biblioteca) e bate byte a byte; o mesmo instrumento reproduziu o valor antigo do fio 2.
- Três testes antigos de `pareamento.rs` fixavam que `renovar` devolve a **mesma** chave; a emenda 2 manda trocá-la, e eles foram ajustados (um passou a conferir que a chave velha deixa de abrir).
- Testes Dart de pareamento e de transporte (22) verdes contra o núcleo recompilado; `clippy -D warnings`, `fmt`, `cargo deny` e `flutter analyze` limpos.

## 3. O que a auditoria achou

[Relatório](../audit/2026-12-14-autoridade-e-sucessao-da-banda.pdf): 0 críticos, 0 altos, 1 médio **corrigido na própria entrega**, **1 médio em aberto**, 1 baixo e 5 informativos em aberto.

- **C-1 (média, corrigida): qualquer membro aprovado derrubava a âncora com um número.** O desenho da emenda 2 dizia que a âncora antiga, "ao ver uma geração maior, se rebaixa", e eu o implementei assim: a âncora se rebaixava ao abrir um datagrama de geração maior que a dela, e essa geração é a que **quem manda escreve no cabeçalho**. Um membro com o app alterado, sem capacidade nenhuma, selava com a chave do próprio par uma geração inventada e a âncora passava a recusar tudo. Achei lendo o código do rebaixamento durante a auditoria e **provei antes de corrigir**: o teste `um_membro_com_a_geracao_inventada_nao_derruba_a_ancora` falhou contra o código antigo. Agora o cabeçalho é só dica e o rebaixamento exige a **prova assinada pela chave da banda**, que nenhum membro tem (`so_a_prova_assinada_pela_banda_rebaixa_a_ancora`: assinatura que não é da banda, geração trocada, prova de outra banda de geração maior, malformada, com sobra, mesma geração). Isto **muda o texto da emenda** (a emenda dizia "ao ver uma geração maior").
- **C-4 (média, aberta): o sucessor leva a identidade da âncora e a semente da banda.** É a confiança total que a emenda 2 aceitou; as chaves de par giram, a identidade da banda não. Um ex-sucessor hostil pode falar como âncora na rede local e **assinar uma prova de geração** que rebaixa a âncora legítima (o C-1 só fechou para quem não tem a chave da banda). Decisão do dono: manter (e dizer na tela) ou trocar a cópia da semente por uma delegação assinada.
- **C-5 (baixa):** a cópia pode ficar atrás da lista (novo desconhecido; removido volta se o sucessor ainda não viu a credencial nova). O núcleo marca `precisa_de_copia`; reenviar é da fatia D.
- **C-10 (informativa):** o núcleo faz e confere a prova de geração, mas nada a leva ainda à âncora antiga (fatia D).

## 4. O que não está provado

- **O salto extra pela âncora** (um relé a mais na rota) **não foi medido**; o aceite de 200 ms da ADR-0035 foi medido sem ele.
- Nenhum aparelho físico, nenhuma rede, nenhum Bluetooth; a ponte FFI e o transporte da fatia D não existem para esta parte.
- A antiga âncora que volta **não tem lugar de músico** na lista nova: entra de novo por QR (com identidade de aparelho nova). Um fluxo de cessão planejada fica para a fatia D.
- A **renovação interrompe a sessão** do membro (a chave nova vale a partir do handshake): o transporte precisa trocar cifra e receptor de uma vez.
- A hierarquia entre líderes é conservadora e provisória (ADR-0038, pontos 6 a 8).

## 5. Próximo passo

Fatia D (E-006 F5.17): relé e condutor no transporte Dart (troca manual e failover do condutor em menos de 800 ms), sucessor e tomada manual, a ponte FFI dos novos objetos, a entrega da prova de geração à âncora antiga, a medição do salto extra (2 nós Mac × VM e S8) e o reenvio da cópia ao sucessor a cada mudança.
