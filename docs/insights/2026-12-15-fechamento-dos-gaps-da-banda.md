# Fechamento dos gaps da banda: o ouvinte do pareamento, os nomes que disfarçam e o músico removido (2026-12-15)

**Data:** 2026-12-15. **Pedido do dono:** "Sim, fechar os gaps", sobre os três gaps de baixo risco que o relatório da [fatia E](2026-12-14-telas-e-cofre-da-banda.md) deixou abertos: o **A-11** (a superfície do ouvinte TCP do pareamento), o **N-9** (caracteres de formato nos nomes) e o **N-12** (o músico removido). Vem sob a decisão do dono de que tudo o que o produto precisa é entregue na V1 produtiva ([ADR-0037](../adr/0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md)). O relatório desta entrega é o do [fechamento dos gaps da banda](../audit/2026-12-15-fechamento-dos-gaps-da-banda.pdf).

## 1. O que a leitura do código desfez antes de escrever qualquer linha

Dois dos três gaps estavam descritos de um jeito que não resistiu à leitura, e o terceiro estava errado.

- **A-11: o plano do relatório da fatia E (um teto *por membro*) não existe.** No handshake o host só aprende a chave do músico na **mensagem 3**; até lá quem conversa é um desconhecido. O que se pode limitar é o endereço de origem e o tempo. E o diagnóstico anterior também estava incompleto: os tetos de 6 conexões por endereço e 24 no total limitam conexões **simultâneas**, não a **taxa**. Quem tem a chave pública do host (ela está no QR) abria a conexão, mandava a mensagem 1 e fechava; o `band_link` guardava o handshake por 60 s (16 vagas), e 16 conexões curtas deixavam a banda sem entrar e sem renovar por um minuto, repetível. Renovar e sair não precisam de convite, por isso fechar o ouvinte sem convite ativo (o plano da fatia D) também estava errado.
- **N-12: o achado estava errado.** O relatório dizia que o músico removido via a banda por até 10 minutos. Lendo `transporte_da_banda.dart`: o músico manda o olá a cada 3 s e, se a âncora cala por mais de 10 s (três olás e 1 s), ele renova na hora, recebe *não é membro* e volta à tela sem banda. **Medi** com os intervalos de produção (olá de 3 s), três músicos, a âncora removendo cada um: **10 684, 11 792 e 9 909 ms**. A observação no emulador (a tela ainda dizia "2 na banda" seis segundos depois) cabia na janela de 10 s e eu a li como 10 minutos. **Nada mudou no código**; o relatório e o insight da fatia E ficam como história, e esta é a correção. Alternativas que considerei e recusei: um aviso selado de remoção antes de apagar a chave (muda o fio e o Rust para ganhar uns 10 s), um aviso por UDP sem autenticação (vira superfície de reflexão) e um limite de silêncio menor (tempestade de renovações em Wi-Fi ruim).
- **N-9: o núcleo aceitava os caracteres de formato (Cf).** Verdadeiro, e a regra tem dois lados que a tabela de categorias sozinha não resolve (ver 2).

## 2. O que foi construído

- **O ouvinte contra quem o ocupa sem ser da banda** (`pareamento_da_banda.dart`, `LimitesDoOuvinte`): a primeira mensagem tem prazo de **3 s** (a conexão calada é cortada); a conexão que cai antes da mensagem 3 **devolve a vaga na hora** (`Host::abandonar` no Rust, `abandonar_conexao` na ponte, `abandonarConexao` no Dart); o endereço que acumula **8 conexões sem desfecho em 60 s fica 60 s recusado na porta**. Quem termina a conversa (entrar, renovar, sair, copiar a cópia do sucessor, ficar de pé esperando o líder) **não é punido**, e recusar na porta não conta como falha nova (a quarentena não se prorroga sozinha). Um pedido de entrada sem convite ativo continua falhando na mensagem 1 e **não deixa rastro** no host (agora há teste).
- **Os nomes que vêm de fora recusam o formato invisível** (`codec.rs`): `nome_valido` passa a recusar os 168 pontos de formato do Unicode 17.0.0, **exceto U+200C e U+200D** (o emoji composto, o persa e as escritas indianas dependem deles), e recusa um nome que só tem junções e espaços. A biblioteca padrão do Rust não tem categoria Unicode, então a tabela é **à mão** (22 faixas) e o gate `tools/verificar_formato_unicode.py` a prende ao Unicode do Python e à cópia da tela (iguais, em ordem, sem sobreposição, cobrindo todo Cf; `--autoteste` prova 7 quebras). Entra no `ci-local.sh`.
- **O que já foi gravado continua abrindo** (`nome_gravado`: só o controle): a lista que a âncora assinou e o estado do cofre. Uma banda antiga não perde o músico por uma regra nova. Efeito colateral aceito e escrito (N-15): uma banda criada antes, com formato no nome da banda, só entra por QR depois de renomeada.
- **A tela tira o formato** do que é digitado, colado ou sugerido (`SemFormatoInvisivel`, com o cursor no lugar), e os três campos de nome usam o formatador. Um teste com a ponte real prende a tabela da tela à do núcleo ponto a ponto, nas pontas de cada faixa e nos vizinhos.
- **Mutações:** 27 novas do núcleo (125 no script) e 25 novas do ouvinte, da ponte e da tela, mais uma reancorada (196 no script do transporte), todas pegas (o script do núcleo ganhou `--so`, e o do transporte aceita vários trechos separados por `|`).

## 3. Provas

- **Testes:** `band_link` com **147** (eram 133), a ponte com 141, o workspace Rust com **732** (0 falhas, 5 ignorados, os mesmos de antes) e o app com **527** (mais 5 opt-in de telas em retrato, pulados como antes; eram 510). `clippy -D warnings`, `cargo fmt --check`, `flutter analyze` e `dart format` limpos. `gitleaks` nos arquivos desta entrega e no conteúdo versionado do HEAD: sem achados (uma varredura da árvore de trabalho inteira, com 5 GB de artefatos de build não versionados, apontou 21 em arquivos que não são do repositório; não os investiguei).
- **Mutações:** as 27 do núcleo e as 25 do ouvinte, da ponte e da tela, todas pegas; a rodada final completa das 125 do núcleo deu **125 de 125 pegas**, com a base verde antes e depois. **Uma escapou e era equivalente:** abandonar um handshake que a mensagem 3 já consumiu não faz nada no host (um teste do núcleo prova), e a mutação foi retirada.
- **N-12, medição:** 10 684, 11 792 e 9 909 ms até o músico removido voltar à tela sem banda, com o olá de 3 s e três músicos (teste descartável, apagado).
- **Em aparelho (emulador Android, arm64, APK de depuração desta árvore):** o app abriu com o núcleo novo, a tela Banda criou a banda no Keystore e a âncora subiu. Uma sonda do Mac por `adb forward` na porta da âncora: a conexão calada foi **cortada em 3,01 s**; depois de 8 mensagens 1 inválidas o endereço entrou em quarentena e a conexão calada seguinte foi **cortada em 3 ms**; 62 s depois ela esperou **3,01 s** de novo. O emulador foi desligado (`adb devices` vazio).
- **O que não rodou:** o **simulador iOS**. A integração respondeu que o Xcode não terminou a configuração inicial, o build do simulador pediu `x86_64-apple-ios` (o ONNX Runtime não publica binário) e o `simctl` ficou sem responder; nenhum simulador subiu. O pareamento entre dois aparelhos pela tela não foi repetido; o Windows não foi tocado.
- **O que deu errado no caminho:** a linha de base do grupo `app` das mutações reprovou em `banda_no_app_test.dart`: na primeira versão, o pedido de cópia **recusado** contava como falha, e num teste com vários aparelhos no mesmo endereço (cópia a cada 200 ms) o endereço ia para a quarentena. Eu não tinha rodado esse arquivo depois de mexer no ouvinte. A regra certa: quem foi trocado no posto de sucessor, ou ainda tem a chave de antes da renovação, é recusado a cada ciclo, e isso é o protocolo; o pedido de cópia que chega inteiro é desfecho, mesmo recusado, e só o silêncio conta. Ajustei o código, os testes (um novo) e duas mutações. Também: o analisador acusou caracteres de direção **literais** no meu arquivo de teste (o mesmo disfarce que a regra recusa); troquei por escapes, e todo o arquivo agora os escreve como `\uXXXX`.

## 4. O que a auditoria achou

[Relatório](../audit/2026-12-15-fechamento-dos-gaps-da-banda.pdf): 0 críticos, altos e médios; nenhuma baixa nova.

- **N-13 (informativa):** quem tem a chave pública do host **e vários endereços** na rede ainda segura até 24 conexões por até 10 s (e o host tem 16 vagas de handshake); cada endereço é recusado depois de 8 falhas. O custo do ataque subiu de "uma conexão que abre e fecha, de um aparelho só" para "vários endereços mantendo conexões abertas", e a banda volta sozinha. Medir numa rede real fica para a prova com oito aparelhos.
- **N-14 (informativa):** U+200C e U+200D passam, e há caracteres que desenham em branco fora do Cf (o preenchimento do hangul, U+3164, e o braile vazio, U+2800). A lista é aberta; a defesa que resta é o código de 4 dígitos que o líder confere nos dois aparelhos.
- **N-15 (informativa):** a banda antiga com formato no nome só entra por QR depois de renomeada (falha segura).

## 5. Decisões minhas, sob a delegação do dono

- **O critério do A-11 mudou** (de "teto por membro" para "quarentena por endereço, prazo na primeira mensagem e vaga devolvida"), porque o primeiro não existe nessa fase do handshake. Está dito no relatório.
- **U+200C e U+200D ficam permitidos**, o que deixa um residual (N-14), porque recusá-los quebra o emoji composto e três escritas. Reversível: é uma linha na tabela, e o gate prende a decisão.
- **N-12, sem mudança de código:** a medição mostrou que o problema não existe; não criei um aviso novo para ganhar uns 10 s.

## 6. O que não está provado

- Aparelho físico (a câmera lendo o QR; o cofre em Keychain e Keystore reais; um backup e uma restauração reais no Android).
- Oito aparelhos e Wi-Fi com ponto de acesso; o ouvinte contra vários endereços numa rede real (N-13).
- O Bluetooth; a revisão nativa das 73 chaves de tradução (rascunho); o `ACCESS_LOCAL_NETWORK` antes de subir o `targetSdk` para 37; o Mac Intel; a ADR-0038 (hierarquia entre líderes), que continua com o dono.

## 7. Próximo passo

Provar em aparelho físico (iOS e Android, com câmera) e repetir a medição com oito aparelhos em Wi-Fi com ponto de acesso; essa prova também mede o N-13. A hierarquia entre líderes segue dependendo do dono (ADR-0038).
