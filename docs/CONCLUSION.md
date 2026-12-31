# Conclusões · Kentron Music Hub

## 2026-12-31 · Ficha de divulgação nova e caminho gratuito para assinar o Windows

Pedido do dono: capturas e descrições *"pensando em market puro"* e, sem assinatura
gratuita, instruções para passar pelo aviso do Windows. Entregue: artes da Google
Play e da Microsoft Store com telas reais (emulador Android e VM Windows, acervo
inventado), descrições novas, `windows/msix/` com o passo no `release.yml`, o
[runbook da Store](runbooks/2026-12-31-microsoft-store.md) e o
[guia de instalação](instalar-no-windows.md). A autoassinatura ficou de fora porque
há caminho gratuito (a Store) e ela não tiraria o aviso. De carona, o instalador
passa a levar o runtime do Visual C++. **Não provado:** o pacote MSIX instalado e o
instalador num Windows sem o runtime.

## 2026-12-31 · Alpha.5 publicada; SignPath recusou

Pedido do dono: *"prepare todo o conteúdo de uma release e lancemos este alpha"*.
A `v0.1.0-alpha.5` sai com Android e Windows. O SignPath Foundation não aceitou o
projeto nesta fase (ADR-0065, emenda 2): o instalador de Windows continua sem
assinatura, e o repositório deixa de anunciar o certificado deles.

## 2026-12-28 · O app testado em todas as plataformas

Pedido do dono: compilar e *"Realize todos os testes possíveis"* no Android
emulado, no iOS simulado, no CT Playwright e no Windows 11. Os testes acharam e
este registro fecha: a web não compilava e abria em branco; Banda e Ajustes
quebravam na web; o **Trecho** perdia o ponto (no Windows nem repetia, por falha
do `just_audio_windows` 0.2.4, contornada no motor); no Windows a votação de
emergência perdia mensagens, o backup não reconhecia a agenda e a tela mostrava o
caminho no lugar do nome; o macOS release pedia `x86_64`, que o dono não vai
publicar. Provado também entre o Mac e a VM, pela rede: sessão ao vivo, votação
de emergência e entrada na banda por convite.
**Não provado:** aparelho físico, audição, motor com áudio real nos emuladores e
Cohere (o peso não está nesta máquina).

## E-016 · Os 2 GAPs de produto: ficha de direitos e remoção em evento passado (2026-12-29)

**Status:** entregue e integrada à `main` local em 2026-12-29; ainda não testada no aparelho.

- **GAP 1 · ficha de direitos:** “O que a banda tocou” ganhou **Completar** em cada música sem ficha e **Editar ficha** na ficha própria; `FichaDeDireitosPage` pergunta autor/compositor, ano da obra, ano de falecimento do autor e fonte da ficha, com tradução/adaptação recolhida (tradutor/adaptador, falecimento e música original). A ficha fica em `<id>/ficha_direitos.json` (versão 1, escrita atômica), viaja no backup e no **Desfazer**, e o veredito continua sendo calculado por `veredito_pd` (Brasil); ficha parcial vira `Indeterminado` com o que falta e ficha vazia apaga o arquivo. Registro na [ADR-0012](adr/0012-letra-fonte-alinhamento-e-limites.md) (emenda de 2026-12-29).
- **GAP 2 · remoção em evento passado:** `remover_da_biblioteca` recebe `hoje` (`AAAA-MM-DD`), só libera evento estritamente anterior e recusa evento de hoje, futuro ou sem data nomeando o evento; antes de mover o bundle para `.removidas`, grava nas execuções passadas o título e o tom (tom declarado no evento tem prioridade; senão entra o `{key}` da cifra). A agenda continua legível, o relatório de uso continua contando a obra, a tabela do evento mostra nome e tom, e editar o evento passado preserva a referência guardada. Registro na [ADR-0006](adr/0006-song-bundle-v1.md) (emenda de 2026-12-29).
- **Validação:** Rust `cargo test -p notation_bundle -p mir_engine -p kentron_ffi --lib` **863 passam (4 ignorados)**; `notation_bundle --tests` **283**; `mir_engine --test uso` **2**; `cargo clippy --workspace --all-targets -- -D warnings` e `cargo fmt --all -- --check` limpos. Flutter `flutter test` **1954 passam (7 pulados)** e `flutter analyze` limpo; `medicoes/ux` com 4 cenas novas de `FichaDeDireitosPage` (393×851, 375×667, 360×640 e letra 200%); `check_arb`, `verificar_l10n --arquivo`, `verificar_refs`, `verificar_adr` e `auditoria_seguranca --entrega` verdes; relatório em `docs/audit/2026-12-29-e016-gaps-ficha-direitos-remocao.pdf`.
- **Limites/não provado:** sem prova no aparelho do dono (testes de tela são herméticos); `agenda_pacote::criar` continua erro explícito para evento passado com obra removida (não há cifra para o ZIP); o veredito da ficha usa a regra brasileira; não publicado (push é ato do dono).

## 2026-12-28 · O meio-diminuto, e o blues revisto

Pedido do dono, depois da medição de *Still Got the Blues*: incluir o
meio-diminuto e corrigir o registro. Entregue: a qualidade `m7(b5)` na cifra por
compasso, no diagrama, na partitura, no MusicXML e no editor
([ADR-0073, emenda](adr/0073-cifra-revista-pelas-notas-um-acorde-por-compasso.md));
a skill com a regra do dono para o blues, o `V# → V` e a medição por instrumento.
Provado: `scripts/ci-local.sh` verde; o meio-diminuto medido em 24 músicas.
**Não provado:** no celular, e de ouvido pelo dono.

## 2026-12-28 · O tom que soa e o maior ou menor pela harmonia

Pedido do dono, com a cifra de *Deus da Minha Vida*: ré menor saía em `F`, e o
`G` do pré-refrão saía `Gm`. Entregue: a relativa no confronto, o `iv` menor no
campo, a terça tocada acima do tom (menos a *blue note*) e o IV e o V sem terça
decididos pela harmonia ([ADR-0073, emenda](adr/0073-cifra-revista-pelas-notas-um-acorde-por-compasso.md)).
Provado, já com a main dentro: 1261 testes Rust, 1943 do app e o APK de depuração; tom certo em 8 de 11 músicas
confirmadas (eram 7); comparação em 21 músicas separadas e dois blues. **Não
provado:** no celular, e de ouvido pelo dono. O que ficou está no
[PENDING](PENDING.md).

## 2026-12-28 · A bateria fora dos acordes e a terça pela voz

`Bm` no começo de Pai Nosso vinha de um tambor afinado em ré. Com os stems, o
detector passa a ouvir sem a bateria, e a terça que os instrumentos não tocam
vem da voz ou, sem ela, do tom
([ADR-0073, emenda](adr/0073-cifra-revista-pelas-notas-um-acorde-por-compasso.md)).
Depois, o quinto grau do tom menor passou a sair maior. Provado: 1245 testes Rust e o teste da ponte; partitura de Pai Nosso começa em
`F#`, `B`, `G#m`; comparação nas seis músicas. **Não provado:** no celular, e de
ouvido pelo dono.

## 2026-12-28 · A partitura desenhada na tela

Pedido do dono: ver a partitura no app com biblioteca Rust sem GPL/AGPL.
Entregue: `stand-engraver` 0.6.3 no núcleo (`kentron_ffi::desenho_da_partitura`),
`PartituraPage` com escolha de parte e de tamanho, e barras de ligação no motor
(`partitura_banda::barras`). Provado no emulador Android com Quebrantado (grade,
solo e bateria, e os dois tamanhos); o MuseScore abre o arquivo novo. **Não
provado:** o celular do dono e o iPhone.

## 2026-12-28 · A partitura da banda guardada com a música

Pedido do dono: ver a partitura no app, sem editar; avisar que é automática;
guardá-la como dado da música, no backup e na restauração; botão na Biblioteca,
no Estudo, no Palco e após gerar. Entregue: arquivo
`<id>/partitura_da_banda.musicxml` (`kentron_ffi::partitura_da_obra`), ida e
volta pelo backup provada em teste, tela `PartituraPage` com o aviso, as partes
e o arquivo, o botão nos quatro lugares e "Abrir em outro programa" (no Android,
`ACTION_VIEW` por provedor próprio restrito a uma pasta do cache). **Não entregue:** o desenho da
notação na tela, que depende da escolha do componente.

**Prova no celular (2026-12-28, edge 50 neo, APK de depuração instalado sobre os
dados):** Pai Nosso (7:04) analisada em menos de 2 minutos (67,3 BPM, 4/4);
partitura de 1 MB gerada dos stems já existentes em cerca de 4 minutos e meio,
sem o Android encerrar o app durante a geração; a tela abriu sozinha com o aviso
e nove partes; "Ver partitura" apareceu na Biblioteca, no Estudo e no Palco;
"Abrir em outro programa" abriu o arquivo num leitor de MusicXML instalado;
"Salvar arquivo" abriu a folha de compartilhar. Os 14 arquivos de texto da
biblioteca ficaram iguais aos da cópia tirada antes; o que entrou foi a
partitura.

## 2026-12-28 · Partitura da banda: bend e o fim do solo

Os dois dó sustenidos de Quebrantado (compassos 107 e 112) não estavam no áudio:
a altura passeava entre dó e ré. Nota da guitarra fora do tom que chega à de
cima em 20% dos quadros vira a de cima (`partitura_banda::bend`). O solo que
soa 4 dB acima do que o instrumento toca sob o canto segue por até quatro
compassos depois da volta da voz, enquanto não cai 9 dB: foi do 120 ao 123.
Os cortes saíram de uma música.

## 2026-12-28 · Partitura da banda: o solo na pauta Solo

A partitura marcava "solo: guitarra" com a pauta vazia: só o registro agudo do
stem `other` era escrito ali, supondo que os demais já estavam na parte do
instrumento, onde a melodia ficava dentro dos acordes. Agora a voz de cima de
quem vence o trecho vai para a pauta Solo e sai da parte do instrumento. Em
Quebrantado, os compassos 108 a 120 passaram de 0 para 86 notas. Sem gabarito:
a fidelidade das notas é o que o dono ouvir.

## 2026-12-28 · Partitura da banda: nome e vinheta curta

A partitura grava o nome da música. A cauda de menos de 15 s passou a ser
cortada quando o croma muda muito (≥ 0,25), e a partitura termina onde a música
termina, sem ler os stems além dali. No material real: a vinheta de 6,7 s de
Quebrantado (croma 0,416) saiu, de 129 para 126 compassos; as outras cinco não
têm vão. A chamada antes da música ficou no PENDING.

## 2026-12-28 · Batidas e compasso pelo rastreador treinado (ADR-0075)

O `small0` do Beat This! vai empacotado no app e dá o andamento, as batidas e o
primeiro tempo; sem ele, segue o DSP. A partitura e a cifra revista acompanham as
batidas ouvidas, o compasso só é afirmado com 0,65 de concordância e a tela do
resultado ganhou dividir e dobrar o andamento, que a cifra e a partitura
respeitam. Nas seis músicas em `4/4`, cinco saem afirmadas; Eu Navegarei
pergunta. Medição na
[nota](insights/2026-12-28-beat-this-batidas-e-compasso.md). Celular não medido.

## 2026-12-28 · Andamento: fim da dobra cega abaixo de 70 BPM

`estimate_tempo` dobrava todo andamento abaixo de 70 sem olhar o áudio, e Pai
nosso saía a 134. Agora só dobra quando o meio período repete de verdade (média
da novidade e da banda da caixa ≥ 0,65): Pai nosso sai a 67, com 117 compassos
na tablatura em vez de 235. Nas 26 faixas anotadas do Harmonix Set o resultado é
o mesmo de antes (20 certas; `0538_you` passa de 126 a 63, errado nos dois).

Uma troca maior, pesando os níveis métricos, chegou a 23 certas no Harmonix e foi
descartada: os pesos só se sustentavam numa faixa estreita, ela lia Eu Navegarei
a 93 e mudava a cifra dourada. O corte de 0,65 também sai de poucas faixas (0,57
de um lado, 0,72 do outro). O que ficou aberto está no PENDING.

## 2026-12-28 · Compasso, tempo 1, versos da letra e etiquetas

Teste com seis músicas do dono, que confirmou `4/4` nas seis. O motor lia `2/4`
em três (uma com `confiável`), a barra ficava um tempo fora em partituras cuja
caixa caía no 1 e no 3, a letra do Cohere vinha num parágrafo só e as etiquetas
de MP3 e M4A não eram lidas. Corrigidos `compasso.rs` (leitura em dois passa a
quatro), `partitura_banda` (tempo 1 pela caixa), `cohere.rs` (versos),
`decode.rs` e `titulo_da_gravacao.dart`. O que ficou aberto está no PENDING.

## 2026-12-27 · O teclado incerto deixa de vir mudo (ADR-0033, emenda)

A identidade lia `Corda` no stem de teclado de três músicas do dono que têm
teclado, e a tela afirmava "teclados não detectados" com o botão bloqueado. A
pedido do dono, o botão fica liberado e sobra um aviso de dúvida. O detector não
mudou. Teste de tela: o teclado incerto toca.

## Glossário musical: figuras rítmicas e teoria musical fundamental (2026-12-28)

**Status:** 🟢 entregue na `main` local; nenhuma pendência nova.

- **Pedido do dono:** *"Notou que nosso glossário não possui informações sobre figuras rítmicas, sobre a teoria musical, tal como as figuras `breve`, `semibreve`, `mínima`, `semínima`, `colcheia`, `semicolcheia`... Infira e adicione ao nosso `Glossário Musical`"*.
- **Conteúdo:** `docs/glossario-musical.md` passou de **267 para 307 entradas** (+40), em duas subseções novas: **1.1. Figuras Rítmicas, Compasso e Notação** (pulsação, andamento, BPM, metrônomo, breve, semibreve, mínima, semínima, colcheia, semicolcheia, fusa, semifusa, ponto de aumento, ligadura, pausas, quiáltera, tercina, compasso, barra, fórmula de compasso, compasso binário/ternário/quaternário, simples/composto, repetição e casas de volta, pentagrama, clave, armadura, acidentes e dinâmica) e **2.1. Teoria Musical Fundamental** (oitava, semitom e tom, intervalo, escala, tríade e acorde, campo harmônico, função tonal, ritmo, melodia, harmonia e timbre).
- **App:** `apps/kentron_app/assets/glossario-musical.md` foi recopiado byte a byte (o teste de igualdade confere). `carregarGlossarioDoAsset` passou a decodificar os bytes direto com `rootBundle.load` e `utf8.decode` em vez de `rootBundle.loadString`: o arquivo passou de 50.023 para 59.971 bytes e o `loadString` delega acima de 50 KB a um isolate (`compute`), que não avança no `pumpAndSettle` do teste real do glossário. As 10 categorias existentes não mudaram e não houve chave ARB nova.
- **Validação:** `flutter test test/glossario_test.dart test/glossario_page_test.dart` **11 verdes** (contagem 307, figuras, busca por `semicolcheia`/pausa, itálico, asset fiel e Ajustes → glossário real); `flutter analyze` nos arquivos alterados sem issues; `git diff --check` limpo.

## E-012 · B1: funções da banda e Palco pela função (2026-12-27)

**Status:** 🟢 entregue; falta a recusa da função. O que depende da rede segue na B3.

- **Decisão:** [ADR-0038](adr/0038-funcao-do-musico-perfil-evento-e-lider.md), emenda 2. A seção “Estado da implementação” diz como cada regra ficou.
- **Agora:** Ajustes › Pessoas tem a tabela de funções, com vinte prontas. Quem entra num evento leva a função principal. Com “Sou eu” marcado, o Palco abre na letra para quem só canta e na cifra completa para os outros. Na dúvida, cifra completa.
- **Altura no Palco:** a cifra não perdeu nada (631 px em 393×851 e 447 em 375×667), e a letra tem a mesma altura.
- **Achado na prova em aparelho:** quem espiava os acordes e voltava à letra ficava preso nela, até na música em que toca. Corrigido, com teste.
- **Testes:** 1.189 em Rust e 1.923 do app, todos verdes. No emulador Android e no simulador de iPhone, seis provas em cada: a nova (`funcoes_e_palco`), escala, editor do evento, Palco, preparação do evento e backup.
- **Não provado:** aparelho físico e ensaio com a banda.

## E-008 · Cohere Transcribe 2.0 Nano/2B como ASR experimental (ADR-0072) (2026-12-27)

**Status:** 🟢 integrado à `main` local (branch `opencode/adocao-cohere-asr`, `c1e63931`); validação de uso do dono em 2026-12-28 (download de 699 MB pelo botão no aparelho, timestamp em voz cantada e gate em repertório maior); Whisper segue como reserva até fechar os portões do épico.

- **Motor:** runtime ONNX int8 em `ort` (`crates/mir_engine/src/cohere.rs`) com frontend log-mel próprio, dither determinístico do PyTorch (MT19937 + Box-Muller em blocos de 16; teste unitário contra `torch.randn`), encoder/decoder/alignment e `PalavraTempo` por palavra; `config.json` dá as dimensões para Nano (4 camadas/768) e 2B (8/1280).
- **Pesos e licenças:** conjuntos derivados Apache-2.0 publicados nos repositórios públicos próprios `jefersonlop3s/kentron-cohere-transcribe-2.0-nano-onnx` (rev `1a81453d`, 699 MB) e `jefersonlop3s/kentron-cohere-transcribe-2.0-onnx` (rev `98320944`, 3,0 GB: encoder/decoder int8 do Masterx com encoder expondo `timestamp_hidden`/`boundary_hidden` e `alignment_head` exportada do oficial), registrados no `models/MANIFEST.toml` e `THIRD_PARTY_NOTICES.md`; pesos seguem fora do git.
- **Medições:** Nano nas 5 faixas de estúdio = 0,912 · 0,857 · WER 0,205 com dither e timestamps p90 0,01 ms contra PyTorch; timestamp contra gabarito sintético anotado (pt/en/es, 2 vozes, 72 palavras, 60 casadas) = início mediana 29,1 ms · p90 45,9 ms · máx 77,8 ms · 100% ≤100 ms (prova negativa +500 ms → 534 ms); gate vocal/instrumental em material real (stems do app, 2 faixas) = voz 0,5812/0,6615 × instrumental separado 0,0000/0,0000 (Cohere devolveu texto vazio nos instrumentais); 2B nas 5 faixas = 0,949 · 0,892 · WER 0,169, pico RSS 3,82–4,07 GB. Mobile: emulador Android 2,384 s / 16 palavras / VmHWM ~1,0 GB; iPhone 18 Pro simulador 4,72 s / 16 palavras / RSS ~536 MB; Motorola edge 50 neo físico 6,679 s / 16 palavras / VmHWM 1,07 GiB / VmRSS 462 MiB. Música longa (Nada Mais, 456 s, pasta do aparelho): físico 47,57 s / VmHWM 1,33 GiB / PSS pico 1,14 GiB / MemAvailable mín. 2,1 GiB e swap estável; emulador 44,33 s / VmHWM 1,23 GiB / MemAvailable mín. 571 MiB e swap consumido — o físico não gasta menos RAM por processo, tem menos pressão de sistema.
- **Tela:** seção do Cohere no desktop (Nano e 2B opcional, download/remoção/progresso, prioridade 2B > Nano > Whisper) e Nano no Android/iOS; ARBs pt/en/es; testes de tela, `integration_test/cohere_mobile_test.dart`, `medicoes/gate_cohere_real_test.dart` e `medicoes/ux` verdes.
- **Testes:** `cargo test -p mir_engine -p kentron_ffi --lib` **647 verdes (4 ignorados)** após o merge com a `main`; clippy e fmt verdes; `flutter analyze` limpo; `flutter test` **1899 verdes (7 pulados)**; `check_arb`, `verificar_l10n`, `verificar_refs`, `verificar_versao` e `auditoria_seguranca` verdes. Auditoria de segurança: `tools/auditoria_seguranca.py` sem bloqueio.
- **Validação do dono (2026-12-28):** confirmou que já fez e que "funcionou muito bem" o download de 699 MB pelo botão no aparelho, o timestamp em voz cantada e o gate vocal/instrumental em repertório maior. Registro qualitativo de uso real; sem números de tempo/erro anexados ao repositório.
- **Limites:** iOS em aparelho físico não exigido pela regra de E2E; o 2B segue opcional só no desktop (não rodado no mobile) e os tempos do 2B por faixa foram medidos sob upload em paralelo; a validação do dono não substitui o gabarito anotado nem fecha os portões F0–F3 do E-008. **Pendências:** resíduos restantes no `PENDING`; Whisper permanece como reserva até o fechamento dos portões do épico.

## E-009 · H2: cifra revista pelas notas e pelo baixo (2026-12-27)

**Status:** 🟢 entregue; falta conferir com o ouvido em outras músicas

- **Decisão:** [ADR-0073](adr/0073-cifra-revista-pelas-notas-um-acorde-por-compasso.md), aceita pelo dono.
- **Agora:** com o leitor de notas instalado, a cifra sai com um acorde por compasso. A nota e o baixo vêm dos stems, ou da mixagem quando a música não foi separada; a cor vem do detector. Sem o leitor de notas, ou com métrica instável, é a cifra de antes.
- **Medido nas quatro músicas do ajuste:** média de 58 para 71 sem separar e 79 com os stems.
- **Corrigido junto:** com o compasso escolhido pelo músico, a grade derivava; o tom usado na revisão é o mesmo do detector; a partitura em MusicXML passou a dizer a clave.
- **Testes:** 1.161 em Rust e 1.886 do app, todos verdes.
- **Não provado:** músicas fora das quatro; a geração pela tela do app.

## E-012 · B0: as respostas do dono sobre funções e líderes (2026-12-27)

**Status:** 🟢 decidido e registrado; nada implementado

- **Registro:** [ADR-0038](adr/0038-funcao-do-musico-perfil-evento-e-lider.md), emenda 2, com as palavras do dono e a tabela de quem pode o quê. A folha de recomendações de 2026-12-15 vale onde ele não mudou.
- **O que ele mudou:** no conflito entre líderes vale o do **evento**, e não o do grupo; o vice nomeia com o ok do líder; líder de louvor e líder do evento convidam músicos, e o convite deles, de uma pessoa e uso único, já aprova a entrada.
- **O que ele acrescentou:** tabela de funções em Ajustes › Pessoas, com as mais conhecidas prontas; função principal como padrão; recusa como ausência no evento; Palco pela função; convidado que sai da banda de 4 a 6 horas depois do evento, com agradecimento.
- **Outras ADRs:** a [0037](adr/0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md) ganhou a emenda 3 (o convidado é temporário e o convite do líder aprova) e a [0067](adr/0067-identidade-local-pessoas-dispositivos-formacoes-e-administracao.md), a emenda 2 (tabela de funções).
- **Em aberto:** três leituras a confirmar e seis questões de implementação, na emenda e no [PENDING](PENDING.md).

## E-006 · Cancelar o pedido de entrada na banda (2026-12-26)

**Status:** 🟢 entregue; falta conferir com a banda

- **O defeito:** quem esperava a aprovação não conseguia desistir, trocar de banda nem criar outra. A espera, de até 10 minutos, ocupava a fila de operações das bandas.
- **Agora:** “Cancelar pedido” fecha a conexão, e o pedido sai da lista de quem convidou. A espera ficou fora da fila: só o envio do pedido e a gravação do vínculo aprovado passam por ela. Fechar o app também cancela.
- **Um pedido de cada vez:** enquanto um espera, “Entrar em outra banda” sai do menu.
- **Cancelar junto com a aprovação:** os dois aparelhos terminam de acordo, os dois dentro ou os dois fora. Provado com o cancelamento entre 0 e 32 ms depois da aprovação e no instante em que ela é guardada.
- **Testes:** 1.886 do app e 183 medições de tela, todos verdes. As 12 partes da mudança, desfeitas uma a uma, reprovam.
- **Não provado:** dois aparelhos de verdade no Wi-Fi. Os testes usam conexões reais dentro do computador.

## E-016 · Fase 5 (Acabamento) e F3.1: 7 de 7 (2026-12-26)

**Status:** 🟢 entregue; falta conferir com a banda. Com elas, as 55 entregas do épico estão prontas.

- **Nas 153 cenas comparáveis com 2026-12-24:** textos abaixo de 12 px, de 603 para 0; textos com contraste abaixo de 4,5:1, de 74 para 27, ainda sem conferir um a um; textos cortados, de 41 para 0; estouros, de 3 para 0. Alvos com 48 px ou mais, de 86% para 97%.
- **F3.1:** antecipada pelo dono ([ADR-0070](adr/0070-portao-e-escopo-do-alpha-da-banda.md), emenda 2). Quem tem convite chega à câmera em 1 toque, e as quatro respostas cabem em 375×667.
- **Defeito achado no caminho e corrigido:** o relatório contava como tocado o evento que ainda não tinha acontecido.
- **Diferente do mock:** “O que a banda tocou” lista as músicas sem ficha de direitos, mas não oferece “Completar”, porque o app não tem essa tela ([PENDING](PENDING.md)). **Resolvido em 2026-12-29 e integrado à `main` local** — ver a entrada do fechamento dos dois GAPs no topo deste arquivo.
- **Limite declarado:** o uso dos stems começou a ser anotado nesta entrega. Antes disso a tela diz há quantos dias a música foi separada, e não que ela está parada.
- **Testes:** 1.872 do app, 1.148 do Rust e 181 medições de tela. Cada entrega teve os testes conferidos por mutação: a mudança desfeita de propósito reprova.
- **Nos aparelhos:** 11 arquivos de prova passaram no simulador de iPhone e no emulador Android. O novo, `acabamento_fase5_plataforma_test.dart`, faz o primeiro uso, libera stems, abre a cifra ao lado da lista e leva uma música parada ao próximo evento.
- **Ponte:** só ganhou campos de saída (dia de cada execução, tempo de cada compasso, nota do baixo); nenhuma função nova recebe caminho ou texto. `auditoria_seguranca.py --entrega` sem bloqueio.
- **Não provado:** o som do acorde e a partitura com a gravação, ouvidos por quem toca; o tablet e o notebook da banda. Fica para o ensaio.

## E-016 · Fase 4 (Estudar e importar): 6 de 6 (2026-12-26)

**Status:** 🟢 entregue; falta conferir com a banda

- **Tarefa, contada no app em 393×851:** do áudio até a cifra salva, de 16 para 8 ações. Com ela, as sete tarefas da auditoria estão no número do desenho.
- **Cifra no Estudo:** de 40% para 70% da tela em 393×851, e de 24% para 62% em 375×667.
- **Nas 156 cenas comparáveis com 2026-12-24:** textos abaixo de 12 px, de 603 para 49, que ficam para a Fase 5; textos cortados, de 41 para 0; estouros, de 3 para 0; botões sem nome, de 19 para 4, os quatro no texto avançado do editor.
- **Defeitos achados no caminho e corrigidos:** trocar o acorde de uma palavra com dois apagava o outro; a comparação de versões fechava com erro quando duas linhas da mesma parte mudavam; o par de áudio só com o nome igual já vinha marcado; o dicionário de acordes dizia “não deu para medir”, frase que a F4.2 mudou para a afinação.
- **Fora desta fase:** “Ouvir daqui”, no editor, e “Corrigir” no tom e no andamento, na importação. Os dois estão nos mocks e não são achados da auditoria.
- **Testes:** 1.831 do app, 329 da ponte em Rust e 179 medições de tela.
- **Nos aparelhos:** 11 arquivos de prova passaram no simulador de iPhone e no emulador Android. O novo, `estudar_fase4_plataforma_test.dart`, traz uma pasta, corrige uma palavra, abre o modelo de planilha e projeta a estrofe inteira. `seis_obras_com_stems_plataforma_test.dart` foi adaptado e não rodou: pede a biblioteca do dono no aparelho.
- **Não provado:** projetor de verdade, a pasta de áudios da banda e a gravação tocando com o instrumento na mão. Fica para o ensaio.

## E-016 · F4.6: Projeção e monitor (2026-12-26)

**Status:** 🟢 entregue

- **Letra:** o tamanho sai da medida do texto na área livre, e não passa de 12% do lado menor da tela. Se até 15% a menos deixa cada verso numa linha só, fica esse tamanho.
- **Estrofe longa:** continua se dividindo, só que apenas quando não cabe nem na menor letra legível de longe, e em páginas parecidas. Antes, toda estrofe com mais de seis linhas se dividia.
- **Letra do aparelho:** não aumenta a projeção: ela já é a maior que cabe. Os textos de quem opera aumentam até 130%.
- **Defeito achado no caminho:** o texto na tela herdava um espaço entre letras que a medida não via, e a estrofe passava da borda. O estilo agora diz tudo.
- **Testes:** oito tamanhos de tela, de 320×568 a 1920×1080, com quatro e com oito versos e a fonte de verdade. Doze mudanças desfeitas de propósito, doze reprovações.
- **Fora desta entrega:** “Apagar tela” e “Tirar letra”, do mock, continuam fora: a projeção ainda não recebe comando de outro aparelho (F0.10).

## E-016 · F4.5: Trazer pasta, planilha e áudios (2026-12-26)

**Status:** 🟢 entregue

- **Pasta:** o núcleo avisa cada arquivo e pergunta antes de cada um se deve parar. O “parar” leva o pedido da tela: chega antes de a importação começar e não se perde, nem para a próxima. Voltar no meio também para, e mostra o que entrou.
- **Planilha:** antes só abria com a coluna “Song name”. Agora reconhece os nomes comuns nas três línguas e, se não achar o da música, pergunta. O `0` e o `0:00` contam como célula vazia, para a planilha de origem não virar uma lista de avisos.
- **Confirmação:** a janela “Confirmar importação” da planilha saiu: a tela já mostra tudo, e o botão diz quantas entram. Copiar e mover a pasta continuam pedindo confirmação.
- **Áudios:** o par que só tem o nome vinha marcado. Uma música recebe um áudio só: marcar outro troca.
- **Modelo:** gerado pelo app, sem pacote novo. O próprio leitor o entende nas três línguas, e o Mac o abre.
- **Testes:** núcleo: 13 da área, dois deles novos. App: as três telas, o leitor, o planejamento e a importação com o núcleo de verdade. Dez mudanças desfeitas de propósito, dez reprovações.
- **Fora desta entrega:** arquivo de tipo que o app não conhece (WMA, por exemplo) continua fora da contagem, sem aviso.

## E-016 · F4.4: Versões da cifra em palavras (2026-12-26)

**Status:** 🟢 entregue

- **Comparação:** por conteúdo, não por texto: as partes casam pelo nome e pela letra, e o acorde é o da palavra em que está. Quando os acordes andaram junto com o tom, a frase é só a do tom.
- **Partes:** nova, tirada, com outro nome ou em outro lugar, cada uma com a sua frase.
- **Palavras:** “revisão” virou “versão” nas três línguas. A contagem “1 de 20” virou uma frase no fim da lista.
- **“Voltar” e “Usar”:** só se volta para a que veio antes da em uso. A mais nova, como a da banda, se usa.
- **Defeito achado pela foto:** a tela de comparação caía quando duas linhas mudavam na mesma parte. Os testes só trocavam uma; ganharam o caso.
- **Evento:** o histórico do evento continua com a comparação linha a linha: o texto dele já é em palavras.
- **Testes:** `mudancas_da_cifra_test.dart`, `revisoes_da_cifra_page_test.dart` e a prova com o núcleo de verdade. Oito mudanças desfeitas de propósito: seis reprovadas de primeira, e as outras duas depois de um caso novo.

## E-016 · F4.3: Editor de cifra sem código (2026-12-26)

**Status:** 🟢 entregue

- **Desfazer:** dez mudanças e dez ↶ devolvem o texto idêntico ao que foi aberto, e dez ↷ trazem tudo de volta. O que se digita seguido desfaz de uma vez.
- **Letra e partes:** o acorde segue a palavra corrigida, trocada, movida de linha ou inserida no meio. O da palavra apagada vai para a vizinha; o da linha apagada sai com ela.
- **Alvos:** 52 px de altura e 48 de largura, até em “a” e “o”. Textos abaixo de 12 px no editor: de 53 para nenhum.
- **Acordes:** de 53 alvos na folha para 11: os da música, “Tirar” e “Outro acorde”.
- **Defeitos corrigidos no caminho:** trocar o acorde de uma palavra que tinha dois apagava os dois. O acorde que caía no espaço entre palavras não aparecia no modo de toque. Trocar um acorde perdia a marca de ataque.
- **Nome de parte:** “A” sozinho seria lido como acorde pela cifra; o campo avisa e sugere “Parte A”.
- **Ficou de fora:** “Ouvir daqui”, que o mock mostrava: o editor não tem a gravação. Baixo invertido novo (D/F#) que a música ainda não usa continua a ser escrito em “Texto (avançado)”.
- **Testes:** `editor_de_cifra_sem_codigo_test.dart` e `cifra_editavel_test.dart`. Oito mudanças desfeitas de propósito, oito reprovações.

## E-016 · F4.2: Importar áudio em língua de ensaio (2026-12-26)

**Status:** 🟢 entregue

- **Botões:** um cheio por etapa, provado em 375, 393 e 1440 px. Voltar um passo é a seta da tela e o Voltar do Android.
- **Cifra antes de salvar:** ela é escrita ao abrir a etapa e só se refaz se a letra ou o compasso mudar. “Salvar cifra” confirma; “Em revisão” salva com a marca.
- **Defeitos corrigidos no caminho:** a cifra corrigida à mão entrava no histórico como gerada, e uma extração seguinte podia tomar o lugar dela. Ao anexar áudio a uma música que já existia, a cifra gerada não era salva, e a tela mostrava o identificador interno no lugar do nome. O aviso do rodapé cobria o botão de salvar.
- **Texto miúdo:** de 5 a 10 textos abaixo de 12 px por etapa para nenhum.
- **Ficou de fora:** “Corrigir” para tom e andamento, que o mock mostrava no Resultado: o compasso já se escolhe na tela, e o tom se corrige na cifra.
- **Testes:** `audio_import_etapas_test.dart` refaz o caminho nos três tamanhos. Cinco mudanças desfeitas de propósito, cinco reprovações.

## E-016 · F4.1: Estudo com a cifra grande (2026-12-26)

**Status:** 🟢 entregue

- **Altura da cifra:** de 28% para 70% da tela em 393×851, e de 8% para 62% em 375×667 (na cena com stems, tom e acordes).
- **Player:** embaixo, com alvos de 48 px ou mais. Dois toques em “voltar 5 segundos” voltam dez. Um botão só marca o começo do trecho, o fim e a volta à música inteira.
- **O que ouvir:** o nome do que toca fica à vista, com ou sem stems. As sete opções abrem num painel que não cobre o player nem para a música.
- **Nada saiu:** diagramas, afinação, capotraste, palhetada, metade e dobro do andamento e metrônomo continuam, a um toque. Quem usava a palhetada precisa ligá-la uma vez.
- **Testes:** `study_page_test.dart` mede a altura nos dois celulares, os 5 segundos, o painel e o Voltar. Seis mudanças desfeitas de propósito, seis reprovações.

## Defeito · erro de escrita que escapava na conexão da banda (2026-12-26)

**Status:** 🟢 corrigido

- **Como apareceu:** a suíte completa reprovou uma vez em “quem não foi designado não tem cópia e não assume”, com `Write failed (Broken pipe)`. Sozinho, o arquivo passou cinco vezes em cinco.
- **Causa:** `_Quadros`, em `pareamento_da_banda.dart`, ouvia só a leitura. Quando o outro lado fecha antes, o erro da escrita sai por `Socket.done`, que ninguém ouvia. Vale para pedir a cópia, falar com a caixa de cifras e entrar na banda.
- **Correção:** ouvir `Socket.done` e tratar como conexão encerrada.
- **Teste:** `banda_ancora_test.dart`, “a escrita recusada vira erro da banda e não escapa sozinha”: 20 conexões já derrubadas. Sem o conserto, reprova com o mesmo erro.
- **Relação com o passado:** a entrada de 2026-12-17 do PENDING deixou um `Connection reset/closed` sem causa provada. O caminho é o mesmo; que seja o mesmo defeito é provável, não provado.

## Defeito · o número não aparecia para quem entra na banda (2026-12-26)

**Status:** 🟢 corrigido

- **O que acontecia:** quem pedia para entrar ficava em “Enviando o pedido…” até a aprovação. O número de quatro dígitos só aparecia para quem aprova, e a conferência entre os dois aparelhos não podia ser feita.
- **Causa:** desde a [ADR-0063](adr/0063-varias-bandas-por-musico.md) (várias bandas por músico), `BandasNoApp.entrada` lia só a banda ativa. A banda em que se está entrando só vira ativa depois de aprovada.
- **Por que passou:** os testes de tela usavam uma banda falsa, já com o número. A prova com duas bandas de verdade, no simulador de iPhone, mostrou o defeito.
- **Correção:** o gerenciador guarda a entrada em curso, avisa a tela e a limpa na aprovação ou na recusa.
- **Teste:** `bandas_no_app_test.dart` compara o número nos dois aparelhos em toda entrada. Sem o conserto, seis casos reprovam.

## E-016 · Fase 3 (Entrar e não perder): 8 de 9 (2026-12-26)

**Status:** 🟢 8 de 9 entregas; a F3.1 espera o fim do alpha, e falta conferir com a banda

- **Tarefas, contadas no app em 393×851:** fazer um backup foi de 51 para 4 ações, e aprovar um músico, de 3 para 2. As outras quatro medidas ficaram como estavam. São os números do desenho.
- **Entrar numa banda:** ler o QR (ou colar a mensagem do convite) e confirmar o nome.
- **Nas 167 cenas comparáveis com 2026-12-24:** textos cortados, de 41 para 0; estouros, de 3 para 0; botões sem nome, de 19 para 4, os quatro no editor de cifra; textos abaixo de 12 px, de 668 para 391, como na Fase 2.
- **Fora desta fase:** F3.1, “Entrar na minha banda” na primeira tela. O dono decidiu que entra depois do alpha ([ADR-0070](adr/0070-portao-e-escopo-do-alpha-da-banda.md), emenda 1).
- **Testes:** 1.737 do app, em três rodadas completas seguidas, e 172 medições de tela.
- **Nos aparelhos:** 12 arquivos de prova passaram no simulador de iPhone e no emulador Android. O novo, `entrar_fase3_plataforma_test.dart`, vai do convite colado até seguir quem conduz, com duas bandas de verdade no mesmo aparelho. Foi ele que achou o defeito do número, descrito acima.
- **Não provado:** câmera lendo o QR, convite por aplicativo de mensagem, contatos do celular e dois aparelhos no mesmo Wi-Fi. Fica para o ensaio.

## E-016 · F3.5: Nomes dos papéis (2026-12-26)

**Status:** 🟢 entregue

- **Na lista de músicos:** cada papel vem com o que faz: “guarda a banda e aprova quem entra”, “troca de música para todo mundo”, “assume se o aparelho principal parar”.
- **Avisos e confirmações:** 20 textos reescritos em português, inglês e espanhol.
- **Empate na votação:** só quem desempata lê “escolha quem fica”; os outros leem de quem falta a escolha. Antes todos liam a mesma frase.
- **Verificador:** `palavras_do_musico_test.dart` reprova âncora, sucessor, condutor e líder em qualquer texto dos cinco arquivos de idioma. Ficam de fora a função “Líder” em Pessoas e quatro termos de mesa de som da prévia.
- **O código e as ADRs não mudaram:** lá os nomes continuam os mesmos.

## E-016 · F3.4: Banda de quem participa (2026-12-26)

**Status:** 🟢 entregue

- **Um toque:** abre a música em que a banda está e já acompanha. Antes era preciso abrir o evento certo e tocar em “Seguir” lá dentro.
- **Que lista abre:** quem conduz só envia a música e a posição. O app usa o evento mais próximo com essa música nessa posição, para vir com o tom combinado; sem evento assim, usa a biblioteca. O nome do evento aparece no cartão.
- **Música que falta:** o cartão diz “uma música que você não tem” e não oferece abrir outra. Quando a banda vira para uma que existe no aparelho, o botão volta.
- **Quem criou a banda e passou a condução** também vê o cartão; quem conduz, não.
- **Atualiza sozinho:** o evento que chega da banda aparece sem sair da tela.
- **Testes:** `banda_no_palco_test.dart`, com rede simulada.
- **Limite:** se dois eventos têm a mesma música na mesma posição, vale o mais próximo.
- **Não conferido:** dois aparelhos de verdade no mesmo Wi-Fi.

## E-016 · F3.2: Entrar pela câmera (2026-12-26)

**Status:** 🟢 entregue

- **Sem banda:** uma frase de para que serve e dois caminhos, com o convite primeiro. Quem não tem câmera vê só “Colar convite”.
- **Convite errado:** a recusa vem antes de pedir o nome.
- **Nome:** já vem preenchido com o último que a pessoa disse. Antes vinha o nome da máquina.
- **Tipo:** quem entra não escolhe mais “banda ou coral”; o convite não traz essa informação, e só quem criou a banda vê a etiqueta.
- **Se falha:** o motivo aparece na mesma tela. Quem saiu dela vê o número na Banda e a recusa no rodapé.
- **Medido (393×851):** a tela de entrar caiu de 6 para 3 alvos de toque, e o texto de contraste baixo sumiu.
- **Testes:** `banda_page_test.dart`, `bandas_page_test.dart`.
- **Não conferido:** a câmera lendo um QR num celular de verdade. O pedido enviado não tem como ser cancelado; o núcleo não oferece isso.

## E-016 · F3.3: Convidar e receber (2026-12-26)

**Status:** 🟢 entregue

- **Mensagem:** leva o convite e o que fazer com ele. O app acha o convite no meio do texto colado (`conviteNoTexto`). Continua valendo por pouco tempo, e só entra quem é aprovado.
- **QR:** só aparece ao tocar em “Convidar músico”. Antes ocupava 332 px, sempre aberto.
- **Nomes:** na lista, na decisão entre duas versões e nas músicas de um evento, o código interno deu lugar ao título. Música que falta no aparelho aparece como “uma música que você não tem”.
- **Medido (393×851):** o que rola na tela de quem lidera caiu de 1.927 para 579 px; textos menores que 12 pt, de 8 para 0.
- **Lista de bandas:** com uma só, some; com duas ou mais, continua em cima.
- **Testes:** `banda_page_test.dart`, `bandas_page_test.dart`, `pedido_no_topo_test.dart`, `enviar_a_banda_test.dart`, `decidir_na_tela_test.dart`.
- **Não conferido:** o envio por um aplicativo de mensagem num celular de verdade.

## E-016 · F3.6: Pessoas em um toque (2026-12-26)

**Status:** 🟢 entregue

- **Contato:** um toque e a escolha no aparelho bastam. Nome que já está na lista não entra de novo.
- **Sem código:** o campo “Banda”, que vinha preenchido com “local”, saiu; a formação herda a banda ativa.
- **Mais:** telefone, e-mail, função principal, Líder e Administrador, cada permissão com uma linha que a explica.
- **Aparelho:** liga-se dentro da pessoa, e só aparece quando há aparelho da banda para ligar.
- **Sair com mudança** pergunta antes, na pessoa e na formação. Excluir foi para dentro de cada uma.
- **Onde não há contatos do aparelho** (computador), o botão não aparece.
- **Testes:** `comunidade_page_test.dart`, com a ponte real, e `agenda_editor_page_test.dart`.
- **Não conferido:** escolher um contato num celular de verdade depois desta mudança; o seletor do sistema é o mesmo de antes.

## E-016 · F3.7: Início que responde “e agora?” (2026-12-26)

**Status:** 🟢 entregue

- **Medido:** aprovar um músico, 2 toques (eram 4 ações); abrir o próximo evento seguindo a banda continua em 2.
- **Onde abre:** evento de hoje a sete dias → Início; sem evento perto → Biblioteca. Se a agenda não se lê, a biblioteca decide.
- **Continuar:** as dez últimas ficam no `ajustes.json` deste aparelho (`ultimas_abertas.dart`) e o Início mostra três. A cifra diz quando foi aberta; o Estudo diz onde parou e recomeça dali. Música apagada some da lista.
- **Backup:** cobra depois de 14 dias, ou se nunca houve um. Antes disso fica no fim da tela, sem cobrar.
- **Saiu do Início:** “Importar áudio” para quem já tem músicas (está na Biblioteca e em Ajustes) e o “Bem-vindo”, que piscava antes de o conteúdo carregar.
- **Testes:** `home_page_test.dart`, `tela_inicial_test.dart`, `ultimas_abertas_test.dart`, `study_page_test.dart`.

## E-016 · F3.8: Backup em um botão (2026-12-26)

**Status:** 🟢 entregue

- **Medido:** fazer um backup custa 4 toques e nenhuma rolagem com 313 músicas (eram 51 ações). A página saiu de 71.899 px de rolagem para zero no celular de 393×851.
- **Último backup:** a data sai do nome do arquivo na pasta de backups. Se uma cópia do mais novo foi levada para fora, o app anota isso na mesma pasta; sem a anotação, a frase termina em “só neste aparelho”.
- **Lixeira dos stems:** saiu da lista do backup. “Ver e apagar” leva à tela Stems guardados, que já confirmava antes de excluir; ao voltar, a escolha feita continua.
- **Sem senha:** a tela diz que quem tiver uma cópia lê cifras, agenda e contatos. Cifrar o arquivo não faz parte desta entrega.
- **Testes:** `backup_page_test.dart` e `ultimo_backup_test.dart`.

## E-016 · F3.9: Menu ou barra, à escolha (2026-12-26)

**Status:** 🟢 entregue

- **Como é:** a barra é a mesma da tela larga. A escolha vale na hora, sem reabrir o app, e é lida antes do primeiro quadro.
- **Guardada em** `ajustes.json`, por `ajuste_local.dart`, que lê e grava sem espera no meio: dois ajustes seguidos não se apagam.
- **Testes:** `troca_de_area_test.dart` (padrão, escolha guardada, arquivo estragado, um toque para trocar de área em 375×667, tela larga).

## E-016 · Fase 2 (Achar e preparar) fechada (2026-12-25)

**Status:** 🟢 13 de 13 entregas; falta conferir com a banda, no ensaio

- **Tarefas, contadas no app em 393×851 com 313 músicas inventadas:** achar uma música no meio da lista foi de 42 para 3 ações; ensaio avulso com cinco músicas, de 47 para 9; montar evento com seis músicas, de 36 para 18. São os números do desenho.
- **Sem ganho:** o backup leva 51 ações (eram 54). Quase tudo é rolagem da lista dele, que é da F3.8.
- **Nas 167 cenas comparáveis com 2026-12-24:** textos cortados, de 41 para 1; estouros, de 3 para 0; botões sem nome, de 19 para 4 (os quatro no editor de cifra, da Fase 4); textos abaixo de 12 px, de 668 para 391 (325 deles no editor de cifra e na importação de áudio, da Fase 4). O contraste baixo foi de 118 para 124: os seis novos são botões desligados, que a WCAG dispensa.
- **Defeitos provados na auditoria:** BACKUP-PESSOAS, COL-1, EDE-1, ENS-1, ESTUDO-CIFRA e NAV-2 não acontecem mais.
- **Nos aparelhos:** `preparar_fase2_plataforma_test.dart` (novo) e mais dez arquivos de `integration_test/` passaram no emulador Android `kentron` e no simulador iPhone 18 Pro (iOS 27.2), com o núcleo real.
- **A prova achou um defeito:** ao colar uma segunda cifra logo depois da primeira, o aviso de que a música entrou cobria o Salvar da tela de colar. Corrigido em `library_page.dart`, com caso novo em `oferta_ao_salvar_test.dart`.
- **Não provado:** a banda montando um evento de verdade; cifra copiada dos sites que ela usa (os textos dos testes são inventados); celulares físicos.

## E-016 · F2.13: Uma palavra para cada coisa (2026-12-25)

- **Gate:** `palavras_do_musico_test.dart` lê os cinco arquivos de texto e reprova “obra”, “Modo Palco” e “grupo” fora da lista de direito autoral. Na primeira rodada pegou dois textos que a busca à mão deixou passar.
- **Conferido:** a comparação de eventos (`linhasLegiveisDoEvento`) tinha o português escrito no código; foi para os arquivos de idioma.
- **Sobrou para a F3.5:** âncora, sucessor e condutor.

## E-016 · F2.12: Dados da música sem trocar o que foi digitado (2026-12-25)

- **Medido no iPhone 8:** os alvos na tela foram de 13 para 6, o estouro acabou e nada rola (eram 1369 px).
- **Contraste:** o único texto abaixo de 4,5 é o Salvar apagado enquanto nada mudou. Botão inativo fica fora da regra da WCAG, e não foi mexido.
- **Prova:** `dados_da_musica_page_test.dart`; o teste antigo, que aceitava a troca do que foi digitado, foi substituído por dois que a proíbem.

## E-016 · F2.3: Colar a cifra do jeito que vier (2026-12-25)

- **Núcleo:** `notation_bundle::texto_colado` reconhece acorde, seção, tom, capotraste e cabeçalho; o que não reconhece fica no texto. Onze testes, entre eles a mesma música nas duas formas dando o mesmo modelo, posição por posição.
- **Tom:** o que está escrito vale; sem ele, sai dos acordes e a tela diz “provável”. Empate não vira palpite. No arquivo, o tom deduzido não é gravado, porque ninguém o conferiu.
- **Limite:** sem coluna alinhada na origem (fonte proporcional que comeu espaços), o acorde cai onde a coluna diz. A prévia existe para isso ser visto antes de salvar.
- **Prova:** `texto_colado.rs`, `colar_cifra_page_test.dart` e, com o núcleo real, `bridge_test.dart`.

## E-016 · F2.2: linhas e filtros que se explicam (2026-12-25)

- **Medido em 393×851:** textos cortados foram de 8 para 0.
- **Saiu da barra:** o ícone da Agenda (está no menu) e o de recarregar. Puxar a lista para baixo ainda relê, e a tela relê sozinha depois de cada mudança.
- **Decidido pelo dono em 2026-12-25:** importar áudio também no “+”. A entrada em Ajustes continua.
- **Prova:** `library_page_test.dart`, `library_page_filtros_test.dart` e `lista_paginada_test.dart`. Este último também pegou um teste da Agenda que ainda procurava o lápis tirado na F2.5; foi acertado.

## E-016 · F2.1: busca na Biblioteca (2026-12-25)

- **Medido em 393×851:** achar a música 157 de 313 caiu de 42 ações (7 toques e 35 rolagens) para 3 (2 toques e uma palavra digitada).
- **Decisão:** quem acha a música pela busca e abre a cifra continua podendo virar de música pela Biblioteca inteira (ou pela lista filtrada), não só pelo resultado da busca.
- **Fica para depois:** procurar por trecho da letra pede índice no núcleo, como o épico já dizia.
- **Prova:** `library_page_test.dart` e a tarefa “achar a música do meio da lista” em `medicoes/ux`.

## E-016 · F2.11: Ajustes pela ordem de uso (2026-12-25)

- **Medido em 393×851:** Importar, Backup e Pessoas saíram de mais de 2.100 px abaixo do topo para a primeira tela.
- **Feito:** ordem nova das seções, `_LinhaDeAjuste` com folha de escolha, `devolverEscolhasDeCompasso` para o “Desfazer”. Glossário e primeiro uso foram para “Sobre”.
- **Continua valendo:** escolha que não grava volta ao que era e diz por quê.
- **Prova:** `ajustes_page_test.dart`, `registro_de_compasso_test.dart` e `palco_letra_test.dart`.

## E-016 · F2.9: o evento recebido diz as músicas (2026-12-25)

- **Feito:** o núcleo passou a devolver `musicas` na conferência do pacote (nome, tom do evento e estado); a tela deixou de mostrar o código da obra e a conta “6 obra(s) nova(s) · 0 igual(is)”.
- **Continua valendo:** pacote danificado, cifra que não abre ou música que falta travam o botão, e o motivo aparece antes da lista.
- **Prova:** `agenda_pacote` (13 testes no núcleo) e `importar_agenda_page_test.dart`; textos menores que 12 px foram de 3 para 0.

## E-016 · F2.4: montar o evento (2026-12-25)

- **Medido em 393×851, com 313 músicas:** seis músicas em 18 ações (eram 36), sem nenhuma rolagem.
- **Feito:** `EscolherMusicasPage`, com a mesma busca do Ensaio; `MusicaNoEditor`, fechada ou aberta. “Escala desta música” sem ninguém escalado leva direto a “Quem toca”.
- **Mudou de lugar:** o link de reunião desceu para depois das músicas; histórico e enviar à banda foram para o ⋮ no celular.
- **Achado no caminho:** a linha da escala estourava 6 px em 360 px de largura. O teste novo pegou.
- **Prova:** `agenda_editor_page_test.dart`, com 360×640.

## E-016 · F2.6: evento legível no celular (2026-12-25)

- **Feito:** `MusicaDoEvento` substitui a tabela de 620 px. `quem_sou.dart` guarda o nome no `ajustes.json`; aceita mais de um, porque a mesma pessoa pode ter nomes diferentes em duas bandas. A lista de quem toca foi para depois das músicas.
- **Privacidade:** o nome fica só neste aparelho. Não vai no pacote do evento nem para a banda.
- **Medido em 393×851:** nenhum texto abaixo de 12 px (eram 9), nenhum cortado, e a folha cabe quase inteira na tela.
- **Prova:** `evento_da_agenda_page_test.dart`, com 360×640 e a reabertura do evento.

## E-016 · F2.8: ensaio avulso (2026-12-25)

- **Medido em 393×851, com 313 músicas:** ensaio avulso de cinco músicas em 9 ações. Eram 47, das quais 38 rolagens.
- **Feito:** `busca_de_musicas.dart` tem a busca, o campo e a lista de marcar, que servem também à Biblioteca e ao evento. `KentronRodape` prende a ação da tela embaixo, acima do teclado.
- **Prova:** `busca_de_musicas_test.dart` e `ensaio_page_test.dart`, com 313 músicas numa tela de 375×667 e o teclado aberto.

## E-016 · F2.5: agenda que responde (2026-12-25)

- **Medido em 393×851:** 36 textos com menos de 12 px viraram nenhum; os ícones sem nome no topo foram de cinco para um menu.
- **Feito:** `EventoNaLista` serve à Agenda e ao Início; `CartaoDoProximoEvento` é o cartão maior. “Faltam 2 cifras” só aparece quando a tabela do evento foi lida.
- **Mudou de lugar:** o lápis saiu da lista e a edição está no menu do evento, como a auditoria pediu na AGE-5. São dois toques a mais para editar.
- **ADR-0066:** a regra das quatro horas continua. Saiu só a frase que repetia a hora do fim.
- **Prova:** `agenda_page_test.dart`, `horario_da_agenda_test.dart` e `home_page_test.dart`.

## E-016 · F2.7: datas por extenso (2026-12-25)

- **Feito:** `dataPorExtenso`, em `core_l10n`, é a única função de data. Evento, ensaio, evento recebido, editor, histórico do evento e escolha da versão da banda passam por ela.
- **Editor:** a data deixou de ser digitada. O gravado continua `AAAA-MM-DD`, então arquivo, `.ics` e pacote não mudam.
- **Data que não existe**, vinda de um arquivo de fora, aparece como está e é recusada ao salvar, com “Escolha outra”.
- **Prova:** `data_do_evento_test.dart` confere pt, pt_PT, es, es_ES e en.

## E-016 · F2.10: projeção limpa (2026-12-25)

- **Feito:** fechar, setas, contador e cursor somem depois de 3 segundos. Voltam ao tocar ou mover o cursor, e a letra não sai do lugar.
- **Escolha:** com os botões escondidos, um toque no lugar deles só os traz de volta. Sem isso, quem procurasse o “fechar” viraria a letra diante do público.
- **Leitor de tela:** os botões ficam sempre visíveis.
- **Prova:** quatro testes novos em `projection_page_test.dart`.

## E-007 B1, OFL das fontes, flake da banda e sonda da transcrição (2026-12-26)

**Status:** 🟢 entregue e provado no que não depende de decisão do dono; **GAP da transcrição** segue só diagnosticado (sem mudança de código).

- **E-007 B1 (UI + playlist local):** `ReferenciasPorLinkPage` é alcançada por Biblioteca → "+" → **Referências por link**; cola um link do YouTube, o resolvedor oficial (`identidade_do_link.dart`, chave só de ambiente) traz título, artista, duração e versão e a referência entra na playlist local `referencias.json` (`referencias_de_musica.dart`), sem baixar áudio, letra ou cifra de terceiro. Lista: adicionar deduplicado por provedor:id, remover com Desfazer, mover, abrir no YouTube, estado vazio e falha em `FraseDeErro`/`avisarErro`. Segue `padrao-de-ux`; cena em `medicoes/ux/telas_da_casa_test.dart` medida nas quatro larguras, fotos dos dois celulares conferidas. **Provas:** `referencias_de_musica_test` 9, `referencias_por_link_page_test` 7, `identidade_do_link_test`, `medicoes/ux` cena referencias 4/4; `flutter analyze` limpo; `check_arb`/`verificar_l10n --tudo` verdes. **Limites:** chave real do dono não exercitada ao vivo; criar playlist remota no YouTube (OAuth) não foi implementado; Spotify segue adiado.
- **OFL das fontes:** `assets/fonts/OFL.txt` entrou em `pubspec.yaml`; `registrarLicencasDoApp()` (`licencas.dart`) registra a licença no `LicenseRegistry` uma vez por processo e é chamado no `main`; Ajustes → Sobre → **Licenças de terceiros** (`ajustes_page.dart`) abre `showLicensePage` com nome e versão do app. **Provas:** `licencas_test` 2/2 (texto OFL carregado do bundle e segunda chamada sem duplicar) e caso novo em `ajustes_page_test` (abre `LicensePage` e acha IBM Plex Sans). **Limite:** não houve nova build/IPA nesta rodada.
- **Flake do teste de reabertura:** `banda_no_app_test.dart` espera `m.banda.papel == PapelNaBanda.membro` com `limiteDaRedeDeTeste`; 5/5 execuções isoladas passam e a mutação que remove `_papel = PapelNaBanda.membro` em `_abrirMembro` reprova em 15 s com a razão. Na primeira suíte completa após esta entrega, outro teste do mesmo arquivo (`quem não foi designado não tem cópia e não assume`) falhou 1 vez e passou isolado; a segunda suíte completa passou — o flake residual ficou registrado em `PENDING` para investigar se repetir.
- **GAP da transcrição (sonda, sem código novo):** a sonda de 2026-12-26 em *Depois da Guerra* (ver [GAP](gaps/2026-12-22-transcricao-inventa-creditos-e-engole-voz.md)) mostrou que `-tp 0.4` no arquivo inteiro piora o fim (colapsa em "O amor é só isso."/"E aí"), que a janela final 253,16–277,74 s e pedaços de 15/8 s devolvem laços ("Eu não sei…", "Eu não me engano…", "Eu já sou o meu Deus…") e que o fim isolado devolve frases esparsas. Nenhuma leitura recupera a letra: não há correção segura de código aqui; ficam para decisão/insumo modelo/VAD, tempo no aparelho e a união mix ∪ MIMO.
- **Provas gerais:** `flutter analyze` limpo; `flutter test` **1650 verdes, 7 pulados** (segunda rodada completa); `auditoria_seguranca.py --entrega` sem bloqueio; `documentation.py check`, `verificar_refs.py` e `verificar_adr.py` limpos. **Auditoria:** `docs/audit/2026-12-26-e007-b1-ofl-transcricao.pdf` (0 achados; P3 acima).

## E-016 · Fase 1 (Palco) fechada (2026-12-25)

**Status:** 🟢 8 de 8 entregas; falta conferir com a banda, no ensaio

- **Cifra na tela do Palco, desde a auditoria:** de 67% para 74% no celular, de 50% para 67% no iPhone 8 e de 75% para 80% no notebook. No notebook e nos tablets a música da foto cabe inteira.
- **Tarefas:** abrir o próximo evento seguindo a banda foi de 6 para 2 toques. O backup foi de 54 para 55 ações, porque a tela de Ajustes cresceu. As outras não mudaram.
- **Nos aparelhos:** `palco_fase1_plataforma_test.dart`, `sessao_plataforma_test.dart` e `smoke_plataforma_test.dart` passaram no emulador Android `kentron` e no simulador iPhone 18 Pro (iOS 27.2), 7 testes em cada um. A rede é um par em memória, e a tecla do pedal é simulada.
- **Não provado:** pedal físico, vibração sentida na mão, aparelho saindo do Wi-Fi e a rede entre celulares de verdade.

## E-016 · F1.8: detalhes do palco (2026-12-25)

**Status:** 🟢 entregue; a vibração precisa ser sentida em um aparelho físico

- **Ouvir:** a linha só aparece quando o arquivo existe no aparelho. O toque abre o Estudo com a gravação.
- **Vibração:** só quando a música muda mesmo e foi a pessoa que virou. Quando é a banda que vira, o aparelho fica quieto. O teste conta os pedidos de vibração; se ela é sentida, só um celular diz.
- **Anotação:** 48 px, uma linha; o toque mostra o texto inteiro, em até 40% da tela. Some enquanto a pessoa conduz, no celular e na tela dividida. Um teste confere que o texto não vai nas mensagens da banda.
- **Se a anotação não puder ser lida,** a linha não aparece; o erro continua sendo mostrado no Estudo.
- **Testes:** `palco_detalhes_test.dart`, e casos novos em `palco_letra_test.dart` e `banda_page_test.dart`.

## E-016 · F1.4: seguir com um toque (2026-12-25)

**Status:** 🟢 entregue; falta conferir com a banda, em aparelhos de verdade

- **Medido:** abrir o próximo evento seguindo a banda custava 6 toques e custa 2, sem rolar, em 393×851. A tarefa passou a ser contada a partir do Início, que é onde o app abre; antes a contagem partia da Biblioteca, pelo menu.
- **Olhar não é seguir:** enquanto a pessoa não toca em “Seguir”, o aparelho só escuta. Ele não responde a quem conduz, e a página não anda.
- **A faixa some** quando quem conduz para de publicar (o mesmo tempo do “sem sinal”) e volta quando alguém entra de novo. Quem conduz nunca a vê.
- **Ficou para a F3.4:** “Seguir” dentro da tela Banda, que precisa saber qual lista abrir. O aceite dela já pede isso.
- **Testes:** `palco_seguir_test.dart`, com rede em memória, e a tarefa em `medicoes/ux/tarefas_test.dart`.

## E-016 · F1.7: quem acompanha e o que vem (2026-12-25)

**Status:** 🟢 entregue; falta ver um aparelho sair da rede de verdade

- **O que mudou:** onde havia só um número, há a lista da banda. A pessoa que ainda não abriu o Palco também aparece. No celular a mesma lista abre pelo “Avisar” ou pelo botão da banda.
- **Quando alguém some,** a linha vira “Sem sinal há 20 s” depois de três posições sem resposta (a banda publica uma por segundo), e volta sozinha. O tempo anda de cinco em cinco segundos, para a tela não se redesenhar à toa.
- **Não entrou:** a latência de cada aparelho. Ela segue na pendência da E-006.
- **Testes:** `palco_maestro_test.dart` tira um aparelho da rede e o traz de volta, pula três músicas e enche a banda com nove nomes compridos em letra de 200%. A rede ali é um par em memória; a saída de um aparelho físico fica para o ensaio.

## E-016 · F1.5: avisar sem esconder a cifra (2026-12-25)

**Status:** 🟢 entregue; falta conferir com a banda, em aparelhos de verdade

- **Medido:** no iPhone 8 a folha cobre 30% da tela, e no celular, 40%. Nos dois, a primeira estrofe da música da foto fica inteira à vista. Antes, um diálogo com botões de 36 px abria no meio da cifra.
- **A janela da cifra de quem conduz,** com um aviso no ar: de 469 para 579 px no celular e de 285 para 395 px no iPhone 8.
- **Botões:** 56 px em duas colunas; em tela com menos de 700 px de altura, 48 px em três colunas, sem cabeçalho. O desenho aprovado previa 56 nos dois; com 56 a folha cobria a última linha da estrofe no iPhone 8.
- **Estados:** na página, por conta própria, sem a música, sem sinal e ainda não entrou. “Por conta própria” é um campo novo e opcional na resposta do aparelho; uma versão antiga do app o ignora e aparece como “na página”.
- **Dois defeitos achados e corrigidos na rede da banda:** quando quem conduz não é o aparelho principal, a confirmação do aviso não chegava a ele, e o aparelho principal nunca respondia que estava acompanhando. O teste com soquetes reais no mesmo computador falhava antes e passa agora.
- **Testes:** `palco_avisos_test.dart` e um caso novo em `banda_ancora_test.dart`.

## E-016 · F1.6: a cifra em colunas na tela grande (2026-12-25)

**Status:** 🟢 entregue

- **Medido:** a música da foto passava 540 px da tela em 1280×800 e 440 px em 1440×900. Agora cabe inteira nos dois, em duas colunas, e também em 800×1280. Com o painel de quem conduz aberto no notebook, também cabe.
- **Quando divide:** cada coluna precisa de 20 letras de largura no tamanho escolhido, e a janela, de 360 px de altura. Celular em pé e deitado continuam rolando para baixo.
- **O que não se parte:** a linha com os acordes dela e a tablatura. Um trecho de tablatura maior que a coluna sai em pedaços.
- **Achado no caminho, corrigido:** as teclas da F1.2 roubavam as setas do campo de recado, e depois de enviar um recado o pedal não valia mais.
- **Medidor:** passou a ler a janela da cifra quando ela anda para o lado.
- **Testes:** `palco_colunas_test.dart` confere a ordem de leitura, a roda, o arrastar e que nenhuma linha sai cortada em três telas, cinco letras e texto de 100% e 200%.

## E-016 · F1.2: virar sem mirar (2026-12-25)

**Status:** 🟢 entregue; o pedal de verdade falta conferir com a banda

- **O que mudou:** a cifra anda meia página por toque ou tecla, e a última linha lida continua na tela. Dois toques seguidos somam. A próxima música abre do alto.
- **A música da foto,** que passa 696 px da tela no celular e 880 px no iPhone 8, se lê inteira com três e quatro toques.
- **Pedais** se apresentam ao aparelho como teclado e mandam setas, Page Up, Page Down ou espaço. As seis teclas foram testadas; nenhum pedal físico foi ligado.
- **Com um botão em foco,** o espaço continua sendo dele.
- **Onde se descobre:** uma frase na seção “No palco” de Ajustes.
- **Testes:** `palco_virar_test.dart` lê 96 linhas do começo ao fim em três telas e cobra que nenhuma fique sem aparecer.

## E-016 · F1.1: tamanho da letra (2026-12-25)

**Status:** 🟢 entregue

- **O que mudou:** 16, 18 (o de sempre), 21, 25 e 30 px na letra, em IBM Plex Sans; o acorde e o nome da parte acompanham, em JetBrains Mono, a 90%. Antes havia um tamanho só.
- **Onde fica guardado:** `ajustes.json`, na chave `palco_letra`, sem mexer nas outras. Vale para o aparelho, não para a banda. Arquivo estragado ou valor desconhecido dá o tamanho normal.
- **Se não der para guardar,** o tamanho vale na tela e o app avisa.
- **No celular a opção fica no menu, não como botão.** Com mais um botão no topo, o nome da música saía cortado em 360, 375 e 393 px; o teste do topo pegou.
- **Testes:** `palco_letra_test.dart` mede a fonte e o tamanho que saem na tela, fecha e reabre o Palco, e percorre Ajustes.

## E-016 · F1.3: mais cifra na tela (2026-12-25)

**Status:** 🟢 entregue

- **Medido, com o mesmo instrumento da auditoria:** 393×851, de 569 para 631 px (67% → 74%); 375×667, de 385 para 447 px (58% → 67%); 1440×900, de 674 para 724 px (75% → 80%); celular deitado, de 139 para 189 px (35% → 48%). O pedido era 70% e 65%.
- **O que mudou:** `rodape_do_palco.dart` junta em uma linha o que eram duas fileiras. Os comandos da E-006 F2.6 continuam: escritos na tela larga, numa folha no celular. Fora do sync, “ReSync com a banda” ou “Retomar com sync” aparece acima da cifra, a um toque.
- **Custo aceito:** no celular, Pausar e Desligar sync passam de um para dois toques.
- **PAL-9:** com o tom trocado, a linha mostra o tom em que a música está salva, e o primeiro item da lista volta a ele.
- **Achado no caminho, corrigido:** o rodapé sumia enquanto a cifra carregava e quando ela falhava, e um aviso do sistema cobria os botões. Agora ele é da tela, não da cifra.
- **Testes:** `palco_mais_cifra_test.dart` cobra os dois números e percorre sete tamanhos, três línguas e letra de 100% e 200%.

## E-011 · Fechamento: l10n por aceite assistido e termo de uso dispensado (2026-12-25)

**Status:** 🟢 E-011 fechado — C1 em 2026-12-20, C4 em 2026-12-24, **C2 por aceite assistido** e **C3 dispensado** em 2026-12-25.

- **C2 — l10n:** 610 chaves novas desde `3249ec4` lidas em pt-BR, en-US e es-419; **43 correções em es e 2 em pt**, 0 em en. Runbook [`2026-12-25-revisao-assistida-l10n.md`](runbooks/2026-12-25-revisao-assistida-l10n.md). **Não é revisão nativa:** en-US e es-419 seguem sem falante nativo declarado; o responsável escolheu o aceite assistido. **Provas:** `check_arb` 5 ARBs, `verificar_l10n --tudo`, `flutter analyze` limpo, `flutter test` 1328 verdes (7 pulados).
- **C3 — termo de uso dispensado:** o responsável informou que não é pessoa jurídica e não contratou advogados, e decidiu que o registro jurídico não é necessário: *"Melhor constar apenas o email para contato.. a responsabilidade já é inferida por meio do dono do repositório e publicação na loja"*. `docs/legal/termo-de-uso.md` virou página de contato (só `kentronapp@proton.me`, caminho histórico mantido); `docs/legal/README.md` registra a decisão; sem cláusulas, sem aceite e sem registro de aceite no app. A Política de Privacidade v1.1 segue como peça legal mantida (LGPD/loja). E-008 F3 perdeu a dependência do aceite do termo; E-014 P3 e o runbook do dossiê foram ajustados.
- **Auditoria:** [`docs/audit/2026-12-25-e011-c2-c3.pdf`](audit/2026-12-25-e011-c2-c3.pdf) — 0 achados; P3 declaram que assistido não é nativo, que o termo não deve ser reintroduzido sem nova decisão e que o contato na Política de Privacidade deve permanecer coerente.
- **Registros:** PENDING, ROADMAP, CHANGELOG e as menções da E-016 atualizados em 2026-12-25 depois que a sessão de E-016 liberou os arquivos.

## E-016 · Fase 0 encerrada e medida (2026-12-25)

**Status:** 🟢 13 de 13 entregas. A Fase 1 começa depois do ensaio

- **Testes de aparelho depois das mudanças de tela:** 27 no emulador Android e 28 no simulador iOS (iPhone 18 Pro, iOS 27.2), todos passando, contando o da tela acesa. Rodaram num pacote único por sistema, com o núcleo reiniciado entre um arquivo e outro.
- **Fora da rodada:** quatro testes que pedem gravações ou o acervo de seis obras; três que pedem outra máquina ou aparelho na rede; e o que navega pela biblioteca de quem roda, feito para o Mac.
- **As sete tarefas, recontadas:** achar uma música, de 42 para 25 ações; aprovar um músico, de 4 para 3. Quatro não mudaram, porque são das fases seguintes. “Áudio até a cifra” é contada à mão e não foi refeita.
- **Espaço da cifra:** Estudo no celular de 28% para 40%, e no iPhone 8 de 8% para 24%; Palco no iPhone 8 de 50% para 58%. No Palco do celular e do notebook, igual.
- **Medidor:** 153 testes passando. O único número que subiu foi um texto de baixo contraste em “Editar dados”: é o Salvar, apagado enquanto nada mudou.

## E-016 · F0.2: tela acesa (2026-12-25)

**Status:** 🟢 entregue; conferir nos aparelhos da banda durante o ensaio

- **O que mudou:** Palco, Ensaio, projeção e monitor pedem ao sistema que a tela não apague. O pedido sai ao fechar a última dessas telas ou quando o app some da frente. Abrir o Palco a partir do Ensaio e voltar não apaga nada.
- **Sem pacote novo:** o previsto era `wakelock_plus`. Ele depende do `dbus`, de licença MPL-2.0, que `tools/verificar_licencas_dart.py` recusa. O app já tinha um canal nativo no Android e no iOS; o pedido entrou nele e no macOS. O Windows usa uma função do sistema; o navegador, a Screen Wake Lock.
- **Se o sistema recusar,** a tela só apaga como antes, e a recusa vai para o registro do app.
- **Achado no caminho, corrigido:** a projeção mostrava o erro técnico no telão. O verificador da F0.12 não conhecia `snapshot.error`; agora conhece.
- **Provas:** no macOS, com o app rodando, `pmset -g assertions` mostrou o pedido por 12 s e o viu sair ao fechar a tela. O código do Android e o do iOS compilam. Suíte com 1588 testes passando; 8 mutações, todas pegas.
- **Quinze minutos sem toque, com o Palco de verdade aberto:** no emulador Android, com a tela programada para apagar em 30 s, 61 consultas ao sistema em 15 min 20 s, todas com a tela acesa; entre 24 e 39 s depois de sair do Palco, ela apagou. No simulador iOS, oito consultas a `isIdleTimerDisabled` deram “sim” com o Palco aberto, e a de depois deu “não”.
- **Cuidado na prova:** o emulador `kentron` vem com a tela que nunca apaga (`stay_on_while_plugged_in=1`), e assim qualquer resultado passaria. A regra entrou na skill `e2e-android-fisico`.
- **Limites:** nenhum aparelho físico. O simulador iOS nunca apaga sozinho, então lá a prova é do pedido, não da tela. No Windows, só a análise do Dart. No navegador, a sequência foi conferida com um substituto, porque o embutido nega a permissão. No Linux a tela ainda apaga.

## E-016 · auditoria de segurança da fase 0 (2026-12-25)

**Status:** 🟢 entregue — [relatório](audit/2026-12-25-e016-fase-0.pdf)

- **S-1 (médio, corrigido):** um backup forjado com `./comunidade.json`, ou `COMUNIDADE.JSON` em disco que não distingue maiúsculas, era gravado como veio, com vínculos entre aparelho e pessoa. Na raiz do backup só entra `comunidade.json`, com o nome exato; outro arquivo solto (`library.json`, por exemplo) recusa o backup.
- **S-2 (baixo, corrigido):** uma obra com o id `.removidas` seria apagada na abertura do app e ficaria no índice, e a biblioteca não abriria. O nome é recusado como id e como pasta do backup.
- **Provas:** os dois testes falhavam antes do conserto; núcleo com 327 testes passando. **Limite:** a revisão foi feita por quem escreveu as mudanças, sem aparelho.
- **Segue aberto:** dizer na tela que o backup não é cifrado, agora que leva contatos (entrou na F3.8).

## E-016 · F0.12: frases de erro (2026-12-25)

**Status:** 🟢 entregue

- **O que havia:** 95 lugares, em 27 telas, juntavam à frase o texto do núcleo ou do sistema (`Bad state: …`, nome de arquivo, “Closure”). O épico contava 39 avisos; a contagem de agora inclui o que aparece no corpo das telas.
- **O que mudou:** `avisarErro` (rodapé) e `FraseDeErro` (no meio da tela) mostram a frase e o botão “Ver detalhe”, que abre o texto técnico com “Copiar”. Nada do motivo se perde.
- **Recusas que a pessoa resolve** têm frase própria, por `fraseDoNucleo`: outra gravação, evento que já existe, arquivo que não é backup nem agenda, última pessoa administradora, aparelho de outra pessoa, nome vazio. Na banda, cinco casos novos: só o líder, pedido vencido, não aprovado, sem nome, conexão caiu.
- **Achados no caminho, corrigidos:** no diálogo de links, a falha saía no rodapé, atrás do diálogo; agora sai dentro dele. A importação de planilha dizia a mesma falha duas vezes. Na Início, com a letra em 200%, “Tentar novamente” espremia a frase letra por letra. “Gravação instrumental” aparecia em vermelho, como falha. Cinco mensagens mostravam o caminho inteiro de um arquivo; agora, só o nome (no backup, a pasta e o nome).
- **Provas:** `test/frase_de_erro_test.dart` lê o código de todas as telas e recusa texto técnico ou caminho em frase; `bridge_test.dart` provoca as recusas no núcleo de verdade (a dos stems é conferida só pelo texto em Rust). 12 mutações, todas pegas. Fotos em 375×667, 393×851, 1280×800, 1440×900 e 360×640 com letra em 200%.
- **Limite:** o texto de “Ver detalhe” continua em português em qualquer idioma: vem do núcleo e serve ao suporte. A importação de agenda ainda cita a música pelo identificador.

## E-016 · F0.9: backup que sai do aparelho (2026-12-25)

**Status:** 🟢 entregue (testes de tela, núcleo e ponte real; falta ver a folha do sistema num aparelho).

- **O fim do backup:** feito o arquivo, abre “Salvar em…” (diálogo no computador, folha do sistema no celular). Quem cancela vê “Backup feito, só neste aparelho”, o risco e o botão de novo. Entregue a outro app, a tela diz para conferir lá: o sistema não conta se o arquivo foi guardado.
- **Pessoas, contatos e formações** entram no backup, marcados de início (ADR-0067 §7). Pela ponte real: 1 de 1 pessoa de volta, antes 0 de 1.
- **O que não vai:** as chaves dos aparelhos. Um backup também não liga aparelho a ninguém, mesmo adulterado.
- **Ao restaurar por cima:** pergunta antes de trocar. O aparelho só segue ligado a quem tem o mesmo id e o mesmo nome dos dois lados, porque `p-1` pode ser gente diferente em cada aparelho; nos outros casos o vínculo sai e precisa ser refeito.
- **Corrigido junto:** o backup inteiro falhava quando a gravação estava dentro da pasta da música (nome repetido no ZIP).
- **Provas:** 1567 testes do app e 325 do núcleo; 10 mutações, todas acusadas (uma só depois de o teste passar a cobrir o caso real).
- **Limite:** o aviso “só neste aparelho” vale enquanto a tela está aberta. A data do último backup é a F3.8.

## E-016 · F0.13: cinco acertos pequenos (2026-12-25)

**Status:** 🟢 entregue (AGE-5, BIB-3, DAD-1, IMP-2 e EST-3).

- **Agenda:** a lista ganhou espaço no fim, e o último lápis e as setas das páginas ficam acima do “Novo evento”.
- **Páginas:** a página nova abre no topo, na Biblioteca e na Agenda. As setas se chamam “Página anterior” e “Próxima página”; diziam “Música anterior” e “Próxima música”.
- **Editar dados:** deixou de ser janela. A tela rola, título, artista e tom vêm primeiro, e o Salvar fica à vista com o teclado aberto. Estourava 1 px em 393×851, 185 px no iPhone 8 e 285 px com o teclado; agora nada estoura. Sair com mudança pergunta, e uma falha ao gravar não apaga o que foi digitado.
- **Importar áudio:** o botão era só “›”; agora é “Continuar”. “Salvar cifra” fica para a F4.2, quando o botão gravar de fato.
- **Estudo:** “Excluir stems” e “Excluir stems e separar novamente” foram para “Mais opções”. A área da cifra passou de 240 para 344 px em 393×851 e de 56 para 160 px no iPhone 8.
- **Limite:** “Sugerir do arquivo” ainda troca o que foi digitado; é a DAD-2, na F2.12.
- **Prova:** nove mutações, todas reprovadas; suíte do app verde.

## E-016 · F0.11: toda tela diz o nome, e o Voltar passa pelo Início (2026-12-25)

**Status:** 🟢 entregue (NAV-1, NAV-2 e EVE-6).

- **Nome:** abaixo de 430 px, 14 telas mostravam só o logotipo. Outras cinco cortavam nome comprido, de música, de evento ou da própria tela. Agora o nome quebra em duas linhas e, se nem assim couber, diminui. Nunca termina em reticências. O componente é um só, `NomeDaTela`.
- **Estudo e editor de cifra** trazem o nome da música e, embaixo, o que se faz ali. No evento, só “Compartilhar” fica na barra do celular; o resto está em “Mais opções”, com o nome escrito e Excluir por último.
- **Marca:** saiu da barra e ficou no menu. Na tela larga, sem menu, continua na barra.
- **Voltar:** de Biblioteca, Agenda, Banda ou Ajustes, leva ao Início; no Início, sai. Antes fechava o app em qualquer uma. Com o menu aberto, só fecha o menu.
- **Achado:** se a barra fosse redesenhada com um aviso aberto, como ao girar o aparelho, o menu virava uma seta, e tocar nela esvaziava a tela. Corrigido nas telas que usam a barra do app.
- **Prova:** as 29 telas em 360 px nas três línguas, o Voltar nas quatro áreas em celular e notebook, e seis mutações, das quais cinco reprovam. A sexta dá o mesmo resultado por outro caminho.

## Teste da porta ocupada esperava menos do que o sistema leva (2026-12-25)

**Status:** 🟢 resolvido. `pareamento_porta_alheia_test.dart` falhou uma vez na suíte inteira, com “porta em uso”.

- **Causa, medida:** o Dart fecha o soquete em outra thread, depois de o `close` voltar. Reabrir a mesma porta na hora falha em 18% das vezes com a máquina livre e em 10% com seis processos. Não era outro teste nem vazamento.
- **Conserto:** o teste espera até dois segundos. Uma porta esquecida aberta não volta nunca, e tirar o `fechar` da âncora continua reprovando.

## E-016 · F0.10: o monitor de projeção só mostra o que é verdade (2026-12-25)

**Status:** 🟢 entregue (MON-1 e MON-4).

- **“Slide preto” e “Limpar letra” saíram.** Só mudavam o desenho desta tela; o telão continuava igual. Voltam, com nomes comuns, quando a projeção receber o comando.
- **As setas** escolhem a seção que a tela mostra, e uma linha diz que elas não mudam o telão.
- **Telemetria:** o cartão dizia sempre que não havia medição. Agora só aparece quando houver linha medida.
- **Achado:** o “Retorno de palco” nunca mostrava a letra, porque o estado ocupava o lugar dela. Agora traz a letra, com o estado ao lado do nome.
- **Achado:** seção sem letra, como um solo, dizia “Sem sessão de palco”. Agora diz que não tem letra.
- **Achado:** o telão era descrito como “1080p”, medida que o app não faz. Saiu.
- **Prova:** oito dos treze testes falham na tela antiga, e um botão a mais que nada muda reprova. Em 360 px com letra a 200%, a tela antiga estourava nas três línguas.

## E-016 · F0.7: remover música tem volta (2026-12-25)

**Status:** 🟢 entregue (BIB-2).

- **O que era:** “Remover” apagava na hora a pasta da música, com cifra, histórico, anotação e o vínculo da gravação. Só perguntava quando havia anotação.
- **O que é:** a música some da lista e o aviso traz “Desfazer” por dez segundos. Com leitor de tela, ele espera o toque. A pasta fica guardada em `.removidas/`, fora do índice e do backup, e só é apagada quando o aviso fecha. Se o app fechar antes, a sobra sai na próxima abertura.
- **Quem tem anotação** continua confirmando antes ([ADR-0060](adr/0060-anotacao-pessoal-por-obra-no-estudo.md) §6), agora sem a frase “não pode ser desfeito”.
- **Música em evento** não sai, como já era. O aviso diz em qual evento ela está, em quantos mais, e abre a agenda. Antes aparecia o erro do núcleo.
- **A lista fica onde o dedo estava.** Ela voltava ao topo a cada releitura.
- **Achado:** se o app fechasse no meio da remoção, o índice citaria uma música ausente e a biblioteca inteira não abriria. Agora o índice é gravado antes de a pasta sair.
- **Achado:** o núcleo aceitava remover qualquer pasta da biblioteca, como a da agenda. Nenhuma tela pedia isso. Agora só sai o que é música.
- **Prova:** uma música com cifra, histórico, anotação e gravação volta byte a byte. Seis mutações no núcleo e seis na tela reprovam.
- **Em aberto:** música usada só em evento passado também não pode ser removida ([PENDING](PENDING.md)).

## E-016 · F0.4: a agenda abre pelo próximo evento (2026-12-25)

**Status:** 🟢 entregue (AGE-1, AGE-4 e INI-1), com um defeito achado no caminho.

- **O que era:** a lista saía na ordem do nome do arquivo. Em 24 de dezembro, o primeiro cartão era um casamento de fevereiro, e o Início mostrava ele e um culto de novembro.
- **O que é:** “Próximos”, do mais perto ao mais longe; “Ainda sem data”; e “Passados”, do mais recente ao mais antigo. O evento de agora fica em cima até terminar, pelo horário da ADR-0066. Início e Ensaio seguem a mesma regra, `AgendaEmOrdem`.
- **Repetir** pergunta qual evento e para quando. Já vem marcado o último que aconteceu, com os dois próximos dias livres no mesmo dia da semana. Nada é criado antes da resposta.
- **No núcleo,** `repetir_ultimo_evento` deu lugar a `repetir_evento`, com origem e data obrigatórias. Data vazia ou que não existe é recusada.
- **Achado:** a cópia perdia quem canta ou toca cada música. Agora ela parte da execução inteira, e um campo novo do modelo já vem junto.
- **Prova:** a ordem é testada com as datas da foto da auditoria; a pergunta, em cinco telas, com 12 eventos e letra a 200%. A cópia de antes e mais seis mutações reprovam.
- **Custo:** os dois títulos somam 56 px à rolagem da Agenda.

## E-016 · F0.8: quem pede entrada aparece no topo da Banda (2026-12-25)

**Status:** 🟢 entregue (BAL-1).

- **O que era:** com o QR aberto, “Aprovar” ficava a 1.268 px do topo, numa tela de 851. Quem lidera precisava rolar para descobrir que alguém esperava.
- **O que é:** o pedido fica preso no alto da tela, com o nome, o número em 32 px e os dois botões. A lista rola por baixo. “Aprovar” termina a 273 px, em 393×851 e em 375×667.
- **Com vários pedidos,** os números ficam alinhados à direita, para conferir em voz alta com a banda. O topo para em 55% da tela, e o QR continua ao alcance para o próximo músico.
- **Leitor de tela:** o pedido é anunciado quando chega, com o número lido algarismo por algarismo.
- **Texto:** “O nome é livre” virou “O nome, qualquer pessoa pode digitar”, que diz por que conferir o número.
- **Tarefa medida** “aprovar um músico”: 3 toques e 1 rolagem → 3 toques e nenhuma.
- **Prova:** `pedido_no_topo_test.dart` abre com o QR aberto em quatro telas, com letra a 100% e a 200% e 1, 2 e 5 pedidos. Falha no código de antes e em três mutações.
- **Falta, e está no plano:** o aviso no menu e no Início (F3.7). Fora da tela Banda, o pedido ainda não aparece.

## E-016 · F0.3: o Palco diz o nome da música e o que está acontecendo (2026-12-25)

**Status:** 🟢 entregue (PAL-3, PAL-4, PAL-10 e PAL-12), com quatro defeitos da sessão achados no caminho.

- **Nome:** a barra de cima levava voltar, setas, contador e quatro ícones, e o nome ficava com 0 px em 360, 375 e 393 px. Agora tem 264 px ou mais e até duas linhas: um nome de 47 letras cabe inteiro, com letra de até 200%.
- **Estado, embaixo do nome:** “Só neste aparelho”, “Conduzindo, 3 músicos”, “Seguindo Ana”, “Esperando a banda”, “Sem sinal há 12 s”, “Pausado” ou “Por conta própria”. Sem rede, nenhum texto diz “Sincronizado”, nem no Monitor de projeção.
- **Ações:** no celular, Editar, Ouvir, Enviar à banda, Monitor, Projetar e o fundo ficam no menu “Mais opções”, com o nome escrito. Na tela larga continuam na barra. Nenhuma saiu.
- **Fundo preto** ao abrir por evento ou ensaio, no preto absoluto do `DESIGN.md`. Da Biblioteca, a música abre no fundo do app. O menu troca.
- **Sem rede,** Pausar e Desligar sync não aparecem: não mudavam nada.
- **Achado:** quem conduzia e tocava em Desligar sync continuava levando a banda junto, porque o aparelho publicava a música da tela dele. Agora publica a posição da banda.
- **Achado:** publicar duas vezes deixava uma publicação fantasma, que Desligar rede não encerrava. O menu deixou de oferecer o que já está ligado.
- **Achado:** a conta de quem segue zerava a cada publicação, uma vez por segundo. Agora vale quem respondeu a um dos três últimos estados.
- **Achado:** desligar a rede durante uma pausa deixava a sessão pausada. Agora ela é encerrada.
- **Medido** com `medicoes/ux`, em 393×851: a rolagem da música da foto era de 905 px na auditoria, 815 depois da F0.1 e é de 766 agora. Botão sem nome, 1 → 0.
- **Prova:** quatro mutações reprovam (nome em uma linha, estado sem olhar a rede, conta só do último estado, desligar sem soltar a sessão).

## E-016 · F0.6: o editor de evento não perde trabalho (2026-12-25)

**Status:** 🟢 entregue (EDE-1 e EDE-5), com dois defeitos achados no caminho.

- **Sair com mudança pergunta:** salvar, descartar ou continuar. Vale para a seta e para o Voltar do Android. No iPhone, o gesto de voltar não sai enquanto houver mudança. Abrir o histórico também pergunta, porque restaurar uma versão descarta a tela.
- **Salvar que não deu** leva a página até o motivo, que fica no fim dela.
- **Carregar formação** soma à lista, em vez de trocar, e oferece “Desfazer”. Quem já estava fica como foi digitado.
- **Achado:** dois eventos com o mesmo nome e a mesma data tinham o mesmo arquivo, e o culto da noite apagava o da manhã. Provado com a ponte real: 2 gravados, 1 na agenda. A hora de criação entra no id.
- **Achado:** “Enviar à banda” com mudança por salvar mandava a versão antiga. Agora grava antes de enviar.
- **Prova:** sem a pergunta, 6 testes falham; com a formação substituindo ou o envio sem gravar, falha o teste de cada um. Um deles muda 14 campos, um por vez, e cobra a pergunta em todos.
- **Não faz:** rascunho automático. Se o sistema fechar o app no meio da edição, o que não foi salvo se perde.

## E-016 · O aviso de baixo tem a letra do app, e a ação dele se lê (2026-12-25)

**Status:** 🟢 corrigido no tema, para todos os avisos.

- **O que era:** o texto saía na fonte do aparelho, e a ação (“Desfazer”, “Ver”) em verde-escuro sobre cinza-escuro: contraste de 1,1.
- **O que é:** letra do app e ação em 8,5. O mínimo do padrão de UX é 4,5.
- **Correção de registro:** a entrada da fonte, abaixo, diz que nenhuma tela pede mais a fonte do sistema. Faltava este aviso, que nenhuma das 168 cenas da auditoria mostrava.
- **Para não voltar:** `aviso_de_baixo_test.dart` reprova o tema de antes, e `medicoes/ux` agora lista o texto que sair na fonte do aparelho. Hoje, nenhum.

## E-016 · F0.5: o ensaio abre com os dados do evento (2026-12-25)

**Status:** 🟢 entregue (ENS-1).

- **O que era:** ao iniciar o ensaio por um evento, só o tom ia para o Palco. Capotraste, BPM e compasso ficavam para trás.
- **O que é:** Ensaio e Evento abrem o Palco pela mesma função, `abrirEventoNoPalco`, que leva os quatro. Tela nova que parta de um evento já nasce certa.
- **Prova:** com a ponte real, evento de capo 2 e 92 BPM chegava ao Palco com os dois vazios; agora chega com 2 e 92. O teste de tela falha no código de antes.

## E-016 · O Estudo segue a cifra salva (2026-12-25)

**Status:** 🟢 entregue. É a segunda metade da resposta 7 do dono: *"salvar uma cifra também deve-se ser a exibida no modo estudo e nos acordes que são percorridos"*.

- **O que era:** o texto era o da cifra salva, mas “Agora”, “Depois” e os diagramas vinham da análise da gravação. Com Em7 salvo, a faixa mostrava G.
- **O que é:** o nome vem da cifra, e o tempo, da análise. Trocar um acorde no editor e salvar muda texto, faixa e diagramas na hora, sem parar a música. A faixa também passou a usar a notação de Ajustes (Sol, em vez de G).
- **Onde a cifra não escreve nada:** passagem curta mantém o acorde escrito antes. Em solo ou repetição que a cifra não tem, aparece o acorde da gravação entre parênteses.
- **Achado na medição:** o casamento antigo comparava só o nome exato. Nas sete músicas com cifra e análise desta máquina, a tela sabia que acorde da cifra estava soando em 41% a 86% do tempo; agora, em 90% a 98% em seis delas. A sétima tem 11 minutos e trechos longos que a cifra não escreve: 61% → 64%.
- **Com a cifra editada de propósito,** nas mesmas músicas, o acorde aceso continua o mesmo de antes da edição em 100% do tempo com a cifra em outro tom (antes, 9,5%), em 93% com nomes completos como C7M e Am7 (antes, 9,5%) e em 69% com três em cada dez acordes trocados (antes, 60%).
- **Custo:** 15 ms no pior caso medido no computador, 500 trocas contra 500 acordes, uma vez ao abrir ou salvar.
- **Testes:** `estudo_editar_cifra_test.dart` falha no código de antes nas duas notações. A cena `ESTUDO-CIFRA` das medições passou de “sim” para “não”.
- **Limite:** com muitos acordes trocados, o app às vezes acende o vizinho. Acertar isso pede ouvir a gravação de novo com a cifra na mão, e fica fora desta correção.

## E-016 · A fonte da cifra é a do app em todas as telas (2026-12-25)

**Status:** 🟢 entregue. Parte da resposta 6 do dono (letra em IBM Plex Sans, acorde em JetBrains Mono, iguais em todo aparelho).

- **O que era:** editor, versões, partitura, dicionário, pauta do baixo, bateria, linha do baixo e importação pediam a mono pelo nome do sistema, e cada aparelho punha outra no lugar.
- **Achado no caminho:** sete textos desenhados à mão (fórmula de compasso, acordes da partitura, notas do baixo, casa do acorde, números da grade de mixagem) não diziam fonte nenhuma. O tema do app não chega a esse tipo de desenho, então quem escolhia era o aparelho.
- **Como não volta:** `test/fontes_do_app_test.dart` varre o código e reprova os dois casos. No código de antes, acusou 22 pontos em 10 arquivos; no de agora, nenhum.
- **Exceção:** a clave de fá da pauta não existe nas fontes do app e continua vindo do aparelho.

## E-016 · F0.1: o acorde não sai mais de cima da sílaba (2026-12-25)

**Status:** 🟢 entregue. Primeiro dos cinco achados críticos da auditoria (PAL-1).

- **O que era:** acordes e letra eram dois textos, e cada um quebrava no seu ponto. No celular, o acorde do fim da frase aparecia sobre a primeira palavra.
- **O que é:** a letra é um texto só, que quebra entre palavras. O acorde é posto depois, em cima da sílaba, no lugar em que ela caiu. Palco, Estudo, editor e importação usam o mesmo desenho (`linha_da_cifra.dart`). A cifra do Estudo deixou de rolar de lado.
- **Medido no que a tela desenha**, em 10 larguras (320 a 1440 px) e 6 tamanhos de letra (100% a 200%), com 43 acordes escolhidos para provocar o defeito (`test/acorde_na_silaba_test.dart`): ao lado da sílaba, **1.186 de 2.580 posições antes e 0 depois**.
- **A letra ficou maior e a música, mais curta:** no Palco foi de 16 para 18 px, na fonte que a resposta 6 do dono confirmou. Na música de teste, em 393×851, a rolagem caiu de 905 para 815 px.
- **Evitado no caminho:** com a fonte nova, tablatura e acorde digitado em cima da letra perderiam as colunas. O núcleo entrega esses trechos como letra comum; a tela os reconhece e mantém na mono.
- **Custo:** abrir uma música de 100 linhas e 500 acordes leva cerca de 12 ms a mais no computador (23 → 35 ms), uma vez só. Não foi medido em celular.
- **Falta:** conferir em aparelho, no ensaio do alpha. O tamanho da letra à escolha de quem toca é a F1.1.

## E-005/E-007/E-008/E-010 · Pico verdadeiro, link→identidade, `-tp` e smoke Windows (2026-12-25)

**Status:** 🟢 entregue e provado no que não depende de decisão do dono; nenhuma tela nova (coordenação com a sessão do E-016: `padrao-de-ux`). **Limites:** chave real do YouTube para chamada ao vivo, default de `-tp`, Authenticode/visual do Windows e W2/W3 do E-010 dependem do dono.

- **E-005 · pico verdadeiro (dBTP):** `dynamics::analyze` separa `pico_amostra_dbfs` de `pico_verdadeiro_dbfs` (sobreamostragem 4× sinc × Blackman, 33 taps/fase); stems usam `analisar_para_stem` sem o custo; `DynamicsResumo.pico_verdadeiro_dbfs: Option<f32>` (`serde(default)` para análise antiga abrir como `null`), bindings FRB 2.13.0 regenerados; `report` mostra os dois. Testes `mir_engine dynamics` **3/3** (fs/4 fase 45°: amostra −4,95 dBFS × verdadeiro −1,94 dBTP; silêncio −∞; grave); `cargo test --workspace --lib` **803 verdes (3 ignorados)**, clippy/fmt verdes; `flutter test` **1328 verdes (7 pulados)**.
- **E-007 · link→identidade (sem tela):** `identidade_do_link.dart`: parser puro YouTube e resolvedor oficial (YouTube Data API v3) com `KENTRON_YOUTUBE_API_KEY` só no ambiente, leitor HTTP/endpoint injetáveis, `followRedirects=false`, erro sanitizado sem a chave, duração ISO-8601 e versão extraída do título; falha alto para chave/link/JSON inválidos. Testes `identidade_do_link_test.dart` com servidor HTTP local real (chave fictícia). Tela de link/playlist aguarda `padrao-de-ux`/E-016; A1 já tem asset/fichas/CLI/gate. Primeira chamada ao vivo com a chave do dono fica pendente.
- **E-008 · `-tp` preparado:** `temperaturaDePrompt` opcional em `argumentosDoWhisper`/`transcreverComWhisper`/`repararJanelasDoWhisper`; `temperaturaDePromptCandidata = 0.4` documenta o candidato medido, **sem mudar o default** (sem `-tp`); valida [0,1]/NaN e normaliza `-0.0`. Testes novos em `transcricao_experimental_test.dart`. Modelo/licença/termo/gabarito seguem com o dono.
- **E-010 · smoke Windows:** novo `apps/kentron_app/windows/installer/smoke-instalador.ps1` e runbook `docs/runbooks/2026-12-25-windows-instalador-alpha2.md`; ativo `v0.1.0-alpha.2` (sha256 `a46bac81…`) rodado na VM `windows11` (via Terminal.app): instalação/desinstalação exit 0, `0.1.0-alpha.2+2`, processo vivo 8 s, `SMOKE_LEFTOVER=0`, temporários removidos. **Limites:** sem Authenticode (SignPath/P2), sem inspeção visual por SSH/RDP, sem emenda formal à ADR-0015; W2/W3 dependem de ADR-0055/ADR-0018.
- **Auditoria:** esta entrega em `docs/audit/2026-12-25-e005-e007-e008-e010.pdf` (0 achados; P3: chave real ao vivo, dBTP não certificado, Authenticode/visual e decisões W2/W3). **Coordenação:** resposta da sessão do E-016 em 2026-12-25 registrou o padrão de UX e liberou PENDING/CONCLUSION/CHANGELOG; crates/FFI seguem reservados até o fim desta sessão (F0.4/F0.7 aguardam).

## E-016 · Dez respostas do dono registradas e épico iniciado (2026-12-25)

**Status:** 🟢 respostas registradas; 🟡 épico em andamento, a começar pela Fase 0.

- **O que o dono decidiu:** a tabela do [E-016](epics/E-016-experiencia-de-uso.md) traz pergunta, resposta com as palavras dele, o que passa a valer e onde ficou registrado. Oito ADRs ganharam emenda.
- **Pergunta 6, sobre a fonte, respondida com conferência:** a IBM Plex Sans não está nas listas oficiais de Windows 10 e 11, macOS, iOS e Android. O app já a leva no pacote, a licença permite, e ela cobre os acentos dos três idiomas. Não precisa de substituta.
- **Erro corrigido:** o épico dizia que importar áudio fica “só em Ajustes”. O Início, o primeiro uso e o “Anexar áudio” da música também abrem a importação. A resposta 3 acrescenta o “+” da Biblioteca.
- **Assumido até o dono corrigir:** o menu continua sendo o padrão no celular; a resposta 6, que veio como pergunta, vale como sim; a cifra aparece na própria etapa da importação.
- **Dois defeitos novos** no [PENDING](PENDING.md): os acordes que passam no Estudo não seguem a cifra salva (provado com a ponte real), e a licença das fontes não vai dentro do app (conferido no IPA do alpha).

## E-016 · Padrão de UX vira skill do projeto (2026-12-25)

**Status:** 🟢 entregue.

- **Pedido do dono:** *"Esse novo padrão de UX deverá ter uma skill para o projeto ... Já crie e inicie este épico"*.
- **O que é:** [`padrao-de-ux`](../.agents/skills/padrao-de-ux/SKILL.md), lida antes de criar ou mexer em qualquer tela. As regras saíram dos 144 achados da [auditoria](audits/2026-12-24-auditoria-de-ux.md) e das respostas do dono, e os números são os mesmos dos aceites do [E-016](epics/E-016-experiencia-de-uso.md).
- **Como não fica só no papel:** o radar do push aponta a skill quando uma página muda, e cada entrega do épico transforma a regra que atende em teste.
- **Achado no caminho:** nove arquivos do app, e não só o Palco, pedem a fonte mono do sistema. Entra na correção de fontes da Fase 0.

## E-016 · Auditoria de UX registrada e épico aberto (2026-12-25)

**Status:** 🟢 plano registrado, execução não iniciada. Nenhum código do app mudou.

- **Pedido do dono:** *"avalie cada tela do app, cada função, posição, botão, idealização humana de funcionamento"*, com *"um plano minucioso de melhoria com mocks de cada tela"*; depois, *"Sim, registre o plano como épico E-016, sem push."*
- **Entrou no repositório:** a [auditoria](audits/2026-12-24-auditoria-de-ux.md) de 36 telas e 256 funções, com 144 achados e a página de fotos e mocks; o [E-016](epics/E-016-experiencia-de-uso.md), com 55 entregas em seis fases, aceites, riscos e dez decisões do dono.
- **Corrigido antes de registrar:** a primeira versão do plano dizia respeitar tudo o que o dono já tinha decidido, e não respeitava. Cada mock foi conferido com as ADRs, os contratos dos épicos e os pedidos do dono. O que divergia foi corrigido ou virou pergunta.
- **Medição que se repete:** `flutter test medicoes/ux`, em `apps/kentron_app`, refaz em um minuto 168 cenas, seis tarefas e cinco defeitos provados, e imprime o que mudou desde 2026-12-24. Fica fora da suíte normal. Uma das provas foi testada ao contrário: com capotraste e BPM repassados no código, passou de “sim” para “não” (mudança desfeita).
- **Defeito novo:** pessoas e formações não entram no backup. Está no [PENDING](PENDING.md).
- **Limite:** ninguém da banda foi observado, e o ganho do plano é projeção até cada fase ser medida.

## Transversal · Aprendizado: E2E em emulador/simulador é o padrão; aparelho físico só para ação humana ou compatibilidade (2026-12-24)

**Status:** 🟢 lição registrada em `AGENTS.md` e nas skills `e2e-android-fisico`/`validacao-real-sem-mock`; prova do backup **2/2 no emulador Android `kentron`** e **2/2 no simulador iOS (iPhone 18 Pro, iOS 27.2)** — `BACKUP_LOCAL_PARCIAL_OK obra=santo outra=fora`; dispositivos encerrados por `scripts/encerrar-dispositivos.sh` (`adb devices` e `simctl list devices booted` vazios). Nenhum código de produção alterado.

- **Decisão do dono:** *"Este teste de integração pode ser feito tranquilamente em emuladores, nem tudo precisa de uso de dispositivo físico o tempo todo, não é exigência do projeto... Dispositivo físico é para quando realmente exige ação humana da qual o projeto dependa ou compatibilidade. Agora uma função tratável e testável e2e não necessariamente obriga ao uso do dispositivo físico, ele não é dispositivo de desenvolvimento, é de meu uso pessoal."*
- **Regra:** emulador/simulador é o alvo padrão de E2E (app real, UI + ponte + disco). O aparelho físico é de uso pessoal do dono, não dispositivo de desenvolvimento, e só se justifica quando exige **ação humana da qual o projeto dependa** ou **compatibilidade específica de hardware/SO**. Função tratável e testável em E2E não obriga dispositivo físico.
- **Onde ficou:** `AGENTS.md` (Testes e validação, item 2, e tabela de skills); skill `e2e-android-fisico` (seção 0 "Emulador primeiro" — AVD `kentron`, simulador iOS e duplicata `generated/jniLibs`/`merged_jni_libs`); skill `validacao-real-sem-mock` (E2E em emulador/simulador é validação real + anti-padrão "falta prova física"); limites do Backup atualizados em `PENDING`, `CONCLUSION` e auditoria.
- **Provas:** `apps/kentron_app/integration_test/backup_restauracao_plataforma_test.dart` **2/2** no AVD `kentron` (API 36, arm64) e **2/2** no simulador iPhone 18 Pro (iOS 27.2), com `BACKUP_LOCAL_PARCIAL_OK obra=santo outra=fora`; o emulador Android subiu com `-no-window -no-audio -no-boot-anim -no-snapshot-save`; build Android destravado apagando `build/app/generated/jniLibs` + `build/app/intermediates/merged_jni_libs` (Gradle juntava release antigo com debug novo).

## E-005 · Backup: restaurar de arquivo local, parcial por item, caminho na lista e salvar cópia (2026-12-24)

**Status:** 🟢 entregue e provada em testes reais (Rust 307/1 ignorado, Flutter 1318/7 pulados, ponte real e integração macOS 2/2); 0 achados na auditoria. **Atualização 2026-12-24:** o teste de integração passou **2/2 no emulador Android `kentron`** e **2/2 no simulador iOS (iPhone 18 Pro, iOS 27.2)** — `BACKUP_LOCAL_PARCIAL_OK obra=santo outra=fora`; emulador/simulador é o alvo padrão do E2E (aparelho físico só para ação humana dependente ou compatibilidade; `AGENTS.md`/skills). **Limite:** o toque humano no seletor nativo/folha do sistema não é requisito de E2E automatizado; recorte por item (não arquivo interno); cópia manual fora da pasta privada.

- **Pedido do dono:** *"Onde restauramos os backups? Em ajustes, só existe opção de fazer o backup, porém não existe opção para restaurar o backup completo ou parcial de algo. Ali lista os que fizemos no aparelho, mas não temos opção de escolher de um dado local"*; depois, *"Outra opção seria o path para onde o backup foi feito ficar visível na lista de backups"*.
- **Núcleo:** `backup::conferir` expõe `itens` agrupados por obra (`obra:<id>`), evento (`agenda:<id>`, com `.revs`), stem (`stem:<hash>`) e áudio (`audio:<obra>`) com nome humano (lido do ZIP com limite de 256 KiB e fallback técnico); `backup::aplicar_selecao(base_dir, arquivo, selecionar, substituir)` valida chaves, escreve só o recorte selecionado (itens fora do recorte não são tocados nem contados; `substituir` fora do recorte é ignorado), preserva a regra de obra com histórico inteira e o relink pelo hash; `aplicar` continua equivalente a `selecionar = None`.
- **Ponte/FFI:** `ItemDaRestauracaoVisto`, `PreviaDaRestauracaoVista.itens` e `backup_aplicar(..., selecionar: Option<Vec<String>>, ...)`; bindings FRB 2.13.0 regenerados.
- **Telas:** Ajustes ganha **Restaurar backup** (`BackupPage(focarRestaurar: true)`) que abre com a seção Restaurar antes da lista de inclusão; **Escolher arquivo do aparelho** abre o seletor do sistema (`file_selector`, `.zip`); a lista de backups exibe o **caminho completo** de cada arquivo e a ação **Salvar cópia** (diálogo de salvar no desktop, folha do sistema no celular); a prévia mostra caixas de seleção por item, recalcula novos/iguais/conflitos e filtra conflitos/obras recusadas pelo recorte, desabilita Restaurar sem item ou com corrompido; novos textos em ARBs pt/en/es + override pt_PT.
- **Provas:** `cargo test -p kentron_ffi --lib` **307 verdes (1 ignorado)** (`backup` 51: prévia agrupada/rótulos, restauração parcial, item não selecionado/`mantidos`, seleção inválida sem escrita, áudio parcial texto→áudio, prévia de áudio), clippy/fmt verdes; `flutter analyze` limpo; `flutter test` **1318 verdes (7 pulados)** (`backup_page_test` 22, `backup_real_test` 3 com cdylib real, `ajustes_page_test` com o tile); `integration_test/backup_restauracao_plataforma_test.dart` no macOS **2/2** (`BACKUP_LOCAL_PARCIAL_OK obra=santo outra=fora` — tela real com FFI/disco reais); `check_arb`, `verificar_l10n --tudo`, `verificar_refs`, `verificar_adr` e `tools/auditoria_seguranca.py` verdes; auditoria `docs/audit/2026-12-24-restaurar-backup-local-e-parcial.pdf` (0 achados). Insight `docs/insights/2026-12-10-backup-e-restauracao.md` atualizado.

## E-006 · Duas bandas na LAN (host × convidado) e IPA iOS arm64 sem assinatura (2026-12-24)

**Status:** 🟢 teste de duas bandas reais na LAN (ADR-0063) validado entre dois processos macOS (host + convidado) sobre a interface LAN `192.168.6.130`; IPA arm64 sem assinatura gerado para o sideload futuro do iPhone 8. **Limite:** o convidado físico Motorola desconectou antes da rodada (o mesmo teste aceita `-d <serial>`).

- **Duas bandas (ADR-0063):** `integration_test/duas_bandas_lan_plataforma_test.dart` — host cria a **Banda B**, aprova o pedido e confirma `membros=2`; convidado cria a **Banda A** (âncora), entra em B pelo convite (membro) e alterna o grupo ativo. Rodada macOS host × macOS convidado: `DUAS_BANDAS_HOST_OK banda=589f7189 membros=2 pedido=Moto Edge` e `DUAS_BANDAS_LAN_OK bandaA=fd0c9f1c bandaB=589f7189 papeis=ancora+membro`. Com o Motorola conectado, o mesmo teste roda como convidado em `-d <serial> --dart-define=DUAS_BANDAS_PAPEL=convidado --dart-define=DUAS_BANDAS_CONVITE=<convite do host>`.
- **iPhone 8 (sideload):** `flutter build ios --release --no-codesign` OK (arm64; `Runner.app` 56 MB; `lipo` arm64 no executável e no framework). IPA arm64 sem assinatura montado em `apps/kentron_app/build/ios/ipa/Kentron-0.1.0-alpha.2-ios-arm64-unsigned.ipa` (20 MB; sha256 `b207c4fd59804a30403583852af79ffd4af46282464486079d688a1f101cc21c`), para o dono assinar com ferramenta de sideload; testes de iOS só no simulador (ADR-0070). Runbook `docs/runbooks/2026-12-24-pacotes-do-alpha-dispositivos.md` atualizado.

## E-006 · Prova física do excluir evento, votação LAN endurecida e pacotes do alpha verificados (2026-12-24)

**Status:** 🟢 Motorola reconectado; prova física do excluir evento e da votação LAN com o protocolo endurecido passaram; pacotes Android/macOS/iOS-simulador verificados; iPhone 8 fica só em sideload/simulador por decisão do dono. Nenhuma mudança de código nesta rodada (só testes/execução e documentação).

- **Motorola edge 50 neo (Android 16/API 36, USB):** `integration_test/agenda_excluir_plataforma_test.dart` **1/1** — `AGENDA_EXCLUIR_OK evento_removido=culto-teste`; build regular reinstalado, `firstInstallTime` **2026-12-22 23:23:44** preservado, `lastUpdateTime` 2026-12-24 17:51:32, `screen_off_timeout` **1800000 ms** intacto, dados do dono (`ajustes.json`, `comunidade.json`, `library.json`) preservados.
- **Votação do âncora endurecida em LAN real:** `integration_test/votacao_lan_plataforma_test.dart` no Motorola (`192.168.6.115:40488`) × macOS (2 nós em `192.168.6.130:40489/40490`), 3 chaves X25519, Noise XX, votos 2×1; os três nós apuraram `eleito=84d9d9af… votos=3 quorum=2 presentes=3 candidatos=2`. Confirma que a autenticação do `INICIO` por Noise XX, o líder presente e o reenvio/reconstrução não quebraram o caminho real.
- **Pacotes verificados:**
  - Android debug arm64 `app-debug.apk` — 205,8 MB, sha256 `50d56c1d92590b08d61adcbeaac2b3fb81f78b4026db51c635ff80a384ea001e`; instalado no Motorola.
  - Android release local **debug-signed** `app-release.apk` — 58,0 MB, sha256 `236d50eb9cf862b4df7418f533d8917d575740c91038efd2c6147d0047636d77`; `apksigner verify` v2 OK; `aapt2`: `com.kentron.kentron_app` versionCode 2 / `0.1.0-alpha.2` / target 36 / `native-code: arm64-v8a`. **Não distribuir** (debug signing; pacote oficial sai do workflow com secrets `ANDROID_*`).
  - macOS release arm64 `kentron_app.app` — 60 MB, ad-hoc (`codesign --verify` válido), `lipo` arm64 no executável e no framework, `verificar_macho_apple.py` OK; construído com `flutter config --enable-macos-arm64-only` (como o workflow) e configuração restaurada em seguida.
  - iOS Simulator iPhone 18 Pro (iOS 27.2): `sessao_plataforma_test` **2/2** e `agenda_excluir_plataforma_test` **1/1**; simulador encerrado (`xcrun simctl list devices booted` vazio). `flutter build ios --simulator --debug` genérico continua pedindo `x86_64-apple-ios` e falha no `ort-sys` — a validação é o teste de integração no simulador arm64 (limite registrado na ADR-0008).
- **Runbook:** `docs/runbooks/2026-12-24-pacotes-do-alpha-dispositivos.md` (aparelhos/pré-requisitos, pacotes/hashes, instalação Android/macOS/iPhone sideload, provas, limites). **Limitações:** iPhone 8 só sideload sem IPA gerado e testes iOS só simulador (decisão do dono); aparelhos Redmi/Blackview/Samsung/MacBooks ainda precisam de instalação/conferência em cada aparelho (Android exige `minSdk 24` e arm64); dois celulares + Wi‑Fi com isolamento e duas bandas reais na LAN seguem a agendar.

## E-006 · Protocolo do alpha endurecido: `INICIO` autenticado por Noise XX, líder presente da comunidade e descoberta resiliente (2026-12-24)

**Status:** 🟢 entregue em código e testes no app (`flutter analyze` limpo; `votacao_de_emergencia_test` 4/4; `lider_da_formacao_test` 5/5); nenhuma mudança de FFI. Primeiro item da E-006 ("Prossiga") depois das respostas da ADR-0070.

- **Anúncio `INICIO` autenticado (candidato + promoção):** `VotacaoDeEmergencia` aceita o `INICIO` apenas como candidato provisório (`vista.aberta` continua falsa). A eleição só é promovida quando um **Noise XX** com o membro **no endereço/porta de origem do `INICIO`** autentica a chave estática na credencial. Candidato não autenticado expira (`validadeDoInicio`, padrão `janelaDeColeta + 3 s`) e o soquete segue ouvindo para o próximo anúncio; repetições de `INICIO` não trocam líder/prazo aceitos; `vista.lider` só expõe o líder efetivo presente na eleição (usado no desempate).
- **Líder presente (ADR-0070, resposta 6B):** novo `lider_da_formacao.dart` (`liderPresenteDaFormacao`) cruza membros músicos não-host, vínculos de `comunidade.json` e `Pessoa.lider`/`administrador`; se houver exatamente um presente marcado, é o líder; zero ou mais de um devolve `null` (sem líder inventado). `BandaNoApp.abrirVotacaoDeEmergencia` resolve automaticamente pela comunidade local (se `diretorioDaBiblioteca`; comunidade ilegível falha alto com `ErroDePareamento`).
- **Descoberta sob perda:** o abertor reanuncia `INICIO` a cada 3 tiques de OI (~540 ms); membro que chega depois é aceito, e a eleição é **reconstruída** com presentes/candidatos atuais reaplicando voto próprio e votos recebidos, sem desfazer resultado já resolvido.
- **Provas:** `votacao_de_emergencia_test.dart` **4/4** (3 nós; sem quórum/prazo; `INICIO` forjado de soquete estranho não abre e o anúncio real de A autentica depois; C chega atrasado, os três reconstroem com 3 presentes/candidatos e B vence 2×1 com 3 votos); `lider_da_formacao_test.dart` **5/5** (único líder, administrador, dois marcados → null, host ignorado, sem vínculo/marca → null); `banda_no_app_test.dart` **36/36** (novo caso: membro com sucessão/cópia abre votação e `vista.lider` vira a própria chave depois de ligar a pessoa líder à chave na comunidade real); suíte Flutter completa **1310 verdes (7 pulados)**; `flutter analyze` limpo. Auditoria `docs/audit/2026-12-24-autenticacao-inicio-e-lider-presente.pdf` (0 achados).
- **Limites declarados:** o `INICIO` não tem assinatura própria — segue como convite, só aceito depois do Noise XX com quem o enviou (flood de anúncios forjados pode causar tentativas transitórias/DoS até expirar); não houve injeção real de perda UDP (o teste cobre chegada atrasada, não perda medida); eleição simultânea/múltipla continua a primeira autenticada; a liderança plural completa (ADR-0038) fica para E-012.

## E-006 · Complemento das decisões do alpha: iPhone 8 sideload/simulador e confirmação do ACK (2026-12-24)

**Status:** 🟢 decisões registradas na [ADR-0070](adr/0070-portao-e-escopo-do-alpha-da-banda.md) (respostas 1–3 do dono). **iPhone 8:** alvo por **sideload**, mas todo teste de iOS é **local no simulador**; o que o simulador registrar de pronto é o aceitável; **não haverá reescrita de código para compatibilidade iOS** (o passo técnico do sideload pode ficar para depois, sem bloquear o alpha). **ACK:** o dono confirmou ("Ok") o critério registrado — referência 2 ms/200 ms, tolerância prática ~270 ms e expectativa de 7–35 ms em LAN; registrar mediana/p95 no ensaio e fechar o teto com o medido. **Agenda:** o dono confirmou ("Ok") que o ensaio será em breve e que verá com familiares o segundo Android. O item de conflito iPhone 8 × iOS só simulador no `PENDING` foi fechado com essa decisão; ADR-0070, E-006 e o runbook do ensaio atualizados.

## E-006 · Decisões do dono para o alpha da banda: D2/D3/D4, Wi‑Fi/QR, líder e primeira abertura (2026-12-24)

**Status:** 🟢 **decisões registradas na [ADR-0070](adr/0070-portao-e-escopo-do-alpha-da-banda.md)**; nenhum código alterado nesta entrega. As respostas do dono (8 perguntas) destravaram o portão e o escopo do alpha:

- **D2 — aparelhos/testers:** banda com Redmi 9T, Redmi Note 10s, Redmi Note 11, **iPhone 8**, Moto Edge 50 Neo, notebook Lenovo (Ryzen 5 5500, 20 GB, Windows 11 Pro ou 10 — não do dono), MacBook Air M5 e M1 (do dono); testers com Redmi Note 14, Blackview Tab 16, Samsung M55. Pacote Android arm64 e macOS existem; o iPhone 8 ainda não tem caminho de distribuição iOS definido.
- **D4 — portão aceito:** ensaio assistido com a banda inteira em LAN real, a realizar **em breve** (sem data). Referência inicial **ACK < 2 ms** e **seguidor < 200 ms**; o dono considera 2 ms difícil na rede, aceita **até ~270 ms** para o ACK e espera média de **7–35 ms** em LAN (experiência, não medição atual). O medido no ensaio fecha o teto.
- **D3 — escopo:** **cifra + tom** são obrigatórios no alpha; **projeção Holyrics/OBS fora** (E-013 pós-V1); **Master Clock/cues (F3) e FOH (F4.4)** podem ser adiantados se possível, **mas não são obrigatórios para a V1**; seção (F5.5) e projeção seguindo o líder (F5.6) ficam para depois.
- **Pareamento:** **Wi‑Fi** no alpha; Bluetooth (F5.13/S7) fora do alpha (Android pode ter opção Bluetooth depois; iPhone 100% Wi‑Fi quando compatível). O dono **já validou a câmera lendo o QR** entre o Mac (gerando o QR) e o Moto Edge (entrando na banda).
- **Líder presente:** opção **B** — a pessoa marcada como líder/administração na formação local; detalhes da liderança plural (ADR-0038) ficam para a frente E-012, "no momento apropriado".
- **F5.10 — primeira abertura:** fechada; mínimo **Onboarding + Importar repertório/planilha + Restaurar backup**, sem outros atalhos por enquanto.
- **Prova de dois aparelhos:** o dono tem outro Android, mas não acessível no momento; vai ver com **familiares** um aparelho para o teste de dois celulares + Wi‑Fi (e isolamento de clientes).

**Pontos em aberto que a decisão deixa:** (a) **iPhone 8 × "iOS só simulador"** — a decisão de 2026-12-19 restringia iOS ao simulador; o iPhone 8 entrou na lista da banda e o dono disse que "iPhones, quando compatíveis, seguem 100% Wi‑Fi" — falta definir se o alpha cobre o iPhone 8 e por qual caminho de distribuição; (b) teto numérico final do ACK no ensaio; (c) agendar o ensaio e o segundo Android; (d) os nove pontos da ADR-0038. **Documentos atualizados:** ADR-0070, ADR-INDEX, ADR-0009/0021/0037/0038, E-006, E-012, ROADMAP, PENDING, CHANGELOG e runbook do ensaio.

## Agenda: importar para quem recebe o `.zip` e excluir evento criado (2026-12-24)

**Status:** 🟢 **entregue e provado em testes + integração macOS real**; a prova física Android ficou para quando o aparelho estiver conectado. Responde à dívida apontada pelo dono: *"Ao gerar o zip de export na agenda, onde a pessoa que recebe fará o import? Também não temos o botão pra excluir uma agenda criada."*

**Onde o destinatário importa.** O caminho já existia em `Agenda → Importar agenda` (ícone `agenda-importar` na barra, seletor de `.zip`/`.ics` → `ImportarAgendaPage`), mas era um ícone sem rótulo. Agora a agenda vazia mostra `agendaEmptyImportHint` ("Recebeu uma agenda? Importe o arquivo .zip ou .ics.") e um botão rotulado **Importar agenda** (`agenda-importar-visivel`); com eventos, o mesmo botão aparece acima da lista. O compartilhamento do `.zip` (`salvarPacotePadrao`/`ShareParams`) leva também `agendaShareImportHint` em pt/en/es com o passo a passo para quem recebe. O `.ics` continua abrindo direto pelo Android (`ACTION_VIEW`/`ACTION_SEND`).

**Excluir evento.** Ponte nova `remover_evento_agenda(base_dir, id)` em `crates/kentron_ffi/src/bridge.rs`: valida o `id` com `id_de_arquivo` e `SetlistId`, exige `base_dir` existente e `setlists/<id>.json` presente, e apaga somente esse arquivo (`remove_file`), sem tocar nas obras, `library.json` ou outros eventos. Bindings FRB 2.13.0 regenerados. `EventoDaAgendaPage` ganhou o ícone `agenda-excluir-evento` (tooltip **Excluir evento**), diálogo de confirmação (Cancelar/Excluir), estado de exclusão (evita toque duplo), SnackBar de sucesso/erro e retorno à agenda (que recarrega do núcleo). Erros do núcleo aparecem no SnackBar e a página permanece aberta. Textos novos nos ARBs pt/en/es e overrides em pt_PT.

**Provas.** Rust `removing_an_event` **2/2** (remove só o evento escolhido, mantém o outro/obras/índice, recusa `..`, `/`, `\`, `:`, `.`, vazio e pasta ausente, falha para evento já removido); Dart `agenda_page_test.dart` + `evento_da_agenda_page_test.dart` + `bridge_test.dart` **70/70** (suíte Flutter completa **1302 verdes, 7 pulados**)  (botão visível vazio/com eventos; texto de importação no compartilhamento; cancelar não chama o núcleo; confirmar chama com `baseDir`/`eventoId` e volta; erro preserva a página; cdylib real remove só o evento e recusa `../`); `flutter analyze` limpo; `check_arb`/`verificar_l10n --tudo`/`verificar_refs`/`verificar_adr` verdes; `cargo clippy`/`fmt` verdes; integração `integration_test/agenda_excluir_plataforma_test.dart` passou no macOS com UI e FFI reais (`AGENDA_EXCLUIR_OK`). **Limite:** o teste físico no Motorola não pôde rodar nesta rodada porque `adb devices` estava vazio (aparelho desconectado); o teste de integração fica no repositório para o próximo aparelho conectado. Auditoria `docs/audit/2026-12-24-importar-agenda-e-excluir-evento.pdf` (0 achados; P3: `.zip` ainda não abre direto por `ACTION_VIEW`, sem lixeira/desfazer).

## Provas automatizadas via adb no Motorola edge 50 neo: cofre de 96 membros, threads do ORT, votação Dart em LAN, digitação de horário e mesh (2026-12-24)

**Status:** 🟢 as cinco frentes rodaram no **aparelho físico** Motorola edge 50 neo (Android 16/API 36, USB, tela desbloqueada) sem alterar `screen_off_timeout` (**1800000 ms**, valor do dono preservado). Antes de instalar os builds de teste foi feito um snapshot local dos dados do app (`/private/.../device-kentron-snapshot-20261224-130542.tar`, 3,4 GB: biblioteca, stems, agenda, `ajustes.json`, `comunidade.json`).

- **ADR-0063 — cofre do sistema com estado de 96 membros.** `integration_test/cofre_96_membros_plataforma_test.dart` (Keystore real via `CofreDoSistema`, 5 rodadas, ida e volta byte a byte, chave temporária apagada): estado de 96 membros (10.428 B) gravou em mediana **4,03 ms** (máx 16,2 ms; 1ª fria 16,2 ms) e leu em mediana **4,32 ms** (máx 16,1 ms; 1ª fria 16,1 ms); credencial de 7.300 B gravou em **3,91 ms** (máx 7,2 ms) e leu em **2,90 ms** (máx 13,3 ms); controle de 64 B ~1,96–1,99 ms. **Limite:** a medição física do cofre está feita; a prova de **duas bandas reais na LAN** (o mesmo músico âncora de uma e membro de outra) continua pendente de segundo aparelho/host com o app.
- **`with_intra_threads` do ORT (2/4/6/8) no Motorola.** Exemplo `medir_threads_ort.rs` compilado para `aarch64-linux-android` e rodado com WAV sintético de 20 s estéreo a 44,1 kHz (4 chunks) e `htdemucs_6s.onnx` em duas rodadas de ordem oposta (2→4→6→8 e 8→6→4→2): soma dos chunks **2 threads 45,9/51,2 s** (load 12,5/13,3 s), **4 threads 36,5/37,5 s** (load 12,1/13,0 s), **6 threads 35,0/34,1 s** (load 13,0/13,1 s), **8 threads 37,1/36,1 s** (load 12,8/12,3 s). PSS 349–422 MB (2) × 325–468 MB (4) × 402–450 MB (6) × 442–462 MB (8); pico `VmHWM` **4,05–4,10 GB (2)** × **4,44–4,54 GB (4–8)**. O ganho de 6 sobre 2 é ~22–25% nos chunks (~19–21% com o load), mas 6–8 threads **sobem o pico de memória em ~0,4–0,5 GB** e 6 não supera 4 de forma robusta (4–8%): o critério de não piorar memória/LMK não foi atendido, então o separador **permanece com `with_intra_threads(2)`**, sem alteração de produção. O exemplo passou a reportar `pss_kb`/`hwm_kb` lidos de `/proc` (`None` fora de Linux/Android); `cargo clippy -p mir_engine --example medir_threads_ort -- -D warnings` verde.
- **Votação do âncora (ADR-0069) com o controlador Dart em LAN real.** `integration_test/votacao_lan_plataforma_test.dart` rodou no Motorola (`192.168.6.115:40488`, um votante) contra dois nós no macOS (`192.168.6.130:40489/40490`), três chaves X25519 distintas vindas do núcleo, Noise XX par a par, votos 2×1 (`1,1,2`): os **três nós** apuraram `eleito=84d9d9af… votos=3 quorum=2 presentes=3 candidatos=2` (`VOTACAO_LAN_OK`). Fecha o limite "controlador Dart/UI só provado em loopback/simulador/emulador" para o controlador no aparelho físico; a tela do cartão de votação segue coberta por teste de widget. **Limites:** os destinos da prova foram os IPs da LAN (explícitos), sem exercitar o broadcast de descoberta; a ponta macOS foi executada pelo Terminal por causa da permissão de Rede Local do macOS; as chaves/segredos de teste foram gerados na hora e passados por `--dart-define` (não ficaram no repositório).
- **Agenda — digitação de horário em aparelho físico (ADR-0066/0067).** `integration_test/agenda_editor_hora_plataforma_test.dart` abriu `AgendaEditorPage` com diretório temporário e núcleo real (`RustLib.init`): digitou `25:00` → "Horário inválido — use HH:MM." sem gravar; `21:00`/`21:00` → "O fim precisa ser depois do início." sem gravar; `19:30`/`21:00` → gravou e `listarAgenda` devolveu `Culto Hora Fisica` (`2026-12-30`, `culto`, `horaInicio=19:30`, `horaFim=21:00`) com os horários no JSON em disco (`AGENDA_HORA_FISICA_OK`, 3 arquivos JSON temporários). **Limite:** a digitação usou o `enterText` do harness de integração (não o IME/teclado físico do sistema); a persistência e a validação foram as do núcleo real no aparelho.
- **E-006 F5.7 — sessão ao vivo com o app nas duas pontas (Motorola × macOS).** `mesh_duas_pontas_test` no Motorola líder × macOS seguidor, mesma Wi-Fi `/24`, `VIA=unicast`, `JANELA=5`: próxima **34,4 ms**, pausa **116,4 ms**, retomada **107,4 ms** (p95 **116,4 ms** < 200 ms), RTT mediano 6,5 ms (p95 124,4 ms), **5/5** periódicos confirmados e 0 sem ACK; o seguidor viu **11 estados** com próxima, pausa e retomada. **Seguem abertos:** dois celulares e Wi-Fi com isolamento de clientes (e iOS físico fora por decisão do dono).

**Higiene.** Builds de integração deixaram o app regular reinstalado (`adb install -r`): versão `0.1.0-alpha.2` (versionCode 2), `firstInstallTime` **2026-12-22 23:23:44** preservado, `lastUpdateTime` 2026-12-24 13:31:29, app aberto no `MainActivity`; dados do dono conferidos (`library.json`, `ajustes.json`, `comunidade.json` intactos); `/data/local/tmp/kentron-bench` (bench + modelo + WAV) e temporários removidos; `screen_off_timeout` segue **1800000 ms**; nenhum emulador/simulador envolvido (dispositivo USB `0088871620` permanece conectado por cabo, como o dono deixou). Logs coletados no diretório temporário da sessão.

## Documentação sincronizada: Google Play / registro realizados e E-002 sem pendência de gravação (2026-12-24)

**Status:** 🟢 registros sincronizados por confirmação do dono em 2026-12-24; sem alteração de código de produção.

- **Google Play / registro:** o dono confirmou que Google Play e registro já foram realizados. `PENDING` (itens de E-014 e o registro final na verificação de desenvolvedor), E-011 (C4), E-014 (P3), ROADMAP e plano mestre refletem: **Google Play concluído** (upload/declarações/liberação) e **registro Android concluído**. Seguem abertos, no que restou do R5/E-014, o rascunho do GitHub, o SignPath/assinatura Windows, a notarização macOS (adiada pelo dono) e o IPA/TestFlight (adiado), além de C2/C3 da E-011 (revisão nativa l10n e termo de aceite).
- **E-002 — sem pendência de gravação:** a decisão do dono de 2026-12-18 declara o material existente suficiente (as 36 tomadas controladas do roteiro não serão exigidas) e a calibração aço×nylon foi encerrada em 2026-12-19; o E-002 está congelado na triagem de 2026-12-19. Os dois itens históricos do `PENDING` (gate de chegada e frente do motor MIR) ainda estavam `- [ ]`; foram marcados `[x]` com esse desfecho. E-002, E-005, `docs/epics/README.md`, ROADMAP e plano mestre foram alinhados para não mais dizer "bloqueado por material" — a validação externa/C5 e o gate C2/E2 seguem como limites declarados, sem fila de gravação.

## E-006 / ADR-0069 — Votação do âncora em LAN real: Linux × Linux × Windows 11 (2026-12-24)

**Status:** 🟢 **prova física em LAN real concluída** com três hosts distintos (`workspace` Linux `192.168.6.207`, `playwright` Linux `192.168.6.221`, `windows11` Windows 11 `192.168.6.240`), porta UDP 40777, três chaves X25519 distintas. O harness novo `crates/band_link/examples/votacao_lan.rs` usa o mesmo núcleo `band_link` (descoberta OI, Noise XX entre cada par com a chave menor iniciando, voto selado, `Eleicao` com prazo/líder).

**Cenário 1 (unanimidade).** Chaves presentes `86cf694a…` (workspace), `bf9b06b9…` (playwright), `f4d87f32…` (windows11). Todos votaram o índice 1 (ordenado); os três hosts imprimiram `eleito=bf9b06b9… votos=3 presentes=3 votantes=3` — inclusive o Windows, que recebeu e processou os votos dos dois Linux.

**Cenário 2 (2×1).** workspace vota índice 0, playwright índice 0, Windows índice 2 (líder índice 0); os três hosts imprimiram `eleito=0d988340…` (workspace) com 2 votos para o vencedor e `presentes=3 votantes=3`.

**Provas e higiene.** Os binários foram compilados do código atual em cada host (`cargo build --release -p band_link --example votacao_lan`) via `ssh`/`scp`; na VM Windows a regra de firewall **`Kentron Voto LAN`** (entrada UDP 40488,40777, todos os perfis) ficou **habilitada por decisão do dono** em 2026-12-24 e está documentada no runbook `docs/runbooks/2026-12-24-votacao-do-ancora-em-lan.md`; `~/voto-lan` e `C:\Users\Jeferson\voto-lan` foram apagados; nenhum processo remoto ficou. **Limites que permanecem:** anúncio `INICIO` sem autenticação própria, mapeamento automático do líder da formação/administração e robustez de descoberta sob perda (a prova real LAN usou o harness Rust do núcleo; o controlador Dart/UI foi provado em loopback + simulador/emulador).

## E-006 / ADR-0069 — Votação de emergência do âncora, dois substitutos e provas em simulador/emulador (2026-12-24)

**Status:** 🟢 **núcleo, FFI, transporte Noise XX, tela e cópia aos dois substitutos entregues e provados** (Rust/Flutter/loopback + iOS Simulator + Android Emulator); 🟡 limites declarados: prova em LAN real com aparelhos distintos e mapeamento automático do líder da formação.

**Núcleo e transporte (Rust).** `band_link::votacao` ganhou `prazo` na `Eleicao` (`com_prazo`, `expirada`, `votar_em`, `apurar_em`, `ResultadoDaVotacao::PrazoEsgotado`) e a `SessaoDeVoto` Noise XX (`Noise_XX_25519_ChaChaPoly_BLAKE2s`): handshake em 3 mensagens com as chaves estáticas X25519 do aparelho (a mesma `ChaveDoAparelho` da credencial), prólogo `kentron/votacao-de-emergencia/1` + banda + id da eleição, voto selado estrito (`VotoDeEmergencia`), controle cifrado curto para perfil/desempate, remetente sempre a chave autenticada. Testes negativos: outra banda/eleição, mensagem 1/2/3 adulterada ou fora de ordem, replay do voto selado, voto fora do presente/sem cópia/repetido, sem quórum, empate e prazo esgotado. `Host` aceita até **dois substitutos** (`designar_sucessores`, `sucessores`, `eh_sucessor`, `precisa_de_copia_para`, `copia_para_sucessor_para`), com revisão de cópia por substituto (estado v4, leitura v3 preservada), giro de chaves ao trocar a lista, remoção/expulsão dos dois e `assumir` por qualquer um; a cópia de um não abre no outro; cópia antiga (geração anterior à filiação) não assume; a nova âncora limpa a lista. **Provas Rust:** `cargo test -p band_link` 84 (lib) + 44 (autoridade) + 34 (pareamento); `cargo test --workspace --lib` **792 verdes (3 ignorados)**, clippy/fmt verdes.

**FFI e Dart.** Novos `EleicaoDaBanda`, `SessaoDeVoto`, `ResultadoDaVotacaoVisto`, `VotoRecebido` e `HostDaBanda.sucessores/designar_sucessores/copia_para` (FRB 2.13 regenerado). `BandaNoApp`/`BandasNoApp`/`BandaDaTela` ganharam `sucessores`, `designarSucessores` e o ciclo da votação (`votacao`, `abrirVotacaoDeEmergencia`, `votarNaVotacao`, `desempatarVotacao`, `fecharVotacao`). `VotacaoDeEmergencia` (`lib/src/stage/votacao_de_emergencia.dart`) troca anúncio (`INICIO`/`OI`), Noise XX entre cada par (o de chave menor inicia), perfil cifrado `tem_copia`, voto selado e controle de desempate via UDP/broadcast (destinos explícitos no loopback de teste); só músicos da credencial entram no perfil/presentes (host não vota). `BandaPage` mostra até dois substitutos (tag e menu) e o cartão de votação: abrir, candidatos, votos/quórum, eleito + "Assumir como âncora", prazo esgotado e empate (botões de desempate para o líder). ARBs pt/en/es ganharam `bandaVotacao*`.

**Provas.** Flutter: `flutter test` **1297 verdes (7 pulados)**, incluindo `votacao_de_emergencia_test` (FFI real + Noise XX + UDP loopback: 3 nós com 2 candidatos elegem por 2×1; 2 nós sem quórum esgotam o prazo sem troca), `banda_no_app_test` (dois substitutos guardam cópia e o segundo assume) e `banda_page_test` (abrir, votar, assumir); `flutter analyze` limpo. **iOS Simulator (iPhone 18 Pro, iOS 27.2):** `sessao_plataforma_test` 2/2; `nativo_ios_test` 1/1 (canal `kentron/nativo`: `consumirIcsRecebido` nulo + `adicionarEventoNoCalendario` EventKit grava com permissão do simulador; `integracao_do_aparelho.dart` passou a aceitar iOS, não só Android); `cofre_da_banda_plataforma_test` 1/1; `memoria_ios_test --dart-define=IOS_SIMULADOR=true` 1/1. **Android Emulator `kentron` (API 36):** `sessao_plataforma_test` 2/2 (após remover `merged_jni_libs` duplicado, como manda a skill). Auditoria `docs/audit/2026-12-24-votacao-ancora-e-provas-simulador.pdf` (0 achados; recomendações P2 de LAN real/anúncio e P3 de descoberta).

**Limites.** A votação foi provada em loopback UDP com FFI real (não em LAN real com aparelhos distintos); o anúncio `INICIO` não é assinado (os votos e a elegibilidade são autenticados pelo Noise XX; um estranho não elege nem vota, mas pode iniciar/reiniciar coleta ou causar DoS até o timeout); o líder presente não é mapeado automaticamente da formação/administração local (a UI abre com `lider` nulo → empate fica sem troca); a descoberta usa janela fixa e pode divergir sob perda. Nenhuma dessas limitações foi escondida.

## R5 / E-014 — `v0.1.0-alpha.2` para todas as plataformas e envio à Google Play (2026-12-23/24)

**Status:** 🟢 release draft `v0.1.0-alpha.2` gerado para **Android, iOS, Windows, macOS e Linux** (run `51485328983` verde) e AAB `versionCode 2` enviado/liberado na faixa **`internal`** da Google Play (run `51488610379` verde, `release_status=completed`). Release do GitHub segue em **rascunho** para o dono revisar.

**Tag e branches.** `v0.1.0-alpha.2` foi realinhada para `8b50e7fa` (o rascunho anterior apontava para `317377bb`, desktop-only e sem ADR-0066/0067/0068/0069); `main` e tag foram empurrados juntos (`main` fast-forward `d2a541cb..8b50e7fa`; a tag foi a única ref com `force`), com todos os gates do pre-push verdes (`test` 353 s, `flutter` 122 s; `flutter test` 1292 verdes/7 pulados). O rascunho antigo foi removido antes do dispatch; o novo foi criado pelo job `plan` com o commit da tag.

**Artefatos (rascunho `v0.1.0-alpha.2`, 12 assets).** Android `...-android.apk` (60.555.282 B) e `...-android.aab` (53.644.257 B) assinados com a upload key (secrets `ANDROID_*`; `apksigner`/`jarsigner` verdes no workflow), com `.sha256`; iOS `...-ios-unsigned.zip` (21.180.760 B; `--no-codesign`, sem IPA/TestFlight); macOS `...-macos-arm64.dmg` (25.847.918 B; ad-hoc, sem notarização); Windows `...-windows-x64-setup.exe` (19.897.249 B; Inno Setup, sem Authenticode — SignPath pendente); Linux `...-linux-x64.tar.gz` (28.038.399 B; requer GTK 3/libsecret). Os 6 `.sha256` foram baixados e inspecionados.

**Google Play.** `play-publish.yml` run `51488610379` (sucesso): preparou/verificou o AAB (`sha256sum -c` e `jarsigner -verify` → `jar verified`), autenticou via WIF/OIDC (sem chave JSON) e enviou à faixa `internal` com `release_status=completed` — release `versionCode 2` (`0.1.0-alpha.2`) liberada na faixa interna do pacote `com.kentron.kentron_app`. **Provas:** ambos os runs `success`; `gh release view` mostra `isDraft: true`, commit `8b50e7fa`, plataformas `android,ios,macos,windows,linux` e os 12 assets; o log do job de publicação registra `TRACK: internal` e `RELEASE_STATUS: completed`. **Limites:** rascunho do GitHub não publicado (ação do dono); iOS/macOS/Windows sem assinatura de distribuição (decisão/credenciais do dono); declarações de conteúdo/privacidade/termo e primeira liberação de produção seguem manuais no Play Console; Linux é bundle tar.gz (GTK 3/libsecret), sem pacote nativo.

## E-006/E-012 — Prova manual no Motorola edge 50 neo e correções do picker Android e do `.ics` recebido (2026-12-23)

**Status:** 🟢 prova manual Android feita no aparelho físico; **2 defeitos reais corrigidos** (seletor de contato e abertura externa de `.ics`); 1 limite declarado (picker sem `READ_CONTACTS` traz só nome + telefone escolhido). Sem push.

**Aparelho e instalação.** Motorola edge 50 neo (`0088871620`, Android 16), `adb` USB, tela desbloqueada. `adb install -r` do APK debug arm64 recompilado (`gate-apk-debug.sh`) preservou os dados (`firstInstallTime` 2026-12-20 09:03:54 / 2026-12-22 23:23:44; `lastUpdateTime` atualizado) e `screen_off_timeout` ficou **1800000 ms** (não alterado). Biblioteca com 2 obras e 3 eventos preservada; os dados de teste criados no roteiro foram removidos ao final (comunidade/formações/vínculo, eventos de teste, arquivos em `exports/` e `.ics` de teste).

**Defeitos encontrados e corrigidos:**
1. **Picker de contato Android (`MainActivity.onActivityResult`)** — a primeira versão lia o contato escolhido e depois consultava `Phone.CONTENT_URI`/`Email.CONTENT_URI` para telefones/e-mails extras; o aparelho recusou (`SecurityException: requires android.permission.READ_CONTACTS`, porque o app não declara essa permissão e o picker só concede o URI escolhido). Corrigido para consultar **somente o URI devolvido** (nome + telefone da linha escolhida; e-mails/outros telefones ficam para digitação manual). Recompilado, reinstalado e provado no aparelho: `Elisete da Silva` escolhida preencheu Nome e Telefone `+5511997599011` sem erro (e-mails vazios).
2. **Abrir `.ics` direto (`ACTION_VIEW`/`ACTION_SEND`) não importava ao abrir** — `MainActivity` capturava o `.ics` em `onCreate`/`onNewIntent`, mas só a `AgendaPage` consumia, então abrir o arquivo caía na Biblioteca e nada acontecia até tocar em Agenda; e `onNewIntent` com o app aberto não avisava o Dart. Corrigido: `main()` consome o pendente no cold start e abre `AgendaPage(icsInicial: ...)`; `MainActivity.onNewIntent` chama `icsRecebido` no canal `kentron/nativo`, e `ouvirIcsRecebidoDoAparelho` empurra uma Agenda nova que importa e mostra o resultado; `AgendaPage` ganhou `icsInicial`/`importarIcs` injetáveis e teste de widget (22 testes em `agenda_page_test.dart`). Provado no aparelho: (i) cold start com `ACTION_VIEW` em `file://...` abriu direto a Agenda com snackbar `Importado(s) 1 evento(s) e 1 contato(s).` e o evento `Culto Importado` (30/12, 10:00–12:00), cadastrando `Contato Dois`; (ii) warm `onNewIntent` mostrou `Importado(s) 1 evento(s) e 0 contato(s).` e `Ensaio Convivio` (31/12, 18:30–20:00).

**Roteiro manual executado (Motorola edge 50 neo):** comunidade local (2 pessoas com funções/administrador, formação com 2 integrantes, vínculo do aparelho `Jeferson` à pessoa — conferido em `comunidade.json`); agenda com Início 19:00/Fim 21:00, link Meet, formação carregada, âncora `Teste Um` e Substituto 1 `Teste Dois` (JSON e cartão `19:00–21:00` conferidos); exportar `.ics` sem contatos (metadados `contatos:[]`) e com opt-in (contatos `Teste Um`/`Teste Dois` com telefones/e-mails), folha de compartilhamento abrindo `agenda-2026-12-23.ics`; importar `.ics` marcado e recusar `.ics` de terceiro (`Google Calendar` → `não é uma agenda Kentron: marcador X-KENTRON-AGENDA:1 ausente`); `Adicionar ao calendário do aparelho` abriu o calendário Android com `Culto Teste`, 28/12 19:00–21:00 e descrição com link + `Kentron Music Hub` (descartado sem salvar); links de reunião exibidos no detalhe; validação de data ISO exibida conforme especificado ao digitar formato inválido.

**Provas automatizadas após a correção:** `flutter analyze` limpo; `flutter test` **1292 verdes (7 pulados)** (novo teste `icsInicial` em `agenda_page_test.dart`); `gate-apk-debug.sh` verde com o Kotlin novo; Rust inalterado nesta correção (789 verdes/3 ignorados na rodada anterior). Auditoria `docs/audit/2026-12-23-prova-manual-android-correcoes.pdf` (0 achados após a correção; o defeito pré-correção está descrito como corrigido). **Limites:** iOS segue sem build/prova no simulador/físico; votação depende da fatia E-006; o picker Android sem `READ_CONTACTS` não traz e-mails/outros telefones (edição manual).

## E-006/E-012 — Residuais das ADRs 0067/0068: Android `.ics`, iOS nativo e regra da votação (ADR-0069) (2026-12-23)

**Status:** 🟢 **entregue o que não depende de hardware/rede**: handler Android de `.ics`, canal nativo iOS (código) e motor de regras da votação + ADR-0069 aceita; 🟡 prova em aparelho/simulador e transporte da votação pendentes.

**Android `.ics`.** `AndroidManifest.xml` ganhou `intent-filter` VIEW (`content`/`file`, `text/calendar`, `text/x-vcalendar`, `application/ics`) e SEND; `MainActivity` lê o URI em `onCreate`/`onNewIntent` com limite de 8 MiB, aceita `EXTRA_TEXT` com `BEGIN:VCALENDAR`, guarda o pendente e o devolve pelo canal `kentron/nativo` (`consumirIcsRecebido`). `AgendaPage` consome na abertura (`consumirIcsRecebidoDoAparelho`), chama `agendaIcsImportar` e mostra o resultado/erro. `.ics` de terceiro continua recusado pelo marcador do núcleo.

**iOS nativo.** `AppDelegate.swift` registra `kentron/nativo` no motor implícito (`engineBridge.applicationRegistrar.messenger()`): `escolherContato` usa `CNContactPickerViewController` (só o contato escolhido; nome/telefones/e-mails) e `adicionarAoCalendario` usa EventKit (`requestFullAccessToEvents` iOS 17+/`requestAccess`), com `NSCalendarsUsageDescription`, `NSCalendarsFullAccessUsageDescription` e `NSContactsUsageDescription` no `Info.plist`. `swiftc -parse` passa; build no simulador fica pendente (macOS/iOS toolchain sem prova nesta rodada).

**Votação de emergência (ADR-0069, aceita).** Emenda à ADR-0037: só candidatos **presentes com cópia atual** do estado podem ser eleitos; votam membros presentes, um voto por chave X25519 da credencial, chegado por Noise XX (nunca remetente alegado); quórum maioria estrita dos presentes; maioria simples; empate só com líder presente registrado; sem líder/quórum/prazo não há troca; eleito assume pela geração seguinte. Motor puro `crates/band_link/src/votacao.rs` (voto estrito, elegibilidade, apuração, empate/desempate) com **5 testes**; transporte/UI/cópia aos substitutos ficam para a fatia E-006 (PENDING).

**Provas.** `cargo test --workspace --lib` **789 verdes (3 ignorados)** (`band_link` 81, `kentron_ffi` 299/1 ignorado, `mir_engine` 291/2 ignorados, `notation_bundle` 99, `stage_clock` 19); clippy `band_link`+`kentron_ffi` `-D warnings` e fmt verdes; `flutter analyze` limpo; `flutter test` **1291 verdes (7 pulados)**; `check_arb`/`verificar_l10n --tudo`, `verificar_adr`, `verificar_refs` verdes; APK debug arm64 recompilado com o Kotlin novo (`build/app/outputs/flutter-apk/app-debug.apk`). **Limites:** iOS só verificado por parse Swift; handler Android e votação precisam de prova no aparelho/rede; adb vazio impediu instalação/teste manual.

## E-012 — ADR-0067/0068: comunidade local, formações, `.ics` Kentron, contatos e calendário Android (2026-12-23)

**Status:** 🟢 **entregue a fatia local/núcleo e a integração Android; residuais declarados** (votação de emergência E-006, iOS nativo, handler Android de abrir `.ics` compartilhado). Sem push.

**Comunidade local (ADR-0067).** Novo módulo Rust `crates/kentron_ffi/src/comunidade.rs` + FFI `src/rust/comunidade.dart`: `Pessoa` (id local estável, nome, vários telefones/e-mails, funções, principal, líder, administrador), `Formacao` (banda + nome + integrantes existentes), `VinculoDispositivo` (chave pública 64 hex → uma única pessoa; N aparelhos por pessoa; revogar libera para outra pessoa) e administração que não fica zero (transferência de bastão). Arquivo `<base_dir>/comunidade.json`, escrita atômica, leitura falha alto em corrupção, 6 testes Rust negativos/positivos. Tela `ComunidadePage` em Ajustes > Acesso rápido (`ajustes-comunidade`): CRUD de pessoas/contatos/funções/principal/líder/administrador, picker nativo Android (`kentron/nativo` → `escolherContato`), CRUD de formações com integrantes, vínculo de membros da banda ativa a uma pessoa e desvínculo. No editor da agenda: carregar formação preenche os participantes; âncora e até 2 substitutos são selecionados entre os participantes; links de reunião opcionais (um por linha, http/https). Campos `links_reuniao`/`ancora`/`substitutos` aditivos em `Setlist`/`SetlistFile`/`EventoAgenda`/pacote `.zip`; `repetir_ultimo_evento` copia os links; a designação local não faz a votação de emergência (E-006).

**`.ics` Kentron e calendário (ADR-0068).** `agenda_ics` exporta `X-KENTRON-AGENDA:1` + `X-KENTRON-SCHEMA:1`, marca visível `Kentron Music Hub`, links em `URL`/`CONFERENCE;VALUE=URI;FEATURE=VIDEO`, descrição com bloco delimitado `--- KENTRON METADADOS v1 ---` contendo footprint por música (`id`, título, `sha256` da cifra em uso, `sha256` do áudio quando houver, tom) e contatos **somente opt-in** (`agenda_ics_com_opcoes`), nunca chaves/credenciais. O diálogo de exportação da Agenda pede a opção opt-in e avisa que contatos ficam visíveis. `agenda_ics_importar` lê **só** `.ics` com marcador próprio, aceita eventos com hora/dia inteiro/tipo/links/metadados, valida limite 8 MiB, parsing UTF-8 seguro, conflito de evento/obra/hash de cifra recusado sem sobrescrever e cadastra contatos novos na comunidade local sem apagar os existentes. A Agenda importa `.ics` pelo seletor de arquivos (além do `.zip`) e informa eventos/contatos; o `.ics` de terceiros é recusado com mensagem. `EventoDaAgendaPage` mostra links (abrem no app/browser via `url_launcher`), âncora/substitutos e tem a ação `Agenda > Adicionar ao calendário do aparelho` via `kentron/nativo` Android (`ACTION_INSERT` no calendário, sem OAuth; erro explícito fora do Android).

**Provas.** `cargo test --workspace --lib` **784 verdes (3 ignorados)**: `kentron_ffi` 299 (1 ignorado; 6 comunidade, 15 `agenda_ics`, includindo marcador/metadados/links/recusa), `notation_bundle` 99, `mir_engine` 291 (2 ignorados), `band_link` 76, `stage_clock` 19; `cargo clippy -p kentron_ffi --all-targets -- -D warnings` e `cargo fmt --all -- --check` verdes; `flutter analyze` limpo; `flutter test` **1291 verdes (7 pulados)** incluindo `bridge_test` real (comunidade, formação, vínculo de dispositivo, `.ics` com contatos/links e importação em biblioteca nova) e os testes atualizados de exportação/edição; `check_arb`/`verificar_l10n --tudo`, `verificar_adr`/`verificar_refs` verdes; auditoria `docs/audit/2026-12-23-comunidade-ics-calendario.pdf` (0 achados; recomendações P2/P3 de iOS/votação/visibilidade de contatos).

**Limites.** Contatos/calendário nativos são Android (iOS falha explicitamente no canal, sem fingir sucesso); a votação de emergência do âncora aguarda a autoridade/sessão cifrada da E-006 (substitutos designados localmente já existem); abrir `.ics` compartilhado por `ACTION_VIEW` direto no app não foi registrado (importação funciona pelo seletor); sem prova manual no aparelho nesta rodada. O APK debug arm64 foi recompilado (incluindo o canal Android `kentron/nativo`) e copiado para `apps/kentron_app/build/app/outputs/flutter-apk/app-debug.apk`; não foi instalado porque `adb devices` estava vazio nesta rodada.

## E-012 — ADR-0066/0067/0068 aceitas e ADR-0066 entregue: agenda com hora, duração padrão e corte automático (2026-12-23)

**Status:** 🟢 **ADR-0066 entregue e coberta por testes Rust/Flutter/Dart**; ADR-0067 e ADR-0068 **aceitas, implementação em aberto**. Nada de OAuth agora, mas as três ADRs registram a extensibilidade futura para Google/Apple/Microsoft como adaptador opcional.

**Aceite.** O dono aprovou em 2026-12-23 (chat: *"deixe isso claro nas ADRs e sigo com a aprovação"*), exigindo que ficasse explícito que a ausência de OAuth nesta fase não fecha provedores Google/Apple/Microsoft no momento certo. As três ADRs ganharam a seção "Extensibilidade futura" e passaram a **ACEITA**; índice e vínculos E-012/E-006 atualizados.

**Entrega ADR-0066.** `Setlist`/`SetlistFile` e a ponte (`EventoAgenda`, `EntradaAgenda`, `salvar_evento_agenda`, `repetir_ultimo_evento`) ganharam `hora_inicio`/`hora_fim` opcionais (`HH:MM`, hora local de parede, sem fuso), aditivos com `serde(default)` e `schema_version` 3. `Setlist::com_horario` valida formato, exige data para hora, início para fim e fim posterior ao início; a leitura do JSON reaplica a validação. Regra derivada (não persistida): `culto`/`ensaio`/tipo vazio usam fim declarado ou início + 4 h e são cortados no início do próximo evento com hora do mesmo dia (de qualquer tipo), mesmo com fim declarado maior; `evento` é livre (sem 4 h e sem corte), mas corta o culto/ensaio anterior; evento sem hora continua dia inteiro e não corta; outro dia não corta; o fim padrão pode atravessar a meia-noite. UI: editor com campos Início/Fim (seleção de horário) e validação (5 mensagens em pt/en/es); cartão da Agenda, Início, Ensaio e detalhe do evento mostram o intervalo efetivo e o motivo do corte/padrão. `.ics` emite `DATE-TIME` floating + `DTEND` efetivo (ou `VALUE=DATE` sem hora; data seguinte na virada da meia-noite); pacote `.zip` leva/confere/aplica os horários e `repetir_ultimo_evento` copia a hora quando o novo evento tem data. Bindings FRB regenerados; `importar_manifesto_com_horario_invalido_falha_sem_gravar` recusa `25:00` sem gravar.

**Provas.** `cargo test --workspace --lib` **775 verdes (3 ignorados)** (`agenda_ics` 12, `kentron_ffi` 291 com 1 ignorado, `notation_bundle` 98; novos testes de roundtrip/validação/repetição/ICS/pacote); `cargo clippy -p kentron_ffi --all-targets -- -D warnings` e `cargo fmt --all -- --check` verdes; `flutter analyze` limpo; `flutter test` **1290 verdes (7 pulados)** (`horario_da_agenda_test.dart` 7, editor 2 novos casos, cartão da agenda e `bridge_test.dart` real com ida/volta + `.ics` cortado + recusa); `check_arb`/`verificar_l10n --tudo` verdes; `verificar_adr.py`/`verificar_refs.py` verdes; auditoria `docs/audit/2026-12-23-agenda-hora-e-corte.pdf` (0 achados; P3 fuso/recorrência futuros e limite de app antigo).

**Limites.** Hora local sem fuso explícito (`TZID`) e sem recorrência (`RRULE`); app antigo que reabra e regrave o evento pode ignorar/apagar a hora (campo aditivo, sem bump de schema — declarado); a prova manual de digitação em aparelho físico não foi feita nesta entrega. ADR-0067 (pessoa × dispositivos, contatos, formações, administração/âncora) e ADR-0068 (`.ics` com marcador, footprint/contatos, calendário nativo, links de reunião) seguem em aberto para implementação.

## E-005 / ADR-0034 — Exclusão de stems guardados: Ajustes e lixeira no Backup (2026-12-23)

**Status:** 🟢 **entregue e coberto no núcleo e nas telas**; push retido pela decisão vigente.

**Entrega.** `kentron_ffi::bridge::excluir_stem(base_dir, caminho)` apaga um cache `stems/<hash>` pelo caminho relativo do catálogo, sem precisar do áudio original — inclusive para cache antigo/órfão. A validação é `backup::caminho_seguro` + exigência de exatamente `stems/<nome>` não vazio; caminhos absolutos, `..`, subpastas, outras categorias e `stems` isolado são recusados antes de qualquer remoção. Após validar, `limpar_mixdowns` apaga `mixdown/<hash>` e os `.wav`/`.wav.part` soltos do layout antigo, e `remove_dir_all` remove o diretório do stem sem seguir symlink; hash já ausente devolve `Ok(false)`. Bindings FRB 2.13.0 regenerados com `cargo fmt`.

**Telas.** Em **Ajustes > Acesso rápido**, o tile **Stems guardados** (chave `ajustes-stems`) abre `StemsPage`, que lista `backupSelecionar` filtrado por `categoria == 'stem'` com nome legível, tamanho e total (`formatarBytes`), estados de carregando/vazio/erro (com **Tentar novamente**) e lixeira por item com confirmação, `Excluindo…` + spinner e atualização local da lista (ao excluir o último, mostra o vazio). O `BackupPage` ganhou lixeira apenas nos itens de Stems (`secondary` do `CheckboxListTile`), com confirmação, remoção do item e de `_marcados`, snackbar de sucesso e preservação do item em erro; obras, agenda e áudio original não têm lixeira. Helper `excluirStemNaBiblioteca(caminho)` em `pesos_do_separador.dart`. Textos `stemsGerenciar*` em pt/en/es nos ARBs.

**Provas.** `cargo test -p kentron_ffi --lib excluir_stem` **4 verdes** (novo `excluir_stem_apaga_so_o_hash_indicado_e_limpa_mixdowns`, com vizinho `stems/h2`/`mixdown/h2` preservado e 5 caminhos inválidos recusados sem apagar nada); `cargo test --workspace --lib` **762 verdes (3 ignorados)**; `cargo fmt --check` e `cargo clippy -p kentron_ffi --all-targets -- -D warnings` verdes; `flutter analyze` limpo; `flutter test` **1279 verdes (7 pulados)** — `stems_page_test.dart` 8 verdes (lista só stems, vazio/biblioteca ausente, erro+retry, confirmação+progresso+remoção, último stem, cancelar, falha) e `backup_page_test.dart` 15 verdes (lixeira só em stems, confirmação+remoção+total, cancelar, falha), `ajustes_page_test.dart` com o tile; `check_arb.py` e `verificar_l10n.py --tudo` verdes; auditoria `docs/audit/2026-12-23-excluir-stems.pdf` (0 achados; P2/P3 informativas).

**Limites.** A validação é de núcleo + widget tests; o gesto real no aparelho fica para a prova do dono. A listagem de `StemsPage` usa o catálogo completo do Backup (que lê metadados de obras/áudio): se pesar em biblioteca grande, expor listagem só de stems (P2). O APK debug com esta entrega não foi regenerado nem instalado neste fechamento.

## E-005 / ADR-0034 — Backup: nomes legíveis de obra, áudio original e stems (2026-12-23)

**Status:** 🟢 **entregue e coberto no núcleo e na tela**; sem mudança de formato, seleção ou restauração.

**Entrega.** `crates/kentron_ffi/src/backup.rs::selecionar` passa a preencher `ItemDeBackup.nome` com título e artista: **Obras e cifras** usa o bundle (`load_bundle`, `SongBundle::title/artist`, `versao().interprete()`), com ID3/MP4 de apoio quando falta; **Áudio Original** prefere as tags do arquivo (`id3::ler_tags`/`ler_tags_mp4`), com fallback para o metadado da obra; **Stems** usa o mapa `hash_da_gravação → rótulo da obra` e, para cache órfão, o `caminho_audio` de `analises/<hash>.json` (tags do áudio se existir, ou título limpo do arquivo). A regra `rotulo_humano` não repete artista contido no título e devolve o id/hash quando não há metadado. A tela `BackupPage` já exibe `item.nome`; `caminho_relativo` (chave da seleção), `origem` e o manifesto do ZIP ficaram intactos.

**Provas.** `cargo test -p kentron_ffi --lib backup` **45 verdes**; `flutter analyze` limpo; `flutter test test/backup_page_test.dart` **12 verdes**; `backup_real_test.dart` **2 verdes**; catálogo da biblioteca real do Mac com 7 obras e 10 stems legíveis (3 órfãos via análise); auditoria `docs/audit/2026-12-23-backup-nomes-humanos.pdf` (0 achados). **Conferir:** em uso real com backup de ~1 GB o botão parecia inerte; agora tem spinner + `backupConferindo`, barra de progresso na lista, guarda contra toque duplicado e rolagem até o cartão da prévia (o cartão nascia abaixo da dobra). **Limite:** ID3 lido do arquivo inteiro (P2 se a biblioteca crescer).

## E-005 / ADR-0054 Emenda 1 — importação em etapas e Ajustes > Sobre (2026-12-23)

**Status:** 🟢 **corrigido e coberto por widget tests**; sem mudança de ponte, áudio ou cache.

**Correções.** (1) `AudioImportPage._agrupar` ganhou estado `_agrupando`, erro inline `_erroGrupos`/`stemsCincoFalhou`, guarda contra toque duplicado/resultado obsoleto e rolagem automática até o cartão `GruposDeStems`; os resets de nova análise, separação e importação de stems limpam o estado. (2) A etapa 4 passou a oferecer **Salvar cifra** antes de gerar; depois **Ver cifra com grade** abre um modal (`cifra-com-grade-dialog`) com a cifra renderizada (ou o ChordPro cru se não houver seções) e **Corrigir cifra** no rodapé, enquanto **Extrair novamente e salvar** refaz a extração/gravação; a prévia inline e o controle solto entre os botões saíram. (3) No Pronto, o rodapé virou **Finalizar**, que faz `pushAndRemoveUntil` para `HomePage` (injetável via `abrirInicio`), e a tela mostra **Parabéns! Importação concluída.** + **Resumo das etapas** com os cinco passos em Concluída/Falhou/Não realizada e motivos curtos; **Ir para o Estudo** permanece. (4) `HomePage._abrir` passou a aguardar o `push` e chamar `_carregar` ao receber o pop; voltar pelo `<` após importar atualiza biblioteca e agenda sem abrir a Biblioteca. (5) Em **Ajustes > Sobre**, `_Linha` usa `KentronType.labelMd` (14) para o valor (antes `notationMd`, 20), com `Flexible` e alinhamento à direita.

**Provas.** `flutter analyze` sem issues; `flutter test` **1262 verdes (7 pulados)** (novos casos em `audio_import_etapas_test.dart`: tela estreita/rolagem, spinner/erro do agrupamento, resumo com etapa não realizada, resumo com etapa que falhou e Finalizar→Início; em `audio_import_page_test.dart`: Salvar→Ver/Extrair novamente, modal, Corrigir cifra e falha ao salvar preservando a cifra para visualização; `home_page_test.dart`: ao voltar pelo chevron a Início relê a biblioteca e mostra a obra nova; `ajustes_page_test.dart`: valores do Sobre em `fontSize` 14); `check_arb.py` e `verificar_l10n.py --tudo` verdes. **Limite:** a validação é de widget; a prova no aparelho do gesto real fica com o dono.

## E-005 — validação A/B do resampler em áudio real e baseline de threads do ORT (2026-12-23)

**Status:** 🟢 **validação do resampler concluída em áudio real 48 kHz**; 🟡 benchmark de threads do ORT feito no host, medição no aparelho pendente.

**A/B do resampler (real 48 kHz).** Duas gravações estéreo do acervo (Um Lugar para 2, 284,88 s; Tudo é Teu, 244,68 s) foram decodificadas com o Symphonia do motor e comparadas em `examples/validar_resampler.rs` contra a fórmula antiga em `f64` (sinc janelado + Blackman por amostra de saída), por canal, em trechos de 30 s/20 s. Resultado: erro máximo absoluto ≤ **9,54e-7**, SNR ≈ **130,9 dB**, correlação **1,000000000**, diferença relativa de PSD integrada por banda ≤ **5,2e-6** (≤ 6e-8 até 15 kHz; maior valor em 20–22,05 kHz, já atenuado) — diferença de arredondamento `f32`, não de sinal. No Mac release, 30 s de um canal: novo **34–60 ms** × antigo **0,85–1,54 s**; faixa inteira: **0,42–0,54 s** por canal. A validação é numérica/espectral; não houve escuta subjetiva.

**Threads do ORT.** O separador fixa `with_intra_threads(2)`; `examples/medir_threads_ort.rs` mediu 4 chunks no Mac release (ordem 2/4/6/8/8/6/4/2): soma mediana ~**6,25 s** com 2 threads, ~6,06 s com 4, ~5,43 s com 6 e ~5,61 s com 8 (ganho ~10–15%, ruidoso; carga ~1,1–1,9 s). **Sem mudança de produção:** o resultado do host é pista, não prova para o aparelho (núcleos heterogêneos e térmica); falta medir no Motorola edge 50 neo (item aberto no PENDING), sem competir com o teste de separação do dono nem tocar em `screen_off_timeout`.

**Fila/E-004 F8.2.** As **29 chaves ARB órfãs** da Banda (`band*` fora `banda*`, `familyBandDetail`, `shortcutBandTab`) foram removidas de `app_pt.arb`, `app_en.arb` e `app_es.arb`; `check_arb.py` e `verificar_l10n.py --tudo` verdes, `flutter analyze` limpo e `flutter test` **1252 verdes (7 pulados)** (a primeira rodada teve 1 falha intermitente de soquete em `banda_no_app_test.dart`, passou isolada).

## E-005 — separação de stems: reamostragem polifásica, progresso por etapas e marcador de interrupção (2026-12-23)

**Status:** 🟢 **entregue e validado em testes e no Motorola edge 50 neo físico**; CPU EP mantido.

**Entrega.** `resample::reamostrar` pré-calcula a tabela de pesos por fase racional em `f32` (com fallback `reamostrar_direto` acima de 4096 fases) e o estéreo de `preparar_audio` reamostra os dois canais em paralelo; `EventoProgresso` (Reamostrando/CarregandoModelo/Chunk) vira `EtapaSeparacao` e `ProgressoStems.etapa` na ponte; `ProgressoDaSeparacao` mostra barra indeterminada nas etapas de preparação e porcentagem real nos chunks. A ponte grava `<base_dir>/.separacao_em_andamento` durante a separação (removido em sucesso/erro; falha de E/S vira aviso em stderr) e o app consome o marcador uma única vez ao abrir `AudioImportPage`/`StudyPage`, mostrando o diálogo i18n "A separação anterior foi interrompida"; textos novos em pt/en/es.

**Provas.** `flutter analyze` 0 issues; `flutter test` **1252 verdes (7 pulados)**; `cargo test --workspace` **1065 verdes (4 ignorados)**; `resample` **8** (inclui equivalência com referência f64, < 2e-4) e `kentron_ffi` cobre encaminhamento de `EventoProgresso`, marcador em sucesso/falha e regressão "pesos errados não criam cache"; `bridge_test.dart` com `EtapaSeparacao`; `check_arb`/`verificar_l10n --tudo` verdes; auditoria `docs/audit/2026-12-23-stems-reamostragem-etapas-e-marcador.pdf` (0 achados).

**Aparelho físico (Motorola edge 50 neo, Android 16/API 36, USB, WAV sintético de 20 s a 48 kHz/4 chunks, `htdemucs_6s.onnx` já instalado; teste temporário de integração):** CPU EP anterior **70,8 s** totais e 1º chunk em **39,3 s**; nova build **53,1 s** totais (preparação até iniciar o separador **11,6 s**; resamostragem ~**0,21 s**; carregamento do modelo ~**10,7 s**; 1º chunk em **21,7 s**; chunks ~10 s). Etapas observadas: preparando 12 ms, decodificando 731 ms, reamostrando 754 ms, carregandoModelo 962 ms, separando 11,6/21,7/32,6/42,7/52,9 s, concluída 53,0 s; o marcador existiu durante a separação e foi removido ao final. Depois do teste o APK debug regular foi reinstalado preservando `firstInstallTime` (2026-12-22 23:23:44), o WAV e o cache de teste (`b284c60d…`) foram removidos e `screen_off_timeout` foi restaurado para 30000 ms.

**Limites.** A medição física usa WAV sintético de 20 s (não uma música real longa); a qualidade do resampler em áudio real pede A/B espectral/auditivo; o maior custo restante da preparação é o carregamento/compilação do ORT (~10,7 s), próximo alvo. `REVISAO_PIPELINE` permanece 3 (a saída matemática do resampler não mudou).

## E-004 F8.2 — diagnóstico e refazer o primeiro uso nos Ajustes (2026-12-23)

`ajustes_page.dart` ganha o diagnóstico (só o que o aparelho mede; leitura que falha diz que falhou) e a entrada que reabre o `OnboardingPage` com `voltarAoConcluir`. A seção de instância saiu do mock. Testes novos em `ajustes_diagnostico_test.dart`; `glossario_page_test.dart` ganhou um redesenho antes do toque; `flutter analyze` limpo; `flutter test` 1259 verdes, 7 pulados. **Não provado** em aparelho. **Ficam no mock:** eixos 03–05, telemetria de tempo do motor e cache.

## E-006 — bloco único no topo do leitor (2026-12-23)

Cue, contagem, talkback e «Próxima: <título>» junto de tom e compasso. A agenda passa só os ids, então o leitor lê o título na cifra seguinte (uma leitura a mais por música; as duas expectativas antigas que contavam leituras foram atualizadas). Teste novo `bloco_do_palco_test.dart`; `flutter analyze` limpo; `flutter test` 1256 verdes, 7 pulados. **Não provado** em aparelho. **Fora:** a linha do músico (instrumento, timbre, pressão sonora), porque o app não tem esses dados.

## E-006 — tela dividida do maestro no leitor (2026-12-23)

`stage/painel_do_maestro.dart` e a divisão 40/60 em `song_reader_page.dart`, reaproveitando cue, ACK, talkback e condução que já existiam (F3.2–F3.4). Sem mudança de protocolo, ponte ou traduções. Teste novo `painel_do_maestro_test.dart`: 4 casos reprovaram antes da implementação, 7 passam depois; `flutter analyze` limpo; `flutter test` 1249 verdes, 7 pulados. Layout conferido por imagem gerada em teste a 1280×800. **Não provado:** uso em desktop ou tablet real, com a banda conectada.

## E-005 — spike NNAPI/GPU na separação de stems: negativo no Motorola edge 50 neo (2026-12-23)

**Status:** 🔴 **spike encerrado sem adoção**; CPU EP permanece o caminho do Android.

**Medição.** WAV de 20 s (4 chunks) no Motorola edge 50 neo (Android 16/API 36, MediaTek MT6878), `ort` 2.0.0-rc.15: CPU EP **70,8 s** (1º chunk em 39,3 s; seguintes ~10,3–10,5 s). Prebuilt `aarch64-linux-android+nnapi`: NNAPI `fp16=true`+`disable_cpu=true` falhou em 54,1 s na criação da sessão (`model_builder.cc:657 Compile ResultCode: Unknown error code: 14, on compilation finish`); NNAPI padrão fez o serviço `android.hardware.neuralnetworks-shim-service-mtk` sofrer SIGSEGV em `libneuron_adapter_mgvi.so` (`neuron::compiler::BuildProgressGraph`/`NeuronCompilation_finish`) às 10:07:19 e o app ficou pendurado até o LMK matá-lo às 10:09:58. `XNNPACK` não tem prebuilt Android no `ort-sys` (dist.tsv só lista `nnapi` para Android).

**Decisão e limpeza.** Não habilitar NNAPI/GPU no Android; reverter a dependência/feature experimental e manter CPU EP. APK debug CPU regular reinstalado preservando dados (`firstInstallTime` 2026-12-22 23:23:44), áudio/cache do spike removidos, `screen_off_timeout` restaurado para 30.000 ms. Próximos alvos reais de tempo: resampler (Rust puro 129 taps) e progresso por etapas + marcador de tentativa interrompida.

## E-004 F8.2 — Banda fora da prévia (2026-12-23)

Mock de Banda removido; a tela real é `stage/banda_page.dart`. Teste da prévia mudado primeiro (reprovou em 2 casos no código antigo) e depois verde; `flutter analyze` limpo; `flutter test` 1236 verdes, 7 pulados. A F8.2 **continua aberta** (palco, workstation, projeção & FOH, Ajustes parciais). Restam as 29 chaves órfãs nos ARBs.

## E-005 / ADR-0062 Emenda 1 — separação de stems: progresso real, confirmação, alerta de falha e memória Android (2026-12-23)

**Status:** 🟢 **entregue e validado em widget/ponte/emulador**; a prova física com o aparelho e o modelo e a decisão de otimização do working set seguem abertas.

**Entrega.** `stems_onnx::separar_para_diretorio_estereo_com_progresso` emite `(chunk, total)` a cada bloco de 7,8 s; `separar_stems_com_progresso` na ponte entrega `ProgressoStems { fracao, stems?, erro? }` por `StreamSink`, mantendo `separar_stems` e o cache. `ProgressoDaSeparacao` e os diálogos de `separacao_de_stems.dart` são usados em `AudioImportPage` e `StudyPage`: barra determinada + porcentagem real, ícone `(i)` com a explicação (blocos, ~3–4 GB, risco de RAM), confirmação "Tentar mesmo assim" quando `pode == false` e alerta "Falha na separação de stems" (inline + `AlertDialog`). No Android, `MainActivity.kt` expõe `ActivityManager.MemoryInfo` no canal `kentron/memoria`; `diagnosticoDeMemoriaDoAparelho` usa `availMem` via `avaliar_memoria` (4 GiB de política em `mir_engine::memoria`), com fallback `/proc/meminfo`.

**Provas.** `flutter analyze` sem issues; `flutter test` **1242 verdes (7 pulados)**, incluindo progresso 0→42→84→resultado, `(i)`, confirmação/cancelamento e falha por exceção e por evento `erro`; `bridge_test` com cdylib real cobre `separar_stems_com_progresso` (primeiro 0.0, erro final com pesos ausentes) e `avaliar_memoria` (limite 4 GiB); `cargo test -p kentron_ffi separar` 3 e `mir_engine stems_onnx` 7; `check_arb.py` e `verificar_l10n.py --tudo` verdes; auditoria `docs/audit/2026-12-23-separacao-stems-progresso-memoria.pdf` (0 achados).

**Emulador (Android 16 arm64, AVD `kentron`, `-memory`, 2026-12-23):**

| RAM | `ActivityManager.MemoryInfo.availMem` | `pode` | Tela |
|---|---|---|---|
| 2048 MB | 961.785.856 B (0,90 GiB) | `false` | aviso + confirmação |
| 4096 MB | 1.943.007.232 B (1,81 GiB) | `false` | aviso + confirmação (Android reserva ~2 GB) |
| 8192 MB | 6.205.534.208 B (5,78 GiB) | `true` | sem aviso, separa direto |

`integration_test/memoria_android_test.dart` passou nos três; AVD encerrado ao final (`adb devices` vazio).

**Aparelho físico (Motorola edge 50 neo, Android 16/API 36, USB, 2026-12-23):** `integration_test/memoria_android_test.dart` passou com o aparelho desbloqueado e `--no-uninstall`: `MemTotal=7.608.176 kB` (~7,26 GiB), `MemAvailable` do sistema ≈2,7 GiB, `ActivityManager.MemoryInfo.availMem=2.699.235.328 B` (**2,51 GiB**), `requisito=4 GiB`, **`pode=false`** e o motivo com os números; `MemTotal`/swap zram (5,7 GB totais, 888 MB físicos para 2,8 GB lógicos) mostram que o Android já comprime/swap e ainda assim sobram ~2,5 GiB para o processo. O `screen_off_timeout` foi restaurado para 30000 ms; o APK debug regular (`0.1.0-alpha.2`) foi reinstalado preservando `firstInstallTime` e os dados da biblioteca. A separação real com o modelo não foi rodada no aparelho (2,5 GiB < 4 GiB; risco de OOM/LMK).

**Limites.** A separação real com os 136 MB do modelo não foi rodada no aparelho físico nem no emulador nesta entrega (a medição existente de pico ~4,1 GiB continua a referência); a otimização do working set (buffers/streaming, quantização, SCNet/modo leve) e o alerta de tentativa interrompida após o Android matar o processo ficam como próximos passos.

## R5 / E-014 — versão 0.1.0-alpha.2 e rebuild desktop com ícones novos (2026-12-23)

**Status:** 🟢 **build desktop concluído no run `51235558521` (2026-12-23)**; rascunho `v0.1.0-alpha.2` com Linux, Windows e macOS + `.sha256` (ícones novos). Assinatura Windows depende da aprovação do SignPath; macOS sem notarização por decisão do dono.

**Entrega.** Versão `0.1.0-alpha.2` (`+2` no Flutter) nos três manifestos, `Cargo.lock`, dependências internas e `AGENTS.md`; tag `v0.1.0-alpha.2` no commit `317377bb` para o `release.yml` gerar Linux (`tar.gz`), Windows (instalador Inno Setup) e macOS (`dmg` arm64) com os ícones de marca atuais. Passo a passo resumido do SignPath Foundation em `docs/runbooks/2026-12-22-signpath-windows.md` (variáveis `SIGNPATH_ENABLED`, `SIGNPATH_ORGANIZATION_ID`, `SIGNPATH_PROJECT_SLUG`, `SIGNPATH_SIGNING_POLICY_SLUG` e secret `SIGNPATH_API_TOKEN`; publicação de release pública é pré-requisito do SignPath).

**Provas.** `tools/verificar_versao.py`, teste de Ajustes e `cargo metadata --locked` verdes; pre-push com todos os gates verdes após limpar `build/app/generated/jniLibs` e `build/app/intermediates/merged_jni_libs` (artefato antigo de build; sem mudança de código); run `51235558521` verde com `Kentron-v0.1.0-alpha.2-linux-x64.tar.gz` (27,7 MB), `...-windows-x64-setup.exe` (19,7 MB, sem Authenticode) e `...-macos-arm64.dmg` (25,5 MB, ad-hoc) no rascunho. **Limites:** Apple/notarização adiada pelo dono; SignPath depende de aprovação externa e de configurar secrets/variables; a Play mantém `versionCode 1`.

## Política de Privacidade v1.1 — e-mail de contato atualizado (2026-12-23)

**Status:** 🟢 **corrigido no repositório local**; link público atualiza após push da `main` (ato do dono).

**Entrega.** `docs/legal/politica-de-privacidade.md` v1.1 (vigência 2026-12-23) troca o e-mail de contato para `kentronapp@proton.me` nas seções 1 e 8; PENDING/ROADMAP atualizados para v1.1. **Limite:** o `origin/main` ainda publica a v1.0 até o push; a revisão jurídica do dono segue recomendada.

## R5 / E-014 P3 — capturas extras de telefone e de PC / telas grandes na Google Play (2026-12-22)

**Status:** 🟢 **arquivos entregues em `store/google-play/`**; envio no Play Console fica com o dono.

**Entrega.** Três capturas novas de telefone em `store/google-play/screenshots/`: `07-onboarding.png` (passo 2 — importar repertório), `08-ajustes.png` (idioma, acidentes, notação) e `09-inicio.png` (Início com biblioteca e agenda); 1080×1920, 9:16, RGB 24-bit sem alfa. Sete capturas para PC / telas grandes em `store/google-play/screenshots-pc/`: biblioteca, leitor de cifra, estudo, agenda, banda, início e ajustes; 1920×1080, 16:9, RGB 24-bit sem alfa, layout largo com barra inferior de navegação. `store/google-play/README.md` atualizado com tabela, limite de 8 capturas de telefone (há 9 arquivos; seleção sugerida no README), alt texts e orientação sobre a seção **Large screens** do Play Console (Chromebook/tablet; não há campo "PC" para apps Android comuns).

**Provas.** `flutter test test/loja_google_play_test.dart --dart-define=CAPTURAS_LOJA=true` verde (19 testes); 17 PNGs (gráfico + 9 telefone + 7 PC) convertidos para RGB 24-bit e conferidos com `file`/`sips`; `flutter analyze` limpo. **Limites:** capturas herméticas com dados e letras fictícios, não são de build release em aparelho; o envio no Play Console segue com o dono.

## R5 / E-014 P3 — Política de Privacidade publicável no repositório (2026-12-22)

**Status:** 🟢 **texto entregue no repositório local**; link público fica ativo após o push da `main` (ato do dono).

**Entrega.** `docs/legal/politica-de-privacidade.md` v1.0 (vigência 2026-12-22) cobre os fatos verificáveis do app: sem conta/servidor do desenvolvedor/telemetria; dados locais e backup; função Banda em rede local cifrada (nome da banda/aparelho, chaves públicas, sessão, cifras/eventos, com chaves privadas no cofre do sistema); downloads opcionais de modelos (huggingface.co, raw.githubusercontent.com; IP exposto ao host), links de escuta e compartilhamento por terceiros; permissões atuais; limites de segurança; direitos LGPD; retenção e alterações. Link da ficha documentado em `store/google-play/README.md`: `https://github.com/jefersonlop3s/kentron-music/blob/main/docs/legal/politica-de-privacidade.md` (raw equivalente). Termo de uso §12.1, README legal, dossiê, PENDING e ROADMAP atualizados.

**Provas.** `python3 .harness/verificar_refs.py` verde; links markdown relativos resolvidos; conferência do texto contra manifesto/manifesto de permissões, código da banda e catálogo de modelos. **Limites:** não é parecer jurídico; revisão do dono/jurídico e respostas do Data safety e classificação de conteúdo seguem manuais; o link ainda não foi verificado publicamente porque o push está retido ao dono.

## R5 / E-014 P3 — recursos gráficos da Google Play e ícones de marca (2026-12-22)

**Status:** 🟢 **entregue**; falta o dono enviar os arquivos no Play Console.

**Entrega.** `store/google-play/` com ícone 512×512 (PNG 32-bit com alfa, 2,6 KB), gráfico de recursos 1024×500 (PNG 24-bit sem alfa), 6 capturas 1080×1920 (9:16, RGB) e `store/google-play/descricao-pt-br.md` (breve 64/80 e completa 3.913/4.000); mapa de envio e alt texts em `store/google-play/README.md`. Os ícones das plataformas ainda eram o logo padrão do Flutter: substituídos por `apps/kentron_app/assets/brand/*` derivados do `KentronLogo` em Android (legado + adaptativo + monocromático), iOS, macOS, web e Windows; `android:label`, `CFBundleDisplayName` e o manifesto web passaram a usar o nome do produto. `DropdownButton` de estudo/dicionário passou a declarar `KentronType.sans`.

**Provas.** `flutter test test/loja_google_play_test.dart --dart-define=CAPTURAS_LOJA=true` verde (ícone <1 MB; gráfico e capturas conferidos com `sips`/`file`: dimensões, RGB sem alfa; ícone RGBA opaco; transparência dos cantos e do fundo adaptativo conferida por pixel); o teste fica pulado sem o define; `flutter analyze` limpo; `flutter test` **1262 verdes (7 pulados)** (1236 verdes, 7 pulados). **Limites:** capturas herméticas com dados fictícios (não são de build release em aparelho); o envio no Play Console e as declarações de conteúdo/privacidade/termo seguem com o dono; `scripts/gate-apk-debug.sh` (APK debug arm64) e `xmllint` nos XMLs verdes com o novo ícone adaptativo; APK release/AAB não refeitos.

## R5 / E-014 P3 — workflow manual de envio do AAB à Google Play via WIF (2026-12-22)

**Status:** 🟢 **implementado, testado com API falsa e executado no Play** (rascunho na faixa `internal`); revisão/liberação no Play Console e declarações de conteúdo/privacidade/termo seguem com o dono.

**Entrega.** `.github/workflows/play-publish.yml` (`workflow_dispatch`) e `scripts/release/publicar_google_play.py`, com runbook [publicar-google-play.md](runbooks/publicar-google-play.md). O job `preparar` (`contents: write`, só para baixar asset de Release em rascunho) valida tag/versão na `main`, baixa `Kentron-<tag>-android.aab` + `.sha256` do Release, confere `sha256sum -c` e `jarsigner`, e sobe artifact temporário `play-aab` (retenção 1 dia). O job `publicar` (`contents: read`, `id-token: write`) confere variáveis WIF/pacote e a proteção de produção, baixa o artifact, autentica com `google-github-actions/auth@9f7340860df7cdfaba9f643d21e26ff0024a5e77` (v3.1.0; `token_format: access_token`, escopo `androidpublisher`, `create_credentials_file: false`) e chama o script com o token apenas em `GOOGLE_PLAY_ACCESS_TOKEN`.

**Regras do envio.** Padrão `track=internal` + `release_status=draft` (rascunho para revisão no Play Console); `track=production` + `release_status=completed` exige `confirm=PUBLICAR`; `notes` padrão `Kentron Music Hub <tag>` (limite 500). O script cria edit, envia o AAB por `uploadType=media`, lê a faixa, monta releases (`draft` substitui rascunho anterior e preserva ativas; `completed` substitui ativas e preserva rascunhos), recusa `versionCode` duplicado ou regressivo, atualiza a faixa, valida e commita; em erro tenta `DELETE` do edit. Nenhuma chave JSON é criada ou usada; o token OIDC expira e não é impresso nem passa em `argv`.

**Correção encontrada na auditoria.** `jarsigner -verify` sozinho retorna 0 para JAR/AAB não assinado; `release.yml` e `play-publish.yml` passaram a exigir a linha `jar verified.` na saída (provado nos dois sentidos: AAB assinado passa, ZIP/AAB não assinado reprova).

**Provas.** `actionlint` verde em `release.yml` e `play-publish.yml`, `python3 -m py_compile scripts/release/publicar_google_play.py` e `--help` verdes; servidor HTTP falso cobriu fluxo draft em faixa vazia (AAB exato e token ausente da saída), merge draft/completed, `versionCode` duplicado com `DELETE`, HTTP 403 com `DELETE`, token ausente e notas > 500 antes de chamar a API; todos verdes. `verificar_refs.py`, `documentation.py check` e `auditoria_seguranca.py --entrega` verdes com o relatório `docs/audit/2026-12-22-publicacao-google-play.pdf` (0 achados).

**Execução real.** Os runs `51194842995` e `51195451041` falharam antes do commit porque a faixa `internal` já tinha um rascunho `versionCode 1` (o script passou a ler a faixa antes do upload e permitir que `draft` substitua rascunho de mesmo `versionCode`, preservando ativas e recusando código ativo/regressivo). O run `51196023580` ficou **verde**: WIF autenticou sem chave JSON, o AAB assinado (53 MB) foi enviado e commitado como **rascunho** (`versionCode 1`) na faixa `internal` do pacote `com.kentron.kentron_app`; o dono revisa e libera no Play Console.

**Limites.** A release está em rascunho na faixa `internal` (nada foi liberado a testadores); declarações de conteúdo/privacidade/termo, primeira liberação de produção e App Store/TestFlight/F-Droid/Flatpak seguem manuais/fora; permissões da conta de serviço ajustadas pelo dono (permissões herdadas de Política/Links diretos não bloqueiam o upload).

## R5 / E-014 — automação de configuração de release: secrets Android e WIF do Google Play (2026-12-22)

**Status:** 🟢 **script entregue e executado**; o dispatch Android `51184098776` ficou verde com APK + AAB assinados no rascunho; convite da conta de serviço no Play Console e upload manual do `.aab` (P3) seguem com o dono.

**Entrega.** `scripts/configurar-release.sh` idempotente com `android`, `google-wif`, `status` e `--dry-run`, além dos runbooks [assinar-release-android.md](runbooks/assinar-release-android.md) e [configurar-wif-google-play.md](runbooks/configurar-wif-google-play.md). Segredos nunca são impressos nem passam em `argv`: os quatro secrets Android vão por STDIN ao `gh`, o `keytool` recebe senha por `-storepass:env`/`-keypass:env`, e o WIF usa token OIDC de curta duração — sem chave JSON.

**Android.** `scripts/configurar-release.sh android` validou o keystore/alias com `keytool` e o round-trip base64, recriou `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` e `ANDROID_KEY_PASSWORD` a partir de `~/.kentron/` e corrigiu a variável `ANDROID_PACKAGE_NAME`, que estava com valor placeholder igual ao nome, para `com.kentron.kentron_app`. O dispatch `51184098776` (`platforms=android`, tag `v0.1.0-alpha.1`, run de 2026-12-22) ficou **verde**: o workflow verificou a assinatura com `apksigner verify` e `jarsigner -verify` e o rascunho recebeu `Kentron-v0.1.0-alpha.1-android.apk` (57 MB) e `Kentron-v0.1.0-alpha.1-android.aab` (51 MB), cujos `.sha256` foram baixados e conferidos com `shasum -a 256 -c`.

**Google Play / WIF.** `scripts/configurar-release.sh google-wif` ativou `iamcredentials.googleapis.com`, `sts.googleapis.com` e `androidpublisher.googleapis.com` no projeto `kentron-music` (`80278615253`), criou o pool `github-actions` e o provider OIDC `github` com issuer do GitHub e condição `assertion.repository == 'jefersonlop3s/kentron-music' && assertion.ref == 'refs/heads/main'`, concedeu `roles/iam.workloadIdentityUser` à conta de serviço `kentron-play-publisher@kentron-music.iam.gserviceaccount.com` para o `principalSet` do repositório, gravou as variáveis `GOOGLE_PLAY_WORKLOAD_IDENTITY_PROVIDER` e `GOOGLE_PLAY_SERVICE_ACCOUNT` e confirmou a ausência do secret legado `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON`. A segunda execução atualizou provider/binding sem duplicar (idempotência). O provider está `ACTIVE`.

**Provas.** `shellcheck scripts/configurar-release.sh`, `bash -n`, `--help`, `--dry-run android` (keytool + round-trip base64 sem gravar) e `--dry-run google-wif` verdes; casos negativos (sem comando, comando inválido, keystore ausente, senha errada) reprovaram com erro explícito; teste hermético com `gh` falso confirmou por hash/tamanho os quatro valores e a variável do pacote, sem segredo na saída; execuções reais de `android` e `google-wif` concluídas e `status` confirmou os secrets/variáveis sem valores; `tools/auditoria_seguranca.py --entrega` verde com relatório `docs/audit/2026-12-22-script-configuracao-release.pdf` (0 achados); `verificar_refs.py`, `verificar_adr.py` e `verificar_versao.py` verdes.

**Limites.** O convite de `kentron-play-publisher@kentron-music.iam.gserviceaccount.com` no Play Console com permissão de release (e o vínculo de API access, se pedido) é manual, sem API, e segue com o dono; o job de upload do `.aab` à Play (P3) ainda não existe; `APPLE_APP_ID` e `WINDOWS_APP_ID` ainda têm valor placeholder e não são usados pelo workflow; o SignPath segue aguardando release pública, aplicação/aprovação do dono.

## R5 / E-014 P2 — assinatura Android por secrets e Windows pelo SignPath Foundation (2026-12-22)

**Status:** 🟡 **em andamento**; código, política e runbooks prontos; faltam os secrets Android no repositório, a aplicação/aprovação no SignPath Foundation e a publicação de uma release que cumpra a condição “Released”.

**Decisões do dono.** Apple/notarização fica adiada: não envolver a igreja/assembleia até valer a pena pagar Apple Developer Program; Mac alpha mantém releases no GitHub com bypass consciente do Gatekeeper e iOS mantém o build sem assinatura para não haver dores quando a conta Apple existir. Android terá os mesmos valores de secrets da org criados especificamente neste repositório. Windows segue pelo **SignPath Foundation** ([ADR-0065](adr/0065-assinatura-windows-via-signpath-foundation.md)).

**Android.** `build.gradle.kts` lê a assinatura de release do ambiente; parcial ou ausente falha alto (release sem as quatro variáveis), e `KENTRON_ANDROID_ALLOW_DEBUG_SIGNING=1` é só teste local explícito. O workflow mapeia `ANDROID_KEYSTORE_BASE64`/`ANDROID_KEYSTORE_PASSWORD`/`ANDROID_KEY_ALIAS`/`ANDROID_KEY_PASSWORD`, decodifica o keystore para `$RUNNER_TEMP` com `chmod 600` e `trap` de limpeza, retira os secrets do ambiente e gera **APK + AAB** assinados, verificados por `apksigner`/`jarsigner`; `scripts/build-android-appbundle.sh` novo; runbook `runbooks/assinar-release-android.md` atualizado. **Falta:** criar os quatro repo secrets; a próxima execução de `platforms=android` substitui o APK debug do rascunho por APK+AAB assinados.

**Windows — SignPath Foundation.** `docs/code-signing-policy.md` (frase obrigatória, papéis `@jefersonlop3s`, build e privacidade) + link no README; `kentron.iss` com `VersionInfoCompany/Description/ProductName/ProductVersion`; workflow com artefato temporário `windows-installer-unsigned` (1 dia), `signpath/github-action-submit-signing-request@v3` fixado por SHA, `actions: read` no job, aprovação manual (espera 3300 s), `Get-AuthenticodeSignature` `Valid` antes de publicar e `.sha256` LF. A variável `SIGNPATH_ENABLED` é obrigatória e explícita (`true`/`false`; ausente = `false`; outro valor reprova); com `true`, faltar `SIGNPATH_API_TOKEN`, `SIGNPATH_ORGANIZATION_ID`, `SIGNPATH_PROJECT_SLUG` ou `SIGNPATH_SIGNING_POLICY_SLUG` reprova o build. **Falta:** o dono publicar uma release pública (o rascunho não cumpre “Released”), aplicar em signpath.org/apply, instalar o SignPath GitHub App, configurar a artifact configuration e as vars/secrets, aprovar o primeiro pedido e atualizar o status da política.

**Provas.** `actionlint` verde; `scripts/gate-apk-debug.sh` verde (Gradle compila); release Android sem variáveis falha com a mensagem esperada; com keystore temporário local, `scripts/build-android-apk.sh` e `scripts/build-android-appbundle.sh` geraram APK de 57 MB e AAB de 51 MB assinados, conferidos por `apksigner verify` e `jarsigner -verify`; `tools/verificar_versao.py`, `auditoria_seguranca.py --entrega` e refs/ADR verdes. **Execução:** o dispatch Windows `51108067261` (tag `v0.1.0-alpha.1` → `58958195`) passou e atualizou o instalador sem assinatura (19,7 MB) no rascunho depois de `VersionInfoProductVersion/VersionInfoVersion` receberem versão numérica (`build.ps1` deriva `0.1.0.1` de `0.1.0-alpha.1`); o dispatch Android `51101928460` falhou no `ANDROID_KEYSTORE_BASE64` (valor atual não passa na validação base64/keystore; workflow agora normaliza espaços/aspas/base64url/data URI, exige `mod 4 != 1` e confere com `keytool`). **Limites:** o dono precisa recriar `ANDROID_KEYSTORE_BASE64` a partir do `.jks` original; o SignPath não foi aplicado/aprovado e o instalador Windows segue sem Authenticode até `SIGNPATH_ENABLED=true` com aprovação manual.

## R5 / E-014 P1 — pipeline de release manual no GitHub Actions (2026-12-22)

**Status:** 🟢 **P1 entregue e validado no GitHub Actions em 2026-12-22**; assinatura/notarização (P2), lojas (P3) e índice global (P4) seguem abertos.

**Decisão e referência.** ADR-0064 (aceita pelo dono em 2026-12-22; runners **GitHub-hosted**, nunca locais): o workflow foi desenhado reutilizando o que o dono já usa no CT `workspace` — `sp-ui-shell/.github/workflows/release.yml` (só `workflow_dispatch`, validação de tag ancestral de `origin/main`, matriz estrita, rascunho criado no plano, manifesto de origem) e `sp-service/.github/workflows/release.yml` (upload direto no Release da tag, sem `upload-artifact`, para não estourar o armazenamento do plano Free). O path citado pelo dono era `/srv/projects/repositories/sp-ui-shell/`; o repositório real está em `/srv/projects/sovereign-pair/sp-ui-shell/`.

**Entregue.** `.github/workflows/release.yml` (`workflow_dispatch` com `tag` e `platforms`; `plan` valida `vX.Y.Z[-pre]`, ancestralidade em `origin/main`, `tools/verificar_versao.py` e `tag == v + versão`, ou reutiliza o rascunho, e cria as notas; `build` em matriz com runners **GitHub-hosted** `ubuntu-latest`/`macos-26-intel`/`windows-latest`: Android com JDK 21 + NDK 28.2.13676358/platform 36/build-tools 36.0.0 + `scripts/build-android-apk.sh` + `.sha256`; iOS `--no-codesign` em zip; macOS com gate `tools/verificar_macho_apple.py` + `.dmg`; Windows com Inno Setup/`windows/installer/build.ps1` + `.exe`; Linux com GTK 3/libsecret + `flutter build linux --release` + `.tar.gz`; tudo enviado com `gh release upload` ao rascunho e resumo no `GITHUB_STEP_SUMMARY`). `scripts/release/matriz.py` (matriz estrita `all`/lista, reprova vazio/desconhecido/`all` misto), `scripts/release/versao.py` (leitura da versão sem `+build`), `apps/kentron_app/linux/` (scaffold `flutter create --platforms=linux .`, título `Kentron Music Hub`, `analysis_options.yaml` exclui `linux/**`) e docs (ADR-0064, E-014, ROADMAP, PENDING, CHANGELOG).

**Execução real (2026-12-22; tag `v0.1.0-alpha.1` → `ef92e70f`):** o primeiro dispatch expôs o que só aparece em runner limpo e foi corrigido no ato: `packages/core_l10n/lib/l10n/app_localizations.dart` não é versionado (o workflow passou a rodar `flutter pub get && flutter gen-l10n` antes do build — `acab1226`); o `unzip` exigido pelo shell script do `subosito/flutter-action` não existe no bash do runner Windows (instalado/exposto em `acab1226`); o `native_toolchain_rust` exige o host Linux `x86_64-unknown-linux-gnu` no pin (`ef92e70f`); o `build.ps1` do Windows muda o cwd e o passo seguinte precisava de caminho absoluto (`ef92e70f`); os jobs Apple em `macos-latest` arm64 ficaram 15 min na fila por capacidade e foram cancelados (`The job was not acquired by Runner...`), então a matriz passou a usar `macos-26-intel` com cross-compile arm64 e `flutter config --enable-macos-arm64-only` (`ef92e70f`); o `.sha256` do Windows saía com CRLF pelo `Set-Content` e passou a LF/UTF-8 sem BOM (`8fb547aa`). Os builds finais verdes: Android `51074706348`; Linux+Windows `51067581940`; iOS+macOS `51071257941`; Windows (checksum LF) `51077764089`. Os cinco artefatos e seus `.sha256` foram baixados do rascunho e conferidos com `shasum -a 256 -c` (todos OK); o Release `v0.1.0-alpha.1` está **em rascunho** (`isDraft: true`) com 10 assets e nenhuma publicação em loja.

**Provas.** `actionlint .github/workflows/release.yml` verde (shellcheck embutido); `python3 scripts/release/matriz.py all`→5 plataformas e entradas hostis (`bsd`, vazio, `all,linux`) reprovam; `scripts/release/versao.py`→`0.1.0-alpha.1`; `flutter analyze`/`flutter test` do app verdes; `tools/verificar_versao.py` verde; `auditoria_seguranca.py --entrega` verde; auditoria `docs/audit/2026-12-22-pipeline-de-release-manual.pdf` (0 achados; supply chain/permissões/tag/regex/actions por SHA). **Limites:** o `macos-26-intel` faz cross-compile arm64 (ADR-0021); o app Linux é um bundle x64 sem empacotamento `.deb`/`.rpm`/AppImage (fase posterior); assinatura/notarização não configuradas (P2/E-011); o rascunho declara APK com chave de debug, iOS/macOS sem assinatura de distribuição e Windows sem Authenticode; publicar o rascunho não é ato automático.
## Transcrição — gate vocal por trecho, janela variável e autocorreção (2026-12-22)

**Status:** 🟢 entregue no código (F5 e F6 do [GAP](gaps/2026-12-22-transcricao-inventa-creditos-e-engole-voz.md)); F5 = aviso na tela com minuto e segundo da voz sem texto. Aberto: o laço no fim de Depois da Guerra e o tempo no aparelho.

- O gate por faixa já existia; faltava **o trecho**. Agora o transcritor sabe onde há voz, refaz janelas engolidas de 6 s em diante (e buracos com voz) em escada 30→15→8 s, descarta enchimento sobre trecho sem voz e nunca refaz instrumental.
- **Evidência:** 5 faixas de estúdio no pipeline real — cobertura mix 0,899 → 0,910, stem 0,863 → 0,898, créditos 0; precisão −2 (mix) e −6 (stem) pontos, custo registrado no GAP. 33 + 6 testes e 8 mutações que reprovam.
- **Não medido:** perfil sobre o stem do MIMO; tempo extra do reparo no aparelho.

## E-006 F3.4 — talkback em texto no palco (2026-12-22)

**Status:** 🟢 **local entregue**; texto no app (sem áudio nem saída física a in-ear/FOH), prova em aparelhos pendente.

**Entregue.** Protocolo `talkback` em `sessao_mesh.dart` (`MensagemDeSessao.talkback`, `ehTalkback`, `texto`); `normalizarTalkback` aceita 1–160 caracteres sem controle e devolve `null` fora disso; `PublicadorDeSessao.enviarTalkback` recusa inválido sem enviar (`false`), usa `seq` próprio e expõe `ultimoTalkback`; `SeguidorDeSessao.ultimoTalkback` ignora o próprio aparelho, outra sessão e `seq` atrasado, e zera o talkback ao trocar de sessão. No leitor, o líder tem o botão **Talkback** (`sessao-talkback-enviar`) com diálogo (limite 160, envio desabilitado sem texto válido) e a mensagem aparece em `sessao-talkback` no líder e no seguidor. 4 chaves novas nos ARBs pt/en/es.

**Provas.** `sessao_mesh_test` (codificação/decodificação/validação e líder→seguidor), `cues_na_leitura_test` (diálogo/validação, envio e exibição no líder e no seguidor), `flutter test` 1211 verdes/6 pulados, analyze/l10n/ARB verdes.

## E-006 F3.2 — contagem regressiva do cue opcional pela banda (2026-12-22)

**Status:** 🟢 **local entregue**; prova em aparelhos e relógio sincronizado com o Master Clock (F3.1/S2) seguem pendentes.

**Entregue.** `banda_contagem_cue` no `ajustes.json` (padrão desligado), com switch em Ajustes (`ajustes-banda-contagem-cue`). Ligada, o cue leva `contagem: 4` e o leitor mostra/decrementa `Count-in N` em 1 s no líder e no seguidor; desligada, o cue vai com `contagem: null` e dispara na hora. `MensagemDeSessao.cue` valida `contagem` (1–10).

**Provas.** `sessao_mesh_test` (contagem no cue), `cues_na_leitura_test` (contagem ligada decrementa e some), `ajustes_page_test` (opção lida e preservada), `flutter test` 1207 verdes/6 pulados, analyze/l10n/ARB verdes.

## E-007 A2 — reconciliação do `Duration`/planilha (2026-12-22)

**Medido no export local:** 313 linhas; 296 com vídeo (287 URLs únicas), 300 com vídeo+áudio, 266 com tom, 198 com BPM > 0 (103 zeros); `Duration` em 135 linhas: **50 `0:00` (ignoradas/contadas) + 85 válidas** (`m:ss`/`h:mm:ss`). O importador e o lote já tratavam os dois casos; os números históricos 299/293/224 da CONCLUSÃO eram de outra contagem/arquivo e ficam corrigidos pela medição. Item 677 do PENDING fechado.

## Auditoria de segurança — entregas de palco, acervo e agenda (2026-12-22)

**Status:** 🟢 **0 achados em aberto**; N-36 (metadado novo com quebra de linha) endurecido na entrega.

**Escopo.** E-006 F1.1/F1.2/F3.2/F3.3/F4.1/F4.4, E-007 A2, E-012 B1 e S2/F3.1 — mudanças na ponte FFI (`definir_campos_da_obra`, `DadosDaObra`, `language`), projeção/palco e persistência de metadados.

**Resultado.** Relatório `docs/audit/2026-12-22-entregas-palco-acervo.pdf` (3 páginas): nenhum achado crítico/alto/médio/baixo/informativo em aberto. O id é contido por `id_de_arquivo`/slug único; cue é enum fechado com tipos checados; FOH é modelo local com abstenção; nenhum segredo/publicação novo. O endurecimento N-36 aplica linha única aos metadados novos no Rust e no Dart.

**Provas.** `tools/auditoria_seguranca.py --entrega` verde; `cargo test --workspace` verde (`kentron_ffi` 273 verdes/1 ignorado); `flutter test` 1196 verdes/6 pulados; `flutter analyze`/clippy/fmt/check_arb/l10n/refs/ADR verdes.

## E-006 F3.2/F4.4 — cues com ACK por nó e telemetria FOH com abstenção (2026-12-22)

**Status:** 🟡 **em parte**: F3.2 tem protocolo + UI + ACK por nó; F4.4 tem modelo + cartão com abstenção. Faltam contagem regressiva por tempo (Master Clock/S2), captura real de áudio no palco e prova física.

**F3.2.** `MensagemDeSessao.cue`/`ackCue` (7 cues em `cues_de_palco.dart`, `semitons`/`bpm` opcionais), `PublicadorDeSessao.enviarCue`/`emSyncCue`, `SeguidorDeSessao.ultimoCue`; o leitor mostra o diálogo **Cue** e o cue ativo com `N ACK`.

**F4.4.** `FohTelemetria`/`LinhaFoh`: `lufs == null` é abstenção explícita; mute por linha e cenas. O monitor mostra **Telemetria FOH**; sem medição diz que LUFS abstém, com linhas mostra o valor ou «abstém» por linha.

**Decisão de linguagem.** O título de “você toca” segue o tipo da agenda: culto, ensaio ou evento (`agendaYouPlayTitleCulto/Ensaio/Evento`), nos três idiomas.

**Provas.** `sessao_mesh_test`, `cues_na_leitura_test`, `monitor_de_projecao_page_test`, `evento_da_agenda_page_test`; `flutter analyze` limpo; ARBs/l10n/refs/ADR verdes.

## E-006 F1.1 — leitor consome capo, BPM e compasso do evento (2026-12-22)

**Status:** 🟢 **consumo no leitor entregue**; o relógio de palco/partitura com esses campos segue com F3/F5.5.

**Entregue.** `SongReaderPage` recebe `caposDoEvento`/`bpmsDoEvento`/`compassosDoEvento` e mostra os valores declarados pelo evento no cabeçalho (compasso do evento vence o da cifra; ausente = não mostra). `AbrirSetlist` ganhou os campos opcionais; `abrirSetlistNoPalco` repassa `caposDasExecucoes`/`bpmsDasExecucoes`/`compassosDasExecucoes`, e a tabela do evento os envia.

**Provas.** Novo `leitura_do_evento_test.dart` (2 testes), `evento_da_agenda_page_test` atualizado para os três repasses, `flutter analyze` limpo.

**Linguagem inclusiva.** A visão da E-012 B1 passou de "neste culto" para **"neste culto/ensaio/evento você toca… (conforme o tipo da agenda)"** nos três ARBs e na documentação — o app atende bandas em geral, não só igreja.

## E-012 B1 (parte) — visão "neste culto/ensaio/evento você toca… (conforme o tipo da agenda)" e filtro das músicas da pessoa (2026-12-22)

**Status:** 🟢 **parte local entregue**; `Membro` global (`principal`/`usuario`) e liderança (B0/B3) seguem abertos na ADR-0038.

**Entregue.** Em `EventoDaAgendaPage`, o músico escolhe o próprio nome entre os participantes do evento e vê, música a música, os papéis que exerce — usando a escala própria da execução quando existe, senão a escala do evento — e pode filtrar a tabela com **Só as músicas em que eu toco**. A regra é local (`papeisDaPessoaNoEvento` em `escala_da_agenda.dart`), sem perfil global nem liderança.

**Provas.** `evento_da_agenda_page_test` 7 verdes (papéis por música, "não escalado" e filtro), `flutter test` 1189 verdes/6 pulados, `flutter analyze` limpo, 4 chaves l10n nos três ARBs.

**Gates dos outros épicos nesta rodada:** E-008 F0 depende de decisão de modelo/licença e gabarito anotado; E-010 W1–W3 dependem de emenda/decisões do dono e da VM; E-011 C2–C4 dependem de revisor nativo, termo e conta Android.

## E-007 A2 (parte) / E-006 F4.2 — obra derivada e idioma oficial; decisão de não traduzir (2026-12-22)

**Decisão do dono (F4.2):** *"Cada música entra com sua letra oficial, sua linguagem oficial .. se não temos no nosso repertório, não vamos traduzir. Se existir versão de canções em outra linguagem, isso é nova obra conforme já notamos no início do projeto."* Registrada na E-006 F4.2 e coerente com ADR-0012/ADR-0025.

**Entregue (E-007 A2, parte local).** `SongSummary`/`SongDetail` expõem `language` (lê `{language:}` e `{lang:}`); `DadosDaObra` expõe `idioma`, `adaptador` e `obra_original`; `definir_campos_da_obra` grava/limpa esses metadados sem virar revisão da cifra. A Biblioteca ganhou **Nova versão (outra língua)**: pede título, idioma oficial e adaptador, copia o ChordPro da obra existente, grava os metadados de derivação, gera id único e abre o editor; a obra original não é tocada. O diálogo de dados da obra edita os três campos.

**Provas.** Rust `kentron_ffi` 273 verdes (1 ignorado), incluindo `campos_da_versao_guardam_idioma_adaptador_e_obra_original`; Dart `library_page_test` 11 verdes (validação de idioma, texto copiado, metadados, id novo); `flutter analyze` limpo; 9 chaves l10n nos três ARBs.

**Falta.** O restante da E-007 A1/A2/B1. **Decisão posterior (2026-12-22):** a projeção bilíngue (F4.2) fica em insights e **não entra agora na E-006**; foi migrada para a [E-013](epics/E-013-openlyrics-holyrics-openlp-e-obs-pos-v1.md) (pós-V1, possivelmente junto de Holyrics/OBS), sem tradução.

## S2/F3.1 — portão de deriva testado nos CSVs reais (2026-12-22)

**Status:** 🟡 **hipótese parcialmente refutada; S2 segue esperando as redes do ensaio.** Nenhum default mudou.

**Entregue.** `Estimador::com_limiar_de_deriva(limiar)` em `crates/stage_clock` (só adota a inclinação quando `|deriva| >= limiar × erro padrão`; `erro_padrao_deriva_ppm` e `deriva_descartada` em `Estimativa`), `analise::prever_o_silencio_com_limiar` e o terceiro argumento de `sonda_s2 analisar`. A referência independente continua sem portão.

**Medido.** No CSV Mac × workspace Linux (deriva ~0): 150 s sem portão 16 457 µs → limiar 3× **2 110 µs**; 300 s 2 386 → **2 073 µs** (limiar ≥2×). Mas em 600 s o portão não segura (−2,31 ppm, erro padrão 0,27 ppm, máx 5 663 µs) nem em 900 s (−1,65 ppm, 0,10 ppm, máx 4 254 µs): a inclinação vence o erro padrão e continua errada — o ruído de rede tem estrutura que a reta confunde com deriva. No Mac × VM Windows (~89 ppm reais) o portão não muda nada (2 061/790/760/2 202 µs). Meta de 0,5 ms **não atendida**; o teto de assimetria ±2,1–2,4 ms já é 4× a meta.

**F1.4 (E-006) fechada no mesmo passo:** "Repetir último evento" já existia e foi verificado (ponte, atalho na Agenda, preserva versão/tipo/escala e capo/BPM/compasso/medley/nota; testes Rust/Dart).

**Provas.** `stage_clock` 19 unitários + 5 do binário (inclui teste com o CSV real do Linux), `cargo test --workspace` verde, clippy/fmt limpos.

## E-006 F1.2 — círculo de quintas na transposição coletiva (2026-12-22)

**Status:** 🟢 **entregue localmente** (F1.2 fecha com F1.1: reordenação por arraste, transposição coletiva ±1 st preservando capo e campos, validação pelo círculo de quintas).

**Entregue.** `circulo_de_quintas.dart`: `circuloDeQuintas` (os 12 tons, grafia de `key_choices`), `tomNoCirculo` e `transporTomNoCirculo`. Tom fora do círculo ou resultado que não cabe nos tons aceitos pela tela não é transposto; a enarmonia é resolvida pela classe de altura entre os tons aceitos (`C#`/`Db`). A transposição coletiva do editor usa a regra; execução sem tom continua sem tom.

**Provas.** 3 testes em `circulo_de_quintas_test.dart` (os 12 tons, volta completa ±1 st, enarmonia e recusa de conjunto restrito/inválido), `agenda_editor_page_test` 18, `flutter analyze` limpo.

**Limite.** O consumo de capo/BPM/compasso no leitor/palco segue com F3/F5.5.

## E-006 F1.1 — setlist operacional persistido (capo, BPM, compasso, medley e nota de transição) (2026-12-22)

**Status:** 🟢 **entregue localmente**; o consumo no leitor/palco fica com F3/F5.5.

**Entregue.** `Execucao` (`notation_bundle::bundle`) ganhou `capo` (0–12), `bpm` (20–400), `compasso` (`N/D` validado), `medley` e `nota_transicao`, persistidos em `setlists/<id>.json` com `serde(default)` — arquivo antigo lê como não declarado. A ponte (`ExecucaoAgenda`/`EntradaAgenda`), o texto canônico (`eventoParaTexto`/`EventoRecebido`, condicional para manter o texto antigo canônico), o editor da agenda (campos com validação), o `repetir_ultimo_evento` e o pacote `.zip` (E-012 B2) carregam os campos; bindings FRB 2.13.0 regenerados. A transposição coletiva da F1.2 preserva capo e demais campos (teste).

**Provas.** `cargo test --workspace` verde (`kentron_ffi` 269 verdes/1 ignorado; `notation_bundle` 97): round-trip no disco, repetir último, pacote `.zip` ida e volta, recusa de capo 13, BPM 10 e compasso `4/5`. Flutter `1184` verdes/6 pulados (`agenda_editor_page_test` 18, `evento_da_agenda_test` 4), `flutter analyze` limpo, `check_arb` ok, `verificar_l10n` sem string hardcoded (7 chaves novas nos três ARBs).

**Falta.** A validação do círculo de quintas no seletor (F1.2); o leitor/palco ainda não consome capo/BPM/compasso (F3/F5.5).

## E-006 F1.2 (parte) — reordenação por arraste e transposição coletiva no evento (2026-12-21)

**Status:** 🟡 **em parte**; falta "preservar capo" (depende de `capo` no evento, F1.1) e a validação do círculo de quintas no seletor.

**Entregue.** O editor do evento reordena as músicas por arraste (`ReorderableListView` com alça `agenda-lista-execucoes`) e ganhou transposição coletiva ±1 semitom (`agenda-transpor-menos`/`agenda-transpor-mais`) com a grafia do círculo da tela (`Db`/`Eb`/`Ab`/`Bb`), sem inventar tom para execução sem tom e sem alterar nome fora do formato de tom simples.

**Provas.** 2 testes novos em `agenda_editor_page_test.dart` (D/E → E/Gb → Eb/F gravado no núcleo; arraste real da alça reordena as duas músicas), `flutter test` 1178 verdes/6 pulados, `flutter analyze` limpo, `check_arb` ok, `verificar_l10n` sem string hardcoded (4 chaves novas nos três ARBs).

## E-006 F3.3 — regência e failover refletidos na leitura (2026-12-21)

**Status:** 🟢 **entregue localmente** (F3.3); a prova com dois aparelhos e o tempo de failover ficam com S2/F3.1.

**Entregue.** O leitor mostra **quem conduz** — «Você conduz» quando este aparelho publica, «Condução: <nome>» quando outro membro conduz (ou a âncora, sem condutor designado) — e a contagem de **failover** (`BandaDaTela.failovers` ← `TransporteDoLider.failovers`, exposto também por `BandasNoApp`). A linha acompanha ao vivo a transferência/devolução de condução e o failover automático via `BandaScope.maybeOf`; sem banda, não inventa condutor. A tela Banda já tinha as ações de tornar/devolver condutor e a tag de condutor/sucessor.

**Provas.** 2 testes de tela (`conducao_na_leitura_test.dart`: conduz → transferida para Bia → devolvida → failover 1x; sem banda não inventa condutor), `flutter analyze` limpo, `check_arb` ok, `verificar_l10n` sem string hardcoded (3 chaves novas nos três ARBs).

**Limite.** A prova com dois aparelhos e o tempo de failover dependem de S2/F3.1 e da rede física. Próximo na fila da E-006: F3.2 (protocolo de cues) e F4.2 (bilíngue com janela do operador); F4.4 depende de áudio real.

## E-006 F4.1 — monitor de projeção local (2026-12-21)

**Status:** 🟢 **entregue localmente** (F4.1); F4.2/F4.4 e F3 seguem abertos.

**Entregue.** `MonitorDeProjecaoPage`, aberto pelo leitor pelo ícone de monitor (`leitura-monitor-projecao`), mostra as três saídas do palco — **telão principal**, **lower-third** e **stage return** — lendo as seções da cifra (navegação anterior/próxima), o estado da `SessaoDePalco` (sincronizado/livre/pausado e contagem regressiva) e os estados explícitos de **blackout** e **clear**. Seção sem texto fica vazia; sem sessão, o monitor diz que não há palco em vez de inventar estado. A projeção por URL (ADR-0015) segue intacta.

**Provas.** 4 testes de tela (`monitor_de_projecao_page_test.dart`: as três saídas, troca de seção, blackout/clear; pausa e contagem; sem sessão; abertura pelo leitor), `flutter analyze` limpo, `check_arb` ok, `verificar_l10n` sem string hardcoded (5 chaves novas nos três ARBs).

**Limite.** A seção é controlada no monitor — o protocolo da sessão ainda não leva `secao` (F5.5); a prova visual com o operador fica para o ensaio. Próximo na fila da E-006: F4.2 (bilíngue com janela do operador), F3.2/F3.3 (cues/regência na UI) e F4.4 (telemetria FOH, depende de áudio real).

## E-009 H2/H1 (parte local): `Am` × A pela melodia, inversão na cifra e medição da abstenção do baixo (2026-12-21)

**Status:** 🟡 **entregue em parte; H1 e o restante de H2 seguem abertos.** Pedido do dono: *"Prossiga com E-009 H2/H1 agora e após com E-006"*.

**Entregue.** (1) **`Am` × A maior:** `chords::com_a_melodia` agora desempata o **modo** já decidido pelo croma quando a melodia canta a terça oposta com a fração mínima `FRACAO_DA_TERCA` (20% dos quadros com F0): `Maior ↔ Menor`, `Sete ↔ MenorSete`, `Nona ↔ MenorNona`; `OrigemDaTerca::Melodia`; sem terça na melodia, o modo do croma fica. (2) **Inversão na cifra:** `aplicar_inversoes` (`lib.rs`) aplica `com_baixo`/`com_baixo_com` a `ChordSegment::acorde`/`acorde_avancado` quando o baixo é firme (`confianca >= 0,40`), com a grafia do tom; a cifra (`sheet::montar`/`acordes_na_grade`), o `para_chordpro`, a ponte e a transposição passam a mostrar `C/E`, `D/F#`, `A/C#`. (3) **Medição da abstenção do baixo (H1):** `tools/bench/medir_abstencao_baixo.py` em 3 faixas locais (Another Bites the Dust, Agnus Dei, Ousado Amor; 535 trechos): **364 firmes (68,0%)**, **171 abstidos (32,0%)**; dos abstidos, **169 (31,6% do total) têm energia >= 0,18 e tonalidade < 0,30**, 2 têm tonalidade >= 0,30 e 0 são sem grave. No mix a tonalidade fica ~0,22–0,28 mesmo com baixo real: o corte de 0,30 não prova bumbo, e a régua de tonalidade sozinha não separa — o próximo discriminador precisa de timbre/camada (stem).

**Medição em 3 faixas:** `Agnus Dei` 205 trechos (17 com barra no acorde), `Ousado Amor` 227 (34), `Another Bites the Dust` 103 (1); nos 12 clipes de `~/Music/kentron-inversoes`, 25/48 trechos com barra no acorde.

**Provas.** `mir_engine` **290 verdes (2 ignorados)** (3 testes novos em `chords`, 1 em `lib`, 1 em `sheet`), `cargo test --workspace` verde, `clippy -D warnings`/`fmt` limpos.

**Segue aberto.** Tensão (`add`/`2`/`4`/`7M`), duração na cifra, cores (F4 parcial já existe na camada avançada), restrição por acorde dos 25,3%, cobertura do baixo no mix (H1) e H3 (gabarito/performance real). A parte local de H2/H1 fica registrada em `PENDING`/`CHANGELOG`/E-009.

## Várias bandas e corais por músico — ADR-0063 entregue (2026-12-21)

**Status:** 🟢 **entregue e provada localmente; prova em aparelho físico/segundo aparelho fica com o dono.** Decisão do dono: *"Faça o push, ADR aceita.. de prosseguimento"*.

**Entregue.** O app deixou de ser «uma banda por aparelho»: `BandasNoApp` mantém **um `BandaNoApp` por vínculo** no cofre do sistema (`kentron.banda.indice` com `banda_id` validado de 32 hex, nome, tipo banda/coral/conjunto, papel, `visto_em`, teto 32 e grupo ativo; `estado.<banda_id>` por vínculo), com **migração automática** do `estado` legado e da caixa `.banda_caixa.json` para `.bandas/<banda_id>/caixa.json`; criar/entrar acrescentam vínculo sem sair dos outros, vínculo repetido é recusado sem sobrescrever, índice ilegível não é sobrescrito, falha de um vínculo não derruba os outros; sair/remover/encerrar/ser superado/assumir agem só no vínculo (e, se o cofre recusar apagar, o índice mantém o vínculo e mostra o erro). Cada vínculo tem o seu transporte/sessão/geração/sucessão, a âncora escolhe porta livre (`porta_ancora` no registro) e o palco lê o grupo ativo. Cifras: caixa e estado por grupo, envio de obra/evento a **um ou mais grupos** (seletor com padrão ativo), e cifra recebida de A pode ser enviada a B por ação explícita do músico. Tela **«Minhas bandas e corais»** com lista, seleção do ativo, criar grupo com tipo e entrar em outro grupo. Núcleo: `MEMBROS_MAX` 96, `PENDENTES_MAX` 16, `TENTATIVAS_MAX` 256, `ANDAMENTO_MAX` 32, `COPIA_MAX` 16 KiB, guarda de `id_do_aparelho` de 64 bits repetido na credencial e na aprovação. Medido em teste: credencial de 96 membros 7.300 bytes (nome máximo) / 5.299 (nomes curtos), estado do host 10.428 bytes; debug no Mac: codificar 183,9 µs, ler 977,4 µs, assinar 1,08 ms, verificar 17,2 ms.

**Provas.** `bandas_no_app_test.dart` **11** testes com a ponte real e loopback (dois grupos com o mesmo nome, âncora de A e membro de B, recusa de vínculo repetido, migração legado + caixa, índice corrompido e recuperação, caixa por grupo, cifra de A para B, remoção isolada, sucessão em A com B intacto, teto 32, vínculo corrompido isolado); `cofre_da_banda_test.dart` **12**; `bandas_page_test.dart` **3**; `enviar_a_banda_test.dart` **+1**; `band_link` **153** (novos de 96 membros, id repetido e ids distintos); `flutter test` **1170 verdes (6 pulados)**, `flutter analyze` limpo, `cargo test --workspace` verde, `check_arb`/`verificar_l10n`/`verificar_refs`/`verificar_adr` verdes.

**Auditoria.** [docs/audit/2026-12-21-varias-bandas-por-musico.pdf](audit/2026-12-21-varias-bandas-por-musico.pdf): 0 crítico/alto/médio/baixo; **N-35 informativo** (com índice ilegível, «esquecer» não consegue enumerar os blobs `estado.*` antigos no cofre porque o contrato `CofreDeSegredos` não lista chaves; o app não os lê e não há vazamento para arquivo/log).

**Limites e pendências (dono).** A medição no cofre do sistema do aparelho físico com 96 membros e a prova de duas bandas reais na LAN dependem do dono e de um segundo aparelho; a validação de id desta rodada é local (tamanho/tempo no Mac). A ADR-0063 não mudou o protocolo do fio (ADR-0037), a biblioteca, o Backup, o pacote de agenda nem a projeção.


## ADR-0063 aceita: várias bandas por músico (2026-12-21)

**Status:** 🟢 **decisão do dono registrada; implementação em curso.** Decisão no chat: *"Faça o push, ADR aceita.. de prosseguimento"*. A [ADR-0063](adr/0063-varias-bandas-por-musico.md) passa de **PROPOSTA** a **ACEITA** com o escopo revisado (coral e grupos no mesmo ambiente; validação de conflito de id no item 8) e autoriza o push da `main` local. Próximo passo: implementar em fatias — cofre/índice e `BandasNoApp`; transportes por vínculo; cifras por grupo e envio a um ou mais grupos; limites do coral com medição; tela "Minhas bandas e corais"; auditoria de segurança.

## Letra × batida e compasso: medido, e o encaixe no tatum não se sustenta (2026-12-21)

**Status:** 🟡 **medição e posicionador entregues; encaixe NÃO feito (resultado negativo); a fonte de tempo melhor é decisão do dono.** Pedido: item 3 do roteiro (E-001/E-005).

**Entregue.** `mir_engine::letra_batida` (`posicao`, `medir`, `compasso_da_linha`), o instrumento `medir_letra_batida` e o [insight](insights/2026-12-21-letra-na-batida-medida.md). **Medido** com `whisper-cli` local em 6 gravações reais do acervo: o início de palavra do Whisper fica no acaso em relação à grade (mediana |desvio|/tatum 0,21–0,27 contra 0,25), com o timestamp nativo e com `-dtw` (3 obras); o melhor deslocamento muda de música para música e o mínimo da varredura fica no nível de um controle uniforme — **não há atraso calibrável**. Já os **ataques do stem de voz** caem na grade acima do acaso (3 obras), então o limite é a fonte do tempo, não o cantor nem o posicionador.

**Provas.** 6 testes (um deles com a grade detectada sobre bateria sintética em áudio); controle positivo com inícios colados à grade (0,04–0,07); 6 mutações reprovadas. **Limites declarados:** sem verdade de início de palavra cantada; 3 das 6 grades não são confiáveis pelo critério do compasso; amostra pequena e de um só gênero; duas gravações reproduziram o laço de alucinação do Whisper (já mapeado no PENDING).

**Decisão que sobra para o dono:** adotar o alinhador forçado por sílaba (ADR-0032) como fonte de tempo, e ligar `compasso_da_linha` à cifra por compassos depois da E-009.

## E-009 H2 — Limiar da terça reconferido no repertório (2026-12-21)

**Status:** 🟢 **reconferido; limiar mantido em 0,40.** O limiar de 0,40 da regra `chords::com_terca` (que promove `5`/`sus` a maior/menor quando a terça aparece no croma) tinha sido medido em uma música só. Rodado `scripts/medir-mir-terca.py --bin target/release/mir --pasta ~/Music/MP3 --pasta ~/Music/GabaritoBennett --pasta ~/Music/EstudoMetro --cache /tmp/json-terca` (**42 músicas** no nível raiz das pastas — sem `--recursivo`; **5.646 trechos** de acorde):

| classe | trechos | fração |
|---|---:|---:|
| `ausente` (sem terça) | 1.527 | 27% |
| `croma` (promovido pela regra) | 102 | 2% |
| `melodia` (F0 trouxe a terça) | 213 | 4% |
| `template` (o acorde já tinha terça) | 3.804 | 67% |

Dos **102** que o croma promoveu: **82 (80%)** sem a melodia confirmar a terça, **14 (14%)** com a qualidade promovida fora do tom detectado e **44 (43%)** com razão terça/fundamental **< 0,45** (encostados no limiar de 0,40). **Leitura:** é **suspeita quantificada, não acerto** — o único conjunto rotulado por trecho no projeto tem 91 trechos de uma música, e "sem a melodia confirmar" não prova terça inexistente (o F0 pode faltar). O limiar **segue 0,40**: sem gabarito por trecho, subir ou baixar trocaria um erro por outro; cada trecho continua expondo `terca_razao` para a decisão ser conferível. **Limite:** a amostra não é recursiva (não cobre as subpastas de `~/Music/MP3` nem o `Repertorio` de 263 músicas, ~48 min de `mir`); o resultados está registrado em `PENDING`/`CHANGELOG` e não mudou código.


## E-007 A2/B2 (parte local): título normalizado, lote casado por nome e duração, Opus/WavPack recusados (2026-12-21)

**Status:** 🟢 **parte local entregue e provada; A1/B1 e o repertório real do dono seguem fora.** Pedido do dono: o item 4 do roteiro.

**A2.** `titulo_sem_versao`/`chave_de_titulo` em Rust e Dart, com a mesma tabela de 22 casos nos dois testes; o planejador do `.xlsx` passa a contar `Santo`, `Santo (Ao Vivo)` e `Santo - Part. X` como uma obra (teste novo). **B2.** `casar_lote_de_audio` propõe sem gravar; `anexar_lote_casado` anexa só o confirmado, com o rótulo `extraída pelo usuário`; tela **Casar áudios com a biblioteca** (só título+duração e título sem duração vêm marcados; duração divergente, ambíguo, repetido e recusado são aviso). **Opus/WavPack:** reconhecidos pelo conteúdo e recusados com o motivo (antes, `.opus`/`.wv` sumiam da varredura em silêncio e um `.ogg` Opus caía num "formato não reconhecido").

**Provas.** 5 testes de `titulo`, 5 de lote em WAV real, 2 de recusa no decode, 8 de Dart (tabela, planejador, tela) e 1 pelo `cdylib`. **Mutações reprovadas (7):** no Rust, sem `repetido_no_lote`, sem conferir duração, anexar sem recusa, título sem normalizar, sem `Live` e sem WavPack; na tela, `anexável` incluindo a duração divergente. **Segurança:** as duas funções novas ficam em `acervo.rs`, que já está no inventário do gate; `obra_id` passa por `id_de_arquivo` (via `anexar_gravacao`), o áudio é só referenciado e não há rede; o gate `--entrega` passa. **Não gerei o relatório PDF de auditoria desta fatia** (a análise acima é a leitura; o PDF segue como pendência de entrega do épico).

**Limites.** O repertório real (299 → 295) e o lote real do dono não foram exercitados; MP3 sem cabeçalho de duração é decodificado inteiro (lento em lote grande); `(Acústico)` e outras versões não são normalizadas.

## E-009 H2 — Articulação na cifra renderizada (2026-12-21)

**Status:** 🟢 **entregue (recorte de H2, offline).** A cifra guardava a articulação (`^` push, `>` acento, `<>` let ring) e a perdia ao desenhar: o renderer não recebia nem mostrava a marca.

**O que entrou:**
- **Ponte:** `ChordMark.articulacao: Option<String>` em `crates/kentron_ffi/src/bridge.rs`, mapeado do enum fechado do parser (`Articulacao::{Push,Acento,LetRing}`) para `"push"`, `"acento"` e `"let_ring"` (ou `None`); vale para `read_song`, `transpose_song` e `read_musicxml` (todos por `detail`). Bindings FRB 2.13.0 regenerados (`ChordMark.articulacao` opcional; os 50 usos anteriores compilam sem mudança).
- **Renderização:** `textoDoAcorde`/`montarLinhaDeAcordes` (`chord_line.dart`) escrevem o acorde com a marca (`^C`, `>C`, `C<>`) e medem a largura para o próximo acorde não colar nem sobrepor; `CifraRenderizada` (leitor/Estudo/importação/editor) e o Modo Palco (`song_reader_page.dart`) propagam `articulacao`.
- **Provas:** teste Rust `read_song_expoe_a_articulacao_e_a_transposicao_preserva` (as três marcas, `None` sem marca e preservação ao transpor `^C` → `^D`, `>G` → `>A`, `Am<>` → `Bm<>`); testes Dart de `chordLine` (marca e não-colisão) e do widget `CifraRenderizada`; `cargo test -p kentron_ffi` **259 verdes (1 ignorado)**, `flutter test` **1134 verdes (6 pulados)**, `flutter analyze`/clippy/fmt limpos e `verificar_l10n` sem achado nos arquivos alterados.
- **Auditoria de segurança:** `docs/audit/2026-12-21-articulacao-na-cifra.pdf` — **0 achado** em todas as severidades; o campo é DTO de saída com valor de enum fechado, a UI só insere constantes e não há nova superfície de I/O, permissão ou segredo.
- **Limite:** a cifra **gerada pela análise** (`sheet::montar`) não tem articulação (não há marca na análise); a marca aparece quando existe no ChordPro lido (arquivo, edição ou colagem). Os demais itens de H2 seguem abertos (limiar da terça, `Am` × A maior, tensão, duração na cifra, cores e restrição por acorde).


## Fechamentos locais: N-32, N-14/N-15, tabela da E-011 e paginação (2026-12-21)

**Status:** 🟢 **quatro pontos fechados, dois só reconferidos.** Pedido do dono: os itens locais do roteiro, com testes e correção na mesma rodada.

**N-32.** Mixdown em `mixdown/<hash da gravação>/`; `excluir_stems` apaga a pasta da gravação e os `.wav`/`.wav.part` soltos do layout antigo. Teste novo com vizinho e arquivo alheio preservados; **3 mutações reprovadas** (sem limpar; apagar `mixdown/` inteiro; sem varrer os soltos).

**N-14/N-15.** Reconferidos no código: o N-15 já estava fechado (`nome_para_convite`) e o N-14 já estreitado (`desenha_em_branco`, junções); `cargo test -p band_link` verde (71 + 43 + integração). O N-14 segue como residual aceito (lista aberta por natureza); N-13 e N-4 dependem de oito aparelhos e ponto de acesso, não são código local.

**E-011.** A tabela listava a C1 como aberta; ela fechou em 2026-12-20. Corrigido o épico (fase, resultado e aceite *a*).

**Paginação.** Biblioteca e Agenda: 25 por página, rodapé só quando passa disso; 8 testes novos. **Bug achado pelo próprio teste:** o rodapé estourava 171 px à direita em 390 dp; corrigido (botões de ícone e rótulo flexível). 2 mutações reprovadas.

**Não coberto:** a revisão nativa do texto "Página X de Y" (pt/en/es) é de revisor humano.

## Compartilhar agenda: pacote do evento, importação com conflito e tabela agenda × cifra × playlist (2026-12-21)

**Status:** 🟢 **E-012 B2 entregue (offline, sem depender do dono nem de aparelho físico).** A decisão do dono de 2026-12-10 — *"O compartilhar agenda compartilha a nossa cifra, a agenda — e com isso temos a playlist de tabela"* — saiu do papel: o **Compartilhar agenda** é distinto do Backup (ADR-0034) e leva **um evento** para a banda; a tabela do evento virou a playlist do que será executado.

**O que entrou:**
- **Núcleo (`crates/kentron_ffi/src/agenda_pacote.rs`):** `criar` gera um `.zip` com **manifesto próprio** `agenda.json` (`formato: kentron-agenda`, esquema 1) — um backup (`manifest.json`) é recusado como agenda e uma agenda é recusada como backup. Leva o evento (id, nome, data, tipo, ordem das execuções com versão/tom/atribuições e participantes) e as **cifras** das músicas como bundle de texto completo (`meta.json`, `song.cho`, partitura, tablaturas e revisões), **sem a gravação** (`Versao::sem_gravacao`) e sem áudio/stems; os links `audio_*` viajam no metadado do `song.cho`. `conferir` não escreve nada: valida formato/esquema, ids (`id_de_arquivo`), caminhos (`caminho_seguro` + prefixo `cifras/<id>/`), hash/tamanho (64 MiB/arquivo, 256 MiB no total), abre cada bundle com `load_bundle` e classifica evento (novo/igual/conflito) e obras (novas/iguais/conflito/recusadas/faltantes). `aplicar` só roda com `pode_aplicar` (nada corrompido, nenhuma obra recusada ou faltante), adiciona evento e obras faltantes, só troca conflito com `evento:<id>`/`obra:<id>` explícito em `substituir` (padrão: manter local), preserva a gravação local válida na substituição (arquivo existe e sha256 confere) e valida o evento recebido contra a biblioteca resultante **antes** de escrever. `tabela` monta as linhas do evento (título, versão, tom do evento, tom original, se a cifra está presente, se há gravação do acervo e os links do metadado).
- **Ponte e domínio:** `agenda_pacote_criar`, `agenda_pacote_conferir`, `agenda_pacote_importar` e `tabela_da_agenda` em `bridge.rs` (DTOs `ResumoDoPacoteAgenda`, `PreviaDoPacoteAgenda`, `ResultadoDaImportacaoDaAgenda`, `TabelaDaAgenda`, `LinhaDaTabelaAgenda` e o enum `EstadoDoEventoAgenda`), bindings FRB 2.13.0 regenerados; `Versao::sem_gravacao` em `notation_bundle`; `caminho_seguro` e `copiar_pasta` do backup passaram a `pub(crate)`.
- **Tela:** tocar no evento da Agenda abre a `EventoDaAgendaPage` com a tabela `# | música | tom | cifra | áudio | ouvir` — ícone de cifra presente, áudio "gravação"/"link"/"—", botão **Ouvir** (link exato ou busca por título e artista, via `escolherOndeOuvir`), **Abrir no Modo Palco**, **Editar** e **Compartilhar agenda** (desktop: diálogo nativo de salvar; celular: `<raiz>/exports/<nome>.zip` + folha de compartilhamento). A Agenda ganhou **Importar agenda** (`ImportarAgendaPage`): prévia com resumo, pacote danificado/obras recusadas/faltantes bloqueando o botão, conflitos de evento e de obra em switches (manter local × substituir pela recebida) e aviso do que entrou. Nome do arquivo com slug sem acento + data do evento. Chaves novas nos ARBs pt/en/es (`check_arb` verde).
- **Provas:** `agenda_pacote` com **11** testes (ida e volta em biblioteca nova sem gravação no meta; reimportação idempotente; conflito mantido/trocado; pacote corrompido; caminho suspeito; obra que não abre; obra faltante; backup recusado como agenda; tabela; id com caminho; `sem_gravacao`); **2** testes de integração reais em `bridge_test.dart` (criação, conferência, importação em biblioteca nova, reimportação, conflito mantido/trocado e tabela) e **12** testes de tela novos/ajustados (`agenda_page`, `evento_da_agenda_page`, `importar_agenda_page`). `cargo test -p kentron_ffi -p notation_bundle` **526 verdes (1 ignorado)**; `flutter test` **1132 verdes (6 pulados)**; `flutter analyze`, `cargo clippy -p kentron_ffi -p notation_bundle --all-targets -- -D warnings` e `cargo fmt --all -- --check` limpos; `tools/check_arb.py` verde e `tools/verificar_l10n.py` sem achado nos arquivos novos; `scripts/ci-local.sh` completo verde (registro no quadro da entrega).
- **Auditoria de segurança:** `docs/audit/2026-12-21-agenda-pacote-e-tabela.pdf` — **0 crítico, alto, médio ou baixo**; dois informativos novos: **N-33** (o pacote leva cifras de obras protegidas por ação explícita do usuário, sem o portão `pode_publicar` — é a função declarada pelo dono, como no Backup, sem áudio/stems nem rede) e **N-34** (`agenda_pacote_criar` escreve no `destino` recebido, como `backup_criar`; o app é o único chamador e o destino vem do diálogo do usuário ou de `exports/`); **N-32** (mixdowns órfãos) segue aberto e inalterado.
- **Limites:** sem OAuth de Spotify/Deezer (a decisão de 2026-12-10 é só link; a tabela é a entrada para a playlist quando o OAuth existir); sem prova em aparelho físico (o pacote é local e a tela foi provada em widget test); o histórico de revisões do evento (`.revs`, ADR-0043) não viaja no pacote — o local continua e é sincronizado ao abrir o histórico; conflito de obra compara o conteúdo da cifra (tudo menos `meta.json`), então metadados locais não viram conflito. Ver [PENDING](PENDING.md) (itens marcados), [CHANGELOG](../CHANGELOG.md) e o [insight do compartilhar agenda](insights/2026-12-10-compartilhar-agenda-e-tabela.md).

## Stems no smartphone validados; 6 obras com stems no Mac → celular; foco Android e restauração idempotente (2026-12-21)

**Status:** 🟢 **relato validado, causa esclarecida, dois defeitos corrigidos e 6 obras funcionais no Motorola.** Pedido do dono: *"Ouvir uma stem de baixo, bateria, teclado ou voz, aparentemente não é possível no app no smartphone. Valide. Se for real, gere um novo bundle e instale no smartphone. Também... gere novas stems como teste e2e de 6 músicas no MacOS, adicione a biblioteca do app, e envie com stem, cifra e tudo para o app Android... E veja se está 100% funcional."*

**Validação no aparelho (antes de mudar):** o Motorola edge 50 neo (Android 16, API 36) tinha 3 obras; Ousado Amor tinha áudio, mas o único cache de stems era um `manifest.json` **sem `revisao`** (ignorado por `lerStemsDoCache` desde a revisão 2/3); Essência da Adoração e Galileu eram cifras sem gravação (`gravacao: null`). Logo não havia stems válidos para ouvir — o relato era real, causado por dados antigos/ausentes, não por um bloqueio de player Android. **Novo bundle:** APK debug arm64 atualizado instalado com `adb install -r` (lastUpdateTime 2026-12-21 05:34:07; firstInstallTime 2026-12-20 09:03:54 preservado; 3 obras anteriores intactas).

**Dois defeitos reais encontrados pela prova no celular e corrigidos:**
1. **Restauração não idempotente:** `backup.rs::aplicar` religava o áudio das obras apenas das entradas `audio/` que tinham sido escritas naquela chamada. Reaplicar o backup com o áudio já igual e o `meta.json` em conflito substituído reescrevia o caminho de origem (Mac) e não religava — a obra ficava `gravavel` apontando para caminho inexistente. Agora a lista de obras a religar vem de **todo** `audio/<obra>/` do manifesto; `religar_audio` continua só aceitando arquivo cujo sha256 confere e só escreve dentro de `base_dir`. Teste estendido `backup_leva_o_audio_e_a_restauracao_religa_pelo_hash` prova a reaplicação; mutação que restringe a `resultado.escritos` reprova (`religados: []` em vez de `["obra-a"]`). Auditoria: `docs/audit/2026-12-21-restauracao-idempotente-e-foco-android.pdf` (0 crítico/alto/médio/baixo/informativo novo; N-32 segue).
2. **`tocar()` prendia a troca de foco no Android:** `JustAudioEngine.tocar()` fazia `await _player.play()`, mas o contrato do `just_audio` diz que esse future só completa ao pausar/terminar a reprodução. No Estudo, trocar o foco enquanto tocava deixava `_trocandoFoco` preso (spinner e seletor desabilitado); no teste de integração a reprodução "pendurava". Agora `tocar()` inicia o play, acompanha o future em segundo plano e reporta erro via `FlutterError`; volta em **3 ms** (medido no Android num WAV de 1,5 s, posição 904 ms após 900 ms). `estudo_audio_plataforma_test.dart` ganhou a regressão (`tocar` < 1000 ms).

**Seis obras no Mac (`~/.kentron/library` hoje com 7 obras):** Essência da Adoração (400,42 s), Galileu (314,88 s), Meus Próprios Meios (292,99 s), Faz Chover (246,62 s), Tudo é teu (244,68 s) e Um Lugar para 2 (284,88 s) — as 3 últimas novas na Biblioteca (via `salvar_gravacao_na_biblioteca` + `editar_obra` + `salvar_cifra_da_analise` com as análises reais), todas com 6 stems WAV a 44,1 kHz, estéreo, com o número de quadros idêntico à duração da análise (manifesto `revisao: 3`; os 6×6 têm 31, 14, 13, 11, 11 e 13 milhões de quadros respectivamente). A separação das seis rodou em dois grupos paralelos (cada obra 76–228 s; ~8 min no total).

**Transferência e prova no Android:** Backup **sem compressão para WAV** de **67 itens / 1.948.678.677 bytes (1,8 GB)**: 6 MP3 + 36 WAV de stems + manifestos + cifras/metadados das 6. O ZIP foi copiado para `<app>/.kentron/backups` e restaurado pelo **núcleo real do Backup** no aparelho: primeira aplicação `previa 67 (61 novos, 4 iguais, 2 conflitos, 0 corrompidos)`, `escritos=63`, `religados=6`, `indexadas=4`, `recusadas=0`, `nao_religados=0`; reaplicações posteriores mostram 6 conflitos de `meta.json` (caminho local × origem) e o relink corrigido os mantém locais. As seis análises JSON foram copiadas para `library/analises` do celular (BPM/metrônomo funcionam; o Estudo passou a mostrar 131 BPM em Essência). O cache de stems de Ousado Amor também foi atualizado para a revisão 3 (o antigo sem revisão ficou substituído); o ZIP de teste foi removido do aparelho após a prova. A Biblioteca do celular ficou com **7 obras**.

**Prova e2e no aparelho físico:** `integration_test/seis_obras_com_stems_plataforma_test.dart` (com `--dart-define=SEIS_OBRAS=true` e `EXTRA_ID=david-quinlan-5955122f`) passou no Motorola: para as 6 obras + Ousado, **28/28 focos** (Bateria, Baixo, Teclado, Voz) renderizaram o mixdown real e tocaram no `JustAudioEngine` real com posição ~1196–1200 ms; a tela do Estudo aplicou e gravou em `ajustes.json` os 4 focos (desserializados no `DropdownButton`), sem erro; capturas do celular confirmam o menu "Ouvir" com Mix completa, Bateria, Baixo, Voz, Violão/Guitarra, Teclado e Outros, "Ouvir Baixo" com play/pause e a cifra acompanhando; o app regular foi reinstalado e aberto na Biblioteca mostrando "7 músicas". `integration_test/estudo_audio_plataforma_test.dart` passou com `ms_do_tocar=3`. **Provas locais:** `cargo test --workspace` **1017 verdes (4 ignorados)**, `flutter analyze` limpo, `flutter test` **1118 verdes (6 pulados)**, `cargo clippy --workspace --all-targets -D warnings`/`fmt --check` verdes. **Limites:** aparelho físico Android validado; iOS físico e APK release fora; o agente não ouviu subjetivamente (posições e stems medidos por player/correlação); o envio Wi‑Fi dedicado do PC à banda continua pendente no PENDING — a transferência aqui foi pelo Backup local + `adb`; mixdowns antigos de Ousado no celular continuam como órfãos locais (N-32). **Aprendizado e skills:** [insight](insights/2026-12-21-stems-em-tempo-real-foco-android-e-prova-fisica.md); nova skill `e2e-android-fisico`; atualizadas `separador-onnx-em-rust` (estéreo 48 kHz/revisão), `dado-derivado-e-regeneracao` (cache/relink), `higiene-de-dispositivos` (celular físico) e `validacao-real-sem-mock` (estado real do aparelho).

## Stems lentas × mix: estéreo 48 kHz fora da reamostragem; excluir stems e separar novamente (2026-12-21)

**Status:** 🟢 **causa medida e corrigida; ação de excluir/re-separar entregue.** O dono relatou que *"as stems estão lentas perto do que ocorre na mix na separação no MacOS. Provavelmente acontece com qualquer s.o."*.

**Causa:** `stems_onnx::preparar_audio` reamostrava o **mono** de 48 kHz para 44,1 kHz, mas quando havia `estereo` (o caminho do app e do `mir --stems onnx`) entregava os canais intercalados **crus** ao modelo, como se já estivessem em 44,1 kHz. O conteúdo andava 48 000 / 44 100 = **8,84% mais lento** e o final (~8% da música) ficava de fora. Medido num trecho real de 9 s da MP3 de 48 kHz: a soma dos stems batia com o mix em `mix[i]` (índice de 48 kHz, correlação 0,998) e ficava em ~0 no tempo real — isto é, o sintoma era exatamente o de tocar as stems mais lentas que a mix. O defeito valia para **qualquer SO** e qualquer arquivo cuja taxa não fosse 44,1 kHz (o acervo do dono é 48 kHz).

**Correção:** cada canal estéreo passa pela mesma reamostragem por sinc do mono (e a extração usa o comprimento **original** das amostras, não o já reduzido); comprimentos divergentes viram erro explícito. Depois do conserto, o mesmo trecho de 9 s correlaciona **0,997–0,998** com o mix no tempo real em 0,5/2/4/7 s. `REVISAO_PIPELINE` subiu para **3** — manifesto e `lerStemsDoCache` recusam revisões anteriores (inclusive o cache da revisão 2), então stems lentos já gravados são refeitos; a chave do mixdown agora inclui a revisão do pipeline para nunca servir um mixdown antigo com stems novos.

**Excluir / separar novamente:** nova ponte `excluir_stems(base_dir, caminho_audio)` apaga `<biblioteca>/stems/<hash>/` (devolve se havia cache; não toca mix, análise nem cifra); ao refazer, o diretório antigo é limpo antes da separação para não sobrar `teclado.wav`/`cordas.wav`/`*_presenca.wav`. No **Estudo**: botões **Separar stems** (quando não há stems válidos), **Excluir stems** e **Excluir stems e separar novamente**, todos com confirmação; se o músico está ouvindo um foco, volta para a mix antes de apagar. Na **importação**: os mesmos botões **Excluir stems** e **Excluir stems e separar novamente** após os stems prontos (o segundo só com o peso instalado). Chaves ARB `stemsExcluir`, `stemsExcluirESeparar`, `stemsExcluirTitulo`, `stemsExcluirMensagem` em pt/en/es; bindings FRB 2.13.0 regenerados.

**Provas:** `mir_engine` `stems_onnx` **7** (unitário do burst em 0,30/0,70 s — antes saía em 0,3265/0,7619 s — e ponta a ponta com ONNX em burst de 3,0 s), `mixdown` **6** (chave inclui a revisão), `kentron_ffi` 247 verdes (1 ignorado) com novos `excluir_stems_remove_o_cache_e_permite_separar_de_novo` e `excluir_stems_so_apaga_o_cache_da_propria_gravacao`; `mir --stems onnx` real no trecho de 9 s (5,9 s de inferência) com correlação 0,998 no tempo real; `flutter analyze` limpo; `flutter test` **1118 verdes (6 pulados)**; testes novos/ajustados em `study_page_test`, `audio_import_page_test` e `foco_de_escuta_test`. **Auditoria de segurança:** `docs/audit/2026-12-21-stems-revisao-3-e-exclusao.pdf` — 0 crítico/alto/médio/baixo; N-32 informativo (mixdowns antigos ficam no disco local, não são servidos nem publicados). **Gravação inteira:** Ousado Amor (703,776 s, 31 036 521 quadros) separado em 308,9 s; envelope RMS do mix × soma dos stems com melhor defasagem **0 ms** em 10/60/300/600/680 s (0,56–0,92; sem o atraso de 8,84%); cache do Mac regenerado e derivados antigos removidos. **Limites:** o botão de separar no Estudo depende dos pesos instalados (se faltarem, a mensagem da ponte diz como instalar); mixdowns antigos ficam no disco como arquivos órfãos (não são mais servidos); o cache de stems antigo no celular será ignorado e refeito ao tocar em Separar (ou Excluir e separar novamente); o APK arm64 foi refeito, mas a instalação `-r` no Motorola ficou pendente porque a depuração Wi‑Fi recusou a conexão no fechamento (dados preservados).

## Stems: o que está no motor, o que foi experimento — e cache antigo invalidado (2026-12-20)

**Status:** 🟢 **esclarecido e corrigido (cache versionado).** O dono perguntou se a separação de baixo/voz/bateria que achou “quase perfeita” foi só experimento e não entrou no motor.

**O que está integrado:** o motor usa **`htdemucs_6s` ONNX** (`StemSplitio/htdemucs-6s-onnx`, 136 MB, MIT, sha256 `7ce55792…`), em `crates/mir_engine/src/stems_onnx.rs`, exposto por `separar_stems` e usado na importação/Estudo com cache em `<biblioteca>/stems/<hash>/`. A paridade com a referência StemSplit foi fechada em 2026-12-08 (corr **1,0000** nos 6 stems; SDR 58–77 dB) depois de corrigir a entrada planar (`montar_chunk`) e preservar o estéreo real; no MUSDB-HQ mediu **drums 7,56 · bass 8,35 · vocals 9,33 dB** de SDR médio. Nada disso foi removido ou degradado nas mudanças posteriores (a ADR-0062 só tirou a memória como trava; `onnx::ambiente()` só unificou o runtime).

**O que foi só experimento:** **MIMO BS-RoFormer** (`mimo_small.onnx`, 68 MB, 2 stems vocais/acompanhamento), **Mel-Band** (2 stems, 712 MB) e **SCNet 4** (4 stems, 12,9 MB) foram medidos no laboratório (`~/.kentron/mimo/`, `tools/bench`) e **não foram integrados ao motor**. O teste cego para “só voz” deu **Mel 1,33 · MIMO 1,67 · mix 4,00 · SCNet 4,33**; a decisão de 2026-12-08 foi mantê-los como candidatos desktop/pós-R1 (PENDING arquivado na triagem de 2026-12-19). **`htdemucs_ft`** também foi só comparado (não está no motor). O experimento `scripts/experimento-stems.sh` (2026-12-04) usava o mesmo `htdemucs_6s` do app — porém antes da correção planar, então os arquivos daquela pasta são anteriores ao conserto.

**Defeito real encontrado na investigação:** o cache do app só era validado por `hash_modelo` + `hash_entrada`, e o modelo é o mesmo antes e depois da correção de 2026-12-08. Stems gerados antes do conserto (em `~/.kentron/library/stems/` há caches de 2026-12-01/03) voltavam como **cache hit** (e `lerStemsDoCache` no Estudo os lia) — explicando “não está como antes” ao abrir obras antigas, enquanto a pasta do experimento pós-conserto (`~/Music/kentron-6s/instrumentos`) soava bem. **Correção:** `stems_onnx::REVISAO_PIPELINE = 2` entra no `manifest.json` (cache local e pacote do host); cache hit, `importar_stems` e `lerStemsDoCache` exigem revisão atual; cache antigo é ignorado e a separação é refeita (pacote antigo é recusado com pedido para regerar no `mir --stems onnx`).

**Provas:** `kentron_ffi` **245 verdes (1 ignorado)** (novos `cache_de_revisao_antiga_nao_e_servido_e_refaz`, `importar_recusa_pacote_de_revisao_antiga`), `mir_engine` `stems_onnx` 5, `foco_de_escuta_test` 4, `flutter analyze`/`clippy`/`fmt` verdes.

## Estudo: acorde ativo e auto-rolagem em ordem na cifra (2026-12-20)

**Status:** 🟢 **entregue e provado nos testes.** Feedback do dono com captura: andamento, loop A-B, acordes de agora/depois e palhetada estavam quase perfeitos (*"Devemos manter isso como está"*), mas a cifra embaixo pulava fora de sincronia e chegava ao fim com a música em 20–30 s.

**Causa:** `alinharAcordesComCifra` (Estudo) procurava a próxima marca de mesmo nome a partir de um cursor único e avançava uma marca por trecho do relatório. O relatório tem trechos consecutivos do mesmo acorde e acordes que a cifra omite (passagem/intervalo), então o cursor pulava seções e esgotava a cifra cedo. Na prática, a cifra gerada da gravação local também mostrava esse descompasso.

**Correção:** os trechos consecutivos de mesmo acorde viram um **grupo** (uma marca da cifra, não várias); os grupos são alinhados às marcas por **subsequência comum máxima (LCS)** com casa mais cedo que preserve o máximo de casamentos; trecho sem marca correspondente fica `null` (a tela abstém, não acende fora de ordem). Cifra editada/transposta com nomes que não casam cai num **fallback por tempo** (centro de cada trecho distribuído monotonicamente pelas marcas). O resto do Estudo (player, foco, loop A-B, palhetada, diagramas e destaque do diagrama ativo) não mudou.

**Provas:** `estudo_guiado_test.dart` (8: repetição consecutiva, relatório longo com B7 de passagem, cifra transposta, marcha monotônica) e `study_page_test.dart` (+1 com 36 linhas e 72 trechos repetidos: em 36 s de 72 s a rolagem fica em menos de 85% do fim); `flutter analyze` limpo; `flutter test` completo **1113 verdes (6 pulados)**.

## Cifra em revisão e editor de cifra por toque/JSON (2026-12-20)

**Status:** 🟢 **entregue e provado nos testes.** A pedido do dono, a etapa 4/5 (Cifra) não obriga mais a confirmar: há a opção **Cifra em revisão** (`import-revisao-cifra`), mutuamente exclusiva com a confirmação, que avança sem afirmar que a cifra está certa e grava `{cifra_estado: em_revisao}` no próprio ChordPro. `SongSummary.cifraEstado` (bindings FRB 2.13.0 regenerados) expõe a marca e as telas de **Biblioteca** (cartão e tabela) e o cartão de cifras da **Banda** mostram **Cifra em revisão**; a marca viaja no texto enviado à banda e o receptor a exibe no cartão de recebidas.

**Editor:** `EditorDeCifraPage` agora abre em **Por toque**: cada trecho/palavra da letra é tocável e abre uma folha com a nota-raiz, os **12 maiores**, os **12 menores** e as dissonâncias (`7`, `m7`, `maj7`, `9`, `maj9`, `add9`, `6`, `m6`, `dim`, `aug`, `sus2`, `sus4`, `5`, `11`, `13`), além de alterar ou remover o acorde do trecho. Há abas **JSON** (edição direta de `metadata/sections/lines/text/chords`, com erro por campo e bloqueio de salvar inválido) e **ChordPro** (campo de texto anterior, para quem prefere). O novo `cifra_editavel.dart` faz parse/serialização ChordPro canônica, preserva articulações (`^`, `>`, `<>`) e metadados (inclusive `cifra_estado`), e serve de base ao modo JSON.

**Provas:** `editor_de_cifra_test.dart` (9: existentes adaptados à aba ChordPro + toque com menor/dissonância/remoção/maior + JSON válido + JSON inválido), `cifra_editavel_test.dart` (4), `estado_da_cifra_test.dart`, `audio_import_etapas_test.dart` (+1 em revisão), `library_page_test.dart` (+1 marca no cartão), `enviar_a_banda_test.dart` (+1 marca recebida); `flutter analyze` limpo; `check_arb.py`/`verificar_l10n.py --tudo` verdes; ARBs pt/en/es.

## Cifra×letra: tempo por palavra, linhas interpoladas, seção neutra e textura fora da tela (2026-12-20)

**Status:** 🟢 **entregue e provado nos testes.** A pedido do dono (*"acordes faltando/desalinhados... ex.: C#m antes de 'Tu tens sido tão'; motor parece focado na voz e não no compasso/acordes"*), o alinhamento por transcrição foi endurecido: palavras com duração absurda (ex.: token de 21 s) têm a janela recolocada pelo fim; uma linha só ancora se tiver fração mínima de palavras casadas e velocidade de sílabas plausível; linhas sem âncora são **interpoladas** entre as âncoras vizinhas por peso de sílabas (não herdam a base de energia que podia cruzar linhas); e cada linha ancorada ganha `tempos_silabas` a partir do tempo das palavras. A cifra (`sheet::acordes_da_linha`) posiciona cada acorde na última sílaba cujo início já ocorreu, em vez de dividir o tempo uniformemente.

**Rótulos:** a cifra deixou de afirmar os rótulos heurísticos (`introdução`, `refrão (candidato)`, `seção repetida`, `interlúdio (candidato)`); ela mostra **Seção A/B** (ou `Seção N` sem trecho) e a inferência fica só na análise; papel semântico deve vir depois de um LLM com a letra e os acordes prontos (registrado aberto no PENDING). A tela diária removeu o bloco **textura por trecho** (permanece na análise); chave ARB `audioImportTexture` removida de pt/en/es.

**Provas:** `cargo test -p mir_engine` **330 verdes (3 ignorados)** — novos testes de `alinhar_por_tempos` (interpolação entre ancoradas, palavra absurda, sílabas pelo tempo das palavras, 1 de 5 palavras não ancora), `sheet` (índice de sílaba pelo tempo medido, seção neutra), fixture atualizada; `audio_import_page_test.dart` (textura ausente), `cifra_com_letra_test.dart` (Seção A sem heurística). **Limites:** o posicionamento ainda depende da transcrição (sem palavras, cai na distribuição uniforme); o catálogo de seções por LLM fica para integração futura; envio de stems por Wi-Fi segue no PENDING aguardando desenho do protocolo.

## `whisper-cli` também no Windows: `.exe`, PATH com `;` e caminhos comuns (2026-12-20)

**Status:** 🟢 **entregue e provado por testes.** O resolvedor agora tem `windows` injetável e cobre `whisper-cli.exe`/`whisper_cli.exe`, `PATH` separado por `;` (com aspas removidas), e caminhos comuns Windows: `%USERPROFILE%\scoop\shims`, `%LOCALAPPDATA%\Programs\whisper.cpp`, `%LOCALAPPDATA%\Microsoft\WinGet\Links`, `C:\ProgramData\chocolatey\bin`, `C:\whisper.cpp\build\bin\Release|Debug` etc. `WHISPER_CLI` explícito continua primeiro. Testes simulam Windows no host e cobrem `.exe` e `whisper_cli.exe`; `flutter analyze` limpo e `transcricao_experimental_test` **9 verdes**. A VM `windows11` não tem `whisper-cli` no PATH hoje; quando instalado em qualquer desses lugares será encontrado.

## `whisper-cli` encontrado no Homebrew/PATH, aceitando `whisper-cli` e `whisper_cli` (2026-12-20)

**Status:** 🟢 **entregue e provado.** O app procurava só o build antigo `/tmp/whisper.cpp/build/bin/whisper-cli` e dizia “whisper-cli não encontrado” mesmo com o Homebrew instalado (`/opt/homebrew/bin/whisper-cli`). `transcricao_experimental.dart` ganhou `encontrarWhisperCli()`: `WHISPER_CLI` explícito → diretórios do `PATH` → caminhos comuns (`/opt/homebrew/bin`, `/usr/local/bin`, `/tmp/whisper.cpp/build/bin`), nos nomes `whisper-cli` e `whisper_cli`; `whisperDisponivel`, `faltaModeloWhisper` e `transcreverComWhisper` usam o resolvedor. Provas: testes unitários do resolvedor (PATH, fallback do Homebrew, variável explícita, ausência) e `transcricao_experimental_test` + `audio_import_page_test` verdes. **Aberto:** envio dos stems do PC aos aparelhos da banda por Wi-Fi (pedido do dono; item no PENDING, precisa de protocolo de transferência em blocos).

## Fluxo avança sem separar stems; ambiente ONNX único no processo (2026-12-20)

**Status:** 🟢 **entregue e provado nos testes.** Dois defeitos reais atrás do relato do dono (*"Não separar a stem não deveria ser problema para avançar nas etapas... por que estamos barrando e não conseguimos avançar na etapa de cifrar?"* e o erro *"não foi possível inicializar o runtime do ONNX"*).

**Fluxo:** `AudioImportPage` avançava da etapa 2/5 só com `_stems != null && _grupos != null` e só mostrava **Ir para o Estudo** com stems. Agora, depois de a análise existir (`_resumo != null && !_rodando`), **Continuar** libera a Separação sem exigir stems nem grupos; o botão do Estudo aparece no Pronto e abre o player na mix completa (o foco por stem fica disponível quando houver stems). Novo teste de tela percorre Arquivo → Separação → Letra → Cifra → Pronto sem nunca separar.

**ONNX:** o `identidade_descritor`, o `stems_onnx` e o `pitch_polifonico` criavam cada um o seu `ort::init().build()` com um `OnceLock` próprio; o ONNX Runtime recusa um segundo ambiente no mesmo processo. Depois de "Identificar instrumento" (descritor), a separação falhava ao inicializar o runtime — não era falta de memória do Android. Criado `mir_engine::onnx::ambiente()` (um ambiente único por processo, `OnceLock<Result<Environment, String>>`, preservando a mensagem real do erro em vez de `.ok()`); os três módulos usam o mesmo ambiente. Teste `o_ambiente_do_ort_e_um_so_por_processo` (duas chamadas devolvem o mesmo ponteiro).

**Memória:** `/proc/meminfo MemAvailable` continua sendo a estimativa do próprio kernel Android (inclui cache recuperável); desde a ADR-0062 a tela só avisa e não bloqueia. O erro do runtime não vinha da memória.

**Provas:** `cargo test -p mir_engine` **324 verdes (3 ignorados)**; `flutter analyze` limpo; `flutter test test/audio_import_etapas_test.dart test/audio_import_page_test.dart` **74 verdes** (novo caso sem stems até o Pronto).

## Foco de escuta por stem no player: mix completa × seu instrumento destacado (revisão 2026-12-20)

**Status:** 🟢 **entregue e provado nos testes.** Esclarecimento do dono sobre o pedido anterior: *"A separação por stem já faz bem o papel de obter a bateria e o baixo, a opção é o foco nisso, para que o player, na hora de ouvir a música, dê esse norteamento: Mix completa (música), e seu instrumento destacado obtido da stem (baixo, batera, voz, violão, guitarra, teclado, outros ..)"*. A escolha global «Seu instrumento» na importação (commit `9b304efa`) foi **revertida**: não era medição do áudio nem o perfil de instrumentos do músico. O botão da seção Instrumento volta a ser **"Identificar instrumento"** e o bloco de chips sai da importação.

**No player (`StudyPage`):** com os stems separados/importados, a linha **Ouvir** (`estudo-foco`) oferece **Mix completa (música)** ou um foco — **Bateria, Baixo, Voz, Violão / Guitarra, Teclado, Outros** — usando o stem já obtido pela separação (sem novo modelo). O foco renderiza por `mixarStems` um arquivo com o alvo em **1,0** e os demais em **0,2** (ganho por timbre; o mix continua soando), cacheado por conteúdo + ganhos. A troca mantém **um player só**: pausa, abre a fonte nova, reaplica velocidade/loop/busca e retoma se estava tocando; a preferência fica em `ajustes.json` (`estudo_foco_escuta`, preservando as outras chaves). Os stems vêm da importação (`_stems`) ou do cache da biblioteca (`<biblioteca>/stems/<hash>/` com os seis WAV e o manifesto); sem stems, o player avisa que toca a mix completa.

**Provas:** `flutter analyze` limpo; **1095 testes Flutter verdes (6 pulados)** — novos testes de `foco_de_escuta` (ganhos, persistência, ajuste corrompido, cache), do seletor no Estudo (mix × foco, um player só, posição/velocidade mantidas, foco salvo no arranque) e o aviso sem stems; `check_arb.py` e `verificar_l10n.py --tudo` verdes. **Limites:** o foco usa os seis stems do `htdemucs_6s` (não separa violão de guitarra — o rótulo é "Violão / Guitarra"); o custo é o primeiro render do mixdown por combinação; o botão "Medir/Identificar instrumento" da importação segue como descritor de material separado.

## Medir instrumento e escolher «Seu instrumento» (2026-12-20)

**Status:** 🟢 **entregue e provado.** A pedido do dono (*"Medir o instrumento, dar opção de qual é o seu instrumento"*), a seção **Instrumento** da importação ganhou a escolha manual do instrumento do músico ao lado da medição do material da gravação. O botão de identificação passou a se chamar **"Medir instrumento"**; abaixo/ao lado, o bloco **"Seu instrumento"** lista em `ChoiceChip`s: Violão, Guitarra elétrica, Piano, Teclado, Contrabaixo, Bateria e Voz (`seu-instrumento-<id>`), com `InstrumentoDoMusico` novo (`instrumento_do_musico.dart`). A gravação é independente do `MaterialResumo` (o áudio pode ser um mix ou outro instrumento) e é gravada no `ajustes.json` em `instrumento_do_musico`, preservando as demais chaves; leitura de arquivo ausente/corrompido/id desconhecido devolve `null` e a falha de gravação aparece na tela (fail-loud). **Provas:** `flutter analyze` limpo; **1092 testes Flutter verdes (6 pulados)**, incluindo testes de widget da medição + seleção/carregamento e 2 testes de persistência/rejeição em `instrumento_do_musico_test.dart`; `check_arb.py`, `verificar_l10n.py --tudo`, `documentation.py check`, `verificar_refs.py`, `verificar_adr.py` e `git diff --check` verdes. ARBs pt/en/es atualizados (`materialIdentificar` → "Medir instrumento", `materialSeuInstrumento`, `materialTeclado`, `materialContrabaixo`, `materialBateria`, `materialVoz`, `materialInstrumentoSalvarFalhou`). **Revisão (2026-12-20):** escolha global revertida — a opção correta é o **foco de escuta por stem no player** (ver seção própria).

## Linha do baixo limpa em 4 notas por linha (continuação da ADR-0062, 2026-12-20)

**Status:** 🟢 **entregue e provado.** A pedido do dono (*"linha do baixo, talvez não faça sentido mostrar completo também, porém também um botão que leve a essa visualização, limpa, 4 notas por linha ou no beatdown"*), a tela de importação passou a oferecer **dois** botões quando há linha do baixo: **"Obter partitura"** (a `ScorePage` em compassos) e **"Linha do baixo"**, que abre a `LinhaDoBaixoPage` — lista limpa, somente os nomes das notas em células monoespaçadas, **4 notas por linha**, com o subtítulo localizado "4 notas por linha". O texto corrido e o `BassChart` inline continuam fora da análise. ARBs pt/en/es ganharam `linhaDoBaixoTitulo` e `linhaDoBaixoQuatroPorLinha`; `audioImportBassLine` foi removida por ficar sem uso. **Provas:** `flutter analyze` limpo, **1088 testes Flutter verdes (6 pulados)**, teste novo de 5 notas → 2 linhas (4 + 1), `check_arb.py` e `verificar_l10n.py --tudo` verdes. **Limite:** não foi criado o modo "por beatdown/batida"; a visualização limpa escolhida foi 4 notas por linha.

## Separador de stems só avisa memória; partitura atrás do botão Obter partitura (ADR-0062, 2026-12-20)

**Status:** 🟢 **entregue e provado nos testes.** Decisão do dono no chat: *"Não podemos limitar o uso do separador de stems, apenas avisar. Onde está descrito e desenhado a partitura, podemos mudar para um botão (Obter partitura), linha do baixo, talvez não faça sentido mostrar completo também, porém também um botão que leve a essa visualização, limpa, 4 notas por linha ou no beatdown."*

**Memória só avisa (substitui parcialmente a ADR-0028).** `mir_engine::memoria` continua medindo a memória disponível contra o requisito recomendado de 4 GiB e montando o motivo com os números; a tela `AudioImportPage` mostra o aviso em cor de alerta, mas **não desliga mais** "Separar stems" (o botão só espera o peso instalado e a separação em curso) e a ponte `separar_stems` deixou de recusar antes de carregar os pesos. O usuário decide tentar; se o `ort` não alocar, o erro aparece como antes. "Verificar de novo" relê a memória e some com o aviso quando libera. ARBs pt/en/es atualizados para dizer que ainda pode tentar.

**Partitura atrás de botão.** O bloco inline da análise — título "linha do baixo", a sequência completa de notas (`_resumoDaLinha`) e o gráfico `BassChart` — saiu da tela de importação; no lugar ficou o botão **"Obter partitura"** (`audio-import-obter-partitura`), que abre a `ScorePage` limpa (partitura/tablatura em compassos; em tela estreita, um compasso por sistema) com o título da gravação. Nada de linha do baixo completa ou dezenas de notas achatadas na tela de análise; o desenho de pauta fica só na visualização dedicada.

**Provas.** `flutter analyze` sem achados; `flutter test test/audio_import_page_test.dart test/audio_import_etapas_test.dart` **77 verdes** (os testes cobrem o botão acionável com memória baixa, o toque chegando à separação, o aviso sumindo após "Verificar de novo", a ausência do texto/desenho inline e "Obter partitura" abrindo a `ScorePage`); `cargo test -p mir_engine memoria` **4**; `cargo test -p kentron_ffi separar_stems` **2**; `check_arb.py` e `verificar_l10n.py --tudo` verdes (só avisos de variantes preexistentes). ADR-0062 aceita, ADR-0028 marcada como substituída parcialmente, ADR-INDEX/PENDING/CHANGELOG atualizados.

**Limite declarado.** A visualização limpa é a `ScorePage` existente (compassos, partitura/tablatura, player); não foi criado um modo literal de "4 notas por linha" nem um "beatdown" separado — a "linha do baixo" completa deixou de ser exibida na análise.

## Spike S2: instrumento e simulação de sincronia de tempo prontos; medição física é do dono (2026-12-20)

**Status:** 🟡 **o que se faz sem aparelho está feito e provado; uma medição física (Mac × VM Windows) foi feita; o spike fecha com as redes do ensaio.** Pedido do dono: seguir pela R3, abrindo pelo S2.

**Entregue.** O crate `stage_clock` ([`crates/stage_clock`](../crates/stage_clock)): estimador de deslocamento e deriva por 4 carimbos com filtro de menor atraso (`Estimador`), simulador determinístico de relógios e rede (`simulacao`), sonda UDP (`sonda`) e análise do CSV (`analise`), com o binário `sonda_s2` (`servir`, `medir`, `analisar`, `simular`). Sem dependências externas. Insight com a tabela do simulador e os limites: [S2](insights/2026-12-20-s2-sincronia-de-tempo.md); procedimento para o dono: [runbook](runbooks/2026-12-20-medicao-s2-rede-fisica.md).

**Prova.** 21 testes (16 de biblioteca, 5 de sonda em UDP real em `127.0.0.1`), `clippy -D warnings` e `fmt` limpos. **Mutações reprovadas:** 8 no estimador e na sonda (sem filtro de menor atraso, sem ajuste de deriva, sinal do deslocamento, atraso sem descontar o mestre, incerteza zerada, sem checar sequência, sem checar remetente, sem checar relógio do cliente) e 3 na análise (previsão igual à referência, CSV incoerente aceito, calibração com tudo). Sonda real exercitada em loopback: 30 de 30 respostas.

**Achado do simulador (não é medição de rede).** A meta de < 0,5 ms em 30 min vale até ~1 ms de jitter com sonda a cada 5 s e 5 min de calibração (218 µs a 1 ms) e não vale a 3 ms (658 µs). A deriva pede linha de base longa (5 min), não mais amostras. Uma assimetria de caminho é invisível a qualquer medição de um lado só; a estimativa dá `δ_mín/2` como teto.

**Hipótese refutada.** Comparar a previsão com cada troca isolada mede o ruído da troca (539 µs com a estimativa certa); a análise usa uma referência independente por janela.

**Medição física (2026-12-20, a pedido do dono: Mac × Windows 11).** Mac mestre × VM `windows11` cliente, 540 sondas a cada 5 s (539 respostas). Atraso mín 4,7 ms, p50 28,8 ms, p99 146 ms; deriva 89 ppm, estável (88,1–89,1 entre calibrações); previsão em silêncio de 37 pontos: p50 196 µs, **máx 790 µs → a meta de 0,5 ms não vale neste caminho**, e o teto de assimetria é ±2,4 ms. Controles: loopback na VM p50 115 µs (o instrumento não explica) e `ping` com mín 5 ms e máx 57–72 ms (o caminho explica). Dados em [medições](insights/2026-12-20-s2-medicoes/README.md). **Limites:** uma rodada, uma direção, uma VM; não separei rede de virtualização, nem confirmei se o Mac estava em cabo. **Correção (2026-12-21):** `en0` é a porta Wi-Fi do Mac; a medição foi Wi-Fi do Mac → Proxmox, e não cabo.

**Segunda medição física (2026-12-21, a pedido do dono: Mac × `workspace` Linux).** Contêiner Linux no mesmo Proxmox, só com o crate `stage_clock` copiado; 540 sondas a cada 5 s (531 respostas). Atraso mín 4,0 ms, p50 18,8 ms, p90 121 ms, p99 149 ms, **perfil quase igual ao da VM Windows** (a VM Windows não era a causa); deriva relativa ≈ 0 (−0,53 ppm; no cliente Windows eram 89 ppm); previsão em silêncio com calibração de 300 s: p50 1473 µs, **máx 2386 µs → meta de 0,5 ms não atendida, pior que na VM**, porque o ajuste de reta sobre deriva ~0 amplifica o ruído (150 s: 16 ms; 600 s: 5,7 ms). Requisito para a F3.1, a provar: só adotar a inclinação quando ela superar o ruído da janela. Teto de assimetria ±2,0–2,3 ms. Limites: uma rodada, uma direção, Wi-Fi do Mac e o mesmo Proxmox nos dois casos (não separados). Dados e tabela em [medições](insights/2026-12-20-s2-medicoes/README.md) e no [insight](insights/2026-12-20-s2-sincronia-de-tempo.md).

**Aberto.** Rodadas B–D do runbook (Wi-Fi do ensaio, cabo, hotspot) — do dono; só então a F3.1 fixa o intervalo e o pacote de produção. A sonda roda só em computador; celulares entram com a F3.1.

## Registros do S2/R3, inventário de segurança da ponte e sintomas antigos da flake (2026-12-20)

**Status:** 🟢 **registros alinhados; GAP de segurança resolvido com um defeito real achado e corrigido; sintomas antigos da flake medidos.** Pedido do dono: alinhar o sincronismo de registros e resolver os pontos de atenção da análise da `main`.

**Registros.** O spike **S2** saiu do "R2+ estacionado" no PENDING, no ROADMAP e na E-006: é o portão de entrada da R3, que a [ADR-0061](adr/0061-openlyrics-e-obs-pos-v1-e-prioridade-da-r3.md) pôs à frente, e a E-006 exige S2 antes da F3. S4, S1 e S6 seguem estacionados.

**Segurança da ponte.** `PONTES` do gate agora vem do `rust_input` (de 3 para 5 arquivos; `revisoes.rs` e `acervo.rs` entram), com prova nos dois sentidos no `--autoteste`. Lidas as funções expostas: `revisoes.rs` tem o guard `id_de_arquivo` nas 7, e um teste novo cobre as 7 com obra real fora da biblioteca (3 mutações reprovadas). `acervo.rs`: **defeito de severidade baixa achado** — link simbólico de pasta voltando a um ancestral fazia a varredura da importação crescer por nível (dois links: 5,9 s; deduplicação desligada: 14 s e 65.534 repetidas). Corrigido (cada pasta real visitada uma vez) e provado por teste com mutação.

**Sintomas antigos da flake de banda — medidos.** Com os suportes de teste de **antes** da correção (`cf097855`) e um processo segurando 6000 portas em `127.0.0.1` com um `HttpServer` **real**: 3 de 3 rodadas reprovaram (50 `TimeoutException` de 15 s no total e `SocketException: Connection reset by peer (errno = 54)` em `127.0.0.1`), e a família `cifras_pela_ancora_test` ("o membro…/outro membro lista, busca e recebe") falhou. Com os suportes **corrigidos**, mesmo bloqueador: 3 de 3 rodadas passaram (129 testes). Conclusão: o `Connection reset` e o "outro membro lista…" de 2026-12-17/19 têm a mesma origem (servidor HTTP alheio na porta), não só o `quadro maior que o permitido`. Limite: o `Address already in use` de 2026-12-17 é outra causa (TIME_WAIT), já resolvida pelo retry daquele dia.

**Não resolvido por mim.** A prova física do Android (era emulador) e o ensaio com a banda (F5.7/F5.9) dependem de aparelhos e do dono.

## OpenLyrics + OBS em épico próprio, pending depois da V1; R3 e dependentes replanejados (ADR-0061, 2026-12-19)

**Status:** 🟢 **decisão do dono registrada; documentação e fila ajustadas; sem código de produção.** Decisão no chat: *"Toda a parte de Olyrics + OBS precisaremos de um épico a parte esse épico entrará como pending. Não conseguiremos entregar isso na V2, logo, vamos despriorizar estes tópicos dos quais entram a parte após termos a v1. O que depende destes itens precisa ser replanejando para após, e isto vale para qualquer épico. Que criamos após E-006. Antes destes, priorizaremos o R3 e épicos relacionados a eles."* Criada a [ADR-0061](adr/0061-openlyrics-e-obs-pos-v1-e-prioridade-da-r3.md) (aceita pelo dono) e o épico [E-013 — OpenLyrics, Holyrics/OpenLP e OBS — interoperabilidade pós-V1](epics/E-013-openlyrics-holyrics-openlp-e-obs-pos-v1.md), **pending/despriorizado, depois da V1**: reúne matrizes de compatibilidade (Holyrics/OpenLP), contêiner `.zip` de exportação, túneis de mídia e OBS (`obs-websocket` e transposição no OBS). **Movidos de E-006 para E-013 os 3 itens vivos** (R1-B matriz Holyrics, contêiner zip, matriz de versões Holyrics): PENDING segue com **92 abertos**, distribuição **29 nos épicos atuais** (E-004 4, E-005 8, E-001 5, E-006 7, E-002 5), **55 nos novos** (E-007 12, E-008 13, E-009 17, E-010 3, E-011 4, E-012 3, E-013 3), 5 R2+ e 3 gates do dono. **Replanejados para depois da V1:** E-006 F1.3/F4.3 (migrados), R3.3/OBS (migrada), resíduo OBS da R1-D (migrado) e família Projeção & FOH da E-004 F8.2 (dependente); **E-007–E-012 auditados sem dependência**. **Prioridade:** R3 (Palco ao Vivo — E-006 F3 e F4.1/F4.2/F4.4) e fases/épicos relacionados ficam à frente da E-013 e dos dependentes; o alpha da banda não muda. O que já foi entregue em R1-B/R1-D (OpenLyrics 0.9, JSON Holyrics, variante OpenLP, projeção por URL, piloto OBS) permanece histórico e não é reescrito. **Gates:** `documentation.py check`, `verificar_refs.py`, `verificar_adr.py`, `check_arb.py`, `verificar_l10n.py --tudo` e `git diff --check` rodados antes do commit; verdes.

## Flake dos testes de banda: a causa era um servidor HTTP alheio na mesma porta (2026-12-19)

**Status:** 🟢 **causa medida, corrigida e provada nos dois sentidos.** Pedido do dono ("Faça, corrija, commit e faça o push") depois que o gate `flutter` do pre-push barrou o envio da `main` (`banda_ancora_test.dart`, `TimeoutException` de 15 s).

**O que era.** Não era lentidão: o arquivo sozinho passou 14 de 14 sob 10 processos de carga. Reproduzido em 1 de 6 suítes completas com o erro instrumentado, os bytes lidos eram `HTTP/1.1 400 Bad Request`: o cliente de pareamento falou com um servidor HTTP do executor do `flutter test`. A âncora de teste liga o TCP em `0.0.0.0:P` com o número de uma porta UDP efêmera, e no macOS isso não colide com quem escuta em `127.0.0.1:P` (a conexão vai ao mais específico). O retry de 2026-12-17 não pegava isso porque o `bind` não falhava. A hipótese que parecia óbvia (mais tempo no limite) já tinha sido tentada e não era a causa.

**O que mudou.** Um endereço opcional em `ServidorDePareamento.abrir`, `AncoraDaBanda.abrir`, `assumirComoAncora` e `BandaNoApp` (padrão: todas as interfaces; o app não muda); os suportes de teste ligam em `127.0.0.1`.

**Evidência.** Com um processo segurando 6000 portas em `127.0.0.1` respondendo HTTP: código antigo reprova 3 de 3 rodadas (6, 12 e 13 testes), código novo passa 3 de 3 (55 testes). Suíte completa: 2 de 2 sob o bloqueador, 10 de 10 limpas, 1087 testes passando (6 ignorados, os de sempre). Teste de regressão determinístico com mutação reprovada. `flutter analyze` limpo.

**Aberto.** O teste de regressão só tem dentes no macOS. **Atualização de 2026-12-20:** os sintomas antigos foram medidos — ver a seção "Sintomas antigos da flake de banda" acima: têm a mesma origem.

## Triagem do PENDING e abertura dos épicos E-007–E-012 (2026-12-19)

**Status:** 🟢 **triagem aprovada pelo dono ("Aproveite e também marque os encerrados para não inflar"), feita e integrada na `main` local.** O PENDING caiu de **188 para 92 itens abertos**: **96 marcados `[x]`** na triagem — **68 encerrados/arquivados** como registro histórico (medições, hipóteses refutadas, decisões tomadas), **18 congelados** por decisão do dono (frente por compasso/grade encerrada em 2026-12-19; não reabrir sem gatilho/ADR-0059) e **10** de pesquisa de motor parqueada (E-002/percussão). **E-002** ficou congelado (calibração aço×nylon encerrada; sem material novo) e **E-003** declarado encerrado (absorvido pela E-004/ADR-0023). Os **92 abertos** estão distribuídos: **32** nos épicos atuais (E-004 4, E-005 8, E-001 5, E-006 10, E-002 5), **51 + o item novo N** em seis épicos novos — [E-007](epics/E-007-acervo-direitos-e-identidade-de-obras.md) acervo/direitos/identidade (12), [E-008](epics/E-008-transcricao-de-letra-cantada-asr.md) transcrição/ASR (13), [E-009](epics/E-009-fidelidade-da-cifra-baixo-harmonia-e-polifonia.md) fidelidade da cifra/baixo/harmonia/polifonia (17), [E-010](epics/E-010-plataformas-windows-e-residuo-web.md) Windows/web (3), [E-011](epics/E-011-prontidao-de-entrega-conformidade-e-registro.md) prontidão de entrega (3 + o GAP N do inventário de auditoria), [E-012](epics/E-012-banda-membros-funcoes-lideranca-e-compartilhamento.md) membros/funções/liderança/compartilhamento de agenda (3) —, **5** no R2+ e **3** gates de governança do dono no ROADMAP. Cada item vivo recebeu `→ E-00X` e cada encerrado a nota "Triagem 2026-12-19" na própria linha do PENDING; **nenhum item foi apagado** (histórico preservado). **Correção de status stale:** PENDING (alpha/onboarding), ROADMAP (passo 12) e E-006 F5.10 diziam que o importador do export (313 músicas) "segue aprovado e não implementado"; o `.xlsx` foi entregue em 2026-12-19 (`adcfd4d`: 313 linhas → 304 novas/9 repetidas/0 inválidas) e a primeira abertura só espera a decisão do dono sobre o que mais entra. **Novos épicos** escritos em `docs/epics/` com fases, dependências, aceites e links inversos nas ADRs pertinentes (0012, 0013, 0014, 0015, 0018, 0021, 0030, 0032, 0037, 0038, 0039, 0040, 0041, 0042, 0043, 0055, 0058); nenhuma ADR nova foi criada (a distribuição não altera decisão estrutural). **Gates:** `documentation.py check`, `verificar_refs.py`, `verificar_adr.py`, `check_arb.py`, `verificar_l10n.py --tudo` rodados antes do commit, todos verdes (rc=0; 10 avisos de variante do `check_arb` não reprovam). Sem código de produção alterado.

## Anotação pessoal por obra no Estudo, só local (ADR-0060, 2026-12-19)

**Status:** 🟢 **Entregue e provado nos dois sistemas; fora do escopo, de propósito:** compartilhar com a banda, anotação do regente, âncora por compasso ou seção e tablatura (E-006 / R1.1). Origem rastreada ao brief do dono de 2026-11-30; aceita por ele como proposta, sem alterar a redação.

**O que existe.** Um texto livre por obra em `<id>/anotacoes.json`, escrito pela ponte Rust (`anotacao.rs`) com o guard do `id`, obra obrigatoriamente existente, escrita atômica, limite de 20 000 caracteres recusado sem truncar e arquivo ilegível preservado como `.corrompido`. Cartão "Minhas anotações" no Estudo (só com obra salva), autosave, falha que avisa e mantém o texto. Entra no backup; remover a obra a leva e a confirmação diz isso.

**Evidência.** Rust 13 testes (backup com conflito por arquivo, ciclo real da obra, privacidade); Dart 16 testes; 18 mutações reprovadas (7 Rust, 7 cartão, 4 remoção); suíte Flutter 1085 passam / 6 ignorados (os de antes); `cargo test --workspace` 980/0; clippy, fmt, `check_arb`, `verificar_l10n`, `verificar_refs`, `verificar_adr` e `auditoria_seguranca --entrega` limpos. Em aparelho (emulador Android arm64 e simulador iPhone 18 Pro, iOS 27.2): digitar grava o arquivo sozinho, o texto volta depois de encerrar e reabrir, a remoção confirma dizendo que a anotação vai junto; dispositivos encerrados e verificados. Detalhe e decisões além da redação na seção "Estado da implementação" da ADR.

**Aberto.** GAP de código: o inventário do gate de segurança não cobre `revisoes.rs` nem `acervo.rs` (PENDING, seção Segurança). Android provado em emulador, não em aparelho físico.

## Provas físicas no Android: cofre do sistema, backup/restauração e LAN real com o app nas duas pontas (2026-12-19)

**Status:** 🟢 **Android físico provado; iOS restrito ao simulador por decisão do dono; câmera lendo o QR, dois celulares, Wi-Fi com isolamento e Bluetooth seguem sem hardware/prova.** Itens 4 e 5 da frente de dívidas pontuais ("Seguimos aqui com os itens 4 e 5"). No **motorola edge 50 neo** (Android 16, API 36, depuração sem fio; `adb` por proxy Perl local porque o macOS bloqueia o `adb` direto em Rede Local), passaram dois testes de integração novos: `integration_test/cofre_da_banda_plataforma_test.dart` (Keystore real via `FlutterSecureStorage`: chave nova vazia, grava 64 bytes, lê de outra instância, sobrescreve e apaga) e `integration_test/backup_restauracao_plataforma_test.dart` (gera `.zip` no disco do app com duas obras e histórico de duas revisões, confere e restaura num diretório novo, reabre a biblioteca com as 2 obras e as 2 revisões; com obra local divergente, a prévia mostra `santo/meta.json` e `santo/song.cho` como conflito e, sem "substituir", o local fica). Os dois também passaram no **simulador iPhone 18 Pro (iOS 27.2)**. **LAN real:** `integration_test/mesh_duas_pontas_test.dart` com o app nas duas pontas na mesma Wi-Fi /24 — Android físico líder (192.168.6.115) × **macOS** seguidor (192.168.6.130), `VIA=unicast`, `SEGUNDOS=150`, `JANELA=5`: líder com mudanças em 22,3 / 15,6 / 9,5 ms (p95 22,3 ms; teto 200 ms), RTT mediano 19,5 ms, p95 22,9 ms, 5/5 estados periódicos confirmados; seguidor com 11 estados recebidos, próxima, pausa e retomada vistos. **Falha de bancada, não do produto:** a primeira tentativa com `SEGUNDOS=35` deu "nenhum estado/ACK em 35 s" porque a instalação no celular levou ~50 s (build 10 s + install 31 s), acima da espera do seguidor; com 150 s passou nos dois lados. **Limites:** câmera lendo o QR exige operação humana em aparelho físico; iPhone físico fora por decisão do dono; dois celulares e Wi-Fi com isolamento de clientes (S8) e Bluetooth (S7) seguem sem hardware/prova. Nenhum código de produção foi alterado; `flutter analyze` limpo.

## l10n: 57 chaves ARB sem uso removidas (2026-12-19)

**Status:** 🟢 **fechado.** Decisão do dono em 2026-12-19 ("Seguimos aqui com os itens 4 e 5"): limpar agora as chaves do ARB sem uso no código, superando o "manter por ora" de 2026-12-13. A medição de 2026-12-13 contava 52 de 584 mensagens; a recontagem pela mesma busca textual em 2026-12-19 deu **57 mensagens sem uso** em `app_pt.arb`, `app_en.arb` e `app_es.arb` (835 mensagens restantes em cada um). Removidas as 57 dos três ARBs, mais os overrides correspondentes em `app_pt_PT.arb` (5; ficaram 33) e `app_es_ES.arb` (2; ficaram 4), sem metadados `@` órfãos. **Provado:** `flutter gen-l10n`, `tools/check_arb.py` ok (10 avisos de variante pré-existentes, não reprovam), `tools/verificar_l10n.py --tudo` ok, `flutter analyze` limpo no app e em `core_l10n`, app **1069 testes verdes (6 pulados)**; busca textual seguinte encontra 0 chaves sem uso. Não foi criado gate de chave sem uso (a alternativa era remover ou virar gate; escolhida a remoção). **Limite:** a busca é textual, então nome de chave montado em tempo de execução escaparia (nenhum caso encontrado).

## GAP do flake `cifras_pela_ancora_test` resolvido (2026-12-19)

**Status:** 🟢 **fechado.** O timeout de 5 s em `ancora_de_teste.dart` (`novo.timeout(5s)`) era mais restritivo que o limite de passo de produção (10 s) e estourou uma vez sob a suíte cheia. **Medido:** isolado o teste leva 22–23 ms (arquivo 2,2–3,7 s; 5 rodadas); sob 12 processos `yes` de carga, 49 ms no alvo (arquivo 3,9–4,3 s; 3/3); 4 suítes completas seguidas verdes. **Correção:** `limiteDaRedeDeTeste = 15 s` em `suporte/banda_de_teste.dart`, usada em `ancora_de_teste`, `banda_de_teste`, `banda_pareamento_test`, `banda_ancora_test` e `cifras_pela_ancora_test` (inclusive os dois `fim.future`). **Prova negativa:** com atraso artificial de 6 s no pedido, o limite antigo de 5 s falha com `TimeoutException after 0:00:05.000000` e o novo de 15 s passa; a mutação foi restaurada. App **1052 verdes (6 pulados)** e `flutter analyze` limpo; nenhum código de produção alterado.


## Importador `.xlsx` no simulador iOS e UTI do seletor (2026-12-19)

**Status:** 🟢 **validado no simulador iPhone 18 Pro (iOS 27.2); decisão do dono: iOS só será possível com simulador.** O **problema em relação à planilha no teste integrado automatizado** era duplo: o teste injetava o caminho `.xlsx` (não abria o seletor nativo) e, no iOS, `file_selector_ios` exige `uniformTypeIdentifiers` no `XTypeGroup` e lança `ArgumentError` quando só há `extensions` — exatamente o que o importador usava. Corrigido em `tipoDePlanilhaXlsx` (`org.openxmlformats.spreadsheetml.sheet` + `xlsx`), com teste unitário; a mesma falta de UTI foi corrigida nos outros seletores de abertura (`importar_cifra`, áudio/modelo/stems, links de áudio, relocalizar e ICS). **Validação iOS:** 15 arquivos de integração passaram no simulador (`smoke`, `sessao`, `motor_e2e`, `links_audio`, `agenda_escala`, `estudo_audio`, `mesh_multicast`, `mesh_duas_pontas`, `compasso_previa`, `dicionario`, `estudo_guiado`, `revisoes_da_cifra`, `score`, `importar_export` e `memoria_ios_test --dart-define=IOS_SIMULADOR=true`, com `disponivel=null`); capturas iOS em `build/screenshots/`. **Provas host:** `importar_export_test` inclui o UTI, app **1043 verdes (6 pulados)** e `flutter analyze`/refs/l10n limpos. **Limites:** o teste automatizado continua injetando o caminho `.xlsx`; o diálogo nativo do iOS não foi aberto manualmente (a regra do plugin foi provada pelo código e pelo teste do grupo); iPhone físico fora por decisão do dono.


## Importador `.xlsx`: seletor nativo do Android e slug acentuado (2026-12-19)

**Status:** 🟢 **validado no aparelho físico e publicado no `origin/main`.** No motorola edge 50 neo (Android 16/API 36, sem fio), o APK debug regular foi instalado e o fluxo real do seletor nativo foi exercitado: `.xlsx` sintético em `Download` → Biblioteca → “+” → “Importar planilha (.xlsx)” → “Escolher planilha” → DocumentsUI → arquivo; a prévia mostrou 2 linhas/2 novas/links 2 YouTube, 1 Deezer, 1 Spotify e 4 ignorados, e a confirmação deu **Importadas: 2 · Falhas: 0**; a Biblioteca listou as 2 obras e persistiu depois de fechar e reabrir o app. Arquivos de teste removidos (app desinstalado e `.xlsx` do Download apagado). **Correção encontrada pela prova:** o id de `Canção do Seletor` saiu `can-o-do-seletor`; `slugDeCifra` passou a transliterar acentos como o `slug_do_titulo` do núcleo (`cancao-do-seletor`) e ganhou teste. **Provas:** os 4 arquivos de teste de importação/onboarding verdes, app **1042 verdes (6 pulados)**, `flutter analyze` limpo. **Limite:** o seletor nativo foi exercitado manualmente; o teste de integração automatizado continua injetando o caminho do `.xlsx`.


## Prévia F8.2: onboarding sai do mock (2026-12-19)

**Status:** 🟢 **corte feito; F8.2 segue aberta só por E-006/R3.** Como o onboarding real foi entregue em 2026-12-18 (`stage/onboarding_page.dart`), o mock `preview/screens/onboarding_screen.dart` saiu, `PreviewRoot` passou a abrir direto no `PreviewShell` e a galeria ficou com **5 famílias** (banda, palco, workstation, projeção & FOH, Ajustes parcial), com `Onboarding` no cartão “Já no app, com dado real”. O callback de reabrir onboarding no `SettingsScreen` saiu e o botão “Reiniciar onboarding” ficou como alvo do produto. **ARB:** 19 chaves órfãs removidas em pt/en/es (`onboarding*` do mock, `familyOnboardingDetail`, `shortcutOnboardingFlow`, `agendaPlaylist`); paridade e `verificar_l10n --tudo` verdes. **Provas:** `preview_test.dart` 9 verdes (fluxo direto no shell, 3 idiomas do chrome, índice das 5 famílias, fumaça das telas, guarda de letra) e `flutter analyze` limpo. **Limite:** mock de banda, palco, workstation, FOH e Ajustes parciais permanecem até as telas reais correspondentes; nenhum código de produto mudou.


## Fumaça e plataforma no Android físico (motorola edge 50 neo, 2026-12-19)

**Status:** 🟢 **Android físico validado; iPhone físico segue aberto.** No **motorola edge 50 neo** (Android 16, API 36, depuração sem fio; `adb` por encaminhamento local Perl porque o macOS bloqueia o acesso direto à Rede Local), 13 arquivos de integração passaram nesta rodada — `smoke_plataforma_test`, `sessao_plataforma_test` (2 testes), `motor_e2e_test` (4), `links_audio_plataforma_test`, `agenda_escala_plataforma_test`, `estudo_audio_plataforma_test`, `mesh_multicast_test`, `mesh_duas_pontas_test` (modo mesmo aparelho), `compasso_previa_plataforma_test` (2), `dicionario_plataforma_test`, `estudo_guiado_plataforma_test`, `revisoes_da_cifra_plataforma_test` e `score_plataforma_test` — além de `importar_export_plataforma_test` no mesmo aparelho (14 arquivos distintos), com capturas regeneradas em `build/screenshots/`. **Achado corrigido:** o `smoke_plataforma_test` reprovava só no aparelho físico porque a `ListView` preguiçosa do Ajustes não montava `Importar áudio`/`Backup` quando o scroll parava em `Acesso rápido`; o teste passou a chamar `scrollUntilVisible` para cada item e passou (o emulador não expunha). Nenhum código de produção mudou; uma instalação de teste falhou de forma transitória no proxy e passou ao repetir. **Limites:** `motor_real`/`pesos_e_stems_real`/`stems_do_host` (exigem `REAL_AUDIO` empurrado), `mesh_broadcast` (probe na VM Windows), `app_e2e` (macOS desktop) e `memoria_ios_test` (exige iPhone físico; a API devolve 0 no simulador) não foram exercitados; `mesh_duas_pontas` foi o modo de um aparelho, não dois aparelhos numa LAN real.



## Importador do export `.xlsx` para a Biblioteca local (2026-12-19)

**Status:** 🟢 **entregue na `main` local e publicada no `origin/main` em 2026-12-19.** Item 2 aprovado pelo dono depois do encerramento do assunto E-002; motor, modelos, limiar e assets intocados e nenhuma função nova na ponte FFI. **O que mudou:** `export_xlsx.dart` lê o `.xlsx` no aparelho (ZIP+deflate com `ZLibDecoder` do Dart, XML de `sharedStrings`/`workbook`/relações e primeira aba; sem pacote novo); `importar_export.dart` faz a prévia sem gravar e o mapeamento conservador — `Song name`+`Artist` → obra; `Album`/`Version name`/`Version notes`/`Song notes` e `Duration` válida → metadado; `Key` normalizada quando válida e `BPM` > 0 → execução; links classificados pelo **domínio** (YouTube/Deezer/Spotify → `audio_*`; letras/cifras/Google contados como ignorados; o campo `Video` com letra não vira áudio); `BPM=0`, `0:00` e tom inválido são ignorados e contados; linhas sem `Song name` são inválidas; mesma música+artista repetida no arquivo ou já na Biblioteca é preservada/skipada; IDs novos ganham sufixo `-2`, `-3`… quando colidem; `ImportarExportPage` mostra a prévia (lidas, novas, existentes, duplicadas, inválidas, ignorados e links por plataforma), confirma antes de gravar e relata falhas individuais sem esconder as que entraram. A gravação usa `salvar_na_biblioteca` com ChordPro só de metadados (`EfeitoDaGravacao.semCifra`) e links no próprio `SongBundle`. A Biblioteca ganhou o item “Importar planilha (.xlsx)” no “+” e o onboarding a ação equivalente (23 chaves ARB pt/en/es). **Validado no export real de 313 linhas** (sem versioná-lo): 313 lidas, 304 novas, 9 repetidas, 0 inválidas, 102 BPM ignorados, 50 durações `0:00`/inválidas, 2 tons ignorados, links 289 YouTube/195 Deezer/16 Spotify/598 outros, 304 IDs únicos e segunda passada 0 novas/304 existentes/9 repetidas. **Provas:** `export_xlsx_test.dart` (6, fixture sintética em memória), `importar_export_test.dart` (6), `importar_export_page_test.dart` (4), +1 na Biblioteca, +1 no onboarding e 1 na ponte real (`bridge_test`, metadados e links via `listarBiblioteca`/`linksDaObra`); app **1042 verdes (6 pulados)**, `flutter analyze` limpo e `check_arb`/l10n verde. **Validação em aparelho físico (2026-12-19):** `integration_test/importar_export_plataforma_test.dart` passou no **motorola edge 50 neo** (Android 16, API 36, depuração sem fio) com a ponte Rust e o disco reais: 4 linhas → 1 nova (Santo Deus)/1 existente/1 repetida/1 inválida; confirmação e gravação em `santo-deus`; `song.cho` com `version_name`/`version_notes`/`song_notes`/`duration` e sem `classifications`; links via `linksDaObra`; 2ª passada com 0 novas e 2 existentes; capturas `importar-export-01-previa`, `02-resultado` e `03-reimportacao` vistas (1200×2670). **Seletor nativo (2026-12-19):** o diálogo nativo do Android (DocumentsUI/SAF) foi exercitado manualmente no mesmo aparelho com o APK debug regular, `.xlsx` sintético em `Download` escolhido pelo fluxo “+ → Importar planilha → Escolher planilha”: prévia 2/2, confirmação, **Importadas: 2 · Falhas: 0**, Biblioteca com as 2 obras e persistência após fechar/reabrir; app desinstalado e arquivo temporário removido depois. O teste de integração automatizado segue injetando o caminho do `.xlsx` no cache. **Slug:** `slugDeCifra` passou a transliterar acentos como o núcleo (`Canção do Seletor` → `cancao-do-seletor`), com teste em `importar_export_test.dart`. **Limites declarados:** linhas repetidas de mesma música+artista perdem variações de campos; links de letras/cifras/referências/Drive não são guardados; `Duration` só é preservada válida no metadado (sem campo de UI); o web sem FS não importa `.xlsx` — palco/agenda/importadores nativos seguem fora do wasm. **Segurança:** leitor local sem rede, sem nova função de ponte/`id_de_arquivo` e sem segredo; a superfície nova é o parsing de bytes escolhidos pelo usuário e a gravação por função já contida (`salvar_na_biblioteca`).

## Biblioteca: filtros avançados por tom, compasso e BPM (E-005, delta (a), 2026-12-19)

**Status:** 🟢 **entregue; ponte e motor intocados.** Fecha o delta (a) da prévia (E-004 F8.2). `filtro_da_biblioteca.dart` (regra pura) e um diálogo no cabeçalho da `LibraryPage`; `_todas` guarda a biblioteca inteira e `_musicas` é a visão filtrada, então todo índice da tela (Palco, ações da obra) segue apontando para a obra tocada. **Provas:** 17 testes novos (8 de regra, 9 de tela, incluindo ordem e recarga com filtro ativo e o Palco recebendo a lista filtrada); 5 mutações reprovam (BPM máximo ignorado, obra sem tom passando, Palco com a lista inteira, ordenar sem refiltrar, recarregar sem refiltrar), e duas delas só passaram a reprovar depois de eu acrescentar os testes que faltavam; Flutter 1069 verdes (6 pulados já existentes); `check_arb` e `verificar_l10n` sem bloqueio. **Defeito achado no caminho e corrigido:** descartei os controladores de texto logo após o `showDialog` e o app quebraria na animação de saída; o diálogo virou widget com estado dono deles. **Não coberto:** conferência visual em aparelho; revisão nativa en/es; persistência do filtro.

## Compasso: frente encerrada, com o aviso de discordância na tela (2026-12-19)

**Status:** 🟢 **entregue; motor e ponte intocados.** O dono encerrou a frente por compasso ("encerramos e apenas avise da discordância"). A análise de áudio agora mostra uma linha de aviso quando o cartão do compasso e a grade rítmica leem famílias diferentes (binário × ternário), sem mudar nenhuma das duas leituras. A regra de família é a das ferramentas de medição (`discordancia_de_compasso.dart`). Evidência: 81 testes do arquivo da tela e da regra passam; as três mutações (regra sempre falsa, avisar também na concordância, tela sem o aviso) reprovam; `flutter analyze` limpo; `check_arb` e `verificar_l10n` sem bloqueio. **Não coberto:** conferência visual do aviso em aparelho; revisão nativa do texto em en e es; se o aviso ajuda o músico a escolher (não medido).

## Compasso por compasso, etapas 1 e 2 pós-desvio: não aceito (2026-12-19)

**Status:** 🔴 **não aceito; motor intocado.** Com a ADR-0059 aceita e o desvio D1 autorizado pelo dono (registrado no livro antes dos números), a regra por compasso foi medida como pré-registrada: 28/43 contra 28/43 do cartão e 30/43 de "sempre binário"; ganhos 0 e perdas 0; cobertura 7% (3 decidem, 25 pela margem, 15 mistas); Harmonix 1/3 igual ao cartão. Reprova em (i), (ii) e (v), então a conclusão independe do desvio. **Não coberto:** variantes da regra (proibido olhar sem novo protocolo) e faixas novas ouvidas pelo dono. Evidência: seção 11 de `docs/insights/2026-12-19-compasso-por-compasso-desenho.md` e linha 9 do livro de sondagens.

## Compasso: a caixa no repertório do dono, medida sem rótulo (2026-12-19)

**Status:** 🟡 **medido; motor intocado; acerto não calculado.** Em 280 faixas só 11% têm bumbo em todo tempo; a regra por compasso cobriria 64% das 44 faixas em desacordo (16 mistas) e o |Δ| real é ~4× o de ataques aleatórios (26 de 28 acima do p95), sem viés de lado. **Não coberto:** se a estrutura aponta a família certa (exige a etapa 1 contra o gabarito, desvio do protocolo que depende do dono) e se os "ataques de caixa" são caixa. Evidência: seção 7 de `docs/insights/2026-12-19-compasso-caixa-diagnostico.md`.

## Compasso: diagnóstico sem rótulo do detector de caixa (2026-12-19)

**Status:** 🟡 **medido; motor intocado.** Golden desalinhado em 6 de 26 faixas (não explica a caixa); o motor só detecta a caixa onde o bumbo não está (filtro de coincidência de 60 ms: 0,07 contra 0,39); tirar o filtro vira vazamento do bumbo (razão backbeat 0,95, não prova caixa); o stem de bateria melhora o z de 1,55 para 3,28 em 10 faixas. **Não coberto:** o repertório do dono (a lacuna real) e verdade de terreno de caixa. Evidência: `docs/insights/2026-12-19-compasso-caixa-diagnostico.md`.

## Compasso por compasso: a etapa 0 reprova e o experimento para (2026-12-19)

**Status:** 🟡 **medido; etapa 0 reprovada; motor intocado.** O dono aprovou o desenho (modelos de posição, variantes, perdas = 0 com aviso na tela como complemento, cobertura de metade) e a ferramenta `tools/experimento_compasso_por_compasso.py` foi feita, com autoteste (4 mutações pegas e a faixa Rush sintética não decidida). A etapa 0, com limite fixado antes de rodar, reprovou no Harmonix: nas 21 faixas 4|4, mediana do z do bumbo em 0 = 4,48 (passa) e da caixa nas posições do 4/4 = 0,53 (limite 3). As etapas 1 e 2 não rodaram. **Não coberto:** separar detector de modelo (falta a posição real das caixas) e o repertório do dono. Evidência: `docs/insights/2026-12-19-compasso-por-compasso-desenho.md`, seção 10.

## Compasso: a subdivisão dos ataques não decide sozinha (2026-12-19)

**Status:** 🟡 **medido; não aceito; motor intocado.** A ideia do dono (cruzar o que o cartão e a grade ouvem: o "e" binário contra a tercina, caixa × bumbo) foi implementada como experimento fora do motor, com protocolo e critério de aceite commitados antes do resultado. No desacordo (43 faixas com gabarito) as cinco características ficaram entre 10 e 28 acertos contra 28 do cartão, nenhuma com intervalo acima de zero e sem perdas; dizer sempre "binário" acerta 30. A variante exploratória chega a 32 com 2 perdas (pista). Holdout do Harmonix: 3 faixas em desacordo, pouco para concluir. **Não coberto:** a posição dentro do compasso e os dois níveis de pulso, que é o que o argumento do dono pede; decisão dele se vale tentar.

## Compasso: a escuta da fila refuta a troca da grade no cartão (2026-12-19)

**Status:** 🟢 **medido com gabarito do dono; o cartão não muda.** O dono ouviu a fila aberta (36 faixas). Onde o cartão e a grade discordam (35 faixas decididas), o cartão acerta a família em 26 e a grade em 9; no conjunto de 63, a família está certa em 45 pelo cartão e 32 pela grade, e trocar o cartão pela grade tem 15 ganhos e 28 perdas (saldo −13). **Correção de rumo:** os insights anteriores favoreciam a grade com 27 músicas; estavam errados e foram corrigidos no texto. **Aberto como decisão de motor, com A/B:** usar a grade só para confirmar e rebaixar o "3/4 (ambíguo)" do cartão quando a grade é binária (6 de 8 casos). **Limites:** as 63 não são amostra do repertório (35 são desacordo por construção); um único ouvinte; `Ousado Amor` sem gabarito único; `Ele Vem Pra Te Salvar` sem resposta. Motor intocado.

## Compasso: respostas do dono, prévia no Android e o flake do teste de banda (2026-12-19)

**Status:** 🟢 **ferramenta e prova entregues; as respostas dependem do dono.** **Cruzamento:** `tools/cruzar_gabarito_compasso.py` junta as respostas (TSV) ao cartão e à grade e lista ganhos e perdas da grade; provada com autoteste (entradas inválidas, arquivo de áudio repetido, duas mutações) e reproduziu a contagem manual (28 gravações: cartão 19, grade 23, 6 ganhos, 2 perdas). **Fila aberta:** 36 faixas. **Android:** o teste de integração da prévia passou no emulador arm64-v8a com o núcleo real (2 testes); emulador encerrado. **Flake:** o `banda_ancora_test` NÃO reproduziu em 12 rodadas isoladas (6 sem carga, 6 com 20 processos de carga) nem em 3 suítes completas sob carga; a causa da falha única da rodada anterior segue **desconhecida** (não foi corrigida nada nele). A carga expôs outro caso, determinístico: `score_bridge_test` estourava 30 s (3 de 3); com 90 s passou 2 de 2. **Não provado:** ninguém ouviu o click; aparelho físico Android. **Não feito:** nenhuma decisão de motor.

## Compasso: repertório inteiro, 12/8, prévia no simulador (2026-12-19)

**Status:** 🟡 **medido; nada decidido sobre o motor.** **Repertório:** 263 gravações no `mir` da `main`; cartão binário em 88%, grade em 76%; duas batidas em 33% (76 de 87 ambíguas); 41 faixas em desacordo de família = fila de escuta (sem gabarito, não é taxa de acerto). **12/8:** não dá para ler com segurança hoje: nenhuma música confirmada em 12/8 no golden nem no conjunto declarado; `mir_engine` intocado. **Prova no dispositivo:** teste de integração da prévia passou no simulador iOS arm64 com o núcleo real (6 compassos, áudios distintos, decodificados pela plataforma); Ajustes › Compasso visto na tela e o interruptor ligou e desligou. **Não provado:** que alguém ouviu o click no lugar certo; Android; revisão nativa (a ficha segue vazia, só ganhou pré-leitura). Detalhe: [repertório](insights/2026-12-19-compasso-no-repertorio-inteiro.md), [12/8](insights/2026-12-19-compasso-12-8-o-que-falta-para-ler.md), [frentes](insights/2026-12-19-frentes-abertas-depois-do-compasso.md).

## Encerramento do detalhe nylon×aço sem alterações (2026-12-19)

**Status:** 🟢 **encerrado pelo dono; motor inalterado.** Após as medições de calibração e do experimento com notas de violão de aço, o dono decidiu **não alterar nada**: limiar 0,45, modelos e assets permanecem como estão. A taxonomia pública continua **violão** para nylon e aço (ADR-0019). O assunto de calibração/detalhe aço×nylon não é mais frente aberta; o material derivado (2.076 notas de nylon e 1.919 notas de aço) fica arquivado fora do repositório, não versionado.

## Notas de violão de aço extraídas e experimento de detalhe (2026-12-19)

**Status:** 🟡 **material extraído; o experimento não resolveu o detalhe nylon×aço.** 41 gravações solo de violão de aço do lote local geraram **1.919 WAVs** `aco_<NOTA>_<seq>.wav` (31 notas) no material derivado (fora do repositório), com tabela/resumo e features de corte (1.968 linhas) e no contexto do original (1.919 linhas). Treino de detalhe aço×nylon (GB 200/depth3) OOF em 5 partições: **cortes** pioram o pior máximo de aço (q25 0,765×0,706; median 0,925×0,903; mean 0,774×0,756) e **onsets no original** reduzem o máximo (q25 0,493) mas derrubam o conjunto externo (4/15×9/15 em 0,45); pesos das linhas extras 0,1–2,0 não encontraram regra com zero FP robusto e recall externo ≥ base. **Limiar 0,45 e assets mantidos.** Detalhe no [insight](insights/2026-12-19-experimento-notas-de-aco-e-calibracao.md).

## Compasso declarado contra o motor atual (2026-12-19)

**Status:** 🟡 **medido e documentado; nada decidido sobre o motor.** 27 músicas com gabarito (EstudoMetro, GabaritoBennett, 10 hinos do dono, `Teu Povo` de memória ao vivo) e 2 sem, rodadas no motor atual. **Resultado:** família certa 18/27 (cartão) e 23/27 (grade); nome exato 9/27; padrões de erro: 6/8 contado em 2, 6/8 lido como 4/4, 4/4 lido como 2/4 (ambíguo declarado). **Gabarito:** `Delilah` fica ambígua (3/4 ou 6/8, aceitas as duas; o dono pediu não insistir); `Binky` e `Since I've Been Loving You` sem confirmação; **4 hinos resolvidos pelo dono em 2026-12-19 (`Firmeza`, `Sossegai`, `Morri na cruz por ti`, `Em Fervente Oração`: 3/4)**; `Ele Vem` e `Ele Vem Pra Te Salvar` seguem sem gabarito (a web não traz compasso de hino). **Provas:** `mir --json` por arquivo; busca na web com fonte citada no insight; `mir_engine` intocado. **Não provado:** qualquer ganho de trocar o cartão pela grade (ganha 6, perde 1: amostra pequena); o compasso dos hinos. **`Em Fervente Oração`:** hemíola (3/4 na obra, 6/8 ao vivo, segundo o dono); nas duas gravações a barra é a mesma e cartão e grade se invertem. Detalhe e pareceres no [insight](insights/2026-12-19-compasso-declarado-contra-o-motor-atual.md).

## Fechamento do compasso: seletor de seis, prévia com click, medição e wasm (2026-12-19)

**Status:** 🟢 **entregue na `main` local, não enviado**; 🟡 o que depende de decisão de motor, de dado ou de gente continua aberto, dito abaixo. **Pedido do dono:** atacar um a um os sete itens que sobraram do compasso, **sem regredir o que já acerta** (12/8 tem base; 5/4 já existe no motor). **Cuidado de regressão:** `git diff main -- crates/mir_engine` **vazio**; os compassos novos só entram como escolha do músico, pelo caminho `forcar_compasso` que já existia; o `compasso` e a grade de 26 faixas do Harmonix foram medidos **antes** de mexer (15/26 e 24/26) e não há código de leitura alterado que os mude. **Feito:** (1) seletor com `2/4`, `5/4` e `12/8` (teste de ponta a ponta com click: os seis viram cifra e reabrem); (2) prévia com o click por alternativa (`previa_de_compasso`, mesma conta da grade forçada); (3) **medição de "2 batidas"**: `compasso` 8/26 (31%), 7 em faixas 4/4 (erro de oitava), todas declaradas ambíguas, `GradeRitmica` 0/26 e 24/26 de acerto contra 15/26 — **o cartão ainda usa a leitura que erra mais**, e trocar isso é decisão de motor com A/B; (4) leitor do registro (`tools/ler_registro_de_compasso.py`), sem dados ainda; (5) **wasm reconstruído** e `e2e-web.sh` verde em Chromium; (6) ficha de revisão nativa (12 chaves) pronta para o dono/os revisores; (7) obra salva **dispensada** pelo dono. **Provas:** Rust 819/0, app 1023 verdes (6 pulados), analyze limpo, `check_arb`/`verificar_l10n`/`verificar_refs`/auditoria `--entrega` ok; mutações 17/17 (prévia e seletor) e 25/25 (registro), com um escape fechado (fixture com `inicioS` sempre zero); relatório `docs/audit/2026-12-19-compasso-previa-e-registro.pdf` (N-29 a N-31, informativos). **Não provado:** o som no aparelho (ninguém ouviu a prévia; só o conteúdo do WAV e um dublê do tocador); a aparência dos botões e de Ajustes; a taxa no repertório do dono (o lote de 14 músicas saiu do disco e o golden gospel/worship não existe); 12/8 lido **sozinho** pelo motor (não existe; só escolha); a calibração (sem decisões gravadas); a revisão nativa (a ficha está vazia).
## Iteração de calibração do detalhe nylon×aço (2026-12-18)

**Status:** 🟡 **sem regra OOF robusta melhor; limiar 0,45 e assets mantidos.** Detalhe binário aço×nylon testado com RF/ET/GB/HGB (50/55 features) e agregações mean/median/quantis/logit em 5 partições independentes de grupos. GB 200/depth3/lr0.05 + p25: 28/30 nylon e 0/57 FP em aço no limiar 0,45 na partição ordenada (conjunto externo 9/15), mas grupos curtos de aço (13–20 notas) sobem a 0,46–0,71 em outras partições → 1–4 FP no limiar 0,45; zero FP garantido em todas exige ~0,706 (recall 16–19/30, externo 4/15). Regra conservadora ≥20 notas + 0,50: 0 FP nas 5 partições, 22–25/30 OOF, externo 7/15 (empata com o atual; não justifica 3º modelo). **ONNX atual:** 0,45→0,38 daria 24/30 e externo 9/15 com 0 FP nos 57 aço observados, mas só 16 capturas externas (margem 0,041); mantido 0,45 até decisão do dono/mais aço externo. Scripts arquivados em material derivado local (fora do repositório). Detalhe no [insight](insights/2026-12-18-validacao-do-retreino-nylon-nos-arquivos-originais.md).

## Registro local das escolhas de compasso (2026-12-19)

**Status:** 🟢 **coleta entregue na `main` local, não enviada**; 🟡 **o uso do registro para calibrar não existe.** Item (d) de "Compasso no app: o que sobra", autorizado pelo dono. **O que mudou:** o DTO `CompassoResumo` leva a margem numérica (`margem`, `confianca`, `margem_dobra`); Ajustes tem a seção Compasso (desligado por padrão, contagem, apagar); com a opção ligada, escolher um compasso na importação grava em `<raiz>/feedback/compasso.jsonl` o hash do áudio, o que o motor mostrou **antes** de `forcar_compasso`, a escolha e se o músico viu o motor (chip) ou escolheu antes (seletor). **Decisões:** fora da biblioteca (o Backup não leva); sem nome, caminho nem rede; "automático" não grava; a mesma decisão em seguida não repete; falha de disco não derruba a geração; apagar não desliga a opção. **Provas:** Rust 816/0; app 1020 verdes (6 pulados); `flutter analyze` limpo; `check_arb`, `verificar_l10n --tudo`, `verificar_refs`, auditoria `--entrega` ok; `tools/mutacoes_registro_de_compasso.py` 25/25 pegas por asserção (a 1ª rodada deixou escapar duas — "não diz se viu o motor" e uma mutação que nem compilava — e foram corrigidas). **Segurança:** sem função, caminho ou id novos na ponte (só três `f32` no DTO) e sem segredo; por isso não gerei relatório novo em `docs/audit/`: a superfície nova é um arquivo local sem identificação, e o gate `--entrega` não reprovou. **Não provado:** o wasm (`web/pkg`) não foi reconstruído; a seção de Ajustes e os chips não foram vistos em aparelho; nenhum ganho de precisão do motor (é só coleta); o registro **não é gabarito** (um anotador, ancoragem, opções fixas) e não substitui o golden gospel/worship do dono; as sete chaves de l10n novas não têm revisão nativa.
## Candidato ONNX de identidade nos arquivos originais (2026-12-18)

**Status:** 🟡 **candidato treinado/exportado e validado no formato do app; não adotado.** Receita do app (4-class RF 80/`max_depth=12`/folha 5; binário RF 120/folha 1; scaler global + peso classe×oitava) sobre as features do pipeline nos arquivos completos, ONNX com paridade ≤2e-7. **OOF 140 no app:** público 136/140 (97,14%) × 134/140 (95,71%) do ONNX atual (diagnóstico), mas 5 falsos `nylon` no detalhe em aço (atual 0), detalhe validação 9/14 × 14/14, 2 piano→violão e 1 nylon→piano; Python 4-class grupo 92,14% (nylon 28/30), binário 97,86% × 99,29%. **Externo estrito (sem os 15 no treino):** público 14/15 e detalhe nylon 6/15 × 15/15 e 7/15 do atual. **Assets inalterados**, calibração não refeita. Material derivado arquivado fora do repositório. Detalhe no [insight](insights/2026-12-18-validacao-do-retreino-nylon-nos-arquivos-originais.md).

## Validação do retreino de nylon nos arquivos originais (2026-12-18)

**Status:** 🟡 **o retreino dos cortes não transfere; modelos do app não trocados.** Features extraídas dos 140 arquivos originais pelo pipeline do app (5.710 notas; nylon 1.784) e avaliadas em GroupKFold(5) por grupo/gravação. **Transferência (treino nos cortes → teste nos originais):** 80,00% 4-class (112/140; nylon **4/30**, validação 0/14, externo 4/15, take 0/1) e 94,29%/96,43% binário (50/55) — motivo: as features de corte têm distribuição diferente do arquivo inteiro. **OOF direto nos originais:** 92,14% (50; nylon 28/30; binário 97,86%; nota 81,96%) e 93,57% (55; nylon 29/30; binário 97,86%; nota 83,13%) — diferença de 1–2 grupos, sinal pequeno; bloco de resíduo segue não adotado. **ONNX atual:** 87,14% 4-class, nylon 24/30, binário 99,29%, nota 92,77% (diagnóstico, não OOF desta tabela). Material derivado arquivado fora do repositório. Detalhe no [insight](insights/2026-12-18-validacao-do-retreino-nylon-nos-arquivos-originais.md).

## Alternativas do compasso na tela e a escolha que refaz a cifra (2026-12-19)

**Status:** 🟢 **entregue na `main` local** (`cdffa47`, `f5b6263`, `5500cfd` e o commit dos documentos), **não enviado**. É o corte pequeno que a validação de 2026-12-18 (a seção logo abaixo) deixou com a sessão do código. **O que mudou:** o `CompassoResumo` da ponte leva `alternativas` (o que o motor já sabia: `3/4` e `6/8` têm a mesma barra); o cartão da importação diz `3/4 · 6/8?` e oferece a escolha quando o motor não decide e há duas ou mais leituras; a escolha vale para `cifra_com_grade` e refaz a cifra já gerada. **Decisões:** a escolha continua morando em `{time:}` na cifra (não há campo no `SongBundle`); uma alternativa só não é escolha. **Provas:** 2 testes na ponte (as alternativas chegam como vieram; um `analise.json` sem o campo abre), 8 de widget, 10 de 10 mutações pegas (`tools/mutacoes_compasso_alternativas.py`), Rust 816 e app 998 verdes. **PENDING:** `:769` e `:864` fechados, `:686`, `:688`, `:894` e `:896` anotados com o que o código e a ADR-0042 dizem hoje (sem remedir a distribuição; `:894` segue aberto). **Não provado:** o wasm web (os bindings foram regerados, o `web/pkg` não foi reconstruído nem exercitado no navegador), a aparência dos chips, e qualquer ganho de acerto do motor: isto muda a interface, não a leitura. **Fora do corte, de propósito:** trocar o compasso de obra salva, `2/4`, `5/4` e `12/8`, ouvir o click de cada alternativa, e o registro local do par motor × escolha (depende de autorização do dono; tem de capturar o resumo antes de `forcar_compasso` e expor margem numérica).

## Validação da proposta de compasso do Claude (2026-12-18)

**Status:** 🟢 **pendência real confirmada; corte pequeno autorizado com ressalvas.** Verificado no código: `alternativas` não está em `CompassoResumo` e o cartão cai em “sem leitura”; o seletor é fixo; `{time}` chega à cifra por `forcar_compasso`/`cifra_com_grade`. Ressalvas registradas: correção posterior existe como edição de `{time}` no editor, mas não como reanálise de obra salva; o par motor × músico tem de ser capturado antes de forçar; calibração precisa de margem/confiança numérica no DTO; escolha local é feedback, não gabarito independente; click de ouvido não é corte pequeno. PENDING `:769`/`:864` estão superados e `:686`/`:688`/`:894`/`:896` são de 2026-11-22 (`:894` ainda parcialmente válido). Detalhe no [insight](insights/2026-12-18-validacao-da-proposta-de-compasso-do-claude.md); correção de código fica com a sessão Claude, conforme combinado com o dono.

## e2e-web: leitor por URL (`?cifra=`) e copiar link de projeção no navegador (2026-12-18)

**Status:** 🟢 **provado em Chromium/Playwright.** `scripts/e2e-web.sh` abre `?cifra=<base64url>` (rota `cifraDaUrl`), confere captura não branca (`leitor-url.png`) e clica o botão de copiar link de projeção; o clipboard contém `?projecao=<b64>`. Wasm recompilado; `falhas: []`. O que segue aberto no web é só `std::fs` (Biblioteca/gravação/FS virtual OPFS) e ONNX (abstém no wasm).

## F5.1: caixa de cifras da âncora persistida em disco (2026-12-18)

**Status:** 🟢 **entregue no nativo; no web sem FS segue só em memória.** A `CaixaDeCifras` ganhou retrato JSON (`paraJson`/`deJson`, validando forma e devolvendo `null` para arquivo corrompido), e o `BandaNoApp` grava `<biblioteca>/.banda_caixa.json` a cada mudança, recarrega ao restaurar a âncora e ao sucessor assumir; o arquivo é apagado ao sair/encerrar/ser superada. **Provas:** `caixa_da_banda_em_disco_test.dart` e `cifras_na_banda_test.dart` (reinício com `restaurar()` preserva id, numeração e conteúdo; sucessor grava o retrato em disco); `flutter analyze` limpo. Detalhe no [insight](insights/2026-12-18-f5-1-caixa-de-cifras-persistida-em-disco.md).

## Web sem FS: leitura por URL e teclado do editor simulado (2026-12-18)

**Status:** 🟡 **rota de leitura web entregue; Biblioteca/FS e F5.1 seguem abertos.** `cifraDaUrl` (`?cifra=<base64url>`, `projection_link.dart`) e rota no `main.dart` abrem o `SongReaderPage` sem disco no web; teste unitário novo. `editor_de_cifra_test.dart` ganhou teste de teclado aberto no celular (390×844, `viewInsets` 300 px): sem overflow, campo rolável e salvar alcançável — simulação do teclado que emulador/simulador também oferecem; aparelho físico segue pendente. `flutter analyze`/testes do editor e `projection_link_test` verdes.

## Importação: tags iTunes/MP4 dos `.m4a`/`.mp4` (2026-12-18)

**Status:** 🟢 **M4A tem tag (iTunes/MP4), não ID3v2 — implementado.** `id3::ler_tags_mp4` (`moov/udta/meta/ilst`: `©nam`/`©ART`/`©alb`/`©day`/`trkn`, `meta` full box, filho `data`) e ligação no `acervo::metadados_do_arquivo`; `.mp3` segue com ID3v2 (`ler_tags`). Validado nos 14 `.m4a` de `~/Music/MP3/Fernandinho (Ao Vivo no Mineirão)`: 14 importadas em Manter, 0 falhas, metadados lidos do `ilst` (artista/álbum/ano). 2 testes unitários MP4; clippy/fmt limpos.

## Importação de pasta de músicas, pasta padrão de import/export e deduplicação (ADR-0058, 2026-12-18)

**Status:** 🟢 **entregue e validada em A/B.** `kentron_ffi::acervo` + `id3::ler_tags`: pasta padrão `<raiz>/acervo`, dedup por sha256, modos `Manter` (padrão; só metadados), `Copiar` (duplica no acervo, avisa/confirma) e `Mover` (tira do lugar, avisa outros players, confirma); título/artista/álbum/ano/faixa do ID3 (mp3) e fallback nome/pasta-mãe; varredura recursiva mp3/m4a/flac/wav/ogg. `ImportarPastaPage` no onboarding e no “+” da Biblioteca; bindings FRB regerados; 23 chaves ARB. **A/B:** `~/Music/MP3` em Manter → 81 importadas/0 falhas; `~/Music/kentron-validacao-import/origem` em Copiar → 6 copiadas; `duplicadas` (outra pasta) → 1 nova + 2 repetidas; reimportar origem → 6 repetidas; Mover → 3 movidas, 0 restantes. **Provas:** 4 testes Rust de `acervo`, 3 testes Flutter da tela, `flutter analyze` limpo, `verificar_l10n` limpo. **Limites:** `.m4a` sem leitura de tags; `.xlsx` do export (313 linhas) e mapeamento coluna a coluna seguem fora; `Mover` é irreversível pelo app; acervo nomeia por hash; ação de exportação para o acervo ainda não existe. Detalhe no [insight](insights/2026-12-18-importacao-de-pasta-e-acervo.md).

## Editor de cifra: prévia no sistema de notação do Ajustes (2026-12-18)

**Status:** 🟢 **resíduo do editor fechado.** `EditorDeCifraPage` lê `carregarSistema()` quando `sistema` não é informado e passa o sistema à `CifraRenderizada` da prévia; parâmetro `sistema` fixa o valor nos testes; teste novo em Latino (`Dó`). `flutter analyze`/testes do editor verdes. **Limite:** o layout com o teclado no celular não foi medido em aparelho físico.

## Nylon nota a nota e bloco de resíduo/ataque no descritor (E-002, 2026-12-18)

**Status:** 🟡 **material de nylon extraído e tabelado; bloco de resíduo medido e não adotado no app (ganho nulo no grupo).** 2.076 notas de nylon de 30 fontes do lote local foram recortadas, nomeadas `nylon_<NOTA>_<seq>.wav` (D2–E5, 39 notas cromáticas) e tabeladas (2.076 linhas; `resumo_notas.tsv`) em material derivado arquivado fora do repositório; método e limites no [insight](insights/2026-12-18-notas-nylon-extraidas.md). No Rust: `residuo_da_nota`/`features_com_residuo_da_nota` (5 features sem MIDI; 55 no total) + exemplo `tabela_residuo`; teste sintético e clippy/fmt verdes. Retreino (6.059 notas/140 grupos; GroupKFold(5) por fonte/gravação, RF 80 árvores, peso classe×oitava): 50 features → 4-class 98,57% (138/140, aço 55/57, electric 30/30, nylon 30/30, piano 23/23) e binário 97,14% (piano 21/23, corda 115/117); 50+5 resíduo → os mesmos 98,57%/97,14% (nota 92,97→93,20%). Modelos ONNX atuais do app nas mesmas notas: 4-class 70,71% (nylon 1/30), binário 96,43%. Decisão: **não trocar os modelos/assets** enquanto o retreino não for validado nos arquivos originais; o bloco fica como diagnóstico reproduzível. **Limites:** pitch das notas extraídas é estimativa automática (YIN+gate harmônico); corpus do experimento é reconstruído (sem os 5 takes longos de guitarra e sem covers de piano > 8 MB); o OOF de nylon agrupa notas por fonte.

## Editor nativo de cifras (ADR-0057, fatias 1–3, 2026-12-18)

**Status:** 🟢 **entregue nos três lugares com um componente único.** `EditorDeCifraPage` (`editor_de_cifra.dart`): ChordPro canônico, prévia `CifraRenderizada`, validação pelo parser (`read_song`), erro de sintaxe bloqueia salvar sem apagar o texto, confirmação ao sair com alterações e escrita só por `salvarCifraTexto`/`digitada` (ADR-0040). **Fatia 1 (`77c04d2`):** menu da obra na Biblioteca (só com cifra) e ação no Leitor; recarrega e mostra o aviso/Voltar. **Fatia 2 (`89952a9`):** `estudo-editar-cifra` no AppBar do Estudo; `obraId` vem de `abrirEstudoDaObra`/importação; rota empilhada mantém o player vivo (não recria nem pausa) e, ao salvar, relê e reancora a cifra; sem `obraId` a ação não aparece. **Fatia 3 (`db3a83b`):** `corrigir-cifra` na pré-visualização da gerada da `AudioImportPage`; a `gerada` fica no histórico e a `digitada` vira a atual; sem obra salva não aparece. **Provas:** `flutter analyze` limpo; `ci-local` verde (**979 verdes/6 pulados**; 11 testes novos); `verificar_l10n` limpo; mutações (dirty guard, `_cifraLocal`, botão sem obra) reprovam. **Limites:** prévia em Common; teclado no celular não medido em aparelho; WYSIWYG/MusicXML/tablatura/colaboração/web fora de escopo pela ADR.

## Correção do registro do E-002: material das 36 tomadas não gravado; ADR-0057 aceita (2026-12-18)

**E-002:** a declaração anterior ("material das cordas gravado") foi corrigida a pedido do dono. Validação do disco: nenhum arquivo com o padrão do roteiro das 36 tomadas; o WAV mais recente é de 2026-12-13; o corpus existente é o anterior (lote-cordas-01 24, lote-cordas-02 4, violao_capturas 16, guitarra_capturas 35, piano_capturas 1, validacao-violaos 58, kentron-registros 30 WAV), já usado no baseline/descritor. O material das 36 tomadas volta a ser pendente (PENDING 122/124, ROADMAP, épico E-002); sem gravar, próximo passo é o bloco de resíduo/ataque no descritor. **ADR-0057:** aceita pelo dono em 2026-12-18 ("Aceito a ADR-0057"); arquivo e índice atualizados; implementação em 3 fatias.

## Onboarding de 3 telas e caminho único de importação de cifra (2026-12-18)

**Status:** 🟢 **entregue o primeiro uso real do produto vazio (ADR-0023).** `OnboardingPage` em `apps/kentron_app/lib/src/stage/onboarding_page.dart`: boas-vindas com escolha de notação (salva em `ajustes.json`, falha reverte e avisa), importar repertório (áudio → `AudioImportPage`; cifra de arquivo → helper único em `importar_cifra.dart`, extraído de `library_page.dart` e reusado pela Biblioteca, com id único e origem correta), agenda (abre `AgendaEditorPage` para evento novo) e licença (declaração persistida); "Pular" no passo 1 e "Entrar no app" gravam `onboarding_concluido` via `primeiro_uso.dart` (preserva as demais chaves; no web a gravação é no-op). `main.dart` usa `deveMostrarOnboarding` (`tela_inicial.dart`): só abre o onboarding quando não concluído **e** biblioteca vazia; biblioteca restaurada entra direto; falha ao listar não bloqueia. **Provas:** `onboarding_page_test.dart` (10 testes: fluxo completo com importação/criação de evento/licença, pular, notação com reversão, importe de cifra com id único, três idiomas, persistência preservando chaves, ausente/corrompido, decisão do primeiro uso); `flutter analyze` limpo; testes existentes de Biblioteca/Início/Ajustes/Prévia verdes; `verificar_l10n` limpo no diff. **Limites:** mock do onboarding segue na prévia até a F8.2; no web o onboarding se repete ao recarregar (sem FS); importador do export segue aberto. **E-002:** material das cordas declarado gravado pelo dono (2026-12-18) — PENDING/ROADMAP/épico corrigidos; o próximo passo é medição, não gravação.

## F4 e os três spikes dos papers (item 4, 2026-12-18)

**Status:** 🟡 **F4 sem trabalho não-bloqueado; três spikes com veredito medido/documentado.** **F4:** o que era implementável sem material novo está entregue (cores/extensões, grade/offset, golden Harmonix 26 e réguas); resta o golden gospel/worship anotado e a calibração probabilística da confiança, bloqueados pelo material do dono (revisão sábado 2026-12-19), sem código forçado. **LC-Beating:** bloqueado por pesos — `meteroad/LC-beating` MIT (commit `3351eee6`) sem releases/checkpoints, README source-only, inferência exige `torch.load` de um checkpoint de treino e datasets ausentes; não adotado. **LSCoT-ASR:** negativo no `whisper-cli` zero-shot (9 letras reconstruídas; WER médio sem prompt 0,096 · instrução 0,188 · estrutural `<CONTEXT>` 0,220 · placeholder vazio 0,380; 9/9 · 8/9 · 8/9 · 5/9 usáveis) — o prefixo estrutural depende do fine-tuning do paper, não de `--prompt`; ferramenta `tools/bench/medir_prompt_lscot.py`; não adotado. **MusicJudge:** seis dimensões adotadas no protocolo do próximo teste cego (skill `teste-cego-de-audio` + ficha em runbooks), sem código/pesos/dados. **Provas:** ROI/ruff do script novo; clone/README/LICENSE/licenças verificados; `verificar_refs`/`documentation` verdes; `ci-local` verde. Detalhe no [insight](insights/2026-12-18-item-4-f4-e-spikes-dos-tres-papers.md).

## Alinhamento de linhas: âncora de seção e classe densa no benchmark (item 3, 2026-12-18)

**Status:** 🟢 **a estrutura de seções passou a ser usada no alinhamento e a classe densa ganhou um caso que não depende de pausas; a fronteira de seção ficou no tempo certo.** `structure::segment` passou a gravar `t = i + 1` (o pico do Foote estava 1 s adiantado; troca em 10 s saía 9 s) e a F de fronteiras no Harmonix (26 locais) subiu de **0,35 para 0,38** (BPM 22/26, compasso 16/26/nível 26/26, batidas 0,32, downbeats 0,14 e grade intactos). Novo `ataques_densos_em_secao` no benchmark (4 linhas contínuas × 10 sílabas, 6/5/5/5 s, acorde por linha) e mecanismo em `lyrics::montar_linhas`: início de seção a ≤1,0 s de uma fronteira prevista vira âncora (monotônico, redistribuição das sílabas entre âncoras; fora de ±1 s não ancora). Placar: caso novo 0,50/0,75 → **0,00/0,00**; `duracao_desigual` 1,65/1,95 → 1,45/2,10 (trade-off de +0,15 s no máximo); `ataques_densos` máximo 0,46 → 0,36; os outros cinco casos inalterados. **Provas:** 2 testes em `alinhamento.rs`, `cargo test -p mir_engine` 322 verdes (3 ignorados), mutações (âncora desligada, `i` sem +1) reprovam, `ci-local` verde. **Limite:** *Teu Santo Nome* com marcas locais (~/Downloads) inalterado (2,8/6,7/18,1 s); gabarito confiável por música real continua dependendo de material do dono. Detalhe no [insight](insights/2026-12-18-alinhamento-de-linhas-ancora-de-secao.md).

## Régua de andamento/compasso com a GradeRitmica e emenda dos resíduos de R4 (item 2, 2026-12-18)

**Status:** 🟢 **a régua do Harmonix mede as duas leituras do ritmo e os resíduos de R4 ficaram declarados com número.** `tools/regua_estrutura.py` ganhou a leitura `grade` (BPM ±5%, compasso em batidas anotadas = numerador, margem/confiável) ao lado do legado (BPM ±4%, semínimas), com unidades declaradas, autoteste 45 e prova ciente da ausência/erro. Nas 26 faixas locais: legado BPM 22/26 (erros reais `0113/0399/0538` ×4:3 e `0868` ×2:3; `0116` é 2/4) e compasso 16/26 exatos/nível 26/26; grade **BPM 26/26**, compasso **23/26** (`0071`/`0751` 6×3/6×4, `0348` 3×4), confiável 17/26; F fronteiras 0,35, batidas 0,32, downbeats 0,14. Encaixe de fronteiras em downbeat/barra testado e recusado (0,348→0,355–0,360; teto de 0,35 é de dado). *Take Five* real: legado 4/4 margem 0,021 instável × grade **5/4** margem 0,093 (166,7 BPM, 224 compassos); polifônico 224 compassos/2130 notas (0 fora da grade, 252 cortadas, 401 baixa confiança) — o resíduo é o gate legado de notação e o gabarito de notas. Detalhe no [insight](insights/2026-12-18-regua-de-andamento-e-residuos-de-r4.md).

## Bancada de onset 8/8 + ataque 10%→90% único e por nota (item 1 da Pesquisa do motor, 2026-12-18)

**Status:** 🟢 **o critério de aceite da bancada de onset está coberto por gate e o ataque virou uma implementação só, com testes no sintético e nas capturas.** `onset_banco` passou a incluir `pad com release` (release não gera onset; tremolo 5 Hz/1,25 Hz zero; subida lenta no início; piano/pedal/percussão/silêncio) — **8/8**, gate do `ci-local`. Em `identidade`, `Nota::ataque_ms` virou `Option<f32>` e usa `ataque::Envelope` (10%→90% em envelope de 0,67 ms), com pico limitado ao próximo onset/1 s e 50 ms de pré-rolagem em `Envelope::ataque_ate`; a conta inline de 10 ms (que dava 0 ms em tudo) foi removida. **Medição nas capturas:** piano 9,3 ms (62/90), pad 0 medidas, tonewheel `longa` 28/167 ms (<200 ms) → 1b não alcançado nesses três; `take1` 115/436/517 ms (1b, número contaminado por tremolo/cauda); o sintético de 400 ms mede 320 ms → `TecladoSustentado` (1b alcançável pela função real). **Provas:** `cargo test -p mir_engine` 267 verdes (+ integração), `ataque_nas_capturas` e `ataque_de_amostras_reais` (ignorados) verdes, clippy/fmt limpos. **Limite:** o ataque de notas sobrepostas/tremolo é abstrato (`None` quando não há 10% limpo); a refutação do 1b por ataque nos três arquivos do critério segue de pé. Detalhe no [insight](insights/2026-12-18-bancada-de-onset-e-ataque.md).

## Início como painel — widgets da Biblioteca e da Agenda (ADR-0056, 2026-12-18)

**Status:** 🟢 **a Início mostra o acervo e os eventos quando existem, sem perder o estado vazio.** `HomePage` virou stateful e lê `listarBiblioteca`/`listarAgenda` (injetáveis); com acervo exibe a seção **Biblioteca** (contagem + até 3 obras com metadados e Abrir biblioteca) e com eventos a seção **Agenda** (contagem + até 2 eventos com data dd/MM, tipo, músicas, participantes e Abrir agenda); com dados a saudação compacta e Importar áudio vira botão secundário; sem dados o herói/cartão atuais ficam iguais (golden preservado; `tela_inicio_dados.png` novo). Falha de leitura é fail-loud por seção com motivo e **Tentar novamente**. **Provas:** `home_page_test.dart` (5), mutações (4ª obra no resumo, sem retry, herói no painel), retratos estáveis, `widget_test` verde, `flutter analyze` limpo, Flutter **958 verdes (6 pulados)**, `scripts/ci-local.sh` e `scripts/e2e-web.sh` verdes. **Limites:** resumo 3/2; releitura por abertura; no web sem `std::fs` os cartões de falha aparecem; `main()` mantém abrir a Biblioteca com acervo; físicos/LAN em N-4/D2. Detalhe na [ADR-0056](adr/0056-inicio-com-widgets-da-biblioteca-e-agenda.md) e no [insight](insights/2026-12-18-inicio-com-widgets-da-biblioteca-e-agenda.md).

## Importação em 5 etapas e desbloqueio do wasm/web (ADR-0054/0055, 2026-12-18)

**Status:** 🟢 **a importação vira fluxo de 5 etapas com travas e o web volta a compilar, abrir e passar o e2e.** (1) `AudioImportPage` em `PassosDeFluxo`: Arquivo → Separação → Letra → Cifra → Pronto, travas (`resumo`; stems+grupos; letra ou "Sem letra"; confirmação; Pronto com Estudo), Voltar preserva o estado, `emEtapas: false` para regressão dos 54 testes de conteúdo, +2 testes do fluxo e 3 mutações reprovando; retratos regerados. (2) Wasm: `ort` só em alvo não-wasm com stubs de abstenção em `identidade_descritor`/`stems_onnx`/`pitch_polifonico`; guardas `kIsWeb` nos ajustes; `build-web` gera `web/pkg` (1,8 MB); `scripts/e2e-web.sh` confere frescura do wasm e prova início, `?projecao=` e etapa 1 da importação em Chromium/Playwright com capturas não brancas (`falhas: []`). **Provas:** `flutter analyze` limpo, Flutter **953 verdes (5 pulados)**, `cargo test` nativo, `cargo +nightly check --target wasm32-unknown-unknown` sem avisos, `scripts/ci-local.sh` completo verde. **Limite aberto:** `wasm32-unknown-unknown` não tem `std::fs` (Biblioteca/leitor/gravação e clipboard fora do web até FS virtual/rota por URL) e paginação de Biblioteca/Agenda; ambos no PENDING. Detalhe nas [ADR-0054](adr/0054-importacao-em-cinco-etapas.md), [ADR-0055](adr/0055-wasm-web-sem-ort-e-sem-disco.md) e no [insight](insights/2026-12-18-importacao-em-etapas-e-wasm-web.md).

## Frentes abertas sem o dono — kit, ID3, substituto, glossário, N-14/N-15 e "para todos" (2026-12-18)

**Status:** 🟢 **seis frentes fechadas com provas; duas (etapas do import e e2e-web por wasm) e a pesquisa ficam registradas com o bloqueio medido.** Entregues: (1) kit visual nas seções do import/`SecaoMaterial`, cabeçalho+contagem na Biblioteca e remoção de `.toUpperCase()` no Estudo; (2) gravação de ID3 sob comando explícito (**ADR-0052**): `escrever_links`/`escreverLinksDoAudio` com validação de host, preservação de tags, temporário+rename, só `.mp3`, botão com escolha+confirmação no diálogo de links; (3) substituto na escala por música (`escala_da_agenda.dart`, `voz: Bia (substitui Ana)`, escala do evento intacta); (4) glossário no app (`glossario.dart`/`GlossarioPage`, asset cópia fiel, busca sem acento, Ajustes e dicionário→Voicing); (5) N-15 fechado para host novo (`nome_para_convite`) e N-14 estreitado (junções só entre visível; preenchimentos brancos fora do Cf recusados; residual declarado); (6) retomada com contagem pelo mesh (**ADR-0053**): `MensagemDeSessao.estado.contagem`, `retomarParaTodos(4)` 1 Hz, `aplicarRemoto` com contagem sem puxar Livre, `Count-in N` no leitor. **Provas:** `flutter analyze` limpo, Flutter **951 verdes (5 pulados)**, `cargo test -p kentron_ffi` (218) e `band_link` (34) verdes, `scripts/ci-local.sh` completo verde; testes novos/ajustados nas seis frentes e mutações (publicador sem contagem, `aplicarRemoto` ignorando contagem, botão chamando retomar local, host convidando com nome sujo). **GAP aberto:** `e2e-web.sh` — web blank page por `web/pkg` de 2026-11-20 que não casa com os bindings novos e `build-web` falha em `ort-sys ... wasm32-unknown-unknown`; próximo passo gatear `ort`/`band_link` no wasm. **Abertos:** importação em 5 etapas (~2.000 linhas/54 testes) e pesquisa do motor (bancada de onset, régua de estrutura, alinhamentos, R4 etc.); físicos/LAN em N-4/D2. Detalhe na [ADR-0052](adr/0052-escrever-id3-do-link-do-audio.md), [ADR-0053](adr/0053-retomada-com-contagem-pelo-mesh.md) e no [insight](insights/2026-12-18-frentes-abertas-sem-o-dono.md).

## ScorePage — loop A–B, contagem de um compasso e velocidade persistida (ADR-0051, 2026-12-18)

**Status:** 🟢 **a partitura agora tem loop A–B, conta um compasso antes de retomar e lembra a velocidade.** `ScorePage` ganhou `score-loop-a`/`score-loop-b`/`score-loop-clear` (`definirLoop` só com `b > a`, rótulo `Loop A-B: m:ss–m:ss`) e contagem visual (`score-contagem`, `batidasDaContagem`; dispara após busca pausada, fim ou loop válido pausado; play cancela) com intervalo `60000 / (bpmDaNotação × velocidade)` ms (a 0,5× o compasso conta em 60 BPM). `preferencias_da_partitura.dart` guarda `score_velocidade` (`0.5`/`0.75`/`1.0`) no `ajustes.json`, leitura tolerante e gravação preservando as demais chaves; `ScorePage.raiz` injetável, falha de gravação avisa (`scorePrefsSaveFailed`, pt/en/es) e mantém a escolha na sessão. **Provas:** `preferencias_da_partitura_test.dart` (3), `score_page_test.dart` (+5), mutações (contagem ignorando velocidade; sem contagem para loop; não grava; limpar sem `_aplicarLoop`; gravar só a chave) reprovam, E2E `score_plataforma_test.dart` estendido em Android 16 (API 36) e iOS 27.2 com áudio real (dispositivos encerrados), `flutter analyze` limpo, Flutter **932 verdes (5 pulados)** e `scripts/ci-local.sh` completo verde. **Limites:** contagem sem clique audível; só a velocidade persiste (loop/posição não); sem contagem na retomada de pausa comum; grade uniforme BPM × velocidade (não tempo expressivo da ADR-0042); físicos/LAN em N-4/D2. Detalhe na [ADR-0051](adr/0051-score-player-loop-contagem-velocidade.md) e no [insight](insights/2026-12-18-score-loop-contagem-velocidade.md).

## Dicionário de acordes com teclado (ADR-0050, 2026-12-18)

**Status:** 🟢 **o dicionário mostra o braço ou o teclado com as notas do motor.** `VisaoDoDicionario { braco, teclado }` em `ChordDictionaryPage`; controles compactos numa linha (`dicionario-visao`; `dicionario-afinacao` só no Violão); no Teclado cada cartão desenha `TecladoDoAcorde` (240×120), esconde a afinação, explica `dicionarioKeyboardNote` (pt/en/es + pt_PT) e não refaz a chamada ao motor; acorde com `motivo` mostra a abstenção nas duas visões, e sem notas no Teclado mostra `afinacaoAbstain`; o braço ganhou `dicionario-posicoes`. **Voicings** ficam declaradamente fora (o motor não entrega oitava/inversão/dobra). **Provas:** `chord_dictionary_page_test.dart` (5 ajustados + 2), mutações (sem ramo do Teclado; afinação visível no Teclado) reprovam, E2E `dicionario_plataforma_test.dart` com a ponte Rust real em Android 16 (API 36) e iOS 27.2 (capturas `dicionario-01-braco`/`dicionario-02-teclado`; dispositivos encerrados), `flutter analyze` limpo, Flutter **932 verdes (5 pulados)** e `scripts/ci-local.sh` completo verde. **Limites:** sem voicings nem prévia de áudio; a visão não persiste; físicos/LAN em N-4/D2. Detalhe na [ADR-0050](adr/0050-dicionario-de-acordes-com-teclado.md) e no [insight](insights/2026-12-18-dicionario-teclado.md).

## ScorePage como player — compasso ativo, cursor e auto-rolagem (ADR-0049, 2026-12-18)

**Status:** 🟢 **a partitura/tablatura toca junto com a gravação, acende o compasso e rola até ele.** `ScorePage` ganhou `PlayerEngine` injetável aberto após a notação carregar (ou a polifônica), com play/pause, busca, tempo e velocidade 0,5×/0,75×/1×; `score_renderer.dart` mapeia posição → `compassoEm`/`fracaoNoCompassoEm` (BPM semínima) e os dois painters desenham o fundo do compasso ativo e o cursor; `ScoreRenderer` auto-rola até o sistema do compasso ativo; o cabeçalho mantém metadados em rolagem horizontal e junta **Instrumento + Partitura polifônica (piano) + Partitura|Tablatura** numa linha com `FittedBox(scaleDown)` (`score-controles`). **Provas:** `score_page_test.dart` (+5: helpers; player/velocidade/busca; auto-rolagem em 12 compassos; erro de áudio; linha única do cabeçalho em 390×844), mutações (duração `/ 2`, sem `_agendarRolagem`, sem `definirVelocidade`) reprovam, E2E `score_plataforma_test.dart` com `JustAudioEngine` real e WAV em Android 16 (API 36) e iOS 27.2 com capturas `score-01-inicio`/`score-02-compasso-2` (dispositivos encerrados), `flutter analyze` limpo, Flutter **922 verdes (5 pulados)** e `scripts/ci-local.sh` completo verde. **Limites:** sem contagem/loop A–B na ScorePage; cursor segue a grade uniforme da notação (não o tempo expressivo da ADR-0042); BPM assumido semínima; velocidade não persiste; físicos/LAN em N-4/D2. Detalhe na [ADR-0049](adr/0049-score-player-compasso-cursor-autorolagem.md) e no [insight](insights/2026-12-18-score-player-compasso-cursor-autorolagem.md).

## Estudo guiado — preferências persistidas no ajustes.json (ADR-0048, 2026-12-18)

**Status:** 🟢 **visão, afinação, capotraste e palhetada sobrevivem a fechar o Estudo/app.** `preferencias_do_estudo.dart` guarda `estudo_visao` (`violao`/`teclado`/`oculto`), `estudo_afinacao` (id de `kAfinacoes`), `estudo_capotraste` (0–7) e `estudo_palhetada` (`down`/`alternate`/`syncopated`) no `ajustes.json`, preservando as outras chaves; leitura valida campo a campo (inválido/corrompido → padrão) e gravação falha alto. `StudyPage` ganhou `raiz` injetável, carrega no `initState`, repassa valores iniciais/callbacks a `EstudoGuiado`/`PalhetadaDoEstudo`; cada troca grava e, se falhar, mostra `SnackBar` (`studyPrefsSaveFailed`) mantendo a escolha na sessão. **Provas:** `preferencias_do_estudo_test.dart` (3), `study_page_test.dart` (+3: carrega DADGAD/capo 3/Alternado; muda e reabre preservando `idioma`; falha de gravação avisa), mutações (não grava/não lê/apaga outras chaves) reprovam, E2E em Android 16 (API 36) e iOS 27.2 com raiz temporária e conferência do `ajustes.json` no aparelho (dispositivos encerrados), `flutter analyze` limpo, Flutter **917 verdes (5 pulados)** e `scripts/ci-local.sh` completo verde. **Limites:** preferência global do Estudo (não por obra/seção); `syncopated` em compasso sem 3/4/6 cai no primeiro padrão na tela; valor inválido cai no padrão em silêncio; físicos/LAN em N-4/D2. Detalhe na [ADR-0048](adr/0048-estudo-guiado-preferencias-persistidas.md) e no [insight](insights/2026-12-18-estudo-guiado-preferencias-persistidas.md).

## Estudo guiado — controles de acordes compactos em seletores (ADR-0047, 2026-12-18)

**Status:** 🟢 **o bloco de acordes ocupa menos espaço no Estudo.** Visão (`estudo-visao`: Violão/Teclado/Ocultar), afinação (`estudo-afinacao`: E standard, E♭, Drop D, DADGAD) e capotraste (`estudo-capotraste`: **Não** e o **número do traste** `1`…`7`) viraram `DropdownButton` densos em **uma linha só** (`Row` com `Expanded` 3/6/3, `isExpanded`), com rótulos `studyDiagramView` ("Visualização") e `studyGuidedTuning` encurtado ("Afinação"). A linha não quebra em 390×844 (teste confere o mesmo `dy` dos três); em Teclado/Ocultar fica só Visualização com `Spacer`; Drop D/DADGAD continuam recarregando o dicionário pelo motor e afinação/capotraste somem em Teclado/Ocultar. **Provas:** `study_page_test.dart` ajustado para abrir os seletores e conferir Drop D 73,416 Hz/DADGAD 293,665 Hz, Teclado/Ocultar/Violão e ausência/volta dos seletores, mais teste novo em 390×844 (linha única e capotraste `Não`/`1`…`7`/`2`); `palhetada_do_estudo_test.dart` verde; E2E com a ponte Rust real em Android 16 (API 36) e iOS 27.2 com capturas regeneradas (`estudo-guiado-01`…`07`), dispositivos encerrados; `flutter analyze` limpo, Flutter **911 verdes (5 pulados)** e `scripts/ci-local.sh` completo verde. **Limites:** afinação/capotraste em dois toques, Drop D/DADGAD só no menu aberto e texto pode truncar em tela muito estreita; não é submenu nem persiste; teclado segue concert; `ChordDictionaryPage` inalterado; físicos/LAN em N-4/D2. Detalhe na [ADR-0047](adr/0047-estudo-guiado-controles-compactos.md) e no [insight](insights/2026-12-18-estudo-guiado-controles-compactos.md).

## Estudo guiado — palhetada no pulso e Drop D/DADGAD à vista (ADR-0046, 2026-12-18)

**Status:** 🟢 **as quatro afinações estão à vista no Violão e a palhetada acompanha o pulso do player.** `EstudoGuiado` trocou o dropdown de afinação por `ChoiceChip`s (`E standard`, `Meio tom abaixo (E♭)`, `Drop D`, `DADGAD / open`), recarregando o dicionário pelo motor; em Teclado/Ocultar a fileira some. Novo `PalhetadaDoEstudo` (em `palhetada_do_estudo.dart`) no cabeçalho fixo, visível com BPM: numerador de `{time}` (3/4/6) ou 4 pulsos com aviso explícito, grade de meios pulsos, padrões locais `down`/`alternate`/`syncopated` (só 3/4/6), golpe atual `floor(segundos × bpm_detectado/60 × 2) mod espaços`, aceso só enquanto `tocando` — sem som de palhetada nem detecção no áudio. **Provas:** `palhetada_do_estudo_test.dart` (5), `study_page_test.dart` (+1 e teste de afinação com Drop D 73,416 Hz / DADGAD 293,665 Hz), mutações (afinação ignorando o chip; palhetada acesa parada; sem `×2`) reprovam, E2E real em Android 16 (API 36) e iOS 27.2 com capturas `estudo-guiado-06-drop-d`/`07-dadgad` (dispositivos encerrados), `flutter analyze` limpo, Flutter **910 verdes (5 pulados)** e `scripts/ci-local.sh` completo verde. **Limites:** palhetada é guia visual sem som/detecção/persistência por obra/seção; sincopado só em 3/4/6 pulsos; destaque segue o stream de posição (~200 ms); afinações à vista são do Violão; `ChordDictionaryPage` segue só com afinação e braço; aparelhos físicos em N-4/D2. Detalhe na [ADR-0046](adr/0046-estudo-guiado-palhetada-e-afinacoes.md) e no [insight](insights/2026-12-18-estudo-guiado-palhetada-e-afinacoes.md).

## Estudo guiado — teclado e ocultar o desenho do acorde (ADR-0045, 2026-12-18)

**Status:** 🟢 **o bloco de acordes ganhou três visões: Violão, Teclado e Ocultar.** `EstudoGuiado` troca de visão por `ChoiceChip`s; o `TecladoDoAcorde` novo desenha uma oitava (C4–B4) com as classes de altura de `AcordeComPosicoes.notas` (fundamental em `secondary`, demais notas em `primary`; teclas pretas na grafia do motor) e lista as notas no cartão; o teclado recebe o **acorde escrito** (concert), esconde afinação/capotraste e explica isso em `studyKeyboardNote`. **Ocultar** esconde desenhos, seletores e progresso e preserva afinação/capotraste ao voltar ao violão. **Provas:** `teclado_do_acorde_test.dart` (3), `study_page_test.dart` (+1: capo 2 → teclado → oculto → braço, conferindo chamadas ao motor e ausência/presença dos seletores); mutações que fazem o teclado usar as formas do capo ou reaparecer o desenho em oculto reprovam os testes; `integration_test/estudo_guiado_plataforma_test.dart` passou com a ponte Rust real em Android 16 (API 36) e iOS 27.2 com capturas `estudo-guiado-04-teclado` e `05-oculto` (dispositivos encerrados); `flutter analyze` limpo, Flutter **904 verdes (5 pulados)** e `scripts/ci-local.sh` completo verde. **Limites:** teclado = classes de altura em uma oitava, não voicing/registro; afinação/capotraste só do violão e sem transpor cifra/áudio; visão não persiste; `ChordDictionaryPage` segue só com braço; aparelhos físicos em N-4/D2. A pedido do dono, o rótulo da visão passou de "Braço" para **Violão** (pt; "Viola" em pt_PT, "Acoustic guitar" em en, "Guitarra acústica" em es), com `studyKeyboardNote` e o teste de tela acompanhando. Detalhe na [ADR-0045](adr/0045-estudo-guiado-teclado-e-ocultar-desenho.md) e no [insight](insights/2026-12-18-estudo-guiado-teclado-e-ocultar.md).

## Estudo guiado — primeira fatia: acorde ativo, diagramas inline, auto-rolagem e contagem (ADR-0044, 2026-12-18)

**Status:** 🟢 **a primeira fatia do estudo guiado está no produto, provada por testes, mutações e E2E em emulador/simulador.** `StudyPage` fixa transporte + agora × depois no topo e rola o miolo; `estudo_guiado.dart` alinha os trechos do motor à cifra em marcha monotônica e acende só o acorde ativo via `CifraRenderizada(indiceAtivo/chavesDeLinha)` + `montarLinhaDeAcordes`; os diagramas vêm do `dicionarioDeAcordes` com seletor de afinação (`kAfinacoes`) e capotraste 0–7, que muda **só a forma** (`transporAcorde(acorde, -capo)` — o áudio não muda de tom); a auto-rolagem vertical segue a linha do acorde; e uma contagem de um compasso (numerador de `cifra.time`, ou 4 pulsos só para a chamada) precede a retomada após busca/loop, com clique apenas com o metrônomo ligado. **Provas:** unitários em `estudo_guiado_test.dart` (5) e `acordes_no_tempo_test.dart` (+1); widget em `study_page_test.dart` (+3) e `cifra_renderizada_test.dart` (+1); mutações que desligam capo, rolagem e contagem reprovam os testes correspondentes; `integration_test/estudo_guiado_plataforma_test.dart` com a ponte Rust real desenhou 4 diagramas, acendeu `G` e mostrou `forma Bb`/`forma F` em Android 16 (API 36) e iOS 27.2, com capturas `estudo-guiado-01-diagramas`, `02-acorde-ativo` e `03-capotraste`, dispositivos encerrados por `scripts/encerrar-dispositivos.sh`; `flutter analyze` limpo, Flutter **900 verdes (5 pulados)** e `scripts/ci-local.sh` completo verde. **Limites:** alinhamento compara o texto do acorde (cifra em forma de capotraste/grafia divergente não acende nem rola); capotraste não transpõe cifra nem áudio; o loop automático do `just_audio` não avisa a tela a cada volta (contagem só no play/retomada); sem acordes no relatório não há diagramas; aparelhos físicos seguem em N-4/D2. Detalhe na [ADR-0044](adr/0044-estudo-guiado-acorde-diagramas-rolagem-contagem.md) e no [insight](insights/2026-12-18-estudo-guiado-primeira-fatia.md).

## ADR-0043 segunda fatia: fixar/apagar e comparação visual do evento (2026-12-18)

**Status:** 🟢 **fechados os dois pontos que a primeira fatia da ADR-0043 deixou de fora.** `RevisaoDeEvento` tem `fixa` (aditivo no `.revs`, ausente = `false`), `limitar()` protege a fixa e a atual; `fixarRevisaoDoEvento`/`apagarRevisaoDoEvento` recusam apagar a em uso e a fixa, e soltar reaplica a poda. A `RevisoesDoEventoPage` ganhou menu **Usar esta / Comparar com o em uso / Fixar-Soltar / Apagar** (confirmação e motivo no item desabilitado); a comparação usa `linhasLegiveisDoEvento` e `ComparacaoDeRevisoesPage`, e "Usar esta" da comparação adota a versão. 4 chaves ARB novas em pt/en/es. **Provas:** `revisoes_do_evento_test.dart` (9 casos, incluindo fixar/soltar/apagar e poda com fixa) e `revisoes_do_evento_page_test.dart` (4 casos: lista/usar, fixar/soltar/apagar/recusas, fixa não apaga, comparar + usar); `flutter analyze`, ARBs/l10n, refs/ADR/docs e `scripts/ci-local.sh` verde (Flutter **890 verdes, 5 pulados**); a mutação que retira a recusa de apagar a fixa reprova o teste correspondente. **Limites:** aparelhos físicos/LAN (N-4/D2) e tamanho de histórico grande não medidos. Detalhe na ADR-0043, PENDING, CHANGELOG e insight.

## ADR-0043: o evento da agenda também tem histórico de revisões (2026-12-18)

**Status:** 🟢 **fechado o ponto 7 da ADR-0040 sob delegação do dono ("Ataque b"): o evento deixou de usar cópia `-minha`, comparação só por texto e "manter" só em memória.** `revisoes_do_evento.dart` + `evento_da_agenda.dart` guardam o histórico em `setlists/<id>.revs` (JSON canônico + sha256, origem `anterior`/`local`/`banda`, autor, data, pendência, atual; schema 1 e integridade conferida; limites 20/8/4 por autor, atual protegida). `AplicadorDeCifras` cria o histórico do evento novo, registra a versão da banda como pendente sem tocar o `<id>.json`, reproduz `igual` para repetida/decidida, `aguardaObras` sem as obras, aceita sozinha quando a opção está ligada e o pai declarado é a atual, e grava `usarDaBanda` sem cópia; `manterDaBanda` persiste a decisão no disco (sobrevive a fechar o app); edição local entra como revisão `local`; `enviarEvento` e a caixa levam `hash`/`pai` também para evento. Nova `RevisoesDoEventoPage` (aberta pelo botão de histórico no editor) lista as versões e tem **Usar esta**; a decisão do evento usa as mensagens de histórico (8 chaves novas em pt/en/es). Backup cataloga `setlists/*.revs` como agenda; `crypto ^3.0.8` é dependência direta do app. **Provas:** `revisoes_do_evento_test.dart` (7 testes: rev/sha256, arquivo/id, integridade, limites, pendente, aceitar sozinha, edição local) e `revisoes_do_evento_page_test.dart`; testes de decisão/sincronizador e backup atualizados; `backup.rs` com `.revs` no catálogo. **Mutação:** sem gravar o histórico no `manterDaBanda` do evento, o teste de sobrevivência a fechar o app reprova; restaurado, tudo verde (Flutter 885, 5 pulados; `ci-local` completo). **Limites:** fixar/apagar revisão de evento e comparação visual do evento ficam fora da fatia; históricos de eventos em aparelhos físicos/LAN e tamanho de biblioteca grande não medidos; `.revs` é ignorado por app antigo (que continua lendo o evento atual). Detalhe na [ADR-0043](adr/0043-historico-de-revisoes-do-evento.md), PENDING, CHANGELOG e insight.

## ADR-0040 (a), (d) e (g): decisão no histórico, reavaliação e validação em aparelhos virtuais (2026-12-18)

**Status:** 🟢 **a tela do histórico também decide; (d) mantido com razão registrada; telas novas e transporte provados em emulador Android 16 e simulador iOS 27.2.** Em (a), `RevisoesDaCifraPage` ganhou **Manter a minha** no menu da revisão pendente, chamando `manter_revisao_da_cifra`: a revisão deixa de esperar decisão sem trocar a em uso e continua no histórico; chaves `revisaoManterMinha`/`revisaoMantida` nos três ARBs, com testes de tela, de ponte (já existente) e E2E real. Em (d), reavaliado em 2026-12-18: mantido para qualquer par pareado porque a ADR-0039 (ponto 4) aceitou qualquer membro como remetente e a E-006/ADR-0038 ainda não definiu papel; a opção é do músico, desligada por padrão, só para atualização com pai na em uso, e a anterior fica no histórico; restringir quando a tabela existir segue anotado (N-26). Em (g), o novo `integration_test/revisoes_da_cifra_plataforma_test.dart` rodou com a ponte Rust real e disco temporário nos dois aparelhos virtuais e gerou as capturas `revisoes-01-lista`, `revisoes-02-menu-pendente` e `revisoes-03-mantida`; os **11/11** testes de plataforma passaram em cada (smoke, motor, sessão, links, agenda, estudo, multicast, memória iOS) e `mesh_duas_pontas` broadcast passou nos dois (p95 5,1 ms no Android e 2,5 ms no iOS); `scripts/encerrar-dispositivos.sh` confirmou `adb devices` e `simctl list devices booted` vazios. **Limites:** emulador/simulador não prova dois aparelhos físicos na LAN (N-4/D2); `mesh_broadcast_test` depende do probe da VM e não foi executado; a revisão visual pelo dono das capturas segue recomendada. Detalhe no [insight](insights/2026-12-18-adr-0040-a-d-g-emulador-simulador.md), PENDING, ADR-0040 e CHANGELOG.

## ADR-0040 (c)/N-27 fechado: cota de pendentes por autor no histórico de revisões (2026-12-17)

**Status:** 🟢 **um autor não ocupa mais o teto de oito pendentes.** `Historico::limitar_pendentes(limite, cota_por_autor)` aplica primeiro a **cota de 4 pendentes por autor** (`LIMITE_DE_PENDENTES_POR_AUTOR = 4`, metade de `LIMITE_DE_PENDENTES`) e depois o teto total; ao passar da cota saem as pendentes mais antigas **do autor**, preservando as de outros, a fixa e a em uso. `SongBundle::receber_da_banda` passa as duas constantes. **Prova:** testes novos `a_cota_por_autor_nao_deixa_um_par_expulsar_as_pendentes_dos_outros`, `a_cota_por_autor_poupa_a_fixa_e_a_em_uso` e o caso de teto total; a mutação que desliga a cota (`usize::MAX`) reprova o teste da cota; `cargo test -p notation_bundle` verde (89 testes de integração + unidade), clippy/fmt limpos. PENDING (c), ADR-0040 e ADR-INDEX atualizados.

## Pendências autônomas de 2026-12-17: ADR-0040 (h), N-17/N-19, gates e web

**Status:** 🟢 **quatro frentes fechadas com prova nos dois sentidos e validação completa.** (1) **ADR-0040 (h):** `save_bundle` grava um manifesto intermediário que ainda declara a revisão podada quando a gravação tira do histórico a revisão em uso; ordem revisions → intermediário → `song.cho` → manifesto final → limpeza. Testes de unidade de `bundle_store.rs` simulam os três cortes; a mutação que desliga o intermediário reprova os dois primeiros. (2) **N-17/N-19 (ADR-0039):** cota por autor na `CaixaDeCifras` (16 entradas e 128 KiB por padrão, um quarto do teto) e limpeza do que o músico removido/que saiu mandou, via pareamento, decisão do líder, tela e toda gravação durável do host; testes unitários e de ponta a ponta com a âncora real (`cifras_da_banda_test.dart`, `cifras_pela_ancora_test.dart`), com o autor local da âncora preservado na lista ativa. (3) **Gates:** `tools/verificar_licencas_dart.py` (com autoteste; 111 pacotes externos do app e 14 do `core_l10n`, todos permitidos) e `scripts/gate-apk-debug.sh` (APK debug arm64 construído) no `ci-local` e no `pre-push`, cujo gate `flutter` passa a cobrir `apps/`, `crates/` e `packages/core_l10n/`. (4) **Web:** `index.html` não pré-carrega mais `pkg/kentron_ffi.js` (o frb injeta uma vez; fim do `wasm_bindgen` declarado duas vezes); o build web voltou a compilar com `ponte_int64.dart` (`PlatformInt64` BigInt no web × int no nativo) e o `e2e-web` deixou de tolerar o erro (a página carrega sem erros; o passo de clipboard ainda usa coordenadas antigas). Validação: Flutter **873 verdes (5 pulados)**, `flutter analyze` limpo, `cargo test -p notation_bundle` verde, `flutter build web --release` verde. Seguem abertos os itens que dependem do dono e o custo de abrir biblioteca com histórico num celular. Detalhe no CHANGELOG e no PENDING.

## Reconciliação documental contra commits, código e quadro (2026-12-17)

**Status:** 🟢 **divergências encontradas e corrigidas; verificadores documentais verdes.** `AGENTS.md` atualizado para `0.1.0-alpha.1` (versão real nos três lugares). `PENDING` corrigido em: gate de versão/R1-D e skill `integrar-com-consumidor` (já fechados), régua de estrutura (áudio obtido/medido em 2026-12-17; números em A.1–A.4), validação de cifras (retratação 71,0/76,7/81,6%; 75,0% ao vivo; 57,2% estúdio), alpha/pareamento QR/autonomia do palco (fatias A–E, ADR-0039 e mesh entregues), contradição do bloco ADR-0040 (fechados (e)/(f)/fiação de (h); abertos (a)–(d),(g) e o restante de (h)), R4 partituras/polifonia (integrado em 2026-12-17; 212/868 testes; Take Five 224 compassos/2130 notas/401 baixa confiança) e notas de Holyrics/ADR-0033/Windows. `ROADMAP` alinhado em E-002, F7/F8, R2, identidade de instrumento, Take Five, geração automática e alpha (D1/D5 e linha 10). `ADR-INDEX` com ADR-0040 implementada e ADR-0042 com golden/abstenção/posição entregues; `E-006` com a leitura cifrada da fatia E. Quadro: `cline/1dce1` movida para Interrompido; entradas históricas superadas registradas. Detalhe no CHANGELOG e no quadro.

## Flake de porta UDP+TCP na âncora de teste: retry no par e 10/10 rodadas completas verdes (2026-12-17)

**Status:** 🟢 **resolvido o `Address already in use` e as rodadas completas voltaram a passar de forma consistente.** `AncoraDaBanda.abrir(porta: 0)` escolhia uma porta UDP efêmera e depois pedia a mesma para o TCP do pareamento; sob a suíte completa o TCP podia estar em TIME_WAIT/ocupado por outra ponta e o bind falhava. Agora, quando `porta == 0`, há até 10 tentativas de par UDP+TCP (fechando o UDP a cada colisão); `reaberturaDoCofre` só gira chaves na primeira tentativa; porta fixa segue sem retry e falha alto. **Prova:** antes, 2 de 3 rodadas completas falharam (`Address already in use`, `Connection reset/closed`); depois, **10/10** rodadas completas passaram com **868 testes (5 pulados)** e `flutter analyze` limpo. O `Connection reset/closed` não foi reproduzido com stack isolada; não reapareceu nas 10 rodadas após a correção e fica declarado como sintoma possivelmente ligado à mesma disputa de porta. Detalhe no PENDING e no CHANGELOG.

## Teste intermitente do relé: vigília do condutor derrubava o condutor recém-definido (2026-12-17)

**Status:** 🟢 **causa raiz reproduzida, corrigida e provada por teste determinístico.** Em `TransporteDoLider`, `definirCondutor` alterava o host antes de persistir/avisar; a vigília de 100 ms podia ver o condutor novo com o cronômetro de silêncio já acima de 500 ms e aplicar `falharCondutor` antes de `_sincronizarCondutor` enviar o aviso — os ouvintes ficavam sem condutor (3 falhas em 260 rodadas de estresse; `failImediato=1`). O teste determinístico novo `uma persistência lenta não faz a vigília derrubar o condutor recém-definido` (persistência atrasada 700 ms, condutor sem `ola`) reprova antes com `Actual: <null>` e passa depois; 150/150 rodadas de estresse passam com a correção. `_condutorEmTransicao`/`_persistirSemVigiarCondutor()` protegem `definirCondutor` e `removerMembro`; `_vigiarCondutor` ignora a transição e `_sincronizarCondutor` limpa a marca ao anunciar. Detalhe no [insight](insights/2026-12-17-vigilia-do-condutor-derruba-condutor-recem-definido.md).

## ADR-0040 (e) e (f) fechados: Ajustes hermético e pasta temporária imprevisível no Backup (2026-12-17)

**Status:** 🟢 **os testes de Ajustes não leem mais o `ajustes.json` do usuário e a conferência do Backup não usa mais pasta temporária previsível.** `AjustesPage` ganhou `raiz` injetável; acidentes, sistema de notação e aceite da banda usam a raiz (os testes de Ajustes e o retrato de tela passam uma pasta temporária), e os testes novos leem e gravam nela preservando as outras chaves. Os carregadores/gravadores dessas três preferências passaram a usar I/O síncrono para o widget test não depender do relógio falso. No Backup, `a_obra_abriria` troca o nome `kentron-confere-{pid}-{contador}` por 16 bytes aleatórios do sistema (`getrandom`, `kentron-confere-<hex>`; falha alto sem entropia), fechando N-28 com teste de não previsibilidade. `flutter analyze` limpo; `kentron_ffi` 212 testes (1 ignorado); Flutter 867 (5 pulados). **Seguem abertos** os itens (a)–(d), (g) e o restante de (h) do PENDING. **Parte de (h), fechada no mesmo dia:** a fiação de `gerarCifraDaGravacaoDaObra` ganhou teste hermético (`gerar_cifra_da_gravacao_test.dart`): sem gravação → `semGravacao`; gravação sem análise → `semAnalise`; gravação+análise → `salvarCifra` na raiz da biblioteca com o hash e o resumo certos. Os passos são injetáveis e o teste não toca ponte nem disco real. Segue aberto só o corte entre manifesto e `song.cho` quando a poda tira a revisão em uso e a prova da ordem de escrita contra corte.

## GAP fechado: `TransporteBroadcast` e `TransporteMulticast` reabrem o soquete UDP (2026-12-17)

**Status:** 🟢 **GAP de código fechado; testes reais no macOS e prova negativa por mutação.** Depois de um `send` inválido, o `RawDatagramSocket` do Dart dá `onError` + `onDone` e fica mudo. As duas classes agora ouvem os dois eventos e reabrem o soquete na mesma porta (nova tentativa a cada 1 s), como o `TransporteUnicast`; o broadcast esquece o destino que falhou e recalcula endereços de broadcast ao reabrir, e o multicast retoma a escuta. Testes novos em `apps/kentron_app/test/sessao_transporte_reabre_test.dart` (broadcast e multicast com soquetes reais); desligando `_reabrir` por classe, o teste dela reprova com `Actual: []`; restaurados, 40 testes da sessão passam e `flutter analyze` fica limpo. **Limite:** medido só no macOS; Android/iOS/Windows não medidos para este caminho. Detalhe na seção 8 do [insight](insights/2026-12-14-transporte-unicast-da-sessao-ao-vivo.md).

## R4 · Etapa 2: revalidação de cifras, ataque na confiança por nota, batida/barra e E2E (2026-12-17)

**Status:** 🟢 **cifras sem regressão material; notação polifônica revalidada ponta a ponta; confiança por nota por ataque (LOO AUC 0,825/skill +0,27); batida restante diagnosticada e experimentos rejeitados com número; E2E macOS/Android/iOS concluídos.** *Tudo é Teu* 71,0/76,7/81,6% básico (−0,1 pt), Hillsong ao vivo 75,0% idêntico, estúdio 57,2% no download webm→AAC (binário antigo igual). `Limiares::medido` ataque 0,70→**0,75** (F1 0,900/0,874/0,837/0,843 em A/B/C/D); `NotaPolifonica` com `ataque`/`pico`/`preenchimento`; `notas_baixa_confianca` por ataque <0,80; `calibrar_polifonia.py` LOO: ataque AUC 0,825/skill +0,273, amplitude 0,732/−0,024, união 0,900/+0,330 (usa duração, não publicada). Teste real da ponte com `nmp.onnx` + Take Five local passou em 15,35 s. `regua_grade.py --diagnostico-residual` (defasagem ±0,25 s) dá batida 0,768 (v2 0,715) sem realinhar ao detector; hipóteses de batida (busca ±3%, janela 12 s, faixa ±20%, mediana 5+rigidez 200) rejeitadas; âncoras de croma/blocos não separam 6 de 3|4/4|4. E2E: macOS e Android/iOS smoke+motor; builds e demais testes de plataforma registrados no quadro/insight. `mir_engine` **319** (2 ignorados), `kentron_ffi` **211** (1 ignorado), Flutter **861** (5 pulados), clippy/fmt/analyze/gates limpos. Detalhe no [insight](insights/2026-12-17-etapa-2-cifras-nota-batida-e-e2e.md).

## R4 · ADR-0042 aceita e F1–F3 implantadas: grade expressiva da cozinha, detector em tatum e abstenção (2026-12-16)

**Status:** 🟢 **F1–F3 implantadas e medidas em *Tudo é Teu* e Hillsong; golden set beat-a-tatum por performance entregue (26 faixas medidas; alinhado: batida F 0,60/downbeat 0,29/tatum 0,84; diagnóstico por defasagem residual 0,768 de batida); nível de tempo em 26/26 faixas (±5%) e 6 batidas na `GradeRitmica`; perfil clássico explicitado; `confianca` virou `forca_pulso` (AUC 0,668, skill Brier +0,04; LOO +0,063; calibração probabilística bloqueada até o golden gospel); notação segue no gate legado.** Aceite do dono: "ADR-0042 aceita".

**O que entrou no núcleo:** `compasso::grade_ritmica`/`GradeRitmica` (batidas por DP com período local variável, tatum 1/2, compasso/fase/margem, bumbo 30–120 Hz + caixa 150–450 Hz, stem `drums.wav` quando disponível, fallback harmônico) e CLI `mir <audio> --grade-ritmica [--json]`; `chords::detect_triades_expressivo` (Viterbi ~0,093 s com bônus diatônico, prior métrico suave downbeat > tempo 3 > tempos > tatum > fora da grade **só na troca**, prior de raiz do baixo com gate `midi<=55` e `tonalidade>=0,12`, permanência 0,8, limpeza por tatum que rejeita passagem/flicker e preserva acorde no tempo 3/`3&`); `ChordSegment.posicao_compasso`/`deslocamento_tatum` (expressão preservada, não quantizada); `aplicar_portao_harmonico` em solo/breakdown (energia 40–250 Hz < 0,18 da mediana por ≥0,20 s — cortou o `Bm` do solo de *Tudo é Teu* em 174,5–181,9 s); `PerfilRepertorio::{Popular(default), Classico}` e `--repertorio popular|classico`; relatório com `grade_ritmica` e resumo; `tools/bench/validar_cifras.py` com **tolerante(±0,3 s)**, linha de grade e distribuição push/on/late.

**Medido (binário release final; antes → depois):**

| referência | básico | centro | tolerante ±0,3 s | sequência |
|---|---:|---:|---:|---:|
| *Tudo é Teu* cifras.com.br | 70,2 → **71,1%** | 74,2 → **75,5%** | 78,2 → **78,7%** | 83,3 → 82,4% |
| *Tudo é Teu* CifraClub | 76,0 → **76,8%** | 81,7 → **83,0%** | — | 88,0 → 87,1% |
| *Tudo é Teu* bananacifras | 80,9 → **81,7%** | 86,6 → **87,9%** | 89,8 → **90,3%** | 91,3 → 90,3% |
| Hillsong estúdio | 57,8 → **58,1%** | 57,3 → **59,8%** | 67,8 → **69,2%** | 72,4 → **73,5%** |
| Hillsong ao vivo | 73,1 → **75,0%** | 79,0 → **80,9%** | 81,6 → **84,3%** | 82,0 → **85,1%** |

No ao vivo os coros 2–6 ficam em **83,6–90,9% de básico**; a grade de *Tudo é Teu* dá 76,0 BPM local, 4/4 fase 2, 324 batidas, 4/4; no Hillsong 152,0 BPM local, 4/4. Distribuição expressiva em *Tudo* (89 acordes): 33 push, 37 on, 19 late, mediana −0,09 tatum.

**F4 parcial — cores na camada avançada (2026-12-16):** `chords::extensoes` agora devolve, para tríades `Maior`/`Menor`, as cores (9ª=2, 11ª=5, 6ª=9, 7ª=10/11) com evidência sustentada a partir de `LIMIAR_COR_MIN=0,35` (`sobrevive` em `LIMIAR_EXTENSAO=0,50` ou se for o baixo); entre 7ª menor e maior fica só a mais sustentada, sem dois `+7`; o nome simplificado (`acorde`, `qualidade_simplificada`) continua a tríade e a cor vive na camada avançada (`extensoes`, já exibida em chips pelo app). Medido em *Tudo é Teu*: 48/89 acordes com ao menos uma cor (21 com uma sobrevivente); Hillsong ao vivo: 96/112 (56 com sobrevivente) — evidência densa no croma do mix, limite já registrado no GAP de extensão. Testes novos `a_cor_da_triade_exige_evidencia_e_nao_muda_a_triade` e `o_detector_expressivo_expoe_cor_sem_trocar_a_triade`; `mir_engine` **315** (2 ignorados), `kentron_ffi` **208** (1 ignorado), clippy/fmt limpos. **Exposição na ponte/UI (2026-12-16):** `GradeRitmicaResumo` e `ResumoAnalise.grade_ritmica` + `TrechoAcorde.posicao_compasso`/`deslocamento_tatum` no `bridge.rs`; bindings FRB 2.13.0 regerados; tela de importação ganhou o cartão **grade expressiva** (BPM local · compasso, com “grade fraca” quando `confiavel` é falso — critério de margem ≥ `MARGEM_MINIMA`; a tela antes comparava o escore cru de confiança com 0,10 e marcava toda grade real como fraca) e o modo avançado mostra a posição `@3&`/`@2`… e chip `antecipado/atrasado X tatum` quando `|offset| ≥ 0,25`; **abstenção explícita**: `Report.abstencoes` (`AbstencaoSegment`, trechos sem suporte harmônico no grave) exposta em `ResumoAnalise.abstencoes` e desenhada no modo avançado como “sem acorde (instrumental/solo)” com o intervalo; 5 chaves novas nos ARBs en/pt/es; testes de widget novo/atualizado; suíte Flutter **855 verdes (5 pulados)**; `mir_engine` **316** (2 ignorados), `kentron_ffi` **208** (1 ignorado). **Provas:** testes unitários novos em `compasso` (cozinha, aceleração local 100→140 BPM, silêncio, tempo 3/`3&`), `chords` (tempo 3/`3&`, passagem/flicker, cor na camada avançada) e `lib` (perfil padrão e portão harmônico, registrando abstenção); corrigido `structure::estimate_tempo` para áudio curto (lag maior que a curva, achado pelo teste de 0,18 s da ponte). **Limites declarados:** golden set ainda sem referência beat-a-tatum por performance, confiança da grade não é probabilidade (0,01–0,03), `Compasso` de notação segue pelo caminho legado; `Classico` é apenas fallback legado. Registro no [PENDING](PENDING.md), [ADR-0042](adr/0042-tempo-expressivo-e-repertorio-popular.md) (nota de execução) e [CHANGELOG](../CHANGELOG.md).


**Rodada 3 — nível, 6 batidas e confiança (2026-12-17):** `grade_ritmica` passou a testar razões racionais de nível (`1/2, 2/3, 3/4, 4/3, 3/2, 2`) com limiares assimétricos e total de acento capturado (lento só vence se capturar mais acento no total) e a exceção da oitava rápida; a curva local protegida não deixa a janela curta voltar ao harmônico. No golden o BPM mediano dentro de ±5% sobe de **23/26 para 26/26** (`0067` 83,4→166,7; `0113` 129,2→95,7; `0868` 92,3→136,0). **6 batidas** entram em `COMPASSOS_GRADE` com margem ≥0,06: `0362` (6|8) 3→6 e downbeat 0,32→**0,44**; `0276` (6|4) 3→6; `0091` (6|4) 4→6; trade-off declarado `0071` (3|4→6) e `0751` (4|4→6). Golden alinhado: batida 0,60/downbeat 0,29/tatum 0,84; o alinhamento de croma tem erro residual de fase ~0,1–0,2 s em `0113`/`0868` (diagnóstico com defasagem residual ótima de ±0,25 s: batida 0,715→**0,768**, sem realinhar ao detector). **Confiança:** o produto antigo `forca × margem` foi retratado (AUC 0,416; Brier 0,528×0,243, skill −1,17; ECE 0,528); `confianca` passou a ser `forca_pulso` — AUC **0,668**, Brier 0,234×0,243 (skill +0,04), ECE 0,126; LOO por faixa (Platt 1D) AUC 0,639, skill +0,063, ECE 0,113. `estabilidade_periodo` (AUC 0,665) não melhora Brier em LOO; `acordo_bpm_hint` não entra (mesmo estimador, pune correções de nível). Calibração probabilística segue bloqueada até o golden gospel (sábado). Provas: `mir_engine` **319** (2 ignorados), `kentron_ffi` **210** (1 ignorado), `regua_grade.py --autoteste` 17, `grade_ritmica_le_seis_oito_com_seis_batidas_por_compasso`. Detalhe no [insight](insights/2026-12-17-grade-nivel-seis-oito-confianca-e-partitura-polifonica.md).

## R4 · Notação polifônica na ponte/`ScorePage` e confiança por nota (2026-12-17)

**Status:** 🟢 **pontes, peso e tela entregues** (Basic Pitch + grade contínua); **confiança por amplitude medida** (discrimina, não é probabilidade calibrada); **gabarito de notas em performance real/mix e calibração seguem abertos**.

**O que entrou:** `notacao_polifonica_da_analise(base_dir, caminho, titulo) -> NotacaoResumo` em `crates/kentron_ffi/src/bridge.rs`, com `informacoes_peso_polifonico`/`instalar_peso_polifonico` (peso em `<biblioteca>/modelos/basic_pitch/nmp.onnx`, download oficial pinado com `.part`/sha256/tamanho e promoção atômica no Rust; a ponte confere o hash antes da inferência). `NotacaoResumo` ganhou `notas_baixa_confianca` e `polifonica`; bindings FRB 2.13.0 regenerados. `tools/bench/avaliar_confianca_grade.py` mede LOO por faixa dos sinais de confiança (v7): `forca_pulso` AUC 0,668/LOO skill +0,063; `estabilidade_periodo` 0,665/−0,022; `acordo_bpm_hint` 0,672/−0,002 (não usado — mesmo estimador do tempo, pune correções); margem/escore/AUC invertidas (0,335/0,301). `medir_polifonia --confianca`: amplitude discrimina TP×FP (AUC 0,836/0,814/0,935/0,662 em A/B/C/D), Brier skill +0,07/+0,12/+0,46/−0,15, ECE 0,140/0,145/0,226/0,189; filtro 0,5 não é universal (F1 D 0,804→0,703) — notas <0,5 são contadas/marcadas, não filtradas; gate de publicação = grade contínua confiável + ≥1 nota + densidade ≤10/s.

**App:** `ScorePage` ganhou **Partitura polifônica (piano)** (também quando o legado abstém), carregamento, abstenção legível, contador de baixa confiança e **Cifra e baixo**; `pesos_da_polifonia.dart` baixa/instala o peso; 6 chaves ARB novas nos três idiomas (`scorePolyphonicOpen/Loading/Unavailable/LowConfidence`, `scoreShowBassChart`); testes de widget, downloader e ponte real. **Auditoria:** `docs/audit/2026-12-17-polifonia-e-confianca.pdf` (0 crítico/alto/médio; caminho do peso fixo sob a biblioteca, hash como integridade). **Provas:** `kentron_ffi` **210** (1 ignorado), `mir_engine` **319** (2 ignorados), Flutter **861 verdes (5 pulados)** — 6 novos (3 de tela, 1 da ponte real, 2 do downloader) —, `flutter analyze` sem achados, clippy/fmt/ARB/l10n/refs/ADR/docs limpos. **Limites:** acurácia das notas no áudio real sem gabarito (só as 4 peças de amostras, F1 médio 0,83), tempo variável não escrito no MusicXML, *Take Five* real diagnóstico (224 compassos de 5/4, 2.450 notas, 704 baixa confiança), primeiro download exige rede.

## R4 · Tempo expressivo e repertório popular: pesquisa registrada e ADR-0042 proposta (2026-12-16)

**Status:** 🟡 **proposta registrada e documentada; nada implementado — aguarda aceite do dono.**

**O que entrou:** [ADR-0042](adr/0042-tempo-expressivo-e-repertorio-popular.md) (status **Proposto**) e a linha no [índice de ADRs](adr/ADR-INDEX.md) (próximo livre: ADR-0043); a pesquisa bibliográfica completa em [insight 2026-12-16 — tempo expressivo e repertório popular](insights/2026-12-16-tempo-expressivo-repertorio-popular-pesquisa.md); o item aberto no [PENDING](PENDING.md) e o desdobramento no [insight de validação](insights/2026-12-16-cifras-usadas-como-referencia-e-detector-de-triades.md).

**Contexto e decisão proposta:** depois de a validação de 2026-12-16 mostrar que 73–76% dos segundos errados são o acorde vizinho (fronteira/timing), o acerto por terços no Hillsong ao vivo cair 84,4→79,0→54,0%, e o solo instrumental receber `G`/`Bm` com confiança baixa, o dono definiu que o motor deve entender a variação humana (antecipação, tocar fora do click, acelerar/retardar, notas de passagem) sem perder compasso nem colocar acorde onde não há harmonia — no repertório popular/secular/gospel, separando clássico/erudito. A pesquisa sustenta: ataque/croma não é fronteira de acorde (HCDF recall 84%, precisão 53%; passagem/vizinhança em posição métrica fraca; fronteira+símbolo juntos em Yoshioka 2004/COCHONUT); beat-synchronous puro erra síncope no tempo 3/`3&` (Mauch 2010; Oudre 2011 −6/−7%; tatum/colcheia); a cozinha ancora o relógio e a harmonia é fallback (Goto & Muraoka 1998/2001; Drum-Aware Ensemble 2021; Beat Transformer 2022; Stark 2014; B-Keeper 2007); Robertson 2012 separa *expressive timing*, mudança de fase e mudança de tempo; microtiming de groove são dezenas de ms (Câmara 2020; Music Perception 2024; Nelias 2022) e distintos de tatum. A ADR propõe perfil popular como padrão; `GradeRitmica` (batida, tatum, curva local de tempo, fase de compasso) ancorada em percussão/banda grave e desacoplada dos cortes harmônicos; decodificador conjunto de fronteira+símbolo em tatum (duração em tatuns, prior métrico suave, rejeição de passagem/arpejo, gate de baixo); offset push/laid-back preservado; abstenção em solo/breakdown mantendo o compasso; e régua por performance em quatro eixos (identidade/LCS, fronteira beat-aware, continuidade de compasso, cobertura × confiança).

**Limites declarados:** nada implementado; a literatura cobre em boa parte clássico/pop anglo-americano, não gospel/live worship brasileiro; PLPDP ainda mede F1 ~0,49 em ASAP (tempo expressivo é difícil); HCDF tem precisão baixa; prior métrico rígido pode apagar síncope; baixo ainda erra registro/timbre em trecho denso; referências por performance exigem anotação trabalhosa. **Próximo:** aceite do dono e F1 (`GradeRitmica` + casos sintéticos de acorde no 3/`3&`, passagem, arpejo, push/lag, accelerando/ritardando, drums-off/free worship).

## R4 · Validação nos áudios dos links e múltiplas cifras: 169–182 s era solo; *Tudo é Teu* 70–81%, Hillsong 58% estúdio / 73% ao vivo (2026-12-16)

**Status:** 🟡 **validação reproduzível contra cifras e áudio dos links; restam erros medidos e trechos de arranjo/ASR declarados.**

**O "refrão perde notas" era um solo instrumental com letra alucinada pelo ASR.** O ASR do arquivo inteiro de *Tudo é Teu* inventava um refrão em 169,4–182,2 s; o ASR **isolado** em 166–186 s devolve `[Música]`, a energia de grave 40–250 Hz cai ~24× (0,107 → 0,0044) e o trecho é linha monofônica de solo. `refrao4` saiu da referência; o `Bm` do motor ali é a linha do solo. O mesmo padrão apareceu no Hillsong ao vivo: ASR do arquivo inteiro inventava refrão em 20–45 s, mas o ASR isolado só ouve introdução/“Take it out!”.

**Novo instrumento/referências:** `tools/bench/validar_cifras.py` aceita `--transpor N`/`transposicao_semitons` (cifra em forma de capotraste × tom do motor) e foi testado idêntico transpondo a referência. Em `tools/bench/referencias/`: `tudo_e_teu.json` (cifras.com.br, G), `tudo_e_teu_cifraclub.json` (`Am–C`), `tudo_e_teu_banana.json` (`Am–Am`), `hillsong_take_it_all_youtube_estudio.json` (YouTube `X2QXwm1zJ6g`, 197,3 s) e `hillsong_take_it_all_youtube_live_miami.json` (`pjt0t3MJ230`, 254,6 s), em B a partir da cifra `hillsong-music-australia` (a versão em G do `hillsong-united` é a mesma com capotraste 4: `G+4=B` etc.). Sem letra no repositório.

**Medido em *Tudo é Teu* (138,7 s sem o solo):** básico **46,0% → 70,2%** (cifras.com.br), centro 46,5% → **74,2%**, sequência 55,3% → **83,3%** (ponte 2 47→**100%**, ponte 1 35→90,9%, verso 1 50→100%); contra CifraClub **76,0% básico / 81,7% centro / 88,0% sequência**; contra bananacifras **80,9% / 86,6% / 91,3%**. O motor lê `Am` na última linha do refrão e o **baixo medido é A2 em 80,1–83,3 s**: as três cifras concordam em `G D Em C G D Am` e divergem só no último acorde; o áudio dá razão a CifraClub/bananacifras (Am), não ao `Em` do cifras.com.br.

**Medido no Hillsong *Take It All* (tom B; Krumhansl corr 0,89 estúdio / 0,79 ao vivo):** estúdio **57,8% básico / 57,3% centro / 72,4% sequência** (130,8 s); ao vivo **73,1% / 79,0% / 82,0%** (111,6 s). No ao vivo os coros 2–6 saem com **83,6–90,1% de básico**, centro 85,7–100% e sequência **93,3–100%** (`B F# G#m E B F# C#m`); versos 65–68% de básico (o motor acrescenta `D#m`/`A#m` no lugar de `B`/`G#m`/`E`), pontes 36,7–60,9% de básico (sequência 56–91%). Foram excluídos: coro 145,3–158,1 s do estúdio (arranjo segura **pedal de B** a ~122 Hz, divergente da cifra) e introdução 20–45 s do ao vivo (instrumental, ASR alucinado).

**Limites declarados:** confusão de relativa menor (`D#m`/`A#m` × `B`/`G#m`/`C#m`) no Hillsong e `Bm` extra em 66–68 s de *Tudo é Teu*; timing de referência aproximado (divisão igual da linha, erra 0,3–1,5 s); extensões/cores ficam fora do caminho de tom confiante (`acorde_avancado` = simples). **Provas:** teste `o_detector_de_triades_segue_a_harmonia_e_preserva_emprestimo`, fixture regenerada `C/G/Am/F`, `mir_engine` **305** (2 ignorados), clippy/fmt limpos; relatórios emitidos pelo binário release reconstruído. Detalhe no [insight](insights/2026-12-16-cifras-usadas-como-referencia-e-detector-de-triades.md).

## R4 · Referências de cifra e detector de tríades pelo tom: 45% → 66% básico, 54% → 79% sequência em *Tudo é Teu* — primeira medição (2026-12-16)

**O que entrou:** `tools/bench/validar_cifras.py` compara o JSON do motor com uma referência harmônica (sem letra) e mede `raiz`, `básico`, `centro`, `maioria` e `sequência` (LCS por seção); `tools/bench/referencias/tudo_e_teu.json` codifica a cifra de uso (`cifras.com.br`, tom G, links de CifraClub/bananacifras/Hillsong nos metadados) e `tudo_e_teu_cifraclub.json` a variante com `Am/C`. No motor, `chords::detect_triades` (24 tríades maiores/menores, bônus 0,10 da diatônica do tom, blocos ~0,10 s, Viterbi com permanência 0,8) é usado em `analyze` quando o tom é confiante (Krumhansl corr ≥ 0,72, margem ≥ 0,08); sem tom confiante ou sem energia cai no detector genérico. O `detect_com_melodia` continua no código/testes.

**Medido (151,5 s de referência, *Tudo é Teu*):** contra `cifras.com.br`, **básico 45,0% → 66,1%**, centro 45,6% → **69,8%**, maioria 53,8% → **69,8%**, sequência **54,3% → 79,4%**; ponte 2 **47,1% → 100%** (sequência idêntica `Am Em D C` ×2), ponte 1 35,3% → 90,9%, verso 1 50% → 100%, refrão 1/2/3 (sequência) 71/57/62% → 80/75/80%. Contra a variante `CifraClub`: **71,4% básico · 76,6% centro · 83,7% sequência** (refrão 93/88/93% de sequência); o áudio prediz `Am` em vários refrões, mostrando que `Em/C` × `Am/C` são referências divergentes.

**Limites declarados:** a seção esparsa de 169,4–182,2 s (grave cai ~20–50×, croma dominado por voz/guitarra → `G/Bm` vez de `G D Em C`) é o "refrão perde notas" que **continua aberto**; a referência tem tempos aproximados (divisão igual da linha por falta de letra/timing no repositório); o caminho por tom entrega só tríades (extensões/cores voltam depois sobre a raiz correta); o original Hillsong ainda não tem áudio/referência temporal codificada. Fixture dourada regenerada (`C/G/Am/F`, os blocos reais do sintético, em vez de `C/G/Am/F/Fm`). **Provas:** teste novo `o_detector_de_triades_segue_a_harmonia_e_preserva_emprestimo`; `mir_engine` **305** totais (2 ignorados), clippy/fmt limpos. Detalhe no [insight](insights/2026-12-16-cifras-usadas-como-referencia-e-detector-de-triades.md).

## R4 · Take Five real: primeira partitura polifônica (MusicXML) pela grade contínua (2026-12-16)

**Status:** 🟢 **o motor gera uma partitura de piano da gravação real** (diagnóstica) — 224 compassos de 5/4 em MusicXML; ainda **sem gabarito de notas do áudio real**, com limites declarados e fora da ponte/`ScorePage`.

**O que entrou:** `notacao::transcrever_polifonico(audio, titulo, modelo, limiares) -> TranscricaoPolifonica` e o CLI `mir <audio> --musicxml-polifonico [--modelo <caminho>] [--perfil medido|oficial]`. A peça nova é a **grade contínua → notação simbólica**: `GradeContinua::confiavel()` (compasso 2..=6, margem ≥ `MARGEM_MINIMA` e maioria dos blocos de 50 pulsos no compasso), `portao_polifonico` (grade confiável + ≥ 1 nota + densidade ≤ **10 notas/s**) e `montar_partitura_polifonica` — cada pulso rastreado vira semínima (4 ticks; 5/4 = 20 ticks por barra), o tempo é interpolado linearmente entre batidas consecutivas (acompanha o tempo variável), nota que atravessa a barra é cortada e contada, o BPM da partitura é o mediano da grade, `Instrumento::Piano` sem tablatura, `Partitura::validar()` + `musicxml::write` + round-trip pelo parser.

**Medido no Take Five real (`tmp/takefive/WmGFM0j-fus.wav`, 403,2 s, perfil medido):** **224 compassos de 5/4**, BPM mediano **166,7**, **2.450 notas** notadas de 2.450 detectadas (perfil oficial: 3.584), **0 fora da grade**, **271 cortadas** no compasso, **704 baixa confiança** (amplitude < 0,5 — contadas, não filtradas), margem da grade **0,157** e **17/23 blocos**; as 4 primeiras barras ficam vazias porque o áudio está em silêncio/ruído até ~9,8 s. MusicXML escrito com 224 medidas, `<time>5/4</time>`, `<divisions>4</divisions>`, 2.450 `<note>`. **Abstenção:** ruído branco/rosa e silêncio saem com erro; testes cobrem margem insuficiente, minoria de blocos, sem notas e densidade > 10/s (medido: silêncio/ruídos 0 notas; misturas reais 1,4–2,3 notas/s; Take Five 6,1 notas/s).

**Provas:** `mir_engine` **304** no total (2 ignorados), novos `transcricao_polifonica_mapeia_notas_na_grade_continua_5_4` (com round-trip MusicXML), `transcricao_polifonica_abstem_quando_grade_ou_notas_falham` e `grade_continua_abstem_sem_margem_ou_sem_maioria_de_blocos`; `clippy -D warnings`, `fmt`, `cargo check -p kentron_ffi` limpos.

**Limites declarados:** a acurácia das notas no áudio real **não** tem gabarito (só nos 4 gabaritos de amostras reais, F1 médio 0,83); o tempo variável **não** é escrito no MusicXML (vai o BPM mediano), notas cortadas não geram ligaduras e 704 notas são de baixa confiança; `notacao::transcrever` (cifra+baixo), `analisar` e `--musicxml` permanecem intactos; nada em FFI/`ScorePage`; o peso segue fora do app. **Próximo:** confrontar a partitura com referência/ouvido do dono, calibrar confiança por nota e decidir a integração na ponte/`ScorePage`.

## R4 · Basic Pitch: gabarito próprio e perfil medido (F1 médio 0,72 → 0,83) (2026-12-16)

**Status:** 🟡 **gabarito próprio e perfil medido entregues**; ainda falta o gate de abstenção/confiança e a integração na notação.

**Gabarito:** `tools/bench/polifonia.py` corta notas isoladas reais do WAV cromático do SampleTank (material do dono, local, fora do repo) e remonta quatro peças com partitura conhecida — **A** 5/4 a 120 BPM (28 notas), **B** 4/4 a 90 BPM (40), **C** 20 notas isoladas e **D** 5/4 a 100 BPM com acordes largos e ruído leve (51). O exemplo `medir_polifonia` (Rust) avalia a saída contra o gabarito JSON com o critério de transcrição do `mir_eval` (mesma altura e ataque a ≤ 50 ms, casamento guloso). **Medido (F1 / precisão):**

| gabarito | oficial (ataque 0,5, `melodia_trick`) | medido (ataque 0,7, sem `melodia_trick`) |
|---|---|---|
| A (5/4, 28 notas) | F1 0,750 · prec 0,614 | **F1 0,871** · prec **0,794** |
| B (4/4, 40 notas) | F1 0,667 · prec 0,506 | **F1 0,817** · prec **0,717** |
| C (20 notas isoladas) | F1 0,826 · prec 0,731 | F1 0,818 · prec 0,750 |
| D (5/4 + ruído, 51 notas) | F1 0,647 · prec 0,518 | **F1 0,804** · prec **0,768** |
| **média** | **0,722** | **0,828** |

A revocação fica em 0,84–0,96 no perfil medido (contra 0,86–0,98 do oficial); o ganho é sobretudo podar ataques fracos e oitavas falsas (na A, 8 dos 17 falsos positivos do oficial eram oitava). O perfil virou `Limiares::medido` (**default** de `decodificar`), `Limiares::oficial` preserva os defaults do Basic Pitch, e o CLI ganhou `--perfil medido|oficial` (default medido). No *Take Five* real: **2.450 eventos** (era 3.584 com o oficial), faixa MIDI **38–99** (D2–D#7; o oficial incluía MIDI 27–37 no trecho quieto inicial), ~11,2 s.

**Provas:** exemplo `medir_polifonia` com `--varre`/`--ataque`/`--quadro`/`--sem-melodia`; teste `perfil_medido_poda_ataque_fraco_que_o_oficial_aceita`; `mir_engine` com 9 testes em `pitch_polifonico` (o teste do modelo com senoide pura usa o perfil oficial, pois a ativação ali fica abaixo de 0,7); `clippy -D warnings` e `fmt` limpos.

**Limites declarados:** o gabarito é construído a partir de amostras reais encadeadas — **não é performance humana nem mix** —, as 4 peças são pequenas e da mesma biblioteca; em C o oficial ainda empata/ganha em F1; `melodia_trick=false` não foi testado em notas sem ataque explícito; **não há ainda gate de abstenção/confiança**; nada foi integrado em `notacao::transcrever`/MusicXML/GPIF/FFI/`ScorePage`. **Próximo:** mais material real, desenhar o gate de abstenção e então integrar as notas à notação com a grade contínua/piecewise.

## R4 · Take Five real, 3º sinal: grade contínua (beat tracker) sustenta o 5/4 (2026-12-16)

**Status:** 🟢 **o 5/4 do *Take Five* real agora tem grade de pulsos contínua com margem forte** — o caso ainda **não fecha** porque falta transformar a grade em partitura (MusicXML/GPIF) e medir o alinhamento por seção.

**O que faltava e o que entrou:** `medir_por_janela` media cada janela isolada numa grade fixa e a razão da banda grave só dava a razão 5; faltava acompanhar o **tempo variável** do solo batida a batida. Novo `compasso::rastrear_grade(&Audio) -> Option<GradeContinua>` (CLI `mir <audio> --grade-continua [--json]`): espectro próprio 2048/512 (≈86 quadros/s), fluxo espectral log da banda **30–200 Hz** com média móvel de 5, período de referência pelo pico de autocorrelação grave perto do BPM global, pulsos por **programação dinâmica estilo Ellis (2007)** (maximiza o fluxo menos `100·ln(d/p)²`, permitindo o período variar), acento médio por batida, melhor fase/escore para 2..=7 batidas, **guarda 5/4** (`MARGEM_MINIMA` contra o melhor outro em `COMPASSOS`) e voto por blocos de 50 pulsos. **Não altera `analisar`** (A.1–A.4 intactos).

**Medição no real (`tmp/takefive/WmGFM0j-fus.wav`, 403,2 s):** **1.123 pulsos**, BPM mediano **166,7**, período mediano **0,360 s** com faixa **0,313–0,406 s** (captura a aceleração/retardo do solo), **5/4** (fase 3) com escore **0,226** contra 7/4 0,087, 6/4 0,072, 3/4 0,069, 4/4 0,032 e 2/4 0,018 → **margem 0,157**; **~224 compassos completos**; votos por bloco de 50 pulsos: **5/4 17**, 7/4 4, 4/4 1, 6/4 1 (23 blocos); primeira batida 0,093 s, última 402,495 s. **Teste sintético:** `a_grade_continua_rastreia_pulsos_e_le_4_4_e_5_4` (4/4 e 5/4 a 120 BPM com acento de barra; BPM, vencedor, margem e maioria dos blocos). **Exploratório nos 26 do Harmonix (não é gate):** 4/4 em **20/21** (só `0868` lê 3 batidas, margem 0,008), 3/4 2/2, 6/8 lido 3 1/1, 6/4 lido 4/3 (0/2, os mesmos `0091`/`0276` em aberto).

**Provas:** `cargo test -p mir_engine` verde (**247** na biblioteca + integrações; **300** no total, 2 ignorados), clippy `-D warnings`, fmt e `cargo check -p kentron_ffi` limpos. **Limite e próximo:** `GradeContinua` é **diagnóstico** e ainda não publica grade em segundos nem alimenta o `Partitura`; falta a grade **piecewise/tempo curve** (mapear `batidas_s` + fase para compassos e notas em segundos), o alinhamento por seção e os 4/23 blocos que ainda não votam 5/4. O áudio segue local e fora do versionamento.

## R4 · Rastreador de pitch polifônico: spike do Basic Pitch ONNX declarado e medido (2026-12-16)

**Status:** 🟡 **spike entregue e isolado** — **ADR-0041 aceita pelo dono em 2026-12-16**; ainda **sem gabarito** de notas simultâneas e **fora** de `analisar`/notação/FFI.

**O que foi feito:** escolhido o modelo oficial da Spotify **Basic Pitch** (`nmp.onnx` do `spotify/basic-pitch`, ICASSP 2022) — **Apache-2.0**, **230.444 bytes**, sha256 `2c3c1d144bfa61ad236e92e169c13535c880469a12a047d4e73451f2c059a0ec`, commit pinado `dfb20ef559dff1792e11e022f3f0c7008c1dee6d` — por receber **áudio cru** mono a 22.050 Hz (janela de 43.844 amostras, sobreposição 30 quadros) e rodar no `ort` já existente. Entraram: entrada `basic_pitch_nmp_onnx` no `models/MANIFEST.toml`; seção de atribuição/licença em `THIRD_PARTY_NOTICES.md`; `scripts/baixar-peso-basic-pitch.sh` (`.part`, confere sha256 e tamanho, promove); módulo `crates/mir_engine/src/pitch_polifonico.rs` com `inferir`, `decodificar` (porta em Rust de `note_creation`: ataques inferidos por diferença de quadros, picos locais, recorte por tolerância de energia, `melodia_trick`) e `transcrever_polifonico`, com limiares oficiais (onset 0,5; frame 0,3; mínimo 11 quadros; `energy_tol 11`); CLI `mir <audio> --notas-polifonicas [--modelo <caminho>] [--json]`; e a **ADR-0041** (`docs/adr/0041-transcricao-polifonica-basic-pitch-onnx.md`, **aceita pelo dono em 2026-12-16**). No grafo ONNX, `StatefulPartitionedCall:1` é `note` (`conv2d_3`) e `:2` é `onset` (`conv2d_5`); `:0` (contorno/264 colunas) fica ignorado.

**Medido:** tríade sintética de Dó maior (C4-E4-G4) → notas 60/64/67; silêncio → 0 notas; nota de 8 quadros (< 11) descartada; duas notas seguidas na mesma altura separam no ataque; no ***Take Five* real** (403,2 s) → **3.584 eventos**, faixa MIDI **27–99** (D#1–D#7), **~11,9 s** de inferência + decodificação em CPU release (inclui reamostragem; ~2% do tempo real). **Provas:** `mir_engine` ganhou **8** testes no módulo (o teste do modelo roda quando o peso está presente; os demais usam ativações sintéticas) e o teste do MANIFEST confere sha256/URL/bytes; `clippy -D warnings`, fmt e `cargo check -p kentron_ffi` limpos.

**Limites declarados:** não há gabarito próprio de notas simultâneas/ataques — precisão/recordação **não** foram medidas e os 3.584 eventos podem conter oitavas/ecos; o decodificador é uma porta do oficial e precisa de regressão quando o peso mudar; nada foi ligado a `analisar`, `notacao::transcrever`, MusicXML/GPIF, ponte FFI ou `ScorePage`. **Próximo:** aceite do dono na ADR-0041, gabarito próprio (notas simultâneas/ataques com precisão/recordação), gate de abstenção/confiança, decisão de onde o peso mora no app e só então integração na notação — junto com a grade contínua do Take Five.

## R4 · Take Five real, 2º sinal: a razão de periodicidade da banda grave vota 5/4 (2026-12-16)

**Status:** 🔴 **caso ainda aberto** — mas o 5/4 do *Take Five* real ganhou evidência independente forte na banda grave.

**O achado medido:** o fluxo espectral log da banda **30–200 Hz** (onde o acompanhamento/baixo de um solo marca pulso e barra sem a figuração aguda da mão direita) tem pico de autocorrelação em pulso ~0,36 s e barra ~1,80 s no *Take Five* real; a razão barra ÷ pulso fica ~4,9–5,0 (5/4). No fluxo de banda larga a barra se perde entre harmônicos (0,35 × 4/5/6). Em `compasso::medir_por_janela`, `LeituraJanela` ganhou `batidas_por_razao`, `razao_banda`, `pulso_banda_s` e `barra_banda_s` (evidência separada; **não** altera `batidas_por_compasso` nem `analisar`). O CLI `--compasso-janela` imprime o placar das duas evidências (`combos` × `razão grave`) e cada janela.

**Medição no real (`tmp/takefive/WmGFM0j-fus.wav`, fora do versionamento):** janela 32 s/16 s → **5/4 em 17/19 válidas** (3/4 1, 4/4 1); 24 s/12 s → **5/4 em 18/24** (3/4 5, 4/4 1); 16 s/8 s → **5/4 em 29/40** (3/4 9, 4/4 2). Contra isso, os combos de acento/harmonia davam 5/4 11/26 (24 s) e 4/4 10/20 (32 s) — a divergência é o diagnóstico: o fluxo grave enxerga o ciclo 5, mas o combo global/por janela ainda não fecha um grid contínuo.

**Limite declarado (não virar decisão geral):** a mesma razão, testada em Python nos **26 do Harmonix**, acertou só **16/26** no global (12/20 nas frágeis), porque em 4/4 o pico de barra pode cair em 2×/3×/6× o pulso. Por isso a razão é **evidência diagnóstica**, não um classificador substituto; o motor global A.1–A.4 fica intacto. Ramo `opencode/r4-take-five-real-2`.

**Próximo:** usar as duas evidências (razão grave + acento/harmonia) com **continuidade de fase/tempo** para construir uma grade piecewise/beat tracker; só então a notação por seção; a parte polifônica depende do rastreador de pitch/ONNX. **Provas:** teste sintético `medir_por_janela_le_o_metro_local_de_4_4_e_de_5_4` cobre os campos novos; `mir_engine` 238 testes de unidade + integração; clippy/fmt limpos; CLI real medido.

## R4 · Take Five real: primeira medição e o metrômetro local por janelas (2026-12-16)

**Status:** 🔴 **caso Take Five real atacado e ainda NÃO fechado.** O áudio local de referência foi obtido em `tmp/takefive/WmGFM0j-fus.wav` (403,2 s, 44,1 kHz, estéreo, fora do versionamento) e o motor foi medido nele. O A.1–A.4 foi validado em 5/4 sintético; no real o resultado é **4/4 frágil**.

**Medição real (motor A.1–A.4):** `batidas_por_compasso=4`, `periodo_s=0,702 s`, `compasso_s=2,807 s`, `bpm=171,6`, `margem=0,021` (alternativas 4 (0,051), 3 (0,030), 6 (0,029)), `metrica_instavel=true` (6/17 blocos), `grade_confiavel=false`; `mir --musicxml`/`--atex` **abstêm** (exit 1). O diagnóstico medido: a autocorrelação global acha batida ~0,35 s e barra ~1,80 s (5×0,36), mas janelas de 12 s mostram pulso de **~157–182 BPM** e barra ~1,7–1,9 s — tempo variável de solo; o `refinar_grade` global busca só ±1%; a troca de meio tempo do A.4 dispara (cobertura base 0,139 < 0,65×0,280 do coarser) e leva a um `5/4` de barra 3,5 s (dois compassos reais) que a guarda de `MARGEM_MINIMA` descarta.

**Entregue:** `compasso::medir_por_janela(spectro, taxa, janela_s, passo_s)` em `crates/mir_engine/src/compasso.rs` — mede período/fase por janela em busca larga de −15% a +18% em torno do BPM global (`estimate_tempo`), maximizando a **média** de acentos (não a soma — somar puxava para o período mais curto), exigindo cobertura de ataque ≥ 0,5 e aplicando a guarda 5/4; expõe `LeituraJanela { inicio_s, fim_s, bpm, periodo_s, batidas_por_compasso, margem, escore }`. CLI `mir <audio> --compasso-janela <s> [--passo <s>]` (e `--json`). **Não altera `analisar`** (A.1–A.4 intactos). Teste sintético `medir_por_janela_le_o_metro_local_de_4_4_e_de_5_4` (4/4 e 5/4 a 120 BPM; janela curta rejeita). **Medição no Take Five real:** 16 s/8 s → **5/4 em 19/45** (2/4 4 · 3/4 10 · 4/4 12); 24 s/12 s → **5/4 11/26** (2/4 2 · 3/4 7 · 4/4 6); 32 s/16 s → **4/4 10/20** (5/4 5). O 5/4 é pluralidade em janelas curtas, mas não há consenso robusto — por isso o medidor é diagnóstico e **não** publica grade/partitura.

**Provas:** `cargo test -p mir_engine` = **238** na unidade + integração verdes (inclui o teste novo), `clippy -D warnings`, `fmt --check`; CLI real em `tmp/takefive/WmGFM0j-fus.wav` (`--compasso-janela 16/24/32`, `--musicxml` saindo em erro de abstenção). **Limite declarado:** o áudio não é versionado; o caso *Take Five* continua aberto até existir grade piecewise/tempo curve + acento/harmonia para solo, e a parte polifônica depende do rastreador de pitch/ONNX. A nota do take real está no [insight do Harmonix](insights/2026-12-09-harmonix-set-e-harmonyset.md) §20.

## R4 · C: a partitura/tablatura na `ScorePage` — ponte `notacao_da_analise` e renderer nativo (2026-12-16)

**Status:** 🟡 **A.1, A.2, A.3, A.4, B e C concluídos** na sequência de partituras/tablaturas do R4; fica aberta a pauta do **rastreador de pitch polifônico / peso ONNX** pedida pelo dono para redução completa (piano/melodia) e o spike alphaTab/OSMD não foi executado.

**O que foi entregue:** (1) **ponte**: `notacao_da_analise(caminho, titulo) -> NotacaoResumo` em `crates/kentron_ffi/src/bridge.rs`, com os DTOs `CompassoNotacao`, `EventoNotacao` e `NotaNotacao` (altura MIDI, nome, corda e traste); a função valida o arquivo, decodifica+analisa com o motor, chama `mir_engine::notacao::transcrever`, abstém com erro legível sem grade confiável e usa o nome do arquivo quando o título vem vazio; bindings regerados com `flutter_rust_bridge_codegen` 2.13.0. (2) **renderer nativo** em `apps/kentron_app/lib/src/stage/score_renderer.dart`: `ScoreStaffPainter` (pauta de fá com clave, fórmula de compasso, compassos numerados, acordes, notas com haste, linhas suplementares, `8vb`/`8va`) e `ScoreTabPainter` (linhas por corda, afinação, números de traste, acordes), com `ticksDaBarra` e `compassosPorSistema` na unidade do núcleo (`4` ticks por semínima). (3) **`ScorePage`** virou tela stateful: carrega a notação do caminho analisado (carregador injetável nos testes), mostra cabeçalho (título, tom, compasso, BPM, compassos, notas, instrumento), alterna **Partitura × Tablatura** quando há linha do baixo, mostra **abstenção** sem grade, aviso de sem eventos e os contadores de notas fora da afinação/da grade/cortadas; o `BassChart` da importação passa caminho e título ao abrir. (4) **l10n**: 15 chaves `score*` novas nos três ARBs; gate de l10n e `check_arb` verdes. (5) **auditoria de segurança**: `docs/audit/2026-12-16-notacao-e-scorepage.pdf` — 0 crítico/alto/médio; achado informativo N-1 (reanálise sem cache).

**Provas:** `flutter analyze` sem achados; `flutter test` **712 verdes, 5 pulados**, com **9 novos** (7 de tela em `score_page_test.dart` — render, alternância partitura/tab, abstenção, sem origem, sem linha do baixo, sem eventos, avisos — e 2 pela **ponte real** em `score_bridge_test.dart`, com WAV sintético 4/4 gerado no teste e erro em arquivo inexistente); `cargo test -p kentron_ffi` **176**, `cargo test -p mir_engine` **237** na unidade + integração, `notation_bundle` **222**; `clippy -D warnings`, `fmt --check`, `verificar_l10n.py`, `check_arb.py`, `verificar_refs.py` e `tools/auditoria_seguranca.py --entrega` verdes.

**Decisão e limites declarados:** o renderer é **nativo em Flutter (Canvas)** — não embarca alphaTab/OSMD/WebView; o spike S5 segue não executado e disponível como alternativa. A `ScorePage` **reanalisa** o áudio ao abrir (custo de CPU, sem cache; N-1). A notação continua **cifra com grade + linha do baixo monofônica**; a redução de piano/melodia e *Take Five* real dependem do rastreador polifônico/peso ONNX, registrado no PENDING como pauta própria (fora do C). Nada foi provado em aparelho físico nesta rodada; a ponte foi exercitada com o cdylib real no teste Dart. **Próximo:** o rastreador de pitch polifônico / peso ONNX declarado no PENDING (medir técnica e licença antes de integrar); permanecem `0091`/`0276` 6/4 e erros de BPM 4:3/3:2.

## R4 · B: da análise à notação — MusicXML, tablatura GPIF e a transcrição com abstenção (2026-12-15)

**Status:** 🟡 **A.1, A.2, A.3, A.4 e B concluídos** na sequência de partituras/tablaturas do R4; **C** (renderer S5 e `ScorePage`) segue aberto. O B fechava a lacuna de o `notation_bundle` só **ler** MusicXML/ATEX e o motor não gerar partitura/tablatura.

**O que foi entregue:** (1) em `crates/notation_bundle`: novo modelo `notacao::Partitura` (título, tom, fórmula de compasso, bpm, instrumento/afinação, compassos com eventos em **ticks de semicolcheia**, notas MIDI, corda/traste e acorde) com `validar()` de alta severidade (título, fórmula convencional, afinação ordenada, traste/corda que fecham o MIDI, evento que não passa do compasso, corda/traste juntos); `musicxml::write` gera `score-partwise` 4.0 (`divisions = 4`, key, time, tempo, `<harmony>` com raiz/alter/kind/baixo, notas com pitch/duração/type, forward/backup) e `atex::write` gera GPIF/ATEX com MasterBars, `Tuning/Pitches`, Beats e Notes `String/Fret/Pitch` (numeração GPIF, 1 = mais aguda); o parser MusicXML ganhou `measure_offset` para ordenar a harmonia através dos compassos — achado do round-trip do próprio escritor. (2) em `crates/mir_engine`: módulo `notacao`, com `transcrever(&Report, titulo)` que **só transcreve com `Compasso::grade_confiavel()`** — sem grade, devolve o motivo e o CLI sai com erro (provado no `0538_you`: margem 0,002, `metrica_instavel`, "sem grade confiável"); com grade, posiciona os acordes por `chords` e converte a `linha_baixo` em tablatura de contrabaixo de 4 cordas (E1–A1–D2–G2 = 28/33/38/43), escolhendo a posição de **menor traste** (`posicao_no_braco`), quantizando em ticks e contabilizando notas fora da afinação, fora da grade e cortadas no compasso. (3) CLI `mir <audio> --musicxml` e `--atex` (as duas juntas falham alto).

**Medição real (áudio local do Harmonix, sem embarcar):** `0362_crazygirl` (6/8 confiável) → **88 compassos, 101 acordes, 98 notas de baixo**, 1 fora da afinação, 7 cortadas no compasso, MusicXML e GPIF bem formados (validados com parser XML) e relidos pelo parser do `notation_bundle`; `0001_12step` (4/4) → **95 compassos, 66 acordes, 147 notas**, 0 fora da afinação, 2 cortadas. `0538_you` abstém (exit 1).

**Provas:** `cargo test -p notation_bundle` = **222** (novos `tests/notacao_tests.rs`: ida-e-volta MusicXML com acorde/baixo em barra, bemóis e sustenidos, escape de XML, GPIF com tablatura e leitura de volta, erros altos; validação do modelo em unidade), `cargo test -p mir_engine` = **237** na unidade + integração (novos `tests/notacao_tests.rs`: 4/4 sintético até MusicXML relido, 5/4 sintético com 20 ticks/barra, abstenção no silêncio), `clippy -D warnings`, `fmt --check` e `cargo check -p kentron_ffi` limpos. A ponte FFI não foi tocada (o C é quem expõe a notação à tela).

**Limite declarado:** a partitura gerada é uma **cifra com grade e linha do baixo**, não uma redução de piano/melodia — não há rastreador de pitch polifônico nem peso ONNX (peso a declarar); só entram compassos completos a partir de `inicio_s` (a cauda menor que um compasso e as notas fora da grade são contadas, não inventadas); o GPIF escrito é o que o parser ATEX do projeto lê e será validado contra o renderer no C. *Take Five* real segue sem arquivo local; `0091`/`0276` 6/4 e os erros de BPM 4:3/3:2 permanecem como estavam. **Próximo:** C — renderer S5 (alphaTab/OSMD) na `ScorePage`, ligando a ponte.

## R4 · A.4: o cinco (5/4) arbitra a oitava do tempo e a grade de tempo subdividida não decide a barra (2026-12-15)

**Status:** 🟡 **A.1, A.2, A.3 e A.4 concluídos** na sequência de partituras/tablaturas do R4; **B → C** seguem abertos. O A.4 tinha como alvo o **5/4** (*Take Five*, Kenny Banks Jr., piano puro) e o 5 falso residual.

**O que mudou em `crates/mir_engine/src/compasso.rs`:** (1) **arbitragem de oitava do cinco** — a arbitragem que o A.3 fez para o ternário virou `matches!(melhor, 3 | 5)`: o 5/4 testa as três oitavas do semínima (metade/igual/dobro) com a barra na faixa plausível e fica com a que explica mais, mantendo o empate para a barra menor; (2) **filtro de cobertura de ataque (`com_ataque_grid`)** — só concorre à arbitragem a grade em que pelo menos 75% das batidas têm ataque do melhor candidato; sem ele, a grade de 0,25 s (metade do pulso) do 5/4 sintético entrava por barra menor e derrubava a margem do 5/4 de harmonia pura para negativa (uma subdivisão com batidas vazias não é pulso); (3) **grade de tempo subdividida** — se a grade do `tempo` é uma subdivisão (cobertura de ataque < 65% da grade uma oitava mais grossa), a unidade passa a ser a grade mais grossa: ex.: 5/4 com `tempo.bpm` declarado no dobro (240) tem p0 = 0,25 s contra o pulso real de 0,5 s. A `regra` diz agora `unidade do compasso arbitrada entre oitavas` (não apenas ternário).

**Provas:** teste novo `o_cinco_por_quatro_arbitra_a_oitava_do_tempo_e_le_os_grupos` — 5/4 a 120 BPM com tempo declarado em 60 e em 240 lê 5 batidas e barra ~2,5 s; as duas subdivisões aditivas (bumbo no 1, caixa no 4 ou no 3) seguem 5/4; o teste existente `o_motor_le_cinco_por_quatro_pela_harmonia` (harmonia sozinha, margem ≥ `MARGEM_MINIMA`) segue verde. `cargo test -p mir_engine` verde (**235** na unidade + integração e fixture dourada), `cargo clippy -q -p mir_engine --all-targets -- -D warnings`, `cargo fmt --check` e `cargo check -p kentron_ffi` limpos. **Não regrede:** a régua regerada nas 26 faixas cortadas à duração anotada ficou idêntica ao A.3 (BPM 22/26 · compasso 16/26 exatos, nível 26/26 · ambiguidade 11 · barra 1× 14/26 · F fronteiras 0,35 · F batidas 0,32 · F downbeats 0,14 · sugestão de nome 14/26) e nenhuma faixa lê 5; *Our Film* segue 3 batidas, barra 1,08 s, margem 0,010, `metrica_instavel=true`.

**Limite declarado:** *Take Five* não está no material local — o A.4 foi validado em 5/4 sintético (harmonia pura e bateria aditiva); a medição da faixa real fica pendente de ter o arquivo. Permanecem abertos `0091`/`0276` (6/4 em mesmo nível/ambiguidade 4/6), os erros de BPM 4:3/3:2 (`0113/0116/0538/0868`), **B** (transcrição/tablatura/partitura; o `notation_bundle` só lê MusicXML/ATEX) e **C** (renderer S5).

## R4 · A.3: o ternário na oitava certa, 6/8 × 3/4, e a métrica instável dos alternados (2026-12-15)

**Status:** 🟡 **A.1, A.2 e A.3 concluídos** na sequência de partituras/tablaturas do R4; **A.4 → B → C** seguem abertos. O A.3 tinha três alvos medidos no Harmonix: `0362_crazygirl` (6/8) e `0067_deep` (3/4) liam a **barra na oitava** (0,5× e 1,98×) e o caso de aceite *Our Film* (alternados) precisava de uma resposta explícita para mudança de fórmula.

**O que mudou em `crates/mir_engine/src/compasso.rs`:** (1) **arbitragem de oitava do ternário** — quando a leitura é de 3 tempos, o motor testa as três oitavas do semínima (metade/igual/dobro) com a barra na faixa plausível (`0,85–3,60 s`) e fica com a que explica mais o contraste; se uma barra menor empata dentro de `MARGEM_MINIMA`, fica a menor (evita ler 3/4 como um 6/4 de dois compassos, mas deixa o 6/8 de seis subdivisões vencer quando a barra de 6 explica claramente mais). Resultado: `0362` vira **3 batidas, barra 2,38 s (1×), 6/8** e `0067` vira **3 batidas, barra 1,08 s (1×), 3/4**; `0071` permanece 3/4 e ~1×. (2) **reconciliação**: a leitura do envelope (barra refinada no A.2/arbitragem no A.3) não é mais sobrescrita pela percussão; a relação bumbo×caixa entra como evidência no texto (`fonte = envelope+percussão`). O reconciliador antigo sobrescrevia **19 das 26** leituras com barra fora da anotada e nomes como `4/4` em 3/4; a sugestão de nome do envelope/leitura sobe de **6/26 para 14/26** acertos de nome (não é decisão: segue marcada `(sugestão)` com alternativas). (3) **alternados**: novo campo `Compasso::metrica_instavel` divide a grade em blocos de 8 compassos e marca quando outro compasso vence com evidência forte (`≥0,15` e mais de `0,15` acima do global do bloco) em pelo menos 1/3 dos blocos (e ao menos 2); com isso `grade_confiavel()` é falso e a `regra` diz quantos blocos discordam. *Our Film* (ao vivo, medido no arquivo local `tmp/anth/live16.wav`, fora do repositório) fica **3 batidas, margem 0,010, `metrica_instavel=true` (23/40 blocos), sem grade** — o motor sabe que não sabe num material que modula metro. Nos 26 do Harmonix o campo só sobe em `0538` e `0651`, ambos já frágeis por margem.

**Placar A.3 (26 faixas cortadas à duração anotada):** BPM 22/26 · compasso **16/26 exatos, nível 26/26** · ambiguidade declarada em **11** (era 12) · barra em 1× **14/26** (era 12) · F fronteiras **0,35** · F batidas **0,32** · F downbeats **0,14** · sugestão de nome **14/26** (era 6). Permanecem **mesmo nível com ambiguidade**: `0091`/`0276` 6/4 (amb 4/6), `0113/0116/0538` e os 4/4→2/4 (amb 4); os erros de BPM 4:3/3:2 (`0113/0116/0538/0868`) são a pauta própria.

**Provas:** `cargo test -p mir_engine` verde (**234** testes na unidade — os dois sintéticos antes ignorados, 3/4 e compasso fantasma, agora passam a rodar —, mais integração e fixture dourada da cifra), `cargo clippy -q -p mir_engine --all-targets -- -D warnings`, `cargo fmt --check` e `cargo check -p kentron_ffi` limpos. Testes novos: `a_oitava_do_ternario_arbitra_3_4_e_6_8` (3/4 com tempo na metade e 6/8 com o tempo na colcheia), `a_percussao_nao_sobrescreve_a_leitura_do_envelope` e `compassos_alternados_nao_ganham_grade_unica` (4/4 estável × blocos 4/4↔5/4). A régua cortada foi regerada em 26/26 (`scripts/medir-harmonix.sh --saida /tmp/harmonix-rel-a3b`) e o detalhamento está no [insight do Harmonix](insights/2026-12-09-harmonix-set-e-harmonyset.md).

**Limite declarado:** *Our Film* é o único caso de alternado real e foi medido no arquivo local (não versionado); o detector marca 23/40 blocos nele e nenhum dos 26 regulares com margem alta; `0091/0276` 6/4 continuam em ambiguidade de nível (a decisão entre 3 e 6 não é forçada); a métrica de F batidas/downbeats segue o piso declarado no A.2 (offset residual de início e duas faixas mais curtas que o anotado). **Aberto:** A.4 (5/4/*Take Five*), B (transcrição/tablatura/partitura; o `notation_bundle` só lê MusicXML/ATEX) e C (renderer S5).

## Versionamento de cifras, fatias 4 e 5: a banda decide pela ascendência e o Backup devolve a biblioteca (2026-12-15)

**Status:** 🟢 as duas últimas fatias da [ADR-0040](adr/0040-versionamento-de-cifras-por-revisao.md) estão feitas e **a ADR fecha**. **Banda:** o envio de uma obra leva o `hash` da revisão e o do `pai`; quem recebe **põe a revisão no histórico** (origem `banda`, autor = a chave autenticada do par, pendente) e diz de onde ela parte: já tinha, atualização da minha ou outro caminho. **A em uso não muda por receber**; **Usar a da banda** a move (a do músico fica no histórico, **sem a cópia `<id>-minha`**) e **Manter a minha** grava a decisão, que sobrevive a fechar o app. A oferta de enviar à banda acompanha a cifra que o músico torna a em uso (inclusive a gerada). Em Ajustes, a opção **aceitar sozinha a atualização da banda** (**desligada** por padrão). **Backup:** restaurar **recria o `library.json`** e **confere cada obra do `.zip` antes de escrever** (a que o núcleo não abriria não é escrita e é dita); a tela diz isso antes e depois. Fecha N-22, N-23 e N-24 da auditoria da fatia 2.

**Provas:** núcleo 87 testes de revisão; `kentron_ffi` **208** testes (**17** na recepção da banda); app **853** verdes e 5 pulados (os mesmos opt-in de retrato), com **22** testes com a ponte de verdade e **6** sobre o transporte cifrado (a atualização chega com a chave de quem mandou, nos dois sentidos). **Mutações, todas pegas por asserção:** **51** (núcleo e ponte), **78** (app) e **26** (Backup). A bateria reprovou a primeira versão dos testes (seis escaparam no Rust, três eram equivalentes e saíram com a razão escrita; treze no app, todas com teste novo) e as três foram rodadas de novo, inteiras. `cargo clippy -D warnings`, `flutter analyze`, `verificar_l10n`, `check_arb`, `verificar_refs` e a auditoria de segurança limpos. [Relatório de auditoria](audit/2026-12-15-a-banda-pela-ascendencia-e-o-backup.pdf): nenhum achado crítico, alto ou médio; uma baixa (N-26) e duas informativas (N-27, N-28) em aberto.

**Corrigido no caminho:** (1) a obra de antes do histórico que recebe o mesmo texto que já tem devolvia "já tinha" **sem estar em uso** (N-25); (2) `salvarIdioma` apagava as outras chaves do `ajustes.json`, inclusive a opção nova; (3) os escritores comuns aceitavam a origem `banda` vinda da tela (N-24).

**Limites declarados:** o evento segue com a comparação por texto e a cópia `-minha` (ponto 7, fora da ADR); teto de oito pendentes por obra; classe dinâmica (uma atualização vira "outro caminho" se a em uso mudar); aparelho antigo que manda sem hash cai em "outro caminho"; **nenhum aparelho físico**, e a opção de aceitar sozinha é provada por injeção (o arquivo real, só pelo auxiliar); onze chaves de l10n **sem revisão nativa**. O que sobra está no [PENDING](PENDING.md).

## Versionamento de cifras, fatia 3: as telas (2026-12-15)

**Status:** 🟢 a fatia 3 da [ADR-0040](adr/0040-versionamento-de-cifras-por-revisao.md) está feita em `apps/kentron_app` e `packages/core_l10n`, sem tocar em Rust nem regerar binding. O músico passa a ver o **histórico da cifra** (no menu da obra, da revisão mais nova para a mais velha, com origem, quem e quando; **usar, comparar com a em uso, fixar e apagar**, com confirmação e **nunca** a revisão em uso nem a fixada), o **aviso ao gravar** (colar sobre uma obra que existe diz que a cifra **foi trocada** e dá **Voltar** por 10 segundos; a repetida diz que **a cifra já é a que a obra usa**; a **gerada** que ficou ao lado oferece **Usar a gerada**, também na tela de importar áudio) e o **comparar** linha a linha. Isto responde "existe a possibilidade de remover versões?": sim, uma a uma, e nunca a que está em uso.

**O que a ADR não decidia e a fatia decidiu** (em "Estado da implementação" da ADR, o dono pode reabrir): o aviso nasce do resultado do escritor numa tabela só, cuja **ordem** é regra (uma repetida que também trocou a em uso é "trocada"); o "Voltar" e o "Usar a gerada" só movem o ponteiro "em uso" e **falham em voz alta** se a revisão deixou de existir; **colar sobre obra que existe não oferece à banda** (a oferta acompanhar a atual é a fatia 4); o histórico só aparece em obra com cifra; a comparação tem **teto** de 4 000 000 de células e, acima dele, não alinha.

**Provas:** 66 testes de Flutter novos (lógica pura da comparação, tabela do aviso, barra com o toque, tela do histórico, biblioteca, importação de áudio) e **um com a ponte de verdade** (gravar duas vezes pelo núcleo, listar, comparar, usar e apagar pela tela e conferir o que o núcleo devolve depois); suíte do app **769 verdes, 5 pulados** (os `telas_retrato_test.dart`, que só rodam com a opção ligada); `flutter analyze` limpo; `verificar_l10n --tudo` e `check_arb` verdes; **71 mutações pegas por asserção** (`tools/mutacoes_telas_da_cifra.py`), e verde depois de restaurar. Sem superfície nova na ponte: a auditoria de segurança da fatia 2 continua a vigente.

**Limites declarados:** `gerarCifraDaGravacaoDaObra` (as três chamadas reais à ponte) não tem teste hermético; a **aparência** não tem teste e **nenhuma tela foi aberta num aparelho**; as **40 chaves novas de tradução não foram revisadas por um nativo** (entram no item de revisão de traduções do `docs/PENDING.md`); o relógio de 10 segundos da barra não é esperado por teste. Faltam a **banda** (fatia 4) e o **Backup** (fatia 5).

## Versionamento de cifras, fatia 2: a ponte e os escritores, e o Backup que deixava a biblioteca sem abrir (2026-12-15)

**Status:** 🟢 a fatia 2 da [ADR-0040](adr/0040-versionamento-de-cifras-por-revisao.md) está feita em `crates/kentron_ffi` (módulo novo `revisoes.rs`, `bridge.rs`, `backup.rs`) e no núcleo no que ela exigiu; no app só mudou a **origem** que as telas passam ao escritor. Os cinco escritores de cifra (colar e importar, o texto do editor, o MusicXML, a cifra da análise e o ajuste da obra) passam a gravar pela operação única e devolvem o que a tela precisa (se a cifra ficou em uso, qual era a anterior para o "voltar em um toque", se a obra já tinha cifra), e cinco funções novas listam, leem, voltam, fixam e apagam revisões. **As telas, a banda e as traduções não foram tocadas:** o músico vê o que via; o que muda é o que o disco guarda (colar sobre uma obra que existe deixa de perder a cifra anterior).

**O que a ADR não decidia e a fatia decidiu** (em "Estado da implementação" da ADR, o dono pode reabrir): a primeira cifra de uma obra é a primeira revisão, com a origem verdadeira; a gerada só assume onde não há trabalho do músico; **ajustar só os dados da obra (artista, links, tom da ficha) troca a revisão em uso no lugar e não empilha**, senão cada link editado gastaria uma das 20; a origem `anterior` não se declara. **Comparar ficou fora da ponte:** o lado a lado é da tela (fatia 3).

**Um defeito achado ao provar, e corrigido (N-21, média).** A restauração do Backup pergunta por **arquivo**, mas a lista das revisões (`meta.json`), o texto em uso (`song.cho`) e `revisoes/*` só fazem sentido juntos. Uma sonda mostrou: com um backup de duas revisões e o aparelho já na terceira, marcar só o `meta.json` deixava a obra sem abrir e, como a biblioteca é lida de uma vez, **nenhuma obra abria**. Agora a obra com histórico (de qualquer dos lados) volta inteira; a partitura e as tablaturas seguem por conta própria; a obra sem histórico segue arquivo a arquivo. A mesma sonda achou outro defeito, **anterior** a tudo isto: restaurar num aparelho novo **não recria o `library.json`** e a listagem dá erro (N-23); e a conferência do backup não confere se a obra do ZIP abre (N-22). Os dois ficam para a fatia 5, no PENDING.

**Custo de ler a biblioteca com o histórico, medido** (a fatia 1 o deixou em aberto; `crates/notation_bundle/examples/custo_do_historico.rs`): 313 obras de ~2 KB levam 14,5 ms sem histórico, 76 ms com 5 revisões por obra e **211 ms com 20** (14,6 vezes; o disco vai de 0,8 a 16,4 MiB), em SSD com cache quente. **Não medi num celular**, e cada escritor relê a biblioteca inteira, então cada salvar paga essa leitura. Se um aparelho passar de uns 300 ms, o caminho é não abrir o texto das revisões para listar.

**Provas:** `kentron_ffi` com **176** testes verdes (eram 148), o arquivo do histórico no núcleo com **63** (eram 49), a suíte do app com **703 verdes e 5 opt-in pulados** (três testes novos carregam o `cdylib` de verdade), `clippy -D warnings` no workspace, `fmt`, `cargo deny` e `flutter analyze` limpos. **Duas baterias de mutação:** **91** no núcleo e **51** na ponte e na regra da restauração (`tools/mutacoes_escritores_de_cifra.py`, nova); todas pegas por asserção, com a restauração conferida por hash e a suíte verde depois. **As baterias erraram duas vezes, e foi isso que as corrigiu:** a do núcleo deixou escapar 5 de 91 (a troca no lugar perdia origem, pai, hora, autor e rótulo sem que nenhum teste notasse, e a troca pelo mesmo texto não tinha caso) e o teste foi fortalecido; a da ponte terminou "vermelha depois de restaurar", porque a mutação que tira o guard do `id` faz o escritor gravar **fora** da biblioteca de teste (`$TMPDIR/escapa`) e o resíduo reprovou o teste seguinte (era o guard sendo provado, e o defeito era da bateria, que agora dá a cada rodada o próprio diretório temporário). Um teste de contenção anterior (conferir que "nada existe fora") passaria com o guard removido, porque nada existia lá; o novo monta uma obra de verdade fora da biblioteca.

**Não provado, e dito:** `pendente` e `autor` não têm escritor na ponte (a banda é a fatia 4), então não há mutação para o mapeamento deles; a **ordem** de gravação continua sem prova contra um corte no meio da escrita; as mensagens do app ainda dizem "salva" ou "cifra gerada" mesmo quando a gerada ficou guardada ao lado (a fatia 3 as monta do resultado do escritor); o custo num celular e o tamanho de uma cifra de verdade. **Intermitente, não meu:** o teste do relé do condutor (`banda_ancora_test.dart`, "o salto extra do relé") falhou em uma de duas suítes completas e uma de três execuções do arquivo, com o mesmo código da banda, e passou 8 de 8 sozinho; registrado no PENDING, sem investigar. Auditoria: [relatório](audit/2026-12-15-historico-de-revisoes-da-cifra.pdf) (0 crítico e alto; 1 médio corrigido; 2 baixos e 1 informativo em aberto).

## Versionamento de cifras, fatia 1: o núcleo em Rust, e a integração que não pisa na branch alheia (2026-12-15)

**Status:** 🟢 a fatia 1 da [ADR-0040](adr/0040-versionamento-de-cifras-por-revisao.md) está feita em `crates/notation_bundle`: a **revisão** (retrato imutável do texto, identificado pelo sha256), o **histórico** da obra com a `atual`, a operação única de gravar (`gravar_revisao`, que não cria revisão para texto igual nem revisão vazia), adotar, decidir ("manter a minha"), fixar e apagar, o limite de 20 protegendo a `atual`, as fixas e as pendentes, o manifesto no esquema 4 e a leitura que confere a integridade do histórico contra os arquivos. **A ponte, as telas, a banda e o Backup não foram tocados**: nenhum escritor usa a operação nova ainda, então nada do que o músico vê mudou e as obras existentes seguem lendo e gravando como antes (uma obra sem histórico continua gravada no esquema 3, byte a byte).

**Três desvios da ADR, os três para o lado mais seguro** (detalhados em "Estado da implementação" na própria ADR): o esquema 4 vale só para o manifesto **e só quando a obra tem histórico** (o índice da biblioteca e as agendas ficam no 3, então um app antigo só recusa as obras que ganharam histórico); a ordem de gravação de uma obra que já existe é revisões, manifesto, `song.cho`, e a leitura **se recupera** de um corte entre os dois últimos; e `revisoes/` é a única pasta que o salvamento limpa sozinho (só `<sha256>.cho`, depois do manifesto). As duas pendências de desenho ficaram decididas: hash **sha2 0.10** (já no workspace, nenhum pacote novo) e `autor` como texto curto que quem chama informa.

**Provas:** 49 testes novos (`tests/revisoes_tests.rs`) e 91 + 26 já existentes, todos verdes; `clippy -D warnings` no workspace, `fmt` e `cargo deny` limpos; `kentron_ffi` segue com 148 verdes. **A bateria de mutações (`tools/mutacoes_revisoes_da_cifra.py`) pegou 70 de 70** numa rodada, com a restauração conferida por hash e a suíte verde depois. A primeira rodada pegou 68 e **duas escaparam**: o ramo "já existe" de `Historico::registrar` (só alcançável pela API do histórico) e a recusa de título em `com_song`, que **não tinha teste nenhum**; os dois testes foram escritos e as duas mutações passaram a ser pegas. Um teste que escrevi estava errado (fixava a revisão depois de ela já ter sido podada, o que é o comportamento certo) e foi trocado por um cenário que prova o que queria: a `atual` não sai nem sendo a mais antiga.

**Não provado, e dito:** a **ordem** de gravação não é provada por mutação (trocá-la não muda resultado nenhum sem um corte no meio da escrita, e nenhum teste corta a escrita; o que se prova é a leitura que se recupera do corte); o **custo de ler a biblioteca** com até 20 arquivos por obra não foi medido (fica para a fatia 2, que liga isso ao app); a premissa de que escrever, ler e escrever de novo dá o mesmo texto foi conferida nas cinco fixtures de ChordPro do repositório, não em todo texto possível; e há um resíduo: se a gravação que poda a revisão que era a `atual` for cortada entre o manifesto e o `song.cho`, a leitura **recusa** a obra (alto, não silencioso).

**O que também ficou no repositório:** o `.agents/integrar.sh`, que integra uma branch na `main` **sem pisar na branch de outra sessão** (se a `main` não está em checkout, avança por referência com compare-and-swap; se está, faz o `merge --ff-only` no worktree dela; recusa o que não é fast-forward), e a `scripts/prova-integrar.sh`, ligada ao `ci-local`, que prova os dois sentidos em repositórios descartáveis e **reproduz o erro de hoje** com o comando ingênuo (a mutação do script reprova a prova em dois pontos). A skill `estado-compartilhado-multi-agente` ganhou a seção 4b, com o limite honesto: o git não impede o merge errado, só este caminho o evita. O quadro ganhou o mapa de quem tem cada branch e cada checkout.

## Regravar uma obra que já existe não a corrompe mais, e a proposta de versionamento de cifras (2026-12-15)

**Status:** 🟢 o defeito que o teste achou de manhã (trocar a cifra de uma obra com partitura deixava a biblioteca ilegível) estava em **mais quatro escritores**, e foi corrigido nos quatro: `salvar_na_biblioteca` (colar e importar de arquivo), `salvar_musicxml_na_biblioteca`, `salvar_gravacao_na_biblioteca` e `editar_obra` reconstruíam o bundle do zero. A obra perdia a gravação vinculada, a partitura e as tablaturas, e a biblioteca inteira deixava de abrir (`store.manifest.undeclared_file`); importar de novo a mesma gravação ainda zerava a cifra que a obra já tinha. Agora os quatro partem do bundle já gravado (`bundle_gravado`, em `bridge.rs`), e **uma obra que existe e não pode ser lida não é sobrescrita**. O caso do dono, "cifra colada com título que já existe", era o primeiro deles.

**Provas:** cinco testes novos no Rust, um por escritor e um para a recusa; os cinco **reprovaram contra o código antigo** (quatro com o erro `undeclared_file` exato, o quinto por não haver recusa) e passam depois; `kentron_ffi` com **148 verdes** (eram 143), `clippy -D warnings` e `fmt` limpos; suíte do app com **700 verdes e 5 opt-in pulados**, igual a antes. A contenção por caminho não mudou: o `id_de_arquivo` continua sendo a primeira linha de cada escritor, antes de qualquer leitura de diretório.

**A proposta:** a [ADR-0040](adr/0040-versionamento-de-cifras-por-revisao.md), a pedido do dono ("Precisamos de um método de versionamento de cifras"). Cada gravação da cifra vira uma **revisão** (retrato imutável, identificado pelo hash do texto), a obra aponta qual está em uso, a cifra gerada da análise nunca troca trabalho humano sozinha, e a cifra que chega da banda entra no histórico com a ancestralidade conhecida, o que dispensa a cópia `<id>-minha` e dissolve o limite do "manter a minha". **O dono aceitou a ADR no mesmo dia ("ADR-0040 aceita, siga as recomendações"), com os sete pontos como recomendados; nada foi implementado** (cinco fatias, a primeira é o núcleo em Rust).

**Não provado:** que a biblioteca de alguém já esteja no estado corrompido (não conferi nenhuma); o tamanho real de uma biblioteca de cifras (a ADR traz só uma estimativa, marcada como tal); a recusa de sobrescrever em aparelho.

## R4 · A.2: a barra no semínima refinado, a ambiguidade de nível declarada e o downbeat (2026-12-15)

**Status:** 🟡 **A.1 e A.2 concluídos** na sequência de partituras/tablaturas do R4; **A.3 → B → C** seguem abertos. **A.1 (baseline, 26 faixas locais do Harmonix Set, anotações MIT):** BPM 21/26, compasso 16/26 (nível 22/26, ambiguidade declarada em 5), barra em 1× 8/26, F fronteiras 0,32, F batidas 0,31 e F downbeats 0,05. O diagnóstico do A.2 mostrou que o **fator de tactus** (2 / 0,5 / 2/3 de `tempo.bpm`) estava decidindo a unidade da barra: em 15/26 faixas `compasso_s` saía 2×/0,5×/1,5× a anotada, e o downbeat caía no pico de harmonia em vez da batida de tempo 1.

**O que mudou em `crates/mir_engine/src/compasso.rs`:** a barra passou a ser medida no **semínima refinado** em torno de `60/tempo.bpm` — o período e a fase são refinados por uma busca 2D na própria novidade (o lag da autocorrelação tem erro ~0,1–0,3%, que virava deriva >70 ms numa faixa de 3 min; o refinamento recupera o período anotado a ~0,01% e só é aceito quando melhora a novidade sob a grade em mais de 5%, para não inventar pulso em áudio sem batida); o **5/4** só vence se superar o melhor outro compasso por `MARGEM_MINIMA` (o 5 falso-frágil do sintético da fixture e o `0711` do Harmonix saem da disputa; o 5/4 sintético fica); o **6** entra como rival de nível (o `6|4` lido como 3 declara `nivel_ambiguo = 6`, sem virar candidato a vencer); e o downbeat/herança de fase segue a grade de batida do tempo 1. O sintético 4/4 a 120 BPM **agora lê 4 batidas e barra 2,00 s sem aviso de nível** (o aviso de oitava que o gate antigo pegava deixou de existir nesse caminho).

**Placar A.2 (régua corrigida, áudio cortado à duração anotada):** BPM **22/26** (era 21) · compasso **16/26 exatos, nível 26/26** (eram 22) · ambiguidade declarada em **12** · barra em 1× **12/26** · F fronteiras **0,35** · F batidas **0,32** · F downbeats **0,14** (era 0,05). Com o áudio bruto antes do recorte, o mesmo A.2 media BPM 21/26, nível 25/26, barra 11/26, F fronteiras 0,33 e F batidas 0,31 (downbeats 0,14). O ganho de nível vem de o motor parar de esconder a ambiguidade e da remoção da cauda extra: `0340/0342/0348/0383/0651/0868` caem em 2/4 ou 4/4 com `nivel_ambiguo` declarado, `0276` (6|4) declara o rival 6, `0116` recupera o BPM (102,2 contra 101, era 136) e `0827` fecha 4/4 exato depois do corte.

**Medição corrigida (mesmo corte):** as faixas locais do Harmonix são downloads do YouTube com duração maior que a original anotada (`0001` 204,4 s × 142,5 s; `0116` 236,9 s × 130,2 s; `0276` 537,3 s × 327,5 s). `scripts/medir-harmonix.sh` passou a cortar o áudio à `Duration` do `metadata.csv` antes do motor (ffmpeg, WAV temporário; relatório antigo de áudio maior é regerado), e `tools/regua_estrutura.py` descarta defensivamente seções e batidas além desse limite — com o recorte registrado no resultado.

**Provas:** `cargo test -p mir_engine` verde (unidade + integração, inclusive a fixture dourada da cifra e os testes de 5/4, oitava e caixa ternária), `cargo clippy -q -p mir_engine --all-targets -- -D warnings` e `cargo fmt --check` limpos; `python3 tools/regua_estrutura.py --autoteste` (36 checagens) e `scripts/prova-regua-estrutura.sh` provam o recorte nos dois sentidos (sobra além do `Duration` descartada e declarada, sem virar falso positivo), e o medidor foi rodado nas 26 faixas com corte (o cache invalida relatório antigo de áudio maior e não regera o já cortado). O detalhamento (método, tabela antes/depois e limites) está no [insight do Harmonix](insights/2026-12-09-harmonix-set-e-harmonyset.md).

**Resíduo declarado:** o recorte da cauda resolveu a duração, mas o início é assumido no tempo 0 — há offset residual de anotações/áudio de até ~0,1–0,3 s, não corrigido para não circular com as anotações de batida — e duas faixas locais são mais curtas que o anotado (`0067`, `0071`), então F fronteiras/batidas/downbeats seguem como piso. **Aberto:** A.3 (6/8×3/4 e alternados; `0362` e `0067` leram a barra na oitava; `0091`/`0276` 6/4 em mesmo nível), A.4 (5/4/*Take Five*), B (transcrição/tablatura/partitura; o `notation_bundle` só lê MusicXML/ATEX) e C (renderer S5).

## O músico decide sobre a cifra retida, e um defeito antigo da biblioteca que o teste achou (2026-12-15)

**Status:** 🟢 a decisão da [ADR-0039](adr/0039-enviar-a-cifra-a-banda.md) §5 está feita e provada em teste: quando a banda manda uma cifra (ou um evento) diferente da que o músico tem, a tela deixa de só mostrar e passa a **perguntar**. No cartão "Cifras da banda" cada item retido tem o botão **Decidir** (`enviar_a_banda.dart`); o diálogo mostra a versão dele e a da banda lado a lado, antes de qualquer troca; **Usar a da banda** guarda a dele antes numa cópia (`<id>-minha`, título "<título> (a minha)") e só então troca, mantendo a gravação vinculada (`AplicadorDeCifras.usarDaBanda`, `cifras_recebidas.dart`); **Manter a minha** não grava nada (`SincronizadorDeCifras.manterMinha`, `cifras_sincronizadas.dart`); fechar o diálogo é **decidir depois**. Evento: a cópia leva as execuções dele, e a troca só acontece com **todas** as cifras do evento da banda na biblioteca, senão a tela diz quantas faltam e nada muda. Nunca troca sem o músico ver, e nunca o deixa sem a dele: se a troca falha, a dele segue onde estava, e se a cópia já tinha sido guardada a tela diz o nome dela.

**O defeito que o teste achou (anterior, corrigido em commit à parte):** `salvar_cifra_texto` e `gravar_cifra_no_bundle` (Rust) reconstruíam o bundle só com a música e a versão. Numa obra importada de MusicXML (ou com tablatura) o manifesto era regravado **sem** a partitura e as tablaturas, os arquivos ficavam no disco, e o núcleo passava a recusar ler **a biblioteca inteira** (`store.manifest.undeclared_file`). Já atingia a edição de cifra e a cifra gerada da análise; o "usar a da banda" caiu nele no primeiro teste com MusicXML. Corrigido trocando só a música do bundle (`com_song`, como a edição de links já fazia); os dois testes novos no Rust **reprovaram com o erro exato antes** e passam depois, e a correção da segunda função foi desfeita de propósito e o teste reprovou de novo.

**Provas:** 43 testes novos no app (`decisao_da_cifra_retida_test.dart`, 27, sobre a ponte e a biblioteca de verdade, com a obra, o evento, o sincronizador, a gravação que continua vinculada, a origem e o escopo da letra que chegam, a falha na cópia e na troca, o id no limite de 96 caracteres, o id que escaparia da pasta; `decidir_na_tela_test.dart`, 16, com a tela, o diálogo, os cinco desfechos e o idioma); suíte inteira do app **700 verdes e 5 opt-in pulados** (eram 657); `kentron_ffi` **143 verdes** (eram 141) com `clippy -D warnings` e `fmt` limpos; **35 mutações novas, 35 de 35 pegas**, e os quatro grupos antigos que mutam os mesmos arquivos seguem inteiros (recebidas 13/13, sincronizadas 20/20, telas 21/21, oferta 12/12); seis âncoras antigas do script de mutação tiveram de ser reapontadas, porque o código novo duplicou trechos delas. Um teste só passou depois de achar um defeito do próprio código novo: sem índice de biblioteca ainda, a troca listava direto e lançava, enquanto o resto do aplicador trata "sem índice" como "sem obras".

**Não provado:** o diálogo num aparelho (só em teste de widget); o ensaio com a banda; **a biblioteca de quem já gravou uma cifra por cima de uma obra com partitura antes da correção** (não conferi nenhuma; pode não abrir, e o conserto de uma biblioteca nesse estado não foi desenhado). **Limites, no PENDING:** o "manter a minha" só vale enquanto o app está aberto (a mesma versão pergunta de novo depois de reabrir, enquanto a caixa da âncora a guardar); a cópia leva só o texto da cifra, sem a partitura nem as tablaturas. As **19** chaves de tradução novas (pt, en, es) se somam às 90 que aguardam a revisão nativa: são **109**. **Aberto:** a cifra gerada da análise de áudio não é oferecida ao salvar, a cota por autor e a limpeza ao remover um músico (N-17 e N-19), a caixa persistente e a prova em aparelho físico.

## A oferta de "Enviar à banda" ao salvar uma cifra nova (2026-12-15)

**Status:** 🟢 feito e provado em teste (a regra do dono, aceita na [ADR-0039](adr/0039-enviar-a-cifra-a-banda.md): "conforme um músico adicione uma nova cifra, a opção de compartilhar com a banda deva existir"). Ao **colar** ou **importar de arquivo** uma cifra, a barra que diz "importada" ganha, **numa banda**, o botão **Enviar à banda** (`dizerEOferecerEnvio`, `enviar_a_banda.dart`; ligada em `library_page.dart`). **Nunca envia sozinha**: sem toque a barra some em 10 s e nada sai; fora de uma banda a frase sai como sempre. O botão manda a obra pelo mesmo caminho da leitura (a mesma caixa, o mesmo limite de 12 KiB, o mesmo aplicador que não sobrescreve), então **não abre superfície nova**: só um segundo lugar para o mesmo toque. Sem chave de tradução nova (reaproveita "importada" e "Enviar à banda"), então a pendência da revisão nativa não cresce.

**Provas:** `test/oferta_ao_salvar_test.dart`, 13 testes: o botão aparece e **nada foi enviado**; o toque manda o id que entrou (`santo-2` quando já havia `santo`); quem não toca não envia; fora de uma banda, ou numa banda sem a função, sem botão; MusicXML também; gravação que falhou não oferece; a banda recusa por tamanho (a tela diz 12 KiB) e a âncora fora do ar só avisa; **o toque chega depois de a biblioteca fechar e ainda envia** (o botão leva na mão o que precisa, não o contexto da tela); colar obra nova oferece, colar o mesmo título (troca) não, cancelar não faz nada. **12 mutações, 12 pegas** (grupo `oferta` do script de mutações): enviar sozinha, nunca trazer o botão, mandar outra obra, usar a tela que já fechou, não sumir sem toque, e as quatro formas de errar a ligação da importação e as quatro da colagem; fontes idênticos ao backup depois. Suíte do app inteira: **657 passam, 5 pulados** (os de sempre, de `telas_retrato_test.dart`; eram 644), `flutter analyze` sem achados. O teste "quem não toca" **reprovou de verdade** na primeira rodada: no Flutter desta máquina (3.50.1) uma barra com botão **fica** até alguém fechar (`persist = persist ?? action != null`, lido em `snack_bar.dart`), e uma oferta que fica sem dono não é oferta; `persist: false` a faz sumir.

**Achados no caminho (no PENDING):** colar uma cifra de título que já existe **regrava a obra em silêncio** (anterior; a oferta só trata como nova a de id inédito) e a cifra **gerada** da análise de áudio não é oferecida (a leitura a manda). Os dois dependem de decisão do dono.

## ADR-0039 aceita pelo dono: o enviar à banda passa de proposta a decisão (2026-12-15)

**Status:** 🟢 o dono respondeu **"ADR-0039 aceita"** ao pedido de aceite dos cinco pontos, e a ADR vale **como redigida**: o nome **"Enviar à banda"**, a postura (a [ADR-0034](adr/0034-backup-restauracao-e-agenda-no-calendario.md) muda **só dentro da banda fechada**; o Backup e o Restaurar seguem como estão), a obra nova que **entra sozinha** na biblioteca (com a marca de quem enviou), **qualquer membro** poder enviar (a ADR-0038 poderá restringir) e o limite de **12 KiB de texto**. Efeitos nos documentos: [ADR-0039](adr/0039-enviar-a-cifra-a-banda.md) e o índice (**ACEITO**), a nota da ADR-0034, o épico (a D1 do F5.1 está decidida), o ROADMAP (linha 2 e a D1), o dossiê das lojas (o item do aceite) e o PENDING: o **N-18** do relatório de segurança (a obra nova entra sozinha) vira **risco aceito**, com a saída de remover o membro. O relatório em PDF, datado, não muda: audita a função no estado em que estava.

**Provas:** é registro de decisão, sem código novo: `verificar_refs` em dia e os links da exportação sem quebra. A função já estava na `main` e provada (93 testes e 81 mutações do enviar à banda, ver o bloco de 2026-12-15 sobre ela).

**Aberto, agora com decisão firmada:** oferecer o envio **ao salvar** uma cifra nova (a regra do dono: "conforme um músico adicione uma nova cifra, a opção de compartilhar com a banda deva existir"), a tela para o músico decidir sobre a cifra **retida**, a cota por autor e a limpeza ao remover um músico (N-17 e N-19), a caixa persistente, e a prova em aparelho físico. O D2 (que aparelhos a banda tem) e o aceite da ADR-0038 seguem do dono.

## O seguidor só segue a sessão em que entrou e o líder novo assume; o que a entrega do enviar à banda ensinou (2026-12-15)

**Status:** 🟢 o **F5.3 (a) e (b)** fechou no commit `fc978bd`, e com ele o **F5.3** inteiro (o (c) fechou em `f7fbddc`): o seguidor **entra** na sessão da primeira mensagem que ouve e só ela vale até calar por `silencioParaTrocar` (a tela passa o seu `tempoSemSync`, 3 s); aí outra a substitui e o `seq` recomeça; o silêncio conta da última mensagem **aceita**. Antes, o estado `seq 1` de um líder novo era ignorado até passar o `seq` do antigo (~3 600 em uma hora de sessão a 1 Hz) e uma segunda sessão na mesma rede com `seq` maior puxava o seguidor sem ele ter entrado. A ADR-0037 tinha mudado o **transporte** (cifrado por par), não essa regra; o épico dizia que (a) e (b) "saíam pela raiz", e o código mostrava o contrário. A linha 8 do ROADMAP vira ✅. Os sete aprendizados da entrega estão no [insight](insights/2026-12-15-o-que-o-enviar-a-banda-ensinou.md): o relatório de segurança escrito de memória errou quatro vezes e foi conferido contra o código; importar o script de mutação rodou a bateria inteira e deixou um fonte mutado (agora o script recusa o import e trata o `SIGTERM`); `dart format --set-exit-if-changed` **escreve** (use `--output=none`); como conferir um PDF aqui; esta correção do F5.3; o "Ok" do dono ao pedido de aceite da ADR-0039, lido como ciência, **não** como aceite; e o pré-push, que varre a árvore inteira, **barrou o primeiro envio** da `main` com um achado do `semgrep` num diagnóstico de UDP de dois dias antes (exceção de uma regra numa linha, registrada no PENDING).

**Provas:** **644 testes no app** (mais 5 opt-in pulados, como antes; eram 639), dos quais 4 do seguidor que **reprovavam** com o código antigo (13 passavam, 4 reprovavam) e passam, e 1 de tela em que o líder novo assume depois do "sem sync"; `flutter analyze` sem achados; **8 mutações novas, 8 de 8 pegas** (`depois de restaurar: verde`); o script de mutação com o `SIGTERM` provado no sentido negativo (sinal enviado 6 s depois de a mutação ser aplicada: saída 143 e os fontes idênticos ao backup). O Rust não mudou nesta rodada (os 732 testes da rodada anterior seguem valendo).

**Não provado:** o ensaio com a banda (se 3 s de espera para um líder novo ser seguido é aceitável em palco), uma rede com duas sessões reais (só o transporte em memória), aparelho físico. **Limites do desenho:** o seguidor entra na **primeira** sessão que ouve (escolher a sala por descoberta fica fora do alpha) e um `SIGKILL` no script de mutação ainda pode deixar um fonte mutado. **A ADR-0039 segue Proposta**: o dono ainda não disse "aceito".

## Enviar à banda: o evento no tom dele, o ACK honesto e a cifra que o músico manda aos outros (2026-12-15)

**Status:** 🟡 construído e provado **sem push e sem o aceite do dono**. **F5.2** (a obra do evento abre no tom que o evento declarou, `df7c8f3`) e **F5.3c** (o ACK só vale para quem tem a obra, e o líder vê quem está sem a música, `f7fbddc`) estão fechadas. O **enviar à banda** ([ADR-0039](adr/0039-enviar-a-cifra-a-banda.md), **Proposta**) existe em três fatias: a caixa de cifras da âncora e a conversa cifrada com ela (`af0416d`), o aplicador que **nunca sobrescreve em silêncio** (`c4542c3`) e o sincronizador com as telas (`1d30afe`); o **Backup e o Restaurar não mudaram** (pedido do dono). O pedido do dono ("a qualquer momento, na agenda do evento junto com a playlist, durante ensaios e eventos") vira o botão na leitura e no editor da agenda e o cartão "Cifras da banda" na tela Banda. O roteiro do ensaio (F5.9) e o dossiê das lojas (F5.15) estão escritos como **rascunhos** em `docs/runbooks/`; o ensaio **não foi executado**.

**Provas:** **639 testes no app** (mais 5 opt-in pulados, como antes; eram 527 no bloco anterior), dos quais **93** em seis arquivos novos (a caixa, a conversa com a âncora por soquete TCP, o aplicador sobre a ponte real e uma biblioteca temporária, o sincronizador, duas bandas reais em loopback e as telas); **732 no workspace Rust** (0 falhas, 5 ignorados, os mesmos de antes; o Rust não mudou em relação à main), `clippy -D warnings` e `cargo fmt --check` limpos; `flutter analyze` sem achados; gates de l10n e de referências verdes. **81 mutações novas do enviar à banda** (27 da caixa e da conversa, 13 do aplicador, 20 do sincronizador, 21 das telas), todas pegas por asserção, mais 9 do F5.2 e 14 do F5.3c; três não compilaram na primeira rodada e foram refeitas. Relatório de segurança: [2026-12-15 sobre o envio à banda](audit/2026-12-15-enviar-a-cifra-a-banda.pdf) — nenhum achado acima de baixa; **N-16** (cursor preso quando a âncora nova tem outra caixa) corrigido; **N-17 a N-20** abertos no [PENDING](PENDING.md).

**Não provado:** aparelho físico (iOS e Android), Wi-Fi com ponto de acesso e a banda inteira; a revisão nativa das **90** chaves de tradução novas desde a revisão do dono (73 da banda, 2 da sessão e 15 do enviar à banda); o ensaio com a banda. **Não feito:** oferecer o envio ao salvar uma cifra nova, a tela para o músico decidir sobre a cifra retida (hoje só é mostrada) e a caixa persistente (a âncora nova começa vazia). **Aberto em código:** o F5.3 (a) e (b), o seguidor que ignora um líder novo de `seq` menor e a sessão sem filtro (`SeguidorDeSessao._aoReceber`). **Decisões do dono:** aceitar a ADR-0039 (cinco pontos, entre eles o nome "Enviar à banda" e se a obra nova entra sozinha), o aceite da ADR-0038 (que destrava a fatia das funções e dos vários líderes) e o D2 (que aparelhos a banda tem).

## Os gaps de baixo risco da banda: o ouvinte do pareamento, os nomes que disfarçam e o músico removido (2026-12-15)

**Status:** 🟢 os três gaps que a fatia E deixou abertos fecharam, a pedido do dono ("Sim, fechar os gaps"; sob a decisão de que tudo o que precisamos é entregue na V1 produtiva): o **A-11** fechou para quem age de um endereço só (a conexão calada é cortada em 3 s, o handshake que a conexão larga devolve a vaga na hora, o endereço que acumula 8 conexões sem desfecho em 60 s fica 60 s recusado; o pedido de cópia recusado é desfecho, só o silêncio conta), o **N-9** fechou (os nomes que vêm de fora recusam os 168 pontos de formato do Unicode 17.0.0, menos U+200C e U+200D, e um nome só de junções; o que a âncora já assinou e o cofre já guardou abre como antes) e o **N-12 foi retratado**: o músico removido volta à tela sem banda em cerca de 10 s (**medido: 10 684, 11 792 e 9 909 ms** com os intervalos de produção), não em 10 minutos, e o relatório e o insight da fatia E estavam errados nesse ponto. 🟡 O critério do A-11 **mudou**: o "teto por membro" que o relatório anterior pedia não existe, porque o host só aprende a chave do músico na mensagem 3. Resíduos informativos: **N-13** (quem tem a chave pública do host e vários endereços na rede ainda segura conexões por até 10 s), **N-14** (junções invisíveis e preenchimentos fora do Cf) e **N-15** (a banda antiga com formato no nome só entra por QR depois de renomeada).

**Provas:** `band_link` com 147 testes (eram 133), 732 no workspace Rust (0 falhas, 5 ignorados, os mesmos de antes) e **527 no app** (mais 5 opt-in pulados, como antes; eram 510); `clippy -D warnings`, `fmt`, `flutter analyze` e `dart format` limpos; **27 mutações novas do núcleo e 25 do ouvinte, da ponte e da tela**, todas pegas (uma equivalente foi retirada; a rodada final das 125 do núcleo: 125 de 125 pegas, com a base verde antes e depois); o gate novo `tools/verificar_formato_unicode.py` (Rust e Dart iguais, todo Cf do Unicode 17.0.0 coberto, provado nos dois sentidos) no `ci-local.sh`. **Em aparelho (emulador Android, arm64):** o app abriu com o núcleo novo, criou a banda no Keystore, e uma sonda do Mac na porta da âncora viu a conexão calada cortada em **3,01 s**, o endereço em quarentena depois de 8 falhas (corte em 3 ms) e a volta ao prazo de 3 s 62 s depois. A linha de base das mutações reprovou uma vez, e era uma regressão minha (o pedido de cópia recusado contava como falha e mandava para a quarentena o endereço de vários aparelhos de teste); foi corrigida.

**Não provado:** o **simulador iOS** nesta rodada (a integração respondeu que o Xcode não terminou a configuração inicial, o build pediu `x86_64-apple-ios` e o `simctl` não respondeu), o pareamento entre dois aparelhos pela tela (só o da fatia E), aparelho físico com câmera, oito aparelhos e Wi-Fi com ponto de acesso (o N-13 só se mede lá), o Windows, o Bluetooth e a revisão nativa das 73 chaves novas. Detalhes no [insight](insights/2026-12-15-fechamento-dos-gaps-da-banda.md) e no [relatório](audit/2026-12-15-fechamento-dos-gaps-da-banda.pdf).

## A banda na mão do músico: a tela Banda, o cofre do sistema, as permissões e a leitura cifrada (2026-12-14)

**Status:** 🟢 a **fatia E** do pareamento (E-006 F5.18, Dart e plataformas; sem mudança no Rust) está feita, a pedido do dono ("De prosseguimento"): a tela **Banda** (criar, convidar por QR, decidir pedidos, conduzir, designar o sucessor, sair), o **cofre do sistema** (Keychain no iOS e no macOS, Keystore no Android; sem cofre a banda não nasce), o leitor de QR com texto colado para quem não tem câmera, as **permissões** das plataformas (câmera, rede local, sandbox do macOS) e a **tela de leitura seguindo a banda cifrada**, sem o transporte em claro. Dos gaps: **A-13, A-5, A-7, C-4 e A-2/A-3 fecharam**; o **A-11 segue mitigado, não fechado** (o plano da fatia D estava errado: o ouvinte TCP também atende a renovação, a saída e a cópia do sucessor dos membros). A auditoria achou, e a entrega **corrigiu**, o **N-5** (o backup automático do Android restauraria o cofre sem a chave do Keystore), o **N-6** (a tela deixava digitar um nome que o núcleo recusa porque o limite conta bytes) e o **N-7** (o convite vencido seguia na tela). Os pacotes `mobile_scanner`, `qr_flutter` e `flutter_secure_storage` foram escolhidos **por mim, sob a delegação do dono, e são reversíveis**.

**Provas** (commits `1ee22cf`, `8dfbbe2`, `9ba2ff9`, `19f1512`, `bb3be76`, `7845447`, `5281a64`, `0b13b2d`, `3ba13b6` e `dad9719`): **510 testes** no app (mais 5 opt-in pulados), `band_link` com 133 e 717 no workspace Rust (reconferidos), `flutter analyze` limpo; **211 testes verdes numa VM Windows 11** (12 arquivos da banda); **86 mutações novas** (cofre e controlador 34, tela 39, permissões 13), todas pegas depois de a primeira bateria deixar 15 passarem (uma equivalente, uma que não compilava, e as outras viraram teste; um deles revelou o N-7); binários montados conferidos (APK arm64 com `aapt2`, iOS de aparelho com as chaves de uso, macOS Release arm64 com os entitlements); **simulador iOS e emulador Android**: a banda foi criada, o app foi reiniciado e ela voltou do cofre; e o pareamento foi feito **pela tela entre os dois** (convite colado, o mesmo código de 4 dígitos nos dois lados, aprovação, entrada, remoção, e o aparelho removido volta à tela sem banda). Gate de segurança em modo entrega e `gitleaks` limpos.

**Não provado:** aparelho físico (a câmera lendo o QR, o cofre em Keychain e Keystore reais, um backup e uma restauração reais no Android), oito aparelhos e Wi-Fi com ponto de acesso, a sessão de leitura entre dois aparelhos pela tela, o cofre do Windows e do Linux, o x86_64 do Android e o macOS Release universal (o pin de toolchain não lista `x86_64-apple-darwin`; pré-existente). As traduções das 73 chaves novas são rascunho. A ADR-0038 (hierarquia entre líderes) continua aberta. Detalhes, a decisão sobre os pacotes e o que deu errado no caminho no [insight](insights/2026-12-14-telas-e-cofre-da-banda.md).

## O relé, o condutor e a sucessão no transporte da banda: a fatia D está feita e medida em dois aparelhos (2026-12-14)

**Status:** 🟢 a **fatia D** do pareamento (E-006 F5.17, Rust e Dart) está feita, a pedido do dono ("trabalhe na resolução dos gaps encontrados", com a decisão de que tudo o que precisamos será entregue na V1 produtiva): a âncora retransmite a sessão do condutor, o condutor passa ao próximo quando cala, o sucessor tem a cópia em dia e assume com farol e prova de geração, a renovação troca a chave sem derrubar a sessão e o app da âncora vê o autor autenticado do ACK. Dos gaps dos três relatórios de auditoria, **11 fecharam** (C-5, C-6, C-7, C-9, C-10, A-4, A-6, A-8, A-10, A-12 e A-14), o A-7 existe como opção que o app liga, o **A-11 está mitigado, não fechado**, o **C-4 foi decidido (manter)** sob a delegação do dono, e A-2, A-3, A-5 e A-13 ficam para a fatia E.

**Provas** (commits `65400f4`, `7937d79`, `680be72`, `1254999`, `a8fbbe3`, `15ec8d8`, `ee66add`, `ce2b120`, `4f1b0ca`, `40374e7`, `95306d8`, `3638ff5`, `4715411`, `f8008d9`, `dbf1ec9` e `3899aae`): `band_link` com **133 testes**, 717 no workspace, 409 no app, `clippy -D warnings`, `fmt`, `cargo deny` e `flutter analyze` limpos; **98 mutações do núcleo e 85 do transporte, da fila de envio e da ponte**, todas pegas com restauração conferida por hash (na primeira bateria três escaparam: uma decisão duplicada que tirava da lista quem recebia a chave, um ACK que não compilava e um teste do farol mascarado pelo intervalo entre sondas; as três foram corrigidas; na bateria completa das 85, 26 saíram como escapadas, 25 por defeito do leitor de falhas do script e 1 real, a aprovação duplicada de um pedido, hoje coberta por teste; reexecutadas, foram pegas). **Windows:** a mesma suíte da fatia D rodou numa VM Windows 11 com 6 falhas, que eram um defeito antigo do envio UDP (o `send` devolve 0 para o datagrama que vem logo depois de outro: 582 de 900 envios numa medição isolada, destinos que receberam 4 e 14 de 300); com a fila de envio (`envio_udp.dart`) passou inteira (81 testes). **Rede de verdade** (Mac como âncora, VM Windows com dois músicos, mesma LAN, quatro rodadas): 200/200 e 3 × 400/400 recebidos, relé com mediana de 8 a 9 ms e p95 de 14 a 18 ms (o eco cru de UDP dá mediana de 6 ms), passagem do condutor de 388 a 600 ms (critério: menos de 800).

**Não provado:** oito aparelhos físicos (a medição é de dois, na mesma LAN), Wi-Fi com ponto de acesso, iOS e Android reais na banda, as telas, o cofre do sistema e as permissões, e fuzzing. A tela de leitura **ainda usa o transporte em claro** (A-13). A medição do Windows é de uma VM, não de um aparelho físico.

## A autoridade, o condutor e a sucessão da âncora: o núcleo da emenda 2 está pronto, falta o transporte (2026-12-14)

**Status:** 🟢 a **fatia C** do pareamento (núcleo Rust, E-006 F5.16) está feita, a pedido do dono ("Aceitar emenda 2"): capacidades por membro e comandos conferidos pela âncora, condutor, geração da âncora no cabeçalho autenticado do fio (versão 3), sucessor com cópia do estado e tomada, e rotação da chave do par. A auditoria achou, e a entrega **corrigiu**, o **C-1**: um membro aprovado, sem capacidade nenhuma, derrubava a âncora escrevendo uma geração inventada no cabeçalho (o rebaixamento agora exige prova assinada pela chave da banda; isto muda o texto da emenda). 🟡 **Segue aberto o C-4**: o sucessor leva a identidade da âncora e a semente da banda (decisão do dono). [Insight](insights/2026-12-14-autoridade-e-sucessao-da-banda.md); [relatório](audit/2026-12-14-autoridade-e-sucessao-da-banda.pdf).

**Provas** (commits `bf117e6`, `2895fd6` e `053c5d1`): `band_link` foi de 71 para **126 testes**, 702 no workspace (0 falhas, 5 ignorados, os mesmos de antes); **87 mutações** das regras, todas pegas, com restauração conferida por hash (a primeira rodada deixou escapar 3 de 85, corrigidas); o C-1 foi provado por um teste que **falhou** contra o código antigo antes da correção; resposta conhecida do fio 3 recalculada fora do Rust; testes Dart de pareamento e transporte verdes contra o núcleo recompilado; `clippy -D warnings`, `fmt`, `cargo deny` e `flutter analyze` limpos. Três testes antigos foram ajustados porque `renovar` agora troca a chave do par.

**Não provado:** o **salto extra pela âncora não foi medido**; nenhum aparelho físico, rede ou Bluetooth; a ponte FFI e o transporte (relé, condutor em campo, sucessor, entrega da prova de geração à âncora antiga, failover do condutor em menos de 800 ms) são a **fatia D** (F5.17), e as telas, a E. A antiga âncora que volta entra de novo por QR; a hierarquia entre líderes é provisória (ADR-0038, pontos 6 a 8); um ex-sucessor hostil ainda assina provas de geração (C-4). Nada foi publicado fora da `main` local.

## A ponte FFI e o transporte do pareamento da banda: o núcleo chega ao app, ainda sem tela (2026-12-14)

**Status:** 🟢 a **fatia B** do pareamento está na `main` (commits `6498d0f` e `03d60f1`), a pedido do dono ("Prossiga", depois da emenda 1 da [ADR-0037](adr/0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md)): a **ponte FFI** do `band_link` (`crates/kentron_ffi/src/banda.rs`, objetos opacos, segredo só por três métodos `para_o_cofre`), o **pareamento em Dart** (o líder escuta, o músico entra pelo QR, o líder confere o código e aprova) e a **sessão cifrada em unicast por par** atrás do `TransporteDeSessao`, sem mudar o `PublicadorDeSessao` nem o `SeguidorDeSessao`. O requisito **A-10** da auditoria (a sessão por par só viaja em unicast; o pareamento semeia o endereço) está atendido no transporte novo. 🟡 **Continua sendo parte do pareamento, não o pareamento:** não há tela, leitor de QR, câmera, cofre do sistema, permissões nem Bluetooth, **nada rodou em celular**, e a **tela de leitura ainda usa o transporte em claro** (A-13); F5.11, F5.12 e F5.14 do [E-006](epics/E-006-palco-conectado.md) seguem abertas. 🔴 **Três decisões minhas que a ADR não tinha e o dono pode recusar:** o pareamento em **TCP** na porta do QR (a rota se chama `Rota::Udp`), a **confirmação de entrega** (o host remove o membro que não confirmou a chave) e um **transporte cifrado próprio** em vez de "semear o `TransporteUnicast`" (aquele envia o mesmo texto a todos e aprende o par sem autenticar).

**Provas:** 7 testes do adaptador Rust e **21 em Dart** com o `cdylib` real e soquetes TCP e UDP de verdade no loopback (entrada com o código conferido, recusa, músico que some antes da decisão, entrega sem confirmação / com confirmação errada / curta, lixo no fio, teto de conexões, convite encerrado, renovar/sair/não membro; sessão com dois músicos, removido, forjado, repetido, selado para outro membro, membro fingindo ser o host, datagrama de outra banda); **21 mutações** das regras de segurança desta entrega, **todas pegas** por asserção, arquivos restaurados conferidos por hash e suítes de volta ao verde; as **38 mutações do núcleo** seguem pegas depois da única mudança nele (o `PedidoVisivel` ganhou a chave do aparelho que pede); `cargo test --workspace` **647 verdes, 0 falhas, 5 ignorados**; `cargo clippy --all-targets -D warnings`, `cargo fmt --check`, `cargo deny check` e `flutter analyze` limpos; `flutter test` **361 verdes, 5 pulados** (os de `telas_retrato_test.dart`, que dependem de variável de ambiente, não são desta entrega); `Cargo.lock` com **uma** linha a mais; bindings regerados de forma idempotente. **Auditoria da ponte e do transporte** ([relatório](audit/2026-12-14-ponte-e-transporte-da-banda.pdf)): **0 críticos, 0 altos, 0 médios**; achado e corrigido na própria entrega o `Debug` do convite, que mostrava o token do QR; em aberto A-11 (baixa), A-12 a A-15 (informativas). O **gate de segurança** só inventariava `bridge.rs`: passou a percorrer todos os módulos da ponte (commit `cfb5f47`; provado com uma função de sonda em `banda.rs`, que apareceu e, removida, saiu). Correção de um erro meu: o PDF do relatório anterior passava 14 pt da margem direita no bloco das issues; os dois geradores ganharam `leftIndent=0`.

**Não provado:** celular físico, rede com isolamento, Bluetooth, **que nada sai em broadcast** (é por construção, sem teste), fuzzing, persistência real no cofre do sistema (ninguém grava ainda os três `para_o_cofre`), a descoberta do host por broadcast no caminho cifrado (não existe) e a **troca de líder**. Detalhes, o que deu errado no caminho e o próximo passo (a fatia de telas) no [insight](insights/2026-12-14-ponte-e-transporte-do-pareamento.md).

## A emenda 1 da ADR-0037: a chave de sessão passa a ser por par, e o A-1 da auditoria fecha (2026-12-14)

**Status:** 🟢 o dono aceitou a emenda 1 ("Aceitar emenda 1") e ela está **implementada no núcleo** (`crates/band_link`, commit `1836eb1`): cada membro aprovado recebe, dentro do canal Noise da aprovação, uma chave aleatória de 256 bits que é só dele; **não há mais chave de grupo nem época**; remover é **apagar a chave do par**, sem trocar nada para os outros ([ADR-0037](adr/0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md), seção "Emenda 1"). 🟡 **Continua sendo a primeira fatia:** sem ponte FFI, transporte, telas, cofre nem Bluetooth, e nada rodou em celular; F5.11 e F5.12 do [E-006](epics/E-006-palco-conectado.md) seguem abertas. 🔴 **Custos que a emenda deixa e que viram requisito:** (1) a **troca de líder** (ADR-0035) passa a exigir novo pareamento — aceito no v1, em que o host é o líder (P3), e adiado para a v1.1 (P8); (2) um datagrama é selado para **um** membro, então a sessão só viaja em **unicast** e o **broadcast não pode levar estado cifrado** (achado A-10): o transporte do pareamento (F5.14) tem de semear os pares.

**Provas:** 71 testes do crate (42 unitários + 29 de integração pela API pública), contra 65 antes; a **forja** (selar com a chave do próprio par fingindo ser o líder ou outro membro) **não decifra no destino** nos testes do host e da sessão, o host atribui o remetente pela chave do par, e no teste de integração as chaves que vêm de handshakes reais saem distintas por membro (o que o host sela para um não abre no receptor do outro); o removido não fala nem ouve, e quem ficou segue na sessão **sem renovar** com a mesma chave; o aparelho que volta ganha chave nova; o estado do host reaberto mantém as chaves. **38 mutações** das regras de segurança (eram 31: seis saíram junto com a época e entraram treze para a chave por par, da aprovação que reaproveita a chave velha à que dá a mesma chave a todos), **todas pegas** na rodada, com a base verde e a restauração conferida por hash; resposta conhecida do fio v2 **recalculada por implementação independente** (a de referência validada antes contra o vetor do rascunho IETF); `cargo clippy -D warnings`, `cargo fmt --check` e `cargo deny check` limpos; `Cargo.lock` sem mudança (nenhuma dependência nova); restante do workspace sem regressão (**571 testes verdes, 5 ignorados que já eram**). **Auditoria refeita** ([relatório](audit/2026-12-14-pareamento-da-banda.pdf)): **0 críticos, 0 altos, 0 médios em aberto**; A-1 corrigido; 3 baixas e 6 informativas em aberto (A-10 é novo).

**Não provado:** celular físico, Bluetooth, rede com isolamento, fuzzing dos parsers, persistência real no cofre do sistema, e a **troca de líder** (não existe). O fio e os estados do host e da filiação passaram à **versão 2**; nada tinha sido publicado, então não há migração. Detalhes no [insight](insights/2026-12-14-nucleo-do-pareamento-da-banda.md).

## O núcleo do pareamento da banda por QR (`band_link`), provado sem aparelho (2026-12-14)

**Status:** 🟢 o crate `crates/band_link` entrega, só em Rust, o convite por QR, o handshake Noise `XK` com aprovação do líder (código de 4 dígitos), a credencial assinada, **sair** e **remover** com troca de época e a sessão AEAD com janela por remetente ([ADR-0037](adr/0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md)). 🟡 **É a primeira fatia, não o pareamento:** nada disso é chamável pelo app (sem ponte FFI, sem transporte, sem telas, sem cofre, sem Bluetooth) e **nada rodou em celular**; F5.11 e F5.12 do [E-006](epics/E-006-palco-conectado.md) seguem abertas. 🔴 **Decisão do dono que estava pendente** (a auditoria achou que o **remetente é uma alegação entre membros**, com a chave de época única): **tomada e implementada em 2026-12-14** — emenda 1 da ADR-0037, ver a conclusão acima.

**Provas:** 65 testes do crate (37 unitários + 28 de integração pela API pública, duas pontas trocando só bytes), com todos os casos que a ADR exige; **31 mutações** das regras de segurança (`tools/mutacoes_band_link.py`) todas pegas, com restauração conferida por hash — na primeira rodada uma escapou e revelou uma conferência redundante (removida) e quatro âncoras mudaram com um endurecimento (o script acusou as duas coisas); resposta conhecida do fio recalculada por implementação independente (HChaCha20 + ChaCha20-Poly1305 de outra biblioteca, validada contra o vetor do rascunho IETF); `cargo clippy -D warnings`, `cargo fmt --check` e `cargo deny check` limpos; restante do workspace sem regressão (571 testes verdes, 5 ignorados que já eram). **Achado de cadeia de suprimentos resolvido sem `ignore`:** `ed25519-dalek` 2.2.0 traria o `curve25519-dalek` 4.1.3 (RUSTSEC-2026-0620); o crate usa a 3.0.0. **Auditoria de segurança** ([relatório](audit/2026-12-14-pareamento-da-banda.pdf)): 0 críticos, 0 altos, 1 média (A-1), 3 baixas, 5 informativas; endurecimentos feitos por ela: nenhum `unwrap`/`expect` de caminho de produção além de uma constante, contadores com `checked_add`, remoção atômica, comparação do token com `subtle`.

**Não provado:** celular físico, Bluetooth, rede com isolamento, custo medido do crate final (o spike mediu ≈ 0,23 ms de handshake e ≈ 99–110 KB com as mesmas bibliotecas), fuzzing dos parsers (a robustez é por testes dirigidos), persistência real no cofre do sistema. Detalhes e encaminhamento no [insight](insights/2026-12-14-nucleo-do-pareamento-da-banda.md).

## O unicast na sessão ao vivo: o aceite de 200 ms passa nos dois sentidos entre o Mac e a VM (2026-12-14)

**Status:** 🟢 o app tem o `TransporteUnicast` (descobre por broadcast, publica em unicast) e ele é o padrão da tela; com o app real nas duas pontas (Mac × VM Windows 11, mesma /24, 83 mudanças por rodada) a confirmação de uma mudança teve p95 de 30,2 a 40,1 ms com o Mac liderando e de 101,6 a 104,9 ms com a VM liderando, **dentro dos 200 ms da ADR-0035 nos dois sentidos**; o broadcast com a VM liderando reprovou nas duas rodadas (p95 de 310,1 e 314,6 ms). 🟢 **O dono aceitou a emenda 2 da ADR-0035 em 2026-12-14**, depois desta medição. **Não medido:** celular físico, Wi-Fi com isolamento de clientes, iOS físico sem o entitlement, cifra e pareamento (ADR-0037).

**Entregue** (commits `e88571b`, `5ffd3e6`, `0f87b6e`, `5d1f6ea` e `701a161`; [insight](insights/2026-12-14-transporte-unicast-da-sessao-ao-vivo.md)): `TransporteUnicast` com pares aprendidos pelo remetente (validade de 10 s, teto de 32), envio que falha cai para broadcast, soquete reaberto em `onDone`; o `PublicadorDeSessao` ignora ACK velho; `mesh_duas_pontas_test.dart` ganhou `VIA=unicast` e `VOLTAS`; a tela abre o unicast por padrão. Provas: 13 testes da sessão (7 novos, soquetes reais no loopback) com **oito mutações** pegas; as três mutações do critério do teste das duas pontas se comportam como devem; o padrão da tela tem teste que reprova com o broadcast de volta; a suíte do app inteira passa (339 testes; os 5 pulados são os goldens de `telas_retrato_test.dart`, que só rodam com `--dart-define=RETRATO=true` e já eram assim antes deste trabalho). No mesmo aparelho (macOS, emulador Android, simulador iOS e Windows 11) a volta é de poucos ms.

**O critério do teste mudou no meio e está dito:** a regra "toda mudança com o ACK do próprio estado em 5 s" reprovou o unicast por **um** datagrama perdido; a regra final conta o primeiro ACK do estado ou de um mais novo, com p95 de até 200 ms e nenhuma confirmação depois de 2 s. É mais frouxa para uma mudança isolada; `sem_ack_proprio` fica na saída. **Achado:** o `RawDatagramSocket` do Dart (medido no macOS) se fecha sozinho depois de um `send` que falha; `TransporteBroadcast` e `TransporteMulticast` não tratam isso, e a lacuna foi registrada em [PENDING](PENDING.md) sem reprodução nas classes. **Hipótese não testada:** a cauda de ~100 ms do unicast com a VM liderando é o intervalo de beacon do Wi-Fi (102,4 ms); a margem até 200 ms seria de uma espera de beacon.

**Encaminhamento:** a emenda 2 foi aceita pelo dono em 2026-12-14 (a reversão segue sendo uma linha: o padrão de `SongReaderPage.abrirTransporte`); o pareamento semear os pares para o iOS físico dispensar o entitlement (E-006 F5.14); medir em celulares. A VM foi limpa ao fim (`C:\kentron-e2e` e o tar apagados; `C:\kentron` e `C:\kentron-build` intactos); nenhuma regra de firewall foi criada.

## A sessão ao vivo com o app nas duas pontas: nenhum ACK se perde, mas o broadcast passa de 200 ms (2026-12-14)

**Status:** 🟢 o app real, líder numa máquina e seguidor na outra (Mac × VM Windows 11, mesma /24), entrega estado e ACK **sem perda** em 8 de 8 rodadas; 🟡 **o aceite de < 200 ms da ADR-0035 não se confirma no broadcast** (a volta de uma mudança passou de 200 ms em 2 das 4 rodadas, as duas com a VM liderando; no multicast, em nenhuma das 4). **Não medido:** celular físico, Wi-Fi com isolamento, Bluetooth.

**Medido** ([insight](insights/2026-12-14-sessao-ao-vivo-com-o-app-nas-duas-pontas.md)): o teste novo `integration_test/mesh_duas_pontas_test.dart` roda em três modos (os dois lados no mesmo aparelho; líder; seguidor), mede a volta de cada ACK e reprova acima de 200 ms; provado no sentido negativo no macOS (sem o ACK reprova; com o ACK atrasado em 300 ms reprova com `proxima=304.5 ms`). No mesmo aparelho a volta é de poucos ms (macOS, iOS, Windows e Android, até 17,3 ms). Pela LAN, a mediana do broadcast foi de 9,0 a 27,8 ms com o Mac liderando e de 180,0 e 189,0 ms com a VM liderando; **o UDP cru reproduz** (broadcast com mediana de 172,5 e 326,7 ms; **unicast de 7,7 e 10,8 ms**), então o atraso não é do app. **Hipótese, não testada:** o DTIM do ponto de acesso segurando o broadcast; a refutaria o mesmo teste com as duas pontas por cabo. A falha de 2026-12-11 (`No route to host`) **não reproduziu**; a causa segue desconhecida.

**Encaminhamento:** o v1 em broadcast é transitório; a ADR-0037 (aceita) já manda o líder publicar em unicast depois do pareamento, e esta medição a sustenta. Falta o app ter esse transporte e refazer o aceite de 200 ms sobre ele, e medir em celulares. Nenhuma decisão aceita mudou. Ferramentas novas: `tools/spikes/s8-rede/rtt_udp.py` e `rtt_udp.ps1`. A VM foi limpa ao fim (`C:\kentron-e2e` apagado; `C:\kentron` e `C:\kentron-build` intactos); nenhuma regra de firewall foi criada.

## Ponta a ponta no emulador Android e no simulador iOS: o que existe passa; o teste de memória do iOS estava errado (2026-12-14)

**Status:** 🟢 o app real e o núcleo Rust pela ponte rodam nos dois aparelhos virtuais; 🟡 **sem aparelho físico** e **sem pareamento**, que o app ainda não tem.

**Medido** ([insight](insights/2026-12-14-e2e-em-emulador-android-e-simulador-ios.md)): 11 testes de integração passam em cada plataforma (Android 16 arm64 e iOS 27.2 arm64), incluindo `motor_e2e_test` (Dart → FFI → Rust → disco) e o player real tocando (≈ 1,5 s de posição nos dois). **Achado corrigido:** `memoria_ios_test` exigia número de `os_proc_available_memory()`, que no simulador devolve `0` (provado com um programa C puro); o teste agora tem o ramo do simulador (`--dart-define=IOS_SIMULADOR=true`) e o estrito do aparelho, provados nos dois sentidos. **Aberto:** a API num iPhone físico; a sessão ao vivo entre dois aparelhos; o `mesh_multicast_test` **não pula mais em plataforma nenhuma** (decisão do dono, 2026-12-14): passa no Android, no iOS, no macOS e no Windows 11 (a VM) e reprova quando o ACK é removido (provado no Android e no iOS), mas com os dois soquetes no mesmo aparelho, o que **não** é a prova de rede entre dois aparelhos.

## iOS de aparelho volta a linkar: o hook passa o piso do iOS ao cargo (2026-12-14)

**Status:** ✅ corrigido em `6486fce`; o app de aparelho **compila e linka**. **Não provado:** execução em iPhone físico, assinatura e instalação.

**O que era.** `flutter build ios --release --no-codesign` reprovava no link do `kentron_ffi` para `aarch64-apple-ios`: `___chkstk_darwin` ficava indefinido nos objetos do ONNX Runtime (compilados para iOS 15.1) porque o hook não passava o piso do iOS ao cargo, que usava o padrão do alvo (iOS 10.0). Só o simulador arm64 tinha sido provado, e ele linka sem a variável.

**Evidência (A/B, 2026-12-14).** Sem a variável o build falhou em três contextos (cópia limpa do `HEAD`, este checkout, `cargo build` direto); com `IPHONEOS_DEPLOYMENT_TARGET=15.0` o `Runner.app` de aparelho compila (53,6 MB) nos dois primeiros e o `cargo build` direto passa; `aarch64-apple-ios-sim` continua linkando. O teste `hook_ios_test.dart` trava a igualdade do piso do hook com o do projeto Xcode e reprova nos dois sentidos (piso 14.0 no hook; hook sem repassar a variável).

**Origem.** Achado ao medir a compatibilidade da ADR-0037 com o app real: [insight](insights/2026-12-14-compatibilidade-da-adr-0037-digest-ble-e-aparelhos.md), item 6.

## ROADMAP corrigido e o alpha da banda mapeado de ponta a ponta (2026-12-13)

**Status:** 🟡 diagnóstico e plano, **sem mudança de comportamento do app**. O alpha da banda **não está pronto**: este registro diz o que o ROADMAP afirmava errado e o que falta, com a medida.

### O que estava errado nos registros
- **ROADMAP:** a linha da E-006 dizia ADR-0022 "proposta, sem aceite" e a sessão LAN como "a criar". As ADRs 0022 e 0035 foram **aceitas em 2026-12-11** (cabeçalhos das duas) e a sessão LAN está entregue. A R1-C constava `[x]` com o ensaio **não executado** (PENDING: "resta o ensaio do alpha"; a ADR-0021 já listava essa dívida).
- **E-006:** dizia que a rede "não existe" e a ADR-0035 "proposta, aguardando aceite".
- **PENDING:** o item do sync dizia "inexistente: sessão entre aparelhos"; o onboarding dependia da ADR-0020, substituída pela ADR-0023.
- **Código:** dois comentários (`ensaio_page.dart`, `sessao_de_palco.dart`) ainda diziam que a sessão ao vivo não existe.

### Evidências (2026-12-13)
- **Teste descartável de três casos**, rodado com `flutter test` ("All tests passed") e **removido** — não está no repositório; os casos estão descritos na E-006 F5.3 para refazer. Saídas: após o estado `seq 50` da sessão `s1`, o estado `seq 1` da sessão `s2` deixou o seguidor em `musica=b sessao=s1`; com um seguidor sem a música `x`, o líder contou `emSync = 1`; o seguidor da `sala-1` (`seq 5`) passou a `sala-2` (`seq 6`).
- **Leitura do código (não exercitada):** `agenda_page.dart:156-157` e `ensaio_page.dart:158-160` repassam só o `songId`; `_aplicarRede` descarta em silêncio a obra ausente; `publicar()` não preenche `secao`; a projeção não referencia a sessão (`grep`: 0).
- **Arquivos de plataforma:** `Info.plist` sem `NS*UsageDescription`; `Release.entitlements` do macOS com sandbox e zero chaves de rede; `AndroidManifest.xml` só com `INTERNET`.
- **Backup:** a agenda é um arquivo por evento (`setlists/<evento>.json`) e as obras são itens à parte no catálogo (`backup.rs`).

### O que não foi feito nem medido
Nenhuma correção; nenhum aparelho real; o efeito das permissões em Release; e o caso do ACK foi medido na classe, não na tela. O alpha só fecha com a decisão D1 do dono e a prova em rede real (E-006 F5.7).

## E-004 F8.2 · Ajustes: a parte que já é produto saiu do mock (2026-12-13)

**Status:** 🟡 parcial, de propósito; a **F8.2 segue aberta** (ver o que resta abaixo).

### Evidências
- **Corte (`f1cbe97`):** da `SettingsScreen` da prévia saíram os eixos 01 (idioma) e 02 (notação), o acesso rápido e o Sobre — a tela real `stage/ajustes_page.dart` os tem, com `ajustes_page_test.dart`. As duas entradas de `kI18nAxes` que ninguém mais usa saíram junto; 7 chaves `settings*` do ARB ficaram órfãs e foram removidas (591 → 584 por idioma), no mesmo commit (ADR-0024 §4).
- **O que ficou como alvo (não existe no produto):** eixos 03 idioma da letra, 04 projeção & telão, 05 fuso & calendário; diagnóstico do motor com o cache; "reiniciar onboarding". Medido: nenhuma ocorrência de idioma da letra, projeção bilíngue ou limpeza de cache em `lib/` fora da prévia.
- **Prova do corte:** teste novo em `preview_test.dart` que **reprova com o mock anterior** (rodado antes de editar a tela, falhando em "Idioma da interface") e passa depois. `flutter analyze` sem problemas; `flutter test` **330 passam**, 5 pulados (retratos), 0 falham; `check_arb` ok; `verificar_l10n --tudo` sem dívida.
- **Regressão pega no caminho:** a pílula com texto novo estourava a linha em 42 px (RenderFlex); o teste de fumaça acusou e o rótulo voltou ao tamanho original. Uma primeira versão do teste novo também reprovava pelo motivo errado (`SectionTitle` põe o texto em maiúsculas); corrigida e refeita a prova negativa.
- **Achado de passagem (registrado no PENDING):** 52 chaves do ARB sem uso no código, 7 delas já revisadas no R1-D.

### O que resta da F8.2
Banda, palco, workstation e FOH dependem de E-006/R3; o onboarding não tem tela real; o Ajustes mantém no mock o que não existe no produto. Nada disso sai sem a feature.

## R1-D · Revisão linguística da l10n pt/en/es: feita e aceita pelo dono (2026-12-13)

**Status:** 🟢 revisão feita, integrada e **aceita pelo dono** (2026-12-13, no chat: "Confirmo a revisão"); o item do R1-D e a F7.3 da E-004 fecham. **Limite:** a leitura foi de agente e **não há registro de leitura de falante nativo de en-US nem de es-419**; o aceite é do dono (pt-BR).

### Evidências
- **Revisão:** 591 mensagens lidas lado a lado (en · pt · es); **104 valores em 88 chaves** corrigidos direto nos ARBs (en 6 · pt 27 · es 71), sem criar nem remover chave. Commit `3249ec4`.
- **Decisões registradas no [guia](runbooks/2026-12-13-revisao-nativa-l10n.md):** es-419 em **tuteo**; no es, `cifra` (número) vira **`cifrado`** (24 chaves); `Tom/tono` nos rótulos de campo; "Ajustes" para Settings; `Vamp` volta ao jargão (colidia com "Espontâneo"); `ATEX/GPIF` (era "ATF"); en-US ("Analyzing").
- **Julgamentos não aplicados (12):** todos **decididos pelo dono em 2026-12-13**, um a um, depois do aceite (que não os decidia). **11 mudaram o texto**: `ajustesModelosValor` "Proprietários" → **"Próprios e de terceiros"** (en "Own and third-party", es "Propios y de terceros"); `materialMix` → **"Não identificado — é um mix de banda"**; `studyStemsGap` "GAP aberto" → **"limitação conhecida"**; `audioImportForaDoTom` → **"fora da tonalidade"** (es "fuera de la tonalidad"); `libraryColAlbum` → **"Álbum/…"**; pt **"Funções"** no lugar de "Papéis" (es "rol" na ajuda); `Common` → **"Anglo-americano"/"Anglosajón"**; bateria: pt Crash **"Prato de ataque"**, es Crash **"Platillo crash"** e Floor tom **"Tom de piso"**; `audioImportAttached` → **"Gravação anexada à versão"**; relocalizar → **"Religar/Reenlazar"** (o verbo do backup); es `dicionarioBarre` → **"barré"**. **1 ficou como estava:** `afinacaoDadgad` ("DADGAD / open"). Nada resta no PENDING deste item.
- **Validação:** `check_arb` ok (5 arquivos), `verificar_l10n --tudo` sem dívida (e `--autoteste` ✅), `flutter gen-l10n` rc 0, `flutter analyze` sem problemas, `flutter test`: 329 passam, 5 pulados (os cinco retratos de `test/goldens/`, que só rodam com `RETRATO=true` e não foram regerados) e 0 falham. Na primeira rodada, sem o cdylib compilado, houve 1 falha de ambiente em `cifra_com_letra_test` ("cdylib ausente"); com `cargo build -p kentron_ffi` ela some.
- **E-004:** F7.1 e **F7.3** fechadas (a medida atual é 0 literais fora do ARB; o aceite fecha a F7); **F8.1** concluída desde 2026-12-11 e **F8.2** segue aberta, então a E-004 continua aberta — banda, palco, workstation e FOH dependem de E-006/R3, e não há tela real de onboarding.
- **Achado de passagem (corrigido em `ecf967c`):** a `main` reprovava na guarda da ref (`documentation.py check`: 13 links mortos — 12 papers de `docs/insights/2026-12-08-papers/` e `docs/PENDING.md:59`), então nenhum commit com `.md` movia a `main` sem o escape nomeado. Medido em `839a459` e `1e8e1fa` (13 quebrados) e em `ecf967c` (0).

### Limite
Leitura não é prova: nenhum teste certifica naturalidade. O que foi provado é que o texto novo chega à tela e que a paridade se mantém.

## R1 · Descritor de material: invariantes no Rust e onsets do app (2026-12-13)

**Status:** 🟢 integrado no app; **97,83% OOF (90/92)**, 1 violão→piano e 1 abstenção.

### Evidências
- **Invariantes portados:** `crates/mir_engine/src/invariantes.rs`; golden do C4 do SampleTank com **9 de 10** features a ~1e−4 contra o Python. A `f_ataque_flatness` diverge **pelo resampler** (0,00643 nos dois quando o segmento do Rust é recalculado no Python).
- **Bugs de porta travados por teste:** mediana par (entalhe 3,47 → 6,79) e `nparc` (9 → 7).
- **O número antigo não valia no app:** o pipeline real (`notas_isoladas`) dava **81,5%** com o v1, não 94,6%; a tabela de treino usava os onsets do extrator Python.
- **Retreino nos onsets do app:** 11.362 notas; **global + balance por classe × oitava** (MIDI do YIN só no treino) dá **97,83% (90/92)**; a v2 completa (invariantes+F0+rel_f0) deu 96,74% e **não superou** o pitch-free.
- **Modelos:** piano **2.811.842 B** (`054e49b8…`) e material **5.060.925 B** (`374e260f…`), scaler global no grafo; `classificar_material` normaliza por pico e reamostra **uma vez**. O treino inclui **aumento por pitch bend descendente** (D#2/D2/C#2/C2): as versões desafinadas viram guitarra (8/8 in-sample; 11/12 no OOF).
- **Gate espectral:** energia abaixo de **A1 (55 Hz)** remove a evidência de corda de baixo/contrabaixo; **C2 (guitarra) e D2 (violão) ficam livres** (in-sample 92/92). O YIN foi descartado para o gate (subharmônico em polifônico).
- **Decidido (dono, 2026-12-13):** piso **C2** (guitarra elétrica) e **D2** (violão) na ADR-0019; gate espectral (A1/55 Hz) e aumento por pitch bend (D#2/D2/C#2/C2) integrados.
- **Calibração:** ECE 0,082 por nota / 0,100 por gravação; Platt do binário 0,008 e multinomial público 0,010, só na confiança exibida (decisão 97,83% intacta). Validação externa: Ana **14/15 violão** (0 piano, 0 guitarra; 1 abstenção). O **gate de mix** foi integrado (2026-12-13): `triagem_de_mix` lê o cache de stems e abstém em mix/suspeita (voz ≥8%, bateria ≥5%, duo ≥25%); sem stems, `sem_stems`. O **material real em B1–E2** (violão + guitarra, 10 takes de 2026-12-13) substitui o pitch bend no treino: o corpus fica em **97,83% OOF**, o material novo dá **9/10 OOF** (10/10 in-sample) e a calibração pública é **0,013**. O **DI limpo** é resolvido pela **caixa dos 3** (ataque + centroide + AM, fração ≥ 30%): com o modelo que não viu o DI, ele era piano (0,589) e passa a **guitarra**; o piano e o violão ficam intactos. Limite: DI brilhante (centroide > 500). Modelos: piano 2.786.983 B, material 5.361.869 B.

Ver [insight](insights/2026-12-13-port-invariantes-e-app-onsets.md) e [model card](insights/2026-12-12-model-card-identidade.md).

## R0 · Fundação publicada (2026-11-19)

**Status:** 🟢 Publicado na `main`; validação local e pipeline local concluídos.

### Evidências
- Commits: `7f68e2b` (R0), `b149bb3` (endurecimento de CI/app), `d21d1fe` (registros vivos alinhados ao CI verde e ao `material_ui`).
- `main` publicada em `origin`; branch padrão do GitHub alterada para `main`.
- 15 testes Rust passando; `cargo clippy`, `cargo fmt`, `cargo deny` e `check_arb.py` verdes.
- Semgrep sem achados no código do projeto após exclusão dos scripts vendorizados do Impeccable.
- Pipeline não disparado no primeiro push por `[skip ci]`.
- CI do GitHub verde no run `44665120771`: Rust, licenças, i18n e Flutter passaram.
- App migrado para `material_ui` 1.11.1, eliminando a depreciação de `package:flutter/material.dart`.
- Validação local com Flutter 3.50.1 (stable): `flutter analyze` sem achados, `flutter test` com o teste de fumaça passando e `flutter gen-l10n` de `core_l10n` gerando os arquivos sem erro.

### Entregáveis
- Identidade **Kentron Music Hub** e licença Apache-2.0 com aviso de uso.
- Sovereign Harness e Impeccable UI documentados.
- Monorepo Melos, scaffold Flutter e CI com ações fixadas por SHA.
- `notation_bundle` com `chord_naming` e parser ChordPro.

### Ressalvas
- Flutter 3.50.1 instalado em `~/development/flutter`; a validação local passou, mas o SDK ainda não está no `PATH` padrão do ambiente.
- `core_l10n` ainda não está integrado ao app.
- A ponte Rust ↔ Flutter é um placeholder.
- Pipeline local como portão principal (ADR-0004): `scripts/ci-local.sh` verde de ponta a ponta.

## R1 · Parser ChordPro (parcial integrado, 2026-11-20)

**Status:** 🟢 Parser integrado à `main`; o restante da R1 segue em branch própria.

- Parser ChordPro e testes dourados implementados (`b42421a`).
- Correções de lints e remoção do módulo `harmony` incompleto (`4beb085`).
- Integração na `main` pelo merge `50c7323`, com `analysis_options.yaml` ajustado no mesmo ciclo.
- Validação do resultado integrado: 15 testes Rust, Clippy, formatação, `check_arb.py`, `cargo deny`, `flutter analyze` e `flutter test` verdes.
- MusicXML permanece como placeholder.
- Persistência, UI de palco e projeção ainda não existem.

## R1 · Transposição e harmonia (2026-11-20)

**Status:** 🟢 Integrada à `main`; o restante da R1 segue em branch própria.

- `Chord::transpose` implementado em `chord_naming.rs`, com aritmética de letra e acidente.
- Módulo `harmony.rs` reintroduzido: transposição de música inteira e renderização nos quatro sistemas.
- Testes: 29 no workspace, incluindo acordes invertidos, `6/9`, acidentes duplos e acordes desconhecidos.
- Testes dourados novos: `golden_harmony/worship.cho` e saídas em Common e Latin.
- Escopo da R1 formalizado como proposta na ADR-0005 (ChordPro primeiro; MusicXML/ATEX em R1.1) — **rejeitada** em 2026-11-20; ver seção abaixo.

**Próxima Fase:** concluir R1-A, R1-B e R1-C conforme o plano v2.6, em nova branch a partir da `main`.

## R1 · Escopo da R1: ADR-0005 rejeitada (2026-11-20)

**Status:** 🟢 Decisão do dono registrada; ADR-0002 integral.

- A ADR-0005 foi **rejeitada**: a redução de escopo tratava uma ordem de execução como corte de escopo de uma ADR já aceita.
- A cláusula "o piloto público aguarda o S5" era inferência da proposta, não da ADR-0002: o portão do piloto continua sendo o uso real por uma igreja, offline, em pt-BR ou es-419.
- O escopo de formatos da ADR-0002 permanece integral (`.cho`, `.musicxml`, `.atex`); a sequência cifra → MusicXML/ATEX continua como ordem de execução no marco R1.1.
- Limpeza de branches: `feature/R1-restante`, `feature/R1-transposicao-harmonia` e `wip/harmony-transpose` apagadas — as duas primeiras eram ancestrais da `main` (0 commits exclusivos) e a terceira não tinha arquivo exclusivo. Worktree `de6b0` re-apontado para `feature/song-bundle-v1` a partir da `main`.
- Próximo passo: Song Bundle v1 (persistência local, migrações e exportação/restauração).

## R1 · Song Bundle v1: modelo em memória (2026-11-20)

**Status:** 🟢 Modelo em memória entregue; persistência aguarda a ADR-0006.

- Novo módulo `crates/notation_bundle/src/bundle.rs`: `SongId`, `SetlistId`, `SongBundle`, `Library`, `Setlist` e `BundleError` com `message_key()` estável para a UI.
- `SongBundle` não duplica bibliografia: título, tom e artista vêm do `metadata` do `.cho`, que segue como fonte única.
- Invariantes provadas: id vazio recusado, título ausente recusado, duplicata de id recusada na biblioteca, setlist só aceita música da biblioteca, entrada duplicada recusada, resolução de setlist falha alto quando a música sumiu.
- 14 testes novos (11 unitários no módulo, 3 de integração em `tests/bundle_tests.rs` com o fixture `worship.cho`); workspace passa de 29 para 43 testes.
- Decisão do dono: o formato de persistência é decidido **depois** do modelo — a ADR-0006 fica proposta e adiada, sem dependência externa adicionada.

## R1 · Song Bundle v1: persistência (ADR-0006 aceita, 2026-11-20)

**Status:** 🟢 Persistência entregue na `main`; resta empacotar `score.musicxml`/`tabs/*.atex` e o contêiner único (v1.1).

- ADR-0006 **aceita** pelo dono, com o modelo em memória já entregue na ordem que ele pediu.
- `bundle_store`: bundle é diretório com `meta.json` (`schema_version`, `id`, `updated_at`, inventário de arquivos) e `song.cho`; `library.json` indexa a biblioteca e cada setlist tem o seu `*.json`.
- `chordpro::write` fecha o ciclo do parser: metadados em ordem determinística, acordes recolocados na posição, ida e volta preservando o modelo.
- Migração por degrau com a cadeia vazia (v1 é o primeiro esquema) — versão sem degrau falha alto, provado nos dois sentidos (0 e 2 recusados, 1 aceito).
- `serde`/`serde_json` entram como primeira dependência externa: **11 pacotes** medidos no `Cargo.lock`, todos aprovados por `cargo deny`.
- Todo valor volta ao modelo pelos construtores validados: um setlist com entrada órfã é recusado na leitura, não carregado com buraco.
- 55 testes no workspace (12 novos); `ci-local.sh` verde.

## R0 · Gate de lint alinhado à edição do crate (2026-11-20)

**Status:** 🟢 Corrigido e provado nos dois sentidos.

- O pre-push formatava com `rustfmt --edition 2021` fixo; o workspace é edition 2024 e o `ci-local.sh` usa `cargo fmt`. Medição: **mesmo arquivo e mesmo `rustfmt`** — 2024 limpo, 2021 com diff.
- A edição passa a vir do `Cargo.toml`; a prova negativa (arquivo mal formatado) continua reprovando, então o gate não foi afrouxado.
- Limite conhecido e registrado: membro do workspace que declare edição própria seria verificado com a do workspace (hoje nenhum declara).

## R0 · Lições do kentron publicadas no sovereign-harness 0.7.2 (2026-11-20)

**Status:** 🟢 Publicado — release [v0.7.2](https://github.com/personal-digital-sovereignty/sovereign-harness/releases/tag/v0.7.2).

- **PR [#21](https://github.com/personal-digital-sovereignty/sovereign-harness/pull/21)** (mergeado em `cb67018`): skill `estado-compartilhado-multi-agente` §1c — branch de escopo vira segundo trunk, com o caso medido aqui e os três comandos que separam trabalho de sombra.
- **PR [#22](https://github.com/personal-digital-sovereignty/sovereign-harness/pull/22)** (mergeado em `4066f5a`, que é a tag `v0.7.2`): o gate `lint` do `templates/git/pre-push` passa a ler a edição do `Cargo.toml` em vez de fixar `2021`; teste novo provado no negativo.
- Versões → 0.7.2 nos 7 manifestos do kit; `sincronizar --verificar` 45/45; CI verde em ubuntu e macos.
- O gate do kentron já tinha a mesma correção (`a68c85c`), então projeto e kit voltaram a concordar.
- Fechamento: os dois itens saíram do PENDING; restam no kit apenas as ressalvas já documentadas (canário Claude live pendente de login do dono).

## Manutenção · Runtime único e o caso do SPM (2026-11-20)

**Status:** 🟢 Um runtime de simulador só; o aviso de SPM fica como risco datado, com caminho definido e evidência registrada.

- Removido o runtime `24B91016s` (seed, 7,7 GB); ficou o `24B8117`, com o iPhone 17 das provas.
- Hipótese minha **derrubada por medição**: desligar SPM (`flutter config --no-enable-swift-package-manager`) **não** silencia o aviso — build verde e aviso presente. Config restaurada ao default, sem perder `android-sdk`/`jdk-dir`.
- O suporte a SPM **não existe** no frb 2.13.0 estável (sem opção no `integrate`, sem `Package.swift` gerado) e o cargokit é CocoaPods-only; existe **upstream** (issues #3036 e #3202 fechadas). Quando houver estável com SPM, subir o gerador resolve de vez.

## R1 · iOS: o Rust no simulador (2026-11-20)

**Status:** 🟢 O app roda no simulador iOS com o núcleo Rust. Três plataformas provadas: teste (cdylib), navegador (wasm) e Android/iOS.

- `flutter create --platforms=ios --org com.kentron` → bundle id `com.kentron.kentronApp`, `pubspec` **idêntico**.
- **A correção estava no código do cargokit**, não em tentativa: ele usa o `.a` quando existe e só exige Framework quando não existe. Como o crate declarava apenas `cdylib`, o iOS não gerava `.a` → `Unable to find bundle for dynamic library`. Basta **`staticlib` no `crate-type`** (Android segue no `cdylib`).
- **Prova:** build do simulador verde (Xcode 27.2), app instalado e aberto (PID 53043) e o print — que eu li e conferi — mostra `Exemplo`, `tom C`, os acordes e `núcleo: kentron_ffi 0.0.0`. Regressão do Android revalidada depois da mudança de `crate-type`.
- **Risco anotado:** o Flutter avisa que o plugin `kentron_ffi` não suporta **Swift Package Manager** e que isso *vai virar erro* numa versão futura (o cargokit é CocoaPods-only).
- Higiene de disco: ficaram **dois** runtimes iOS 27.2 instalados (~7 GB cada); remover um quando não precisar.

## R1 · Android: o Rust no APK (2026-11-20)

**Status:** 🟢 O app roda no emulador Android com o núcleo Rust; falta iOS (depende do Xcode, que só o dono instala).

- `flutter create --platforms=android --org com.kentron` gerou o `android/` com appId de verdade (`com.kentron.kentron_app`) e **sem tocar no `pubspec`**.
- O `integrate` criou o `rust_builder` (cargokit) apontando para o nosso crate fora do app: `manifestDir = "../../../../crates/kentron_ffi"` — e o `--no-write-lib` protegeu o `main.dart`, porque por padrão ele escreve código de exemplo.
- **Prova:** `flutter build apk --debug` verde, com `libkentron_ffi.so` dentro do APK em três ABIs; no emulador o app abre (`COLD`, 1,7 s), o processo vive e o print mostra `Exemplo`, `tom C`, os acordes e `núcleo: kentron_ffi 0.0.0`.
- **Java 27 não serve**: o Gradle 9.5 quebra com `Unsupported class file major version 71`. Ficou JDK 21 (`openjdk@21`, formula) + `flutter config --jdk-dir` — o Flutter já avisava que 27 era mais novo do que ele conhece.
- Armadilha de sequência: o `integrate` precisa de `flutter` no PATH; sem ele, cria metade e falha no `pub add`, deixando o `rust_builder` sem dependência no `pubspec`.
- Auto-instalação de ferramenta de novo: o cargokit baixou o alvo Rust `i686-linux-android` sozinho (quatro ABIs, não três).

## R1 · Android local pronto e ponte provada no navegador (2026-11-20)

**Status:** 🟢 Toolchain Android completa e o app web provado no navegador; falta o app abrir no emulador (depende dos diretórios de plataforma) e o Xcode para iOS.

- **O navegador mostrou o núcleo Rust**: `Exemplo`, `Kentron · tom C · 2 seção(ões)`, acordes `C G Am F`, `núcleo: kentron_ffi 0.0.0`. Era a última prova pendente do caminho web.
- **Android medido e funcional**: SDK 36 completo (build-tools 36.0.0, emulator 37.3.10, **NDK 28.2.13676358**, platforms 36, imagem arm64-v8a), Java Temurin 27, AVD `kentron`, `flutter doctor` ✓.
- Armadilha que custou investigação: o `avdmanager` do Homebrew resolve o SDK root para o cask e não enxerga os system-images; symlink não basta — o SDK root precisa de uma **cópia real** de `cmdline-tools`, que também o deixa imune a `brew upgrade`.
- Higiene em aberto: dois Flutter e dois `adb` na máquina (ver PENDING) — mesma versão hoje, mas o PATH decide; escolher um.

## R1 · Tela inicial consumindo o núcleo Rust (2026-11-20)

**Status:** 🟢 O caminho Dart está provado com o `cdylib` real; falta ver no navegador.

- A `HomeScreen` chama `parseSong` e mostra o que voltou do Rust — inclusive `núcleo: kentron_ffi …`, que identifica quem respondeu.
- O carregador é injetável: os testes de widget ficam **herméticos** (sem FFI) e um teste no `bridge_test.dart` prova o caminho completo com o cdylib de verdade. 8/8 verdes, analyze limpo.
- Armadilha registrada: com a ponte real, `pumpAndSettle` estoura — o indicador anima para sempre e a resposta chega por porta do FFI; a espera é em tempo real (`runAsync`).
- Achado: o parser extrai acordes de linhas só com acordes (sem letra), provado por esse teste.
- Aberto: a renderização no navegador (o Flutter web desenha em canvas — asserção de texto exigiria semântica habilitada).

## R1 · Alvo web (2026-11-20)

**Status:** 🟢 Build e serviço verificados; a tela ainda não consome a ponte, então a execução no navegador **não** está provada.

- `flutter create --platforms=web` deixou o `pubspec` intacto (comentários preservados) e só acrescentou `web/**` aos excludes do analyzer.
- A ponte compila para wasm: `kentron_ffi_bg.wasm` (104 KB) + `kentron_ffi.js` (34 KB, alvo `no-modules`), com nightly + `rust-src`, porque o frb usa `-Z build-std` para atomics/shared memory.
- `scripts/servir-web.py` serve o `build/web` com COOP/COEP e `application/wasm` — provado nos dois sentidos (200 nos artefatos; exit=1 quando o build não existe).
- Achado de caminho a manter divulgado: o gerador **auto-instala** ferramentas quando faltam (`cargo-expand`, `wasm-pack`).
- O que falta para "ver o núcleo rodando": ligar a tela a `parseSong` e provar num navegador — a CT `playwright` tem Playwright 1.63 e alcança o app servido aqui via Tailscale.

## R1 · Ponte Rust ↔ Flutter entregue (ADR-0007 aceita e emendada, 2026-11-20)

**Status:** 🟢 A chamada real existe e está provada; falta o app abrir em dispositivo (diretórios de plataforma).

- `crates/kentron_ffi` é o **adaptador**: único `cdylib` e único a depender do `flutter_rust_bridge` 2.13.0. Expõe `parse_song(input)`, devolvendo título, tom, artista, número de seções, acordes distintos e qual núcleo respondeu.
- O domínio `notation_bundle` volta a ser puro e mantém `unsafe_code = "forbid"`.
- **Emenda medida à ADR:** a cláusula 4 ("`forbid` permanece") não sobrevivia — a cola gerada tem um bloco `unsafe`, e `forbid` não aceita `allow`. O adaptador usa `deny` com o allow escopado ao módulo gerado; o invariante que o dono quis preservar segue de pé onde o código é nosso, e a exceção é auditável.
- **Prova de ponta a ponta:** `apps/kentron_app/test/bridge_test.dart` carrega o `cdylib` e chama o Rust — `parse_song` devolve o resumo real e cifra vazia vira exceção. 58 testes Rust (3 do adaptador) + 5 de Flutter.
- Pipeline e pre-push constroem o `cdylib` antes dos passos do app. Regerar bindings exige `flutter_rust_bridge_codegen` 2.13.0 **e** um `cargo fmt --all` depois (o gerador não segue a edição 2024 do crate) — documentado no `flutter_rust_bridge.yaml`.
- Ferramenta instalada nesta máquina por `cargo install`; os arquivos gerados vão **versionados**, então o dia a dia não precisa dela.
- Ficou aberto: diretórios de plataforma (`flutter create --platforms=...`) para o app rodar fora do teste.

## R0 · core_l10n integrado ao app (2026-11-20)

**Status:** 🟢 Entregue na `main`.

- `packages/core_l10n/lib/core_l10n.dart` é o caminho único de import das localizações: o app não conhece o caminho do arquivo gerado.
- O app monta `MaterialApp(locale:, localizationsDelegates: [CoreL10n.delegate, ...GlobalMaterialLocalizations.delegates], supportedLocales: CoreL10n.supportedLocales)`, e a saudação da tela inicial vem do ARB `homeWelcome` (en/pt/es) — nenhuma string de interface mora no app.
- **Achado que mudou a leitura de um item do PENDING:** as `Global*` do `flutter_localizations` que o `gen-l10n` emite **não** satisfazem o `MaterialLocalizations` do `material_ui` — o app reprovava com "No MaterialLocalizations found". A migração pedida não é resolvível editando o `pubspec` do pacote: depende do gerador.
- Pipeline: a geração passou a ser no lugar e **antes** dos passos do app (que precisam do arquivo gerado); o gate de Flutter do pre-push também gera, senão o push reprovaria por arquivo que o pipeline encontra pronto.
- Provas: `flutter analyze` limpo no app e no pacote (pacote com `--no-fatal-infos`); 3 testes de widget verdes (en, pt, es e o fallback `pt_PT` → `pt`); paridade de ARBs ok com a chave nova; `ci-local.sh` verde.

## R0 · Matriz do CI com fonte única (2026-11-20)

**Status:** 🟢 Entregue na `main`.

- `.github/workflows/ci.yml` passou a instalar as ferramentas e chamar `./scripts/ci-local.sh`: a matriz existe num lugar só. Antes eram quatro jobs repetindo o script, com risco de divergir em silêncio — ressalva que a própria entrada da ADR-0004 registrava.
- Cobertura conferida antes de trocar: Rust (`fmt --check`, `clippy -D warnings`, testes), `cargo deny`, paridade de ARBs, Flutter do app (`analyze`, `test`) e `core_l10n` (`gen-l10n` + `analyze`) — todas dentro do script, nenhuma a menos.
- Gatilhos e pinagem por SHA preservados; nenhuma ação nova foi introduzida (as quatro usadas já estavam fixadas por SHA no arquivo).
- Provas: YAML validado (1 job, 6 steps, três gatilhos) e `./scripts/ci-local.sh` verde de ponta a ponta (`exit 0`).

## R0 · Pipeline local-first (ADR-0004, 2026-11-20)

**Status:** 🟢 Decisão aceita e implementada.

### Evidências
- ADR-0004 aceita: pipeline local como portão principal; Actions como rede de segurança.
- `scripts/ci-local.sh` criado e executado com sucesso: `cargo fmt --check`, `cargo clippy`, `cargo test`, `cargo deny`, `check_arb.py`, `flutter analyze`, `flutter test` e `gen-l10n` de `core_l10n`.
- `.githooks/pre-push` ampliado com gates transversais (`deny`, `arb`, `flutter`), garantindo que o push execute a matriz mesmo sem CI remoto.
- `.github/workflows/ci.yml` sem gatilho em `push` para `main`; mantém `pull_request`, `workflow_dispatch` e `schedule` semanal.

### Premissa corrigida
- O repositório é **público**, portanto o Actions é gratuito e ilimitado. A decisão **não** foi motivada por custo, e sim por soberania, redução de ruído e não duplicação de validação.

### Ressalvas
- A matriz está duplicada entre `scripts/ci-local.sh` e `ci.yml`; pode divergir.
- A versão do Flutter não está fixada em nenhum dos dois.
- `packages/core_l10n` ainda não tem `analyze`/`test` no pipeline local.


## R1 · Empacotamento do Rust por Native Assets (ADR-0008 aceita, 2026-11-20)

**Status:** 🟢 Aceito e provado nas duas plataformas; o app deixa de depender de CocoaPods e do plugin do Gradle.

### Evidências
- `flutter build ios --debug --simulator` → `✓ Built Runner.app` (23,9 s), com **0** ocorrências do aviso *"plugins do not support Swift Package Manager"* (antes aparecia em todo build de iOS).
- App instalado e aberto no simulador mostrando `Exemplo`, `tom C · 2 seção(ões)`, acordes `C G Am F` e `núcleo: kentron_ffi 0.0.0`.
- `flutter build apk --debug` → `✓ Built app-debug.apk` (32,7 s); app rodando no emulador.
- `flutter test` 8/8 e `scripts/ci-local.sh` `EXIT=0` após a migração.
- `ios/` sem `Podfile`, sem `Podfile.lock` e sem `Pods/` — o `pod install` sai do caminho do Rust.

### O que mudou no projeto
- `hook/build.dart` aponta para `../../crates/kentron_ffi`; `rust_builder/` (cargokit) removido.
- `rust-toolchain.toml` pinado em `1.97.1` com alvos, **duplicado dentro do crate** por exigência do `native_toolchain_rust`.
- `crate-type` mantém `["lib", "cdylib", "staticlib"]` — requisito do backend e o que já satisfazia o cargokit.

### Ressalvas
- O pin da toolchain transforma bump de Rust em decisão deliberada (perde-se o "pega o latest stable").
- O upstream testou este backend **só em Linux desktop**; iOS e Android foram provados aqui.
- O gerador `flutter_rust_bridge_codegen` 2.13.0 continua sendo pré-requisito para **regerar** bindings quando `bridge.rs` mudar; os arquivos gerados ficam versionados.

## Processo · Lições da sessão viram skills e um mecanismo (2026-11-20)

**Status:** 🟢 Integrado à `main`; as lições da sessão de Native Assets deixaram de viver só no relato e passaram a ser recuperáveis.

### O que foi criado
- **Quatro skills** em `.agents/skills/`, com gatilho concreto na tabela do `/AGENTS.md`:
  - `empacotamento-rust-flutter` — como o núcleo entra no app hoje (build hooks, ADR-0008), os predicados técnicos que quebram o build quando ausentes (`crate-type`, `rust-toolchain.toml` dentro do crate, JDK 21) e os erros com assinatura conhecida.
  - `higiene-de-dispositivos` — encerrar emulador/simulador depois da prova, verificando pelo estado do dispositivo em vez de padrão de processo.
  - `lote-nao-e-sequencia` — comandos agrupados executam em paralelo; dependência entre eles vira corrida.
  - `toolchain-unica` — duas instalações do mesmo binário fazem o PATH decidir; duplicata se resolve removendo, não escolhendo.
- **`scripts/encerrar-dispositivos.sh`** — o mecanismo da higiene de dispositivos: detecta, encerra e verifica Android e iOS, com `--dry-run` e saída 1 se algo sobrar.

### O que foi corrigido nas skills existentes
- `vies-de-plausibilidade` §11: o diff tem direção e o olho lê ao contrário (erro de método da sessão).
- `toolchain-unica`: o caso do cask que resolve o SDK root para si mesmo (symlink não engana a detecção).
- `quadro-de-trabalho`: a ordem do commit do quadro (na branch principal, depois do merge da branch de trabalho).

### Evidências
- `scripts/encerrar-dispositivos.sh` provado no sentido negativo: com o emulador `kentron` no ar, detectou `emulator-5554`, encerrou e o `adb devices` seguinte ficou vazio; `--dry-run` e o caminho sem `adb` exercitados.
- `adb devices` e `xcrun simctl list devices booted` vazios ao fim da sessão.
- Branches mergeadas removidas com autorização do dono: `spike/native-assets` (local e `origin`), `feature/alvo-android`, `feature/alvo-ios`, `feature/alvo-web` e `feature/ponte-rust-flutter`.

### Ressalvas
- Skill é julgamento, não gate: nada impede a próxima sessão de não carregá-la. O único item com mecanismo é a higiene de dispositivos, e mesmo ela depende de alguém rodar o script.
- Apagar a branch remota antes da local faz o `git branch -d` recusar (ref rastreado obsoleto): `git fetch --prune origin` antes resolve.

## Processo · Perfil do projeto e shellcheck como gate (2026-11-20)

**Status:** 🟢 Integrado à `main`; `/AGENTS.md` deixou de ter placeholders e o `shellcheck` virou gate nos dois pontos onde a bateria roda.

### O que foi preenchido
- **Perfil do projeto** no `/AGENTS.md`: topologia de repositório único (`.harness.toml`), fronteiras (workspace Rust, app Flutter, pacote de localização, ferramentas Python), `main` protegida com `origin` como único remote, stack com as versões pinadas, comandos reais de validação, locales dos ARBs e autoridades de aprovação.
- **Comunicação**: português (Brasil).
- **Release**: sem release publicada; `0.0.0` em `Cargo.toml` e `apps/kentron_app/pubspec.yaml`; a primeira é o piloto da R1.

### O que virou mecanismo
- `shellcheck` em `scripts/ci-local.sh` (todos os `scripts/*.sh`, com `require` fail-loud) e em `.githooks/pre-push` (só os `.sh` do push, mesmo recorte dos gates de lint por stack). O workflow `.github/workflows/ci.yml` instala a ferramenta antes de chamar o script.
- `.githooks/pre-push` corrigiu SC2164: `cd "$REPO_ROOT" || exit 1`. Sem isso, um `cd` que falhasse deixava os gates rodando no diretório errado, sem aviso.

### Evidências
- `shellcheck scripts/*.sh` → `EXIT=0` nos três scripts.
- Gate `shell` no sentido negativo: linha defeituosa injetada em `scripts/encerrar-dispositivos.sh` → `❌ shell`, `PUSH BLOQUEADO`, `HOOK_EXIT=1`, log com SC2154/SC2086; arquivo restaurado → `✅ shell`, `HOOK_EXIT=0`.

### Ressalvas
- O hook continua com 17 achados de `shellcheck`: SC2329 é falso positivo (função chamada por `run_gate`) e SC2001 é estilo. O gate cobre `scripts/*.sh`, não o hook, porque um erro no hook já aparece como falha de gate durante o push.
- `.harness.toml` seguia com `[validation] configured = false` e `gates = []` enquanto o projeto tem gates reais; `.harness/validation.py` recusava rodar nesse estado. **Resolvido em 2026-11-21** na seção seguinte.

## Processo · Contrato de validação: gitleaks, não a bateria inteira (2026-11-21)

**Status:** 🟢 Integrado à `main`; o `.harness/validation.py` deixou de recusar rodar por contrato vazio.

### Decisão
- O contrato `[validation]` do `.harness.toml` declara **um** gate: `gitleaks`, com o mesmo argv do `gate_gitleaks` do pre-push. A bateria completa (Rust, Flutter, ARBs, licenças) **não** entra no contrato — ela já é aplicada pelo `.githooks/pre-push` em cada push, e repeti-la dobraria o custo sem acrescentar cobertura. Decisão do dono do projeto.
- Higiene de dispositivos **não** vira gate de `pre-push`: derrubar dispositivo dentro de um comando de verificação é destrutivo para quem estiver com `flutter run`. Fica no ritual da skill `higiene-de-dispositivos`.

### Evidências
- `python3 .harness/validation.py check` → `gates aprovados: 1`, `EXIT=0` (80 commits, `no leaks found`).
- Contrato no sentido negativo: gate trocado por `false` → `gates reprovados: gitleaks (exit 1)`, `EXIT=1`; arquivo restaurado depois.
- Gitleaks no sentido negativo: repositório temporário com uma chave de formato AWS (`AKIA` + 16 caracteres) → `leaks found: 1`, `EXIT=1`.

### Achado
- A chave de exemplo da documentação da AWS (a que termina em `EXAMPLE`) **não** é detectada: está na allowlist padrão do gitleaks. Canário com ela devolve `no leaks found` e daria falsa confiança — o teste precisa de chave plausível.
- O literal do canário não pode morar na documentação: o `semgrep` bloqueia `AKIA` + 16 caracteres em qualquer arquivo, inclusive `.md`. O primeiro push desta entrada foi bloqueado por isso; o texto foi reescrito sem o valor.

### Ressalva
- O argv do contrato é estático: se `.gitleaks.toml` ou `.gitleaks-baseline.json` forem criados, o hook os acrescenta e o contrato não. Anotado no próprio `.harness.toml`.

## Processo · `origin/HEAD` apontando para `main` (2026-11-21)

**Status:** 🟢 Corrigido no clone principal; nada mudou no GitHub, que já estava certo.

### O que estava errado
- `git branch -r` mostrava `origin/HEAD -> origin/master`, mas o default do repositório no GitHub **já era** `main` (`gh repo view` → `defaultBranchRef = main`; `git ls-remote --symref origin HEAD` → `refs/heads/main`). O sinal enganoso era o ref **local** `refs/remotes/origin/HEAD`, que não acompanha mudança de default no remoto.

### Correção
- `git remote set-head origin -a` relê o default do remoto e reescreve o ref local: `origin/HEAD -> origin/main`. Sem mudança no GitHub, sem push de conteúdo.

### Pendente de decisão
- `master` no remoto é branch **órfã**: 1 commit (`4b10a6d Initial commit`), raiz própria, não ancestral de `main`. Apagar é ação destrutiva no remoto e fica com o dono do projeto. **Resolvido:** apagada pelo dono em 2026-11-21.

## Processo · Portão da R1 em dois: alpha antes do piloto (ADR-0009, 2026-11-21)

**Status:** 🟢 ROADMAP e plano v2.6 corrigidos; ADR-0009 aceita.

### O que estava errado
- O ROADMAP tinha **um único portão** para a R1: `R1-C · Piloto e release`, com dois cultos consecutivos sem assistência, zero perda de dados e traduções revisadas por nativos. Esse portão depende de calendário de igreja e só devolve resultado depois de duas semanas — e estava a três entregas de distância (não havia leitor nem projeção).
- O ROADMAP também estava **atrás da realidade**: ponte FFI, alvos Android/iOS/Web, Native Assets e `HomeScreen` já estavam entregues e só apareciam na CONCLUSION.
- O "Portão de Entrada" da R1 era o spike S5, contradizendo a ADR-0005 (rejeitada), que diz que o S5 dimensiona MusicXML/ATEX e **não** bloqueia o piloto.

### O que mudou
- **R1-C · Alpha utilizável** (portão inicial): leitor, projeção e transposição exercitados em **um ensaio assistido**, com falhas registradas e dados sobrevivendo a fechar/reabrir. Não depende de calendário de culto.
- **R1-D · Piloto e release** (portão final): os critérios caros da ADR-0002 permanecem intactos e passam a ser o **último** marco da R1, depois do R1.1.
- **R1-0 · Fundação técnica (entregue)** registrada no ROADMAP com as quatro entregas que faltavam na direção.
- "Portão de Entrada" alinhado à ADR-0005: o S5 dimensiona R1.1 e não bloqueia alpha nem piloto.

### Por que dois portões
- O portão caro não pode ser o primeiro: ele transforma cada ajuste de UI numa espera de duas semanas. O alpha devolve feedback em um ensaio e deixa o produto ser corrigido antes de chegar a um culto.
- O piloto não foi eliminado, só **reordenado**: a evidência de produção continua sendo exigida, no fim da linha.

### Evidências
- `adr/0009-portao-inicial-da-r1-alpha-antes-do-piloto.md` — decisão, custos e pressuposto de produto.
- `ROADMAP.md` §R1 — R1-0, R1-C e R1-D.
- `plans/plano-mestre-v2.6.md` §3 e §5 — sequência ajustada.
- `PENDING.md` — alpha (R1-C) e piloto (R1-D) como itens separados.

### Ressalva
- O alpha em ensaio **não substitui** evidência de produção: o risco de falha em culto é adiado, não eliminado. A R1 só fecha com o R1-D.

## R1 · Leitor de cifras (Modo Palco) entregue (2026-11-21)

**Status:** 🟢 Leitor utilizável e alcançável pela tela inicial; projeção e setlists ainda abertas.

### O que foi entregue
- `SongReaderPage` desenha a cifra inteira com acorde sobre a letra, transposição por tom e alternância de contraste. O erro do núcleo aparece na tela — não vira vazio.
- `chordLine` alinha os acordes nas colunas devolvidas pelo núcleo; acorde que invadiria o anterior é empurrado para a direita.
- Botão **Abrir cifra** na tela inicial, com chave `stageOpenReader` nos três ARBs-base; `pt_PT` e `es_ES` herdam.

### Provas
- `flutter analyze` sem achados; **16 testes** de app passam.
- 5 testes herméticos do leitor (alinhamento, desenho, transposição, erro).
- 3 provas reais na ponte: `readSong` (seção/linha/coluna), `transposeSong` (tom e acordes), `keyChoices` (doze tons).
- O `cdylib` foi reconstruído antes dos testes: estava mais velho que `bridge.rs` e teria provado contra binário obsoleto.

### O que falta para o alpha (R1-C)
- Projeção manual (tela secundária ou janela do OBS) a partir do leitor.
- Setlists utilizáveis no Modo Palco.
- Ensaio assistido com dados sobrevivendo a fechar/reabrir.

## R1 · Modo projeção manual em tela cheia (2026-11-21)

**Status:** 🟢 Conteúdo da projeção pronto e aberto pelo leitor; transporte para segunda tela/OBS segue aberto.

### O que foi entregue
- `ProjectionPage`: uma seção por vez, sem acorde, com letra grande. Avanço por toque (metade esquerda/direita), setas do teclado e rodapé com contador e botões anterior/próxima. Limites desabilitam o botão em vez de sair do intervalo.
- Botão **Projetar** no leitor abre a projeção com a cifra já lida — a projeção não relê o texto nem toca no núcleo de novo.
- Chaves `stageProject`, `stageProjectNext` e `stageProjectPrevious` nos três ARBs-base.

### Provas
- 5 testes herméticos do modo projeção: render sem acorde, avanço/volta, limites, toque e teclado.
- 1 prova de abertura a partir do leitor.
- Suíte do app: **22 testes** passando; `flutter analyze` sem achados.

### O que continua aberto
- Transporte para **tela secundária** ou **janela do OBS** (Browser Source). O modo em tela cheia é o conteúdo; falta o canal para a segunda tela — não foi marcado como entregue.
- Setlists no Modo Palco.
- Ensaio assistido do R1-C.

## R1-B · Browser Source do OBS por URL (2026-11-21)

**Status:** 🟢 Bootstrap e cópia de link entregues e compilados no alvo web; prova dentro do OBS pendente.

### O que foi entregue
- `?projecao=<base64url do ChordPro>` abre o app direto na projeção, sem passar pela tela inicial. Base64url evita escapes de `&`, `#` e acentos no caminho do navegador.
- `chordproDaUrl` decodifica a URL e devolve `null` quando o parâmetro falta ou está estragado — URL inválida não vira projeção vazia.
- `urlDaProjecao` monta a URL preservando host, caminho e fragmento; o leitor oferece **Copiar link de projeção** no alvo web.
- `ProjecaoApp` lê a cifra pelo núcleo com carregador injetável; falha do núcleo aparece na tela.
- Sem `obs-websocket`, como o marco exige.

### Provas
- 5 testes de URL: round-trip com acentos, URL inválida, preservação de host/caminho/fragmento e troca de query.
- 2 testes de bootstrap: abre direto na projeção; falha do núcleo visível.
- Suíte do app: **29 testes**; `flutter analyze` limpo; `flutter build web --release` compilou (`✓ Built build/web`).

### O que continua aberto
- O round-trip **dentro do OBS** não foi executado: o build web prova compilação, não o Browser Source em uso. Essa prova continua pendente.
- Tela secundária nativa (fora do OBS) segue sem transporte.

## R1-D · Piloto automatizado no OBS (2026-11-21)

**Status:** 🟢 Projeção renderizada e navegada dentro do Browser Source do OBS, em duas rodadas; prova negativa reprovou a URL morta. Faltam transposição dentro do OBS e sobrevivência a fechar/reabrir.

### O que foi entregue
- `scripts/piloto-obs.sh`: serve o build web, abre dois túneis SSH (4455 do `obs-websocket` e a porta do servidor de volta para a VM), cria uma fonte de navegador, aponta para a URL de projeção e captura a fonte por `GetSourceScreenshot`.
- `?secao=N` na URL de projeção: o Browser Source não recebe clique nem teclado, então a URL é o único canal determinístico para navegar. `secaoDaUrl` lê o índice e `ProjectionPage` limita ao intervalo válido — índice fora da faixa não quebra.
- O roteiro compara o hash do pixel entre seções e entre as duas rodadas, e reprova quando a tela fica chapada (1 cor, σ=0.0).
- Skill **`ssh-no-windows`**: o que o servidor OpenSSH do Windows lê (`sshd -T`), o `authorized_keys` do usuário contra o `administrators_authorized_keys`, a ACL que o serviço (SYSTEM) precisa e as armadilhas de idioma (grupo `Administradores` em pt-BR) e de codificação (`Out-File` em UTF-16).

### Provas
- Duas rodadas aprovadas: seção 0 com 353 cores (σ≈19,5) e seção 1 com 354 cores (σ≈19,2); o hash do pixel mudou entre as seções e repetiu entre as rodadas.
- Prova negativa: URL morta (`http://127.0.0.1:9`) reprovou nas 6 verificações e o roteiro saiu 0 — o verificador não é complacente.
- 17 testes de app (URL e bootstrap) e `flutter analyze` limpo.

### Causa raiz de um falso negativo
- Servir pelo IP da LAN (`http://192.168.6.129:8765`) deixava a fonte em branco: o CEF do OBS ignora COOP/COEP fora de contexto seguro, o fallback do frb reinjeta `pkg/kentron_ffi.js` e o wasm morre com `Identifier 'wasm_bindgen' has already been declared`. A correção é servir por `localhost` com túnel reverso (`ssh -R`), que põe o servidor do Mac em `127.0.0.1` dentro da VM.

### O que continua aberto
- **Transposição dentro do OBS:** a projeção não mostra acorde, então transpor não muda o pixel; a transposição é provada em `scripts/e2e-web.sh` e nos testes Rust.
- **Sobreviver a fechar/reabrir:** o roteiro não reinicia o app; a restauração do bundle é provada no alpha assistido (R1-C).

## Processo · Link, playlist e análise harmônica: duas ADRs propostas (2026-11-22)

**Status:** 🟢 Três ADRs aceitas pelo dono (2026-11-22); implementação aberta.

### O que motivou

- O dono corrigiu uma premissa registrada: o projeto **nunca** decidiu "não usar link". O que existia eram três coisas distintas — o app não **raspa site de letra/cifra** (ADR-0012 §126), o **áudio** é obtido fora do app (ROADMAP R4 etapa 4, aberta) e não há downloader versionado (PENDING). As três foram lidas como uma só.
- E ditou, em prosa, o processo que usa em palco para resolver terça fraca, tonalidade e baixo — que passou a ser a **especificação** da ADR-0014.

### O que foi medido (fonte primária)

- **YouTube API Services – Developer Policies** (2026-11-06): proíbe *"separate, isolate, or modify the audio or video components"* e proíbe *"features that play content … from a background player"*. Pela via oficial, isolar o áudio não é permitido.
- **Spotify Developer Policy** (efetiva 15/05/2025): o áudio aparece só como *Streaming* e *Audio Preview Clips* — **sem cláusula nem endpoint de download**.
- **Spotify Web API – Quota modes:** desde 15/05/2025 a quota estendida **só aceita organizações** (≥250 mil MAU); o modo de desenvolvimento limita a 5 usuários.
- **Spotify Web API:** há endpoints de **playlist** (ler/criar) e de **Player**; **não há** endpoint de áudio.
- **Não verificado** (declarado, não usado como base): a cláusula de "Permissions and Restrictions" dos Termos de Uso de consumo do YouTube — a página volta truncada nesse ponto em três tentativas — e o bloqueio de `audio-features` citado no plano v2.5 (a URL do changelog devolve 404).

### As propostas

- **ADR-0013** — das três formas (A: áudio vem de fora; B: o produto baixa; C: o produto resolve o link até a identidade e pede o arquivo quando precisa de áudio), **C é escolhida** e **B é rejeitada com motivo**: colidiria com a ADR-0012 §108 (ato do usuário × ato do produto) e não sobrevive ao ToS de nenhum dos dois provedores.
- **ADR-0014** — camada de análise pós-extração em seis blocos, com ordem de execução (tonalidade → afinamento → melodia → baixo → compasso). Nomeia **onze lacunas** da prosa que são de sinal, não de música, e registra a causa mecânica do viés para maior: o **5º harmônico da fundamental coincide com a terça maior** (razão 5/4), então o template "maior" vence por construção.
- **Retificação:** o PENDING dizia que inversão "exige baixo isolado (stems)". É hipótese, não medição — linha de baixo e melodia predominante são tarefas de MIR sem separação de fontes; stems fica como melhoria de acurácia.

### O que ficou aberto

- Implementação pendente: blocos 1–6 da ADR-0014 (o centro tonal primeiro), a forma C da ADR-0013 e os alvos desktop da ADR-0015.
- Cifra em monitor de palco (TV): avaliada e **não é prioridade**. O conteúdo já existe (`SongReaderPage`); o custo é o transporte. Caminho barato (segundo bootstrap na URL, aberto pelo navegador da TV) fica registrado no PENDING.

### Emenda (2026-11-22): aceite do bloco 1, separação ritmo × baixo e desktop

- **Aceito:** o dono aceitou o **centro tonal por perfil** (bloco 1 da ADR-0014), primeiro item da ordem de execução.
- **Separação ritmo × baixo, medida:** **HPSS** (Fitzgerald 2010) é filtro de **mediana no espectrograma** — mediana no tempo dá o harmônico, na frequência dá o percussivo — e **não usa modelo nem pesos**; cabe no `rustfft` que o crate já usa. **Demucs v4** e **Open-Unmix** separam `drums`/`bass` e declaram **MIT no repositório**, mas **não declaram a licença dos pesos** (o `MANIFEST` exige confirmar na fonte); **madmom** é **CC BY-NC**, proibido. Decisão: **HPSS + discriminador de harmonicidade** resolvem bumbo × baixo sem modelo; stems vira melhoria, não pré-requisito.
- **Playlist nas APIs, medida:** YouTube `search.list` tem **100/dia** em balde próprio; `playlists.insert` e `playlistItems.insert` custam **50** cada, em balde de **10.000/dia**. Spotify tem `Create Playlist`/`Add Items` (a rota `/tracks` está **[DEPRECATED]**). O caminho barato **não usa busca** — a coluna `Video` do export já entrega os IDs.
- **Desktop:** **ADR-0015 aceita** — Windows, macOS, Linux, com a **tela de palco por URL** e a segunda tela como **janela web**, não multi-janela nativa. Ordem **Windows → Linux → macOS**, fora da R1. O desktop também é onde a análise (ADR-0014) e um eventual modelo de stems passam a caber.
- **Risco novo registrado:** `?palco=` amplia a superfície do bootstrap e precisa do **mesmo portão de publicação** (`pode_publicar`) do link de projeção.
- **Precedente externo, medido (insight de 2026-11-22):** o **Open Video Downloader** (`jely2002/youtube-dl-gui`) faz exatamente o caminho "ferramenta do usuário" — **Tauri (Rust) + Vue**, GUI fina sobre o **`yt-dlp`**, autenticação por **cookies do navegador**, **AGPL-3.0**, distribuído inclusive pela **Microsoft Store**, com disclaimer de que **a responsabilidade é do usuário**. **Nenhum código dele entra** (AGPL × Apache-2.0); o `yt-dlp` é **Unlicense**. O caso **reforça** a forma C e confirma que "ato do usuário com credencial do usuário" é padrão técnico.
- **Decodificação de áudio, medida (insight de 2026-11-22):** o `ffmpeg` desta máquina é **Homebrew 9.0.2_1**, **GPL-3.0-or-later** (`--enable-gpl`, com libx264/libx265/svt-av1/vmaf), e **não há duplicata** no disco. O **`ffmpeg-kit`** foi **arquivado em julho/2026** (continuação: **FFmpegKitNext**, só código-fonte). **Symphonia** — Rust puro, **MPL-2.0** já permitido no `deny.toml` — leria mp3/m4a/flac/ogg **sem ffmpeg em plataforma nenhuma**: candidata que **exige ADR** antes de executar.

## Processo · Prova de navegador, locales e piloto automatizado (2026-11-21)

**Status:** 🟢 Telas entregues provadas em navegador real; dois defeitos encontrados e corrigidos; portão da R1 passa a ser automatizado.

### O que foi provado (Playwright + Chromium headless, sobre o build web)
- **Home:** saudação localizada, `núcleo: kentron_ffi 0.0.0` (a ponte wasm responde no navegador) e o botão **Abrir cifra**.
- **Leitor:** seções, acordes alinhados em ouro, seletor `Tom: C` e os três ícones de ação.
- **Transposição:** trocar o tom levou `C G Am F` a `Db Ab Bbm Gb` — transpõe de verdade na tela.
- **Projeção:** fundo escuro, seção e letra grandes; **avanço/volta por toque** mudam `1 / 2` ↔ `2 / 2`.
- **Bootstrap por URL:** `?projecao=<base64>` abriu direto na projeção com a cifra da URL.
- **Copiar link:** o clipboard saiu de vazio para `…/?projecao=<base64 do ChordPro>`.

### Defeitos encontrados por olhar a tela (e corrigidos)
- **Ícones como "tofu":** o `pubspec.yaml` não tinha a seção `flutter:`, então `uses-material-design` estava desligado e a fonte de ícones não era empacotada. Corrigido; o build passou a fazer tree-shake de 1,6 MB → 2 KB.
- **AppBar do Modo Palco claro sobre corpo escuro:** corrigido com `backgroundColor`/`foregroundColor` seguindo o modo, e coberto por teste.

### Decisões registradas
- **Locale de faixa 1:** `pt_BR` foi pedido, mas o `gen-l10n` **exige arquivo-base por idioma** (`pt_BR` sem `pt` faz o gerador abortar) e `es_419` usa região UN M49 que o gerador não trata como país. Ficou `pt`/`en`/`es` com a correspondência explícita no `/AGENTS.md` (`pt` = pt-BR, `es` = es-419), sem duplicar texto.
- **Contrato de arquitetura:** `musicxml` é **stub**, não entrega — o `architecture/README.md` foi corrigido.
- **ADR-0010:** o portão R1-D passa a ser **piloto automatizado** (VM Windows + OBS por Browser Source, duas rodadas simuladas); o uso ao vivo vem depois e realimenta a próxima release. ADR-0002 e ADR-0009 ganharam a nota de emenda, e ROADMAP/plano v2.6 foram alinhados — sem contradição entre eles.

### Evidências
- 30 testes de app; `flutter analyze` limpo; `flutter build web --release` verde.
- Screenshots da prova em `/tmp/kentron-e2e/shots2` e `/tmp/kentron-e2e/shots3` (artefatos locais da sessão).

## Processo · `pt` é pt-BR por gate (2026-11-21)

**Status:** 🟢 Regra do dono virou mecanismo; gate provado nos dois sentidos.

### A decisão
- O dono do projeto fixou: **sem duplicação** de ARB, `pt` segue a ortografia do **português brasileiro**, e isso não é negociável. `en` e `es` ficam como estão.

### Por que virou gate
- Grafia não se defende com aviso. Sem verificação, um "Ecrã" ou um "ficheiro" entra no arquivo brasileiro e o app passa a falar português de Portugal com o usuário brasileiro — e ninguém nota até um usuário reclamar.

### O mecanismo
- `tools/check_arb.py` (o gate `arb` do `pre-push`) reprova marcas de português europeu em `app_pt.arb`: `ecrã`, `secção`, `ficheiro`, `utilizador`, `telemóvel`, `autocarro`, `connosco`, `receção`. `pt_PT` continua livre — é onde a variante europeia mora.

### Provas
- Positivo: verde com os cinco ARBs atuais, incluindo o "Ecrã" do `pt_PT`.
- Negativo: com "Ecrã" injetado em `app_pt.arb`, o gate reprovou apontando a chave (`gearProjectionScreen`) e a palavra; restaurado o arquivo, voltou a passar.

### O dicionário de variantes: uma língua, N variantes, sem duplicar texto
- `tools/variantes.tsv` guarda pares de formas equivalentes (`pt`↔`pt_PT`, `es`↔`es_ES`). É **dado**, não código: acrescentar uma linha muda o gate, sem lista escondida no Python.
- Regra 1 (**bloqueia**): forma da variante no arquivo base. É o que sustenta `pt` = pt-BR.
- Regra 2 (**avisa**): a base carrega forma local e a variante não sobrescreve a chave — é o texto que o leitor da variante leria errado.
- A regra 2 é radar, não gate: dicionário conhece palavras, não julga frases. Pelo método do projeto, verificação que não decide sintaticamente não bloqueia.
- **O radar pagou-se na primeira execução:** apontou que `pt_PT` não cobria `stageProjectNext`/`stageProjectPrevious` — em Portugal, "seção" escreve-se "secção". As duas chaves foram para o `app_pt_PT.arb` e o aviso desapareceu.
- `.githooks/pre-push` passou a chamar o gate `arb` **direto**, não via `run_gate`: aquele guarda a saída e só a mostra quando o gate falha, então o aviso de quem passa nunca apareceria. Provado: com o override removido, o push **autoriza** e imprime os 2 avisos; com "Ecrã" no `pt`, bloqueia com `gate(s) reprovado(s): arb`.


## R4 · Primeiro incremento do motor MIR: análise de áudio real (ADR-0011 aceita, 2026-11-21)

**Status:** 🟢 Entregue como **instrumento de trabalho**, fora do portão da R1. DSP puro, sem modelo, provado em áudio sintetizado e em uma música real.

### A decisão
- O dono pediu o caminho curto: apontar uma música e obter cifra, estrutura e dinâmica **a partir do áudio**, sem consultar repositório de cifras. Como isso é o R4, a governança exigiu ADR antes do terminal — a [ADR-0011](adr/0011-mir-primeiro-incremento-de-analise-de-audio.md) separa o que é entregável agora (acordes, dinâmica, estrutura, todas por DSP) do que exige peso e incremento próprio (**letra** por ASR e **tablatura** por pitch tracking + corda/traste).
- Consequência de escopo: "cifra completa com letra" **não** existe nesta entrega. O que existe é cifra por seção, em ChordPro, com confiança por trecho.

### O que ficou de pé
- `crates/mir_engine`: leitor de WAV PCM sem dependência; dinâmica EBU R128 (pesagem K, blocos de 400 ms com 75% de sobreposição, portão absoluto e relativo, LRA, pico de amostra); STFT com `rustfft`; croma por picos interpolados; acordes por casamento de template com suavização temporal; andamento por autocorrelação da novidade; estrutura por picos de novidade + auto-similaridade do croma com rótulos de repetição.
- CLI `mir` com resumo legível, `--json` e `--chordpro`.
- Segunda dependência externa do workspace: `rustfft` (MIT/Apache-2.0), coberta pelo `deny.toml`. Nenhum modelo, portanto nenhuma linha nova no `models/MANIFEST.toml`.

### Provas
- **Áudio sintetizado** (C–G–Am–F a 120 BPM, com final esmaecendo): 4 testes verdes — ida e volta de WAV, progressão e andamento reconhecidos, introdução/final e cauda mais baixa, cifra sem dígito no tom nem acorde repetido.
- **Contraprova do LUFS contra o `ffmpeg`** — dois medidores independentes no mesmo arquivo: sintético dentro de 1 LU e, no áudio real, **−12,6 LUFS (motor) contra −12,0 LUFS (ffmpeg)**.
- **Áudio real de 400,4 s analisado em 0,77 s** (release). `cargo fmt`, `cargo clippy --all-targets -D warnings` e `cargo test` verdes.
- Sequência detectada na música real: E, B, F#/Gb, C#m/Dbm, A, com um trecho em D/C/G/Em — **I–V–vi–IV em E maior**, a região harmônica certa.

### O que os testes acharam (e por que existem)
- **C3 saía como B**: o bin da FFT (10,8 Hz em 44,1 kHz com janela de 4096) é mais largo que um semitom abaixo de ~180 Hz, e a classe de altura era **truncada** em vez de arredondada. O croma passou a sair de picos com interpolação parabólica.
- **Estrutura degenerada no primeiro áudio real**: mínimo de 4 s cortava a cada troca de acorde (30+ "trechos", todos "refrão"). Mínimo para 15 s, limiar de novidade para 1,5σ e refrão passou a ser o rótulo mais repetido.
- **`{key: B5}` na primeira cifra**: o extrator de fundamental cortava na primeira minúscula, então `Db` virava `D` e o `5` de `B5` entrava como fundamental. Cada um desses virou teste.

### Ressalvas honestas
- **Letra e tablatura não estão entregues.** São incrementos próprios, com peso declarado antes de entrar.
- **Acurácia de acorde em mixagem é moderada e não medida em escala:** a prova foi em **uma** música. A qualidade "5" (power chord) pode ser a disposição real da guitarra ou a terça mascarada na mixagem — o motor não distingue, e o relatório diz "candidato" por isso.
- **Tom estimado é heurística:** devolveu `B` numa música em E maior (é a fundamental mais frequente, não o centro tonal).
- **Pico de amostra, não pico verdadeiro** — nomear diferente seria mentir no relatório.
- O áudio usado na prova foi obtido **fora do repositório** (nenhum downloader foi versionado); o motor consome WAV, e a etapa de aquisição é decisão do dono.


## R4 · Letra na cifra: fonte declarada, alinhamento ao áudio e desenho no app (ADR-0012 proposta, 2026-11-21)

**Status:** 🟢 Entregue e provado de ponta a ponta. A ADR-0012 está **proposta** — o aceite é do dono, porque um ponto dela contraria o pedido original.

### O achado que mudou o desenho
- O pedido era buscar a letra em "fontes oficiais" e cruzar com o áudio, pagando pouco e sem compromisso legal. Medido: **não existe fonte oficial de letra gratuita.** Os provedores oficiais (Musixmatch, LyricFind, Genius, letras do Spotify) são licenciados e pagos, e seus termos **proíbem armazenar ou reproduzir** a letra — exatamente o compromisso que se queria evitar. "Oficial" e "sem custo legal" não convivem hoje.
- O que é barato **e** legítimo: texto do próprio usuário, obra em **domínio público** (corpus embutido, só pré-1900, com autor e ano por entrada) e, no futuro, ASR local com peso declarado.
- O "cruzar com o que o áudio apresenta" é **alinhamento forçado** — técnica que não depende de licença nenhuma: texto conhecido + áudio.

### O que ficou de pé
- `lyrics`: procedência obrigatória, leitura de letra livre/ChordPro, corpus de domínio público com regra de entrada escrita no arquivo, **frases vocais** por energia 200–3500 Hz e alinhamento das linhas com **confiança por linha**.
- `sheet`: a cifra vira `notation_bundle::chordpro::Song` — o acorde é colocado na **sílaba** que o tempo dele indica, e o texto é escrito por `chordpro::write`. O formato do app é o mesmo por construção; **nenhum binding novo** foi preciso.
- CLI: `--letra`, `--hino`, `--listar-hinos`, `--frases-vocais`.
- Fixture única (`crates/mir_engine/tests/fixtures/cifra-com-letra.cho`): o teste dourado do motor fixa o arquivo e o teste de Flutter desenha **esse mesmo arquivo** pela ponte real. Se o formato mudar, os dois lados quebram juntos.

### Provas
- **Rust: 11 testes.** Procedência e recusa do corpus no sentido negativo (o hino protegido **não** está lá), sílaba ("San-to", não "Sa-nto"; "Bra-vo" com o `r` na sílaba certa), alinhamento casando com quatro blocos cantados, ida e volta pelo parser do app (`write` → `parse` devolve a mesma música) e fixture dourada.
- **App: 32 testes de Flutter**, incluindo o núcleo devolvendo a letra com acordes por cima e a **tela do Modo Palco desenhando letra e acorde** sobre a cifra do motor.
- **Detector de frase vocal medido em três desenhos.** Pico global: **1 frase de 385 s em 400** na música real (inútil). Média local causal: no sintético **não achava o primeiro bloco** (nível constante nunca fica 15% acima da própria média) e truncava as frases em 2,8 s. Máximo recente: **4 frases casando exato** com os 4 blocos cantados e **63 frases cobrindo 302 s de 400 s** na música real, de 1,5 a 5,8 s cada — escala de linha cantada.

### O que o processo de teste pegou (e valeu a sessão)
- **Minha síntese estava errada:** a tríade era tocada em **sequência**, e o detector lia três acordes onde havia um (fixture saía `[F][A5][Dsus4]`). Corrigido para tríade sustentada — a fixture passou a trazer a progressão real, C, G, Am e F.
- **Formante senoidal é nota:** 900 Hz ≈ Lá 5 injetava um A no croma e o acorde de Dó saía `Am7`. Virou ruído de banda larga.
- **A conferência procurava texto contíguo** num arquivo onde os colchetes interrompem a letra (`[C]Ama[G]zing`): passou a conferir o texto que o parser separa — o que o app desenha.

### Ressalvas honestas
- **Alinhamento por frase é aproximado**, não fonema a fonema: sem modelo acústico não há como amarrar sílaba a instante. Por isso a confiança por linha existe.
- **Música protegida cuja letra o dono não tenha:** sai o **esqueleto** (onde cada linha cai, seção e dinâmica), **não** as palavras. É limitação declarada, não defeito.
- Detector calibrado em **dois** casos; o repertório é medição pendente (PENDING).
- O tom estimado continua heurístico (devolveu `Am` na fixture em Dó).

## R4 · Comparação medida contra uma cifra humana (2026-11-21)

**Status:** 🟢 Medição feita e registrada. Um erro real encontrado e corrigido por causa dela.

### O que foi comparado
O dono trouxe uma **cifra feita à mão** da mesma gravação analisada no incremento 1 — trabalho humano de audição e notação, com harmonia, estrutura e tablatura. A cifra e a letra **não entram no repositório** (conteúdo de terceiro); ficam o método e os números.

A comparação precisa ser lida com o cuidado certo: a cifra humana descreve **o que o músico toca** (com nome de acorde, inversão e tensão); o motor descreve **o que está soando**. São verdades diferentes, e é por isso que as duas se completam em vez de uma corrigir a outra.

### O que o motor achou e o gabarito confirma
- **Cobertura de fundamental 8/8:** todos os centros que o gabarito usa (`C, C#, D, E, F#, G, A, B`) aparecem na detecção.
- **A modulação:** o gabarito traz um Solo 2 em `Am C G D/F#`; o motor marca um trecho de área harmônica distinta em **264–294 s** com `Cmaj7, G, D, A, Em7`. Ninguém disse ao motor que havia modulação ali.
- **Menores onde há evidência:** `F#m` → `Gbm7/Gbm`, `C#m7` → `Dbm7`, `Bm` → `Bm7`. E o `E7M` do gabarito aparece como `Emaj7`, o `B4` como `Bsus4`.

### O que o motor não entrega — e por quê
- **Tablatura de solo:** fora do escopo declarado (ADR-0011). Exige pitch tracking e casamento de corda/traste.
- **Inversões** (`E/G#`, `D/F#`, `B/D#`): o motor detecta **conjunto de classes de altura**, não a nota do baixo. Estrutural — exige o baixo isolado (stems).
- **Notação de tensão** (`2`, `4`, `7M`): sai como `sus4`/`maj7`/`5`. Os conjuntos se sobrepõem; o *nome* não.
- **Tom:** o gabarito declara `E`, o motor disse `B`. A área harmônica é de E maior; o palpite de tom é heurística de fundamental mais frequente.
- **`Am` lido como A maior** no trecho modulado: a terça menor do A não foi resolvida ali.

### O erro que a comparação pagou
O gabarito mostra que os acordes desse repertório **têm terça** (`E7M`, `F#m7`, `C#m7`, `Bm`). O motor estava entregando 45% dos trechos como potência (`5`). A pergunta certa não era "melhorar o detector", era **medir** se a terça está no áudio ou se está sendo descartada:

- razão terça/fundamental nos 91 trechos rotulados `5`: **mediana 0,28**, e em **80%** deles abaixo de 0,4.

Conclusão medida: na maior parte **a terça não está audível** — o `5` é a leitura honesta, e forçar maior/menor ali seria inventar. Nos 20% em que a terça existe, o template de duas notas ganhava por diluição do croma. A regra `chords::com_terca` passou a exigir **terça acima de 0,4 da fundamental** para dizer o acorde inteiro: **6 trechos** mudaram de potência para acorde completo, e nenhum outro ganhou terça que não tem.

### Leitura honesta do conjunto
Não é mágica: é DSP sem modelo, **0,77 s para 400 s**, acertando o esqueleto harmônico inteiro, a estrutura e uma modulação — e falhando exatamente onde a informação não está no áudio (terça mascarada, baixo, digitação). O que falta é o que exige mais que DSP: **separar instrumentos** (stems) para recuperar terça e baixo, e **pitch tracking** para tablatura. Isso é o portão da R4 que segue de pé (spike S1 + peso no `MANIFEST`).

## ADR-0012 · Crédito não é licença: o argumento do dono, com resposta (2026-11-21)

**Status:** 🟡 Argumento registrado; a ADR segue **proposta** (o aceite é do dono).

### O argumento, do jeito que veio
O dono observou que a live da banda é derrubada quando executa música sem os créditos dos artistas originais — e que isso é justo. Daí: se eu informo na tela (ou na transmissão) quem detém o direito, o que diferencia extrair o texto **do áudio** de obtê-lo de **arquivo ou link**? Não seria a mesma coisa?

### Por que não é a mesma coisa
- **Crédito e licença são direitos distintos.** Crédito cumpre o **direito moral** (paternidade). **Reprodução** e **comunicação ao público** — tela, projeção, transmissão — são **direitos patrimoniais**, e é isso que a autorização tem de cobrir. Quem credita e não licenciou continua sem licença.
- **A derrubada tem duas origens diferentes, e isso explica a assimetria que o dono notou:** a plataforma exigindo identificação/lincenciamento da obra, e o **Content ID** casando o **fonograma**. O que cai, no segundo caso, é a **gravação do titular** — por isso a banda ao vivo costuma passar e a gravação original não.
- **A letra é obra autônoma**, protegida à parte da melodia e do fonograma. Extrair o texto cantado — por ouvido, por OCR ou por ASR — produz uma **cópia** dela. O meio não muda a natureza do ato; "é praticamente transcrição" descreve o ato, não o defende.

### O que o argumento acertou
O dono está certo em um ponto que importa: **a diferença entre os caminhos não é a "fonte", é de quem é o ato.** E há um caminho que ele **já tem** e resolve o caso da igreja: a **licença coletiva** (CCLI e equivalentes), que autoriza reproduzir e projetar letra. Com ela declarada, o app deixa de ser fonte concorrente de letra e passa a ser **ferramenta do licenciado** — e o motor agrega o que o texto sozinho não tem: alinhamento ao áudio, dinâmica por linha, estrutura e tempo.

### Consequências registradas
- ADR-0012 emendada: o **argumento do crédito fica escrito com a resposta** (para não voltar como "melhoria óbvia"), o passo 1 da decisão passa a nomear **letra sob licença declarada do usuário**, e a ressalva é explícita: **não é parecer jurídico**.
- PENDING ganhou a proposta que operacionaliza a emenda: a cifra carregar `{lyrics_license: ...}` e um relatório de uso por música — que é justamente o que a licença coletiva exige de quem projeta e transmite. Formato é decisão do dono; o motor não arbitra licença.
- Nada disso muda o que o ASR faria: ele continua atrás de decisão de peso **e** de licença, porque é o caminho em que o **produto** passa a ser quem reproduz.

## ADR-0012 aceita e emendada: dois eixos de procedência e extração pelo usuário (2026-11-21)

**Status:** 🟢 **Aceita pelo dono**, emendada no mesmo dia e implementada. 15 testes de Rust verdes e o app segue verde.

### O que o dono decidiu
1. **Aprovar a ADR-0012.**
2. **Obra e gravação são eixos distintos:** louvor de domínio público (hinário, Cantor Cristão, Harpa Cristã, clássico, folclórico) tem a **obra** informada como tal — mesmo quando a gravação é de ontem e vem de link. "A música/letra é de 1822 e a gravação é de ontem."
3. **Extrair letra do áudio é necessidade real**, e o que sustenta o uso é ficar claro que **quem fornece é o usuário** — a extração é ato dele —, com a cifra resultante **privada no grupo da banda**.

### O que foi implementado
- **`Obra` e `Fonograma` como tipos separados**, com a regra explícita de que **gravação não tem veredito de domínio público**: a categoria não existe do lado do fonograma. Uma gravação de 2024 de obra de 1822 é registrada com **titular** — é o que a cifra passa a dizer.
- **`veredito_pd` com três estados e a regra no texto**, por jurisdição: Brasil por **vida do autor + 70 anos** (Lei 9.610/98, art. 41, contados de 1º de janeiro do ano seguinte ao falecimento); EUA por **publicado antes de 1930**. **Ficha incompleta devolve `Indeterminado`** — e indeterminado não é "pode".
- **A armadilha da tradução virou dado:** a ficha carrega `tradutor`/`tradutor_morte`, e a obra traduzida é julgada **pelo tradutor**. É o que impede um hinário de 1922 de passar como se a tradução de 1980 fosse de 1922.
- **Extração pelo usuário como origem própria** (`ExtraidaPeloUsuario`), com **escopo `grupo`** e **`pode_publicar` reprovando** a publicação. Não existe variante de origem para extração feita *pelo produto*: o enum não aceita — decisão de tipo, não de prosa.
- **Como identificar**: `--ficha` calcula o veredito por jurisdição a partir dos campos que o usuário informa; `--auditar-corpus` confere cada ficha do corpus; `--listar-hinos` mostra as fichas com o veredito. O caminho é **ficha conferida**, nunca adivinhação.

### Provas
- `obra_de_1822_com_gravacao_de_ontem_nao_vira_gravacao_livre` — obra de domínio público **nas duas jurisdições** (vida de 1868 + 70; publicação anterior a 1930), gravação com ano e titular próprios, e **tradução recente protegida** no Brasil e `Indeterminada` nos EUA por falta do ano de publicação da tradução.
- `ficha_incompleta_nao_vira_dominio_publico`, `obra_recente_nao_passa_por_dominio_publico` — o negativo do verificador.
- `extracao_do_usuario_bloqueia_publicacao` — o portão reprova, e a cifra nomeia de quem é o ato.
- Fixture regenerada com os dois eixos visíveis: `{work_status: domínio público (vida de John Newton (1807) + 70 anos)}`, `{recording_source: …; 2026; titular: …}`, `{lyrics_scope: público}`.
- Corpus auditado em teste: todas as fichas resolvem domínio público nas duas jurisdições.

### Ressalvas
- **Hinários brasileiros não entraram**, e é deliberado: cada hino exige a **ficha do tradutor**. A ferramenta está pronta; o trabalho é de conferência.
- **A extração em si ainda não existe** — falta o peso no `models/MANIFEST.toml`. O que foi entregue é o enquadramento (responsabilidade + escopo), que era o que faltava para o caminho ser previsto sem pôr o produto no lugar do titular.
- **O app ainda não honra `lyrics_scope`** na exportação e no link de projeção: hoje o portão mora no motor.

## R1 · A agenda do culto vira o relatório de uso (ADR-0006 emendada, 2026-11-21)

**Status:** 🟢 Emenda aceita, implementada e provada. 17 suítes de Rust verdes.

### O que o dono respondeu — e por que isso redesenhou o pedido
Eu pedi três formatos; ele respondeu com a realidade:

- **Não existe relatório de uso.** O que existe é **agenda por culto/evento**, **uma playlist por evento**, músicas que **repetem** e, quando repetem, **nem sempre na mesma versão**.
- **Não existe formato de licença** — e o repertório passa de **1000 músicas diferentes por ano** (Cantor Cristão e alguns da Harpa Cristã somados a Fernandinho, Projeto Sola, Aline Barros, Renascer Praise). **Enumerar é inviável.**

Duas conclusões mudaram o desenho: o relatório **não pode pedir hábito novo** — tem de sair do que a equipe já mantém —, e o problema **não é listar o repertório**, é **classificar o que se canta**.

### O que foi implementado
- **A agenda é o registro**: `Setlist` deixou de ser uma lista e virou o **evento** — data, tipo (culto/ensaio/evento) e entradas com **versão** e **tom**.
- **Versão como campo de primeira classe**: a obra se repete, a versão muda. Sem isso, duas execuções diferentes viravam a mesma linha — e o relatório mentiria sobre o que a banda tocou.
- **`relatorio_de_uso`** por obra (execuções + versões) e **`--relatorio-uso <pasta>`**, que cruza a agenda com a **ficha** da obra e separa **domínio público por ficha** de **sem ficha**.
- **`schema_version` 2 com passo de migração de verdade** — o primeiro passo real da cadeia que a ADR-0006 previu: agenda v1 (id solto) vira execução **sem versão inventada**.

### A saída, medida em bundle real
```
eventos: 2 · execuções: 5 · obras distintas: 3

  2×  Amazing Grace              2× (versão não declarada)
  2×  Essência da Adoração       1× álbum · 1× acústica
  1×  Santo, Santo, Santo        1× (versão não declarada)

classificação (ADR-0012) — domínio público por ficha: 1 · sem ficha: 2
```

### O que isso resolve, concretamente
- **A lista de fichas vira finita e priorizada pelo uso**: em vez de conferir os ~400 hinos do hinário, confere-se o que a igreja **de fato canta**, na ordem em que canta.
- **A dúvida de licença ganha dado**: "das músicas deste culto, estas são de domínio público (com a regra) e estas estão sem ficha". Sem ficha, o motor **não afirma** nada — nem público nem protegido.
- **A versão distingue o que se confundia**: a mesma obra em dois cultos, em arranjos diferentes, aparece como duas execuções — que é o que a licença coletiva exige registrar.

### Ressalvas
- **O app não tem tela de agenda**; o modelo, a persistência, a migração e o relatório existem e são provados.
- O **formato de licença continua decisão do dono**, e o projeto não inventa um. O que ele recebeu é a informação para decidir, não uma decisão tomada por mim.
- `load_refuses_a_newer_schema` precisou acompanhar o bump do schema — teste calibrado por constante, não por número solto.

## ADR-0012 · Fronteira de produto e o repertório real medido (2026-11-21)

**Status:** 🟢 Medição feita, fronteira escrita. Nada de código mudou — e isso é o correto: aqui era hora de medir antes de construir.

### A fronteira que o dono fixou
> "É **entrada de usuário**, não que o produto decida sobre isso ou repertório."

Repertório e versão **são do usuário**. O produto mede, posiciona e declara procedência — não escolhe o que se canta, não diz qual versão vai ao ar, não substitui a equipe. Escrito na ADR com o número que sustenta a decisão.

### O que o repertório real mostrou (313 linhas exportadas)
- **299 títulos distintos · 295 obras distintas** normalizando `(Ao Vivo)`/`(Live)`/`- Part. X` · **156 artistas**.
- **O export já carrega os dois eixos da ADR-0012**: obra (`Song name`+`Artist`), versão (`Album`/`Version name`/`Version notes`), **fonograma com link em 299 das 313 linhas**, tom (293) e BPM (224). O modelo do produto **casou com o que a equipe já preenche** — sem campo inventado.
- **244 linhas trazem a nuance de execução no próprio texto** ("Masculino: A / Feminino: D"): é exatamente o que o dono pediu para preservar na primeira mensagem, e agora tem lugar formal (`Execucao.versao` + `Execucao.tom`).
- **O corpus de domínio público classifica 0 das 313.** Ele é de hinos ingleses pré-1900; o repertório é português.

### As duas coortes — e por que a distinção importa
| Coorte | Linhas | O que resolve |
|---|---|---|
| Hinário (Cantor Cristão, Harpa) | **10** | **ficha do tradutor** → veredito de domínio público, com a regra |
| Contemporâneo | **303** | **atribuição + decisão de licença do dono**; nenhuma ficha torna essas obras livres |

Dizer isso é o oposto de vender magia: `SEM FICHA` será a resposta da maior parte do repertório, e **não é falha do motor** — é a natureza daquelas obras.

### Correção de escala (minha, não dele)
Eu havia lido "mais de 1000 músicas" como tamanho de repertório; são **execuções por ano**. O repertório limpo é de **~300 obras**. Consequência prática: o esforço de ficha saiu de inviável para **factível**, e a lista priorizada pelo uso (`--relatorio-uso`) diz por onde começar.

### Artefato para a próxima rodada
Planilha de campanha em `/tmp/kentron-repertorio-campanha.tsv` (dado do dono, **fora do repositório**): título, artista, versão, notas de versão, tom, vídeo, coorte e colunas vazias de ficha (autor, ano, falecimento, base) para preencher. As 10 linhas de hinário vêm primeiro.

## ADR-0012 · Sem catálogo, repertório móvel e obra derivada (2026-11-21)

**Status:** 🟢 Decisões registradas e modeladas; 17 suítes de Rust verdes.

### O que o dono corrigiu
1. **Meu enquadramento de escala estava incompleto, não errado:** o repertório **já teve mais de 1000 obras**; as 313 de hoje vêm de um enxugamento que acontece (na intenção a cada 6 meses, na prática ano a ano), e as **execuções** é que são numerosas. Ou seja: **o repertório anda** — e nada no produto pode assumir catálogo estável.
2. **"A ideia é o produto nascer sem catálogo"**, com onboarding explicando o funcionamento e o usuário o alimentando.
3. **Transcrever a letra do áudio é o caminho principal**; letra fornecida é **opção** para quando a versão muda frases.
4. **O caso "Maravilhosa Graça" → "Tremenda Graça"**: mesmo sentido, versos, poesia e música; **título e frases mudam**. Não é o mesmo caso de tradução nem é a mesma obra.

### O que isso produziu
- **O corpus não é catálogo**: é **tabela de referência de ficha**, que só responde quando o usuário traz a obra. Escrito na ADR — evita que alguém (inclusive uma sessão futura) o trate como repertório sugerido.
- **O relatório é foto datada de repertório móvel**; o que se acumula é **histórico de execução**, e **ficha conferida não expira** (obra que sai pode voltar).
- **Obra derivada ganhou modelo:** `adaptador`/`adaptador_morte` (o campo que era `tradutor`, porque **tradução é o primeiro caso de adaptação**) e **`obra_original`** — vínculo, não fusão. O caso geral que o dono descreveu (4 acordes de obra livre com frases novas) fica explícito: **a obra original pode ser livre e a adaptação, não**.
- **O ASR ganhou um argumento técnico que eu não tinha visto:** para obra derivada, **é a única fonte**. Nenhuma base oficial tem "Tremenda Graça"; o áudio tem. Isso reforça a prioridade que o dono deu.

### Provas
- `adaptacao_com_frases_novas_e_obra_propria_e_nao_herda_o_veredito`: original de 1779 → domínio público; adaptação com adaptador falecido em 2015 → **protegida**, com a regra nomeando o **adaptador**.
- Demonstração no CLI: mesma obra dá `domínio público (vida de Autor Antigo (1807) + 70 anos)`; a adaptação dá `protegido (vida de Adaptador da equipe (2015) + 70 anos)` e, nos EUA, `indeterminado — obra derivada: falta o ano de publicação da adaptação`.

### Ressalvas
- **Onboarding não existe** (PENDING): a decisão é o produto nascer vazio e explicar; a interface não foi feita.
- **ASR não implementado** — falta o peso no `MANIFEST`. O enquadramento (ato do usuário, escopo privado, `pode_publicar`) está pronto e provado.
- A **titularidade da adaptação feita pela própria equipe** tem modelo, mas ainda não tem fluxo: quando a equipe adapta, ela é a titular, e isso precisa aparecer na ficha sem eu presumir por ela.

## ADR-0012 · Como o Letras.mus.br / Cifra Club licencia — investigado nos Termos de Uso (2026-11-21)

**Status:** 🟢 Investigação concluída com evidência primária (os próprios Termos de Uso e a Política de Privacidade).

### Como a leitura foi feita (e o que ela custou)
A borda **Akamai** (`errors.edgesuite.net`) recusa clientes automatizados: **HTTP 403** no `fetch`, no `curl` local e **até no Chromium headless**, e também das máquinas da LAN (`playwright` 192.168.6.221, `lab`). Com **navegador visível** e **sem stealth, sem user-agent falso, sem trocar de rota**, as páginas abriram (HTTP 200). Li **uma vez cada** documento; da página de letra extraí **apenas o rodapé de atribuição** — nenhum verso. Os scripts ficaram em `/tmp` (fora do repositório) e **não serão versionados**: manter no repo uma ferramenta que lê site que proíbe extração é convite a mau uso.

### O que os termos dizem, literalmente
- **"somos meros 'provedores de aplicações', nos termos do Marco Civil da Internet… Não nos cabe lançar ou postar qualquer conteúdo nos nossos sites… sendo a postagem de conteúdo, portanto, uma faculdade exclusiva dos nossos usuários. Por essa razão, como meros provedores, não nos responsabilizamos pelos conteúdos postados pelos usuários. Isso fica a cargo deles."**
- **"Em relação aos direitos autorais, nós pressupomos que você lançará em nossos sites unicamente conteúdos livres e/ou licenciados… Nossa responsabilidade se limita a retirar conteúdos do ar sempre que viermos a receber uma ordem judicial nesse sentido, nos termos do Marco Civil da Internet (art. 19)."**
- **"Não nos responsabilizamos por eventual violação de direitos da personalidade, direitos autorais, direitos conexos e direitos de marca… decorrente de qualquer conteúdo postado por usuários."**
- Procedimento de retirada: notificação por e-mail com as URLs e prova de titularidade; **"Retirar o conteúdo do ar antes de receber uma ordem judicial é uma prerrogativa, um direito nosso, não propriamente uma obrigação."**
- Compromisso do usuário: **nunca** "usar quaisquer métodos de prospecção ou métodos semelhantes de **extração de dados**".
- **Acervo:** não há cláusula de licenciamento de obra de terceiro **nem de cessão de direito ao assinante**; a propriedade intelectual citada é a **da plataforma** (softwares, cursos, marcas), expressamente **não cedida** ao usuário.

### A resposta à pergunta do dono
**Não existe licença de letra nesse modelo.** Existe: **(1)** presunção de que quem envia tinha o direito; **(2)** limitação da responsabilidade da plataforma à retirada após ordem judicial (Marco Civil, art. 19); **(3)** isenção expressa; **(4)** canal de notificação. Um acervo de **3,9 milhões** de letras não é resultado de 3,9 milhões de acordos — é resultado disso. E o rodapé que o dono encontrou (**"Enviada por {usuário}… Revisões por 10 pessoas… Essa informação está errada? Nos avise"**) é a operação desse modelo em campo.

**Assinatura:** vende **serviço** — sem anúncios, offline, cursos, treino de idioma. Nada cede direito sobre música. Detalhe revelador: ao cancelar, **até o conteúdo já baixado é bloqueado**.

### O que isso confirma no projeto
- O **modo teatro / tela cheia** que o próprio Letras oferece mostra o desenho regulatório aceito no mercado: **a ferramenta entrega a exibição; a responsabilidade é de quem a usa.** É exatamente a escolha da ADR-0012.
- O caminho lícito para acervo de terceiro é **permissão pedida, concedida e creditada** — como no meio hinológico ("© Bill H. Ichter — **permissão concedida** à página Hinologia Cristã"; "dados **cedidos gentilmente** por D. Betty Antunes de Oliveira").
- Raspar segue **proibido pelo próprio contrato** deles e desnecessário para nós: derivamos a cifra do áudio e recebemos a letra do usuário sob a licença dele.

## ADR-0012 · Letras.mus.br é da Vignoli, e a assinatura proíbe exibição pública (2026-11-21)

**Status:** 🟢 Investigação fechada com os dois documentos em mãos. Correção importante ao registro anterior.

### O que o dono notou, e estava certo
Ele não achou nada sobre o Letras nos termos que colou — porque **aqueles termos são do Cifra Club**. Fui ao rodapé do Letras e existe documento **próprio**: `/aviso-legal.html`, "Termos de uso e política de privacidade do LETRAS.MUS.BR", assinado por **Vignoli Comunicação Ltda.** — **empresa diferente da Studio Sol**.

### A cláusula que fecha a discussão da projeção
> *"O conteúdo da assinatura é protegido por direitos autorais e disponibilizado mediante **licença limitada, individual, intransferível e exclusivamente para uso pessoal e não comercial**. É vedada sua reprodução, distribuição, **exibição pública**, modificação ou uso comercial sem autorização expressa da Vignoli ou dos respectivos titulares de direitos."*

E a blindagem de conteúdo de usuário, na mesma linha do Cifra Club: *"somos meros 'provedores de aplicativos'… A postagem de conteúdo é, portanto, uma faculdade exclusiva dos nossos usuários"*; *"Postagens devem conter apenas material próprio ou devidamente licenciado"*; *"Nossa responsabilidade se limita a retirar conteúdos do ar… ordem judicial… Marco Civil (art. 19)"*; e ainda removem sem ordem judicial em "violação grave de direitos".

**Consequência dura e clara:** a assinatura do Letras **não cobre** — e **proíbe** — projetar a letra em culto ou transmissão. Não é zona cinzenta: está escrito. O modo teatro que eles oferecem serve para ouvir/ler no dispositivo, sob licença pessoal; a exibição pública é do usuário, com a licença dele.

### Modelo de ASR: o que existe, e o que o `MANIFEST` barra
O dono escolheu **`medium` por padrão com `large`/`turbo` opcional por dispositivo** — registrado — e perguntou por alternativas, citando **`lfm3-audio:2b`**.

- **LFM3-Audio-2B (LiquidAI) existe** e é bem interessante: **2B** parâmetros, **any-to-any** (ASR + compreensão de áudio + **TTS**/voz), **português entre os idiomas**, feito para **rodar local em laptop/edge**, com builds **GGUF (incl. mmproj), ONNX, MLX, CoreML e LiteRT**, ~3,5 GB em BF16, e métricas de ASR publicadas (ESB/Open ASR em inglês; FLEURS multilíngue incluindo português).
- **Mas o portão de licença é decisivo:** os pesos estão sob **"LFM Open License v1.0"** — licença **customizada** (`license: other`), com *Commercial Use* condicionado a **receita anual abaixo de US$ 10 milhões** e **exceção para organização sem fins lucrativos qualificada** em uso não comercial. O `models/MANIFEST.toml` hoje aceita **só** as licenças do `deny.toml` — logo o LFM3 **não entra sem decisão explícita do dono** (aceitar como provedor opcional do usuário, excluir, ou emendar a política de pesos por ADR). Isso é exatamente para o que o MANIFEST existe.
- **Sinergia de desenho que reduz o requisito:** o transcritor **não precisa** devolver timestamps — o motor já acha as **frases vocais** por DSP e alinha as linhas nelas. Um modelo que só devolve texto serve; o tempo vem de nós.

### Decisões e caminhos registrados
- **Spike antes de adotar peso**: `medium` e `large/turbo` numa música com letra conhecida, medindo **WER em português cantado, tempo e memória**. Sem isso, é chute — e a alucinação (linha repetida, verso inventado, refrão em loop) só se revela na escuta.
- **Longo prazo:** as correções do usuário **viram dataset** — e é o argumento mais forte para capturá-las desde o primeiro dia. Um ajuste fino sobre o repertório e as adaptações dele tende a superar qualquer modelo de prateleira, e os dados são **dele**.
- **Hinário impresso confirmado** pelo dono (letra, cifra, partitura, tablatura): o **índice de autores/tradutores está nele**, e é a `base` da ficha. Regra de bolso: **tradutor falecido até 1955 → domínio público no Brasil hoje**.

## R4 · Spike de ASR medido e minuta do termo de uso (2026-11-21)

**Status:** 🟢 Custo medido com número; **acurácia pendente** (falta áudio com letra conhecida) e **medição em smartphone pendente** — exigência do dono.

### Moises: o concorrente mais próximo, e o que ele ensina
- Ferramentas anunciadas: **Stem Separation** (até 27 tipos de stem), **Chord Finder**, **Lyric Transcription**, Speed Changer, Moises Studio. Ou seja: **ele monta cifra e transcreve letra a partir do áudio** — é o concorrente direto do nosso caminho.
- **Postura de licenciamento, nas palavras dele:** *"we only train our models on licensed materials. We never train on any music without the owner's full approval. It's important to us that musicians and other rights holders are paid for their work"*, e no FAQ: *"Moises will never train on your data."*
- **Declarações exigidas do usuário (§11.7):** *"you must not Submit User Content if you are not the owner of or are not fully authorized to grant rights in all of the elements… Moises disclaims any and all liability in connection with User Content. You are solely responsible for your User Content and the consequences of providing [it]"*.
- **Propriedade:** o usuário **retém** direitos sobre o conteúdo **e sobre o "Output"** (incluindo stems, transcrições, análises), com a ressalva de que a lei varia para conteúdo assistido por IA.
- **Cláusula §12.3 (Real-Time Stem Separation)** é o retrato mais claro do setor: uso **pessoal**, *"you may process only audio that you own or have all rights, licenses…"*, e **"Moises does not grant you any rights in third-party content nor authorize you to separate, reproduce, perform, route, record, distribute, or otherwise use any third-party content"** — e o processamento é **local no dispositivo**.
- **Rede de segurança deles:** mantêm uma **coleção curada e licenciada** ("Moises Collection") para demonstração, proibindo usá-la para treinar modelos ou exportar.
- **Leitura honesta:** eles resolvem isso sendo **grandes e pagando licença de treino**, e empurrando responsabilidade para o usuário no conteúdo. Nós resolvemos sendo **locais, sem catálogo e sem treino com dado de usuário** — mais barato e mais defensável, e a nossa ADR-0012 já era exatamente isso.

### Spike de ASR: custo medido (música de 400 s, português cantado, Mac/Metal, `whisper.cpp`)

| Modelo | Disco | Tempo | Memória máx |
|---|---|---|---|
| `tiny` | 78 MB | 11,5 s | 341 MB |
| `base` | 148 MB | **2,6 s** | 485 MB |
| `small` | 488 MB | 10,8 s | 935 MB |
| `medium` | 1.463 MB | 17,1 s | **2,3 GB** |

**Dado que importa mais que a tabela: o modo de falha, medido.** Duas métricas cruas por modelo — quantos segmentos foram rotulados como música (`[música]`, ou seja, **não transcritos**) e a **maior sequência de linhas idênticas seguidas** (loop de invenção):

| Modelo | Segmentos | `[música]` | Loop máx (linhas) | Palavras |
|---|---|---|---|---|
| `tiny` | 95 | 3 | **82** | 555 |
| `base` | 26 | **12** | 6 | 234 |
| `small` | 90 | 0 | 13 | 515 |
| `medium` | 95 | 0 | **4** | 322 |

Leitura honesta: o `tiny` repetiu a **mesma linha inventada 82 vezes seguidas** (os 4,5 minutos medidos antes); o `base` **deixou 12 dos 26 segmentos como "[música]"** (não transcreveu metade); o `small` cobre o canto mas ainda **encadeia 13 repetições**; o **`medium` é o primeiro que não joga trecho em "[música]" nem entra em loop longo** — o que sustenta com dado a escolha dele como padrão. Ressalva: **isto é métrica de modo de falha, não de acurácia** — menos palavras pode significar verso pulado. A acurácia exige letra conhecida (WER), ainda pendente.

**Falha do meu harness, registrada:** a primeira execução do `medium` abortou porque o gatilho de espera disparou **32 MB antes do download terminar** e o whisper carregou arquivo truncado. Corrigido e remedido — número acima é do arquivo íntegro (1.533.763.059 bytes).

Cuidado metodológico registrado: no mesmo modelo, **quanto mais ele alucina, mais tempo leva** (o `tiny` gastou mais que o `base` porque inventou minutos de texto).

### Minuta do termo de uso
Criada em [`docs/legal/termo-de-uso.md`](legal/termo-de-uso.md) com 14 cláusulas e **fundamento rastreável cláusula a cláusula** (quadro "Fundamentos"), incluindo: declarações e garantias do usuário, escopo privado por padrão, sem garantia de exatidão (§7.2 — ancorada na medição acima), isenção e indenidade, canal de notificação com prova de titularidade, registro do ato e a cláusula que não se omite: **"este termo não substitui licença de titular"**. Marcada como **minuta para revisão jurídica**, com `<...>` onde falta decisão do dono. Categoria nova declarada no índice documental (`README.md` deste diretório, seção `legal/`).











## R4 · Spike de ASR em três músicas reais, e as primeiras fichas do hinário (2026-11-21)

**Status:** 🟢 Custo **e** qualidade medidos em material real. O dono mandou os MP3 e as fotos do hinário impresso.

### As três músicas escolhidas, e por quê
| Papel no teste | Música | Duração |
|---|---|---|
| **Âncora (WER)** | *Essência da Adoração* — David Quinlan e Mari Rocha | 400 s |
| **Repertório real** | *Galileu* — Fernandinho (está na planilha do repertório) | 315 s |
| **Outro estilo** | *Incondicional* — Oficina G3 (banda, mixagem densa) | 258 s |

A âncora foi escolhida porque **a letra dela já estava em contexto** — o dono colou a cifra completa do CifraClub numa mensagem anterior —, o que dá verdade de referência legítima sem material novo. **Descoberta no caminho:** este MP3 é **a mesma gravação** que o link do YouTube do primeiro incremento: LUFS integrado idêntico (**−12,6**), duração idêntica (400,4 s) e mesma curva de dinâmica. A música que eu analisei às cegas no começo tem nome: *Essência da Adoração*, David Quinlan e Mari Rocha.

### Custo (Mac/Metal, `whisper.cpp`)
| Música | `small` | `medium` |
|---|---|---|
| âncora (400 s) | 9,1 s / 974 MB | 16,2 s / 2.307 MB |
| repertório (315 s) | 4,6 s / 964 MB | 18,7 s / 2.336 MB |
| banda (258 s) | 3,9 s / 984 MB | 9,9 s / 2.272 MB |

**`medium` roda a ~25× o tempo real** → o repertório inteiro (313 músicas × 5 min) sai em **~63 min de CPU neste Mac**. O gargalo não é tempo: é **memória — 2,3 GB de pico**, que é o que decide no smartphone.

### Qualidade: o que o número mostra (e o que ele não mostra)
- **Na âncora**, WER do bloco conhecido (pré-refrão, 31 palavras): **3% no `small` e 10% no `medium`** — os dois transcrevem bem o canto; a diferença nesse tamanho de bloco não é sinal.
- **`repertorio-small` classificou a música inteira como "[música]"** — **25 de 25 segmentos**, apenas 27 palavras transcritas —, enquanto o **`repertorio-medium` produziu 263 palavras com 1 único "[música]"**. É o achado que **sustenta a escolha do dono com dado**: em material de repertório real, o `small` pode simplesmente não transcrever.
- Loops caíram muito em relação ao `tiny`/`base` (1 a 4 linhas idênticas, contra **82** do `tiny`): a alucinação em loop é fenômeno dos modelos pequenos.
- **Ressalva metodológica registrada:** o WER de bloco só vale para a música cuja letra se conhece. Os 90–94% medidos nas outras duas **não são qualidade** — são a ausência daquele bloco nelas. Reportar isso como nota seria mentir.
- **Cuidado de pipeline:** o WAV de 16 kHz serve para a ASR, **não** para a análise musical — o mesmo áudio deu 133,9 BPM em 16 kHz contra **129,2 BPM** em 44,1 kHz. Análise roda na taxa original.

### As primeiras fichas lidas do hinário impresso (fatos, sem letra)
O **Cantor Cristão Cifrado (2011)** imprime a ficha **em cada hino**: `Autoria:`, `Tradução:`, `Melodia:` — **com anos de nascimento e falecimento**. Três páginas fotografadas:

| Hino | Título | Autoria | Tradução | Melodia | Veredito |
|---|---|---|---|---|---|
| 01 | Antífona | Maxwell Wright (1849-1931) | — | William H. Monk (1823-1889) | **domínio público** (BR: 1931+71 = 2002) |
| 03 | Louvor ao Senhor | William E. Entzminger (1859-1930) | — | Robert Lowry (1826-1899) | **domínio público** (BR: 1930+71 = 2001) |
| 09 | **Santo** | Reginald Heber (1783-1826) | **João Gomes da Rocha (1861-1947)** | J. B. Dykes (1823-1876) | **domínio público** (BR: 1947+71 = **2018**) |
| 15 | **Exultação** | Fanny Jane Crosby (1820-1915) | Joseph Jones (1848-1927) | William Howard Doane (1832-1915) | **domínio público** (BR: 1927+71 = **1998**) |
| 46 | **Jesus me transformou** | James Rowe (1865-1933) | Salomão Luiz Ginsburg (1867-1927) | Howard E. Smith (1863-1918) | **domínio público** (BR: 1933+71 = **2004**) |
| 92 | **Substituição** ("Morri na cruz por ti") | Frances Ridley Havergal (1836-1879) | **D. M. Hazlett (1852-?)** | Philip Paul Bliss (1838-1876) | autoria e melodia PD; **tradutor sem data** → **GAP** |
| 112 | **Vencendo vem Jesus** | Julia Ward Howe (1819-1910) | **Ricardo Pitrowsky (1891-1965)** | John William Steffe (sem datas na ficha) | ⚠️ **NÃO é domínio público** — só em **2036** (BR: 1965+71) |
| 135 | **Louvor** ("Louvamos-te, ó Deus") | William Paton MacKay (1839-1885) | James Theodore Houston (1847-1929) | John Jenkins Husband (1760-1825) | **domínio público** (BR: 1929+71 = **2000**) |
| 295 | **Tudo Entregarei** | Judson W. Van de Venter (1855-1939) | Salomão Luiz Ginsburg (1867-1927) | Winfield Scott Weeden (1847-1908) | **domínio público** (BR: 1939+71 = **2010**) |
| 377 | **Não Sei Por Que** | Daniel Webster Whittle (1840-1901) | Justus Henry Nelson (1849-1931) | James McGranahan (1840-1907) | **domínio público** (BR: 1931+71 = **2002**) |
| 385 | **Louvor** | **Manuel Avelino de Souza (1886-1962)** | — | Charles Hutchison Gabriel (1856-1932) | ⚠️ **NÃO é domínio público** — só em **2033** (BR: 1962+71) |

O hino **09** foi a primeira ficha do repertório resolvida, e veio do livro do dono. Consequência de método: a campanha de fichas deixou de ser pesquisa e passou a ser **fotografar a página do hino**.

### Nove dos dez do repertório, e os três vereditos que o material exigiu

As fotos vieram do celular do dono via `adb` (`DCIM/Camera`), em dois lotes — e a ficha traz **número, título, autoria, tradução e melodia com datas**. Somadas as páginas de **377**, **112**, **295** e **135**, o repertório fica com **nove dos dez hinos fichados**:

| veredito | hinos | por quê |
|---|---|---|
| **domínio público** (6) | 09, 15, 46, 135, 295, 377 | a morte mais recente entre autor, tradutor e melodia + 71 anos já passou |
| **protegido** (2) | **385 Louvor** (até **2033**) e **112 Vencendo vem Jesus** (até **2036**) | 385: Manuel Avelino de Souza (1962). 112: Howe (1910) e Steffe são livres, mas **a tradução de Ricardo Pitrowsky (1965) não é** — a obra brasileira é dele |
| **GAP** (1) | 92 Substituição | tradutor **D. M. Hazlett (1852-?)**: o livro não publica o falecimento, então não se afirma a queda |

Falta **um**: **"A mensagem da Cruz" (291 na Harpa Cristã)** — o dono **não tem a Harpa em papel**, então essa ficha precisa vir de outra edição ou ficar declaradamente sem ficha.

**O caso que prova o argumento do dono:** há **dois hinos chamados "Louvor"** no repertório dele — o **135** (domínio público) e o **385** (protegido até 2033). Mesmo título, hinos diferentes, vereditos opostos: **quem identifica é o número**, não o título. É exatamente o que ele disse ao contestar minha leitura do livro ("hino 9 = Santo para qualquer batista"), agora medido no repertório dele.

**Procedência (ADR-0012) na prática:** o "Tudo Entregarei" está na planilha do dono como *Harpa Cristã*, mas foi fotografado do **Cantor Cristão Cifrado nº 295**. A ficha registra **de qual edição** veio o fato — sem isso, duas edições com traduções diferentes do mesmo hino apareceriam como contradição em vez de serem duas obras distintas.

### Fontes externas: o que cada uma entrega, e o que uma delas erra

O dono passou endereços para completar as fichas. Medido o que cada fonte dá — e o resultado muda o desenho do asset:

| fonte | o que entrega | o que **não** entrega |
|---|---|---|
| `revistaebd.com.br/cantor-cristao/<n>` | título e **nomes com datas** | **o tradutor, em todos os hinos que cruzei**, e não separa autoria/tradução/melodia |
| `hinologia.org/cantor-cristao-cc/` | **001–581 número → título** + história das edições (1891; 1924 com música; 37ª ed. = 581 hinos) | ficha por hino |
| `hinologia.org/harpa-crista/` | **número → título** (paginado) | ficha por hino |
| `harpacrista.digital/hinos/291-…` | letra completa (com "todos os direitos reservados" do site) | **nenhum crédito**: autor, tradutor, melodia, nada |
| `revistaebd.com.br/harpa-crista/291` | letra e título | **nenhum crédito** |

**A armadilha, medida:** o `revistaebd` **omite o tradutor em todos os hinos que cruzei** — e o tradutor é exatamente quem decide o veredito em três dos dez hinos dele. No **112** o site lista Steffe e Howe (1819-1910) e **cala o Pitrowsky (1965)**: quem se guiasse por ele concluiria **domínio público**, o oposto do correto. No **92** cala o Hazlett; no **295** cala o Ginsburg.

**E um erro de data:** o site dá **"William Paton MacKay (1847-1929)"** no hino 135, enquanto a **ficha impressa do livro do dono diz William Paton MacKay (1839-1885)**. Hipótese do erro (marcada como hipótese): 1847-1929 são as datas do **tradutor daquele hino no livro**, **James Theodore Houston (1847-1929)** — o site parece ter colado as datas do tradutor no autor e descartado o tradutor. A fonte web não é só incompleta: **erra onde a impressa acerta**.

Conclusão de método: a **ficha impressa do livro do dono permanece a fonte primária**, e cada linha do asset precisa registrar **de onde veio o fato e quais campos aquela fonte trazia** — a procedência do ADR-0012 passa a ser obrigatória **por campo**, não por hino.

### O número só identifica junto com o hinário

O dono avisou: *"o 291 da Harpa Cristã não existe no Cantor Cristão — naturalmente ele não é um hino batista tradicional como os presentes no Cantor Cristão"*. **Conferido em fonte independente: o Cantor Cristão nº 291 é "Comunhão Celeste"**, outra obra. Isso **corrige o meu próprio refinamento** anterior: eu havia dito que a numeração é convenção compartilhada e que é ela que liga a planilha ao hino — vale **dentro de cada hinário**, não entre hinários. A identidade de um hino é o **par (hinário, número)**, e é isso que a ficha precisa guardar. É a mesma razão pela qual o "Tudo Entregarei" da planilha (anotado como *Harpa Cristã*) apareceu fotografado do **Cantor Cristão nº 295**: sem o hinário, o número mente.

### A Harpa Cristã ficou sem ficha — e isso é estado legítimo, não pendência disfarçada

Nenhuma das fontes disponíveis publica a ficha do **291 A Mensagem da Cruz**: nem autor, nem tradutor, nem melodia. Esse hino — um dos que ele canta, que trouxe de outra igreja batista — fica **declaradamente sem ficha**, em vez de preenchido por inferência. O que é público sobre "The Old Rugged Cross" (**George Bennard, 1873-1958** → domínio público no Brasil só em **2029**) fica registrado como **não verificado no livro**, e o **tradutor da versão em português da Harpa não é conhecido por estas fontes** — o que, por si só, já impediria veredito. A Harpa (1922, oficial das Assembleias de Deus) carrega camada de tradução brasileira do século XX: se o 291 seguir o padrão do 112, o texto em português **provavelmente não está livre**.

**Nota que amarra a camada protegida:** os dois hinos protegidos do repertório dele são dos **dois principais colaboradores brasileiros do Cantor Cristão** — **Manoel Avelino de Souza (29 hinos)** e o **Pastor Ricardo Pitrowsky (23 hinos)**, segundo o próprio hinologia.org. Não é azar: em repertório batista, a camada protegida é justamente a **tradução brasileira do século XX**.

**Nota de mapeamento (correção de um erro meu nesta sessão):** o campo da planilha diz "Exultação | Cantor Cristão **015**" e isso é o **hino 15** — não o hino 01. O hino **01 é *Antífona*** (Wright/Monk), outra obra, que eu havia juntado com a Exultação numa mensagem anterior sem que a foto tivesse sido lida; a foto do livro desfez o nó. Fica registrado porque é a diferença entre **ler a fonte** e **inferir do número**.

Duas naturezas que o desenho tinha previsto como hipótese e que o repertório real trouxe:

- **Obra protegida (385 *Louvor*):** **Manuel Avelino de Souza morreu em 1962** → domínio público só em **2033**. É o caso em que o app **não oferece a letra**: mostra a **ficha** (fato) e trabalha com a **letra e a cifra do próprio usuário**. Deixa de ser hipótese de ADR e passa a ser dado do repertório do dono — um dos hinos que ele canta no culto.
- **Tradutor sem data (92 *Substituição*):** a própria ficha diz **"D. M. Hazlett (1852-?)"** — o livro **não traz o falecimento**. Havergal (1879) e Bliss (1876) são domínio público, mas **a tradução é obra do tradutor**, e sem a data não se pode afirmar a queda. O veredito é **GAP**, não "PD" — e essa distinção é a diferença entre **medir** e **supor**: assumir "PD" aqui seria o palpite silencioso que o ADR-0012 proíbe. A tabela precisa, portanto, de **três vereditos** (domínio público com ano, protegido, GAP), não dois.

### Achado legal que muda o que se pode ingerir do livro
A ficha catalográfica do **Cantor Cristão Cifrado** (JUERP/EME, 2011) diz: **"Todos os direitos reservados"**, *"É proibida a reprodução total ou parcial deste livro… por quaisquer meios: eletrônicos, mecânicos, **fotográficos**, xerográficos, gravação…"*, e ainda que o livro **"contém o nosso sistema de cifragem"** (incluindo o "**SOLOS POR NÚMEROS**", o sistema de tablatura deles).

Leitura honesta: **fato não é protegido** — autor, tradutor e datas eu posso ler e registrar (e é o que sustenta a ficha). Mas **a letra transcrita e a cifra daquela edição são do editor**, e o *sistema de cifragem* é reivindicado por eles. Nosso desenho não precisa de nada disso: **derivamos a cifra do áudio** e a letra vem do usuário. As fotos **não entram no repositório** e ficaram em `/tmp/hinario`.

### Refinamento · o número do hino é convenção, não propriedade do editor

O dono contestou — com razão — a leitura de que o livro inteiro seria "intocável": *"eles não são os únicos que imprimem um cantor cristão **e o número da canção é padrão nas igrejas** para o título e a música… se eu for em qualquer igreja batista no Brasil e falar 'Cantor Cristão hino 9', todos saberão que se trata do louvor 'Santo'"*.

Ele está certo, e a "contradição" que ele percebe é **aparente**, não real: **direito exclusivo sobre uma EDIÇÃO convive com convenção denominacional compartilhada**. O que a edição cifrada de 2011 (JUERP/EME) reivindica é o **trabalho editorial dela** — o *sistema de cifragem*, a diagramação, os arranjos/transcrições, o "solos por números". O que ela **não** reivindica (nem poderia):

- **a numeração e a identidade do hino** — convenção de igreja, como a numeração de versículos da Bíblia;
- **fato de autoria** — quem escreveu, quem traduziu, quando morreu;
- **texto em domínio público** — o que já caiu não volta a ser de alguém por aparecer numa edição nova.

Correção que eu faço nos meus próprios registros: a frase "a letra transcrita e a cifra daquela edição são do editor" continua válida para **a cifra e a transcrição daquela edição**; passou a valer mal-entendido se lida como "o hinário inteiro é deles". O caminho do projeto — **fatos para a ficha, cifra derivada do áudio, letra do usuário** — não encosta em nada reivindicado pelo editor, e ainda ganha com o argumento dele: a **numeração compartilhada** é justamente o que liga "377 Cantor Cristão" da planilha ao hino do livro.

### O 291 da Harpa Cristã: fechado com procedência por campo (2026-11-21)

A Harpa não veio do livro do dono (ele não tem o exemplar em mãos): veio de **PDFs baixados**
(`~/Downloads/harpa/`). Os dois hinários são **digitalizações sem camada de texto** — o texto saiu
por **OCR nativo do macOS (Vision)**, em ambiente isolado (`/tmp/pdfvenv`: `pymupdf` +
`pyobjc-framework-Vision`; nada instalado no sistema). O hino foi localizado por **calibração
página↔número** (Cifrada: p.273 = 313, p.300 = 345 → **p.254 = 291**) e o crédito saiu das
**iniciais impressas no próprio hino** — o sistema de siglas da Harpa (`AA.` no 291, `P.L.M.` no
292, `D.L.` no 312, `S.N.` no 290). O elo final foi fechado **na fonte primária**: o **"Índice de
Autores e Tradutores"** do hinário oficial da CPAD (p.722) traz **`A.A. → Antônio Almeida`**.

| campo | valor | fonte |
|---|---|---|
| número/título | 291 A Mensagem da Cruz | hinário (Cifrada p.254; CPAD p.717) — **primária** |
| sigla impressa | `AA.` | hinário (Cifrada p.255) — **primária** |
| sigla → nome | **Antônio Almeida** | **índice do próprio hinário (CPAD p.722)** — **primária** |
| datas | 1879-1969 | hinologia.org (biografia) — secundária |
| original | "The Old Rugged Cross", George Bennard (1873-1958) | doctypemusic — secundária, não no livro |

**Correção desta tabela (2026-11-21, ao auditar o registro da sessão):** a saída de OCR está no
histórico e diz **`A.A. - Anlúniv Almeida`**. O nome **Antônio Almeida** é **correção de leitura**,
sustentada apenas por fonte secundária (hinologia.org, 1879-1969) — **não** é o que está impresso, e a
linha "primária" acima está **errada**. O que a fonte primária sustenta, conferido nos arquivos de OCR
ainda em `/tmp`: a **sigla `AA.` no pé do hino** (p.255, linha 6) e a **existência da entrada `A.A.` no
índice** (p.722, linha 3) — nada além disso. O ano **2040 fica provisório** até a conferência a olho do
índice impresso; o veredito permanece **protegido** porque é a direção segura, e o asset passou a
registrar isso na própria linha (`fonte_traducao` + `observacao`).

**Confirmado (22:12):** o dono enviou a **imagem legível da p.722** e ela traz **`A.A. - Antônio Almeida`** —
a identificação do nome está **fechada na fonte primária**, e a linha "sigla → nome" da tabela acima passa
a valer por **leitura**, não por inferência. O que continua secundário é a **data** (1879-1969,
hinologia.org): o índice dá nomes **sem anos**, então **2040 = 1969+71** é aritmética sobre fonte
secundária. O registro do erro de método acima fica de pé — o que mudou foi a evidência.

**Veredito: PROTEGIDO até 2040** (1969+71) — a versão em português é a camada que manda, e é a mais
longa dos dez. A edição é **CPAD © 2007**, "todos os direitos reservados para a língua portuguesa":
mesma regra do Cantor Cristão Cifrado — **só fatos**; PDF e fotos fora do repositório.

**O "padrão assembleiano", medido:** a Harpa dá **sigla + índice de nomes, sem anos**; o Cantor
Cristão Cifrado dá **Autoria/Tradução/Melodia com datas**. A Harpa custa **três fontes por hino**
(hino → índice → biografia) para o que o Cantor Cristão resolve numa linha. O dono apontou isso
antes de eu medir, e ele está certo.

**Placar final do repertório: 10 de 10 com veredito** — 6 em domínio público (09, 15, 46, 135, 295,
377), 3 protegidos (385→2033, 112→2036, **291→2040**) e 1 GAP (92, tradutor sem data).
**Quatro dos dez exigem o caminho "ficha + letra do usuário"; os outros seis podem ter letra livre.**

## R4 · Medição no aparelho: `whisper` no Motorola Edge 50 Neo (2026-11-21)

O dono exigiu o número **no aparelho dele**, não uma estimativa. Feito: `whisper.cpp` compilado para **`arm64-v8a` com o NDK 28.2** e executado **no próprio celular**, sobre o **mesmo áudio âncora de 400,4 s** (16 kHz mono) da linha de base do Mac — para ser comparável, e não uma corrida entre áudios diferentes.

**Aparelho (lido do sistema, não de catálogo):** `motorola edge 50 neo`, SoC **MT6878** (MediaTek), **Android 16 / SDK 36**, `arm64-v8a`, **8 núcleos**, **MemTotal 7.608.552 kB ≈ 7,26 GiB**, 70 GB livres.

**Método:** `VmHWM` (pico real, do `/proc`) amostrado 1×/s **dentro do aparelho** — sem ida-e-volta pelo `adb` a cada amostra; tempo lido do `whisper_print_timings` **e** conferido contra o relógio de parede (bateram: `total time` 220.042 ms contra 220 s medidos por fora); texto comparado **no mesmo formato** dos dois lados (`-otxt`).

| áudio âncora (400,4 s) | `small-q5_1` no celular | `small-q5_1` no Mac | `medium-q5_0` no Mac |
|---|---|---|---|
| tempo total | **220 s (3 min 40 s)** | 5,76 s | 13,67 s (8 threads) |
| fator sobre o tempo real | **1,82× mais rápido** | 69× | 29× |
| encode por janela | 7,67 s (16 janelas) | — | — |
| **pico de memória** | **570.132 kB ≈ 557 MB** | 632 MB | 1.250 MB |

**`medium-q5_0` no celular** (trecho de 60 s, 8 threads): **89,7 s**, encode **22,55 s por janela**, load 0,89 s, pico **1.162.076 kB ≈ 1,11 GB**. Ou seja: o `medium` é **3,1× mais lento** que o `small` no aparelho (contra 2,5× no Mac) — é mais limitado por banda de memória.

### O que isso decide

1. **A memória deixou de ser o limite duro.** O obstáculo era o **2,3 GB** do `medium` fp16; quantizado, o `medium` cabe no aparelho com **1,11 GB** e o `small` com **557 MB**, contra 7,26 GiB de RAM.
2. **O tempo virou o limite.** O hino de 6:40 leva **3 min 40 s** com `small` no celular; projetando o `medium` (22,5 s por janela × 16 + tokens), **~10 min** — não é interativo nem aceitável como padrão no aparelho. Como a medição anterior sustentou o **`medium` como padrão de qualidade**, a conta empurra para **processar no servidor/desktop** (ou lote noturno no carregador) e usar o aparelho para capturar e revisar. **Não decido isso sozinho:** onde o `medium` roda é escolha de arquitetura do dono.
3. **Throttling térmico é medido, não suposto:** a janela de encode do `small` foi de **6,99 s** (rodada de 60 s) para **7,67 s** (rodada de 400 s) — **+9,7%** de degradação sustentada. Estimativa de lote feita com rodada curta **subestima** o tempo.
4. **8 threads vencem 4 no celular:** 29,2 s contra 33 s no trecho (encode 6,99 contra 8,13 s) — **12%**. E os 8 núcleos são 4×A78 + 4×A55: o ganho vem com os pequenos junto.
5. **Reprodutibilidade depende do tamanho do modelo:** o `small` deu saída **quase idêntica** no Mac e no celular (só a última linha difere: "antes de meu chego" contra "aonde meu chego"); o `medium` divergiu mais (`[Música]` contra `Música`, frases diferentes). Para resultado estável entre plataformas, `small` é mais previsível.
6. **Qualidade (mesmo trecho):** o `medium` acertou o que o `small` errou — *"Anseando oferecer / … Pra abençoar teu coração"* contra *"Anciam vou oferecer / … Pra vencer o ar teu coração"*. Confirma o achado anterior, agora no trecho curto.

### Lições de mecânica (custaram tempo nesta sessão)

- **`whisper-cli` sai linkado em `.so`, não estático.** Só rodou no aparelho depois de empurrar `libwhisper.so` + `libggml{,-base,-cpu}.so` **e** usar `LD_LIBRARY_PATH` **absoluto** — o `.` relativo **não resolve** no linker do Android. Para o app é a mesma família de problema da skill `empacotamento-rust-flutter`: link estático ou empacotar as `.so`.
- **O `adb` não vê o aparelho só por ele estar no USB.** O celular expunha **uma** interface (`0xFF/0xFF/0x00`, nomeada "MTP") e **nenhuma** de ADB (`0xFF/0x42/0x01`): com a depuração inerte **não existe diálogo a aceitar** — o diálogo é consequência da interface, não causa. Depois de religar o switch **com o cabo conectado**, o celular re-enumerou e a interface nasceu (`ADB Interface@1`), flagrada ao vivo por um observador de 2 min.
- **`system_profiler SPUSBDataType` devolve vazio neste shell** (sem permissão); a ferramenta é o `ioreg` (`IOUSBHostDevice`/`IOUSBHostInterface`). Foi o que **evitou** o diagnóstico errado de "troque o cabo": o aparelho sempre esteve no barramento, com o nome do modelo e o serial.
- **Contagem de palavras só vale no mesmo formato.** Minha primeira comparação (620 contra 311) era **artefato meu**: a rodada do Mac imprimiu timestamps e o `wc -w` contou os tokens de tempo. Refeito com `-otxt` dos dois lados: **41 contra 40** no trecho. Medição comparada em formatos diferentes não é medição.

## R4 · Fichas do hinário viram asset com gate e prova negativa (2026-11-21)

O repertório de dez hinos deixou de viver só como prosa no PENDING: virou
`crates/mir_engine/assets/fichas_hinario.tsv`, **12 fichas** chaveadas pelo par **(hinário, número)** —
**8 em domínio público, 3 protegidas e 1 GAP**. A procedência é **por campo** — `fonte_autoria`,
`fonte_traducao` e `fonte_melodia` —, porque a ficha do 291 só se sustenta em três elos: sigla
impressa (`AA.`) → índice de autores do próprio hinário (CPAD p.722, **lido por OCR** como
`Anlúniv Almeida`) → biografia (hinologia.org, 1879-1969), e o nome foi **depois confirmado a olho** na
imagem legível do índice (`A.A. - Antônio Almeida`). O gate passou a exigir `observacao` sempre que a
procedência citar OCR.

**O limite legal virou mecanismo, não recomendação.** `scripts/verificar_fichas.py` reprova veredito
fora de `pd|protegido|gap|sem_ficha`, `pd`/`protegido` sem ano, `gap` sem observação, `fonte` vazia,
campo acima de 300 caracteres e — o que importa — **qualquer coluna de letra, cifra ou tablatura**.
A proibição de reproduzir a edição (EME/JUERP 2011; CPAD © 2007) deixa de depender de alguém lembrar.

**Provado no sentido negativo:** `scripts/prova-verificar-fichas.sh` gera quatro variações do asset que
**têm** de reprovar — `pd` sem ano de domínio público, `protegido` sem ano de morte, `fonte` vazia e
coluna `letra` — e falha se alguma passar. Medido: `APROVADO: o gate reprovou os 4 casos negativos`.

**Duas reprovações reais só apareceram quando o commit passou a existir.** O push anterior ("nada a
commitar") deixou os gates `lint` e `shell` do pre-push com `CHANGED_FILES` vazio: `ruff format --check`
reprovou `scripts/verificar_fichas.py` e `shellcheck` apontou **SC2164** (`cd` sem `|| exit`) no script
de prova. Corrigidos antes do commit — gate que nunca viu o arquivo não certifica nada.

**Fora desta entrega, declarado:** o asset **ainda não é lido por código nenhum** (`lyrics.rs` continua
com `hinos_dominio_publico.tsv`, intacto) e o gate **não está no `.githooks/pre-push`** — a decisão de
2026-11-21 manteve o contrato `[validation]` em gitleaks, então o wiring é edição de hook, com prova
própria. Ambos ficam em PENDING.

**Skills:** `hinario-e-dominio-publico` (identidade = par hinário+número; três vereditos mais
`sem_ficha`; conta pela morte mais recente entre autoria, tradução e melodia; fonte primária é o
impresso) e `ocr-em-digitalizacao` (calibrar página↔número antes de OCR; sigla → índice do próprio
hinário; nome próprio saído de OCR não se aceita sem conferência). As duas com o mesmo frontmatter das
outras 18.

## R4 · Gate das fichas na bateria, provado pelo próprio hook (2026-11-21)

A entrega anterior deixou o asset e o verificador na `main`, mas **fora de qualquer gate automático**:
`scripts/verificar_fichas.py` só rodava se alguém lembrasse. O gate entrou no `.githooks/pre-push`
(escopado ao `CHANGED_FILES`: asset, verificador, prova ou o próprio hook) e no `scripts/ci-local.sh`
(bateria inteira). O contrato `[validation]` do `.harness.toml` **não** mudou — segue só com gitleaks,
conforme a decisão de 2026-11-21 —, mas o arquivo passou a dizer **onde** o gate das fichas vive, para
a próxima sessão não procurar no lugar errado.

**A prova é no sentido negativo, exercitando o hook:** com uma ficha `pd` sem `ano_dominio_publico`, o
push é recusado — `❌ fichas`, `PUSH BLOQUEADO — gate(s) reprovado(s): fichas`, e o log do gate traz
`linha 2: veredito "pd" sem ano de domínio público`. Restaurado o asset, ele volta idêntico (md5
conferido) e o mesmo hook passa com `✅ fichas`.

**Defeito da ferramenta achado no caminho:** o hook chamava `avisa_base "$1"` e, fora do `git push`,
`$1` não existe — com `set -u` ele abortava **antes de qualquer gate**, o que tornava impossível provar
um gate manualmente. Passou a `"${1:-origin}"`.

**Custo medido:** 0,1 s (12 fichas + as 4 variações da prova).

## R4 · O corpus que "não existia": verificado no repositório, não na memória (2026-11-21)

A sessão anterior parou porque o agente pediu ao dono que **colasse** o conteúdo de
`crates/mir_engine/assets/hinos_dominio_publico.tsv`. O dono respondeu que não tinha o arquivo e que
"era para o modelo ter gerado e pelo jeito não gerou". O arquivo **existia**, e a verificação custou
três comandos: está commitado desde `e9f388f` (ampliado em `1cc5d91`, último toque em `7c67d0d`, 13:58
de hoje), tem **40 linhas** — 35 de comentário e 4 hinos — e **9 campos posicionais**, o último o
`verso`; e é lido em **tempo de compilação** por `lyrics.rs`, via `include_str!`. Sem ele o
`cargo clippy` reprovaria o push, e o push estava verde.

**A lição não é sobre o arquivo, é sobre o caminho:** pedir ao dono um dado que está no repositório é
sintoma de agente sem leitura — e o custo aparece como sessão perdida, não como erro. O que ficou
disso:

- o asset de fichas ganhou **cabeçalho `#`** que documenta o formato e a relação com o corpus — os
  dois **não se fundem**: lá é letra, aqui é fato;
- o verificador passou a **ignorar `#`** (mesma convenção do corpus) e a prova ganhou o **5º caso
  negativo**: arquivo só com comentários e cabeçalho tem de reprovar;
- o vínculo está escrito no asset, com exemplo real: *Holy, Holy, Holy* (Heber, 1826) no corpus ↔
  **09 Santo, Santo, Santo** (trad. João Gomes da Rocha, 1947 → PD 2018) nas fichas — mesma obra
  original, duas obras distintas, que é a regra 2 do corpus.

## R4 · A ficha virou mecanismo no motor (2026-11-21)

O asset deixou de ser dado inerte. `mir_engine::fichas` lê o TSV embutido e responde a pergunta que o
produto faz — *esta versão pode ter letra?* —, e três decisões de desenho resolvem o que o material real
expôs:

1. **A resposta é derivada do ano, não da coluna.** `ano_dominio_publico` é o fato; `veredito` é o
   retrato do dia da conferência. Em 2040 o 291 vira `Livre` **sem ninguém editar o asset**, e a ficha
   continua dizendo a verdade de 2026. Provado nos dois lados: 2017 → `RequerLetraDoUsuario`, 2018 →
   `Livre` (09); 2039 → protegida, 2040 → livre (291).
2. **Título não é identidade — e são três "Louvor".** A busca por título devolveu **três** candidatas
   (03 "Louvor ao Senhor", 135 "Louvamos-te, ó Deus", 385 "Louvor"), duas delas com vereditos opostos. O
   motor devolve `Ambiguo` com as candidatas nomeadas, e o relatório de uso classifica como
   `Indeterminado` em vez de escolher. O teste que eu escrevi esperava duas; o asset mostrou três — e o
   número real ficou no teste e na skill.
3. **A regra é uma só, e a auditoria prova a fronteira.** `obra_da_ficha` reconstrói a `Obra` para
   `veredito_pd`: em cada linha, a obra tem de estar **protegida** em `ano - 1` e **livre** em `ano`. É
   independente da data de hoje, então não vira bomba-relógio. O gate ganhou a mesma aritmética
   (`ano_dominio_publico == morte + 71`) e a prova foi a **7 casos negativos**.

**CLI:** `--ficha-hino "Cantor Cristão|09"` imprime a ficha com a procedência de cada campo e a resposta;
`--listar-fichas` mostra as 12 com o desfecho; `--auditar-fichas` prova a fronteira. E `--hino` sem letra
no corpus passa a **explicar pela ficha** — livre, protegida, gap ou ambígua — em vez de só dizer "não
está no corpus".

**Fora desta entrega:** o vínculo explícito entre a ficha e a **obra original** do corpus (*Holy, Holy,
Holy* ↔ CC 09) e o app honrar a resposta (`lyrics_scope`).

## R4 · O vínculo ficha ↔ corpus e o portão de publicação no app (2026-11-21)

As duas pendências que a entrega anterior nomeou — e que não eram dado faltando, eram **capacidade**
faltando — foram fechadas no mesmo dia.

**1. O vínculo é declarado, não adivinhado.** A coluna `obra_original` nomeia a obra do corpus de que a
versão deriva: o 09 declara `Holy, Holy, Holy`. O vínculo é de **referência**, não de identidade — a
tradução de João Gomes da Rocha (1947) é obra própria e responde pelo veredito dela; Heber (1826)
responde pelo dele. `fichas::obra_original_no_corpus` resolve o título no corpus e devolve a `Obra`, e
`obra_da_ficha` carrega o vínculo na `Obra` que reconstrói. O gate ganhou duas provas: **obra original
que não está no corpus** e **autor que não confere** — ambas reprovam. Semelhança de título não vira
vínculo: quem declara é a ficha.

**2. O portão de publicação chegou ao app, sem duplicar a regra.** A ponte (`kentron_ffi::pode_publicar`)
expõe `mir_engine::sheet::pode_publicar` — o app pergunta, o motor decide. `linkDeProjecao` só monta o
link de projeção depois do portão; escopo privado do grupo lança `PublicacaoBloqueada` e a tela mostra o
motivo (`stageProjectionBlocked`), em vez de copiar a regra de licença para o Dart. O widget recebe o
portão por injeção (`portaoDePublicacao`), como já fazia com `ler` e `transpor` — os testes não tocam em
FFI.

**O que a entrega mostra de desenho:** a regra de licença mora **num lugar só**. O motor já reprovava
publicação; o app passou a **obedecer** em vez de reimplementar. E o vínculo entre ficha e corpus
continua **dado**, não código: o motor lê a coluna e confere no corpus, mas não infere vínculo por
semelhança de título.

**Limite declarado:** a exportação não existe no app ainda — o portão cobre o link de projeção hoje e
serve à exportação quando ela nascer. E o vínculo é declarado à mão: ficha nova sem `obra_original` não
ganha vínculo por heurística.

## R4 · Centro tonal por perfil (ADR-0014, bloco 1) (2026-11-22)

**Status:** 🟢 Entregue e provado — o primeiro código da ADR-0014, e o único dos seis blocos que não depende de modelo, de áudio novo nem de credencial.

### O que foi entregue

- **`crates/mir_engine/src/tonality.rs`** — `analisar(&Chroma) -> Tonalidade`: croma médio (contando só quadros com energia) contra os perfis de **Krumhansl–Kessler**, rotacionados nas **24 tônicas** (12 × maior/menor), por **correlação de Pearson**.
- **A resposta carrega a razão** — `correlacao`, `margem` sobre a segunda colocada, `classes_presentes` e `regra` em texto. Quem lê sabe *por que* o motor escolheu aquela tonalidade, como a ADR-0012 exige de veredito.
- **Fail-loud:** sem quadro com energia, ou com menos de quatro classes de altura, a resposta é **`Indeterminada` com o motivo** — um intervalo não vira tonalidade.
- **`tom_estimado` foi removido** junto com o `raiz_e_qualidade` que ele usava: o defeito `{key: B5}` (nome de acorde virando tom) deixa de existir por construção, porque não há mais parsing de acorde para adivinhar tom.
- **`chords::nome_da_classe`** — tonalidade e acorde nomeiam a classe de altura pela **mesma** convenção, para um `Db` não virar `C#` de um lado só.

### Provas

- **7 testes de unidade:** Dó maior; Lá menor natural; **E maior não vira Si** (o defeito medido); **A maior com D natural não vira Mi** — o par de discriminadores de grau 4 que a ADR-0014 nomeia; sem energia; duas notas; e quadro silencioso que não dilui a média.
- **Fixture dourada corrigida:** `{key: Am}` → `{key: C}`, com diff de **uma linha**. O valor antigo era exatamente o defeito que a ADR cita; o teste dourado de Rust e o teste de Flutter que desenha a mesma cifra continuam casando.
- **41 testes** em `mir_engine`; `clippy --workspace --all-targets -- -D warnings` limpo; `fmt --all --check` limpo; **42 testes de Flutter** verdes.
- Um teste de Flutter ficou **mais preciso** ao consertar o efeito colateral: com `{key: C}`, o chip do tom no AppBar também mostra "C", e `find.text` passou a achar dois. O finder agora mira o **estilo monoespaçado** — que é o que faz a coluna do acorde coincidir com a letra.

### O que ficou aberto

- **Margem baixa não bloqueia:** a margem aparece no relatório, mas o motor não recusa tonalidade duvidosa por ela. Qual limiar usar é **decisão**, não execução.
- **Empréstimo modal:** perfil maior/menor só — Mixolídio, Dórico e afins ficam para o bloco 6.

### Afinação medida (mesma data, bloco 6 parcial)

- **`Spectrogram::desvio_de_afinacao`** mede a mediana do desvio de cada pico em relação ao semitom mais próximo, e `Report.audio.afinacao_cents` leva o valor ao relatório; o `resumo()` só o mostra acima de **5 cents**. Só entram picos com ≥30% da magnitude máxima do quadro.
- **O croma não é deslocado.** Dentro de ±50 cents o arredondamento já resolve; no limite a correção é ambígua. O número é **medido e relatado**, não aplicado — e a fixture dourada não mudou, o que prova que o croma ficou idêntico.
- **Limite declarado em teste:** acima de meio semitom a medida é circular (−60 cents lê como +40), porque o assunto passou a ser transposição, não afinação.
- **4 testes** novos; **45** no total em `mir_engine`.

### Continuação da ADR-0014

- **Ordem restante:** ~~afinamento~~ (medido) → terça pela melodia (F0) → baixo/inversão por compasso → downbeat.
- **Decodificação além de WAV** — **entregue em 2026-11-22** pela ADR-0016 (seção seguinte): o usuário não precisa mais converter para WAV.

## R4 · Decodificação sem ffmpeg: o motor lê o arquivo do usuário (ADR-0016) (2026-11-22)

**Status:** 🟢 Entregue e provado em **MP3, M4A (AAC) e FLAC**; Opus fica declarado de fora.

### O que foi entregue

- **`crates/mir_engine/src/decode.rs`** — `abrir(caminho)` e `decodificar(bytes, extensão)`. O dispatch é por **conteúdo** (`RIFF`/`WAVE`), não por extensão: extensão mente, e um `.wav` renomeado não pode virar erro de formato. WAV continua no leitor próprio (sem dependência, testável em memória); o resto vai pelo **Symphonia**.
- **`symphonia` 0.5.5**, Rust puro, **MPL-2.0** — licença que o `deny.toml` já aceitava para dependência sem modificação. As otimizações SIMD trazem o `rustfft`, que já estava no workspace.
- **A CLI passou a usar `decode::abrir`** e deixou de dizer "o ffmpeg converte antes".

### Provas

- **De ponta a ponta na CLI:** MP3, **M4A (AAC)** e **FLAC** gerados na hora com `ffmpeg -f lavfi` e analisados — 4,0 s, 44 100 Hz, 1 canal, sem erro.
- **3 testes novos:** WAV decodificado **pelo Symphonia** bate com o leitor próprio (taxa, canais e amostras, diferença máxima < 1e-3); buffer que não é áudio devolve "formato não reconhecido"; o reconhecimento de WAV é por conteúdo, não por nome.
- **48 testes** em `mir_engine`; `clippy --all-targets -D warnings` e `fmt --check` limpos; **`cargo deny check licenses` → `licenses ok`**.

### O que a entrega muda

- O usuário deixa de converter à mão. E a pergunta de licença **desaparece**: o `ffmpeg` do Homebrew é **GPL-3.0-or-later**, e agora não entra no pacote — nada de GPL no produto, nenhum binário por SO.
- Um caminho só para Android, iOS, web (wasm) e desktop, porque é Rust puro.

### Ressalvas

- **Opus e WavPack ficaram de fora:** o guarda-chuva do 0.5.5 **não** inclui `symphonia-codec-opus` nem `-wavpack` — Ogg/Opus falha com "códec não suportado". Pesa, porque o `yt-dlp` entrega Opus em WebM/Ogg. Fica no PENDING com o caminho (crate do códec + registro manual).
- **Vorbis compila e não foi exercido:** `symphonia-codec-vorbis` e `format-ogg` estão na árvore, mas esta máquina não tem codificador Vorbis para gerar a prova. Declarado, não fingido.
- **HE-AAC** continua exigindo adaptador (`libfdk-aac`).
- A matriz de formatos é a do upstream **filtrada** pelo que a versão compila — **não é cobertura nossa**. O teste prova o encanamento, não cada códec.

## R4 · Terça pela melodia (ADR-0014, bloco 3) (2026-11-22)

**Status:** 🟢 Entregue e provado em áudio sintetizado; mixagem real é a próxima medição.

### O que foi entregue

- **`crates/mir_engine/src/melody.rs`** — `extrair(spectro, taxa)` devolve a **classe de altura da voz por quadro** por soma harmônica sobre os picos do espectro (a fundamental vem com 2f e 3f), na banda de 200–1000 Hz, com piso de 20% do maior pico do quadro.
- **`chords::detect_com_melodia`** — o detector passou a guardar a **estrutura** (tônica e qualidade) até o fim e só monta o nome depois que a melodia opina. `com_a_melodia` **só promove `5` → maior/menor**, com mínimo de 3 quadros com F0 e 40% de fração.
- **Fixture `power_chord_com_voz`** — fundamental + quinta, **sem terça**, com a voz por cima. É o que faltava: a fixture dourada canta a fundamental de cada acorde e nunca traria a terça, então o teste passaria sem provar nada.

### A janela foi medida, não escolhida

| Ganho da voz | Sem melodia | Com melodia |
|---|---|---|
| 0,30 | `C` | `C` — o croma decide sozinho |
| **0,16** | **`C5`** | **`C`** — o árbitro é a diferença |
| 0,12 (default) | `C5` | `C` |
| 0,09 | `C5` | `C5` — a melodia perde a voz |

O caso de 0,09 é a **prova negativa**: sem evidência suficiente, o motor não inventa qualidade.

### Provas

- **7 testes** em `tests/melodia.rs`; **55** em `mir_engine`; `clippy -D warnings` e `fmt --check` limpos.
- **A fixture dourada não mudou** — `git status` da pasta de fixtures veio **vazio** depois da mudança. É a prova de que o árbitro não sobrescreve qualidade já decidida.

### Ressalvas

- **O F0 erra oitava, e isso é de propósito irrelevante:** a decisão é por **classe de altura**, e oitava não muda classe. É o que permite um método simples em vez de um rastreador de pitch completo.
- **Mixagem real é mais difícil que a fixture.** Separar voz de acompanhamento sem stems segue sendo o ponto frágil; o árbitro é estreito para o erro custar pouco.
- **A janela de 0,12–0,16 é de áudio sintetizado.** No repertório o número muda — medir é a próxima tarefa, não ajustar limiar no escuro.

## R4 · A melodia publicada, e a terça que ela carrega medida no áudio real (2026-11-22)

**Status:** 🟢 Na `main` (`414b760`). Três de quatro acordes corrigidos; o quarto
revelou um erro de arquitetura, registrado no `PENDING`.

### O que entrou

- **`Report.melodia`** — `MelodiaSegment` por trecho: quadros com F0, classe
  dominante, fração e histograma das 12 classes. A melodia era extraída e usada,
  mas **invisível**; sem publicar, a hipótese não era conferível.
- **Arbitragem estendida a `5`/`sus4`/`sus2`** e **`FRACAO_DA_TERCA` de 0,40 para
  0,20** — o limiar antigo só servia para melodia parada.
- Dois testes: a terça fraca promove `5` e `sus4`, e a **prova negativa** (sem
  terça na melodia o motor não inventa qualidade).

### Medido — trecho 39–51 s de `Me Derramar`, com a verdade do dono

| trecho | motor | a melodia tocou | verdade |
|---|---|---|---|
| 0,16–1,95 s | `G5` → **`G`** ✓ | B (terça de G) 21% | `G9` |
| 6,90–9,45 s | `Em` → `Em` ✓ | G (terça de Em) 30% | `Em7` |
| 9,45–11,91 s | `C5` → **`C`** ✓ | E (terça de C) 19% | `C9` |
| 1,95–3,65 s | `Gsus2` ✗ | A 24%, B 20%, D 10% | `G9` |

O `Gsus2` que sobrou não é falha do árbitro: o acorde detectado é `Dsus4`
com baixo **G**, então ele procurou a terça **de Ré** enquanto a melodia toca
**Si**, a terça **de Sol**. **A raiz estava errada antes da terça** — e o conserto
é o baixo vir antes do acorde.

### Ressalvas

- **O limiar de 0,20 é medido em um trecho.** Ele vale para melodia que se move;
  a validação em mais trechos é pendência declarada, não suposição.
- **A fixture dourada não mudou** — prova de que o árbitro não sobrescreve
  qualidade já decidida.

## R4 · Compasso: a barra em segundos e o perfil por instrumento (2026-11-22)

**Status:** 🟢 Na `main` (`c5f0248`, `7d2042a`). A discriminação `3/4` × `6/8`
**continua aberta** — e o motivo está medido na seção seguinte.

### O que entrou

- **`Compasso.compasso_s`** (`c5f0248`) — `periodo_s × batidas_por_compasso`, zero
  quando indeterminado. `(BPM, batidas)` é moldura; **a barra em segundos é o
  invariante**: `Me Derramar` lê 4 batidas de 0,812 s no acorde completo e 3 de
  0,526 s num nível mais fino, e as duas leituras dão **a mesma barra de ~3,2 s**
  (o dono marcou 3,0 s).
- **`Compasso.bandas`** (`7d2042a`) — `PerfilBandas` com o acento por posição em
  **bumbo 30–110 Hz**, **caixa 1,5–5 kHz** e **chimbau 6,5–13 kHz**, dobrado em
  **dois** compassos, e `backbeat()` devolvendo onde cai a caixa. A barra começa
  **onde o bumbo bate**, porque a fase do motor desliza uma batida quando o acento
  está em quase toda batida.
- Dois testes sintéticos: caixa no tempo 4 de 6 bate na virada da metade; caixa
  nos tempos 2 e 3 não bate.

### Medido

- **A hierarquia de `Me Derramar` existe e é limpa** (autocorrelação por banda):
  chimbau **0,52 s** (subdivisão) → **1,55 s** (o pé) → **3,095 s** (o compasso); a
  **caixa tem período de um compasso inteiro** — uma caixa por dois pés, a
  assinatura do `6/8` de banda que o dono descreveu.
- **O "meio-forte" que eu tinha negado existe:** no áudio original o bumbo marca
  **4,38 no tempo 1** e **1,32 na posição 6** — 12× os 0,08–0,11 das demais.

### Ressalvas

- **O perfil por instrumento é chapado em mix denso.** Medido em nove músicas de
  banda: 0,5–1,5 em oito delas. Ele só funciona em material isolado (o sintético)
  ou esparso. **A unidade de código entra; a decisão de metro que ela deveria
  sustentar não.**
- **A conclusão anterior de que `3/4` e `6/8` seriam o mesmo objeto acústico foi
  refutada pelo dono e está corrigida** — o erro era somar os três instrumentos
  numa novidade só.

## R4 · Faixas de Hz da bateria fora do repertório, e o que não separa (2026-11-22)

**Status:** 🟢 Insight publicado na `main` (`d3fbce9`). Material sob autorização
do dono, áudio **fora** do repositório (ADR-0013).

### O que entrou

- [`docs/insights/2026-11-22-faixas-de-hz-da-bateria.md`](insights/2026-11-22-faixas-de-hz-da-bateria.md)
  — nove faixas com bateria (três `3/4`, três `6/8`, três `4/4`), o mapa de Hz por
  peça e o registro do que **não** funcionou.

### Medido — medianas das nove

| peça | ≤300 Hz | 1,5–5 kHz | 6,5–13 kHz |
|---|---|---|---|
| bumbo | **53%** (25–68) | 1% | 0% |
| caixa | 13% | **65%** (48–76) | 25% |
| chimbau | 13% | 25% | **60%** (47–75) |

Distribuição por família estável nas nove: **32–57% grave, 21–38% médio,
13–45% agudo**.

### O que ficou decidido

- **Para a partitura de bateria:** bumbo e caixa se separam **por banda**; caixa e
  chimbau **não** — cada um tem 25% da energia na faixa do outro, simétrico. O que
  os separa é o **decaimento** (caixa 150–250 ms, chimbau fechado ~50 ms).
- **Para o metro:** energia de banda no mix **não é o caminho**. A normalização por
  banda foi aplicada e não bastou.

### Ressalvas

- **O motor devolve `3` para o `3/4` e para o `6/8`**, com margem 0,00–0,04 em oito
  das nove — **abstenção disfarçada**. Nenhuma leitura de metro deste material
  pode ser usada como acerto.
- **O lado `3/4` do gabarito antigo não serve para isto:** nos hinos a banda de
  1,5–5 kHz é o **coral**, não uma caixa.

## R4 · A regra do dono para `3/4` × `6/8`: validada, e o que falta é a barra (2026-11-22)

**Status:** 🟢 Na `main`. A regra foi **validada**; o nome do compasso continua
aberto no motor, e agora se sabe exatamente por quê.

### O que entrou

**`Compasso.dobra`** (`emdois`/`emtres`/`indeterminada`) com
**`correlacao_meio`**, **`correlacao_terco`** e **`margem_dobra`** — a
autocorrelação do envelope de novidade no **meio** e no **terço** do compasso,
comparadas. É a regra proposta pelo dono: em `6/8` as metades são espelho e o
envelope casa em `T/2`; em `3/4` os três tempos repetem e ele casa em `T/3`.
Três testes herméticos e limiar de abstenção calibrado no material.

### Medido

| material | resultado |
|---|---|
| sintético `6/8` (bumbo 1, caixa 4) | `A(T/2)=0,532` contra `A(T/3)=-0,015` |
| sintético `3/4` (bumbo 1, caixa 2 e 3) | `-0,048` contra `0,763` |
| `Me Derramar` (é `6/8`), no motor | **`emdois`, margem 0,332** |
| nove faixas de banda, no motor | 5 abstenções · 4 decisões · **3 certas, 1 errada** |
| seis faixas, experimento em Python (envelope 11 ms) | **5 de 6** com a barra do motor |

### O que ficou aprendido

- **A regra é estrutural e é a melhor medida de metro que o projeto teve** — ela
  separa os casos ideais sem ambiguidade e acerta 5 de 6 no material real.
- **A correção `n/(n-k)` não é cosmética:** sem ela a comparação é viciada a
  favor do terço e o `6/8` ideal é lido como simples. Foi o primeiro erro que o
  teste pegou.
- **O erro, quando há, é de nível do `T`, não da regra:** com o pico mais forte da
  autocorrelação dá 4 de 6; com a barra, 5 de 6.

### Ressalvas

- **O ciclo tem de ser a barra.** Em compasso composto o ciclo que o motor mede é
  o **grupo de acento** (3 subdivisões) — medir a dobra ali conta subdivisões,
  não metro.
- **A margem no motor é menor que no Python** porque a janela 4096/salto 1024
  suaviza o envelope. O caminho é um envelope dedicado mais fino, **não** um
  limiar mais frouxo: o limiar ficou em 0,05 e o motor prefere abster.

## R4 · A escala da barra vem da harmonia: o hipercompasso do corpus, medido e corrigido (2026-11-24)

**Status:** 🟢 Na `main`. A escala da barra está travada; o **veredito** continua
sem verificação independente — e isso está declarado.

### O problema, medido em 40 músicas reais

O motor lia **2 a 5 barras** no corpus de `~/Music/MP3`:

```
barra mediana (percussao)   5,08 s
troca de acorde mediana     1,90 s     <- a escala em que a musica anda
razao                       2,16 a 5,19
acima de 6 s                17 das 40
```

É o **hipercompasso**: a bateria discreta faz o período da percussão disparar. O
**mesmo motor** que acerta **6 de 6** no gabarito independente.

### O conserto: a bateria dá a fase, a harmonia dá a escala

A troca de acorde cai na fronteira da barra. Então a barra é o candidato `T/k`
(`k ∈ {1,2,3,4}`) **mais próximo do intervalo mediano entre trocas**, com o
**alinhamento às fronteiras** como desempate e o maior ciclo como desempate final.
`percussao::medir` passou a receber as fronteiras de acorde.

**Duas tentativas anteriores foram medidas e refutadas, e ficam registradas:**

| tentativa | corpus | gabarito | veredito |
|---|---|---|---|
| subdivisão interna separa `4/4` de `6/8` | 3, 5 e 3 acertos de 8 | — | não separa |
| filtro fisiológico aplicado ao **contraste** | 5,08 → 4,81 s | **6 → 5 de 6** | revertido |

### Medido

| | antes | depois |
|---|---|---|
| corpus · barra mediana | 5,08 s | **1,76 s** |
| corpus · na faixa 1,5–2,5 s | — | **29 de 40** |
| corpus · acima de 4 s | 17 de 40 | **0 de 40** |
| corpus · razão barra/troca | 2,2 a 5,2 | **0,93** |
| gabarito independente | 6 de 6 | **6 de 6** |
| testes | 80 | **150 no workspace** |

### O que ficou aprendido

- **A dobra e a subdivisão são ortogonais, e a ordem importa.** A dobra (`×1,5`,
  `×2`) conserta o bumbo que toca menos de uma vez por compasso, e quem decide é o
  **contraste** — é o que acerta o gabarito. A subdivisão (`÷2`, `÷3`, `÷4`)
  conserta o hipercompasso, e quem decide é a **harmonia** — o contraste degenera
  no denominador nulo (`5e8` contra `3,3e8`) e prefere o ciclo longo.
- **O alinhamento às fronteiras de acorde, sozinho, não serve** — medido: os
  custos dele saem todos entre 0,40 e 0,50 (quase não discrimina) e ele **quebra o
  `fallin`**. Ele entra como **desempate**.
- **O porte é um lugar onde o erro entra.** Aplicada ao ciclo bruto, a harmonia
  quebra o `binky` (de `3/4` decidido para binário oferecido errado) — o ciclo
  bruto dele é 0,93 s, a dobra dá a barra de 1,39 s, e o alvo harmônico dele é
  4,46 s, **três barras adiante**. A simulação em Python usava o ciclo **pós-dobra**
  e por isso não pegou o erro.

### O piso de confiança: a hipótese tem de se confirmar

O veredito ficou **mais confiante** — as leituras `3/4` decididas passaram de 6
para **15 de 40**. E **comparar dois contrastes e ficar com o maior não é
decidir**: medido, as 15 vinham de contrastes **abaixo de 1** (`0,65` contra
`0,60`; `0,57` contra `0,45`).

**Dois discriminadores foram testados e nenhum separa:**

| métrica | gabarito (3/4, devem decidir) | corpus (as 15) | separa? |
|---|---|---|---|
| alinhamento às trocas de acorde | 0,00 · 0,17 · 0,50 | até 0,31 | **não** |
| margem de contraste (`34 − 68`) | +0,11 · +1,41 · +1,44 | até +0,63 | **não** |
| **contraste `3/4` absoluto** | **1,24 · 1,76 · 2,08** | 0,47 a 0,86 · **e 2,04** | **quase** |

**A regra (`CONTRASTE_CONFIRMA = 1,0`): um `3/4` só é decidido com o contraste
`3/4` acima de 1.** A hipótese tem de se **confirmar** (os terços carregarem mais
que o resto), não apenas vencer a alternativa. O que fica abaixo é **oferecido**,
com `3/4` entre as alternativas — a estrutura ternária é medida, o nome não.

| | antes do piso | depois |
|---|---|---|
| gabarito · `3/4` decididos | 3 de 3 | **3 de 3** |
| gabarito (total) | 6 de 6 | **6 de 6** |
| corpus · `3/4` decididos | 15 de 40 | **2 de 40** |
| corpus · ternário oferecido | — | **13** |

### O veredito do dono e a regra final: a barra tem de ser plausível

**Dez músicas ouvidas e adjudicadas pelo dono (2026-11-24): as dez são `4/4`** —
as duas que o motor decidia `3/4` são falsos positivos, e as sete que ele ofereceu
são abstenções corretas.

**O piso de contraste não bastou, e isto é medido:** `Meus Passos` tem contraste
**2,04** — **maior que o `binky` do gabarito (1,24)** — e é `4/4`. **Nenhum limiar
de contraste separa o certo do errado.**

**O que separa é a plausibilidade da barra:**

```
gabarito (3/4 certos)      0,90 · 1,39 · 1,93 s
falsos positivos           0,64 · 0,43 s        <- abaixo do piso fisiológico
```

As duas erradas dão **283 e 421 BPM por batida de `3/4`** — o bumbo toca em **todo
tempo** e o ciclo cai na **batida**. **O dono descreveu o que o motor não vê:**
*"contagem para não se perder… `1 e 2 e 3 e 4 e`"*. As dez são `4/4` com a caixa
em contratempo e repiques no `e`.

**A regra final:** `reconciliar` só afirma `3/4` com **as duas** condições —
contraste confirmado (**> 1**) **e** barra dentro da faixa fisiológica. Sem
qualquer uma, a estrutura ternária é **medida** e **oferecida**, com `3/4` entre as
alternativas, e a `regra` **nomeia o motivo**.

| | antes | piso | **gate da barra** |
|---|---|---|---|
| gabarito · `3/4` decididos | 3 de 3 | 3 de 3 | **3 de 3** |
| gabarito (total) | 6 de 6 | 6 de 6 | **6 de 6** |
| corpus · `3/4` decididos | 15 de 40 | 2 de 40 | **0 de 40** |
| corpus · falsos positivos medidos | 2 de 2 | 2 de 2 | **0 de 2** |

### A tentativa de refutação — cinco contra-argumentos, nenhum vence

Antes de fechar a R1, o dono pediu que eu tentasse **derrubar o próprio
diagnóstico**. Os cinco, e o que cada um mediu:

| contra-argumento | resultado |
|---|---|
| **A** · "10 de 10 na oferta" prova algo? | **Vence — contra mim.** A oferta binária é sempre `[6/8, 4/4]`, então a métrica é vazia. Retirada. |
| **B** · o ritmo harmônico em batidas decide `4/4` vs `3/4`? | **Falha.** Mede a *taxa* de troca (gabarito ~6,0; corpus ~3,2), não o metro. |
| **C** · a escala está fechada? | **Vence em parte.** **6 das 40** ficam abaixo do piso fisiológico — o ciclo caiu na batida — e a mediana de 1,76 s esconde duas populações. |
| **D** · o gate está ajustado em dois pontos? | **Vence em parte.** A margem é de **0,05 s** (`delilah` 0,90 contra o piso 0,85) — fina, ainda que não exercida pelo corpus. |
| **E** · a razão barra/batida decide o compasso? | **Falha.** As faixas se sobrepõem inteiramente (0,75–4,03 no corpus; 1,50–2,97 no gabarito). |

### O sexto contra-argumento — a regra do dono, testada e **refutada**

O dono propôs uma regra nova, **musicalmente correta**: *"se a música sustenta a
batida em três, é `6/8`; se não sustenta, é `4/4`"*. Implementada e medida, ela
**falha** — e o modo da falha é a lição do dia.

**O que parecia separação limpa** (os `6/8` do Bennett com `escore_68` de
12,00 · 2,89 · 1,06 contra os `4/4` do corpus em 0,26 a 0,78) era a **taxa-base**:
o corpus é quase todo `4/4`, então "`4/4` por padrão" acerta por acidente.

| conjunto | taxa-base | resultado |
|---|---|---|
| corpus (gospel) | quase todo `4/4` | 13 de 15 — **acidente** |
| `EstudoMetro` — nove clássicos documentados, **3 de cada** | balanceado | **1 de 9** |
| hinos com compasso declarado | ternário | **0 de 4** |

**A falha tem forma:** os hinos saem **invertidos** — os `6/8` viram `3/4` e os
`3/4` viram `6/8`. O `escore_68` (a caixa na metade) dispara em `4/4` com a barra
em fração (`back-in-black` 6,16) e o `escore_34` (a caixa nos terços) dispara em
`6/8` (`Me Derramar` 1,01). **Os dois contrastes não medem o que a regra pede.**
Revertido, sem exceção.

**A lição, e é de método:** um conjunto com a **mesma taxa-base** da classe que
você quer prever **não mede nada**. Foi um conjunto **balanceado** — e um com a
**taxa-base oposta** — que mostrou o erro. **Contar as classes antes de contar os
acertos.**

### Ressalvas — o que isto **não** conserta

- **O núcleo do diagnóstico sobrevive:** nenhuma das cinco tentativas achou um
  sinal que separe um compasso ternário de uma subdivisão ternária de um binário.
  **Onde não há evidência, a resposta honesta é a oferta.**
- **O que se pode afirmar, e é medido:** o motor **não afirma um nome errado em
  nenhuma das 40**, a oferta **estreita o espaço** (de três nomes para dois) e a
  `regra` **diz qual evidência falta**; e **onde ele afirma, acerta** (3 de 3 no
  gabarito).
- **A escala não está fechada em 40 de 40** — o defeito do `×k` (o ciclo caindo na
  batida) atinge **6 das 40**, e o gate da barra é o que impede que ele vire
  afirmação.
- **A direção `×k` continua refutada** (o alvo harmônico do `fallin` é 1,5 barra e
  a escolha ia para 2,82 s): **não é um candidato a mais, é outro critério.**
- **A separação `4/4` × `6/8` continua aberta:** a subdivisão interna foi testada
  em três variantes e nenhuma separa (3, 5 e 3 acertos de 8).




## R4 · As figuras da melodia não fecham a lacuna — o instrumento não existe (2026-11-22)

**Status:** 🔴 **Não entregue, e a razão está medida.** Nenhum código publicado.

Ideia do dono: transcender para MIDI e ler as **figuras rítmicas** da melodia —
mais semínimas seria `3/4`, mais semínima pontuada seria `6/8`.

**A tese musical é correta**, e é a saída natural do beco do envelope: o envelope
soma tudo e é ambíguo, a melodia é uma linha só. Implementei a segmentação e
**medi antes de publicar**.

### Medido — duas rotas, as duas falharam

| rota | resultado |
|---|---|
| segmentar por mudança de classe de altura | **64–81% das notas entre 0,12 e 0,20 s** — pico colado no mínimo |
| + filtro de moda de 0,12 s | 55–75% no piso; as notas **aumentaram** (`house-rising-sun` 535 → 728) |
| cortar por ataque na banda da voz (200–1000 Hz) | **os mesmos ataques do espectro cheio** — 101 contra 101 |

**Causa:** a classe oscila a ~7 Hz. Vibrato de voz é 4–7 Hz e cruza a fronteira
de semitom; cada cruzamento corta a nota. A 43 quadros/s, 0,12 s = 5 quadros — a
janela é **menor que o período do vibrato**, então nenhum filtro curto separa
"vibrato numa nota" de "duas notas". E a banda de 200–1000 Hz não isola a voz: os
ataques dela são a bateria.

### Decidido

- **Revertido.** Uma lista de notas errada em 75% é pior que lista nenhuma, e um
  MIDI feito dela seria ficção com carimbo de transcrição.
- **O que falta não é limiar:** é **rastreador de nota** (ataque **e** altura
  juntos) ou **stems** — a parte com ML da R4 etapa 2, atrás do portão.

### Aprendizado

**Uma tese certa não basta: o instrumento tem de existir antes da medida.** A
ideia do dono estava certa e o resultado foi um pico no mínimo de duração — o
sinal de instrumento quebrado, não de música. É o mesmo padrão do "74–99% dos
ataques são graves" desta sessão: **resultado implausível é denúncia do aparelho
antes de ser descoberta.**

## R4 · O gabarito independente derruba o `5 de 6`: viés de seleção (2026-11-24)

**Status:** 🔴 **A medida da dobra não generaliza.** O motor acerta **1 de 8** no
gabarito independente. Corrigido no produto: o nome virou sugestão.

### Os músicos confirmam a regra

Quatro vídeos trazidos pelo dono, todos sobre `3/4` × `6/8`. O texto saiu das
legendas automáticas e as respostas, dos **frames** do vídeo de 15 min.

- `Jay Fenichel`: *"it all has to do with **how you subdivide the six** — divide
  by **two** → two groups of three, that's 6/8; 3/4 is the opposite, divide by
  **three**"*.
- `David Bennett`: `3/4` = **simple triple** (três tempos fortes, cada um em
  dois); `6/8` = **compound duple** (**dois** tempos fortes, cada um em três) —
  *"68 has two strong beats in a bar, not six, but two"*.

**É a `dobra`** — a comparação `A(T/2)` × `A(T/3)` é literalmente "dividir o seis
por dois ou por três". A regra estava certa.

### E confirmam a ambiguidade como fato musical

Bennett: em andamento **lento** o `6/8` *"can start to sound like 3/4 because our
ear can't latch onto the two beats"*; em andamento **rápido** o `3/4` soa como
`6/8`. Fecha: *"it comes down to the way you want to feel the music"*.

**O gargalo da barra não é só engenharia — é ambiguidade que profissionais
reconhecem.**

### O gabarito, e o resultado

| música | Bennett | o motor |
|---|---|---|
| Mull of Kintyre | 3/4 | **3/4** ✓ |
| We Are The Champions | 6/8 | sem nome |
| My Favorite Things | 3/4 | sem nome |
| Delilah | 3/4 | 6/8 ✗ |
| Fallin' | 6/8 | 4/4 ✗ |
| Say Something | 6/8 | 3/4 ✗ |
| The Times They Are a-Changin' | 3/4 | sem nome (alternativas certas) |
| Manic Depression | 3/4 | **3/4** ✓ |
| Binky | 3/4 | 4/4 ✗ |

**Entre os oito novos: 1 de 8.**

### O que ficou decidido

- **O `5 de 6` era viés de seleção** — medido num conjunto que eu escolhi. A
  medida **não generaliza**.
- **A margem não é confiança:** no gabarito as margens de acerto e erro se
  sobrepõem (0,401 contra 0,243 · 0,190 · 0,053).
- **O nome virou sugestão; as alternativas vêm sempre; a cifra carrega
  `{comment: …}` e não `{time: …}`.** Gravar um palpite de 1/8 como fato é pior
  que não gravar — e `{time: …}` é a decisão do músico.
- **O gabarito fica como régua:** nenhum ajuste novo sem medir nele.

### Aprendizado

**Teste escolhido por quem construiu não é teste.** O `5 de 6` me deu confiança
por horas; o `1 de 8` veio de material que **outra pessoa** escolheu e rotulou. A
diferença entre os dois números é o tamanho do meu viés — e ela só apareceu porque
o dono desconfiou do conjunto, não do código.

## R4 · O metro: cinco medidas, uma funciona, um gargalo só (2026-11-22)

**Status:** 🟡 **Investigação fechada.** A medida certa existe (`Compasso.dobra`),
acerta **5 de 6**, e o que falta é uma peça nomeada.

| medida | resultado |
|---|---|
| perfil de acento no mix | chapado — 0,42 em `m=3` **e** em `m=6` |
| perfil por banda no mix | 0,5–1,5 em oito de nove |
| perfil por banda na componente percussiva (HPSS) | 0,43–1,35, sem estrutura consistente |
| figuras rítmicas da melodia | fase plana, 11–27% — **refutada para cantado** |
| **dobra `A(T/2)` × `A(T/3)`** | **5 de 6**, nos dois níveis de `T` |

### O que ficou decidido

- **A dobra é a medida.** O erro dela é sempre de **nível do `T`**, nunca da
  regra; escolher o nível pela decisividade troca o erro de lugar, não melhora.
- **Aceitar 5 de 6 com abstenção.** O limiar de 0,05 descarta as margens finas —
  e margem fina não é evidência.
- **Parar de procurar medida nova.** Cinco caminhos independentes apontaram a
  mesma peça faltando: **a barra** — decidir se o ciclo medido vale um grupo ou
  dois.

### Aprendizado

**Hipótese refutada não é trabalho perdido — é o mapa do que não é.** A melodia
não nomeia o metro em música cantada porque **a sílaba conta a história e o
compasso é a cena**: a fala atravessa a barra. A metáfora é do dono e ela é a
explicação medida: a fase dos inícios melódicos é plana porque o texto não tem
compasso.

## R4 · O alinhamento ganha um banco de provas: verdade conhecida, dentro do repo (2026-11-26)

O alinhamento tinha **um** gabarito — 40 linhas marcadas à mão numa música real — e ele vive **fora** do repositório, é conteúdo de terceiro. Medição que depende de material de terceiro não vira gate, e tentativa sem medição vira ajuste no escuro. Construí o instrumento que faltava.

### O que o benchmark tem, e por que ele vale

`crates/mir_engine/tests/alinhamento.rs`: **seis** desenhos sintéticos com **início de linha conhecido** — blocos separados, introdução instrumental, canto sem pausa, **repetição**, **duração desigual** e **ataques densos**. O último é a **classe difícil** que faltava: os demais têm um ataque por linha (tom contínuo), e é por isso que o banco aprovou um mecanismo que o material real reprovou.

**A primeira versão não prestava**, e isso é o achado. Com quatro casos uniformes, todos deram **0,00–0,02 s**: o modelo proporcional acerta quando as linhas têm a mesma duração e o mesmo texto. Um conjunto assim mede a imaginação de quem o montou. O sinal veio de **fabricar o caso difícil**: linhas com o **mesmo texto** (mesmas sílabas) e durações de **1 s e 5 s** alternadas — onde o modelo proporcional *tem* de errar. Deu **1,65 s**. É o caso que dá sentido ao banco.

### Dois mecanismos novos, os dois rejeitados pelo banco

| mecanismo | benchmark | gabarito humano |
|---|---|---|
| encaixe no ataque precedido da **maior pausa** | `duracao_desigual` **inalterado** (1,65 s) | **0,7 s** — melhora |
| fronteiras pelos **maiores intervalos** entre ataques | `sem_pausa` **2,09 s**; `duracao_desigual` **5,00 s** | pior |

O primeiro é o caso que justifica o banco inteiro: melhorou o gabarito humano (**1,0 → 0,7 s**) e **não fez o que prometia** no caso que separa. O encaixe **refina um palpite errado** — a janela de 1,2 s nem alcança um erro de 1,9 s. Sem o benchmark, o ganho de 0,3 s teria entrado como correção, e a próxima sessão herdaria um mecanismo que mente.

**Somatório honesto:** **sete** mecanismos de alinhamento medidos nestas duas sessões (dois entraram — o piso por proeminência e a frase curta sem linha; cinco saíram). O erro segue em **mediana 1,0 s** no gabarito humano, e o banco agora **reprova** as ideias óbvias em segundos de `cargo test`, sem gastar o gabarito de terceiro.

### O banco aprovou o que o material real reprovou — e essa é a lição

O mecanismo de **fronteiras pelos maiores intervalos entre ataques** fez o banco ir a **0,01 s nos cinco casos** (1,65 s → 0,01 s no caso que separa) e **piorou as caudas no material real** (p90 2,6 → **7,1 s**, máximo 4,5 → **8,6 s**). Rejeitado — e o veredito é do material do produto.

O que isso revela é uma **lacuna de cobertura no próprio banco**: os cinco casos de então tinham ataques **limpos e bem separados**; no áudio real os ataques são densos, e "o maior intervalo" deixa de distinguir fronteira de sílaba. **O conjunto que eu construí não tem a classe difícil** — e um gabarito de terceiros, mesmo de **uma** música, pegou o que o conjunto sintético aprovou. É a lição do `conjunto-de-teste-de-fora` com o meu conjunto no papel de "conjunto próprio": ele mede a minha imaginação.

**O que o banco pagou mesmo assim:** achou **um bug meu** — eu deixava o intervalo **até o fim da frase** entrar como candidato a corte, o que mandava uma fronteira para o fim do trecho (5,00 s em vez de 1,65 s). Em segundos de `cargo test`. E separou, nos casos uniformes, um erro de 0,02 s de um de 1,65 s — o que é o mínimo que um instrumento precisa fazer.

**Aberto, e agora com o alvo certo:** o banco precisa de uma **classe difícil** — ataques densos, como no áudio real —, e é ela que falta para ele poder arbitrar sozinho. Enquanto não existir, o gabarito humano continua sendo o árbitro, e é ele que vive fora do repositório.

## R4 · Alinhamento: as constantes em escala, e três hipóteses refutadas (2026-11-25)

Depois de baixar o erro de **9,7 s para 1,0 s**, sobraram três pendências. Medi cada uma — contra o gabarito humano e contra **24 músicas** do repertório — e o resultado foi mais mapa do que número.

### O que a escala diz sobre a constante

`scripts/medir-frases-lote.py`, 24 músicas: a **cobertura** das frases tem mediana **77%** e mínima **54%**, com **0 de 24 abaixo de 30%**. Ou seja, o piso por **mediana** — a correção que baixou o erro — **não corta voz em música nenhuma**. A constante generaliza nessa dimensão, e isso era a pergunta certa a fazer.

### O que a escala revelou, e não era o que eu esperava

**21 de 24 músicas têm frase acima de 20 s**, com frases de **133,6 s**, 91,4 s, 91,2 s, 86,3 s. O detector junta trechos cantados inteiros — e o alinhamento, sendo proporcional, então espalha linhas por spans enormes. **O problema estrutural não é de uma música: é a norma.**

### Três hipóteses refutadas, com o número de cada lado

| hipótese | mediana no gabarito | veredito |
|---|---|---|
| cortar a frase longa no **ataque mais forte** | 4,0 s (era 1,0) | pior |
| cortar a frase longa na **maior pausa** | 3,2 s | pior |
| encaixar o início da linha no **ataque mais próximo** | 1,0 s | inócuo |
| encaixar no ataque **precedido da maior pausa** | 0,7 s | melhor no gabarito, **pior na verdade conhecida** |

A quarta hipótese é a lição. Ela melhorou o gabarito humano (mediana **1,0 → 0,7 s**, p90 **2,6 → 2,3**) — e **quebrou a asserção de verdade conhecida** da fixture sintética (a primeira linha saiu de `inicio_s < 1,0 s`). **Quando um ganho num conjunto pago e uma perda no conjunto de verdade conhecida aparecem juntos, o ganho não é o que parece** — foi revertida, e o número fica registrado para não ser retentada como ideia óbvia.

### O que fica

O alinhamento em **mediana 1,0 s · p90 2,6 s · máx 4,5 s** no único gabarito humano disponível. As três pendências seguem abertas — e agora com o mapa de três caminhos que **não** são o caminho. O que a evidência aponta como próximo é diferente dos três: o problema é a **frase de 20 a 133 s**, e cortá-la por sinal de voz (ataque ou pausa) não funcionou; o que falta é uma camada que o motor **já calcula** e o alinhamento ignora — as **seções**.

## R4 · O alinhamento de linha, medido e corrigido: 9,7 s → 1,0 s (2026-11-25)

Com a letra marcada à mão pelo dono na **ordem cantada** (40 linhas, com repetições), o alinhamento do motor ficou medível — e o erro, **estruturado**. Duas causas apareceram, e as duas eram de **mecanismo**, não de limiar:

1. **O detector de frase vocal abria frase na introdução instrumental.** O piso era **2% do pico**, **abaixo** do nível da introdução (percentil 32 da faixa vocal, contra 49 do refrão mais baixo). Trocado pela **mediana** da faixa vocal na música inteira — "a frase tem de ser proeminente na música, não só acima do máximo local".
2. **Toda frase recebia ao menos uma linha.** Uma frase falsa de **1,0 s** na introdução consumia a primeira linha e **empurrava as 39 seguintes**, o que explica o erro crescer de −12 s para +32 s ao longo da música. Frase curta demais para caber uma linha (< 1,5 s) passou a receber **zero**.

**Medido:** mediana **9,7 → 1,0 s**; p90 **16,2 → 2,6 s**; máximo **32,0 → 4,5 s**; viés **−0,2 → +0,7 s**. A 70 BPM, 1,0 s é **menos de um compasso** — a diferença entre "inutilizável" e "revisável".

**Prova negativa:** revertida a correção, a primeira linha volta a **0,0 s** e o teste `introducao_instrumental_quieta_nao_recebe_linha` **reprova**.

**Onde ainda erra, e é honesto dizer:** o pior caso (4,5 s) está nas últimas repetições da ponte, e o erro cresce para o fim. O modelo é **proporcional** — distribui as linhas por duração de frase e por número de sílabas —, **sem nenhuma evidência acústica por linha**: é de onde vem o piso de ~1 s que sobra. E as constantes (a mediana como piso, o corte de 1,5 s) foram medidas em **UMA** música com gabarito — reconferir no repertório.

**Método:** o gabarito humano virou **verificador** (`scripts/medir-alinhamento.py`, que o consome por caminho, fora do repo) e **teste do repo** (fixture sintética, independente de material de terceiro). Duas escalas, uma para o produto e uma para o gate.

## R4 · A letra na ordem cantada: o alinhamento por linha medido contra marcação humana (2026-11-25)

O dono marcou a letra do primeiro vídeo — **40 linhas na ordem cantada, com as repetições e o instante de início de cada uma**. Isso deu a **primeira referência humana de tempo por linha** do projeto, e ela mede justamente a base do "acorde sobre a sílaba": o alinhamento de linha.

**Resultado (motor × marcação humana):**

| | |
|---|---|
| Linhas casadas | **40 de 40** — e o motor **reconheceu as repetições** (24 linhas marcadas `repete`) |
| **Erro do início de linha** | **mediana 9,7 s · p90 16,2 s · máx 32,0 s** |
| **Viés global** | **−0,2 s** — a média **esconde** o erro |
| Confiança do alinhamento | 0,40–0,75 (baixa) |

**O erro é estruturado, não ruído:** as ~20 primeiras linhas saem **adiantadas** — o refrão foi alinhado a **7,2 s**, dentro da *introdução instrumental* que o próprio motor rotula sem canto; as ~20 últimas saem **atrasadas**, acumulando até **+32 s**. Ou seja: começa adiantado, termina atrasado, e **a média dá zero**. Quem olhasse só o viés concluiria "alinhado".

**Por que isto decide:** a 70 BPM, **9,7 s de mediana são ~8 compassos**. Nenhuma promessa de "acorde sobre a sílaba" sobrevive a isso — e o gargalo **não é o timestamp de palavra** (230 ms), é o **alinhamento de linha** (9,7 s), uma ordem de grandeza maior. Confirma e **quantifica** o `PENDING` "afinar o detector de frase vocal", que estava calibrado em dois casos.

**Confirmação de graça, e uma correção minha:** as marcas humanas de seção (**19 / 50 / 77 / 104 / 132 s**) batem com as **trocas de página do primeiro vídeo** (**19 / 49 / 76 / 104 / 131**) **dentro de 1 s**. A paginação do vídeo **estava sincronizada** — minha suspeita de "timer" estava errada. Contra ela, as fronteiras de seção do motor ficam a **0,2–7,4 s**, mas **perdem a primeira troca (19 s)** e super-segmentam (12 fronteiras para 7 seções humanas).

**Nota de conteúdo:** a letra marcada é arte de terceiro e **ficou fora do repositório** (`~/Downloads`); aqui só os números.

## R4 · Áudio real de voz cantada: transcrição, cifra e o tropeço das repetições (2026-11-25)

Fonte: *"Teu Santo Nome — Gabriela Rocha (Cifra e Letra)"* (canal Adoração e Cifra), escolhida pelo dono. O vídeo é **estático paginado** (4 páginas trocadas em 19/49/76/104/131 s), **não** karaokê — medido: rolagem vertical **zero**, nenhum evento por linha, e o "destaque" que eu supus era a **luz de fundo** (fixa em y≈91). Minha hipótese de que o vídeo daria tempo de graça foi **refutada por medição**. Ele vale como **cifra e letra humanas**; os acordes saem por OCR (Vision, 720p) **mais o olho** — o OCR troca `Em`→`E` e `Final: C Am C`→`A`.

### Transcrição em voz cantada real — a primeira medição

- **Recall da letra: 91,4%** das palavras distintas — e **≈100% nas linhas cantadas** (as 9 ausentes são as **instruções** `C (Repete Até o final)` / `Final: C Am C` e um `pó`).
- Palavras emitidas **fora do vocabulário da letra: 3,1%** (`bom`, `dorara`=dobrará, `musica`).
- **Nenhum loop de invenção** — o modo de falha do `tiny`/`base` não aparece no `medium`.

**Duas correções de rumo, as duas por conferir o instrumento:**
1. A "precisão 58%" da primeira conta era **artefato**: a referência é **deduplicada** e a música **repete**, então as repetições contavam como invenção. O sinal honesto é o vocabulário (3,1% fora).
2. O **WER 0,50 do tier sintético estava inflado pela construção**, não pelo modelo: a fala TTS não tem pausa entre palavras ("sobre nós" funde em "obranós"). Em áudio real cantado, com pausas, o `medium` **acerta**.

### Cifra contra a cifra humana

- **Tonalidade: `G`** — bate com a cifra humana (Am C G D Em ⇒ G maior). Motor: `G`, correlação **0,94**, margem 0,18, segunda `Em`.
- **Raiz certa em 93,4%** dos trechos — A, C, G, D e E são **exatamente** as raízes da cifra humana.
- **Rótulo exato em 29,2%** — o ruído está na **qualidade**: o motor emite `G5`, `C5`, `D5`, `Cmaj7`, `Am7` onde o humano escreve `G`, `C`, `D`, `Am`. É o mesmo defeito já registrado (potência e terça fraca), agora **quantificado contra referência humana**.

### O tropeço — e é de produto

A cifra/letra de **qualquer** fonte traz as linhas **distintas**, e a **gravação repete seções**. Alimentando o motor com as 17 linhas distintas e **sem as repetições**, o refrão foi alinhado à **introdução instrumental** (0–27,6 s, energia 0,31), onde **não há canto** — o vídeo mostra a página do refrão de 19 s a 49 s. **Consequência: "acorde sobre a sílaba" não é medível assim**, e o fluxo `--letra` precisa da **ordem cantada com as repetições** (ou de detecção de repetição). Sem isso, o alinhamento erra de seção inteira, e o acorde cai na sílaba errada por construção.

**Nota de conteúdo:** letra, cifra, áudio e quadros **ficaram fora do repositório** (arte de terceiro); o áudio foi obtido pelo `yt-dlp` como **ato do dono** (ADR-0013). No repositório entram **só os números**.

### Segundo vídeo (karaokê de cifra): mais um instrumento testado, e ele não separa (mesmo dia)

O dono mandou um segundo vídeo, *"Cifra do louvor DIZ (YOU SAY) — Gabriela Rocha"*, dizendo que a cifra está sincronizada com o instrumento. Ele **mostra a letra** (ao contrário do que se supunha) e destaca o **acorde atual em verde** — os dois pelo criador. Testei os dois eixos:

- **Tempo de palavra: não existe.** Medi o brilho ao longo da linha da letra em 16 quadros: **plano** (esquerda ≈ direita, constante). A letra troca **em bloco**, com fade — não há wipe palavra a palavra. Hipótese refutada por medição, como a do primeiro vídeo.
- **Timeline de acordes: extraída, e a comparação não separa.** O destaque verde dá uma timeline (G, Bm, Em, C em ciclo). Contra o motor, a **raiz** coincide em **51,5%**, contra **41% de taxa-base** (a maioria "G" sozinha) — **~10 pontos acima do trivial**, e o lado da referência carrega o meu próprio ruído (OCR `Ei`/`Bi`/`c`, verde ausente em quadros). **Não reporto isso como acurácia do motor.**

**Sinal de lado, esse sim informativo:** nesta música o motor declara **decisão frágil** (margem **0,035** sobre a segunda) e **não emite um único acorde menor** — nenhum `Bm`, nenhum `Em` — onde a cifra é `G Bm Em C`. É a "terça fraca" já registrada, agora vista de fora.

**O que fica:** três instrumentos de referência tentados (marcação por orelha, stem de voz, destaque de vídeo) e **nenhum certificado**. O caminho não é achar um atalho — é **medir o atalho**: o destaque verde só vira referência depois de conferido contra marcas humanas. E a marcação do dono, além de destravar a letra na ordem cantada, serve exatamente para isso.

## R4 · Timestamp de palavra do whisper: medido, e o "sílaba exata" não se sustenta (2026-11-25)

O dono retomou a proposta: transcrever o áudio **em casa** (whisper local, sem API de
terceiros) e alinhar o acorde **exatamente sobre a sílaba**. Antes de decidir o
transcritor (a ADR própria que o `PENDING` exige), mediu-se o que a proposta promete
e ainda não existia como número: a **precisão temporal do timestamp de palavra**.

### Instrumento, e a verdade conferida

`scripts/medir-timestamp-asr.py` (versionado, `ruff` limpo, precondições fail-loud).
A verdade é **sintética**: cada palavra é sintetizada isolada (`say`, voz pt-BR), o
silêncio de borda é recortado e a palavra é recolocada num mix com silêncio conhecido
— o onset verdadeiro é a posição onde a amostra foi colada. Isso não basta: a verdade
é **conferida por rota independente** — silêncio exato antes do onset (RMS 0) e
energia ≥5× depois — e **12 de 12** palavras passam. A prova negativa ataca o
verificador: verdade corrompida em +250 ms **reprova**.

### Números (12 palavras × 2 vozes, `whisper.cpp` 1.9.6, Metal)

| voz | modelo | modo | mediana | p90 | máx | viés |
|---|---|---|---|---|---|---|
| Eddy | small-q5_1 | DTW | 236 ms | 305 | 306 | **+227 ms** |
| Eddy | medium-q5_0 | DTW | 386 ms | 580 | 581 | **+328 ms** |
| Flo | small-q5_1 | DTW | 230 ms | 303 | 312 | **+223 ms** |
| Flo | medium-q5_0 | DTW | 379 ms | 564 | 622 | **+373 ms** |

**O que decide:**
- O erro é **sistemático e tardio** — o timestamp marca *depois* do onset — e é
  **estável**: duas execuções dão timestamps idênticos, e o viés quase não muda entre
  vozes. Viés estável é viés **calibrável** por modelo.
- **`medium` — o padrão já escolhido para transcrição — erra mais no timestamp que o
  `small`** (+328/+373 contra +227/+223 ms). Achado contra-intuitivo; fica como
  hipótese a reproduzir, não como conclusão.
- **`t_dtw` está em centésimos de segundo**, não em ms. Tratá-lo como ms erra por 10×.
- **`-dtw` é desligado em silêncio** quando o flash-attn está ligado (o padrão): sem
  `-nfa` os timestamps voltam ao modo heurístico **sem aviso**. O spike mediu o modo
  errado até o log de alta verbosidade revelar a linha
  `dtw_token_timestamps is not supported with flash_attn - disabling`.
- O modo **heurístico** tem mediana melhor (63–122 ms) **só no regime de palavras
  isoladas** — artefato: com silêncio entre palavras o modelo emite um segmento por
  palavra. Em áudio contínuo o segmento abrange a frase e ele colapsa (máx 1000 ms).

### Consequência para o produto

O motor já tem **±0,25 s** de jitter na fronteira de acorde (registrado). Somado a um
erro de palavra de **~230 ms de mediana**, a incerteza para responder "qual sílaba cai
neste acorde" é da ordem de **uma sílaba** a 120 BPM. A promessa de **"exatamente a
sílaba" não se sustenta**: o timestamp de palavra melhora o alinhamento por frase que
já existe (`lyrics::`), mas o resultado é **ponto de partida com revisão humana
obrigatória** — o que a ADR-0012, aliás, já exigia.

### O que não foi medido — e por que é limite, não hipótese

**Erro em voz cantada com música não foi medido.** Dois instrumentos independentes
foram construídos e **nenhum separa**:

1. taxa de acerto do onset de palavra contra ataques da banda vocal (200–3500 Hz):
   **satura** — com ~9,5 ataques/s e tolerância de ±100 ms, o real (0,52) empata com
   o nulo de deslocamento circular (0,48);
2. o controle com *jitter* de até **200 ms** ainda dá **z = +5,9**, provando que a
   medida enxerga "estar numa parte alta da música", não alinhamento fino;
3. casamento de envelope de palavra em fala conectada **degenera** (todas as palavras
   casam no mesmo ponto; `monotona = False`).

Falta o **stem de voz** (o Demucs da ADR-0017 não está instalado nesta máquina) ou uma
**referência anotada à mão** — decisão do dono. Também **descartada** a comparação
DTW × heurístico em áudio real *por índice*: a transcrição deriva ao longo dos 400 s
(p10 de −41,6 s) e o número mede a deriva, não o timestamp.

### Aprendizado de método

**A primeira prova negativa passou por engano.** Ela comparava o erro *absoluto* com a
referência deslocada em 500 ms — e um viés tardio de +227 ms, deslocado, vira um viés
adiantado de −264 ms: o `|·|` **não sente**. A prova foi reescrita para atacar o
verificador (verdade corrompida tem de reprovar), que é o que de fato precisa ser
provado. **Fixar a métrica antes de olhar o número é o que impede o instrumento de
mentir a favor da hipótese.**

### Outros idiomas, e a ideia do dicionário (mesmo dia)

Com `--lingua`, o mesmo viés **se replica em inglês e espanhol** (DTW mediana: pt 230–386 ms · en 274–656 ms · es 167–412 ms) — inclusive o achado contra-intuitivo **`medium` pior que `small`** nos três. Deixa de ser artefato de um idioma.

Sobre o **dicionário de palavras** para validar a inferência (ideia do dono): medido em **fala conectada** com verdade conhecida, o `--prompt` com o **vocabulário da música** derruba o **WER de 0,50→0,08 (pt), 0,50→0,00 (en), 0,25→0,00 (es)**, enquanto a **correção pós-hoc por léxico** chega só a **0,42 / 0,42 / 0,17**. O motivo é medido: **o erro dominante é a fusão de palavras** ("sobre nós"→"obanós"; "over night"→"overnight") e a inserção — nada disso se conserta por ortografia, porque não há palavra errada para corrigir: há **duas palavras viradas uma**. **O peso é assimétrico:** o `--prompt` não custa arquivo nem licença; o léxico custa um asset por idioma. A prática inverte o instinto: **não corrigir depois, condicionar antes.** A versão dura da ideia — restringir a saída ao léxico por **gramática** (`--grammar`, GBNF) — fica como o próximo teste, porque ela muda o modo de falha (troca "erro" por "abstenção") e isso precisa ser medido, não presumido.

**Limite honesto:** n = uma frase por idioma, 12 palavras, voz sintetizada — a direção é forte, o número é de brinquedo. E o `--prompt` no caso ideal usa a letra que já se tem; numa música desconhecida o vocabulário vem do repertório e do contexto, não da letra que ainda não existe.

### O stem de voz não conserta o instrumento — hipótese refutada (mesmo dia)

Instalei Demucs/torch e exercitei o `htdemucs_6s` (a separação dos 90 s saiu em **9 s** de CPU; os pesos baixados têm **52,4 MB e sha256 idêntico ao do `MANIFEST`**). A hipótese era que o **stem de voz** removeria o confundidor e faria o teste de acoplamento enxergar alinhamento fino. **Não faz.** No mix os onsets de palavra **nem caem** na energia vocal (z=−0,7); no stem caem (z=+4,4) — mas a **ladder de jitter fica plana de 0 a 400 ms**: a envelope de voz isolada é quase contínua, então qualquer onset cai em energia e a métrica satura. **A validação do erro absoluto em voz cantada exige referência anotada à mão** — o stem resolveu o confundidor da bateria e não o da continuidade. Hipótese registrada como refutada, com o número de cada lado.

E um GAP que só apareceu por exercer a ferramenta: **`scripts/exportar_onnx.py` não funciona.** O `.th` é um *bag* (`klass/args/kwargs/state/training_args/metrics`) e o script entrega o dicionário errado ao `load_state_dict` — o ONNX do motor não sai. Não corrigi porque o arquivo é de outra sessão (`cline/f5ba4`, que trabalha exatamente no caminho ONNX).

## Infra · A `main` estava impushável nos próprios gates — corrigido (2026-11-25)

Ao fazer o push do spike de ASR (diff de docs + um `.py`, **sem nenhum `.rs`**), a
bateria do `pre-push` reprovou `types` e `test`. Os dois defeitos são **pré-existentes
em `main`**:

- **Gate `test` — bug real.** `tr ' ' '\\n'` (barra dupla entre aspas simples) montava a
  lista de crates como lixo: `-p notation_bundle` virava `-p otatio _bu dle` e o
  `cargo test` abortava com `unexpected argument 'dle'`. Corrigido para `tr ' ' '\n'`,
  provado nos dois sentidos.
- **Gate `types` — escopo errado.** Rodava `cargo clippy --all-targets -- -D warnings`
  no **workspace inteiro** e reprovava por dívida pré-existente: 3 lints de código já
  integrado (`2× useless_vec` em `pecas.rs`, doc comment órfã em `musicxml.rs`).
  Medido: **nenhum push passava por `types`** — o último entrou por escape. Passou a ser
  escopado aos crates que o push toca, como o `test` e o `rustfmt` já eram.

**A dívida de código não foi corrigida de propósito:** `pecas.rs` e `musicxml.rs` são
tocados por **duas branches vivas** (`cline/0d661`, `cline/f5ba4`) e o `rustfmt` quer
reformatar o arquivo inteiro neles — reformatar seria colisão garantida. A dívida fica
no `PENDING` com o comando exato, para quem tocar os crates pagar no mesmo commit.

**Aprendizado de método:** o primeiro diagnóstico do diff de `rustfmt` foi **falso
zero** — eu mandei o `stderr` (onde o rustfmt escreve o diff) para `/dev/null` e contei
as linhas do `stdout`. O filtro escondeu exatamente o sinal que eu procurava. E o
`-A`/escopo do gate não é bypass: a mordida continua provada com
`cargo clippy -p mir_engine` reprovando.

## Infra · O merge pode apagar seção do `CHANGELOG` — e agora não pode (2026-11-26)

O dono pediu para conferir que tudo estava documentado. Conferi **por conteúdo**, não por `git log` — e a conferência pagou: **duas seções e uma subseção minhas tinham sumido** do `CHANGELOG` no `origin/main` (o timestamp do whisper, o fix dos gates e a subseção de idiomas).

**O mecanismo não é o commit — é o arquivo.** O `CHANGELOG` é compartilhado e as sessões o **reescrevem**; num merge em que um dos lados não tem a seção, a ausência vence (deleção de um lado + nenhuma mudança do outro = deleção aplicada). E `git log A..B` continua dizendo que está tudo lá, porque o que se perde é **conteúdo dentro de arquivo**. Foi preciso comparar o **conteúdo** dos dois lados para ver.

**O gate** (`.githooks/check_changelog.py`, ligado na guarda da ref e no `pre-commit`): recusa quando um título `## ` da base não existe no novo. **A primeira versão comparava contagem e não pegou nada** — o merge *aumentou* o total (trouxe oito seções de outra sessão) enquanto perdia três minhas. A própria prova negativa, rodada contra o incidente real, reprovou o verificador; é conjunto de títulos. Foi recolocado tudo do histórico, e o gate ficou provado nos dois sentidos: o incidente real **rc=1**, e `git update-ref refs/heads/main <commit-com-perda>` **recusado pela guarda**, com a `main` intacta.

**Limite declarado:** cobre `## `; subseções `### ` não entram — são renomeadas com frequência, e a subseção perdida teve o conteúdo preservado aqui e no `PENDING`.

## Infra · O falso positivo do `pack-refs`: reproduzido com 61 transações e corrigido (2026-11-26)

Sintoma que apareceu **cinco vezes** nestas sessões e **não reproduzia sob demanda**: `❌ MAIN NÃO ATUALIZADA — Esta operação APAGARIA a branch main`, junto de `error: task 'pack-refs' failed`, depois de commit, merge ou push — **sem nada ser apagado**.

O que destravou foi instrumentar o hook por `core.hooksPath` e capturar **61 transações**. Os dados mostraram o mecanismo: o **`git pack-refs`** emite, para cada ref que empacota, **três** transações na mesma execução — `0000 → sha` (recriação) e depois **`sha → 0000`** ("tira do loose, escreve no packed"). **A segunda é literalmente a assinatura de uma deleção**, e o hook a lia assim. Nenhum discriminador no ambiente: `GIT_REFLOG_ACTION` veio **vazio nas 61**.

**O conserto** é uma marca escrita na transação de recriação, consumida pela "deleção" seguinte **apenas** se o sha for o da `main` atual e a marca tiver **menos de 5 s** — porque recriação e "deleção" acontecem no mesmo comando, em milissegundos.

**As seis provas, e a que importa:** com `stdin` forjado, sem tocar o repositório. Deleção real → **bloqueia**; o par do `pack-refs` → **passa**; deleção real logo depois, com a marca já consumida → **bloqueia**; marca velha → **bloqueia**; avanço passa e recuo bloqueia (o que já funcionava); e ponta a ponta, `git pack-refs --all` com trabalho a fazer → **rc=0, sem saída, `main` intacta**. A prova que importa é a terceira: **o conserto não abriu buraco** — o falso positivo sumiu e a proteção de deleção real continua de pé.

**Virou skill:** `guarda-de-transacao-de-ref` — a regra ("o valor da transação não é a ação"), o discriminador, a prova que impede a porta aberta e o custo de instrumentar por `core.hooksPath`. Registrada na tabela do `AGENTS.md`.

**Lição de instrumentação, que custou:** trocar `core.hooksPath` **desliga todos os outros hooks** — e um commit de sonda caiu **na `main`**, porque o gate que barra commit direto na `main` tinha sido substituído pelo meu instrumento. **O instrumento mudou o que estava sendo medido.** Restaurado com o escape nomeado e a `main` conferida; se eu não tivesse checado, teria publicado um commit de teste.

## R1 · Agenda do culto: a ponte não lia agenda nenhuma — agora lê, e o app mostra (2026-11-26)

O modelo de agenda (`Setlist`/`Execucao`, `schema_version` 2 com cadeia de migração) está provado no núcleo desde 21/11, mas **a ponte não expunha nada de agenda** — medido em `crates/kentron_ffi/src/bridge.rs`: só cifra, música e biblioteca. O app não tinha como mostrar o culto, e o `PENDING` pedia "a interface para montar a agenda".

**O caminho de leitura foi entregue ponta a ponta:** `listar_agenda(base_dir) -> Result<Vec<EventoAgenda>, String>` (com `EventoAgenda`/`ExecucaoAgenda`) lendo `bundle_store::load_setlists`, bindings regerados com o **frb 2.13.0** pinado, `AgendaPage` com os quatro estados (carregando/vazio/erro/lista) abrindo o setlist no **Modo Palco**, e sete chaves de ARB nos **três** idiomas-base.

**Prova:** `cargo test -p kentron_ffi` **21 testes**; **5 testes Rust + 5 de ponte no Dart** carregando o cdylib real (pasta inexistente virando exceção, agenda lida do disco, biblioteca sem agenda = zero eventos, remoção recusada); **71 testes** de Flutter verdes; `flutter analyze` sem achados; `tools/check_arb.py` verde.

**O defeito de produto que apareceu de carona:** `salvar_na_biblioteca` **não mantinha `library.json`** — o app **não listava o que ele mesmo salvava** (`erro ao listar: missing file: .../library.json`), a remoção deixava a obra pendurada no índice e a agenda herdava a falha. Passou a manter o índice (nasce na primeira gravação, é atualizado em vez de duplicado, reescrito na remoção) e **recusa remover obra citada por uma agenda**; índice ilegível **não** é recriado em silêncio. Sentido negativo: revertida a manutenção, **5** testes reprovam; revertido o bloqueio, **2**.

**Aberto:** escrever a agenda na interface, **"repetir a agenda anterior com versões novas"** e o relatório de uso na tela.

## R4 · O GAP das repetições: a letra passa a declarar a ordem cantada (2026-11-26)

O gargalo estava nomeado desde 25/11: a fonte entrega as linhas **distintas**, a gravação **repete seções**, e o refrão acabava alinhado à **introdução instrumental** — sem a ordem cantada, "acorde sobre a sílaba" **não era medível por construção**.

**Mecanismo:** `{bloco X}` … `{fim}` define um bloco, `{canta X}` o canta na ordem e uma linha aceita o sufixo **`(Nx)`**; o motor **expande** o texto para a ordem cantada antes de alinhar. Diretiva malformada (bloco sem `{fim}`, `{canta}` antes de ser definido, `(Nx)` sem linha) **reprova com a linha e o motivo** — três casos com asserção de mensagem, e `(Aleluia)`/`(x)` **não** são marcadores (só `(Nx)`).

**Números, no caso sintético (A B A B depois de introdução sem canto):** sem ordem cantada, **2 de 4** ocorrências alinhadas — a última é cantada aos **12,4 s** e o motor simplesmente não tem onde pô-la; com a ordem cantada, **4 de 4** em `[4,02 · 6,80 · 9,61 · 12,40]` contra a verdade `[4,0 · 6,8 · 9,6 · 12,4]`. O teste afirma explicitamente que a **segunda** ocorrência do refrão cai **depois** da introdução e **não** cola na primeira. O benchmark de alinhamento ganhou o caso `intro_repeticao` (mediana **0,01 s**, máximo **0,02 s**).

**Aberto:** detectar a repetição **sem** a declaração; medir a expansão no repertório real; e o gabarito humano da ordem cantada (o de *Teu Santo Nome*) segue **fora do repositório**.

## Infra · O portão principal estava vermelho — e o app não compilava (2026-11-26)

Antes de abrir qualquer frente, mediu-se o estado real da `main`: `cargo fmt --all -- --check` **exit=1 em 14 arquivos**, `cargo clippy -p notation_bundle` **exit=101** (1 lint), `flutter analyze` **exit=1** (bloco órfão com dois `),` a mais em `song_reader_page.dart`, vindo do `b6a9864`) e **5 arquivos de teste de Flutter que nem carregavam**. E o achado que organiza tudo: `cargo test --workspace` estava **verde** — **nenhum gate Rust enxerga sintaxe Dart**.

**Conserto em três frentes paralelas, particionadas por dono do crate** (`notation_bundle`, `mir_engine`, `kentron_ffi`+app+ARBs), com os paths declarados no quadro **antes** de editar: zero colisão de arquivo, zero rebase. Resultado no integrado: `cargo fmt --all -- --check` = **0**, `cargo clippy --workspace --all-targets -- -D warnings` = **0**, `flutter analyze` limpo, **71 testes** de Flutter e a **bateria completa** (`./scripts/ci-local.sh`) verde.

**Quatro lições de método:**
1. **A partição por dono do crate é o que faz o paralelismo valer.** A dívida de `fmt` era uma só, espalhada em três crates: cada frente pagou o seu pedaço **no commit que já tocava o crate**. Nenhum arquivo compartilhado — e o `fmt` do workspace saiu de vermelho para **0** como união de três commits independentes.
2. **A ordem do pipeline importa para a medição.** O primeiro `flutter analyze` desta sessão acusou 9 erros de `agendaTitle`/`stageTime` "não definidos" — **falso alarme meu**: os arquivos de localização são **gerados** (`gen-l10n`) e o `ci-local.sh` gera **antes** de analisar. Analisar sem gerar mede o cache, não o código.
3. **`git merge` neste repositório leva mais de 30 s** — a guarda da ref roda os verificadores de documentação. Merge tem de rodar em background com log: a primeira tentativa foi cortada no meio pelo shell e parecia não ter acontecido (sem `MERGE_HEAD`, `main` intacta).
4. **Saída condensada mente por omissão.** `git log --format='%ad'` filtrado pelo RTK devolveu **50** commits; remedido com `RTK_DISABLED=1`, eram **318**. Contagem se confere com o filtro desligado.

## Infra · A sintaxe Dart quebrada na `main`: a forense, e o gate que fecha a classe (2026-11-26)

O app **não compilava na `main`** e nenhum gate tinha visto. A forense partiu de uma pergunta só — *por onde passou?* — e cada hipótese foi medida até sobrar a que explica:

| hipótese | veredito |
|---|---|
| `dart format` não pega erro de parse? | **refutada** — no blob do `b6a9864` ele devolve **rc=65** com `line 324, column 9 … Expected to find ';'`; em todas as outras revisões do arquivo, rc=1 (só formatação) |
| o gate `flutter` do `pre-push` não morde? | **refutada** — há log preservado em que ele reprova por **dois `info`** de `analyze` |
| o gate foi pulado por falta de ferramenta? | **refutada** — `precisa_de` devolve 127 e `run_gate` **conta como falha**; não existe skip silencioso ali |
| o gate viu e passou? | **refutada** — **nenhum log preservado** dos gates contém o erro de parse |
| então? | **sobrou o que explica**: o gate só roda **no push** e só quando a faixa enviada toca `apps/`, e a `main` também anda por `merge`/`update-ref` — onde a guarda da ref validava **documentação** e mais nada |

**O gate que fecha a classe:** `tools/verificar_dart.sh` + o gate `dart` na guarda da ref. As decisões vieram de medição, não de preferência: reprova **só** erro de parse (rc ≥ 2), porque `rc=1` é formatação e **12 de 25** arquivos já estão fora do padrão — reprovar isso pararia a `main` por dívida; lê o **blob** (sem export), porque `update-ref` não toca o disco; custa **0,04 s** em 25 arquivos; `dart` ausente **não** é skip silencioso (sem verificação, sem movimento), com `HARNESS_SKIP=dart` nomeado no terminal.

**Provas:** no real, contra o commit do incidente (**rc=1**, arquivo e linha na mensagem) e contra o estado corrigido (**rc=0**); no hermético, o caso **A12** do `test_ref_main.sh` (**SUITE_EXIT=0**), cobrindo a recusa por `update-ref`, a mensagem com arquivo e linha, o escape nomeado e o fato de que `rc=1` **não** bloqueia — com asserção de que a `main` avança de verdade, para o caso não passar vazio.

**Lições de método:**
1. **Sintoma intermitente não se conserta por plausibilidade — se instrumenta e se captura.** Foi assim com o `pack-refs` (61 transações) e foi assim aqui: o que decidiu foi **o log preservado do gate**, não o raciocínio sobre o hook.
2. **O instrumento tem de ser medido nos dois lados.** `dart format` devolve 0, 1 e 65 para três situações diferentes; tratar 1 e 65 igual (como eu faria num primeiro impulso) transformaria dívida de formatação em bloqueio de todo movimento da `main`.
3. **Falso alarme também se publica.** O primeiro `flutter analyze` desta sessão acusou 9 erros inexistentes porque eu rodei **sem** o `gen-l10n` que o `ci-local.sh` roda antes — o arquivo gerado estava velho. A medição estava errada, não o código.
4. **Ao fechar um buraco, declare o que ele não cobre:** o verificador não vê tipo, import quebrado nem teste vermelho; e um push de clone sem `core.hooksPath` (ou `--no-verify`) não passa por hook local nenhum — essa parte é do CI, que roda em PR e semanal, não no push.

## R1 · O Song Bundle passa a carregar o que a ADR-0006 sempre previu (2026-11-26)

A ADR-0006 previa `score.musicxml` e `tabs/*.atex` desde o começo; o v1 gravava **só o `.cho`**. Agora `save_bundle` escreve tudo que o `SongBundle` carrega e **declara tudo no manifesto** (com `/` mesmo no Windows — o manifesto é JSON), e `load_bundle` lê o que o manifesto declara e devolve as fontes no modelo. A cadeia de `schema_version` foi respeitada: bundle antigo continua carregando, e o teste usa o **literal** da versão anterior, não a constante — com a constante, o teste viraria cúmplice de um bump acidental.

**A decisão de projeto que ficou explícita, com teste:** o manifesto **é** o inventário, então regravar um bundle que perdeu as fontes **não** apaga os arquivos antigos — eles viram **órfãos** que o próximo `load_bundle` **recusa** (`UndeclaredFile`). Podar seria perda de dado silenciosa; ignorar esconderia que a obra perdeu a partitura. O teste prova também a saída (remover os órfãos e carregar de novo).

**Fail-loud de carona:** `load_setlists` engolia com `filter_map(Result::ok)` o erro de leitura de **uma** entrada da pasta de agendas — o efeito seria uma agenda que existe no disco e **não aparece** no relatório de uso: silenciosa e plausível, a pior combinação possível para um relatório. Passou a propagar `StoreError::Io`. **Sem prova negativa, declarado:** provocar falha de leitura de uma entrada exigiria injeção de falha no sistema de arquivos.

## R4 · O P1 da ADR-0017 provado: três defeitos reais no caminho que nunca tinha rodado (2026-11-26)

O P1 (pipeline de stems por ONNX) estava na `main` desde 25/11 e **nunca tinha rodado** — `models/weights/` não existia no clone. Provado ponta a ponta, o caminho entregou **três defeitos reais**, todos medidos:

1. **O `wav::escrever` do motor gravava RIFF inválido:** os dois campos de tamanho iam como `usize` (8 bytes onde o formato exige 4). Nenhum leitor aceitava o arquivo — nem o `ler` do próprio módulo, nem o `ffprobe` (`riff form is not wave`). A função tinha **um único chamador e nenhum teste**: o defeito nunca tinha rodado até o primeiro stem sair de verdade.
2. **O erro de stems era engolido** por um `.unwrap_or_else(|_| …)` em `analyze_com_letra` — voltava `com_stems: null` sem uma palavra, e **foi isso que escondeu o WAV inválido** até o `ffprobe` aparecer. O motor continua funcionando sem o stem (escopo 1 da ADR-0017), mas o motivo agora vai para o stderr; e o `bin/mir.rs` deixou de engolir falha com `.ok()`.
3. **A separação ONNX truncava e comparava material diferente:** `preparar_audio` supunha amostras intercaladas (`len / canais`), mas `Audio.amostras` é **mono** em todo o motor (o `decode.rs` mistura os canais) — 20 s viravam 10 s de stem, com os primeiros 10 s no canal 0 e os últimos no canal 1. O EP do **CoreML** também entrava sozinho (padrão do `ort` 2.0.0-rc.15) e **não compila** o `htdemucs_6s` na ANE (`Espresso exception … generic_general_slice`); o ORT 1.32.0 do Python dá o mesmo erro com o mesmo modelo — é o modelo/EP, não o crate. `PreferCPU` é o único EP que sustenta o escopo 3 da ADR-0017 (mesma entrada e pesos ⇒ mesma saída; a ANE calcula em fp16).

**Provado depois:** `mir musica.wav --stems onnx --json` escreve os **6 stems** (20 s, 3,5 MB cada) e o relatório traz `stems.com_stems` com período de bumbo **3,086 s no stem contra 0,765 s no mix**.

**A lição de método que mais vale:** o helper `como_wav` de `tests/analise.rs` era uma **cópia local do cabeçalho WAV que acertava o que a produção errava** — o teste `le_de_volta_o_wav_que_escreveu` media a cópia, não o motor. É a `validacao-real-sem-mock` na forma mais pura: um teste que passa porque mede outra coisa. E o defeito só apareceu porque a ferramenta foi **exercida de verdade** (`ffprobe` no arquivo), não porque um teste novo olhou para ele.

**E o `exportar_onnx.py`, agora honesto:** os pesos carregam (`bag["state"]`, 525 chaves, `strict` OK) e o artefato passa a ser validado com `onnxruntime` antes de ser anunciado, mas o export do modelo inteiro **reprova** com `SymbolicValueError: STFT does not currently support complex types` — e é exatamente por isso que o `sevagh/demucs.onnx` tira o STFT/iSTFT da rede. O script **não** foi apagado nem consertado com um conserto que não exporta: segue sem exportar, com o erro real e o motivo no docstring.

## Docs · ADR-0018 aceita — e a implementação deliberadamente não iniciada (2026-11-26)

O dono **aceitou** a ADR-0018 (presença web: landing page, domínio e hospedagem) e decidiu **não iniciar** a implementação. O registro ficou nos três lugares: status da ADR, linha do `ADR-INDEX` e item novo no `PENDING` — com a fila dita em voz alta, para o aceite não virar expectativa de execução.

**O que o aceite fecha:** o **mecanismo**. Host gratuito **com cabeçalhos customizados** (Cloudflare Pages ou Netlify) porque o app web exige **COOP/COEP** — e isso é medido no próprio projeto (`scripts/servir-web.py` configura os cabeçalhos; o piloto do OBS só funciona por túnel reverso, que põe o servidor em `127.0.0.1`). **GitHub Pages não serve para o app**, só para documentação estática. Endereço inicial como subdomínio do host; e a vitrine do apoio **fora do app**, porque as diretrizes das duas lojas permitem gorjeta por IAP mas **não** permitem link externo de compra atrás do link do app, e arrecadação dentro do app é só para *nonprofit* aprovado.

**O que o aceite nomeia e não esconde:** taxa de IAP de **15–30%** e dependência de loja (tensão explícita com o ethos "sem empresa por trás"), endereço inicial menos "próprio", conversão limitada pela regra do link externo, e quadro regulatório em movimento (DMA/EEA, decisão judicial nos EUA). O **pressuposto de produto** está declarado na própria ADR — *um mantenedor, sem nonprofit, app gratuito, sem venda de bem digital* — e, se ele mudar, a ADR tem de ser revista.

**O que continua aberto, e é decisão do dono:** host final, endereço canônico, onde a landing mora no repositório, canais de apoio, IAP agora ou depois, e PF × PJ.

### Publicação da `main`

No mesmo dia, a `main` foi **publicada no `origin`**, levando as **duas rodadas paralelas** desta sessão (gates `fmt`/`clippy` + o gate `dart` na guarda da ref; a agenda do culto na leitura; a letra na ordem cantada; o bundle com MusicXML/tabs; e o P1 da ADR-0017 provado com os três defeitos corrigidos) mais os commits da sessão `cline/1dce1`. O `origin/main` estava em `c9489d8` desde 25/11 — a publicação passa pelo `pre-push` completo (gitleaks, trivy, semgrep, clippy/test escopados, ruff, shellcheck, deny, ARBs, fichas e flutter), que é o único ponto em que a bateria inteira é aplicada de uma vez.

## Rodada 3 · A agenda escreve, o ASR ganha número, o motor publica o que decide — e o verificador de refs para de mentir (2026-11-27)

Depois do aceite da ADR-0018 (sem iniciar a implementação) e da publicação da `main`, a rodada abriu **quatro frentes paralelas** com paths disjuntos, mais o plano de destrave. O resultado medido:

- **Agenda (escrita):** criar/editar o evento, **repetir a agenda anterior com versões novas** e o relatório de uso na tela — com os ARBs em **69 chaves nos três idiomas-base**, paridade conferida pelo próprio `check_arb`.
- **ASR:** o viés virou **constante medida** e aplicada **fora da amostra**, derrubando o erro de **230 → 56 ms** (`small`) e **379 → 54 ms** (`medium`); o `--grammar` foi medido em **oito braços**, com **abstenção** e **invenção** separadas do WER; e o custo do `medium` no desktop ficou em **23,89 s / 1256 MB** contra **5,81 s / 605 MB** do `small` — **4,1× o tempo e 2,1× a memória**.
- **MIR:** a **terça** (origem, razão, potência) e a **dinâmica por instrumento** passam a ser conferíveis no relatório, com o limiar 0,40 nomeado no mesmo lugar da medição que o justifica, e o resumo separando **contradição** de **falta de F0**. Três medidores novos; no corpus de 25 músicas, **21/25** têm frase acima de 20 s, cobertura mediana **76%** e **zero fallback**.
- **Infra:** `verificar_refs.py` deixou de reprovar a árvore boa (resolvia `AGENTS.md` relativo a `docs/`, onde o arquivo não está) e **entrou na bateria** — antes disso, **nenhum gate o chamava**, e o vermelho falso só aparecia para quem o rodasse à mão.

**Três falsos alarmes meus, os três por medir com o instrumento errado** — e é a lição que fica: (1) `flutter analyze` acusou 9 erros inexistentes porque eu rodei **sem** o `gen-l10n` que o pipeline roda antes; (2) `ruff format --check` reprovou uma frente por um arquivo (`tools/check_arb.py`) que ela **não tocou** — dívida pré-existente que o primeiro a tocar pagaria; (3) contei as chaves dos ARBs com `grep`, "vi" `en` com 159 contra 69 de `pt`/`es` e quase acusei o teammate de deixar metade em inglês — medido com o **próprio código do gate**, a paridade era perfeita (**69/69/69**), porque o `grep` contava também as **descrições do bloco `@chave`**. **Regra que fica:** antes de acusar um resultado, confirmar com o instrumento que decide — contagem por regex não substitui o verificador.

**E um defeito de gate que o push pagou:** `gate_types`/`gate_test` deduplicavam a lista de crates **com os `-p` dentro**, e o `sort -u` apagava os próprios flags — **todo push de 2+ crates estava bloqueado** desde a entrada da dedup. Corrigido com prova nos dois sentidos; foi o que destravou a publicação.
## R1-C · Mapa do estado × plano × decisão da ADR-0020 (2026-11-30)

**Status:** documento de decisão entregue; **não** fecha a ADR-0020 — o aceite continua do dono.

- **Artefato:** `docs/insights/2026-11-30-mapa-do-estado-x-plano-e-a-decisao-da-adr-0020.md`, com quatro diagramas Mermaid (arquitetura, mapa de features, estágios da ADR-0021 e a árvore da ADR-0020).
- **Medido:** `crates/mir_engine` **24 módulos** e **320 testes**; `crates/kentron_ffi` **15 funções**; app com **6 telas em `stage/` + `HomeScreen`** e **103 testes**; APK `0.1.0-alpha.1` arm64 instalável.
- **Achado principal:** o plano v2.6 está **desatualizado nos dois sentidos** — não registra o entregue (R1.1, R1-B, agenda, pacote) e não nomeia o gargalo real (onboarding/importador, l10n, camada de design). O motor está à frente do produto: a ponte não expõe MIR/ASR.
- **Decisão que ele destrava:** escopo do E-003 (6 × 7 telas), destino do `HomeScreen`, rótulo da terceira aba e modo de `Uso`/`HomeScreen`/`agenda_editor`.

## R1-C · Pacote Android instalável v0.1.0-alpha.1 (2026-11-29)

**Status:** pacote instalável entregue; o alpha assistido (R1-C) **não** foi executado — depende do ensaio do dono.

### O que foi consertado
- **ABI única:** `arm64-v8a` no Android (sem `armeabi-v7a`, sem `x86_64`); os alvos Rust 32-bit saíram do `rust-toolchain.toml`.
- **`libc++_shared` empacotada:** o `libkentron_ffi.so` dependia dela e o APK não a levava; o Gradle copia a biblioteca do NDK para `jniLibs`.
- **Persistência real:** `HOME`/`/tmp` deram lugar a `path_provider` (`getApplicationDocumentsDirectory`), em `main.dart` e `library_page.dart`.
- **Versão:** `0.1.0-alpha.1` nos dois manifestos (`Cargo.toml`, `pubspec.yaml`).

### Evidências
- `flutter build apk --debug --target-platform android-arm64` → `app-debug.apk`; `unzip` mostra `lib/arm64-v8a/libkentron_ffi.so` e `libc++_shared.so`, sem as outras ABIs.
- `aapt` confirma `versionName 0.1.0-alpha.1` e `nativeCode arm64-v8a`.
- Instalação e abertura no emulador: processo ativo, sem crash; a tela mostra "Kentron" e "núcleo kentron_ffi 0.1.0-alpha.1".
- `flutter analyze` sem achados; `flutter test` 103 testes verdes; `cargo test --workspace` 320 passando, 2 ignorados.
- Emulador encerrado com `scripts/encerrar-dispositivos.sh` depois da prova.

### O que ficou aberto
- O ensaio assistido do alpha (R1-C) com o dono; o gate do app no pipeline; o design das telas (ADR-0020/E-003); o importador e o onboarding.

## R2 · ADR-0022: identidade, sincronização e backup (2026-11-30)

**Status:** proposta escrita; **não** aceita e **não** executada — o dono pediu a ADR agora, com execução no R2.

- **Artefato:** `docs/adr/0022-identidade-sincronizacao-e-backup.md`, com doze pontos de decisão do dono (homeserver, provedor de SSO, destino e escopo do backup, E2EE, conflito, papéis, aba "Conta", transporte LAN, papel do Bluetooth, ingresso por QR e build web). A emenda de 2026-11-30 acrescenta sync LAN (Wi-Fi/Bluetooth) e ingresso por QR.
- **Medido:** zero dependências de rede/banco no workspace; 15 funções na ponte, 0 assíncronas; zero menções a SSO/OIDC na documentação; ponte sem `tests/` e app sem `integration_test/`.
- **Decisão proposta:** Matrix como substrato (Synapse + MAS auto-hospedados), SSO por OIDC, Space/room por banda, backup no room com key backup, E2EE ligada e offline-first preservado.
- **Exceção declarada:** é uma ADR escrita antes do gatilho de execução, contra a regra "nunca ADR preventiva"; a justificativa e o escopo da exceção estão no cabeçalho da ADR.
- **O que ela não faz:** não entra no alpha (R1-C), não muda a ADR-0002 e não fecha o Spike S4.

## Processo · Ordem de execução vigente: as releases são mapa, os épicos são fila (2026-12-01)

**Status:** entregue — alinhamento documental publicado na linha principal.

**Demanda do dono:** *"alinhe formalmente e atualize o ROADMAP / plano mestre, o que vale é o que definimos no replanejamento"*. O `ROADMAP` ordenava por releases (`R0 → R5`), o que, na leitura literal, colocava R2/R3 (E-006) **antes** de R4 (E-005); o replanejamento de 2026-11-30/12-01 já havia movido a lacuna *"motor forte, produto raso"* para a frente.

**Entregue:**
- [ROADMAP](ROADMAP.md) — nova seção **"🧭 Ordem de execução vigente"** com a fila **E-005 (1º) → E-004 F7/F8 (2º) → E-001 (3º) → E-006 (4º) → E-003 (5º) → E-002 (6º, bloqueado por material)**; o parágrafo de abertura separa **mapa do produto** de **fila**; as seções R2/R3/R4 ganham a linha **Fila**.
- [plano-mestre v2.6](plans/plano-mestre-v2.6.md) — o §5 deixa de ser a lista de "Próximos passos" da R1 (já entregue) e passa a registrar a **ordem de execução vigente**; o §3 ganha nota de que a fonte viva de estado é o ROADMAP; a nota do topo registra a ordem.
- [PENDING](PENDING.md) — item de governança; [CHANGELOG](../CHANGELOG.md) — entrada `[docs]`.

**Escopo preservado:** a ADR-0002 e as releases permanecem integrais — mudou a **sequência**, não o alvo. Nenhuma decisão nova: a fila é a que os épicos [E-001..E-006](epics/README.md) já declaravam.

**Evidência:** `verificar_refs`/`verificar_adr`/`documentation.check` verdes; o commit desta alteração (`[docs] Ordem de execução vigente formalizada no ROADMAP e no plano-mestre`).

## Segurança · Achado 1 (alta) corrigido: a ponte valida o `id` na construção de caminho (2026-12-01)

**Status:** corrigido e integrado na linha principal.

Primeiro achado do gate [`auditoria-de-seguranca`](../.agents/skills/auditoria-de-seguranca/SKILL.md) (relatório em [`docs/audit/`](audit/relatorio-auditoria-seguranca.pdf)). Em `crates/kentron_ffi/src/bridge.rs`, `salvar_na_biblioteca`, `carregar_da_biblioteca` e `remover_da_biblioteca` juntavam o `id` recebido ao diretório-base **sem** o guard `id_de_arquivo` que as funções de agenda já usavam; `remover_da_biblioteca` executa `remove_dir_all` no caminho resultante. Explorável por **bundle importado** cujo `library.json` declare `id` com `..`/`/`.

**Fix:** as três funções passam a chamar `id_de_arquivo(&id)?` antes de montar o caminho — inclusive **antes** do `remove_dir_all` —, e o helper foi documentado como o **guard único** da ponte. **Prova no negativo:** 3 testes novos (`salvar`/`carregar`/`remover` recusam `..`/`/`; a sentinela fora do diretório-base sobrevive). `cargo test -p kentron_ffi` **41 verdes**; `flutter test` **112 verdes**; `clippy -D warnings` e `fmt` limpos.

## Processo · l10n vira padrão: o gate que barra string de interface hardcoded (2026-12-01)

**Status:** entregue e integrado.

**Demanda:** o dono pediu que o acerto da tela nova da E-005 F1.2 (*"já nasceu certa"* — strings no ARB) virasse **padrão a ser seguido**. O `flutter analyze` não acusa string de interface hardcoded; a resposta (skill `prosa-vira-gate`) não é "tome cuidado" — é mecanismo.

**Entregue:** [`tools/verificar_l10n.py`](../tools/verificar_l10n.py) — detecta `Text('…')` e parâmetros de string de UI (`hintText`, `labelText`, `tooltip`…) com texto literal, ignorando interpolação `$x`/`${…}` e o nome da marca. **Escopado ao diff** (`--range`), para a dívida antiga não virar bloqueio retroativo; roda no `ci-local.sh` e no `pre-push` (`gate_l10n`). Prova nos dois sentidos em [`scripts/prova-verificar-l10n.sh`](../scripts/prova-verificar-l10n.sh). Regra no `AGENTS.md` (item 6 de "Testes e validação"). **Dogfood:** as strings hardcoded que o próprio F1.2 introduziu (botão "Importar áudio", rótulo "núcleo:") foram corrigidas para ARB — o gate pegou o código de casa.

**Aberto (F7):** 29 strings antigas das telas de `stage/`/`main.dart` seguem fora do ARB; o gate **não** as bloqueia — a quitação é a fase **F7** (E-004).

## R4 · E-005: a prova em dispositivo — E2E em Android e iOS, e a biblioteca que nascia quebrada (2026-12-01)

**Status:** entregue e integrado (`main` local; **push retido** por decisão do dono).

**Demanda:** o dono pediu a **prova em dispositivo** do que o E-005 já entregou (Estudo/click e o resto), com **testes E2E/usabilidade** — o `just_audio` **não roda no ambiente de teste** (canal de plataforma), então o comportamento real só se prova num emulador/simulador.

**Entregue:** suíte de **integração** em `apps/kentron_app/integration_test/` — `app_e2e_test.dart` (navega as **telas reais** com o **núcleo Rust** pela ponte: Home → Importação → Biblioteca → Agenda → Prévia) e `motor_e2e_test.dart` (o **motor MIR de verdade**: WAV PCM gerado no teste → `analisarAudio`, `gerarClick`, `medirAderencia`, `cifraComGrade`); capturas pelo `test_driver/integration_test.dart` em `build/screenshots/`. **Verde em Android 16 (arm64, emulador `kentron`) e iOS 27.2 (iPhone 17).**

**Achado de usabilidade (do próprio E2E), corrigido:** na **primeira execução**, Biblioteca e Agenda mostravam *"não foi possível carregar — diretório da biblioteca não existe"* em vez de um **estado vazio**. O app **não criava a biblioteca no arranque** — a leitura reprovava por desenho (fail-loud) e o primeiro uso virava erro. **Fix:** `garantir_biblioteca(base_dir)` na ponte (cria o diretório + um **índice vazio**, **idempotente**) chamado no `main` (a ponte antes de `inicializarBibliotecaDir`). **Medido:** `cargo test -p kentron_ffi` **55 verdes** (1 novo: a 1ª execução lista vazio, não erro), `flutter test` **128**, E2E Android/iOS verdes; analyze/clippy/fmt + gates (l10n, segurança, refs) OK.

**Aberto:** a **sessão com gravação real do dono** (o E2E usa fixture **sintética**) — o estudo audível dos stems depende dela; e **F3.4** (grade DAW), **F4.3** (transcrição, gated) e **F5** (dicionário).

## R4 · E-005 F3: o separador recusava toda gravação real — 48 kHz contra 44,1 kHz (2026-12-01)

**Status:** **corrigido** e integrado (`main` local; **push retido**).

**Demanda:** o dono liberou o acervo (`~/Music/MP3/`, autorizado) para fechar a F3 com **gravação real** — o que o E2E sintético não cobria.

**O bloqueio (achado real):** `stems_onnx::preparar_audio` **recusava** qualquer taxa ≠ 44 100 Hz, e **as 40 gravações do acervo são 48 kHz** — o separador **não rodava em nenhuma** delas (só nas fixtures de 44,1 kHz dos testes). O `htdemucs_6s` exige 44,1 kHz; faltava converter. Achado **latente** junto: `stems.rs` media o `drums.wav` com a **taxa do mix** (bandas de Hz nos bins errados, ~9% de desvio).

**Fix (`crates/mir_engine`):** módulo novo **`resample`** — reamostragem por **sinc janelado (Blackman)**, escrita aqui (sem dependência nova), corte alinhado à Nyquist de saída para o anti-alias cortar onde deve (129 taps; 48 kHz e 44,1 kHz são próximas e exigem transição afiada). **7 testes** com controle nos dois sentidos (identidade, amplitude/frequência no passband, 23 kHz atenuado acima da nova Nyquist, interpolação). `preparar_audio` passa a **converter**; `stems.rs` mede o stem com a **taxa do stem**.

**Evidência (real):** `Tua Mão` (Oficina G3, 48 kHz, 266,8 s), `mir … --stems onnx --json` em **90,9 s** → mix 406/285 bumbo/caixa, **com stems** 573/41, período 1,71 s, **3/4**; dinâmica por instrumento `vocals −21,5 LUFS · drums −28,1 · guitar −29,4 · bass −32,1 · other −33,6 · piano −60,5`; cifra com seções. **No app em dispositivo** (Android 16 arm64 + iOS 27.2, `integration_test/motor_real_test.dart`, arquivo **fora** do repositório): `dur=266,78 s · bpm=70,13 · 3/4 · G · 106 acordes · 13 seções`. A sonda de sempre-falha confirmou que o runner iOS **executa** os testes (o "passou" é auditável).

**Aberto:** o separador **no mobile** (pesos ONNX 136 MB não empacotados — *corrigido em 2026-12-01: o runtime `ort` **está** empacotado, ver [GAP dos pesos](gaps/2026-12-01-stems-sem-pesos-no-aparelho.md)* — no host/desktop roda); e o **estudo audível** (`just_audio`, canal de plataforma). Registro: [GAP](gaps/2026-12-01-separador-recusa-taxa-nao-44k.md).

## R4 · E-005 F3.4: a grade e os modos Baixo/Drum — e o prato que não existia (2026-12-01)

**Status:** entregue e integrado (`main` local; **push retido**).

**Demanda:** a F3.4 fechava a fase do Estudo — a grade multitrack e os modos Baixo (clave de fá) e Drum chart, sobre os dados que o motor já produzia (`pecas`, `baixo`).

**Entregue:** `mir_engine::onda::picos` (o envelope por balde — pico, não média, para o ataque não sumir) + `picos_do_audio` e `mapear_pecas` na ponte; `BaixoTrecho` (com a cifra de barra `C/E`) entra no `ResumoAnalise` com `serde(default)` — análise antiga continua legível. Na tela, o Estudo ganha **três leituras**: a grade (régua do compasso, loop A/B, cursor, **busca pelo toque**), a pauta do Baixo (linhas suplementares, nomes) e o chart da Bateria (faixa por peça). Cada leitura declara a **abstenção** do motor.

**Achado (medido em gravação real):** o detector de peças **inventava 222 "crash" com energia ~0** no stem de `Tua Mão` (contra 175 bumbo a ~60) — o onset disparava na banda morta de 8–18 kHz. **Correção:** a banda cujo pico é < 1% do pico do stem **não produz golpe** (`LIMIAR_BANDA_MORTA`), com teste de regressão (stem só de bumbo ⇒ 0 crash/hihat). O que **soa** fica — o limiar é conservador de propósito.

**Evidência:** `mir_engine` **+7** (`onda` 5 + `pecas` 2), `kentron_ffi` **61** (3 novos: envelope, golpes, baixo no disco), `flutter test` **141** (7 novos). `mir --pecas` no stem real de `Tua Mão`: **240 kick · 162 snare · 154 floor_tom · 49 rack_tom · 0 crash**.

**Aberto:** nada dentro da F3.4.

## R4 · E-005 F4.3: a transcrição experimental entra declarada, de desktop (2026-12-01)

**Status:** entregue e integrado (`main` local; **push retido**).

**Demanda:** o último resíduo do E-005 — a transcrição experimental, decidida pelo dono como "Desktop, declarado, com `whisper-cli` local".

**Entregue:** `transcricao_experimental.dart` — `ehPlataformaDesktop`, `whisperDisponivel` e `transcreverComWhisper` (um passe de `whisper-cli` sobre o áudio **como veio**, com `-l pt -np -nt -sns`; `-sns` é obrigatório em voz cantada, medido na nota técnica). A tela de importação ganha o botão **"Transcrever (experimental)"** com o **aviso do termo §7.6** antes de executar (sem garantia, pode errar sem avisar, tempo declarado, conferência humana obrigatória). Desktop apenas — o mobile explica que não roda; sem o binário, o botão desliga e diz por quê. **Nada é empacotado**: binário e modelo vivem fora do repositório.

**Decisão de escopo:** nenhuma ADR nova — o contrato já estava fixado (nota técnica + termo §7.6, decisão do dono de 2026-11-27). O app só **chama** o binário do host; não reimplementa o pipeline do runbook (demucs/ffmpeg), que continua sendo procedimento manual.

**Evidência:** `flutter test` **145** (4 novos: transcrever com aviso + confirmação, cancelar não roda, sem whisper desliga, mobile explica). O caminho `dart:io Process` é dublado nos testes herméticos; a execução real do `whisper-cli` já foi **medida** no spike (WER 0,943 média, 17 músicas) — o app não muda o erro do modelo, só o dispara com o aviso.

**Aberto:** nada dentro do E-005 — as cinco fases (F1–F5) estão entregues. Segue a **primeira entrega de épico** (push é ato do dono).

## R4 · E-005 F5.2: o dicionário de acordes por afinação — a busca que respeita a mão (2026-12-01)

**Status:** entregue e integrado (`main` local; **push retido**).

**Demanda:** o dono pediu os resíduos nomeados do E-005 (F3.4, F4.3, F5.2); este é o **F5.2**, o dicionário de acordes por afinação que a F5.1 deixou aberto.

**Entregue:** `mir_engine::shapes::desenhar` — busca exaustiva sobre as casas que tocam nota do acorde, com as restrições da mão: fundamental no baixo (ou o baixo da cifra), abafadas só na ponta grave, janela de 4 casas, até 4 dedos, pestana inferida. **Só a quinta justa é omissível**; terça, sétima, sexta, nona e quinta alterada são a identidade — o teste do `C6` pegou o caso em que a posição "de C" voltava e o acorde nomeado era outro. A ponte expõe `dicionario_de_acordes`; a tela ganha a página **Dicionário de acordes** (notas com grau, braço desenhado, leitura `x 3 2 0 1 0`, seletor de afinação).

**Decisão de escopo:** nenhuma ADR nova — a busca é engenharia dentro do escopo do F5 (a ADR-0026 já fixou que a afinação é **dado da tela** e o motor recebe Hz). A identidade de instrumento continua bloqueada (ADR-0019).

**Evidência:** `mir_engine` **+13** testes (posições), `kentron_ffi` **57**, `flutter test` **134**; cobertura **28/28** acordes distintos que o motor tirou de uma gravação real (`Eu Sou`), **0 abstenções**. A primeira posição é a de menor esforço pela heurística — **candidata**, o músico confere (é a mesma postura do acorde detectado).

**Aberto:** nada dentro da F5.2.

## R4 · E-005 F5.1: o afinador por corda — a dívida do rastreador de pitch entra escopada à afinação (2026-12-01)

**Status:** entregue e integrado (`main` local; **push retido**).

**Demanda:** o dono mandou prosseguir com o **F5** e, ante o fork de escopo, escolheu o **estimador por corda** (não só o global). Isso toca a **dívida do rastreador de pitch** que a ADR-0019 declarou — então a decisão virou **ADR-0026** (aceita nesta sessão).

**Entregue:** `mir_engine::afinacao::medir` — estimador **por corda** por **autocorrelação não-viciada** com interpolação parabólica, **banda por biquads em cascata** (rejeita nota fora do alvo), **porta de energia** (a banda precisa carregar parte da energia) e **porta de dispersão** (MAD ≤ 15 ¢: altura instável ⇒ **abstenção**). A ponte expõe `medir_afinacao(caminho, alvos_hz)`; a tela de importação ganha a seção **Afinação** (catálogo de 4 afinações + pitch monitor global e por corda).

**Dois defeitos reais corrigidos no caminho (medidos):** a autocorrelação **viciada** (`/N` em vez de `/N−lag`) empurrava o pico — **+6,6 ¢** de erro em E2; e sem porta espectral um **lá 440 virava E2**. Ambos com teste.

**Evidência (critério ±5 ¢):** sintético — tom exato **0 ¢**, **+20 ¢** detectado, corda dedilhada, tom instável abstém; **gravação real** cruzada com **referência independente** (Python puro, FFT 8192/Hann) — `Eu Sou` motor **+0,3** × ref **−0,6**; `Tua Mão` motor **−1,0** × ref **−2,2** cents. **Medido:** `mir_engine` **+11**, `kentron_ffi` **56**, `flutter test` **129**; analyze/clippy/fmt + gates (l10n, segurança) OK.

**Aberto:** o **dicionário de acordes por afinação** (shapes do braço/teclado) — F5.2 candidato; e a **identidade de instrumento** segue bloqueada (ADR-0019).

## R4 · E-005 (resíduo): os stems no aparelho — o runtime já viajava, os pesos não (2026-12-01)

**Status:** **parcialmente entregue** — código integrado na `main` local; a distribuição dos pesos é decisão pendente do dono.

**Demanda:** o dono escolheu o **resíduo da E-005** como a próxima frente, antes da fila da E-004: fazer a separação de stems rodar **no aparelho**, e não só no host.

**O achado que muda o diagnóstico:** o registro anterior (GAP do 44,1 kHz) afirmava que *"o `cargo` do `ort` não é levado ao app"*. **Falso, medido nos artefatos que o app já builda** — `llvm-readelf -d` no `libkentron_ffi.so` arm64 lista só `libc++_shared`, `liblog`, `libdl`, `libm` e `libc` (nenhum `libonnxruntime.so` a carregar), e `strings` encontra **32.192** ocorrências do runtime no binário de **34,7 MB**; no iOS o framework tem **30,1 MB** com o mesmo conteúdo. O `ort` 2.0.0-rc.15 linka os artefatos pré-compilados **estaticamente**: o runtime já viaja com o app nos três alvos. **O que falta é só o arquivo de pesos.**

**Entregue:** os pesos passam a ser resolvidos em `<base_dir>/modelos/htdemucs_6s.onnx` — antes vinham de `caminho_padrao()`, **relativo ao CWD**, que não existe em Android/iOS (funcionava no CLI, por acidente de diretório). `conferir_pesos` separa os dois modos de falha: ausente (erro com caminho, tamanho e como instalar) e **sha256 divergente** (obtido × esperado), o que pega download truncado **antes** da inferência. O `hash_do_arquivo` passou a ler em blocos de 1 MiB — a mesma função identifica a gravação e confere 136 MB sem pico de memória —, e a conferência roda **dentro** do separador, para o *cache hit* não pagar 136 MB de leitura.

**Evidência:** `cargo test -p kentron_ffi` **63 verdes** (3 novos), `clippy` limpo, `fmt` aplicado. **Prova nos dois sentidos:** revertendo `caminho_dos_pesos` ao comportamento antigo, os dois testes de separação **reprovam** e a mensagem mostra o caminho relativo — a assinatura do defeito no aparelho.

**Aberto:** a **tela de instalação** (botão com progresso no onboarding e na importação, "instalar de arquivo"), a ponte `instalar_pesos`/`informacoes_dos_pesos`, o teste de deriva com o MANIFEST, o `THIRD_PARTY_NOTICES.md` na tela "Sobre" e a **prova de separação em aparelho** — que fecha o aceite (a) da E-005. Decisão em [ADR-0027](adr/0027-distribuicao-dos-pesos-do-separador.md) (**aceita**).

## R4 · E-005 (resíduo): de onde o peso baixa — a origem oficial, não um espelho (2026-12-01)

**Status:** entregue (decisão + mecanismo); a tela de instalação é o próximo passo.

**Demanda:** o dono propôs redistribuir a partir de um repositório próprio (*"um repo nosso, com cópia do peso"*) e perguntou se a licença permitia. As duas metades — legal e operacional — foram medidas, e a medição **derrubou a proposta**.

**Licença (na fonte):** a `LICENSE` do `facebookresearch/demucs` é **MIT** ("Copyright (c) Meta Platforms, Inc. and affiliates") e concede *"distribute, sublicense, and sell copies"*; o README declara a release sob MIT **sem termo separado para os pesos**; a model card do ONNX diz *"This repo is MIT-licensed, matching the original HT-Demucs"*, com `License: mit` nos metadados. ⇒ redistribuir **seria** permitido, com aviso e atribuição (Meta, StemSplit, citação ICASSP 2023) — e a atribuição ficou em [`THIRD_PARTY_NOTICES.md`](../THIRD_PARTY_NOTICES.md) de qualquer forma.

**Operacional (medido, e é o que decide):** o binário tem **136.428.532 bytes** e não entra no git (o GitHub recusa acima de 100 MB por push), então o espelho teria de ser *release asset*. Medido no `sp-assets` (asset equivalente): o link responde **302** para URL **assinada de ~1 h**, sem SLA — **não é CDN**. E a origem oficial, medida hoje, **é**: `huggingface.co/…/resolve/main/…` → **302 para `us.aws.cdn.hf.co` (CloudFront)**, com **`accept-ranges`** (`206` + `content-range: …/136428532`) e **`x-linked-etag: "7ce55792…dce56869"`** — o sha256 do MANIFEST é o ETag que o servidor publica. ⇒ **hospedar cópia seria um ponto de falha pior que a origem, sem ganho.**

**Decisão do dono (correção no mesmo dia):** *"não… GitHub não é CDN. Mantemos baixar da fontes oficiais."* O espelho foi **rejeitado**; o app baixa da origem oficial. **Reversão do que já estava no disco:** `weights_url` de volta para o StemSplit, campo `mirror` removido, `scripts/publicar-pesos-no-espelho.sh` e o runbook do espelho **apagados** (não ficam como código que contradiz a ADR), e `scripts/baixar-pesos.sh` sem o `--origem` — agora a origem **é** o padrão.

**O que ficou de ganho da passagem:** `scripts/baixar-pesos.sh` com `curl -f` (antes uma página de erro 404 podia virar "modelo"), download em `.part` (truncado não é promovido) e retry; o `MANIFEST` com `bytes`/`distribuicao`/`notices`; e a ADR com o comportamento medido da origem (URL assinada não é cacheada; `Range` habilita retomada) — que é o desenho da tela de instalação.

**Aberto:** a tela de instalação (onboarding + importação + "instalar de arquivo"), o download retomável por `Range`, a ponte `instalar_pesos`, o teste de deriva e a prova em aparelho.


## R4 · E-005: o peso do separador instalável pelo app — download retomável, hash e tela (2026-12-01)

**Status:** entregue e integrado (`main` local; push é ato do dono).

**Demanda:** fechar o aceite (a) da E-005 no aparelho — depois da decisão da ADR-0027 (baixar da origem oficial, sem espelho), o peso de 136 MB precisava sair do "coloque o arquivo à mão" e virar algo que o app resolve.

**Entregue — ponte (`crates/kentron_ffi`):** `informacoes_dos_pesos` (instalado, tamanho, URL, caminho) e `instalar_pesos`, que **confere o sha256 e só então promove**: copia para um temporário no diretório de destino e renomeia — atômico no mesmo sistema de arquivos, então nunca existe um `htdemucs_6s.onnx` pela metade — e apaga o `.part` depois. As constantes do modelo (URL, sha256, bytes, nome do arquivo) passaram a viver **num lugar só** (`mir_engine::stems_onnx`), com **teste de deriva** contra o `models/MANIFEST.toml` (o teste falha se um mudar sem o outro).

**Entregue — download (`pesos_do_separador.dart`):** grava em `.part`, pede `Range` do ponto onde parou e, quando a origem **ignora** o `Range` (200 ou 416), recomeça do zero **avisando** (`retomado: false`) — "recomeçou" nunca passa por "continuou". Um arquivo completo recusado pelo hash é **descartado** (retomar um arquivo inteiro e errado não conserta nada). A URL assinada do CDN nunca é cacheada: cada tentativa recomeça pela `resolve`, como a medição mandou.

**Entregue — tela:** a importação ganha a seção do separador — estado, "Baixar separador (136 MB)" com barra de progresso, "Instalar de um arquivo…" (o caminho sem rede) — e o botão **Separar stems fica desligado** sem o peso, em vez de falhar depois. Strings nos três idiomas (`pesos*`) com paridade e o override `pt_PT` (`ficheiro`).

**Evidência:** `kentron_ffi` **67 verdes** + o `#[ignore]` do peso real (**passa** com os 136 MB do disco e deixa o arquivo do repositório onde estava), `mir_engine` **176**, `flutter test` **155** — sendo **6** do downloader contra um **`HttpServer` local com `Range` de verdade** (do zero, retomando, servidor que ignora `Range`, hash recusado, 404, já instalado) e **2** da tela; `flutter analyze` limpo, `clippy` limpo, `check_arb`/`verificar_l10n` verdes.

**Dois achados de método, registrados:**
1. **Defeito real pego pelo teste:** `promover_pesos` assumia o diretório de destino existente — o teste que chamou a função direto reprovou, e o `create_dir_all` foi para dentro da função (não para o chamador).
2. **Incidente, declarado sem eufemismo:** o primeiro `#[ignore]` **consumiu** o peso do repositório — a promoção apaga a origem, e a origem era o próprio arquivo de `models/weights/`. Restaurado com `scripts/baixar-pesos.sh` (hash conferido) e o teste passou a copiar para o scratch antes de instalar, com asserção de que o insumo continua no lugar. A lição foi para a skill `hermeticidade-de-teste`.

**Aberto:** o **convite no onboarding** — não existe onboarding real (só a prévia), então ele entra junto do E-004 F7/F8, quando a tela existir; e a **prova em aparelho** separando uma gravação real, que fecha o aceite (a).

## R4 · E-005: a prova em aparelho — o download funciona, a separação estoura a memória (2026-12-01)

**Status:** **prova parcial e um bloqueio medido** — o aceite (a) da E-005 **não fecha**.

**O que foi provado (Android 16 arm64, emulador):** o caminho inteiro **dentro do app** — `informacoesDosPesos` → **download real da origem oficial** (**136.428.532 bytes em 24–36 s**, `retomado=false`, sha256 conferido) → instalação em `<app>/…/.kentron/library/modelos/` → **separação de uma gravação real de 167,8 s** (`HINO 092`, 48 kHz) em **116 s**, com os **6 stems escritos** e o separador/hash declarados. O teste é `integration_test/pesos_e_stems_real_test.dart` (salta sem `REAL_AUDIO`; a gravação é empurrada para o aparelho, fora do git).

**O bloqueio, medido em três execuções:** em **2 GB** o app é **morto pelo sistema** durante a separação (`lowmemorykiller`, RSS **1.183.084 kB** + swap **1.559.544 kB**); em **6 GB** ele fica **marginal** — uma execução completa e a seguinte **morta** (RSS **3.117.656 kB** + swap **2.507.120 kB**), com **pico de PSS 5.226.441 kB** amostrado por `dumpsys meminfo` e Native Heap de **2.803.883 kB**.

**Causa localizada (no código):** `stems_onnx` mantém **seis buffers do tamanho da faixa** (`total × 2 canais × f32`), **clona** cada um ao montar o `resultado` (dobra o que já existia), e o áudio é **duplicado em dois canais** num motor que é mono. Somados à sessão `ort` (~1 GB de ativações), explicam os ~5 GB. **Direção:** devolver por movimento; **escrever cada stem em disco por segmento** (o consumidor só precisa dos caminhos); mono onde o segundo canal não é usado; e, enquanto não corrigir, **recusar com mensagem** quando a RAM não sustentar — hoje o app morre **sem dizer nada**, que é o pior modo de falha. Tudo no [GAP](gaps/2026-12-01-separador-estoura-memoria-no-aparelho.md).

**O que continua de pé:** a distribuição (ADR-0027) está **provada no aparelho** — o peso baixa, confere e instala em ~30 s; o que falha é o **consumo do separador**, não o caminho do arquivo.

**Aberto:** a correção de memória do `stems_onnx` (com número antes/depois) e, com ela, a **prova em aparelho de verdade** (duas execuções seguidas, sem morte). O **convite no onboarding** segue para o E-004 F7/F8.

## R4 · E-005: a memória do separador — o custo é do modelo, e o arena do `ort` o inflava (2026-12-01)

**Status:** mitigado e medido; a decisão de produto sobre o custo fixo do modelo segue aberta.

**A pergunta do dono e a correção:** a hipótese era *"o LLM cresce a janela de contexto com o tamanho do MP3"*. O caminho da separação **não tem LLM**: o `htdemucs_6s` é um Hybrid Transformer de **janela fixa** (7,8 s) que já roda por segmentos, sem decodificação autoregressiva. Medido no host com RSS amostrado: **5 s → 2,95 GiB**, **30 s → 3,49 GiB**, **168 s → 3,19 GiB** — **o custo é o mesmo com 5 s e com 168 s**. A parte que cresce com o arquivo é a **acumulação das saídas** (6 stems + uma cópia, ~2 MB por segundo), linear e menor.

**O que estava sob o nosso controle:** a configuração do `ort`. O padrão (`with_auto_device` + arena) inflava o pico e o tornava **elástico** — era por isso que uma execução passava e a seguinte morria. Agora: `ep::CPU` explícito com **`with_arena_allocator(false)`** e **`with_memory_pattern(false)`**. **No host:** 168 s de **4,34 GB → 3,19 GB** (−1,1 GB). **No aparelho (emulador 6 GB):** duas execuções **seguidas verdes** — separação **148 s** e **123 s** (a segunda com download real de 27 s), **pico de PSS 4,1 GiB**.

**O que isso significa para o produto:** o piso de ~3 GB é **do modelo**, não do arquivo. Num celular de 4 GB ele não cabe; num de 6 GB cabe com pouca folga. Por isso a decisão não é "reduzir a janela" (já é fixa e pequena) — é escolher entre **modelo mais leve** (spike com RAM × qualidade), **stems só em desktop/host** (o celular importa stems prontos) ou **mobile com requisito declarado e guarda de memória**.

**Aberto:** guarda de memória que **recuse com mensagem** (hoje o app morre calado); streaming dos stems por segmento (~0,7 GB); a decisão de produto acima; e a prova em **iOS**, que **não** foi medida. [GAP](gaps/2026-12-01-separador-estoura-memoria-no-aparelho.md).

## R4 · E-005: a guarda de memória — sem 4 GB livres a separação não começa (ADR-0028) (2026-12-01)

**Status:** entregue e integrado (`main` local; push é ato do dono).

**Decisão do dono:** *"C, e se não tem 4GB+ nem começa o processo… diz que é incompatível para executar local"*, com o fallback 6→4 stems como plano B.

**Entregue:** `mir_engine::memoria` (lê `MemAvailable` no Android e `os_proc_available_memory()` no iOS; no desktop devolve `None`, porque a guarda existe para o aparelho), `diagnostico_de_memoria` na ponte, e a checagem **em dois lugares** — na tela, que desliga o botão, e na ponte, imediatamente antes de carregar pesos e modelo. A recusa diz quanto falta: *"precisa de ~4 GB livres e há X GB — a execução local é incompatível aqui"*. Um **cache hit não é bloqueado**: servir stems já separados não aloca o modelo.

**O plano B foi medido e não se sustenta.** Com a mesma janela e a mesma configuração, `htdemucs_6s` custa **2,74 GiB** e o modelo de 4 stems (`StemSplitio/htdemucs-onnx`) custa **2,81 GiB** — arquivo de 165 MB (maior que os 136 MB do 6-stem), mesma arquitetura, mesmo *working set*. Trocar perderia guitarra e piano **sem** economizar memória. O 4-stem fica registrado no `MANIFEST` como **candidato de spike**, com o número que o rejeitou.

**Prova nos dois sentidos, no aparelho (Android 16 arm64):**

| memória disponível | resultado |
|---|---|
| **0,9 GiB** (emulador 2,5 GB — o AVD não aceita menos) | `pode=false` → **recusa em <1 s**, sem carregar o modelo |
| **5,7 GiB** (emulador 8 GB) | download **22 s** + separação **136 s**, **pico de PSS 4,15 GiB** |

**Calibração que a medição trouxe, e que precisa ficar dita:** um aparelho de **6 GB** entrega apenas **3,8 GiB livres** — abaixo do requisito. Pela regra do dono, a separação local passa a exigir, na prática, **8 GB**. E o pico medido (**4,15 GiB**) é **maior** que os 4 GB exigidos: o requisito é **piso, não garantia** — a memória pode ser consumida entre a checagem e o uso, por isso a guarda se repete na ponte e o erro de alocação do `ort` continua visível.

**Achado de infraestrutura:** `PreferCPU` é **obrigatório**, não só determinismo — sem ele o `ort` tenta compilar o ONNX de 4 stems no CoreML e o modelo **não carrega** (`Espresso exception: generic_general_slice`). E a configuração corrigida (arena e *memory pattern* desligados) segue valendo: no host, 168 s de 4,34 GB para 3,19 GB.

**Aberto:** o caminho para quem é recusado (stems em desktop/host, importados pelo app), a acumulação dos stems via streaming por segmento (~0,7 GB), a prova em **iOS** e o convite no onboarding (E-004 F7/F8). [GAP](gaps/2026-12-01-separador-estoura-memoria-no-aparelho.md).

## R4 · E-005: a separação deixou de acumular os stems em memória (2026-12-01)

**Status:** entregue e integrado (`main` local; push é ato do dono).

**Demanda:** era o item 2 da lista de abertos — a memória dos stems crescia **linearmente** com a duração (~2 MB por segundo de áudio), porque o motor mantinha os seis stems inteiros e ainda **clonava** cada um ao montar o resultado.

**Entregue:** `stems_onnx::separar_para_diretorio` — o *overlap-add* usa **um buffer por stem do tamanho da janela** (7,8 s) e descarrega para o disco o trecho que não recebe mais contribuição, a cada segmento; `wav::EscritorWav` escreve o cabeçalho provisório, os blocos e corrige os tamanhos no fim. O CLI e a ponte passaram a usar esse caminho — a ponte não recebe mais `Audio` para gravar, e sim os nomes que o motor escreveu.

**Medido no host (mesma faixa de 168 s, mesma configuração):** pico **3.194.224 → 2.983.120 kB** (3,05 → 2,84 GiB); memória dos stems de **~2 MB/s** para **~19 MB fixos**. O ganho no pico é modesto porque o modelo (~2,74 GiB) domina e o pico coincide com a inferência — o que muda é a **forma da curva**, que deixa de crescer com a duração da música.

**Controle de equivalência (o que impede o "ganho" de ser um erro):** o binário da implementação **anterior** (`dedb5b4`) rodou no mesmo áudio e no mesmo modelo; os seis stems comparados amostra a amostra dão **diferença RMS 0 em todos** — saída **idêntica**. Sem esse controle, um deslocamento errado no *overlap-add* passaria como economia de memória.

**Evidência:** `mir_engine` **182** (2 novos: o WAV incremental é legível e preserva canais), `kentron_ffi` **67**, clippy/fmt verdes.

**Segue aberto:** o caminho para quem é recusado pela guarda (stems em desktop/host, importados pelo app), a prova em **iOS** e o convite no onboarding (E-004 F7/F8).

## R4 · E-005: o pacote de stems do host — quem a guarda recusa usa o computador (ADR-0029) (2026-12-01)

**Status:** entregue e integrado (`main` local; push é ato do dono).

**Demanda:** era o item 1 dos abertos — a guarda da ADR-0028 diz "incompatível" e a tela parava ali. Faltava o caminho para quem não separa no aparelho.

**Entregue:** o `mir --stems onnx` passa a escrever **`manifest.json`** ao lado dos seis WAV canônicos, com `schema_version`, **hash da entrada** e **hash do modelo** — o pacote sai do host autocontido. A ponte ganhou **`importar_stems`**, que **confere os dois hashes antes de registrar** e recusa com motivo (manifesto ausente/schema desconhecido; *"os stems são de outra gravação"*; modelo diferente; nome do WAV que falta). O pacote entra no **mesmo cache** da separação local, então o Estudo não sabe de onde veio — e, como **cache hit não carrega o modelo**, a **guarda de memória não bloqueia**. A tela ganhou "Importar stems feitos no computador…" com seleção múltipla (sem dependência nova de ZIP, decisão registrada na ADR-0029).

**Prova no aparelho (Android 16 arm64, emulador de 2,5 GB):** `MEMORIA disponivel=0,9 GiB → pode=false` — a guarda recusa; o pacote do host foi importado (hashes conferidos) e `separarStems` **serviu do cache** (`cacheado=true`), **sem modelo e sem baixar 136 MB**. É a combinação que fecha o desenho: o aparelho pequeno **usa** o que o computador separou.

**Evidência:** `kentron_ffi` **70** (3 novos: importa e serve do cache; recusa outra gravação; recusa pacote incompleto), `mir_engine` **182** (hash de conteúdo em blocos), `flutter test` **157** (a importação na tela, com o botão liberando o Estudo), analyze/clippy/arb/l10n verdes.

**Achado de carona (gate):** o `flutter analyze` passou a acusar duas depreciações **no arquivo gerado** do l10n (template do SDK usa `GlobalMaterialLocalizations`, e o app usa `material_ui`). Corrigido com `analysis_options.yaml` no `core_l10n` excluindo o gerado — o gate é para o código do projeto, não para o artefato.

**Segue aberto:** a prova em **iOS** (só Android medido), um runbook curto do fluxo do host (comando, seleção, o que o app valida) e o convite no onboarding (E-004 F7/F8).

## R4 · E-005: a guarda no iOS — implementada, e o iOS não abre o núcleo (2026-12-01)

**Status:** **implementação entregue, prova bloqueada por build** — o iOS **não carrega o núcleo** no simulador, e isso não é a guarda.

**O que foi feito:** a leitura de memória do iOS (`os_proc_available_memory`) migrou para a **ponte**, porque o workspace proíbe `unsafe` no motor (`forbid`) e o iOS exige bloco `extern`; a ponte usa `deny` e aceita um `allow` local. O motor ficou com a **política** (requisito e veredito), testada em qualquer plataforma; a ponte lê o sistema (Android/Linux: `MemAvailable`; iOS: a API; desktop: `None`). O teste de plataforma `integration_test/memoria_ios_test.dart` verifica que o iOS devolve um número e que o veredito é coerente.

**O bloqueio, medido:** `dlopen` do framework falha com **"mis-aligned LINKEDIT string pool"** em `build/ios/Debug-iphonesimulator/.../kentron_ffi.framework/kentron_ffi` — **31.760.432 bytes**, contra **48,5 MB** do dylib que `cargo build --target aarch64-apple-ios-sim` produz e que o `otool -l` lê **sem erro**. Reproduz com `flutter clean`, sem `DerivedData` e sem `.dart_tool/flutter_build`: o defeito está no **empacotamento do framework pelo build hook**, não no código. Registrado na skill `empacotamento-rust-flutter` com a assinatura e no PENDING como próximo passo.

**O que continua provado:** Android 16 arm64 — guarda nos dois sentidos (0,9 GiB → recusa em <1 s; 5,7 GiB → separação em 136 s) e o caminho do host no aparelho recusado. O iOS entra assim que o framework carregar; o código da guarda já está lá.

**Evidência:** `mir_engine` **184**, `kentron_ffi` **70**, `flutter test` **157**, `analyze`/`clippy` verdes.

## R1 · E-004 F8.2: a prévia sai tela a tela — cinco famílias viraram produto (2026-12-01)

**Status:** entregue e integrado (`main` local; push é ato do dono).

**Demanda:** era o item 1 da fila da E-004 (depois do E-005) — a ADR-0024 §4 manda a tela da prévia sair no mesmo momento em que a versão real a substitui. Só a importação de áudio tinha saído.

**Auditoria (evidência, não impressão):** cruzei as 11 famílias com os arquivos de `lib/src/stage/`. Têm versão ligada ao dado real: biblioteca (`library_page`), leitor (`song_reader_page`), estudo (`study_page`), dicionário (`chord_dictionary_page`, F5.2) e agenda (`agenda_page` + `agenda_editor_page`). Não têm: onboarding (só no mock), banda e palco (E-006), workstation (desktop), FOH (R3.3) e ajustes (sem tela real).

**Entregue:** as **cinco** telas saíram (`library_screen`, `study_screen`, `chord_dictionary_screen`, `agenda_screen`, `reader_screen`). O **índice** lista as **6 famílias** que restam e ganhou o cartão **"Já no app, com dado real"**; as **abas** do shell continuam existindo — a barra de 5 abas é o desenho (ADR-0023) — com um aviso honesto no lugar do mock, em vez de fingir uma tela que já é produto.

**O que não se perdeu:** os **deltas** (o que o desenho tinha e a tela real não tem) foram para o `PENDING` com dono — filtros/ordenação/importador da biblioteca (R1-A/R1.1), tablatura e notas de ensaio do estudo (R1.1 e campo novo de domínio), piano/voicings do dicionário, transposição coletiva/export/sync da agenda (E-006/R2). O leitor não tem delta: a tela real cobre cifra, transposição e projeção.

**Evidência:** `flutter test` **156** (a prévia mantém os 6 testes, inclusive a guarda de conteúdo e os 12 cenários de palco), `flutter analyze` limpo. **Efeito colateral medido:** a superfície do **F7 caiu de 632 para 350 literais únicos** — remover antes de traduzir evitou pagar ARB de tela que ia embora.

## R1 · E-004 F7.1: o onboarding da prévia fala os três idiomas (2026-12-01)

**Status:** entregue e integrado (`main` local; push é ato do dono). F7.1 **em execução** — esta é a primeira família.

**A decisão que destravou (F7.2, com o dono):** compasso → **measure** (inglês) e **compás** (espanhol); e, **na dúvida, o termo em inglês também no espanhol** — `cue`, `stem`, `setlist`, `fader`, `grid`, `barre` não são traduzidos às cegas. Motivo dele, literal: *"Nem com o uso do Google translate, resolvi."* A regra que fica: jargão que o músico reconhece vale mais que tradução duvidosa.

**Entregue:** 38 chaves (`onboarding*`, `notation*`) nos três ARBs; a prévia ganhou os **delegates do `CoreL10n`** e o `PreviewApp` aceita `locale`; o onboarding consome o ARB — inclusive os **três caminhos de entrada**, que viviam em `mock_data.dart` como texto de interface, e os **nomes dos sistemas de notação** ("Alemão" → "German"/"Alemán"). O texto de **dados** (títulos, nomes de pessoas) continua sem tradução, por decisão registrada.

**A prova é na tela, não no ARB:** um teste percorre `pt`/`en`/`es` e exige a manchete em cada idioma — *"Precisão acústica no palco e no estúdio"* / *"Acoustic precision on stage and in the studio"* / *"Precisión acústica en el escenario y en el estudio"*. Paridade de chaves sozinha não garantiria que a tela troca.

**Evidência:** `flutter test` **157** (a prévia mantém 7 testes, incluindo a guarda de conteúdo e os 12 cenários de palco), `analyze` limpo, `check_arb` com paridade (só os 3 avisos de variante pré-existentes), `verificar_l10n` verde no arquivo tocado.

**Falta (medido):** 362 literais em 8 arquivos — chrome (`common` 19 + `shell` 18 + `gallery` 50), depois banda/palco/FOH (136) e por fim workstation/ajustes (139). A ordem segue do mais compartilhado ao mais específico.

## R1 · E-004 F7.1: o chrome da prévia nos três idiomas (2026-12-01)

**Status:** entregue e integrado (`main` local). Segunda fatia do F7.1.

**Entregue:** `widgets/common`, `shell` e o **índice de telas** — **47 chaves** nos três ARBs (`nav*`, `mode*`, `screensIndex`, `diagnosticsSettings`, `cueBanner` com lugar-nomeados, `family*`, `shortcut*`, `gallery*`), com `pt_PT` cobrindo `tela → ecrã`.

**Achado de desenho, corrigido de passagem:** a barra superior comparava **string** para decidir o modo (`mode == 'PALCO'`). Isso amarra a lógica ao texto e quebraria ao traduzir. Virou **booleano**: o texto vem do ARB, a **decisão** fica no código.

**A prova cresceu junto:** o teste dos três idiomas agora cobre **o chrome** — índice ("Índice de telas" / "Screen index" / "Índice de pantallas") e o cartão "Já no app, com dado real" — e não só a manchete do onboarding.

**Defeito de teste que o próprio teste revelou:** re-pumpar o app com outra língua **preservava a rota da galeria** aberta na iteração anterior (o `Navigator` do `material_ui` reusa o estado), e o tooltip ficava atrás dela. A correção é zerar a árvore entre as línguas (`pumpWidget(SizedBox.shrink())`) — sem isso, o teste reprovava por motivo errado.

**Evidência:** `flutter test` **157**, `analyze` limpo, `check_arb` com paridade (3 avisos de variante pré-existentes), `verificar_l10n` verde nos três arquivos tocados.

**Falta (medido):** **275 literais** em 5 arquivos — `workstation` 82, `settings` 57, `stage` 47, `foh` 47, `band` 42.

## R1 · E-004 F7.1: a banda nos três idiomas e a fronteira do que se traduz (2026-12-01)

**Status:** entregue e integrado (`main` local). Terceira fatia do F7.1.

**Entregue:** `band_screen` — 23 chaves (`band*`) nos três idiomas: topologia, latência/dispositivos, ingresso por QR, chave da sala, nós conectados, failover (inclusive a narrativa da eleição) e as configurações de transmissão.

**A decisão que organiza o resto:** **rótulo de interface traduz; valor de fixture não.** Nome de músico ("Lucas", "Mateus"), ID de sala, tempo em ms e descrição de arranjo são **dados de exemplo** — a mesma regra do onboarding, onde título de música não se traduz. Essa fronteira era implícita; agora está escrita no épico, e ela **muda a conta do que falta**: `stage`, `foh`, `settings` e `workstation` são densos em fixture vindo de `mock_data.dart`, então a superfície de interface é bem menor que os literais brutos.

**Evidência:** `flutter test` **157**, `analyze` limpo, `check_arb` com paridade, `verificar_l10n` verde no arquivo.

**Falta:** os **rótulos de interface** de `stage`, `foh`, `settings` e `workstation` (o texto de fixture fica, por decisão).

## R1 · E-004: F7.1 fechada — a prévia inteira nos três idiomas (2026-12-01)

**Status:** entregue e integrado (`main` local). **F7.1 concluída; F7.2 decidida.**

**O que fechou nesta rodada:** palco, FOH, ajustes e workstation — **65 chaves** (`stage*`, `foh*`, `settings*`, `ws*`) nos três idiomas: HUD de compasso (`COMPASSO` / `MEASURE` / `COMPÁS`), cues e nós conectados, telas de projeção e blackout, os 5 eixos de i18n com os sistemas de notação, alvo binário, ponte de notação, limpeza de cache, e os controles do split (zoom, master out, drift, headroom).

**Dois defeitos de estado que a tradução revelou — e que não eram de tradução:** o idioma da notação e o modo de projeção guardavam **o rótulo** como valor da escolha (`'Common (anglo)'`). Com o texto vindo do ARB, trocar de língua faria a seleção **sumir** (o valor guardado não casaria mais com nenhuma opção). Passaram a guardar o **índice**; o texto continua no ARB. É o mesmo tipo de acoplamento que o `mode == 'PALCO'` da barra tinha.

**A fronteira, escrita:** rótulo de interface traduz; **valor de fixture não** — nome de músico, ID de sala, título de exemplo, `ms`/`dB`, descrição de arranjo. Sem isso, a l10n da prévia não teria fim útil: o preview é feito de dados de exemplo, e traduzir dado é inventar conteúdo.

**Números do F7.1:** **173 chaves** (onboarding 38 · chrome 47 · banda 23 · palco/FOH/ajustes/workstation 65), com `pt_PT`/`es_ES` cobrindo as formas variantes e um teste que **troca o idioma e exige o texto na tela**.

**Evidência:** `flutter test` **157**, `analyze` limpo, `check_arb` com paridade (só os 3 avisos de variante pré-existentes), `verificar_l10n` verde.

**O que resta na E-004:** **F8.1** — a revisão do dono, tela a tela, sobre as **6 famílias** que continuam em mock (onboarding, banda, palco, workstation, projeção & FOH, ajustes).

## R1 · macOS desktop: o alvo abre, e o defeito do iOS é do artefato Apple (2026-12-01)

**Status:** entregue com **contorno declarado** — o app abre no macOS; a causa raiz do artefato continua aberta.

**Demanda:** o dono pediu o app no **macOS** para revisar as telas, e manifestou o receio de que o defeito do iOS se repetisse.

**O receio se confirmou, e isso mudou o diagnóstico:** o alvo `macos/` foi criado (`flutter create --platforms=macos`, executando a **ADR-0015**, já aceita) e `flutter build macos --debug` **constrói**. Ao abrir, `RustLib.init()` cai no **mesmo** `mis-aligned LINKEDIT string pool` do simulador iOS. ⇒ **não é bug do iOS**: é do **framework que o pipeline de native assets entrega**.

**Medido:** o artefato do pipeline tem **30,3 MB**; o dylib que o `cargo` gera para `aarch64-apple-darwin` tem **48,4 MB** e **carrega** quando posto no framework. Reproduzi **cada etapa** do pipeline isoladamente sobre o dylib do cargo — `strip -x`, `strip -x -S`, `install_name_tool -id`, `lipo -create`, e a combinação `strip + install_name + codesign`: **todas carregam**. O defeito está na combinação/ordem do pipeline (ou no binário que ele constrói, 2 MB menor que qualquer reprodução). **Não fechei.**

**O contorno, provado:** `scripts/rodar-macos.sh` — constrói o app, constrói o núcleo, **substitui** o binário do framework pelo dylib do cargo, ajusta o `install_name` e reassina framework e bundle. **Resultado:** o app **abre** no macOS, o núcleo responde e a biblioteca é criada em `~/Documents/.kentron/library`, sem exceção no log. É o caminho natural para destravar o **iOS** também.

**O que não se afirma:** que o app "roda no macOS" em geral — rodou **este build debug, nesta máquina**, com o contorno. Release, distribuição e notarização **não** foram exercitados (a ADR-0015 já avisava desse custo). E a causa raiz pode estar na **combinação** Flutter + Xcode 27 + Rust 1.97.1; não comparei contra outro par de versões.

**Evidência:** `flutter build macos --debug` verde; app aberto com o processo vivo; GAP com a tabela das etapas reproduzidas. [GAP](gaps/2026-12-01-framework-native-assets-invalido.md).

## R1 · O modelo do Whisper: pasta de dados do app e o `small` como padrão (2026-12-01)

**Status:** entregue e integrado (`main` local). Corrige dois defeitos que o uso real expôs.

**Demanda:** o dono pediu que os pesos fossem baixados para uma **pasta real do app** (`~/.kentron` no Unix, o padrão de dados no Windows e no mobile) e cobrou o modelo: *"olho na tela e tentou baixar o larger… se 130 MB dá conta, pra que 1500 MB+?"*

**Defeito 1 — o caminho era `/tmp`.** `/tmp/whisper.cpp/models/ggml-large-v3-turbo.bin` é apagado pelo sistema, e a tela estourava com `Exception: modelo não encontrado`. A raiz agora é a **pasta de dados do app**: `~/.kentron` (macOS/Linux), `%APPDATA%\kentron` (Windows, com recuo), diretório privado no mobile. No desktop a biblioteca **migra** de `<documentos>/.kentron` por `rename` no mesmo volume, sem perder acervo; no mobile o caminho não muda.

**Defeito 2 — o padrão era o turbo.** O código apontava para o `large-v3-turbo` (1,62 GB), que **nunca foi o escolhido**: a medição de 2026-11-30 mostra o `small-q5_1` (181 MiB) com **0,048** de erro de conteúdo contra **0,163** do turbo, com 8,5× menos memória. Agora existe um **catálogo** com quatro modelos e tamanho à vista — **small-q5_1 é o padrão**; medium, turbo-q5_0 (fallback) e turbo fp16 ficam como **opção** para hardware com folga, com a nota do porquê.

**Entregue:** `mir_engine::whisper::MODELOS` (id, rótulo, arquivo, URL, sha256 do LFS, bytes, nota, padrão); a ponte expõe `modelos_whisper` (estado por modelo) e `instalar_modelo_whisper` (confere o sha256 e só então promove); o download no app usa **`Range`**, retoma e **recomeça avisando** quando a origem ignora o `Range`; a tela mostra a seleção com tamanho e progresso, e a transcrição fica desligada **com o motivo** quando falta o modelo. O `MANIFEST` registra os quatro.

**Dois achados no caminho, medidos no uso real:** (1) a primeira migração **não rodou** porque exigia `~/.kentron` inexistente — e ele já existia (guarda a keystore do Android); passou a mover a **biblioteca** entrada por entrada, sem sobrescrever. (2) O app macOS é **sandboxed** pelo template, e um app sandboxed não escreve em `~/.kentron`; decisão declarada — **debug sem sandbox** (`~/.kentron`, como o dono definiu), **release sandboxed** (contêiner, o padrão da plataforma). A biblioteca (**1,4 GB**: análises, stems, modelos, setlists) foi movida e o app abriu lendo de `~/.kentron/library`, sem exceção.

**Evidência:** `kentron_ffi` **70**, `mir_engine` **184**, `flutter test` **161**, `analyze` limpo, `check_arb` com paridade, `refs` verdes. Runbook atualizado (small como padrão, turbo como fallback, caminho novo). **O catálogo foi conferido na origem** (`HEAD` + `x-linked-etag` do Hugging Face): **bytes e sha256 dos quatro batem**, e a origem responde **206** ao `Range`. **O download tem prova hermética** (`modelo_do_whisper_test.dart`) contra um `HttpServer` local de verdade — retomada, recomeço quando a origem ignora o `Range`, falha alta preservando o parcial e descarte só por hash — **provada nos dois sentidos**: removendo o `Range` e o recomeço, os dois testes reprovam. O que **não** foi executado: o download de 190 MB pelo botão do app (exigiria clique na UI e ~2 min de rede); o protocolo e a instalação estão cobertos, o clique fica para o dono.

## R1 · A identidade visual: o tema da prévia vira o do produto (2026-12-01)

**Status:** entregue e integrado (`main` local). Primeira metade do que tornava o app "não usável".

**Demanda:** o dono: *"os mocks dizem uma coisa, mas nas telas já adicionadas não temos nada da identidade visual presumida"*.

**Causa, medida:** o tema existia em `lib/src/preview/theme/kentron_theme.dart` — dentro do artefato **descartável** (ADR-0024) — e o app usava `ColorScheme.fromSeed(seedColor: #10B981)`, um verde que nem é o do brief. Nenhuma tela real herdava token, tipografia nem tema de componente.

**Entregue:** o tema migrou para **`lib/src/design/kentron_theme.dart`** (é do produto) e o `KentronApp` passou a usá-lo. Valem em toda tela: Slate Ink (`#101419`), Sovereign Emerald (`#87D6B5`), Vibrant Gold (`#FABC4C`), IBM Plex Sans/Serif e JetBrains Mono empacotadas, e os temas de AppBar, SnackBar, diálogo, campo de texto e switch. O `ColorScheme` ganhou **os papéis que as telas reais usam** (`onSurfaceVariant`, `surfaceContainer*`, `tertiary`, `errorContainer`) — sem eles o `ColorScheme.dark` preenche com cinzas e a tela "quase" combina.

**Teste que impede a volta:** `theme_test.dart` exige a cor de fundo/primária/erro dos tokens e `IBMPlexSans` no `textTheme`. Sem ele, um `ThemeData()` novo volta a passar como se nada tivesse mudado — que é exatamente como o defeito nasceu.

**Evidência:** `flutter test` **158**, `analyze` limpo, app **aberto no macOS** com o tema, sem exceção no log. `refs`/`ADR`/`arb` verdes.

**Segue aberto (o outro metade do "não usável"):** o áudio do Estudo — seis players independentes, sem clock comum.

## R1 · O áudio do Estudo: um player para o mix, stems só no solo/mute (2026-12-01)

**Status:** entregue e integrado (`main` local). Fecha o segundo defeito que tornava o app não usável.

**Demanda:** o dono, no uso real: *"só bateria, voz grave, meia velocidade"*. O app estava somando seis players independentes.

**Causa, medida:** `StudyPage` criava **um `just_audio` por stem** (`_canais`) e `_alternarPlay` chamava `tocar()` em cada um com `await` em sequência — seis relógios independentes, iniciados em instantes diferentes. A soma produz *flam*, cancelamento de fase e timbre deformado (o "voz grave"). **A mídia está correta:** `afinfo` nos seis stems e no mix do acervo do dono mostra **44,1 kHz, estéreo, 284,88 s** — a hipótese de cabeçalho errado (que explicaria meia velocidade de verdade) foi **descartada por medição**.

**Entregue:** o Estudo recebe o **mix** (o áudio importado) e toca **ele** por padrão, num player só. Os stems entram **apenas** quando o mixer pede — qualquer `solo` ou `mute` — e, ao alternar, a fonte é trocada **na mesma posição** (`_sincronizarModo`): solo no meio da reprodução não vira silêncio (mix mudo + stems pausados). Os stems entram **juntos** (`Future.wait`, não `await` por canal). O **click entra mudo** (`mudoInicial`): é ferramenta, não material.

**Prova:** `flutter test` **161** — incluindo "*o play toca o MIX — não os seis stems*" e "*o solo no meio da reprodução troca o mix pelos stems*". `analyze` limpo, app aberto no macOS, sem exceção no log.

**Aberto:** a confirmação **pelo ouvido** do dono no desktop — o teste não toca som (`just_audio` não roda no ambiente de teste, e não há como medir o que sai da placa por aqui).

## R1 · A tela inicial: sem exemplo, navegação no menu hambúrguer (2026-12-01)

**Status:** entregue e integrado (`main` local).

**Demanda:** o dono, olhando a tela: *"podemos arrancar fora todo o exemplo, tal como 'open chord chart' ali"* e *"Biblioteca, Import Audio, Agenda, Prévia de telas, ir para um menu hamburguer no lado superior esquerdo"*.

**Causa:** a tela inicial era o **andaime da ponte** (ADR-0007) que ficou como produto — uma cifra de exemplo (`cifraDeExemplo`), o cartão com título/artista/tom, os chips de acorde e o botão "Abrir cifra". O `KentronApp` levava `cifra` e `carregar` como parâmetros justamente para isso.

**Entregue:** o exemplo saiu inteiro — constante, cartão, chips, botão e os parâmetros do `KentronApp`. A `HomeScreen` virou **`HomePage`** (`lib/src/stage/home_page.dart`), com o estado real (saudação, o que o app faz e a ação do primeiro uso: importar áudio). **`MenuPrincipal`** (`lib/src/stage/menu_principal.dart`) é o hambúrguer de **todas as telas de topo** — Início, Biblioteca, Importar áudio, Agenda e a Prévia de telas — com `pushReplacement` entre destinos irmãos e o item atual marcado. O menu também conserta um beco: com acervo o app abre na biblioteca, e antes não havia como chegar à importação dali. O título da biblioteca passou a vir do ARB (`navLibrary`); strings novas (`menuTitle`, `navHome`, `homeLead`) em pt/en/es.

**Prova:** `widget_test` reescrito — a home **não** mostra fixture, o menu lista os cinco destinos, abre a prévia por cima e marca o item atual; `bridge_test` mantém a prova de que a ponte real chega a uma tela, agora pelo **leitor de cifra** (o caminho que de fato exibe o dado do núcleo). `flutter test` **167**, `analyze` limpo, `l10n` do diff verde, app aberto no macOS sem exceção nem overflow.

## R1 · O import sobrevive ao app, e o idioma tem seletor (2026-12-01)

**Status:** entregue e integrado (`main` local).

**Demanda (dono, no uso real):** *"ao importar um áudio, ele deve ser salvo, mesmo que eu não tenha separado stems. Fecho o app e perco todo o trabalho de import anterior. Logo, não dá pra simular uma agenda ou dar continuidade no uso"* e *"adicione o seletor de idioma dentro de configurações"*.

**Causa do import:** `_persistir` gravava **só a análise** (`analises/<sha256>.json`); a biblioteca lista **cifras** (`SongBundle` + `library.json`), então um áudio sem notação não existia para ela. Fechar o app apagava o trabalho do usuário na prática.

**Entregue — a gravação vira versão (ADR-0025 §5, "avulso é permitido"):** `salvar_gravacao_na_biblioteca(base_dir, caminho, titulo, tom, rotulo)` cria o bundle com título (do arquivo quando não há outro), tom **só** quando o motor decidiu, e a **gravação no manifesto** (referenciada por caminho + sha256 — ADR-0013), indexa em `library.json` e devolve o resumo. O id `<slug do título>-<8 do sha256>` torna a operação **idempotente por conteúdo** e impede que dois áudios com o mesmo título se sobrescrevam. A tela chama isso quando não há versão de destino (`versaoId == null`), mostra **"Na biblioteca: <título>"** e sobe o erro quando falha — não engole.

**Entregue — o seletor de idioma:** `AjustesPage` (no menu), opções **Seguir o sistema / Português / English / Español**; `ControleDeIdioma` + `IdiomaScope` reconstroem o `MaterialApp` na hora, e a escolha é gravada em `<pasta de dados>/ajustes.json` — lida antes do `runApp`. Falha ao gravar aparece na tela. Sem escolha, o app segue o sistema (que é o que explica a interface em inglês nesta máquina: `AppleLanguages` = `en-BR`, `pt-BR`).

**Prova:** `kentron_ffi` **74** (4 testes: gravação avulsa vira versão com `tem_gravacao`, reimportar não duplica, mesmo título com conteúdos diferentes vira duas versões, e a gravação não apaga a cifra existente) + `bridge_test` com o **cdylib real** (gravação → `listarBiblioteca` acha; áudio referenciado, não movido). `flutter test` **174** (ajustes: troca ao vivo + gravação, "seguir o sistema", falha alta e round-trip do arquivo com JSON corrompido). `analyze` limpo, gate de l10n do diff verde.

## R1 · Framework Apple: a causa raiz era o strip do Cargo (2026-12-02)

**Status:** **resolvido** — macOS e iOS abrem **sem contorno**. Fecha o [GAP](gaps/2026-12-01-framework-native-assets-invalido.md) aberto em 2026-12-01.

**O sintoma:** `dlopen(...): mis-aligned LINKEDIT string pool` ao carregar o `kentron_ffi.framework` — igual no iOS e no macOS, o que já descartava "bug do iOS".

**A causa (medida):** o dyld exige a tabela de strings alinhada ao ponteiro; o `strip = "debuginfo"` que o **Cargo aplica por padrão no release** deixava `LC_SYMTAB.stroff = 23828812` (≡ 4 mod 8) nesta toolchain (**Rust 1.97.1 + Xcode 27.2**). O hook compila o núcleo em **release mesmo no build debug**, por isso o defeito aparecia em qualquer build Apple. **A hipótese anterior — "é a combinação do pipeline de native assets" — estava errada**, e nasceu de comparar o dylib **debug** do cargo (alinhado) com o artefato **release** do hook.

**Prova que isolou o passo:** mesmo código; com o strip padrão → `dlopen` **recusa**; sem strip → **carrega**; com o `-S` do linker ou o `strip` da ferramenta → **carrega**. As etapas isoladas que a investigação anterior testou sempre realinhavam a tabela — por isso passavam.

**Correção:** `[profile.release] strip = "none"` no `Cargo.toml` (~32 MB em vez de ~30 MB). O contorno do `scripts/rodar-macos.sh` foi **removido**; o script agora constrói, **verifica** e abre. **Gate:** `tools/verificar_macho_apple.py` (com `--autoteste` nos dois sentidos) no `ci-local.sh` e no `rodar-macos.sh`, para o dia em que o strip voltar por outro caminho.

**Prova:** **macOS** — `flutter build macos --debug` sem contorno, app abre, `RustLib.init()` responde e a `HomePage` renderiza (árvore de widgets pelo VM service). **iOS** — simulador iPhone 18 Pro (iOS 27.2), `flutter run`: Xcode build done, app instalado e aberto, tela renderizada, **sem** `Failed to load dynamic library`.

**De quebra, no iOS:** o pin da toolchain não listava `x86_64-apple-ios` (o Flutter pede no simulador) e o `ort-sys` **não publica binário** para esse alvo — o simulador **Intel** fica fora da matriz; em Apple Silicon o caminho é arm64.

## R1 · Onda 1: o ciclo da gravação fecha (2026-12-02)

**Status:** entregue e integrado (`main` local). Primeira das três ondas combinadas com o dono depois do diagnóstico "funcional longe de pronto".

**O buraco:** o import persistia (ADR-0025 §5), mas **não havia porta de volta** — `StudyPage` só era construída em `audio_import_page.dart`, e o toque numa obra só com gravação abria o leitor com uma cifra vazia (0 seções). O dado sobrevivia; a continuação não.

**Entregue no núcleo:** `gravacao_da_versao` (caminho, sha256, rótulo, `existe`), `relocalizar_gravacao` e `renomear_obra`. Duas decisões de contrato: **relocalizar exige o mesmo sha256** (o vínculo é caminho + conteúdo; aceitar outro arquivo transformaria "mudou de pasta" em "outro áudio virou esta versão") e **renomear não muda o id** (é a identidade que `Execucao.song` grava na agenda — renomear não pode quebrar evento).

**Entregue na tela:** na biblioteca, **Abrir no Estudo** (resolve a gravação, relocaliza quando o arquivo sumiu, lê a análise salva pelo hash para compasso/click/baixo e separa os stems do cache — com diálogo de progresso), **Relocalizar gravação…** e **Renomear obra** no menu da obra; o toque na obra só com gravação vai **direto ao Estudo**; o subtítulo diz `sem cifra — gravação`.

**Prova:** `kentron_ffi` **78** (4 testes: leitura, arquivo movido → recusa por sha256 → relocalização, renomear preservando id/gravação/índice e o guard de `..`), `bridge_test` com o **cdylib real** fazendo o ciclo completo num diretório temporário, `flutter test` **181** (5 testes de tela para a abertura do Estudo: caminho feliz, relocalização, obra sem gravação, falha ao separar e recusa por sha256), `analyze` limpo, `l10n` do diff verde.

**O que continua aberto (ondas 2 e 3):** o áudio ser **ouvido** e aprovado; o relógio único mix/stems; a identidade visual nos componentes; release. E a gravação seguirá **referenciada** — relocalizar agora existe, mas nada copia o áudio para a pasta do app (decisão da ADR-0013, não um esquecimento).

## R1 · Onda 2: um player só — o mixer vira mixdown (2026-12-02)

**Status:** entregue e integrado (`main` local). A onda que devolve o **áudio** depois do ciclo fechado.

**O defeito:** o `just_audio` toca uma fonte por player. Seis stems em seis players somam seis relógios — a defasagem de milissegundos vira *flam*, cancelamento de fase e timbre deformado. Foi o que o dono ouviu ("só bateria, voz grave, meia velocidade"); a mídia sempre esteve correta (`afinfo`: 44,1 kHz, 284,88 s nos seis).

**A decisão:** o Estudo tem **um player**. A seleção do mixer (solo/mute/fader) é **renderizada** num WAV por `mir_engine::mixdown` — em blocos, porque 6 stems de 284 s em f32 passariam de 600 MB — e o player toca **esse arquivo**. Loop A-B e velocidade passam a ser operações de **um** relógio. O cache é por **conteúdo + ganhos** (`<biblioteca>/mixdown/<chave>.wav`): voltar ao mesmo estado reaproveita; qualquer mudança gera outra chave.

**Na tela:** fader *debounced* em 250 ms (arrasto não renderiza por pixel), solo/mute imediato, tudo mudo **pausa** em vez de gerar silêncio, a troca de fonte **preserva posição e velocidade** (e o play), e o click fica fora do mix (entra mudo).

**Medido no acervo real** (6 stems de "Um Lugar para 2", 284,88 s, 44,1 kHz): render **192 ms em release** (o artefato que o app usa; 6,3 s em debug), saída de **47 MB**, RMS **0,2408** contra **0,2741** do mix convertido — a soma dos stems do Demucs **não é** a gravação, e o app diz isso em vez de fingir que é. `mir_engine` +5 testes, `kentron_ffi` **80**, `flutter test` **184** (17 do Estudo reescritos), `cargo test --workspace` **417**, `analyze` limpo.

**O que continua dependendo do dono:** o **ouvido** — a prova aceitável é ele ouvir o ensaio e não apontar onde está errado. E o preço declarado do relógio único: trocar solo/mute **recarrega a fonte** na posição atual (descontinuidade curta); o cache de mixdown cresce com os estados do mixer e ainda não tem limpeza.

## R1 · A cifra chega à obra, o título é normalizado, o ruído sai (2026-12-02)

**Status:** entregue e integrado (`main` local).

**Demanda (dono, na tela):** *"CADÊ a cifra? Não renderiza, não mostra, não tenho acesso"*; *"essa lista de acordes também é desnecessária… não representa a cifra e só polui"*; *"o nome da música ou do Artista precisa de normalização… 'Artista, Música (Álbum, Ano)'… caixa alta só para a primeira letra de cada palavra"*.

**Entregue:** (1) `sheet::cifra_de_acordes` monta o ChordPro a partir do relatório (título, tom, andamento, compasso e as seções com os acordes, sem repetir vizinho); a ponte expõe `salvar_cifra_da_analise`, que grava na obra **preservando a versão** (a gravação continua vinculada), e o import chama isso ao salvar a gravação — a obra nasce com notação. A biblioteca ganhou **Gerar cifra da gravação** para as obras importadas antes disto, lendo a análise salva pelo hash. (2) A lista de chips de acorde **saiu** do resumo, e a linha do compasso deixou de dizer "3/4 (o motor não decidiu)". (3) `tituloDaGravacao` compõe `Artista, Música (Álbum, Ano)` a partir das **tags** (agora em `ResumoAnalise.metadados`, com `serde(default)` para as análises antigas), com caixa de título e queda para o nome do arquivo (limpo de `-(k)`/`-(136k)` e separado por ` - `).

**Prova:** `kentron_ffi` **81** (a obra ganha cifra sem perder a versão; guard de `..`), `mir_engine` **+2** (seções e acordes; sem seções vira um bloco), `flutter test` **193** (6 do título, 2 do import/cifra — inclusive a falha da cifra **não** derrubar a gravação salva), `cargo test --workspace` **421**, `analyze` limpo, `l10n` do diff verde.

**Segue aberto — e é o que mais pesa no uso:** a **precisão** de tom/acordes do motor (a tela mostra o que ele leu, inclusive quando erra) e o **editor de ID3**; o **seletor de compasso** (o usuário indicar 3/4, 4/4, 6/8); o **voltar** do Modo Palco e da Prévia; e o áudio dos stems — medido em 2026-12-02: o **piano sai quase mudo** (LUFS −48,7 contra −19 dos outros) e há **vazamento** de voz no baixo e entre guitarra/piano (limite do Demucs 6s, não do player).

## R1 · O Estudo toca só a gravação; o resto vira GAP (2026-12-02)

**Status:** entregue e integrado (`main` local). Decisão do dono: parar de maquiar o que não está pronto e avançar o épico.

**O que saiu da tela:** o mixer de stems, o mixdown e os modos por stem (grade, baixo, bateria). **O que ficou:** transporte, velocidade com trava de tom, loop A-B e metrônomo — sobre **um player, a gravação** — e uma nota no rodapé dizendo que o laboratório de stems está fora e por quê.

**O que não foi apagado:** a separação (`stems_onnx`), o mixdown (testado, 192 ms em release) e os comandos de stems na importação. O retorno do mixer depende de um modelo que isole.

**Os três GAPs, com a evidência que os abre:**

1. [Stems não isolam instrumento](gaps/2026-12-02-stems-nao-isolam-instrumento.md) — piano **−48,7 LUFS** contra ≈ −19 dos outros; `bass.wav` com toda a energia ≤ 250 Hz **e a voz vazada**; guitarra e piano na mesma faixa espectral. Nenhum par de arquivos é idêntico e a ordem confere com o modelo: é **vazamento e colapso**, não troca no app. A "lentidão" **não se reproduziu** na mídia (44,1 kHz, 284,88 s e tom D nos seis e na gravação) — fica registrada como não explicada.
2. [Cifra da gravação não entregue](gaps/2026-12-02-cifra-da-gravacao-nao-entregue.md) — a geração (`sheet::cifra_de_acordes`), a persistência na obra e o "Gerar cifra da gravação" existem e estão testados; **não é cifra tocável** (sem barras/letra) nem aparece no Estudo, e a precisão do motor não foi validada.
3. [Compasso não indicável](gaps/2026-12-02-compasso-nao-indicavel.md) — o motor propõe; o usuário não pode corrigir para 3/4, 4/4 ou 6/8, nem persistir a escolha.

**Prova:** `flutter test` **181** (Estudo reescrito: um player, transporte, velocidade, loop, metrônomo, abstenção e a nota do GAP; a biblioteca abre o Estudo **sem** separar stems), `analyze` limpo, `l10n` do diff verde, app aberto no macOS sem exceção.

**Efeito no épico:** a E-005 fica com o **F4 (cifra)** aberto, referenciando o GAP — o resto do que ela prometia está entregue ou parqueado com motivo. A fila volta a andar a partir daqui.

## R4 · E-001 F2: o aviso da letra diz qual é o problema (2026-12-02)

**Status:** entregue e integrado (`main` local). Primeira fase do E-001 fechada com critério declarado.

**O que existia:** `aviso_letra_incompleta` — um booleano disparado quando ≥ 25% do que a transcrição emitiu está em **blocos** fora da letra. Verdadeiro, mas inútil sozinho: "a letra parece incompleta" não distingue *a letra está inteira e a gravação canta mais* de *a letra é de outra versão*.

**Entregue:** `DiagnosticoDaLetra` (`mir_engine::aderencia`) com dois sinais independentes — **cobertura** (o que a gravação não entrega da letra) e **conteúdo em bloco fora** — em quatro casos, cada um com redação própria na tela, com números. `COBERTURA_MINIMA = 0,70` é **corte novo e declarado** (não veio de curva no repertório; deixa passar ~1 de 4 linhas ausentes e barra o resto). O rótulo atravessa a ponte como string e a tela traduz.

**Prova:** `mir_engine` — um teste monta os quatro casos com as fixtures da métrica (perfeita → fecha; fala em bloco → conteúdo fora; gravação entrega 3 de 8 → cobertura baixa; as duas → ambos). `kentron_ffi` — o campo no DTO. `flutter test` **184** — três telas: conteúdo fora com os números, cobertura baixa com o %, e o **controle negativo** (letra que fecha não vira alarme). `cargo test --workspace` **422**, `analyze` limpo, `l10n` do diff verde.

**Limite declarado:** os dois cortes **não** foram calibrados contra referência humana por versão — o de 0,25 tem base no repertório medido (10,2% média; 28–39% com fala), o de 0,70 é declarado. A calibração é frente própria.

## R1 · Saída do Modo Palco e da Prévia (2026-12-02)

**Status:** entregue e integrado (`main` local).

**Demanda:** *"não tem como voltar quando entra no modo palco, e mesmo no modo mock não tenho como retornar para a página principal"*.

**Causa:** a **projeção** é `Scaffold` de tela cheia, sem AppBar, e era empurrada por cima do leitor — sem botão e sem tecla, não havia saída no desktop. A **prévia** era empurrada com um `Scaffold` sem AppBar e o `PreviewTopBar` não tinha fechar.

**Entregue:** projeção sai por **Esc** e por um botão discreto no canto, que só é renderizado quando `Navigator.canPop()` (como fonte do OBS ela é a raiz e o botão não existe); `PreviewTopBar` e o onboarding ganharam **fechar** na mesma condição.

**Prova:** `flutter test` **187** — a projeção sai pelo botão e por Esc; como raiz **não** mostra o botão; a prévia empurrada volta. `analyze` limpo, `l10n` do diff verde.

## R1 · Os dados da obra são editáveis; o arquivo não é tocado (2026-12-02)

**Status:** entregue e integrado (`main` local). Recorte confirmado pelo dono.

**O que entrou:** **Editar dados da obra** no menu da biblioteca — título da música, artista, álbum e ano. O diálogo lê o **cru** (`dados_da_obra`) e grava preservando a **versão** (gravação, tom, id). O título de exibição `Artista, Música (Álbum, Ano)`, com caixa de título, agora é composto **num lugar só** (`kentron_ffi::compor_titulo`): lista, agenda, leitor e a confirmação da importação mostram o mesmo texto. A importação passou a guardar as **partes** (tags `artist`/`album`/`date`; nome do arquivo como último recurso) em vez de uma string já composta.

**O que ficou de fora, por decisão registrada:** escrever **ID3 no arquivo**. Reescrever as tags muda o sha256 e **invalida o vínculo da gravação** (ADR-0025) — e a análise/stems, endereçados por hash, deixam de ser encontrados. As opções (obra como fonte da verdade × re-hash controlado × cópia com tags corrigidas) estão no [GAP](gaps/2026-12-02-id3-nao-editavel-no-arquivo.md).

**Prova:** `kentron_ffi` **84** — composição e caixa de título, editar mudando o título exibido e preservando id/versão, leitura crua de volta, título vazio e `..` recusados; `flutter test` **186** — partes da gravação (tags e nome de arquivo), import gravando artista/álbum/ano e mostrando `Fernandinho, Faz Chover (Uma Nova História, 2015)`; `cargo test --workspace` **425**; `analyze` limpo; `l10n` verde.

## R1 · O pulso do Estudo não afirma o compasso (2026-12-02)

**Status:** entregue e integrado (`main` local). Correção de uma afirmação falsa na tela.

**Demanda:** *"em vez de colocar as '3' bolinhas marcando o metrônomo… se não damos certeza se é 3/4, 4/4 ou 6/8, por qual razão estamos atribuindo essa informação no player?"*.

**Causa:** a fileira de batidas vinha de `batidas` (o compasso lido pelo motor) e **parecia** afirmar o compasso — inclusive o primeiro tempo (a bolinha maior). Como o compasso é justamente o que o motor erra e o usuário não pode corrigir (GAP), a tela estava inventando certeza.

**Entregue:** a fileira **saiu**. Ficou **um** pulso que pisca a cada batida do **andamento**, com o **BPM** ao lado (ou a abstenção), derivado da posição do player e **sem acento de barra**. O Estudo recebe `bpm` — não mais compasso/batidas.

**Prova:** `flutter test` **186** — o pulso mostra `96 BPM` e não renderiza `CircleAvatar`; sem BPM a tela diz que o motor não decidiu; a abertura pela biblioteca mostra o BPM da análise. `analyze` limpo, `l10n` do diff verde.

**Registro complementar (dono, 2026-12-02):** o **andamento** entra no mesmo GAP do compasso, com **×2/÷2** — *"já é previsto bpm ser dobrado ou não"*. O motor leu 146 BPM em *Faz Chover* (sensação de ~76, não medida); o pulso segue a leitura e ainda não é corrigível. A correção será oferecida (dobrar/dividir), não imposta.

## R1 · GAP registrado: a escolha do modelo da transcrição (2026-12-02)

**Status:** GAP aberto, com o defeito localizado no código e o aceite definido.

**Demanda:** *"a escolha de qual llm usar não é selecionável… depois do primeiro uso, o que marcou, fica; gostaria de opção pra baixar um segundo modelo e poder escolher na transcrição"*.

**O defeito, medido no código:** o seletor do catálogo só é renderizado **sem** modelo instalado (`if (_modeloInstalado == null)`); e a transcrição não usa a escolha — `modeloInstaladoNoDisco()` devolve o **primeiro `.bin` em ordem alfabética**, então `ggml-large…` vence o `small` se ambos existirem. Não há persistência da escolha nem caminho de tela para um segundo modelo.

**Por que importa:** o modelo é a única alavanca de qualidade do usuário — a medição de 2026-11-30 mostra o `small-q5_1` com **0,048** de erro de conteúdo no áudio cru contra **0,163** do turbo (e o small perde metade da letra na voz ao vivo). Não poder escolher é perder essa alavanca.

**Requisitos e aceite:** seletor **sempre visível** com o modelo em uso; escolha **persistente** (recomendado: global, com exceção por transcrição); baixar/remover modelos a qualquer momento; **dizer qual modelo transcreveu**. Aceite: dois modelos instalados, escolher o segundo, reabrir o app, transcrever → o núcleo recebe o escolhido; voltar ao primeiro e repetir.

[GAP](gaps/2026-12-02-modelo-do-whisper-nao-selecionavel.md).

## R1 · Dois defeitos do uso real: cifra sem acordes e separação única (2026-12-02)

**Status:** corrigidos e integrados (`main` local).

**(1) Cifra sem cifra.** O botão *Ver cifra com grade* chamava `sheet::cifra_com_barras`, que escreve **só a letra com as barras** — nunca escreveu acorde. A ponte passou a usar `sheet::montar` (acorde na sílaba medida, seções) + `notation_bundle::chordpro::write`. **Medido na gravação real:** a saída agora tem `[Ebsus4]` e `[A · introducao]`; as barras seguem ausentes quando a grade não é confiável — o que é decisão do motor, não omissão da tela. O GAP da cifra continua aberto pela **precisão** e pela exibição no Estudo.

**(2) A segunda separação não roda.** `only one environment is allowed per process`: o `ort` proíbe dois ambientes e o código criava um por chamada. Agora o ambiente é **um por processo** (`OnceLock`). **Provado com duas separações reais no mesmo processo** (dois áudios sintéticos distintos, 7,4 s e 7,3 s, `cacheado=false` nas duas); antes a segunda estourava.

**Prova:** `cargo test --workspace` **425**, `flutter test` **186**, `analyze` limpo, `l10n` do diff verde.

## R1 · A biblioteca vira tabela (e o selo sai de cima do título) — 2026-12-02

**Status:** entregue e integrado (`main` local).

**O defeito:** o `Chip` "áudio" era desenhado **sobre** o título — o "retângulo desalinhado" que o dono apontou — e a lista não mostrava album/faixa/ano/BPM/tom, que é o que identifica a obra.

**Entregue:** tabela **sem bordas** com as colunas pedidas — Título da obra, Artista, CD/Gravação, Faixa, Ano, BPM, Tom, Tom preferido, Anexar áudio e Biblioteca (menu) — com o estado de gravação no **ícone** (CD × nota). Larguras **proporcionais** (a primeira versão saía pela borda direita; corrigido e conferido na janela). O resumo ganhou `titulo` (cru, ao lado do composto), `album`, `faixa`, `ano`, `bpm` e `tom_preferido`; o editor de dados ganhou **Faixa** e **Tonalidade preferida**; a importação grava a faixa da tag `track`.

**Prova:** `kentron_ffi` **84** (resumo e edição dos campos novos), `flutter test` **186**, `cargo test --workspace` **425**, `analyze` limpo, `l10n` verde, e a tabela **vista na janela do app** (as três obras do acervo, com BPM e tom).

**Limite declarado:** as obras importadas **antes** desta mudança guardam o título já composto como `title` — a coluna "Título da obra" mostra o texto antigo até o usuário editar os dados da obra. Importações novas guardam o cru.


## R1 · O título é decomposto pelo caminho (2026-12-02)

**Status:** entregue e integrado (`main` local).

**A demanda:** *"o título precisa ser decomposto, e identificar o que é o título da música com o que é o nome do artista… está invertido em uma da Aline Barros"*.

**O caso real:** `…/Aline Barros/Rendido Estou - CD Extraordinário Amor de Deus - Aline Barros-(133k).mp3` estava com título *Aline Barros-(133k)* e artista *Rendido Estou* — o import antigo pegou o nome inteiro (e a versão guardou o primeiro pedaço como intérprete).

**Entregue:** o decompositor usa o **caminho**: **pasta = artista**; `CD …`/`álbum`/`disco`/`EP` = **álbum** (inclusive dentro de parênteses no título); o sufixo de bitrate sai; separadores ` - `, `|` e `｜` são aceitos; e "Artista - Música" com dois pedaços separa quando a pasta não ajuda. As **tags continuam mandando** quando existem. O mesmo caminho dá, para os três casos do acervo: *Rendido Estou / Aline Barros / Extraordinário Amor de Deus*, *FAZ CHOVER / Fernandinho / Uma Nova História* e *Tudo é teu / Aline Barros / Caminho de Milagres*.

**Conserto das obras antigas:** o editor de dados ganhou **Sugerir do arquivo** — decompõe o caminho da gravação e preenche os campos; o usuário confere e salva. Sem reparo automático: o app não reescreve dados do usuário sem ele ver.

**As três obras do acervo foram corrigidas** com o mesmo decompositor (antes/depois medido), e a tabela da biblioteca passou a mostrar título/artista/álbum nas colunas certas.

**Prova:** `flutter test` **187** (5 testes do decompositor, com os três caminhos reais), `cargo test --workspace` **425**, `analyze` limpo, `l10n` verde, e a tabela **vista na janela**. **Tipografia (decidida em 2026-12-02):** padrão brasileiro — **conectores em minúscula** no meio do título (`de`, `para`, `e`, `com`…), primeira palavra sempre capitalizada e verbos também ("Deus É Amor"). As obras já corrigidas passam a exibir "Extraordinário Amor de Deus" e "Um Lugar para 2" sem nova escrita de dados (a composição é em tempo de exibição).

## R1 · A cifra desenhada (importação + Estudo) e o artista sem a pasta genérica (2026-12-02)

**Status:** entregue e integrado (`main` local).

**Demandas:** *"a letra que forneci… a cifra ainda não renderiza como a visualização que o músico espera"*; *"no modo estudo, o esperado era ter a cifra ali com todos os detalhes"*; *"o nome do artista ficou engraçado (MP3)"*.

**Entregue:**
1. **`CifraRenderizada`** — um componente que desenha o ChordPro como o músico lê (acorde na coluna da sílaba, seção nomeada), usado na **importação** (o botão deixou de despejar texto cru) e **no Estudo**, que agora recebe a `SongDetail` da obra; a biblioteca e a importação a carregam ao abrir. O título da cifra gerada passou a ser o da obra salva (não mais `obra`).
2. **Decompositor** — pasta genérica (`Music/MP3/…`) **não** é artista; `DVD …`/`Blu-ray …` é álbum; com álbum, a ordem é "Música - Artista - Álbum"; e o sufixo de bitrate `-(133k)` (com **k**) passou a ser removido de fato — antes a regex só cobria `-(k)` e `-(…kbps)`.
3. **As quatro obras do acervo foram re-decompostas** com o antes/depois medido: *Agnus Dei · MP3* → **David Quinlan · No Infinito Deste Amor**; as outras três continuaram corretas.

**Prova:** `flutter test` **189** — a cifra aparece no Estudo (seção, letra e o acorde na coluna `C      G`, sem `{title:` cru) e na importação; os seis casos do decompositor, incluindo o caminho real do *Agnus Dei*. `cargo test --workspace` **425**, `analyze` limpo, `l10n` verde, tabela e app conferidos na janela.

**Segue aberto ([GAP](gaps/2026-12-02-cifra-da-gravacao-nao-entregue.md)):** a precisão de tom/acordes (o motor escreve acorde em cada sílaba) e as barras quando a grade não é confiável.

## R4 · O acorde na cabeça do tempo — e o contrato da tonalidade (2026-12-02)

**Status:** quantização entregue; a tonalidade em ciclos de 5ª **registrada** como requisito.

**A régua do dono:** `| C - Am7 | G | F | F G F/A G/C |` — o acorde publicado é o que **ataca/soa na cabeça do tempo**; qualquer outra coisa "mais atrapalha que ajuda".

**Entregue:** `sheet::acordes_na_grade` (pura e testada) devolve, por batida, o acorde **que está soando**, fundindo batidas iguais; `montar` a usa quando `Compasso::grade_confiavel()`. Sem grade, o motor **não inventa** batida. Na gravação em que o dono testou, a grade está **não confiável** — a cifra continua densa, e o motivo está nos dois GAPs: **cifra na cabeça do tempo ⇐ compasso indicável**.

**Registrado:** *"toda extração de acordes precisa ser gabaritada em ciclos de 5ª… o maior vence a tonalidade"*. Hoje a tonalidade é Krumhansl sobre 24 candidatos; a régua do ciclo de 5ª com preferência pelo maior, e sua validação por versão, ficam abertas.

**Prova:** `mir_engine` **+3** (grade), `cargo test --workspace` **428**, `flutter test` **189**, `analyze` limpo, `l10n` verde. **A fixture dourada da cifra mudou por isso** (e foi atualizada com `MIR_ATUALIZAR_FIXTURE=1`): antes `[C]That [G]saved a wretch like [C]me!` / `[C][F]Was blind…`; agora `[C]That sa[G]ved a wretch like me!` / `[C]Was [F]blind…` — o acorde no **ataque da batida**, sem a re-detecção de C entre as trocas. A mudança é a regra do dono, não um ajuste para o teste passar; fica a conferência dele.

## R4 · O compasso indicável — e a cifra na batida (2026-12-02)

**Status:** entregue em parte: seletor, grade da cifra e persistência; faltam clique e ×2/÷2 do BPM.

**A demanda:** *"pra resolver este GAP é onde entra o compasso"*.

**Entregue:** seletor **motor · 3/4 · 4/4 · 6/8**; `forcar_compasso` monta a grade do usuário (barra = `60/bpm × numerador × 4/denominador`) com `Compasso::forcado` — a grade vale mesmo sem margem do motor, porque é decisão do músico; `acordes_na_grade` publica por batida o acorde **que está soando**, fundindo iguais; o `{time}` acompanha a cifra; e a cifra gerada **passa a ser salva na obra** (`salvar_cifra_texto`), então o leitor e o Estudo desenham a mesma — o Estudo mostra `144 BPM · 4/4`.

**Medido na gravação do dono** (*Agnus Dei*, 144 BPM, letra fornecida): com o motor, `[Fsus2]Santo, [Am7]San[C5]to`; com **4/4 indicado**, `[Fsus2]Santo, Santo` / `[Fsus2]É o Senhor, Deus Poderoso` / `[F]Digno de louvor…`. É a régua dele: acorde na cabeça do tempo, não no meio da palavra.

**Prova:** `cargo test --workspace` **428**, `flutter test` **189**, `analyze` limpo, `l10n` verde.

**Segue aberto:** o clique regenerado com o compasso indicado, **×2/÷2** do BPM, e a conferência do dono nos três compassos.

## R4 · ADR-0030 proposta: a nomenclatura do acorde depende do tom (2026-12-02)

**Status:** proposta registrada, aguardando o aceite do dono. Nada implementado.

**O achado (gabarito do dono, *Tudo é Teu*):** o motor nomeia o acorde antes de saber o tom, e por isso escreve `Gmaj7` onde a banda toca `G` (o F# é do arranjo), `Bm7` onde é `G` (baixo B + F# agudo), `Gsus2` onde é `G` (melodia A–G). E o mesmo `B–E–F#` é `Bsus4` em Si maior e `Em9/B`/`Esus2/B` em G — **a taxonomia é função da tonalidade**, como o dono formulou.

**A decisão proposta:** tonalidade **primeiro** (ciclo de 5ª, maior vence o empate, margem publicada); nomenclatura **relativa ao tom**; raiz pelo **baixo**; tensão de arranjo/melodia **não** vira qualidade do acorde; ambiguidade (`dim7`/`aug`, enarmonia, margem baixa) **declarada**, nunca resolvida em silêncio. Alternativas: nome absoluto (atual) e diatótico estrito — recusadas por errar a taxonomia e por apagar empréstimo/dominante secundária, respectivamente.

**Consequência de produto declarada:** o **tom** vira dado editável (como o compasso já é), porque um tom errado renomeia a cifra inteira. O aceite inclui um teste com o **mesmo conjunto de notas em dois tons** (`Bsus4` em Si, `Em9/B` em G) e o controle negativo de acorde fora do tom que vence com marca.

**O que ainda não existe:** o conjunto de validação anotado (root/majmin) — o gabarito começou no *Tudo é Teu*, mas a anotação está em prosa; a tradução para `Corrigido` (acorde) + `Observação` (texto) é o próximo passo.

## R4 · ADR-0030 corrigida: `9` sem sétima, baixo como inversão, extensão por evidência (2026-12-02)

**Status:** proposta fechada, aguardando o aceite do dono. Nada implementado.

**O que a primeira versão errava — e o dono desmontou com três exemplos:**

- **A raiz não vem do baixo.** As quatro vozes de `C D E G`, `G C D E`, `E G C D` e `D E G C` têm **o mesmo croma** e nomes diferentes (`C9`, `C9/G`, `C9/E`, `C9/D`). Um detector que só vê croma é obrigado a dar um nome só aos quatro. O baixo decide a **inversão**; quando o baixo é a **nona** (`C9/D`), ele nem é tom do acorde.
- **A ambiguidade `C9/D` × `D9sus4` não existia.** Eu importei a convenção do jazz, em que `9` carrega a sétima. Com `9` = nona **sem** sétima (decisão do dono), `D9sus4` = `D E G A` — sem C. Logo `D E G C` é `C9/D` e só. **A falha era da régua, não do acorde.**
- **Simplificado não é "tríade".** O `C9/G` que o dono propôs mantém a nona (é o que a banda toca) e derruba o ornamento (`Gmaj7` → `G`). A regra correta é **evidência**: a extensão sobrevive se está no baixo ou sustenta com a tríade; cai se é pico melódico ou ornamento pontual. `sus4`, `dim` e `5` **não** se simplificam (inventariam terça).

**O que a decisão virou:** taxonomia **determinística** por (conjunto, tom, baixo); a incerteza é de **detecção da nota**, não de nome; o **grau** (diatônico × empréstimo) vai marcado — o mesmo `C9/D` é I em C, IV sobre o baixo do V em G e bVII em D; e o relatório passa a publicar a **estrutura** (tônica, qualidade, baixo, extensões, grau), hoje escondida por `#[serde(skip)]`.

**O que ainda não existe:** a implementação. E o item 6 depende de separar camada harmônica de melódica — o croma não distingue ornamento de nota do acorde; sem isso, "sobrevive por evidência" continua heurística não medida.

**Complemento (2026-12-02): a análise é relativa ao tom.** O dono fechou o ponto de arquitetura: internamente se trabalha em **graus**. A análise guarda `(grau, qualidade, extensões, baixo, diatônico × empréstimo)` e a **escala do tom** deriva a grafia — `IV` maior é `C` em G e `Ab` em Eb; `bVII` é `C` em D e `Db` em Eb. Transpor deixa de ser reanálise e passa a ser **troca de tom + re-render**, com round-trip G → Eb → G como teste. A tabela diatônica ainda valida a qualidade: divergência no grau é **empréstimo marcado** ou erro, nunca nome inventado. **Custo declarado:** um tom errado contamina todos os graus — por isso o editor de tom é correção de raiz.

## R4 · ADR-0030 **aceita** pelo dono (2026-12-02)

**Status:** decisão fechada; implementação pendente.

**O que foi aceito:** `9` = nona **sem** sétima (`C9` = C E G D; `C7(9)` = C E G Bb D), com a sétima sempre explícita; taxonomia **determinística** por (conjunto, tom, baixo), com a incerteza na **nota detectada** e não no nome; o **baixo decide a inversão** (a barra) e nunca a raiz — baixo na nona é `C9/D`; a análise é guardada **em graus** e a grafia é derivada do tom (transpor = trocar o tom, com ida e volta); o **grau** (diatônico × empréstimo) é marcado; e a **estrutura** (tônica, qualidade, baixo, extensões) passa a ir no relatório.

**Modos:** simplificado = o nome do músico (tríade + baixo + a extensão que sobrevive por evidência; `sus4`/`5`/`dim` não se simplificam); avançado = tudo, com micro-acorde em outra cor e legenda.

**Ordem de implementação:** tom por ciclo de 5ª com margem → estrutura em graus no relatório → vocabulário com 9 e `C9/D` → extensão por evidência (camada harmônica × melódica) → dois modos na cifra e editor de tom. Os 12 critérios de aceite da ADR são a régua, incluindo o round-trip G → Eb → G.

**O que continua aberto:** a implementação e o conjunto anotado que mede a nomenclatura no acervo. Nada disso muda o status: a **decisão** está fechada.

## 2026-12-03 · Tonalidade: da nomenclatura à cadeia inteira

**O que foi entregue:** a ADR-0030 implementada (nome pelo **grau**; `5`/`sus` viram a tríade do grau **estável**; `D5` em Dm → `Dm`, `Bb5` → `Bb`, `G5` fica `5`), e **três estimadores de tom no relatório** — Krumhansl, **ciclo** (presença de I/IV/V, com a **mediante** decidindo o modo) e **cadência** (23 padrões em graus, peso na chegada) —, cada um com `margem`, mais a **fusão** ciclo × cadência com `consenso` e a **calibração** medida. A cifra salva e a tela usam o **fundido**.

**Os números que importam:** na verdade confirmada de **9 obras**, o ciclo deu **0,744**, a cadência **0,833**, o Krumhansl **0,633** (o pior — e era o que o app publicava) e a **fusão com desempate pela margem, 0,889 (8/9)**. A **mediante** dispara em **6 de 9** e acerta nas 6. O `Redemption` fecha em **`Dm`** de ponta a ponta (ciclo 0,975 e cadência 0,167, consenso).

**Os aprendizados:**

1. **Concordância não é acerto.** Trocar a referência de "outro método" para "verdade confirmada" mudou o ranking, e **um caso** trocou o líder (8 → 9 obras). Com 9 casos não se calibra peso: o ótimo dos pesos é um **platô** (0,889), mas a distribuição vai de 0,611 a 0,889 — o peso importa e a amostra não basta.
2. **A ordem do problema é: tom → modo → nome.** O `I/IV/V` **não** separa maior de menor quando o `IV` é maior (dórico) — `D` maior e `D` menor têm os mesmos `I/IV/V`. Quem separa é a **mediante** (`III` maior → menor; `iii` menor → maior).
3. **O `5` é resposta, não erro.** Metade do tempo harmônico não tem terça, e a melodia não a canta em 99% dos casos. Riff de quintas não define acorde (o dono) — o nome vem do **grau**; o modo, quando a mediante aparece.
4. **O teto é o dado de acorde.** O `Faz Chover` erra para `A` em qualquer método porque os acordes detectados são `A`-pesados; a terça ausente (`D5` em 47% do `Redemption`) é a mesma parede.
5. **A mistura modal é informação.** `B` e `Bb` convivem no `Redemption` (dórico × eólio), confirmados pelo chroma; forçar um modo **piora** a cadência.
6. **O `V` como tônica** (GAP aberto) é o único erro do 8/9, e a margem **não** o detecta — o `V` tem margem maior. A correção é recusar o `V` sem resolução e marcar **ambíguo**.
7. **Mecanismo vence prosa:** o teste da ponte agora **constrói** o `cdylib` quando a mtime está atrasada e declara o `CARGO_TARGET_DIR`; o **hook** de native assets pina o `target/` do workspace e acha a raiz **pelo conteúdo** (não pelo cwd). Os dois provados nos dois sentidos.

**O que continua aberto:** a **UI das duas leituras** (quando `consenso: false`), as **cifras antigas** a regenerar ("Gerar cifra da gravação"), o **GAP do `V` como tônica** e **mais verdade** (20–30 tons) para calibrar de fato. Registro em [PENDING](PENDING.md).

## 2026-12-03 · O vocabulário com a nona, o modo avançado e o editor de tom

**Entregue:** o item 3 da ADR-0030 (`Nona`/`MenorNona`/`SeteNona`, com `C9` = C E G D e `C7(9)` = C E G Bb D), o **modo avançado** da importação (grau romano e marca de empréstimo por acorde) e o **editor de tom** — mudar o tom preferido regera a cifra pela análise, com raiz **e baixo da barra** transpostos. As cifras antigas (sem graus) são transpostas por **intervalo**, e a ficha da obra atravessa a regeração.

**Os aprendizados:**

1. **Template mais rico rouba voto.** A nona (4 notas) vencia a tríade quando o 2º grau era nota de passagem — o `Redemption` virava `C`. A penalidade de **0,9** só decide o empate técnico, e o teste novo (`a_nona_nao_rouba_a_triade_de_um_grau_de_passagem`) foi provado nos dois sentidos: com 0,6 no 2º grau ele reprova sem a penalidade.
2. **O rótulo derivado mente se o dado não muda junto.** Trocar só o `{key}` deixava acordes em outro tom. O invariante é a **distância acorde ↔ tom** (`distancias_ao_tom`), e a edição é atômica. O teste sintético passou; a **obra real** mostrou o defeito — ver item 3.
3. **A projeção apaga o que não conhece.** `cifra_de_acordes` não escreve artista/álbum/ano/faixa; a regeração teria apagado a ficha. Agora mescla de volta, e o teste confere a ficha, não só a cifra.
4. **O conjunto de teste também tem classes.** As 7 análises reais eram **anteriores** aos graus (0 de 7); o fixture era 100% novo. A forma antiga do dado é classe obrigatória no fixture.
5. **O defeito pode ser do uso, não do motor.** `Gb` +3 = `Bbb` é correto em partitura e ilegível numa cifra; o primeiro fix (limite global de um acidente) quebrou o round-trip legítimo de `F##dim`. O conserto certo foi na **borda de saída** (classe canônica), e o motor ficou como está.
6. **A formatação em massa é uma edição destrutiva.** `dart format` num arquivo que o projeto não formata transformou 10 linhas em **390**; revertido. Diff mecânico não vai no mesmo commit do semântico.

**Mecanismos:** dois testes novos (a nona × tríade; a distância acorde ↔ tom como invariante) provados no sentido negativo; a skill nova `dado-derivado-e-regeneracao` e as atualizações de `conjunto-de-teste-de-fora` (classes do fixture), `vies-de-plausibilidade` (formatação em massa) e `prosa-vira-gate` (o caso vizinho pode ser o motor).

**O que continua aberto:** a **extensão por evidência** (micro-acordes do modo avançado, limitados pela terça em 25–27% do tempo), as **cifras antigas** a regenerar ("Gerar cifra da gravação"), o **GAP do `V` como tônica** e **mais verdade** para calibrar. Registro em [PENDING](PENDING.md).

## 2026-12-03 · Extensão por evidência — o que o mix separa e o que não separa

**Entregue:** o item 6 da ADR-0030. Cada extensão (6ª/7ª/9ª/11ª) carrega a
**sustentação** no trecho (fração dos quadros em que a classe está presente,
referência = média das três mais fortes); o **simplificado** cai para a tríade
quando a extensão não sustenta, e o **avançado** mantém o nome completo, com o
`+9` colorido pela evidência, o **micro-acorde** em outra cor e a legenda. `7(9)`
cai em partes: a sétima e a nona sobrevivem por si. `sus4`/`sus2`/`dim`/`5` não se
simplificam.

**Medido no *Tudo é Teu* (tom G, consenso):** o limiar 0,50 derruba **4** trechos
(7ª em 0,28–0,44) e **mantém** o `Gmaj7` de 28,8 s (0,55) — o caso que o dono
ouve `G`. O `Gmaj7` de 89,0 s (0,42) e o de 225,4 s (0,44) caem; o `Cmaj7` de
179,7 s (0,52) e os `Bm7` (0,56/0,65) ficam. **As distribuições se sobrepõem** —
não há limiar que separe o arranjo da tétrade.

**Os aprendizados:**

1. **O croma do mix não separa camada.** O `F#` da guitarra sustenta 0,55 e a
   melodia não o canta (0–8%): o ornamento está no acompanhamento, e só stems ou
   conjunto rotulado separam. O GAP fica aberto com os números; o avançado
   publica a sustentação para o músico discordar com informação.
2. **Micro-acorde é mais que "curto".** A primeira regra marcou **todo** flicker
   `G5↔G` como micro e quebrou a fixture dourada; o que separa é **raiz
   diferente** e ser **mais curto que os dois vizinhos**. No *Tudo é Teu*: 9 de
   114 — o flicker de terça continua absorvido.
3. **A evidência muda com a segmentação.** O absorver de trechos curtos desloca
   a janela da sustentação (o `Cmaj7` foi 0,93 numa rodada e 0,52 noutra); o
   número não é propriedade só do áudio — é do **trecho**. Por isso o limiar é
   declarado, não calibrado.
4. **O `acorde` do relatório passou a ser o simplificado** e o avançado ganhou
   campo próprio; a cifra simplificada **filtra o micro**, o avançado o mostra.

**Mecanismos:** cinco testes de núcleo (sustentação, sobrevivência, baixo,
`7(9)` em partes, micro) e o widget do modo avançado com `B7`/`+7`/micro/legenda.
`mir_engine` **183**, 22 suítes, `flutter test` **192**, clippy e analyze limpos.

**O que continua aberto:** o GAP da camada ([extensão por camada](gaps/2026-12-03-extensao-por-camada.md)),
o **micro** com as condições de batida/onset da ADR, a **cifra avançada no
Estudo** (hoje o modo avançado é a lista da análise), a extensão **11/13** no
vocabulário, o `V` como tônica e a verdade maior.

## 2026-12-03 · O baixo não é confiável — o motor não está pronto para a inversão

**O veredito do dono:** *"o motor não está pronto. A separação de ondas e timbres
não está correta."* A medição confirma: no *Tudo é Teu*, o contrabaixo isolado
(`htdemucs_6s`) tem o **ataque do bumbo** (A3, confiança 0,17; 40 Hz), o **B2
(125/120 Hz)** que o mix mostra é a **guitarra** (B2, 0,62), e o baixo firme é
**G1** (0,60–0,75). No mix, o `baixo::extrair` lê **G3 (0,38)** — a guitarra.

**O mesmo viés, duas vezes:** o `Bm7` pegou B–D–F# e esqueceu o **G** (a raiz);
o `G/B` pegou o B da **guitarra** e o pôs no baixo. O baixo é **G**. A notação
pela fundamental e pelo baixo é **`G`**; `G/B` só valeria com o contrabaixo em B.

**O que fica bloqueado:** os critérios 1/3/4/5 da ADR-0030 (o `Bm7`/`G/B`, as
quatro vozes de `C9`, o `sus4`/`5`) — a inversão não entra como entrega até a
separação do baixo ser validada. **O que fica provisório:** a extensão por
evidência — o simplificado que derruba a 7ª usa o croma do **mix**; o avançado
(que publica a sustentação) é a parte honesta.

**O próximo passo é a separação, não a nomeação:** isolar o baixo do bumbo
(porta por onset) e da guitarra, ou um estimador de baixo no mix robusto ao
bumbo; validar contra a **linha de baixo de referência** do dono. Até lá, o
produto **abstém** a inversão e não afirma a raiz pelo baixo.

Registro em [GAP](gaps/2026-12-02-stems-nao-isolam-instrumento.md#medição-de-2026-12-03--o-baixo-e-a-inversão-bm7gb).

## 2026-12-04 · A linha do baixo: o gate funciona, o detector ainda fragmenta

**Entregue:** a banda **30–400 Hz** (B0 do 5 cordas ao G4), o **`Timbre`** por
quadro (h2/h3/centroide), a **`linha_baixo`** no relatório (as notas, não o
trecho) e o **gate** de timbre (HNR, centroide, h2/h3, h3−h2, sustentação).

**Medido no `so_bass` (a verdade):** **257 notas**, cobrindo **40,7 s de 178,5 s**
(23%); duração mediana **0,14 s**; **21,2%** de classe (17,6% com a oitava). O
gate passa os fragmentos; a confiança (HNR) mediana 0,42, no limite do 0,40.

**O aprendizado:** o gate **não** é o gargalo. A nota por quadro oscila porque a
janela de 4096 a 44,1 kHz dá **10,77 Hz/bin** e um semitom do baixo em 49 Hz tem
**2,9 Hz** — a resolução do grave é o teto. O próximo é a **janela/análise do
grave** + o **tracking** + a fusão de notas curtas, e recalibrar o gate no Rust
contra o `so_bass`; a inversão vem depois da linha. Registro em
[PENDING](PENDING.md).

## 2026-12-04 · A separação não reconstitui o original — e sai do estudo

O dono ouviu as stems de *Eu Sou Livre* e foi direto: *"não dá pra estudar com
estas stems atuais… em nenhuma música"*; *"pior que o Moises"*. Pediu o teste que
fecha a questão: **somar os seis stems e comparar com o original**.

**Medido** (`tools/bench/reconstrucao_stems.py`): a soma tem correlação
**−0,003** com o original, erro RMS **135%**, lag **−1,1 s**, a **cauda de 60 s**
fica fora (738,3 × 678,4 s), o `drums` **clipando** e o `piano` **mudo**. Veredito
**inconsistente**: a separação não é uma decomposição do mix.

**Decisão:** a separação **não é o caminho do estudo**; o Estudo toca só a
gravação (2026-12-02, confirmado); o **gate de reconstrução** bloqueia qualquer
stem que não some o original; a inversão do baixo segue bloqueada.

**O insight do dono:** em vez de **separar** (mutar as fontes), **enfatizar por
ganho** — o alvo em 1, os outros atenuados (α), a fase e a soma do mix
preservadas. É o "normalize para baixo de tudo, menos o alvo" — o que o Moises
parece fazer quando funciona, e o que a separação dura não faz.

**O próximo:** o **baixo/timbre no mix** (o `so_bass` como verdade, o gate
recalibrado, a linha por quadro); o ganho por timbre vale para todos os
instrumentos. Registro em [PENDING](PENDING.md) e [GAP](gaps/2026-12-04-reconstrucao-dos-stems.md).


## 2026-12-04 · O ataque entra no motor e bate com a bancada na décima

A medição de timbre da noite deixou uma feature pronta para o núcleo: o **ataque**
(10% a 90% do pico). Ela separa o golpeado do sustentado — piano **6,7 ms**,
violão **9,3 ms**, metais **10,0 ms**, órgão **579,3 ms** — e, ao contrário do
vibrato, **vale para naipe**: o coro de 12 vozes deu 132 ms no ataque `straight`
contra 300–1048 ms no `glide`.

**Implementado:** `ataque::ataque_ms` (quadro de RMS **centrado com zero-padding**,
como o `librosa`; busca a partir do **primeiro** quadro que cruza 90% do pico, não
do pico global). **Provado** em sintéticos (`tau=20 ms` → 44 ms; `tau=100 ms` →
220 ms; sinal que já começa no pico → `None`) e no material real, onde o motor
reproduziu a bancada **na décima de milissegundo** (6,7 / 9,3 / 10,0 / 579,3 ms).

**Limite declarado:** abaixo de ~5 ms o ponto de 10% não existe na resolução do
quadro — o método mede a partir daí. **Validação:** 190 testes no núcleo e clippy
`-D warnings` limpos.

**O próximo:** usar o ataque no **gate do baixo** (medir a distribuição no
`so_bass`) e na **textura** do relatório — hoje a função existe e está provada,
mas ainda não alimenta uma decisão do motor.

## 2026-12-04 · A textura por trecho de acorde foi medida e reprovada

A hipótese era boa: medir o ataque no início de cada trecho de acorde e publicar
**golpeado × sustentado** no relatório. Foi implementada, medida e **derrubada
pelos próprios números**.

**O que apareceu:** com a régua do pico absoluto, **137 de 148** trechos do *Stop!*
não mediam (em mix contínuo o sinal não desce a 10% do pico). Com a régua relativa
(vale local → pico do trecho), tudo mede — e a **balada** (*Eu Sou Livre*, mediana
**12,7 ms**, 256 de 304 golpeados) sai **mais golpeada que o rock** (*Stop!*,
**34,7 ms**, 82 de 148), o contrário da afirmação que a feature fazia.

**Confirmado em 14 faixas:** a mediana vai de **13,3 ms** (*Eu Sou Livre*, 80 bpm)
a **47,0 ms** (*Vem Me Buscar*, 136 bpm) e **correlaciona com o BPM em 0,74** — o
número acompanha o tempo, não o instrumento. A régua fora do motor
(`tools/bench/medir_textura.py`) reproduz a do Rust (33,7 × 34,7 ms; 13,3 ×
12,7 ms), então a reprovação não é divergência de implementação.

**Decisão:** `textura.rs` e o campo do relatório **saem**; não fica número que não
mede o que diz medir. **Fica o ataque** (`ataque::ataque_ms`), provado na décima de
milissegundo contra o material de referência.

**O que falta para textura de peça:** um **segmentador de notas/eventos** — o início
de trecho de acorde do motor não coincide com ataque de nota. Registro em
[CHANGELOG](../CHANGELOG.md) e [PENDING](PENDING.md).

## 2026-12-04 · O gate do baixo rejeitava um baixo real

O `so_bass` do *Base2* e um **baixo solo** (Intro Naves Imperiais) permitiram
separar o que o gate barra. O gate exigia `h2 ≥ −12`, `h3 ≥ −12` e `h3−h2 ≥ −2`
(dB) — e no solo, que é baixo legítimo, o **h2 é −14,2 dB** e o **h3−h2 é
−11,5 dB**: **0 notas em 68 s**.

**Correção:** os três cortes de envelope harmônico saem; ficam **HNR**, o
**centroide** (≤900 Hz) e a **sustentação** (≥0,50) — o que separa contaminação
sem depender do brilho do instrumento.

**Medido no `Base2`:** 257 notas / 40,7 s / 98,7% de precisão → **458 / 71,5 s /
96,3%** (acerto global ~11,2% → **~19,3%**). No solo: **0 → 6 notas**. **Testada e
reprovada** a corrida por classe de altura (399 / 68,7 s / 95,8%) — não entrou.
Medidor: `tools/bench/linha_contra_pyin.py`.

## 2026-12-04 · A linha do baixo: três defeitos medidos com baixo de verdade

Com 16 tomadas controladas (4 patches do SampleTank × C1/C2/C3/C4) e o `so_bass`,
a linha do baixo mostrou três defeitos — e o gate, um quarto:

1. **Centroide no espectro inteiro**: um C2 limpo dava **2533 Hz** (o ataque é
   largo) e estourava o corte de 900. Agora é medido **na banda 30–400 Hz** (o
   mesmo C2 dá ~250).
2. **A nota não terminava**: o run levava a cauda até o silêncio e a sustentação
   caía a **0,10–0,11**. Agora a nota acaba quando a energia cai a 10% do pico.
3. **A sustentação media decaimento**: um baixo pinçado decai a 14% em 1,4 s e era
   rejeitado. Saiu do gate; ficam HNR e centroide.

**Medido:** `so_bass` **548 / 83,7 s / 96,1%** → **590 / 91,2 s (25,6%) / 95,5%**
(acerto global **22,6% → 24,4%**); no mix a pureza cai de 56% para 53% (declarado).
Nas 16 tomadas: **11/16** de classe certa — C1 nunca (32,7 Hz em ~2,8 bins, o
detector lê C2).

## 2026-12-04 · A tolerância do baixo é de um bin

A cromática C1→C3 (50 notas, duas tomadas) mostrou duas causas do grave perdido:
a tolerância fixa de **0,5 semitom** era mais fina que o bin (11,7 Hz = 1,3 semitom
a 65 Hz), rejeitando harmônicos reais; e o **HNR contava só 4 harmônicos** — num
C1 o 4º está em 131 Hz e o resto da banda ficava fora (**0,37**, barrado).

**Correção:** tolerância de **0,35 bin** em semitons, por harmônico; o HNR conta
**todos** os harmônicos que cabem na banda.

**Medido:** cromática **15 → 21/25** (Fuzz) e **22 → 23/25** (Amp); `so_bass`
**590 / 91,2 s / 95,5%** → **717 / 115,0 s (32,2%) / 95,0%** (global 24,4% →
**30,6%**). **Reprovada** a janela de 16384 para o grave: **2 notas / 0,4 s** no
`so_bass` — borra as notas de 0,14 s. Resta o C1–E1, esporádico.

## 2026-12-04 · O grave do baixo pela autocorrelação

Na janela de 4096 a 48 kHz o bin tem 11,7 Hz e **B0/C1 ficam a 0,15 bin** — a
FFT não separa. A janela de 16384 resolveria e foi **reprovada** (borra as notas
de 0,14 s da música real: 2 notas / 0,4 s). A saída foi outro estimador no tempo:
**autocorrelação** com interpolação parabólica, só nos quadros até C2, com snap
apenas quando o desvio é menor que meio semitom.

**Medido:** +13 a +19 cents no C1 real; cromática **22/25** (Fuzz) e **23/25**
(Amp) — eram 15 e 22; `so_bass` **720 notas / 123,4 s (34,6%) / 96,5%** (global
30,6% → **33,4%**), a 6,7 s por arquivo de 393 s.

## 2026-12-04 · C#1–E1: fechar a cromática custa a música real

A autocorrelação de **85 ms** erra uma oitava em D1/D#1/E1; com **170 ms** o erro
cai a ≤10 cents. Implementada com limite até A2 (a FFT lia D#1 como D#2), a
cromática foi a **25/25** nas duas tomadas — e o `so_bass` caiu de **720 / 34,6% /
96,5%** para **719 / 32,3% / 94,9%** (global 33,4% → 30,6%). Estabilidade e snap
de oitava não recuperaram (94,0–94,9%).

**Causa:** 170 ms misturam notas; as do baixo real têm mediana de **0,14 s**.
**Decisão:** fica 85 ms e limite C2. O caminho é **janela adaptativa pelo tamanho
da nota** (ou YIN), não parâmetro global.

## 2026-12-04 · Janela adaptativa no grave

A janela fixa de 170 ms fechava a cromática e custava 2,8 pontos na música real
(mistura notas de 0,14 s). A solução foi escolher a janela **pela nota**: o
`extrair` guarda a estimativa longa por quadro (até A2) e a `linha()` a usa só
quando a corrida dura **≥0,25 s**, aceitando apenas o que cai no grave (≤C2) e é a
mesma nota ou uma oitava abaixo. O gate julga a nota corrigida com **as features
dela** — sem isso a nota certa era rejeitada.

**Medido:** cromática **22 → 25/25** (Fuzz) e **23 → 24/25** (Amp); `so_bass`
**720 / 34,6% / 96,5%** → **725 / 34,8% / 96,7%** (global 33,4% → 33,7%), a 8,4 s
por arquivo. Falta D#1 no Amp.

## 2026-12-04 · O HNR do baixo com um bin de folga

A tolerância da soma harmônica (0,35 bin, a do detector) era apertada no grave: um
Eb2 limpo dava HNR **0,36** e era rejeitado. Como o HNR não escolhe nota — mede a
fração de energia na série harmônica —, a folga pode ser de **1 bin**.

**Medido:** `so_bass` **725 / 34,8% / 96,7%** → **848 / 38,4% / 95,7%** (global
33,7% → **36,7%**). Cromática **25/25** e **24/25**; o D#1 que resta tem a
fundamental em **35,2 Hz** (bin 3) e HNR 0,33 — abstenção por resolução.

## 2026-12-04 · D#1: a oitava alterna e o gate soma séries diferentes

O D#1 do Amp fica sem nota. Medido: os picos são **35,2 · 82 · 117,2 · 152,3 ·
199,2** (série de **Eb1**, fundamental fraca) e o detector alterna **27 ↔ 39** por
quadro; a corrida de MIDI exato não forma (maior: 0,02 s).

**Desempate por cobertura harmônica** escolhe 27 corretamente (0,47 × 0,25) mas a
corrida segue quebrando (`so_bass` 843/38,5%/95,6%). **Corrida por classe no
grave** junta 27 e 39, mas o gate mede o HNR com a série de cada quadro (mediana
**0,36**) e rejeita (839/39,0%/95,6%).

**Fica o estado anterior** (848/38,4%/95,7%; cromática 25/25 e 24/25). O caminho é
o gate julgar a série da **nota da corrida** — exige o espectro dentro da `linha`
—, não um limiar.

## 2026-12-04 · D#1: o gate julga a nota da corrida

O D#1 do Amp ficava sem nota porque o detector alterna 27 ↔ 39 (mesma classe) e o
gate media o HNR com a série de cada quadro (0,36). **Correção em duas peças:** a
`linha()` recebe o espectro e o gate calcula tonalidade/timbre para a **nota da
corrida**; no grave (≤A2) a corrida é por **classe** e a nota é a mais frequente.

**Medido:** cromática **25/25 × 25/25** (D#1 = `Eb1`, 1,49 s, 0,47); `so_bass`
**848 / 38,4% / 95,7%** → **844 / 38,8% / 95,7%** (global 36,7% → **37,1%**), 8,5 s
por arquivo. Teste novo com as amplitudes medidas do take.

## 2026-12-04 · A linha do baixo chega à tela

O motor produzia a linha desde hoje (`linha_baixo`), mas o resumo da ponte só
levava o baixo por trecho de acorde e o `BassChart` (F3.4) estava sem uso.

**Entregue:** `NotaLinhaBaixo` no resumo da ponte, bindings regenerados, e o
cartão da análise mostra **"linha do baixo"** com o resumo das notas (`E2 · G2`)
e o **gráfico na pauta de fá** com a duração de cada nota. Texto nos três ARBs.
**Validação:** `flutter analyze` limpo, **193 testes Flutter** (widget novo com
duas notas), **238 Rust**, clippy limpo.

## 2026-12-04 · Textura por evento: medida e reprovada

A segunda tentativa (evento = subida de energia, `tools/bench/textura_eventos.py`)
reduziu a correlação com o BPM de 0,74 para 0,36 nas 14 faixas. Mas **não
reproduz a referência de ataque**: piano 6,7 ms → **180**, violão 9,3 → **72,6**,
metal 10–12 → **17,4**, órgão 579 → **256,9**, pad 140–385 → **264,1**.

**Causa:** a subida de energia não é o ataque da nota — o pico pode cair na
cauda/reverb, e a suavização que evita a ondulação do RMS infla os ataques
rápidos. **Decisão:** textura não entra no relatório; exige um **segmentador de
notas/eventos** de verdade.

## 2026-12-04 · Textura ancorada na linha do baixo: falta o alvo

Ancorar o evento em **começos de nota do baixo** (a linha do motor) foi medido de
duas formas: ataque 10–90% do mix (só **1–15** notas medem, mix contínuo) e
**inclinação** (mede tudo: 877–1737 dB/s, correlação −0,44 com BPM, mas a faixa
mais íngreme é uma balada e a mais suave um rock).

**O bloqueio é anterior ao método:** não há **alvo** de textura de peça. Quatro
definições já foram medidas e nenhuma pode ser aprovada porque não há conjunto
rotulado. **Próximo:** o dono rotular ~10 faixas por textura — ou a textura fica
fora do produto.

## 2026-12-04 · Textura é eixo, e a fração percussiva mede

O dono rotulou as 14 faixas e o próprio ato de rotular derrubou o desenho de
"classe": *"blues muitas vezes não tem como ser só um rótulo"*. Textura é **eixo**
(G ↔ S), com peças nos dois lados.

A medida que funcionou: **energia percussiva ÷ (percussiva + harmônica)** pelo
HPSS. Contra a escala do dono (G=2 · A=1 · S=0): **Pearson 0,88 · Spearman 0,95**
(n=14); S abaixo de 18%, G acima de 28%, A no meio. As quatro tentativas
anteriores mediam **evento**; esta mede **regime** — e é o que o rótulo descreve.

[Insight](insights/2026-12-04-textura-e-eixo-nao-classe.md). Próximo: publicar a
fração **por trecho** (a peça que muda de textura) e levá-la à tela.

## 2026-12-04 · Textura por trecho no relatório

A fração percussiva — validada pelos rótulos do dono (Spearman 0,95) — entra no
relatório **por trecho** (`G`/`A`/`S` com os cortes medidos). É o que mostra a peça
que muda de textura: *Eu Sou Livre* 4 G · 33 A · 2 S; *Abraça-me* 48 S de 51.

**Validado contra a bancada** nas 14 faixas: **Pearson 0,952**, erro médio **2,2
pp**. Custo 8,5 → 13,2 s (HPSS duas vezes; otimização pendente).

## 2026-12-04 · A inversão validada de ouvido

Doze barras do motor, julgadas pelo dono em três coisas separadas. **O baixo acertou
11/12 (92%)**; a barra inteira, 7/12 (8/12 com a ambígua). Os erros são **de
acorde** (`D/A` que é `Am`, `Gbm/Db` que não é `F#m`), **de baixo do arranjo**
(`C/G` a 2:12 — o `G` 2,5 dB abaixo do `C3`) e **de escala** (`E7/D`).

A dúvida `Em/G` × `G6` foi medida: o croma tem **D 0,47** — `G6` é legítimo, e a
barra esconde a nota. **Próximo:** dominância do baixo no grave e extensão provada
pelo croma; o acorde continua no GAP do croma.

## 2026-12-04 · A escala do tom manda na grafia

A pedido do dono (*"B/F# e não B/Gb"*), a cifra passou a escrever a **armadura** do
tom: `Grafia { tom, menor }` com as 12 escalas maiores, aplicada na fundamental e
na barra. Fora da escala, mantém os bemóis.

**Medido:** *Ressuscita* (Bm) `A/Db → A/C#`, `Gbm/Db → F#m/C#`, `D/Gb → D/F#`;
*Eu Sou Livre* (C) inalterado. **Regressão nas 14: 0 tons, 0 contagens, 0 barras
mudadas.** Fronteira: tom de Gb escreve `Cb` (correto pela armadura, impraticável)
— primeiro cliente da preferência de acidentes.

## 2026-12-05 · A cifra não grava `Cb`

Na partitura o 4º grau de Gb é `Cb`; na cifra o músico lê `Bmaj7` (dono +
literatura). A análise guarda a grafia teórica, a **cifra exibe a prática**:
`Grafia.pratica` normaliza `Cb→B`, `Fb→E`, `E#→F`, `B#→C` e os dobrados, sem
mexer no resto do tom.

**Medido:** *Vem Me Buscar* (Gb) `Cbmaj7 → Bmaj7`; **regressão nas 14: 0 tons, 0
contagens, 0 barras**. Teste novo. **Aberto:** preferência de acidentes para as
notas fora da escala.

## 2026-12-06 · A textura por trecho na tela

A fração percussiva por seção (validada com Spearman 0,95 pelos rótulos do dono)
passou a aparecer no cartão da análise: um chip por trecho com tempo, rótulo
G/A/S e percentual. Texto nos três ARBs, teste de widget novo.

**Validação:** `flutter analyze` limpo, **194 testes Flutter**, **195 + 88 Rust**,
clippy e `verificar_l10n` limpos.

## 2026-12-06 · Preferência de acidentes

Dentro da escala a armadura manda (entregue antes); **fora** dela a escrita virou
**escolha do usuário** (`bemóis` × `sustenidos`), com padrão bemóis. Cadeia
completa: `Acidentes`/`Grafia` no motor, `Opts`, funções novas na ponte (as antigas
delegam em bemóis), tela de Ajustes e `ajustes.json` preservando as outras chaves.

**Validação:** 195 Rust, 198 Flutter, clippy, `verificar_l10n` e `check_arb` limpos.

## 2026-12-06 · ADR-0019 emendada e aceita: identidade fora do produto

Com o material medido (violão real, guitarra limpa, guitarra com pedaleira,
sampler), a emenda da ADR-0019 foi **aceita pelo dono**: o expoente centroide × f0
separa **natural × processado** (0,85–0,86 × 0,18/0,01) e **não** instrumento; a
regra de produto é **abster** em violão × guitarra limpa e informar **"guitarra
elétrica com efeito"** na processada. A identidade continua **fora do produto — por
falta de feature, não de material**; o critério que mudaria a decisão está
declarado na ADR (separar o par limpo com margem, ≥3 notas, ≥2 gravações).

## 2026-12-06 · O clique e o BPM que manda no play

O Estudo ganhou **andamento**: o BPM nasce com o detectado e o play segue o
pedido (`velocidade = pedido / detectado`, 0,5–2,0×, com trava de tom); `−`/`+`,
`÷2`, `×2` e o **clique**. O clique é agendado por um relógio de 5 ms que
interpola a posição de mídia e conta a batida com o BPM detectado.

**Provas:** 4 testes do `Metronomo`, testes de tela do BPM e do clique, **204
Flutter**, analyze/l10n/ARB limpos. **Limite:** a latência de áudio do clique não
foi medida aqui — validação pelo ouvido.

## 2026-12-06 · Auditoria de telas para a 0.1.0

Levantamento das telas existentes (12): Início, Biblioteca, Importação, Estudo,
Leitor de cifra, Dicionário, Palco/Projeção, Agenda, Ajustes, Uso, Transcrição e
Prévia. A **Biblioteca** era o buraco: núcleo do produto sem teste próprio. Ganhou
`listar` injetável e 4 testes de tela (lista, vazia, abre o leitor, ícone de
áudio); a persistência real continua no `bridge_test`. A **Prévia** (mock) saiu do
menu: ferramenta de desenvolvimento não entra na release. **207 testes Flutter**,
analyze limpo. Falta o smoke manual das 11 telas no app macOS e a versão 0.1.0.

## 2026-12-06 · Android: APK arm64 instalado e rodando

O build Android estava quebrado em dois elos: pin sem armv7 (Native Assets
aborta) e `ort-sys` sem binário armv7. A decisão ficou na emenda da ADR-0008 —
Android = **arm64 + x86_64**, build por `scripts/build-android-apk.sh` — com o
gate `tools/verificar_toolchain.py` (provado em 4 casos) no `ci-local` e no
`pre-push`. APK release de 45 MB instalado e aberto no **Motorola Edge 50 Neo**
(arm64-v8a). O repertório (67 MP3 + 263 M4A) foi copiado para o aparelho.

## 2026-12-06 · O separador pode baixar: release Android ganhou rede

O manifesto de release não declarava `INTERNET` — o download do peso do
separador (ADR-0027) existia, estava ligado à importação, e morria só no APK
instalado (o debug declara a permissão e escondia o defeito). A permissão entra
no manifesto principal e um teste lê o manifesto de produção. A emenda de ABIs
da ADR-0008 foi aceita (arm64 + x86_64) e o `build-android-apk.sh` corrigido
(`--project-dir` não existe no Flutter).

## 2026-12-06 · Modelo da transcrição selecionável (GAP fechado)

O seletor do Whisper passou a existir em qualquer estado, com `instalado` e `em
uso`; a escolha vive no `ajustes.json` (`modelo_whisper`) e é validada contra o
disco; dá para baixar outro modelo e remover o instalado (confirmação + guarda de
pasta); a transcrição recebe o **caminho do modelo em uso** e a tela diz qual
transcreveu. **215 testes Flutter**, analyze/l10n/ARB limpos. Escopo global
declarado (não por obra).

## 2026-12-06 · E2E com capturas no macOS — 5 defeitos corrigidos

`integration_test` no app real (acervo de verdade, núcleo pela ponte) capturou
**12 telas** e encontrou: letra da cifra **ilegível** (cor do fundo como cor do
texto), linha só de acordes virando **seção** (`[Bb][C][F]`), acordes com
`5/2/6` virando seção, **rótulos de máquina** na cifra (`introducao`) e cabeçalho
da Biblioteca truncado/errado. Todos corrigidos com testes; a fixture dourada da
cifra foi atualizada para o rótulo legível. **216 testes Flutter** e Rust
verdes. [Relatório](insights/2026-12-06-e2e-capturas-e-defeitos.md).

## 2026-12-06 · Guarda de memória: recusa do momento, não do aparelho

Num 8 GB com 2,49 GB livres, a mensagem dizia "este aparelho não consegue separar
localmente" — falso: o mesmo tipo de aparelho separa com 5,7 GB livres. A recusa
agora diz "memória insuficiente **agora**", com o número, e a tela ganhou
**"Verificar de novo"** (relê o diagnóstico sem reimportar). Teste Rust proíbe a
frase de incapacidade; teste de tela cobre as duas leituras.

## 2026-12-06 · Biblioteca em cartões no celular

No aparelho (411 dp) a tabela de 10 colunas truncava título e cabeçalhos. Abaixo
de 720 dp cada obra virou **cartão** (título, artista · BPM · tom, anexar, menu);
no desktop a tabela fica. Teste em 400×800. O build de release também ficou
repetível: limpa `merged_jni_libs` (duplicava `libapp.so`) e o
`GeneratedPluginRegistrant.java` (citava o `integration_test` do E2E). APK
instalado e aberto no Motorola. **Tonalidade prática:** o estimador nomeava
`Dbm` (só bemóis); agora usa a grafia do tom e diz `C#m`.

## 2026-12-06 · Leitura no celular: acordes, compasso, cópia e pauta

No aparelho, acordes adjacentes saíam colados (`Asus2Em`), o compasso ficava no
fim da tela, não havia cópia da letra para a transcrição e a pauta de fá do
baixo (G1/A1) virava duas linhas ilegíveis. Corrigidos: espaço entre acordes;
compasso junto da escolha do arquivo; **copiar letra** em um clique; pauta com
**8vb** (oitava deslocada até a mediana caber) e **toque abre a Partitura**
(placeholder honesto). **224 testes Flutter**. Em aberto: letra no tempo do canto
e precisão dos acordes.

## 2026-12-06 · A cifra gerada respeita a preferência de acidentes

`cifra_com_grade` reanalisava com `Opts::default()` e escrevia `Db5` num tom de
G mesmo com o usuário em sustenidos. A ponte recebe `acidentes` e usa a mesma
grafia da análise; binding regenerado. Obra já salva precisa ser regerada para
a grafia nova.

## 2026-12-06 · A letra cai no tempo do canto

O whisper passou a entregar **palavras com segundo** (`-ojf`), e a cifra usa
isso: `aderencia::alinhar_por_tempos` casa a letra com a transcrição, a linha
herda o tempo da primeira/última palavra e o trecho correspondente; sem par, o
alinhamento por energia permanece. **227 testes Flutter**, 88 da ponte, clippy.
Limite: a transcrição é desktop; no Android (texto colado) o fallback é a
energia. Próximo: alinhar à batida e medir nas gravações.

## 2026-12-07 · ADR-0031: o separador de vocal entra com portão, não por fé

Medido: o vocal do `htdemucs_6s` não serve para ASR (normalizado ou não); o mix
com `large-v3-turbo` FP16 entrega a letra em 2,6 s/30 s. A ADR-0031 propõe o
BS-RoFormer **se** vencer 3 gravações contra o mix, em ONNX, com licença e
memória medidas. O separador atual fica nos stems. A regra `Em7/G = G6` está em
teste; no clipe, o acorde é `Em` sem o D → `Em/G`.

## 2026-12-07 · ADR-0031 aceita

O dono aceitou a ADR-0031: o BS-RoFormer entra **se** vencer o portão medido (3
gravações, erro de palavra menor que o mix, ≥10% relativo, ONNX, licença e
memória); até lá, o mix + `large-v3-turbo` FP16 é o caminho da letra.

## 2026-12-07 · WER com a verdade das letras

Com as 11 letras em PDF, o WER real no trecho de 30 s: **BS 0,113** (sem
perder), **Mel 0,117** (perde em 2), **mix 0,134**, **ft 0,145**. O BS passaria
no portão, mas é o viperx sem licença; o **MIMO BS (MIT)** é o candidato
licenciado, e o **SCNet (MIT, 12,9 MB)** o próximo teste. 4 janelas
instrumentais não têm letra e o Whisper alucinou — falta gate vocal.

## 2026-12-07 · MIMO BS, SCNet e Qwen3-ASR medidos

O **MIMO BS Large (Sony, MIT)** fecha em **0,116** nas 9 faixas válidas — a 0,003
do BS sem licença, com licença. Roda em MPS a **50 s/30 s** (1140 s em CPU). O
**SCNet (MIT, 12,9 MB)** faz **4,7 s/30 s** e **0,138**; é o único que não falha
na 14, então é o candidato da feature “só voz”. O **Qwen3-ASR-1.7B** (0,250) e o
**0.6B** (0,393) perdem do Whisper large (0,107) no trecho cantado — não entram.

## 2026-12-08 · MIMO small2: opção condicionada ao desempenho

A curva nas 9 faixas mostrou que o **small com 2 iterações** empata com o large
3 (0,114 × 0,116) e custa 1/4,5. No ONNX CPU do app: **22,7 s/30 s**, 68 MB,
paridade 0,99977 e WER 0,071 na 15. **Desktop passa** no portão ≤1×; **mobile
não medido**; CoreML EP travou >30 min e int8 ficou mais lento. O large está
fora; o BS continua fora (sem licença). O import de vocal isolado ficou
registrado como insight, não decisão.

## 2026-12-08 · MIMO small2: qualidade de BS, custo alto; fora do R1

O small2 tem WER 0,114 (PyTorch) / 0,136 (ONNX, 13 na borda), empatando com o
large3 e a uma palavra do BS, mas custa **22,7 s/30 s** e **3,7 GiB** no ONNX
CPU, contra **4,2 s/2,5 GiB** do SCNet. CoreML EP travou >30 min, int8 ficou
mais lento e a borda final é instável. O portão **não fecha para o R1**
(Android/iOS/Web); o MIMO fica como candidato pós-R1/desktop. R1: SCNet em “só
voz” e mix na transcrição. O large está fora; o BS segue fora (sem licença).

## 2026-12-08 · MIMO desktop-only; borda corrigida

O dono decidiu MIMO **desktop-only** (mobile fora; R1 segue SCNet + mix). A
borda final foi corrigida com o último chunk em **N − 2,3 s** e cross-fade
bartlett oficial: nas 9, **0,114 (29/254)**, paridade com o PyTorch; a 13 sai de
0,267 para 0,067, sem perder 12/15. Custo desktop: 22,7 s/30 s e 3,7 GiB; o
large fica como fallback (155 s/9,4 GiB). Hospedagem do ONNX depois da R1.

## 2026-12-08 · Correção: 27,7 s é ponto, não regra

O offset de 27,7 s foi escolhido nas mesmas 9 faixas e varia por música. As 9
são amostra de conveniência: WER 0,114 ± 0,06 (IC95), sd 0,078; BS 0,112 ×
MIMO 0,116 × Mel 0,117 é ruído. A verdade das caudas: a 12 termina em “eu não
quero ir” e a 13 em “mim”; os “Jesus!”/“Quanto” são inserções no instrumental.
O 27,7 reduz a alucinação da 13 de 4 para 1, mas não recupera a letra. O fix é
o gate/trim vocal; a seleção por p_min é fallback. O MIMO desktop se sustenta
no custo/licença, não no WER.

## 2026-12-08 · Teste cego do “só voz”

O dono ouviu 3 trechos × 5 candidatas às cegas: **Mel 1,33 · MIMO 1,67 · ft
3,67 · mix 4,00 · SCNet 4,33**. “Prefiro o instrumental de fundo a um ruído
distorcido” explica o SCNet em último. O WER não previu. Proposta: SCNet fora
do default (preview/gate); Mel/MIMO qualidade desktop; R1 no mix + ft; “só voz”
de qualidade pós-R1. Decisão do dono pendente.

## 2026-12-08 · Revisão confirmada; gate no ft; idioma por p_min

O dono confirmou: SCNet fora do default (preview/gate); Mel/MIMO qualidade
desktop; R1 no mix + ft; UI com “original”. O gate da 03 funciona no ft já
instalado. No idioma, o auto/en piora a 08 e melhora a 11; o p_min escolhe por
música (08→pt, 11→en) com duas passadas de ASR.

## 2026-12-08 · Transcrição escolhe o idioma pelo p_min

`transcreverComWhisper` roda pt/en/es e escolhe pelo menor p do último
segmento (08→pt, 11→en). 7 testes do arquivo, 231 Flutter, analyze limpo.

## 2026-12-08 · Gate de presença vocal no app

`gate_vocal.dart` (Dart) usa o `mixarStems` + o vocal do ft instalado: a razão
vocal/mix rejeita a 03 e a tela avisa “Instrumental”, sem ASR. 5 testes unit +
1 de widget; 237 Flutter; ci-local verde.

## 2026-12-08 · Acorde por sílaba e o renderer

A medição mostrou os acordes dentro da palavra (a 13: 5 num subtoken; a 11/15:
frases com 10–11 ataques; linha até 271 chars). O `sheet` já posicionava na
sílaba; o `CifraRenderizada` quebrava os dois `Text` em pontos diferentes. Agora
não quebra e rola na horizontal; teste de widget novo.

## 2026-12-08 · Sessão: skills e o mapa dos aprendizados

A sessão fechou com: WER real (BS 0,112 · MIMO 0,114 · Mel 0,117 · mix 0,134 ·
SCNet 0,138 · ft 0,145; **0,114 ± 0,06**), teste cego (SCNet **último**), gate
vocal por razão (o ft basta), idioma por p_min, cifra na sílaba e renderer sem
quebra. Skills novas: `teste-cego-de-audio`, `gate-vocal-e-instrumental`,
`cifra-acorde-por-silaba`, `separador-onnx-em-rust`; `medicao-sem-autoengano`
atualizada. Mapa: [sessão](insights/2026-12-08-sessao-aprendizados.md).

## 2026-12-08 · Sílaba escrita × subtokens do ASR

Medido: 142/231 iguais, 89 diferentes (39%); “Quando” 1 subtoken × 2 sílabas;
“Parece” 1 × 3. Os subtokens são BPE, não sílabas. A grade escrita manda; a
sílaba cantada exigiria um alinhador próprio.

## 2026-12-08 · Spike do alinhador de sílaba

O Qwen3-ForcedAligner-0.6B alinha a sílaba (como palavra separada) e põe o
acorde na sílaba cantada (13: 16,02 em “quan”; 18,48 em “zão”), a 10–200 ms do
split. Custo 0,6B/desktop; veredito: viável, ganho fino, não integrar agora.

## 2026-12-08 · Separador de instrumentos: braço 1

SCNet 4 no MUSDB 7 s: drums 5,7–7,2 · bass 3,6–8,5 · other −1,2–5,0 · vocals
8,7–9,3. O vocal é o forte, o baixo é variável, o other é o fraco. O **Demucs 6** no mesmo teste saiu **inválido** (vocals 0,0002, guitar 0,0924, piano 0,0002; SDR −17 a −38): stem no lugar errado. **Paridade:** o app dá correlação 0 com a referência StemSplit (defeito de chunking/overlap-add); o mono explica o piano (0,0005 × 0,0365) e parte do other; drums/bass/vocals/guitar 0,88–0,97. Falta o SI-SDR e o conserto da paridade; as famílias seguem como pesquisa.

## 2026-12-08 · Estéreo no separador; paridade ainda 0

O motor passou a levar o estéreo ao separador (`ler_estereo`, `abrir_estereo`,
`preparar_audio`, `separar_para_diretorio_estereo`; ponte e CLI). A paridade com
a referência StemSplit segue 0 — o `stems_onnx` tem outro defeito de saída
(mapeamento/overlap-add). Próximo: isolar com 1 chunk.

## 2026-12-08 · Paridade do separador fechada (a causa era o layout da entrada)

O `stems_onnx` montava o segmento **intercalado** num tensor `[1,2,N]`, que é
planar: cada canal recebia metade de L e metade de R. Alimentando o mesmo buffer
em numpy a saída batia 1,0000 — modelo e extração estavam certos. Com
`montar_chunk` planar e teste de regressão, a paridade contra a referência
StemSplit dá **corr 1,0000** nos 6 stems e **SDR 58–77 dB** (30 s; 69–79 dB em
7,8 s). O Demucs 6 vira **régua válida** no MUSDB-HQ: drums 7,56 · bass 8,35 ·
vocals 9,33 SDR, e a soma other+guitar+piano 4,28 (o `other` sozinho, 0,27, é o
modelo de 6 stems distribuindo o material; guitarra/piano não têm ground truth).
Fica aberto o WER das 9 letras com o vocal do 6s corrigido — a ADR-0031 tinha
medido "vocal inutilizável" no caminho quebrado, e a re-checagem qualitativa em
4 clipes dá texto utilizável, empatando ou corrigindo o mix.

## 2026-12-08 · O vocal do 6-stem corrigido: escuta, auditoria e custo

Mesmo modelo (136 MB), pico de 2,64 GiB no host para 30 s — o fix do layout não
custa nada; no aparelho a ADR-0028 segue mandando (4,15 GiB de PSS, guarda de
4 GiB). Auditoria palavra a palavra nas 9 letras: a voz corrige 04 e 13, o mix
está certo em 08 e 15, e as outras 5 empatam. O texto deixou de ser lixo (antes
era stem trocado), mas não há ganho sistemático sobre o mix. O WER de 2026-12-07
não foi reproduzido — não se publica número; a escuta cega do par mix × voz é o
critério de "só voz" e está em `~/Music/kentron-6s/`.

## 2026-12-08 · Escuta cega: o 6-stem corrigido vence o mix em 6/6

Com o layout da entrada corrigido, a escuta refez a pergunta que a rodada de
2026-11-30 tinha respondido sobre material trocado: 6 trechos de 30 s em pares
A/B, nível equalizado, rótulos sorteados 3/3 e mapa só no servidor. O dono
escolheu o **vocal isolado em 6 de 6** (≈1,6% de chance por sorte), aceitando o
ruído da *Meus Passos* e o público da *Tudo é Teu* porque o 6-stem é o mais
barato dos candidatos. O "só voz" do R1 fica no modelo de 136 MB já no app; no
aparelho a ADR-0028 segue mandando (4,15 GiB de PSS, guarda de 4 GiB). Para o
texto a auditoria por palavra empata com o mix e o WER não foi refeito.

## 2026-12-08 · GAP dos stems: dois dos três sintomas eram software

O GAP de 2026-12-02 dizia "piano quase mudo, voz vazada no baixo, guitarra↔piano".
Corrigido o layout da entrada, o piano vai de −71,4 para −26,5 dB, o baixo deixa de
carregar a voz (bass × vocals 0,005) e os seis stems reconstroem o mix (19,89 dB no
*Tudo é Teu*, 24,47 dB no *Um Lugar*). Continua, como propriedade do modelo,
guitarra × piano 0,270 — identidade de instrumento (E-002), com abstenção na UI. O
mixer do Estudo deixa de estar bloqueado pelo bug. Comparar stems com o mix exige
alinhar: o decode do mp3 difere do ffmpeg por 23 ms (encoder delay não cortado;
correlação 1,0000 no mesmo lag).

## 2026-12-08 · WER do vocal corrigido e o papel dos timbres importados

O WER com o vocal do 6-stem corrigido empata com o mix (voz 0,166 × 0,162; voz
melhor em 2, mix em 1, 6 empates), medido com trecho **fixado como dado** e
validado contra a tabela de 2026-12-07 (4 de 9 exatos). Consequência: transcrever
o mix e oferecer o isolado para ouvir. Nos timbres importados, as features
espectrais colocam piano e violão no mesmo ponto (centroide 423 × 413 Hz) e não os
separam; o **envelope** separa (piano retém 0,83 em 100 ms, o violão 0,31).
Timbre define **identidade/abstenção** e serve de **supervisão** a um separador
multi-target — não separa o mix.

## 2026-12-08 · Envelope por nota mede a articulação, não o instrumento

O motor ganhou `identidade`: onset → pico → retenção em +100/+300 ms, com
abstenção, notas isoladas e classes de envelope (`Curto`, `Medio`, `Sustentado`,
`Percussivo`). Valida nas 5 amostras importadas e na bateria (28 de 39
percussivo). O experimento controlado no SampleTank (o mesmo piano) fecha a
questão: **legato → 12 de 13 `Medio`; staccato → 13 de 13 `Curto`** — o
decaimento mede a mão, não o instrumento. A escala real de violão cai `Medio` em
11 de 13. Nos stems não resolve (vazamento guitarra↔piano 0,27). O módulo fica
como gate de articulação; piano × violão exige transiente/inarmonicidade e piano
acústico. De passagem, `ler_estereo` passou a aceitar WAV extensible de 24 bits.

## 2026-12-08 · Transiente na mesma cadeia: piano × violão separa por 12–88×

Com as duas classes no mesmo microfone, sala e ganho (piano do SampleTank pelo
alto-falante, violão acústico direto), a flatness do ataque (0–20 ms) separa em
todos os registros comparáveis: piano ≤0,0022 × violão 0,0048–0,045 (C4 88×,
C3 12×). A feature sobrevive à separação nos stems (`piano` 0,0013 × `guitar`
0,0275), mas o vocal também cai do lado ruidoso (0,0078): mede ataque tonal ×
ruidoso, não "guitarra". Acorde não funciona (dedo 0,0918 × palheta 0,0686).
Falta piano acústico cru no mesmo mic para tirar o confundidor de produção.

## 2026-12-08 · Uso real: o piano acústico real fica na faixa da biblioteca

Sete gravações do dono. O primeiro veredito ("piano real e piano+violão
inutilizáveis") era **erro de método**: percentil de RMS não estima ruído em
música contínua. Pelo mínimo espectral, todas têm SNR 10,9–24,8 dB e são
usáveis. O **piano acústico real (alemão de cauda)** dá flatness do ataque **0,0017**, junto da
biblioteca (0,0001–0,0022): piano < violões (0,0043) < guitarra (0,0104) < órgão
(0,0210). Por nota há sobreposição; a decisão é pela mediana do stem, com
abstenção 0,0028–0,0035. Falta mais de um arquivo por classe.

## 2026-12-08 · Lote de 10: o violão de sampler não vira piano

Dez gravações do dono (baixadas em 2026-12-08). O violão **amostrado** dá 0,0030 — mantém o
ataque ruidoso do instrumento (0,0043 no real) e não herda a limpeza da
biblioteca (0,0001–0,0022 no piano); a hipótese "biblioteca × instrumento" cai.
Ele cai **na faixa de abstenção**, e o gate abdica. Ordem confirmada em arquivos
independentes (piano < violão < guitarra/voz ≪ mix), com margem piano × violão de
1,4×. Duas gravações muito tonais (0,0000) precisam de rótulo (provável
sintético/MIDI).

## 2026-12-08 · Os rótulos derrubam o gate do ataque

Com as classes rotuladas, a flatness do ataque se sobrepõe: guitarra 0,0001–0,0104,
violão 0,0001–0,0062, piano 0,0000–0,0022 — uma guitarra (reel novo) e um violão
dedo (`8 de nov`) dão 0,0001, na faixa do piano. A feature mede **ruído de
ataque** (técnica, processamento, captação), não instrumento; o gate está
retirado. Ficam a precondição e o material rotulado como supervisão para um
classificador, que exige mais arquivos por classe e validação por arquivo.

## 2026-12-08 · 2ª correção: o gate não está derrubado — a guitarra só aparece em mix

O reel novo tem backtrack, o `PTT` tem voz e o "Guitarras…" tem loop: toda a
evidência de guitarra é mix. Só com material solo, piano (0,0000–0,0022) × violão
(0,0030–0,0058) se separa por 1,4–2,6×. A sobreposição anterior comparava mix com
solo — erro de método. O gate está medido só para piano × violão e **indeterminado
para guitarra**; falta uma guitarra solo.

## 2026-12-08 · O violão de nylon quebra a separação

O `8 de nov` — violão real de nylon, dedo, solo — dá 0,0001, a faixa do piano. A
separação piano × violão vale para aço/eletrificado (0,0030–0,0058); nylon exige
abstenção. Um indício de nylon existe (pouca energia acima de 2 kHz: 0,0044 ×
0,036–0,165), mas o sampler cai no meio (0,0124) — não é detector validado.

## 2026-12-08 · Bend/vibrato: mão única, primeira medição inconclusiva

A ideia do dono é boa e imune a ruído — presença de bend/vibrato prova corda;
ausência não prova nada. Mas a primeira medição não fecha: `pyin` falha em
polifonia (nylon e guitarra ao vivo deram zero notas) e a resolução é de ~10
cents. Fica registrado o que valida: notas monofônicas com vibrato/bend e um
estimador de F0 fino.

## 2026-12-08 · Bend/vibrato: a excursão de altura separa por 2,5×

A terceira tentativa mede a **excursão de altura** por nota (p5–p95 em cents).
Guitarras 54–84 cents e violão nylon com solo 56, contra piano 22 (acústico
alemão e Berlin Grand) e violão de aço sem vibrato 6,4. É física, não produção;
o piano não é zero por batimento de uníssono. Por nota há sobreposição — a
decisão é pela mediana do arquivo/stem, com limiar proposto <35 teclado · >45
corda · 35–45 abster.

## 2026-12-08 · "Guitarra com efeito": 20× mais harmônicos no par controlado

Mesma Strat, mesmo guitarrista, limpa × OD+delay+reverb: o overdrive gera 20× mais
energia acima de 2 kHz (0,0004 → 0,0079) e a reverb estende a cauda em 30%. O
delay não foi pego pelo eco. A toma limpa é escuríssima, então parte da diferença
pode ser registro; falta o par na mesma frase com o pedal ligado/desligado.

## 2026-12-08 · Modelo de classes: 3 classes com regra medida

Decisão do dono confrontada com as medições: piano/nylon (1a), teclado sustentado
— órgão/pads (1b, separado do piano pelo **envelope**, não pelo ataque), corda
(2, guitarra limpa/violão de aço juntos por abstenção) e com efeito (3). A regra
usa modulação > 45 cents → corda (o nylon com vibrato acerta), retenção ≥ 0,70 →
1b, ataque > 0,0028 → corda; senão piano; fronteira 0,0022–0,0028 → abster. Gaps
aceitos: nylon base = piano; classe 2 fundida; classe 3 a confirmar; pads não
medidos.

## 2026-12-08 · Classe 3: efeito confirmado (5,2×), sem limiar absoluto

Clean × overdrive na mesma tomada: HF > 2 kHz 0,0318 → 0,1659 (5,2×), cauda não
separa. O efeito existe e é grande, mas não vira limiar absoluto — a toma
processada dos reels (0,0079) é mais escura que a limpa desta tomada (0,0318). O
rótulo exige contexto ou modelo treinado com pares.

## 2026-12-08 · Distorção: 17× dentro da tomada; comparação com overdrive inválida

Clean+reverb × distortion no mesmo take: HF > 2 kHz 0,0070 → 0,1192 (17×); a
distorção segura a nota (decaimento −0,5 × −2,3 dB em 300 ms). A reverb não se
mede pela cauda. **Correção:** a tomada tem dois guitarristas (mesmo modelo, Les
Paul Studio) e a outra tomada é outra guitarra/mão — "17× × 5,2×" não compara
overdrive × distorção; vale só dentro de cada tomada.

## 2026-12-08 · O rótulo falado erra: "distorção" medida é OD leve

No vídeo que nomeia os efeitos, o trecho dito "DISTORÇÃO" mede HF 0,057 — mais
escuro que o chorus (0,136) e que o overdrive medido (0,166). A orelha do dono
estava certa, o rótulo não. Lição: rótulo falado não é verdade de treino; o
material do E-002 tem de ser medido.

## 2026-12-08 · Overdrive × distorção não se separam; o fuzz sim

Mesma música/guitarra nos três efeitos: HF > 2 kHz overdrive 0,117 · distorção
0,108 (iguais — o apresentador diz que a linha é difusa) · fuzz 0,199 (~1,8×,
mais agudo). A classe 3 é uma classe só; o fuzz é o separável dentro dela.

## 2026-12-08 · A feature do efeito é o centroide, não o HF

Quatro pedais na mesma guitarra/mão/amp: HF não ordena o ganho (0,024–0,036);
centroide ordena (722 → 681 → 516 → 425 Hz, mais ganho = mais escuro). O HF era
a feature errada; o cue relativo da classe 3 é centroide + decaimento.

## 2026-12-08 · Vídeo pedagógico: confirma o conceito, não dá número

O vídeo de 11 min confirma a confusão de nomes (OD × distorção) e o eixo
vibrato (altura) × trêmulo (amplitude), mas a demo é polifônica e o F0 fino
degenera (360–480 cents = salto de nota). Não se publica medida dele.

## 2026-12-08 · Identidade no motor: a família acerta 8 de 8

A correção era a seleção de nota: o medidor agora usa notas isoladas (o pedal
inflava a retenção) e abdica com menos de 3. Nos arquivos de referência a família
acerta 8 de 8 — piano/órgão → classe 1, violões/guitarras/nylon → classe 2. Só o
sub-rótulo 1a × 1b é frágil (pedal), mas as duas são a classe 1. Falta o tempo de
ataque com janela limitada para separar 1a de 1b.

## 2026-12-08 · Estado consolidado do E-002 e a lição da seleção

O E-002 fica com o estado consolidado (3 classes, features, 8 de 8 na família,
gaps declarados). A lição da sessão virou regra de skill: **a seleção do material
faz o número** (a divergência Rust × Python era seleção, não feature) e **rótulo
de origem não é verdade de treino**.

## 2026-12-08 · 12 pesquisas triadas; três viram spike

As pesquisas do dono foram salvas e triadas. Três valem ação: LC-Beating (MIT,
batida/downbeat online para o compasso e o ao vivo), LSCoT-ASR (o padrão
estrutural do prompt, não o conteúdo) e MusicJudge (seis dimensões no teste
cego). As demais são fora de escopo ou referência futura. Nenhuma foi implantada
sem reproduzir no nosso material.

## 2026-12-08 · Listas recentes: ChainSep e M0TET mudam o mapa

A varredura das listas cs.SD/cs.MM (84 entradas) achou 8 relevantes; dois mudam o
mapa: ChainSep (separação iterativa por consulta de texto) para o gap das
famílias sem modelo aberto, e M0TET (multi-pitch com voicing) para
chords/melody. Right for the Wrong Reasons vira gate de avaliação do E-002
(atalhos de duração/silêncio/loudness).

## 2026-12-08 · Guia de cifras avançadas: o que falta é contrato de dados

O guia confirma o que já temos (acorde na sílaba, metadados, validação de
compasso) e nomeia o que falta: articulação do acorde (push/acento/let ring/
stop), energia/dinâmica/instrumentação por seção e JSON de linha do tempo. O
motor já mede os ingredientes; falta carregá-los na cifra.

## 2026-12-08 · Atalhos do E-002: loudness 0,995; a regra escapa

O teste de atalhos (RMS AUC 0,995, silêncio 0,974) mostrou que o dataset separa
mais por loudness/silêncio que pela flatness do ataque (0,815) — qualquer
classificador treinado nele aprenderia o atalho. A regra implementada escapa por
construção (features invariantes à escala/razão). Para treinar: normalizar e
validar por arquivo.

## 2026-12-08 · Spike do CLAPSep: carrega e separa; fraco no nosso material

Correção da primeira leitura: o checkpoint é LoRA + decoder, a base vem do CLAP e
os módulos de STFT/resampler são fixos — **o modelo carrega** (máscara média
0,177, desvio 0,167). No `Project 1`, porém, as saídas de organ e guitar ficam
próximas do mix (0,86–0,95) e entre si (0,81) — fora de distribuição. Próximo:
material in-domain ou o evaluation oficial.

## 2026-12-08 · CLAPSep com verdade controlada: não separa o nosso material

Órgão solo + guitarra solo misturados (20 s cada): a consulta organ devolve o
órgão (corr 0,81) mas não melhora o mix (0,862); a consulta guitar falha (devolve
o órgão; −15,4 dB). O modelo roda, mas não separa o nosso material (fora de
distribuição). O gap das famílias continua aberto.

## 2026-12-08 · Licenças do lote: nenhum modelo adotável

M0TET é NC nos pesos, LC-Beating não publica checkpoints, ChainSep não tem
licença; o único limpo (CLAPSep MIT + CLAP CC0) não separou o nosso material. O
lote entrega método e referência, não modelo.

## 2026-12-08 · Modelo próprio para as famílias: teto medido, piso negativo

Oráculo +15,6 dB (órgão+guitarra), +13,1 (piano+violão), +9,0 (órgão+piano);
Demucs 6s negativo (−7,9 e −2,0). Há espaço medido para modelo próprio
(sintético → ONNX), com validação em música real.

## 2026-12-09 · PoC do modelo próprio: aprende a gravação, não o instrumento

22 arquivos rotulados (17 confirmados, 5 sem instrumento confirmado) com
manifesto e calibração; o tempo de subida real é 0–1 ms e a cadeia de gravação
varia mais que o instrumento (mesmo piano: 584 × 1238 Hz). O PoC, depois de
corrigir quatro defeitos de medição, dá **+9,56 dB dentro de uma gravação**
(oráculo +13,15) e **~0 dB entre gravações**; `GroupNorm`, aumento por semitons e
máscara condicionada na classe não mudaram. O limite é o número de gravações, não
a arquitetura — o motor deve abster até haver mais material isolado.

## 2026-12-09 · Triagem por stems: o acervo é menor do que parecia

A escuta do dono mostrou que 4 dos 5 ambíguos são música inteira. A triagem de
todos os 22 arquivos pela fração de banda dos stems (mixes 53,8–82,8%, fontes
0,5–19,2%) achou duas correções: o "órgão Roland", único órgão do treino, é mix
(75,9%), e o "violão nylon" é suspeito (21,9%). O teste limpo de 2 classes com
validação em outra gravação dá **+11,80 dB no treino e −1,67 dB na validação**:
com alvo correto, o modelo decora a gravação e não transfere o instrumento.
Órgão sustentado não existe no acervo — o próximo passo é coleta, por classe.

## 2026-12-09 · Triagem de amostras e plano de coleta

A lição do PoC virou mecanismo: `tools/triagem_amostras.py` reprova mix como
fonte de treino pela fração de bateria+baixo+voz dos stems, com prova nos dois
sentidos no `ci-local` (que pegou um defeito real: RMS que lia só o canal
esquerdo). O plano de coleta define 6 gravações por instrumento, com registros e
captações variados, sem backtrack nem reverb, com rótulo pelo caminho; órgão
sustentado é a prioridade, porque não existe. O lote estará cumprido quando a
validação entre gravações passar de 0 dB.

## 2026-12-09 · Cifra: a articulação sobrevive à ida e volta

`ChordPlacement` ganhou `articulacao` (`Push`, `Acento`, `LetRing`), o writer
devolve a marca e a transposição a preserva — antes `^`, `>` e `<>` eram perdidos
em silêncio ao reabrir o arquivo. A cifra renderizada pelo app segue sem a marca,
porque é gerada da análise e não de ChordPro importado.

## 2026-12-09 · SampleTank: o órgão existe, e há um risco de licença

Confirmado que `orgao_C4.wav` é a nota de órgão do SampleTank (uma nota); as
demos são piano+guitarra e violão (esta aproveitável, 168 s), e o loop de órgão
da Apple não serve por licença. O plano de coleta ganhou o protocolo de render
(gap ≥ 0,5 s, sem reverb, velocity fixa, sustentação ≥ 3 s, seco × efeito). A
ressalva: biblioteca de samples em geral não autoriza treinar nem redistribuir,
então o SampleTank prova o método localmente; o modelo publicável exige gravação
própria ou dataset licenciado.

## 2026-12-09 · O teste que decide virou ferramenta

`scripts/medir-transferencia.py` reproduz o teste entre gravações com as quatro
decisões de método que tornaram o número honesto (split por arquivo, RMS,
magnitude, máscaras independentes) e usa o código de saída como critério do lote
(0 = transfere, 1 = não, 2 = não mediu). No material atual: treino +8,89 dB e
validação −4,37 dB.

## 2026-12-09 · A triagem tinha um falso aceite: mix de dois instrumentos

A correção do dono (o mp3 é violão + órgão, em pistas separadas) mostrou que a
fração de bateria+baixo+voz aprova um mix sem seção rítmica. O separador também
revelou que o órgão cai no stem "piano", porque o htdemucs_6s não tem classe de
órgão. A triagem passou a reprovar quando piano e guitarra dominam juntos
(≥ 25% cada), com prova nos dois sentidos.

## 2026-12-09 · Captura do SampleTank: método, material e o 1b que não fecha

Descobrimos como capturar (agregado BlackHole + caixas, laço provado) e entraram
três tomadas limpas: tonewheel 97 s, pad 195 s e sustentado 69 s. O tonewheel
sustenta quando a tecla fica presa (0,90), mas a subclasse 1b não é decidível:
órgão e pad atacam como teclado, e a retenção não separa órgão de piano com
pedal (0,90 × 0,94). O decaimento em 1–3 s é o candidato, ainda não medido de
forma confiável.

## 2026-12-09 · O primeiro lote destrava a transferência

Duas tomadas de órgão do SampleTank bastaram para o teste entre gravações virar
positivo nas duas dobras: +6,08 dB e +3,14 dB, contra −1,67 dB antes do lote. O
critério do plano de coleta está cumprido, com limites declarados: mesmo patch
nos dois lados do órgão, duas dobras e um par timbrísticamente distante.

## 2026-12-09 · O par próximo não transfere, e a abstenção fica confirmada

Violão × guitarra limpa: validação −1,68 dB (validação no arquivo suspeito) e
−3,97 dB (só fontes limpas), com treino em +11,67 e +14,66. O par distante
(órgão × piano) deu +6,08 e +3,14 com o mesmo procedimento. A dificuldade é a
distância de timbre, não o número de gravações — e a abstenção da regra passa a
ser confirmada por dois caminhos independentes: a regra e o separador.

## 2026-12-09 · Retenção em 1 s e 2 s: implementada, e o limite do material

O motor mede retenção em 1 s e 2 s (Option), com teste sintético que separa
sustentado de decaído. No material real a medida não vale: as notas estão a ~1 s
e o horizonte cai na nota seguinte (razões > 1 e zeros). A tomada que resolve
precisa de 3–4 s de silêncio depois de cada acorde — e é ela que decide o 1b.

## 2026-12-09 · Tremolo do tonewheel: onsets falsos bloqueiam o 1b

Com o padrão de gravação correto, a causa apareceu: o detector de onset dispara
nas subidas do tremolo do tonewheel, e os "onsets" caem no fim das notas. A nota
medida corretamente dá ret1s 0,89, mas o piano com pedal dá 0,78–0,88 — 1 s
também não separa. O 1b continua não decidível; faltam o degrau de energia no
onset ou uma feature de decaimento espectral.

## 2026-12-09 · Triagem recalibrada: voz, não banda

A soma de banda reprovava guitarra solo, porque o separador joga as cordas graves
no stem de baixo e o ataque no de bateria. A voz separa (mixes 17,2–51,3%,
fontes 0,0–3,2%) e virou o critério, com faixa de abstenção em 4–8% e a regra de
duo sem voz. `ig_Cktl3vngLJ6` voltou a fonte e as tomadas do Reaper passaram a
fonte.

## 2026-12-09 · Par próximo: +1,53 e −1,52, fronteira

Com 3 guitarras no treino (tomadas do Reaper de 6/12), o par violão × guitarra
deu +1,53 numa dobra e −1,52 na invertida. Mais gravações moveram o par de
claramente negativo para a fronteira, sem cruzar de forma confiável. O par
distante segue positivo nas duas dobras.

## 2026-12-09 · Strings sem tremolo, e o 1b é ataque, não horizonte

O *String Pad Key of C* do YouTube é fonte limpa (retenção 0,93, modulação 18
cents) e virou material de medição. O 1b não fecha porque a família usa um
caminho com janela de pico de 80 ms, e mesmo os horizontes longos não separam:
o pad infla e o piano com pedal segura. O que separa é o tempo de subida, que o
onset por fluxo não mede.

## 2026-12-09 · Fecho das medições: o bloqueio do 1b é o detector de onset

Nenhuma das sondas de feature separa órgão de piano com pedal de forma confiável
(centroide n=1, retenção 1–2 s empata, subida lenta não pega o órgão). O bloqueio
é o detector de onset: um pad de subida 400 ms gera onsets na soltura. A correção
tem critério declarado (release e tremolo sem onset; ataque real no início da
subida) e material próprio para prova.

## 2026-12-09 · A subclasse 1b é inalcançável no código atual

A família mede o ataque amostra a amostra contra 0,1×uma amostra do pico, e uma
senoide cruza zero a cada meio período: o ataque mede ~0 em qualquer nota, e a
condição ≥200 ms nunca dispara. A correção por quadro foi tentada, passou no
sintético e regrediu o piano real (1b com retenção 0,00) por usar limiar global;
foi revertida. O próximo desenho usa limiar local e uma linha de base de
regressão (ig_Clm = 1a com 0,94).

## 2026-12-09 · Três tentativas de consertar o ataque, três reversões

Cada tentativa caiu por um motivo diferente (máximo do arquivo, máximo local, e
o ataque medido para trás do pico), sempre quebrando ou o piano com pedal ou os
testes de decaimento. O ataque depende do início da nota, e o início vem do
onset — que precisa acertar decaimento, tremolo, subida lenta e silêncio ao mesmo
tempo. O próximo passo é uma bancada de onset com os quatro casos rotulados e a
linha de base atual como regressão.

## 2026-12-09 · ADR-0033 proposta: separação em dois níveis

O nível 1 (teclado × cordas) é o agrupamento dos stems do `htdemucs_6s` em cinco
stems — `drums`, `bass` e `vocals` inalterados, `cordas = guitar`,
`teclado = piano + other` (o `bass` não entra no teclado) —, medido
em 6 misturas sintéticas (5 positivas; um piano falha) — e não um modelo novo,
porque o modelo treinado não aprendeu as classes mescladas (treino +0,95,
validação −6,62 em 2500 passos). O nível 2 fica condicionado a dado. Proposta
aguardando o dono.

## 2026-12-09 · Evidência corrigida: atribuição por fonte, não por pares

O pareamento órgão-com-efeito + guitarra era viés de seleção: mede o caso que a
taxonomia já declara ambíguo. Medindo cada fonte sozinha, 10 de 11 vão para o
grupo certo (órgão 99,6%; guitarras 96,1/82,4%; violões 93,5/80,2%) e a única
falha é uma gravação de piano (`ig_Clm`, 80,2% em cordas). As misturas ficam como
medida secundária.

## 2026-12-09 · A classe por papel é completa: dois instrumentos juntos

Órgão + piano somados caem no `teclado` (+16,16 dB contra a soma, 0,9% de
vazamento); guitarra + violão somados caem em `cordas` (+27,63 dB, 0,4% de
vazamento). A classe absorve o conjunto que o músico toca, não um instrumento.

## 2026-12-09 · O piano que falha é acústica, e o vazamento é detectável

Piano é cordofone com harmônicos; o `ig_Clm` é o mais brilhante (957 Hz × 922 Hz
da guitarra). O conteúdo que vaza para `cordas` se identifica como **Teclado**
(retenção 0,98; 15 cents) contra **Corda** de uma guitarra real (0,54; 60) — o app
pode avisar em vez de entregar contaminado.

## 2026-12-09 · Nível 1 implementado na ponte (cinco stems + guarda)

`agrupar_stems` entrega drums/bass/vocals inalterados, cordas = guitar e teclado =
piano+other, com guarda medida no stem de cordas (família Teclado ⇒ aviso). Testes
de agrupamento (soma piano+other) e da guarda nos dois sentidos; bindings
regerados; ci-local verde. Falta a UI.

## 2026-12-09 · Tela dos cinco stems e o limite da guarda

A tela apresenta os cinco stems e o aviso do stem de cordas (três ARBs, dois
testes de widget). A guarda tem limite medido: 1 de 7 guitarras com efeito lê
`Teclado` (chorus+reverb+delay) e geraria falso aviso; é aviso, não bloqueio.

## 2026-12-09 · Bancada do onset: quatro casos falham, e agora com tempo esperado

A bancada (`examples/onset_banco.rs`) mede cinco casos rotulados contra os tempos
esperados. Hoje falham quatro: falta a nota em 0,0, o tremolo não gera onset e a
subida lenta marca a soltura (1,48 em vez de 0,0). O silêncio acerta. É o
instrumento para corrigir o detector com medida, não com tentativa.

## 2026-12-09 · A bancada ganha o pedal, e a tentativa é revertida

A correção por salto de nível passou 5/5 na bancada e regrediu o piano real (7
notas em 41 s, ataque 250 ms). O caso ausente era o pedal; ele entrou na bancada
e agora a próxima tentativa tem o limite certo (salto ≤ 25%) e a linha de base
real como regressão.

## 2026-12-09 · O salto de nível foi refutado — e o 35% era sem base

O dono perguntou a base dos 35%: não havia. Medido no material real, o salto de
30 ms no ataque do piano (p90 0,32) fica abaixo do máximo do sustain (0,46), e no
pad o ataque salta menos que o sustain (0,10 × 0,24). Nenhum limiar separa: o
problema é a feature, não o parâmetro. O 35% e o plano de 25% ficam retirados.

## 2026-12-09 · Validação do nível 1: celular é o pior caso, e o órgão cai no baixo

O dono deu 1 boa, 3 parciais e 1 ruim nas 5 músicas de celular e concluiu que
celular é o pior teste. Medido: o órgão do Roland vai para o `bass` (picos
59–113 Hz) e o teclado sai mudo; o ataque da guitarra é preservado no arquivo
isolado, então a perda nas misturas vem do mix denso. A validação justa com
estúdio/ao vivo foi apresentada.

## 2026-12-09 · Nível 1 validado em estúdio/ao vivo: 5/5 boas

Com o par verificado (corr 0,996–0,999), o dono deu 5/5 boas; bateria, baixo e
voz separados perfeitamente e violão solo melhor que no mix. O defeito é corte +
nível: guitarra passa reta, piano perde 2–16 kHz, órgão perde 1–4 kHz, e o
teclado fica 11–36 dB abaixo do mix. Próximo: ganho por stem com portão de
conteúdo.

## 2026-12-09 · Os estudos de frequência corrigem a minha tabela

O script `bandas_oitava.py` passa 4/4 e o método é melhor. A crítica central
procede: a minha tabela era **diferença**, não perfil, e não declarava isso. Com
o método certo, a guitarra é fiel (±0,7 dB), o órgão perde 12 dB em 1 kHz e o
"+22,3 dB" de grave era inflação (absoluto +13,5). A curva por instrumento passa
a usar os intervalos dos estudos.

## 2026-12-09 · Ganho de escuta por stem (LUFS, portão e teto)

A ponte calcula o ganho de escuta de cada stem pelo LUFS (o mais forte = 0,
outros sobem, teto +12 dB, portão −50 LUFS) sem alterar os arquivos; a tela
mostra o ganho. Motivado pela validação (teclado 11–36 dB abaixo do mix).

## 2026-12-09 · Portão do teclado por identidade, e presença que melhora 3/3

O A/B em nível igual mostrou que +6 dB em 1,2–5 kHz melhora em 3/3 músicas com
teclado e só levanta vazamento nas sem teclado (08, 13). O portão passa a ser por
identidade: `Corda` no stem de teclado ⇒ mudo por padrão, com aviso e opção de
ouvir; `Indefinido` não conta (o órgão mede assim). Presença só quando detectado.

## 2026-12-09 · Refino por resíduo: avaliado e não adotado

Com verdade conhecida, o refino dá +0,49 dB no piano e perde 1,2–1,56 dB na
guitarra; o guia de 2 s preenche buracos no tempo, e o nosso defeito é filtragem.
O teste de nulidade impresso é vacuidade (soma o erro de volta); a real é
−47,1 dBFS. Pesos propostos são NC. Ficam a presença e o ganho por stem.

## 2026-12-09 · Player dos cinco stems, ganho relativo e teclado bloqueado

A tela toca cada stem com motor injetável; o ganho vira atenuação relativa (o
mais forte em 1,0); o teclado fica bloqueado enquanto não detectado, com opção de
ouvir. A presença (+6 dB) fica declarada como pendente de EQ. O item de pesquisa
de modelos/licenças ficou marcado para cobrar.

## 2026-12-09 · MoisesDB valida o desenho por papel

O paper da MoisesDB critica o agrupamento por produção física (MedleyDB) e agrupa
por papel — a mesma decisão da ADR-0033 — confirma a árvore de dois níveis, dá os
nomes do nível 2 e o protocolo de SDR em 4/5/6 com oráculos. Paper CC BY 4.0;
dataset de uso não comercial: régua, não produto.

## 2026-12-09 · Licenças dos modelos candidatos: nenhum adotável

Checadas as fichas primárias: BS-RoFormer SW `unknown`, Mega 53 e becruily sem
licença, SAM Audio `other` e gated; o MSST é MIT só no código. O htdemucs que já
embarcamos é MIT nos pesos e no código. Os candidatos ficam para medir localmente;
o produto segue com modelo próprio (dado do dono) ou um licenciado futuro.

## 2026-12-09 · Detector de onset medido: 1/6 → 7/7 e identidade 5/5

Os cinco casos que falhavam eram quatro defeitos (instante do ataque no pico da
novidade; ripple virando nota; tremolo passando por ataque; nota de borda sem
subida observável), não falta de feature. A regra de duas dimensões — subida
≥18% por quadro e origem em nível quieto — separa ataque de modulação com margem
de 2,1×. A bancada virou gate no `ci-local`. Nos stems validados a identidade
ficou 5/5 contra a escuta (05 de `Indefinido` para `Teclado`). A 1b continua
bloqueada pela medição de ataque amostra a amostra em `medir_features`.

## 2026-12-09 · 1a × 1b: medição consertada, hipótese refutada

`medir_features` media o ataque amostra a amostra e dava 0 ms em tudo; corrigido
para o ataque por quadro, com a busca parando na planície. Corrigido, o ataque
continua 0 ms no material real (quadro de 10 ms; tonewheel ataca de uma vez), e o
ataque global é None na maioria. O ataque não separa 1a de 1b — e a distinção é
cosmética, porque as duas são classe 1.

## 2026-12-09 · Nível 2 medido: não generaliza com o material de hoje

Validação por gravação de fora: teclado +11,51 dB no treino e −9,61 na validação;
cordas +14,67 e −4,10. Controle ≈ 0, oráculo +12,8–13,0: a informação existe,
falta dado. Com 2–3 gravações por classe o modelo decora a gravação. Não se
promete subclasse; o caminho é o E-002.

## 2026-12-09 · Harmonix Set: régua de andamento, compasso e estrutura

Avaliado o material do dono: `harmonyset.github.io` é outro conjunto (vídeo ×
música). O Harmonix Set (912 faixas) tem batidas/downbeats, compasso, segmentos
funcionais e metadados — anotações MIT, áudio não distribuído. Serve de régua para
fronteiras de estrutura, BPM e compasso; não mede acorde nem stem. O dataset
`m-a-p` é áudio sintetizado sem licença: não usar.

## 2026-12-09 · Presença de escuta aplicada no motor

`mir_engine::presenca`: peaking de um estágio (2 449 Hz, 2,06 oitavas), estéreo
preservado, pico limitado; a ponte grava `<stem>_presenca.wav` e o stem fica cru.
Medido no `11/teclado.wav`: +2,0 (1k), +4,9 (2k), +5,1 (4k), +0 no grave. Toggle
na tela, player abre o render; no Android, EQ do sistema como opção não medida.

## 2026-12-09 · Gate de chegada do lote de amostras (E-002)

`tools/ingerir_lote.py` confere o container (nome/pasta do plano, WAV PCM,
44,1/48 kHz, mono/estéreo, ≥ 10 s, pico ≤ −3 dBFS, clip e RMS), escreve o
manifesto e sai 1/2. Prova nos dois sentidos no `ci-local`. O E-002 continua
bloqueado pelo material — a ferramenta de chegada está pronta.

## 2026-12-09 · Régua do Harmonix Set implementada

`tools/regua_estrutura.py` mede fronteiras de estrutura (F ±3 s), BPM (4% com
dobra declarada), compasso, batidas (±70 ms) e downbeats derivados. Provada nos
dois sentidos (23 + 10 checagens, no ci-local), com fixture real MIT. O número
real espera áudio: o conjunto não distribui, e o pacote sintético não tem licença.

## 2026-12-09 · Harmonix: seleção, modo lote e m4a

Seleção de 30 faixas (alinhamento ≥0,973, com 6|8/6|4/3|4/2|4), `--lote` na
régua e `scripts/medir-harmonix.sh`. m4a decodifica (AAC) e a presença preserva
estéreo. Falta o áudio: o loop de download está no insight.

## 2026-12-09 · Harmonix: primeiro número real em uma faixa

`0362_crazygirl` (6|8): BPM ok, compasso ok após a régua usar semínimas, mas
fronteiras F 0,19 (segmentação em período fixo de ~15,5 s) e batidas F 0,17. O
gargalo da estrutura é o detector; o do andamento era unidade.

## 2026-12-09 · Estrutura: grade de 15 s fora, Foote dentro (F 0,28→0,33)

A régua mostrou a grade (`trecho_minimo_s = 15` com limiar global: ~15,2 s de
intervalo em 23/26 faixas). Trocada por auto-similaridade + kernel de Foote
proporcional: F 0,33, desvio mediano +0,5 s. O limite é precisão (31% a ≤3 s).
BPM 21/26 com erros em razão 4:3/3:4; compasso 16/26 com meio compasso.

## 2026-12-09 · Compasso: ambiguidade de nível declarada, decisão intacta

6 dos 10 erros de compasso no Harmonix eram razão 2,00 (metade da barra) e em 5
o dobro já empatava nas alternativas. Forçar 4 seria convenção, não medida: a
decisão ficou e o `Compasso` ganhou `nivel_ambiguo` (5/26 declaram). Placar: 16
exatos, 22 no mesmo nível, 3 desacordos reais. Kernel ±4 s = 0,32 × 0,33 do ±8 s.

## 2026-12-09 · Novidade aprendida: 0,31 × 0,33 do DSP

Protocolo honesto (features do motor, LOO por faixa, ±3 s): a novidade aprendida
chega a 0,31 e não supera o DSP. Dois defeitos pegos no caminho (rótulo de ±3 s
inflando positivos; regra de pico de outra escala). Com 26 faixas o teto é dado,
não método — fica pronto para o E-002.

## 2026-12-09 · Nível métrico ambíguo chega à tela

`nivel_ambiguo_batidas` na ponte e "2/4 ou 4/4" na importação, em vez de "sem
leitura". A ambiguidade que o motor declara passou a ser visível.

## 2026-12-09 · Frente do motor pausada; skills colhem as lições da régua

Pausa até a gravação do E-002 (36 tomadas). Identidade, nível 2 e estrutura
fecharam com "teto é dado", sem próximo passo de engenharia. Duas skills
atualizadas: 5 regras novas de medição (grade no parâmetro, rótulo de região,
escala da regra de pico, unidade, interação na feature) e a classe "o erro é
convenção". Frente ativa passa a ser a UI.

## 2026-12-10 · Identidade visual: kit da prévia vira kit do produto

O tema já era do produto; o kit de widgets estava preso na prévia. Criado
`src/design/kentron_widgets.dart` e adotado em início, menu e ajustes. Os testes
pegaram o botão de menu perdido e o rótulo duplicado. Fila: importação,
biblioteca, agenda.

## 2026-12-10 · Retratos das telas e a primeira rodada do ciclo

Harness de retrato (390×844, fontes + ícones, opt-in) e correções nas três
telas. O print pegou o que o código não dizia: ícones em quadrado, importação em
branco e texto duplicado. Gaps restantes registrados (erro técnico cru,
hierarquia de seção, largura dos cartões, ajustes fora do harness).

## 2026-12-10 · Ajustes e agenda no ciclo; l10n e validação corrigidas

Barra do kit em ajustes e agenda (com `/ Agenda`), kickers mono e cartões de 112.
Os testes pegaram dois erros de método: `toUpperCase()` no código quebra a busca
pelo texto do ARB (retirado) e `AreaDeErro` serve validação além de erro técnico
(recolher escondeu 8 testes; revertido).

## 2026-12-10 · Ajustes: Sobre e Privacidade; os eixos do mock com motivo

Dois eixos reais existiam; entraram Sobre (versão/núcleo/plataforma/licença) e
Privacidade. Notação, idioma da letra, projeção bilíngue e fuso ficaram fora por
não existirem no motor/telas — cada um é feature, não rádio.

## 2026-12-10 · Agenda com data primeiro; biblioteca com monograma

Cartão de evento com bloco de data em mono e etiquetas; monograma na biblioteca
com borda dourada para áudio; barra esconde o destino abaixo de 430 px. A troca
de ListTile por cartão perdeu o onTap e o teste pegou.

## 2026-12-10 · Erro técnico recolhido com parâmetro próprio

`AreaDeErro` separou `erro` (validação, visível) de `detalheTecnico` (recolhido).
Importação, uso e a seção do separador passaram a usar o recolhido; agenda e
editor seguem visíveis. O primeiro recolhimento escondeu validação e 8 testes
pegaram.

## 2026-12-10 · Fluxo em etapas: mecanismo e mapa

`PassosDeFluxo` entregue e testado (a trava é o Continuar desabilitado). Mapa da
importação em 5 etapas documentado, com as condições de cada uma. A migração das
seções fica etapa a etapa, com o motor verde a cada passo.

## 2026-12-10 · Biblioteca ordenável; Voltar preserva a etapa

Seis ordens (artista, música, tom, andamento, compasso, ensaio) com vazios no fim
e 7 testes. "Tom na banda" não existe no modelo — usa o original, declarado. No
fluxo, Voltar mantém o estado da etapa.

## 2026-12-10 · R1-A: fixtures de acordes e propriedades

As fixtures de inversão/6-9/acidente duplo acharam três defeitos (barra lida como
baixo, raiz de um acidente só, classe sem acidente duplo) — todos corrigidos.
Propriedades: ida-e-volta preserva a classe; a raiz transposta preserva a classe.
Fica aberto: semântica de `6/9` e a grafia neutra de `com_baixo`.

## 2026-12-10 · R1-D: paridade de l10n medida

474 mensagens nos três idiomas, 0 placeholders divergentes, 0 vazios. O "112
chaves só no en" eram metadados `@`, não texto — recusado como defeito. A revisão
nativa segue aberta.

## 2026-12-10 · R1-D: gate de versão nos três lugares

`tools/verificar_versao.py` compara Cargo.toml, pubspec (sem `+build`) e a
constante da tela; sai 1 na divergência e 2 sem leitura. Provado no negativo nos
arquivos reais e no `ci-local`. MusicXML/ATEX marcados como entregues no R1.1.

## 2026-12-10 · Holyrics: OpenLyrics não é importável; R1-B vira adaptador

Feedback de 2.30.0 com XML válido é ignorado; os formatos dele são JSON/MUF/PPTX
(informado pelo dono). O item vira adaptador de exportação, com ADR antes de
executar (JSON para biblioteca × PPTX para projeção).

## 2026-12-10 · Adaptador OpenLP para o Holyrics

O Holyrics abre OpenLP XML (envelope: v1.0, sem namespace, verse tipado).
`export_openlp` implementado sobre o mesmo gerador, com teste e `--openlp` no
exemplo. Falta a confirmação visual no app.

## 2026-12-10 · R1-B fecha com o JSON do Holyrics

Import real pelo caminho Música → Importar → Outros, formato `.json` (o `.mufl` é
serialização Java; `.txt` perde seções). `holyrics::export_json` implementado do
esquema exportado pelo próprio app, com 4 testes. O modelo dele não tem acorde: a
cifra fica no Kentron. R1-B: 5/5.

## 2026-12-10 · Processo da integração com consumidor documentado

Quatro enganos (arrasto, norma, caminho chutado, PowerShell no cmd) e o método que
funcionou: export do próprio alvo como contrato, versão do executável, medido ×
informado, amostra antes do emissor. Candidato a skill.

## 2026-12-10 · Skill `integrar-com-consumidor` e o confronto da promessa

A integração virou skill. O confronto: engenharia do R1 entregue; portão (igreja
no culto, Play 12×14) não cumprido; nenhuma release; MIR ocupou a frente embora
fosse experimento. Prioridade: revisão nativa → igreja → publicação → MIR.

## 2026-12-10 · O portão pressupõe telas funcionais

Decisão do dono: sem telas funcionais não há o que avaliar no portão; ele
acontecerá, em forma a redefinir. Prioridade: telas → revisão nativa → portão
redefinido → publicação.

## 2026-12-10 · O portão passou a ser multi-usuário

Rede, compartilhamento, sync, cifras corretas, estudo, agenda e membros em uso:
3 dos 7 itens não existem, 2 têm defeito medido. Contradiz o "sem rede" da
ADR-0002 — decisão formal pendente (release inclui R2 × portão na R2).

## 2026-12-10 · Sync ao vivo reduz o escopo de rede

Job to be done: acabar com a troca de cifra por conta própria no culto. Mínimo:
sessão na mesma rede, líder → seguidores, com fallback e setlist da agenda; sem
conta/nuvem/merge. Estudo segue offline. Cifra correta é pré-requisito.

## 2026-12-10 · ICS da agenda e o desenho do backup

`agenda_ics` com 5 testes (VEVENT por evento, repertório, sem data fora, escape,
data inválida). Backup desenhado com a regra do dono: só "backup"/"restaurar",
stems opcionais, manifesto com hash, conflito que pergunta.

## 2026-12-10 · ADR-0034 aceita (backup por seleção + ICS)

Formaliza o nome (só backup/restaurar), a seleção por item, o `.zip` com manifesto
e hash, a restauração do recorte com conflito que pergunta, e o `.ics` da agenda.

## 2026-12-10 · Emenda: áudio original é dado do usuário

Pode ser backupeado; padrão desmarcado por tamanho, não por licença. A
responsabilidade pelo conteúdo é do usuário.

## 2026-12-10 · Playlist nas plataformas: dois incrementos

Correção do dono: o grátis é a lista do evento — cada obra da agenda ganha
"Ouvir" (busca da plataforma, sem conta/API). Quem tem áudio usa o player; quem
não tem ouve fora e segue na cifra. Criar playlist com OAuth fica como
conveniência futura, não requisito.

## 2026-12-10 · Link do áudio como metadado da obra

Convenção `audio_*` (público) + `audio_gravacao` (acervo) no ChordPro, que já
funciona; MusicXML lê `miscellaneous-field`; ID3 lê WOAS/WOAF e só escreve sob
comando. Sem link, o "Ouvir" cai na busca.

## 2026-12-10 · Links de áudio no backup

`audio_*` entram sempre (metadado do song.cho); ID3 só com o áudio selecionado, e
a fonte do link fica na cifra.

## 2026-12-10 · Playlist na conta do usuário

PKCE no aparelho, token no cofre, URL da playlist no metadado do evento: abrir é
link, sem servidor. Idempotência por evento × plataforma; limites são de conta.

## 2026-12-10 · Links de áudio resolvidos (YouTube só link)

`links_de_audio.dart`: link exato da obra ou busca por título+artista, 5 testes.
YouTube sem OAuth; Spotify/Deezer quando houver app registrado.

## 2026-12-10 · Compartilhar agenda e a tabela

Backup e compartilhar agenda são features distintas. O pacote do evento leva
ordem, tons, cifras e links; a tabela agenda × cifra × áudio é a playlist.

## 2026-12-10 · Modelo de membros e papéis

`Membro` (vários papéis) e `Atribuição` por evento (exceção por música); agenda v3;
o pacote de agenda leva a escala. Destrava a visão do músico e a coluna "quem".

## 2026-12-10 · PKCE do Spotify pronto

Verifier, challenge S256, URL com state, troca e refresh — 5 testes. Falta o Client
ID e o redirect registrado. O link de perfil não autoriza a API.

## 2026-12-10 · Banda por contatos e convite; Spotify só link

Contatos do Android com escolha explícita viram membros com papéis; convite por
e-mail = pacote da agenda + banda (foto, não roster vivo). Spotify/Deezer sem
OAuth: o "Ouvir" abre o link; `pkce.dart` removido.

## 2026-12-10 · Ideias parkeadas como insight

Contatos/convite, sessão ao vivo, playlist nas plataformas (cancelada), ID3,
MusicXML, conta e histórico de escalas ficam documentados como futuro — fora da
fila. A fila: telas, cifra, estudo, tabela, backup e pacote de agenda.

## 2026-12-10 · Backup: catálogo de seleção

`backup::selecionar` com tamanho por item (texto/agenda/stem) e `total_dos`; 3
testes. Falta o ZIP com manifesto e a restauração com conflito.

## 2026-12-10 · Backup: ZIP64, deflate só no texto

`store` para áudio e já-comprimido; deflate para texto; ZIP64 obrigatório.
Rejeitados FLAC/Opus (muda o dado) e 7z. Criptografia opcional, não padrão.

## 2026-12-10 · Backup: ZIP64 e restauração com conflito

`criar` (manifesto com sha256 por arquivo, deflate só no texto, store no áudio) e
`conferir`/`aplicar` (prévia, hash durante a extração, recusa corrompido, mantém o
local sem decisão). 11 testes; falta a tela.

## 2026-12-10 · Backup e Restaurar na tela

`BackupPage` com seleção por item e total estimado, geração em
`<raiz>/backups/` com data no nome, restauração pela pasta com prévia e conflito
que pergunta; áudio restaurado religado pelo hash. 10 testes novos.

## 2026-12-11 · Auditoria da entrega de backup

ZIP não confiável: tamanho do manifesto conferido e extração limitada ao declarado
(achado médio corrigido); 15 testes no módulo. Relatório em `docs/audit/`.

## 2026-12-11 · Agenda no calendário e "Ouvir"

`agenda_ics` na ponte + botão de exportação na agenda (diálogo no desktop,
`<raiz>/exports/` no celular); `links_da_obra` + "Ouvir" no leitor com link exato
ou busca, abrindo no app externo. 5 testes novos.

## 2026-12-11 · .ics compartilhado no celular; roteiro da F8.1

`share_plus` leva o `.ics` à folha do sistema (Calendário/e-mail/Drive) no celular;
desktop segue com o diálogo de salvar. A E-004 ganhou o roteiro da revisão das 6
famílias em mock — falta a resposta do dono.

## 2026-12-11 · Revisão F8.1 fechada

O dono revisou a prévia em três fases e fechou com "PRONTO". O mock passou a
seguir as decisões: cifra no centro do palco, cabeçalho único, acordes agora/depois,
linha do músico, nós sob demanda, cues em split na tela larga, navegação
responsiva, notação em radios e sessão de ensaio avulsa × parte do evento.
Deltas de produto no PENDING.

## 2026-12-11 · Leitor de uma linha e "agora × depois"

Tom e compasso na mesma linha no leitor; no Estudo, a faixa do agora × depois lê
os acordes no tempo do motor e a posição do player. Sem análise, não aparece.

## 2026-12-11 · Navegação responsiva

Barra inferior em tela larga (≥ 900 px) e menu hambúrguer na estreita; Importar e
Backup passam a morar em Ajustes. 3 testes novos.

## 2026-12-11 · Ensaio e validação em três plataformas

`EnsaioPage` (avulsa × parte do evento) abre o Modo Palco com a ordem; 3 testes.
O mesmo smoke rodou em macOS, Android (emulador) e iOS (simulador) e passou nos
três; o E2E do macOS achou o GAP do equalizador do `just_audio` no Estudo.

## 2026-12-11 · Agenda v3: participantes

O evento guarda participantes e papéis (aditivo no JSON; agenda antiga lê sem
escala). Editor, cartão do evento e ensaio mostram quem toca; repetir leva a
escala. 4 testes. Assignment por música fica para o próximo incremento.

## 2026-12-11 · Sistemas de notação

Ajustes com Common/Latino/Alemão/Nashville (radios, persistido). A conversão é de
exibição: baixo convertido, Nashville pelo tom; sem tom, não inventa. Aplicado no
leitor, Estudo e importação. 8 testes.

## 2026-12-11 · Barra da playlist e contrato de autonomia

O leitor ganha Anterior/Próxima no rodapé (funciona sem sessão). Pausar, Desligar
Sync, ReSync e Retomar com sync ficam no contrato da E-006 F2.6, com os estados
Sincronizado/Livre/Pausado — sem botão morto.

## 2026-12-11 · Equalizador do just_audio: GAP resolvido

O defeito era nosso: o `AndroidEqualizer` era criado em toda plataforma. Agora só
no Android; o player no macOS toca (posição 1500 ms, sem erro) e o E2E captura o
Estudo de novo.

## 2026-12-11 · Sessão local do palco

`SessaoDePalco` (canônica × local) com Pausar, Desligar sync, ReSync e Retomar no
leitor; 6 testes da sessão, 2 de tela, 3 de usabilidade e E2E em macOS/Android/iOS.
O mesh é o próximo degrau.

## 2026-12-11 · ADR-0035 proposta (sessão LAN)

O mesh da sessão é estrutural: ADR-0035 fixa UDP multicast, payload sem conteúdo,
ACK e fallback local; aguarda aceite do dono para implementar.

## 2026-12-11 · ADR-0022 e ADR-0035 aceitas

O dono aceitou as duas: Matrix/R2 (com Spike S4) e a sessão LAN (UDP multicast,
sem conta). O mesh começa pela ADR-0035.

## 2026-12-11 · Sessão na rede (núcleo)

Protocolo estado/ACK sem conteúdo, multicast UDP TTL 1, líder publica e conta
ACK, seguidor aplica (respeitando livre/pausado) e responde; botão Rede no leitor.
E2E em macOS/Android/iOS. Falta a prova de dois aparelhos na LAN real.

## 2026-12-11 · Mesh medido: broadcast vence o multicast

Host macOS × VM Windows 11 na mesma /24: multicast/unicast falham; broadcast
entrega estado e ACK. Emenda da ADR-0035 proposta (v1 em broadcast).

## 2026-12-11 · Alvo Windows

`windows/` criado (Flutter 3.50.1), runner Kentron Music Hub, `just_audio_windows`.
A VM Windows 11 prepara VS Build Tools, Flutter e Rust 1.97.1; build em andamento.

## 2026-12-11 · Mesh em broadcast medido

`TransporteBroadcast` (v1) substitui o multicast como padrão. O app macOS publicou
e a VM Windows 11 respondeu ACK (emSync=1). Falta o app nos dois nós (build
Windows).

## 2026-12-11 · Windows construído

Na VM Windows 11: VS Build Tools, Flutter 3.50.1, Rust 1.97.1 + alvo windows-msvc.
Debug 149 s, release 559 s; sessão 2/2 e smoke 1/1 no app real. Pacote de 23,5 MB
copiado para o Mac. Falta assinatura/instalador e a validação visual do dono.

## 2026-12-11 · Voltar no desktop

A `KentronAppBar` mostra Voltar em rota empilhada (Importar/Backup/Ensaio); o
desktop não tinha saída. 1 teste do kit.

## 2026-12-11 · Higiene dos registros

PENDING atualizado (sessão LAN e Windows no estado real); 32 itens abertos de
ASR movidos de R0 para R4; CHANGELOG da "R1 completa" emendado.

## 2026-12-11 · Sessão: sem-sync por timeout e retomada geral

O seguidor mostra "sem sync" após 3 s sem mensagem; a retomada do líder tira o
pausado da pausa (sync geral), e só o Livre mantém a autonomia. 4 testes.

## 2026-12-12 · Importar cifra do arquivo

A Biblioteca importa ChordPro e MusicXML; id do título sem sobrescrever; ponte
`salvar_musicxml_na_biblioteca`. 3 testes de tela + 1 da ponte. Logo compacto no
celular.

## 2026-12-12 · Instalador Windows

Inno Setup empacota o release (17,8 MB); instala, abre e desinstala na VM. Sem
assinatura (Authenticode é do dono).

## 2026-12-12 · Links de áudio: edição e leitura

Editar `audio_*` no leitor (vazio remove, `audio_gravacao` intacto), MusicXML
`miscellaneous-field` e ID3v2 `WOAS`/`WOAF` roteados por host. 9 testes + E2E
macOS. Escrever ID3 continua pendente (ação explícita futura).

## 2026-12-12 · Agenda v3: escala por música

`Execucao.atribuicoes` (papel → nomes) aditivo no JSON; editor com "Escala desta
música"; ponte recusa nome fora da escala do evento. 3 testes Rust, 1 de tela e
1 E2E macOS.

## 2026-12-12 · Roteiro das 36 tomadas (E-002, guitarras e violões)

Correção do escopo do material (guitarras/violões, não piano/orquestra) e runbook
das 36 tomadas: 4 classes × 3 registros × 3 gestos, duas captações simultâneas,
conteúdo e nomes exatos, gates de chegada e critério de transferência.

## 2026-12-12 · Material das cordas medido

24/24 no gate de chegada e 24/24 na triagem (0 mix); a identidade falseia `Teclado` em 6/8 notas limpas e a
mesma guitarra muda com registro/captador; distorção vira `Corda` pelo efeito. O
separador não separa OD × distorção no mesmo conteúdo (+0,37 dB). Decisão na
ADR-0019.

## 2026-12-12 · Os 4 materiais novos (violão e cadeias)

Violão entra como `Corda` (notas 0,0047; acordes 0,0918); guitarra limpa continua
`Teclado`; cadeia limpa `Corda`, com distorção `Indefinido`. Gate: 1/4 (3 por
nível/clip; violões com R mudo). Sem limiar único para violão × guitarra × piano
(piano real 0,0074 entre 0,0025 e 0,0146).

## 2026-12-12 · Análise do material com distorção/phaser

Master comprimido (LRA 1,1; sem janela < −40 dBFS; hum 60 Hz +9 dB no quieto);
4,4% de “voz” é vazamento (similaridade 0,769). Identidade `Indefinido` (48
cents/0,87) contra `Corda` na cadeia limpa (20/0,39); percussão e acordes do
motor não são confiáveis nessa cadeia. Caso de borda, não fonte.

## 2026-12-12 · Corpus de violões

77 m4a (262 min): 52 violões solo (nylon/aço, cru/amp, stroke/arpejo) + 1 mix,
13 falas e 5 piano (3 solo, 2 mix). Validação de 58: `Corda` 37/37 cordas e 0/3
pianos; 13 `Teclado`, 12 deles cordas (7 arpejos de aço + 5 nylon); 19/19 strokes
`Corda`; nylon cru `Teclado`, nylon com efeito `Corda`. Material **próprio do dono** (publicado), treino interno; dados/nomes de obras não
publicados (rótulo = instrumento; cover/interpretação com referência). AAC lossy.

## 2026-12-12 · Identidade: regra abstinente calibrada pelo corpus

A regra de família foi alinhada à ADR-0019 (abstenção como resultado). No corpus
de 58: 37 `Corda` / 1 `Teclado` / 19 `Indefinido`; 0 cordas → `Teclado`; 0 piano
→ `Corda` (antes: 13 `Teclado`, 12 cordas). Recall de teclado 1/3; piano real no
microfone (0,0074) ainda vira `Corda` — próximo alvo. Identidade segue fora do
produto.

## 2026-12-12 · Baseline de identidade no corpus

58 gravações, 14.150 notas, RF com validação por gravação: nylon × aço 90,9%
(38/41, 12/14); 3 classes 87,9%, mas piano 0/3. Material resolve nylon × aço como
protótipo; piano × cordas e violão × guitarra limpa seguem abstinentes.

## 2026-12-12 · Baseline corrigido por normalização por gravação

O 90,9% bruto era o teste errado; com z-score por gravação e teste balanceado,
nylon × aço fica **96–100%** (stroke→arpejo 96,0%; arpejo→stroke 100%; L→FG
95,7%; FG→L 100%; 7/7 nylon de fora). Modelo não linear (RF/ONNX). Piano 0/5 e
guitarra limpa 7/9 de uma guitarra seguem fora; abstenção no resto.

## 2026-12-12 · 17 pianos fecham a classe

22 gravações de piano (17 novas) com normalização por gravação e RF: piano 19/22;
3 classes 88,3% / 84,3% balanceada; 4 classes 87,2% (guitarra limpa 7/9). O 0/5
era tamanho de classe. Piano e nylon × aço completos; falta guitarra limpa
independente e lote externo.

## 2026-12-12 · Material novo de elétrica/nylon e o furo do mix

Elétrica 7/9→12/14; nylon 10/14→12/15; piano 18/22; 3 classes 88,5%/85,6%;
4 classes 87,0%/84,0%. Validação externa (Ana ao vivo) falhou: previsto piano.
Mixes de banda passam na triagem (voz-only) e o modelo os chama de aço; falta
detector de mix instrumental. Acurácia interna subiu; externa não provada.

## 2026-12-12 · Ana em 15 cortes só de música

15 trechos de 30 s, sem aplauso/fala, rótulo nylon: 1/15 nylon, 9 aço, 5 piano;
treinar 10/testar 5: 0/5 nylon; os cortes no treino pioram as classes existentes
(88,5%→84,8%). Cortar voz não resolve; o limite é timbre/sala ao vivo. Ana fica
como validação externa.

## 2026-12-12 · Treino do descritor de identidade

92 gravações/13.543 notas, 88 features, z-score por gravação, RF 80 árvores,
12,8 MB; LOOCV 88,0%/85,7% (piano 18/22, nylon 12/15, aço 39/41, elétrica 12/14).
Limiar 0,45: cobertura 35,9%, 100%; Ana abstém, mix 0,433. Artefato local; não
integrado (ONNX/features + ADR-0017/0019).

## 2026-12-12 · Modelo de identidade em 50 features + Rust/ONNX

50 features (DCT cepstral + escalares), RF 80 árvores, ONNX 5,38 MB com z-score
por gravação no grafo; LOOCV 89,1%/87,5% (piano 18/22, nylon 12/15, aço 39/41,
elétrica 13/14); limiar 0,45 cobre 42,4% com 100%; Ana abstém, mix 0,433.
Features em Rust + ORT provadas; model card e MANIFEST (ADR-0017); distribuição
e integração pendentes.

## 2026-12-12 · Triagem: mix instrumental sem voz reprovado pela bateria

A triagem media voz e aceitava banda sem vocal. A fração do stem de bateria
separa: **22,1–36,0%** nos 4 mixes × **≤1,0%** em 44 fontes com stems; limiar
**5%** em `BATERIA_MIX`, prova nos dois sentidos no `ci-local`. O grave da
guitarra no stem `bass` (até 96%) não engana a regra.

## 2026-12-13 · Piano primeiro: binário piano × corda

Decisão do dono: o treino principal é o piano. Binário piano × corda com 50
features e RF 120 árvores: **AUC 0,9831**; em 0,45, piano **18/22** e corda
**69/70** (1 falso positivo, a elétrica de braço); em 0,50, corda **70/70** e
precisão **17/17**. ONNX **4.259.265 bytes**, sha256 `beb52940…`, paridade
1,5e-7. O 4-classes fica como segundo estágio. Não integrado; distribuição
pendente.

## 2026-12-13 · Pesos do descritor: licença proprietária

Decisão do dono: `identidade_piano` e `identidade_material` são **proprietários —
todos os direitos reservados** (`models/LICENSE`); o código segue Apache-2.0.
`MANIFEST` com `weights_license = "proprietary"`, model cards e
`THIRD_PARTY_NOTICES` atualizados, e a tela **Sobre** mostra “Modelos de IA:
Proprietários”. Dados de treino não distribuídos; distribuição (bundle ×
download) pendente.

## 2026-12-13 · Taxonomia pública: nylon e aço são "violão"

Decisão do dono: a tela mostra **violão** para nylon e aço; a subdivisão fica no
motor. A projeção pública de 3 classes dá **94,6%** (87/92): piano 18/22, violão
**56/56**, guitarra 13/14; os 5 erros são todos → violão. ADR-0019 emendada.

## 2026-12-13 · C5: piano × aço × nylon

No C5, o piano-mic e o aço CSF-TA compartilham H2/H3; o nylon é o fora-da-curva.
O aço do dono brilha (centroide 2352–2554) e vira elétrica (0,41/0,33); o mesmo
piano no mic (0,418) e na saída digital (nylon 0,505) mostra o efeito da cadeia,
mas o binário piano-first segura (0,670 × 0,531). O ataque metálico separa; o
sustain não. O teste pareado fica para o momento apropriado.

## 2026-12-13 · Descritor de material integrado ao app (bundle)

Os dois ONNX (piano-first 4,26 MB + 4 classes 5,38 MB) são assets do app, sob a
licença proprietária dos pesos. A ponte `classificar_material` roda os dois
modelos em memória (um único ambiente ORT) e o import ganhou o botão
**Identificar instrumento**: piano, violão ou guitarra elétrica, com abstenção e
candidatos; nylon e aço são violão. Teste de integração com os pesos empacotados;
`ci-local` verde.

## 2026-12-13 · Resíduo de ataque: piano × nylon × aço

O ataque/resíduo separa piano × violão (AUC 0,93–0,98) e nylon × aço
(0,71–0,75); a inarmonicidade não separa nylon × aço (0,459). Ordem: piano <
elétrica limpa < nylon < aço. O ataque do piano é consistente nos 17 covers
(0,0011) e o C4/C5 é lacuna de feature (piano 0,0019 × aço 0,0138; o modelo diz
nylon 0,60/0,65). Próximo: bloco de resíduo no descritor; as 36 tomadas para a
técnica.

## 2026-12-13 · Piso do produto: E2; C2 não é violão/guitarra

Decisão do dono: o app é para bandas; C2 não é classe de violão/guitarra. O piso
é E2 (82,41 Hz); abaixo é baixo/contrabaixo. O 7 cordas (C2/B1) é partitura
manual, fora do dia a dia. O piano C2 continua piano; o C6 continua aceito
(topo do violão de 6 cordas). Notas < E2 não contam como evidência de corda no
`classificar_material`; só isso no arquivo → Indefinido. ADR-0019 emendada.

## 2026-12-13 · V2, V3 e o material novo

O v2 (global + F0 + rel_f0 + balance + invariantes) deu **96,7%** público (piano
21/22, violão 55/56, guitarra 0 erro; C2 0,938, C6 0,593); o v3 (102 features +
isotônica) deu **95,65%** e ONNX 3,28 MB — não superou o v2. ECE 0,429 e 1
piano→violão: a calibração por cadeia é o próximo gate. SampleTank cromático
(A0–B7) e o material de violão/guitarra (dedos/unha/palheta; DI/amp/pedal; C6/20º)
como controle de cadeia/registro. Skills atualizadas.
