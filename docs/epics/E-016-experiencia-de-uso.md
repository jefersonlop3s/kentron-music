# E-016 · Experiência de uso: da auditoria ao app

**Aberto em 2026-12-25** a pedido do dono (*"Sim, registre o plano como épico E-016, sem push."*). Repositório: `kentron-music`. A sessão de engenharia executa as entregas; o dono decide o que mudar no plano.

**Situação:** **em andamento** desde 2026-12-25, a pedido do dono (*"Já crie e inicie este épico"*). As dez perguntas estão respondidas, e nenhuma entrega espera decisão. A **Fase 0 está entregue** (13 de 13); a **Fase 1 também** (8 de 8), feita antes do ensaio por decisão do dono (*"Sim, e prossiga com a próxima fase"*), e a **Fase 2** (13 de 13), pedida em seguida (*"Autorizo o push, e prossiga com a Fase 2"*). Da **Fase 3**, pedida em 2026-12-25 (*"Pode sim... Envie e comece a fase 3"*), estão entregues as 9: a F3.1 esperava o fim do alpha, pela resposta 10, e o dono a antecipou em 2026-12-26 (*"podemos trabalhar a F3.1"*). A **Fase 4** (6 de 6), pedida em 2026-12-26 (*"Prossiga com a Fase 4"*), foi entregue no mesmo dia, e a **Fase 5** (6 de 6), pedida em seguida (*"Sim, prossiga com a Fase 5"*), também. As 55 entregas estão prontas; falta conferir com a banda, no ensaio.

## Resultado e escopo

**Problema:** a [auditoria de UX de 2026-12-24](../audits/2026-12-24-auditoria-de-ux.md) avaliou 36 telas e achou 144 pontos a melhorar. Cinco são críticos, porque estragam uma apresentação ou apagam o trabalho da pessoa:

| Achado | O que acontece hoje | Entrega |
|---|---|---|
| PAL-1 | O acorde sai de cima da sílaba quando a linha quebra | F0.1 |
| PAL-2 | Nada mantém a tela ligada durante a música | F0.2 |
| EDE-1 | Voltar, no editor de evento, descarta tudo sem perguntar | F0.6 |
| BIB-2 | Remover apaga a pasta da música na hora, sem volta | F0.7 |
| BKP-1 | No celular, o backup fica dentro do próprio app e some com ele | F0.9 |

**Resultado observável:** quem toca lê a cifra com o acorde no lugar, a tela acesa e a letra no tamanho que escolheu. Quem prepara acha qualquer música em 3 ações e monta um evento de 6 músicas em 18. Ninguém perde trabalho ao voltar, remover ou trocar de aparelho.

**Inclusões:** as 55 entregas das seis fases, que juntas cobrem os 144 achados; os textos em português, inglês e espanhol, com as variantes `pt_PT` e `es_ES`; os testes de medida que mostram o antes e o depois.

**Exclusões:** função que não responda a um achado; mudança de identidade visual; busca por trecho da letra, que pede índice no núcleo; troca de nomes em código, protocolo, arquivos ou ADRs.

**Pressupostos:** os [mocks](../audits/2026-12-24-auditoria-de-ux/index.html) dão a direção, não o pixel final. Onde um mock e uma ADR divergirem, vale a ADR, já com as emendas de 2026-12-25.

## Origem e decisões

- **Auditoria:** [síntese](../audits/2026-12-24-auditoria-de-ux.md), [achados por tela](../audits/2026-12-24-auditoria-de-ux/achados.md) e [página com fotos e mocks](../audits/2026-12-24-auditoria-de-ux/index.html).
- **Ensaio do alpha:** a Fase 0 prepara o [roteiro do ensaio](../runbooks/2026-12-15-ensaio-do-alpha-da-banda.md), portão da [ADR-0070](../adr/0070-portao-e-escopo-do-alpha-da-banda.md).
- **Épicos vizinhos:** [E-004](E-004-previa-navegavel-das-telas.md) F8.2 (o que só existe na prévia), [E-006](E-006-palco-conectado.md) (contrato de sync da F2.6, avisos da F3.2 e deltas de Banda e Workstation), [E-011](E-011-prontidao-de-entrega-conformidade-e-registro.md) (revisão dos textos por aceite assistido; C3 dispensado: só e-mail de contato) e [E-012](E-012-banda-membros-funcoes-lideranca-e-compartilhamento.md) (pessoas e formações).
- **Padrão:** a skill [`padrao-de-ux`](../../.agents/skills/padrao-de-ux/SKILL.md) guarda as regras que toda tela nova ou mexida segue, e como conferir cada uma.
- **ADRs:** as respostas do dono viraram emendas, listadas na tabela abaixo. Mudança nova que contrarie uma ADR segue o mesmo caminho: emenda antes do código.

### As dez respostas do dono (2026-12-25)

A terceira coluna traz as palavras dele; a quarta, o que passa a valer.

| # | Pergunta | Resposta | O que passa a valer | Registro | Entrega |
|---|---|---|---|---|---|
| 1 | Barra inferior também no celular? | *"De opção de exibição em ajustes. O usuário decide"* | Ajustes ganha a escolha entre menu e barra, em “Exibição” | [ADR-0023](../adr/0023-inventario-de-telas-e-navegacao.md), emenda 1 | F3.9 |
| 2 | Abrir no Início quando há evento próximo? | *"Sim, bacana e traz informações relevantes"* | Nos sete dias antes de um evento, o app abre no Início; fora disso, na Biblioteca. O toque abre o que foi tocado, e as músicas são as últimas abertas | [ADR-0056](../adr/0056-inicio-com-widgets-da-biblioteca-e-agenda.md), emenda 1 | F3.7 |
| 3 | Importar áudio também no “+” da Biblioteca? | *"Boa, concordo"* | É o primeiro item do “+”. A entrada em Ajustes continua | [E-004](E-004-previa-navegavel-das-telas.md), revisão de 2026-12-25 | F2.2 |
| 4 | A anotação pessoal aparece no Palco? | *"Sim, vale a pena e é útil ao músico.. podemos ter informações que o modo maestro/direção não mostraria"* | Uma linha acima da cifra, desligada até a pessoa querer. É de quem toca: o modo de direção não a mostra. Começa pela anotação; o instrumento entra quando a pessoa já disse quem é no evento | [ADR-0060](../adr/0060-anotacao-pessoal-por-obra-no-estudo.md), emenda 1 | F1.8 |
| 5 | “Aparelho principal”, “reserva” e “música” no lugar de “âncora”, “sucessor” e “obra”? | *"Sim.. melhor opções que os nomes de hoje"* | Mudam só os textos da tela. “Líder” continua sendo a função da pessoa, e “obra” fica só em direito autoral | [ADR-0067](../adr/0067-identidade-local-pessoas-dispositivos-formacoes-e-administracao.md) e [ADR-0038](../adr/0038-funcao-do-musico-perfil-evento-e-lider.md), emenda 1 | F2.4, F2.13, F3.5 |
| 6 | Letra do palco em IBM Plex Sans? | *"Essa fonte de letra é universal para qualquer s.o., podemos redistribuir junto ou todos os s.o. já possuem hoje em dia? Se não houver, qual a substitui?"* | Letra em IBM Plex Sans e acorde em JetBrains Mono. As duas já vão dentro do app, então não há substituta a escolher; a conferência está abaixo | [ADR-0023](../adr/0023-inventario-de-telas-e-navegacao.md), emenda 1, e [DESIGN.md](../../DESIGN.md) §3 | F1.1 |
| 7 | Na importação, ver a cifra antes de salvar? | *"Sim, acho importante.. salvar uma cifra também deve-se ser a exibida no modo estudo e nos acordes que são percorridos."* | A cifra aparece na etapa, antes do botão que salva. A cifra salva manda no Estudo inteiro: texto, acordes que passam e diagramas | [ADR-0054](../adr/0054-importacao-em-cinco-etapas.md), emenda 2, e [ADR-0044](../adr/0044-estudo-guiado-acorde-diagramas-rolagem-contagem.md), emenda 1 | F4.2 e uma correção na Fase 0 |
| 8 | Player do Estudo embaixo, no celular? | *"Sim, só não podemos perder as opções de ouvir as stems"* | O player desce. O que está tocando fica sempre escrito acima da cifra, e um toque abre as sete opções de ouvir | [ADR-0044](../adr/0044-estudo-guiado-acorde-diagramas-rolagem-contagem.md), emenda 1, com nota na [ADR-0046](../adr/0046-estudo-guiado-palhetada-e-afinacoes.md) e na [ADR-0047](../adr/0047-estudo-guiado-controles-compactos.md) | F4.1 |
| 9 | No celular, avisos numa folha sobre a metade de baixo? | *"Excelente, vamos mudar pois é usabilidade e eu não tinha está noção/visão e meu receio era não enchergar a cifra que é o principal"* | Folha só para quem conduz e só enquanto escolhe. Cobre no máximo 40% da tela, para a estrofe em uso continuar à vista | [E-004](E-004-previa-navegavel-das-telas.md), revisão de 2026-12-25 | F1.5 |
| 10 | “Entrar na minha banda” na primeira tela? | *"Faz total sentido também. Recomendado"* | Entraria depois do alpha. Em 2026-12-26 o dono antecipou (*"podemos trabalhar a F3.1"*) | [ADR-0070](../adr/0070-portao-e-escopo-do-alpha-da-banda.md), emendas 1 e 2 | F3.1 |

**A fonte da pergunta 6.** Nenhum sistema traz a IBM Plex Sans: ela não está nas listas oficiais de Windows 10 e 11, macOS, iOS e Android, conferidas em 2026-12-25. Não faz falta. O app já leva as duas fontes no pacote, e a licença delas, SIL OFL 1.1, permite redistribuir com o programa. Assim a cifra fica igual em todo aparelho. Variava, porque o Palco e mais oito arquivos (editor, versões, partitura e outros) pediam a fonte mono do sistema; corrigido em 2026-12-25, com um teste que impede a volta. As duas cobrem os acentos de português, inglês e espanhol; só ♯ e ♭ vêm do aparelho, e o app escreve # e b.

**Leituras da engenharia, a confirmar.** O dono não disse, e o plano assume até ele corrigir:

- **1:** quem não mexer em Ajustes continua com o menu. Em tela larga, a barra fica como está.
- **6:** a resposta veio como pergunta. Vale como sim, porque a condição dele se cumpre.
- **7:** a cifra aparece na própria etapa, como no mock, e não numa janela.

### O que o dono já pediu e o plano mantém

- **Palco:** a barra Anterior e Próxima e os comandos Pausar, Desligar sync e ReSync ([E-006](E-006-palco-conectado.md) F2.6); “Enviar à banda” na leitura ([ADR-0039](../adr/0039-enviar-a-cifra-a-banda.md)).
- **Agenda:** “Importar agenda” à vista; “Neste culto você toca…”; o motivo quando o horário é cortado ([ADR-0066](../adr/0066-agenda-com-hora-duracao-padrao-e-corte-automatico.md) §3).
- **Backup:** seleção item a item, com stems desmarcados (o áudio vem marcado desde 2026-12-29, emenda 1) e o total antes de gerar ([ADR-0034](../adr/0034-backup-restauracao-e-agenda-no-calendario.md) §2 e §3); caminho do arquivo e lixeira de stems à vista.
- **Banda:** a lista de grupos e o grupo ativo ([ADR-0063](../adr/0063-varias-bandas-por-musico.md) §3).
- **Biblioteca:** a lista em páginas. Ao remover, a anotação vai junto, e o aviso diz isso ([ADR-0060](../adr/0060-anotacao-pessoal-por-obra-no-estudo.md) §6); “Desfazer” traz as duas de volta.
- **Estudo e importação:** as sete opções de ouvir (mix completa, bateria, baixo, voz, violão e guitarra, teclado, outros), a opção “Em revisão” e a linha do baixo por batida.

## Fases e dependências

⬜ aberta · 🟡 em andamento · ✅ entregue. Porte **P**: mudança pequena, em geral num arquivo só. Porte **M**: alguns arquivos, um componente novo ou o núcleo em Rust. O detalhe de cada achado, com arquivo e linha, está nos [achados por tela](../audits/2026-12-24-auditoria-de-ux/achados.md).

### Fase 0 · Confiança

Nada no app pode mentir, apagar ou sumir no meio de um ensaio. Começa antes do ensaio da banda. São 13 entregas e 26 achados.

| Entrega | Achados | Onde | Porte | Pronto quando | Depende de |
|---|---|---|---|---|---|
| ✅ **F0.1** Acorde preso à sílaba | PAL-1 | `linha_da_cifra.dart`, usado no Palco, no Estudo, no editor e na importação | M | De 320 a 1440 px de largura e com letra de 100% a 200%, cada acorde começa na mesma posição da sua sílaba. Vira teste automático. **Medido em 2026-12-25:** ao lado da sílaba, 1.186 de 2.580 posições antes e 0 depois ([conclusão](../CONCLUSION.md)). | — |
| ✅ **F0.2** Tela acesa | PAL-2 | Palco, Ensaio, projeção e monitor; canal nativo do app, sem pacote novo | P | Quinze minutos sem toque nos aparelhos da banda e a tela continua acesa. Ao sair, ela volta a apagar no tempo do aparelho. **Em 2026-12-25:** quinze minutos com o Palco aberto e sem toque. No emulador Android, programado para apagar em 30 s, a tela ficou acesa o tempo todo e apagou até 39 s depois de sair. No simulador iOS, que nunca apaga sozinho, o sistema registrou o pedido até o fim e o soltou ao sair. No macOS, o pedido também entra e sai. Falta conferir nos aparelhos da banda, no ensaio ([conclusão](../CONCLUSION.md)). | O pacote previsto (`wakelock_plus`) puxa o `dbus`, de licença MPL-2.0, que a regra do repositório recusa; por isso as chamadas são do próprio sistema |
| ✅ **F0.3** Nome da música e estado verdadeiro | PAL-3, PAL-4, PAL-10, PAL-12 | `song_reader_page.dart` | P | O nome aparece inteiro em 360, 375 e 393 px. Sem sessão, nenhum texto diz “Sincronizado”. **Em 2026-12-25:** o nome tinha 0 px nas três larguras e agora aparece inteiro, em até duas linhas e com letra de até 200%; sem rede, a barra diz “Só neste aparelho” ([conclusão](../CONCLUSION.md)). | — |
| ✅ **F0.4** Eventos na ordem da data | AGE-1, AGE-4, INI-1 | `agenda_page.dart`, `home_page.dart`, `bridge.rs` | M | O primeiro cartão é sempre o próximo evento. Repetir pergunta qual e quando, e nunca cria evento sem data. **Em 2026-12-25:** em 24 de dezembro o primeiro cartão era um casamento de fevereiro; agora é o próximo evento, também no Início e no Ensaio. Repetir pergunta qual e para quando, e o núcleo recusa cópia sem data ([conclusão](../CONCLUSION.md)). | — |
| ✅ **F0.5** Ensaio com os dados do evento | ENS-1 | `ensaio_page.dart` | P | Evento com capo 2 e 92 BPM abre no ensaio com capo 2 e 92 BPM. **Em 2026-12-25:** a prova ENS-1 foi de “capo null e BPM null” para “capo 2 e BPM 92” ([conclusão](../CONCLUSION.md)). | — |
| ✅ **F0.6** Editor de evento não perde trabalho | EDE-1, EDE-5 | `agenda_editor_page.dart` | P | Sair com mudança sempre pergunta: pela seta, pelo gesto e pelo Voltar do Android. **Em 2026-12-25:** a prova EDE-1 foi de “editor fechado sem pergunta” para “editor aberto”; no iPhone, o gesto não sai enquanto houver mudança, e a seta pergunta ([conclusão](../CONCLUSION.md)). | — |
| ✅ **F0.7** Remover com volta | BIB-2 | `library_page.dart` e `bridge.rs` | M | “Desfazer” devolve cifra, anotação e gravação. A pasta só some quando o aviso fecha. **Em 2026-12-25:** a pasta inteira volta byte a byte com “Desfazer”, e só é apagada quando o aviso fecha, dez segundos depois. Se o app fechar antes, a sobra sai na próxima abertura ([conclusão](../CONCLUSION.md)). | — |
| ✅ **F0.8** Pedido de entrada no topo | BAL-1 | `banda_page.dart` | P | Aprovar sem rolar, em 393×851 e em 375×667. **Em 2026-12-25:** “Aprovar” estava a 1.268 px do topo e agora termina a 273 px, preso no alto, nos dois celulares. Continua à vista com a lista rolada, com cinco pedidos e com letra a 200% ([conclusão](../CONCLUSION.md)). | — |
| ✅ **F0.9** Backup que sai do aparelho | BKP-1 | `backup_page.dart` | P | O backup termina em “Salvar em…”. Se a pessoa cancelar, a tela diz “só neste aparelho”. **Em 2026-12-25:** o backup abre “Salvar em…” sozinho; cancelar deixa um cartão que diz “só neste aparelho” e repete o botão; pessoas, contatos e formações voltam (1 de 1, antes 0 de 1), sem as chaves de aparelho ([conclusão](../CONCLUSION.md)). | — |
| ✅ **F0.10** Monitor sem botão de enfeite | MON-1, MON-4 | `monitor_de_projecao_page.dart` | P | Nenhum controle visível sem efeito. **Em 2026-12-25:** saíram “Slide preto”, “Limpar letra” e o cartão de telemetria. Só as duas setas se tocam, e a tela diz que elas não mudam o telão ([conclusão](../CONCLUSION.md)). | — |
| ✅ **F0.11** Nome da tela e Voltar | NAV-1, NAV-2 | `kentron_widgets.dart`, `menu_principal.dart` | P | Nas 28 telas o nome aparece em 360 px. O Voltar do Android passa pelo Início antes de sair. **Em 2026-12-25:** as barras de 29 telas mostram o nome inteiro em 360 px, nas três línguas; antes, 14 não diziam nada e cinco cortavam o nome. De qualquer área, o Voltar leva ao Início, e só de lá sai. A EVE-6 veio junto, porque os quatro ícones do evento não deixavam caber o nome ([conclusão](../CONCLUSION.md)). | — |
| ✅ **F0.12** Frases de erro | TRA-1, PAL-11 | um componente novo, usado em 39 avisos | M | Nenhuma mensagem mostra nome de classe, função ou caminho. **Em 2026-12-25:** 95 lugares em 27 telas punham o texto técnico na frase; hoje nenhum. Um teste lê o código de todas as telas e recusa a volta ([conclusão](../CONCLUSION.md)). | — |
| ✅ **F0.13** Cinco acertos pequenos | AGE-5, BIB-3, DAD-1, IMP-2, EST-3 | cinco telas, um acerto em cada | P | O último lápis é tocável, a página nova abre no topo, os nove campos rolam no iPhone 8, todo avançar tem verbo e “Excluir stems” sai de cima da cifra. **Em 2026-12-25:** o último lápis da Agenda sai de baixo do “Novo evento”; virar a página abre no topo; “Editar dados” é uma tela que rola, com o Salvar sempre à vista; o avançar da importação diz “Continuar”; e o que apaga stems foi para o menu do Estudo, o que deu 104 px à cifra no celular (240 → 344) ([conclusão](../CONCLUSION.md)). | — |

**Junto com a F0.9:** pessoas e formações não entravam no backup, embora a [ADR-0067](../adr/0067-identidade-local-pessoas-dispositivos-formacoes-e-administracao.md) §7 diga que entram. Corrigido em 2026-12-25 ([conclusão](../CONCLUSION.md)).

**Também na Fase 0, ✅ entregue em 2026-12-25:** no Estudo, os acordes que passam seguem a cifra salva, como pede a resposta 7. Antes o texto era o salvo, mas “Agora”, “Depois” e os diagramas vinham da análise da gravação. Trocar um acorde e salvar muda os três ([conclusão](../CONCLUSION.md)).

### Fase 1 · Palco

Ler e conduzir sem mirar na tela. Começou antes do ensaio, por decisão do dono em 2026-12-25. São 8 entregas e 15 achados.

| Entrega | Achados | Onde | Porte | Pronto quando | Depende de |
|---|---|---|---|---|---|
| ✅ **F1.1** Tamanho da letra | PAL-5, AJU-2 | `song_reader_page.dart`, `ajustes_page.dart` | M | Cinco tamanhos, com a letra em IBM Plex Sans e o acorde em JetBrains Mono, iguais em todo aparelho. A escolha continua depois de fechar o app. **Em 2026-12-25:** 16, 18, 21, 25 e 30 px; a escolha volta ao reabrir ([conclusão](../CONCLUSION.md)). | F0.1, acorde preso à sílaba |
| ✅ **F1.2** Virar sem mirar | PAL-6 | `song_reader_page.dart` | M | Tocar na metade de baixo, seta ou pedal avança meia página, e a última linha lida continua visível. **Em 2026-12-25:** toque, setas e teclas de pedal; 96 linhas lidas em três telas sem pular nenhuma. Falta um pedal físico ([conclusão](../CONCLUSION.md)). | — |
| ✅ **F1.3** Mais cifra na tela | PAL-7, PAL-9 | `song_reader_page.dart` | P | A cifra ocupa 70% da altura ou mais em 393×851 e 65% ou mais em 375×667. **Em 2026-12-25:** 74% e 67%; eram 67% e 58% ([conclusão](../CONCLUSION.md)). | — |
| ✅ **F1.4** Seguir com um toque | PAL-8 | `song_reader_page.dart`, `banda_page.dart` | M | Do Início ao palco, seguindo quem conduz, em 2 toques. **Em 2026-12-25:** de 6 para 2 toques, do Início até seguir quem conduz, sem rolar. Na tela Banda, “Seguir” fica com a F3.4 ([conclusão](../CONCLUSION.md)). | — |
| ✅ **F1.5** Avisar sem esconder a cifra | LID-1, LID-2, LID-3 | `song_reader_page.dart` | M | A folha de avisos cobre no máximo 40% da tela, e a estrofe em uso continua visível, em 393×851 e em 375×667. **Em 2026-12-25:** 40% em 393×851 e 30% em 375×667, com a primeira estrofe da música da foto inteira à vista ([conclusão](../CONCLUSION.md)). | — |
| ✅ **F1.6** Tela grande de verdade | GRD-1 | `song_reader_page.dart` | M | A música da foto cabe inteira em 1280×800, sem rolar. **Em 2026-12-25:** duas colunas; passavam 540 px da tela e agora nada passa. Em 1440×900 também cabe ([conclusão](../CONCLUSION.md)). | F0.1, acorde preso à sílaba |
| ✅ **F1.7** Quem acompanha e o que vem | GRD-2, GRD-3 | `song_reader_page.dart` | M | A lista mostra nome e estado, e muda quando um aparelho sai da rede. **Em 2026-12-25:** nome e cinco estados; a linha muda quando o aparelho para de responder e quando volta, em teste com rede simulada. Três próximas músicas com toque para pular ([conclusão](../CONCLUSION.md)). | Já é pendência registrada |
| ✅ **F1.8** Detalhes do palco | OUV-1, TRA-4, PAL-13 | `links_de_audio.dart`, `song_reader_page.dart` | P | A gravação do aparelho vem primeiro. Avisar, virar e aprovar vibram. A linha de quem toca só aparece quando ligada, e nunca no modo de direção. **Em 2026-12-25:** a gravação do aparelho é a primeira opção; avisar, virar e aprovar vibram, e a virada da banda não; a anotação nasce desligada e some para quem conduz ([conclusão](../CONCLUSION.md)). | — |

### Fase 2 · Achar e preparar

Menos toques entre a ideia e a lista pronta. Cuida do dia a dia de quem monta o domingo. São 13 entregas e 38 achados.

| Entrega | Achados | Onde | Porte | Pronto quando | Depende de |
|---|---|---|---|---|---|
| ✅ **F2.1** Busca na Biblioteca | BIB-1, BIB-9 | `library_page.dart` | M | Qualquer uma das 313 músicas em até 3 ações. **Em 2026-12-25:** Um campo de busca fica sempre no topo e procura por nome e artista, sem acento. O filtro e a ordem continuam valendo junto. Vazia, a tela oferece as mesmas origens do “Adicionar”. | Trecho da letra fica para depois: pede índice no núcleo |
| ✅ **F2.2** Linhas e filtros que se explicam | BIB-4, BIB-5, BIB-6, BIB-7 | `library_page.dart` | P | Nenhuma palavra cortada. A ordem em uso está escrita. ▶ aceso quer dizer que tem gravação. O “+” começa por importar áudio. **Em 2026-12-25:** Cada música tem o nome e, embaixo, artista, tom, BPM e compasso, sem corte; “sem cifra” vem escrito. ▶ aceso abre a gravação no Estudo. As etiquetas dizem o filtro e a ordem em uso. “Adicionar” pergunta “O que você tem em mãos?” e começa pelo áudio. Anexar foi para o ⋮. | — |
| ✅ **F2.3** Colar do jeito que vier | COL-1, COL-2, COL-3, COL-4 | leitor de cifra no núcleo, `library_page.dart` | M | As duas formas da mesma música dão os mesmos acordes. Título repetido pergunta antes de gravar. **Em 2026-12-25:** O texto entra em qualquer das duas formas: ChordPro ou o acorde em cima da letra, como os sites mostram. A tela diz quantos acordes leu e o tom, deixa corrigir título, artista e tom, mostra “Vai ficar assim” e, se o título já existe, pergunta se é a mesma música antes de gravar. O mesmo leitor vale para o arquivo `.txt`. COL-4 já tinha saído com “O que você tem em mãos?” (F2.2). | — |
| ✅ **F2.4** Montar o evento | EDE-2, EDE-3, EDE-4, EDE-7, EDE-8 | `agenda_editor_page.dart` | M | Seis músicas em até 18 ações, com Salvar sempre à vista. **Em 2026-12-25:** “Adicionar músicas” abre uma tela com busca, para marcar várias de uma vez, e elas entram na ordem em que se marcou. Só uma música fica com os campos abertos. “Salvar” fica na barra e “Quem toca” no rodapé. A lista mostra o nome em cima e artista e tom embaixo. “Âncora” e “Substituto” viraram “Aparelho principal” e “Reserva”. Medido: 18 ações para seis músicas (eram 36). | — |
| ✅ **F2.5** Agenda que responde | AGE-2, AGE-3, AGE-6, AGE-7 | `agenda_page.dart` | P | O próximo evento é o maior cartão. Nenhum ícone sem nome. **Em 2026-12-25:** o próximo evento é o maior cartão, com “Abrir no Modo Palco”, “Ensaiar” e as cifras que faltam. As ações raras foram para o ⋮, com o nome escrito, e o lápis passou para dentro do evento. O menor texto tem 13 px (eram 36 textos abaixo de 12). O horário aparece uma vez; o motivo, só quando outro evento corta o fim, como manda a ADR-0066. | F0.4, ordem da data |
| ✅ **F2.6** Evento legível no celular | EVE-1, EVE-2, EVE-3, EVE-4 | `evento_da_agenda_page.dart` | P | Tom, capo e BPM de cada música aparecem em 360 px, sem rolar de lado. A EVE-6 saiu na F0.11. **Em 2026-12-25:** cada música tem duas linhas: o nome e, embaixo, tom, capotraste, BPM e compasso, com a nota de transição e “sem cifra” quando for o caso. “Ensaiar” e “Abrir no Modo Palco” ficam presos embaixo. A pessoa diz quem é uma vez, e “Trocar” pergunta de novo. | — |
| ✅ **F2.7** Datas por extenso | EVE-5, EDE-6, REC-1, TRA-6 | uma função de data, usada em quatro telas | P | Nenhuma data aparece como 2026-12-27, nos três idiomas. **Em 2026-12-25:** uma função só, em `core_l10n`, usada no evento, no ensaio, no evento recebido, no editor, no histórico e na escolha da versão da banda. No editor, o campo digitado virou dois domingos a um toque e “Outra data”. O ano aparece só quando não é o atual. | — |
| ✅ **F2.8** Ensaio avulso | ENS-2, ENS-3 | `ensaio_page.dart` | P | Cinco músicas escolhidas em até 9 ações, com Iniciar sempre à vista. **Em 2026-12-25:** a busca procura por nome e artista, sem acento, e as músicas marcadas entram na ordem em que se marcou. O próximo evento fica no topo, e “Iniciar ensaio” não sai da tela nem com o teclado aberto. “Ensaiar” está no cartão do evento e no Início. Medido: 9 ações para cinco músicas (eram 47). | F2.1, o mesmo componente de busca |
| ✅ **F2.9** Evento recebido | REC-2 | `importar_agenda_page.dart` | P | A prévia lista cada música pelo nome, com “nova”, “igual” ou “diferente da sua”. **Em 2026-12-25:** A tela “Evento recebido” lista as músicas na ordem do evento, com nome, tom e “nova”, “igual à sua” ou “diferente da sua”. Só a diferente pede escolha, e desligada fica a sua versão. “Receber evento” fica no rodapé. | — |
| ✅ **F2.10** Projeção limpa | PRO-2 | `projection_page.dart` | P | Três segundos sem toque e só a letra fica na tela. **Em 2026-12-25:** os botões somem depois de 3 segundos e voltam ao tocar ou mover o cursor. A seta do teclado vira a letra sem mostrá-los. Com leitor de tela, ficam. | — |
| ✅ **F2.11** Ajustes pela ordem de uso | AJU-1, AJU-3, AJU-4 | `ajustes_page.dart` | P | Importar, Backup e Pessoas na primeira tela. **Em 2026-12-25:** Ajustes abre com “Músicas e dados”, depois “No palco”, “Exibição”, a banda, o compasso e o “Sobre”. Letra, notação, acidentes e idioma viraram uma linha cada, com o valor em uso; as alternativas abrem embaixo, ao tocar. Apagar as escolhas de compasso tem “Desfazer”. | — |
| ✅ **F2.12** Dados da música | DAD-2, DAD-3 | `library_page.dart` | P | “Completar” nunca troca o que foi digitado. **Em 2026-12-25:** “Completar” só preenche campo vazio e diz quais preencheu. Quando o arquivo traz outro título e outro artista, a tela mostra os dois e só troca no toque em “Usar estes”: o conserto de nomes invertidos continua a um toque. Álbum, ano, faixa, idioma, tradutor e obra original ficam em “Mais dados”, recolhido, com o que já está preenchido à vista. | — |
| ✅ **F2.13** Uma palavra para cada coisa | TRA-3 | textos dos três idiomas | P | “Obra” só aparece em direito autoral. **Em 2026-12-25:** “Obra” saiu dos textos em português e dos equivalentes em inglês e espanhol, e ficou só no relatório de uso e no campo “Obra original”, que tratam de direito autoral. “Modo Palco” virou “palco”, e “grupo” virou “banda”. A comparação de eventos passou a falar a língua da tela, com o nome da música no lugar do código. Âncora e sucessor continuam para a F3.5. | — |

### Fase 3 · Entrar e não perder

Quem chega acha a porta. Quem troca de aparelho não perde nada. Começa quando a banda crescer além de quem já conhece o app. São 9 entregas e 23 achados.

| Entrega | Achados | Onde | Porte | Pronto quando | Depende de |
|---|---|---|---|---|---|
| ✅ **F3.1** Primeiro uso por propósito (2026-12-26) | PRI-1, PRI-2, PRI-3, PRI-4, PRI-5, PRI-6 | `onboarding_page.dart` | M | Quem tem convite chega à câmera em 1 toque. As quatro respostas cabem em 375×667. | Antecipada pelo dono ([ADR-0070](../adr/0070-portao-e-escopo-do-alpha-da-banda.md), emenda 2) |
| ✅ **F3.2** Entrar pela câmera | ENT-1, ENT-2 | `banda_page.dart` | M | Ler o QR e confirmar o nome: nada mais antes do pedido. **Em 2026-12-26:** Sem banda, a tela diz para que ela serve e oferece dois caminhos: “Recebi um convite” e “Vou conduzir a banda”. “Ler o QR do convite” abre a câmera direto; depois, a pessoa só confirma o nome, e o número de quatro dígitos aparece na mesma tela. | — |
| ✅ **F3.3** Convidar e receber | BAL-2, BAL-4, BAL-5 | `banda_page.dart`, `enviar_a_banda.dart` | P | O convite sai por mensagem ou por QR. A cifra que chega tem nome, não código. **Em 2026-12-26:** “Convidar músico” abre o convite numa tela só dele, com o QR e “Enviar por mensagem”; quem recebe cola a mensagem inteira. Os pedidos entram no alto dessa tela, sem tirar o QR da frente do próximo. O que chega da banda aparece com o nome da música e de quem mandou. | — |
| ✅ **F3.4** Banda de quem participa | BAM-1 | `banda_page.dart` | M | “Seguir” aparece sempre que alguém conduz. **Em 2026-12-26:** Quando alguém conduz, a tela Banda abre com “Ana está no palco agora”, a música e “Seguir Ana”: um toque abre essa música, já acompanhando. Sem ninguém no palco, quem participa vê ali o próximo evento. | F1.4, seguir com um toque |
| ✅ **F3.5** Nomes dos papéis | BAL-3 | textos dos três idiomas | P | Nenhuma tela diz âncora ou sucessor, “Líder” só aparece como função da pessoa, e cada papel tem uma linha que explica. **Em 2026-12-26:** “Aparelho principal”, “Conduz” e “Reserva” no lugar de âncora, condutor e sucessor, nos três idiomas, cada um com uma linha que diz o que faz. “Líder” ficou só como função da pessoa. Um teste recusa a volta dos nomes antigos. | — |
| ✅ **F3.6** Pessoas em um toque | PES-1, PES-2, PES-3 | `comunidade_page.dart` | P | Cadastrar alguém só com o nome ou direto dos contatos. **Em 2026-12-26:** “Trazer dos contatos” vem primeiro e cria a pessoa na hora. Quem digita precisa só do nome; o que toca são etiquetas, e telefone, e-mail e permissões ficam em “Mais”. A lista abre por Ajustes, pela Banda e pelo “Quem toca” do evento, onde as pessoas se escolhem por toque. | — |
| ✅ **F3.7** Início que responde “e agora?” | INI-2, INI-3, INI-4 | `home_page.dart`, `tela_inicial.dart` | M | Nos sete dias antes de um evento, o app abre aqui. Cada toque abre exatamente o que foi tocado. O pedido de entrada aparece aqui: aprovar custa 2 toques. **Em 2026-12-26:** Com evento nos próximos sete dias o app abre no Início. O próximo evento vem em destaque, depois “Esperando por você” (pedidos de entrada, músicas sem cifra, backup atrasado) e “Continuar”, com as últimas músicas abertas. Aprovar um músico custa 2 toques. | — |
| ✅ **F3.8** Backup em um botão | BKP-2, BKP-3, BKP-4 | `backup_page.dart` | P | Backup em até 4 ações, sem rolar, com o tamanho à vista antes de gerar. A data do último aparece em três lugares. A tela diz que o arquivo não é cifrado (auditoria de 2026-12-25). **Em 2026-12-26:** De 51 ações para 4 (medido em `medicoes/ux`). O tamanho aparece no cartão, junto do botão. “Último backup há N dias” está em Backup, Ajustes e Início, e diz quando ele só existe neste aparelho. A tela avisa que o arquivo não tem senha. | F0.9, backup que sai do aparelho |
| ✅ **F3.9** Menu ou barra, à escolha | NAV-3 | `menu_principal.dart`, `ajustes_page.dart` | M | Em Ajustes, a pessoa escolhe menu ou barra inferior. Com a barra, mudar de área custa 1 toque. A escolha continua depois de fechar o app. **Em 2026-12-26:** Em Ajustes, “Trocar de área” oferece menu ou barra embaixo. Quem não mexer continua com o menu; na tela larga é sempre a barra, e a pergunta não aparece. | — |

### Fase 4 · Estudar e importar

Tirar uma música com uma mão no instrumento. Começa quando o palco estiver firme. São 6 entregas e 27 achados.

| Entrega | Achados | Onde | Porte | Pronto quando | Depende de |
|---|---|---|---|---|---|
| ✅ **F4.1** Estudo com a cifra grande | EST-1, EST-2, EST-4, EST-5, EST-6 | `study_page.dart` | M | A cifra ocupa 65% ou mais em 393×851 e 55% ou mais em 375×667. Voltar e avançar 5 s têm alvo de 48 px. Com stems, o que está tocando fica sempre escrito, e as sete opções de ouvir abrem em 1 toque. **Em 2026-12-26:** a cifra ocupa 70% em 393×851 e 62% em 375×667. O player desceu, com −5 s, +5 s e um botão só para o trecho; o que toca fica escrito e as sete opções abrem em 1 toque. Diagramas, afinação, capotraste e palhetada foram para “Ajustes do estudo”, e abrem ao lado da cifra na tela larga. | F0.1, acorde preso à sílaba |
| ✅ **F4.2** Importar áudio em língua de ensaio | IMP-1, IMP-3, IMP-4, IMP-5, IMP-6 | `audio_import_page.dart` | M | Um botão cheio por etapa. A cifra aparece antes do botão que salva. Ninguém lê “Parabéns” sem cifra. **Em 2026-12-26:** um botão cheio por etapa, a cifra inteira antes de “Salvar cifra” e “Parabéns” só com ela salva. Tom, andamento e compasso em três cartões; o resto em “Mais ferramentas”. A correção à mão passou a valer como digitada. | — |
| ✅ **F4.3** Editor de cifra | EDC-1, EDC-2, EDC-3, EDC-4, EDC-5 | `editor_de_cifra.dart` | M | Dez trocas e dez ↶ devolvem a cifra idêntica. Dá para corrigir uma palavra sem ver código. **Em 2026-12-26:** ↶ e ↷ para tudo, letra e partes sem código com o acorde preso à palavra, alvos de 52 px e os acordes da música primeiro. ChordPro e JSON em “Texto (avançado)”. Trocar o acorde de uma palavra com dois não apaga mais o outro. | — |
| ✅ **F4.4** Versões em palavras | HIS-1, HIS-2 | `revisoes_da_cifra_page.dart` | M | Dá para entender a diferença sem conhecer ChordPro. **Em 2026-12-26:** cada versão diz em frases o que mudou, “Comparar” e “Voltar para esta” à vista, e a comparação desenha só as linhas que mudam, como cifra. | — |
| ✅ **F4.5** Pasta, planilha e áudios | PAS-1, PAS-2, PAS-3, PLA-1, CAS-1, CAS-2, CAS-3 | três telas de importação | M | Nenhum caminho interno na tela. Só vem marcado o par com nome e duração. Parar mantém o que já entrou. **Em 2026-12-26:** nome da pasta e contagem, “Parar” que mantém o que entrou, uma linha por resultado com “Ver”, colunas da planilha à vista com modelo, e só o par com nome e duração vem marcado. | — |
| ✅ **F4.6** Projeção e Monitor | PRO-1, MON-2, MON-3 | `projection_page.dart`, `monitor_de_projecao_page.dart` | M | Toda estrofe cabe inteira, de 393 a 1920 px. Quem opera vê agora e depois. **Em 2026-12-26:** a letra é a maior em que a estrofe inteira cabe, de 320 a 1920 px; quem opera vê agora e depois, e os nomes de emissora saíram. | — |

### Fase 5 · Acabamento

As telas de consulta no mesmo nível das outras. Corre em paralelo, quando sobrar espaço. São 6 entregas e 15 achados.

| Entrega | Achados | Onde | Porte | Pronto quando | Depende de |
|---|---|---|---|---|---|
| ✅ **F5.1** Partitura (2026-12-26) | PAR-1, PAR-2, PAR-3 | `score_page.dart` | M | Todo controle com 48 px. Dois compassos por linha em pé, quatro deitado. | — |
| ✅ **F5.2** Linha do baixo com ritmo (2026-12-26) | BAI-1, BAI-2 | `linha_do_baixo_page.dart` | M | Cada nota no seu compasso, com a gravação tocando junto. | — |
| ✅ **F5.3** Dicionário e glossário (2026-12-26) | DIC-1, DIC-2, GLO-1, GLO-2 | `shapes.rs` e duas telas | P | D/F# mostra F#. Nenhum asterisco cru. | — |
| ✅ **F5.4** Stems e relatório de uso (2026-12-26) | STE-1, USO-1, USO-2 | `stems_page.dart`, `uso_page.dart` | M | Liberar espaço em 2 toques. O relatório diz quando cada música foi tocada. | — |
| ✅ **F5.5** Biblioteca em tela grande (2026-12-26) | BIB-8 | `library_page.dart` | M | Lista e música lado a lado a partir de 1000 px. | F2.1, busca |
| ✅ **F5.6** Cor e tamanho de texto (2026-12-26) | TRA-2, TRA-5 | `kentron_theme.dart` | P | Nenhum texto abaixo de 12 px. Dourado nunca é botão. | — |

## Ganho esperado

“Hoje” foi contado no app em execução, num celular de 393×851 com 313 músicas inventadas. “Proposta” foi contada nos mocks, então é projeção até a fase ser medida no app. As colunas das fases foram medidas com o mesmo instrumento: da 0 à 2 em 2026-12-25, a 3 e a 4 em 2026-12-26. Uma ação é um toque, uma rolagem ou uma palavra digitada.

| Tarefa | Ações hoje | Fase 0 | Fase 1 | Fase 2 | Fase 3 | Fase 4 | Proposta |
|---|---|---|---|---|---|---|---|
| Achar uma música no meio da lista | 42 | 25 | 25 | **3** | 3 | 3 | 3 |
| Fazer um backup | 54 | 54 | 55 | 51 | **4** | 4 | 4 |
| Ensaio avulso com 5 músicas | 47 | 47 | 47 | **9** | 9 | 9 | 9 |
| Montar evento com 6 músicas | 36 | 36 | 36 | **18** | 18 | 18 | 18 |
| Áudio até a cifra salva | 16 | não recontada | não recontada | não recontada | não recontada | **8** | 8 |
| Abrir o próximo evento seguindo a banda | 6 | 6 | **2** | 2 | 2 | 2 | 2 |
| Aprovar um músico | 4 | 3 | 3 | 3 | **2** | 2 | 2 |

A Fase 0 trata de confiança, não de atalho: as tarefas longas caem nas Fases 2 e 3. “Áudio até a cifra” é contada à mão no fluxo e fica para a fase que mexe nela (F4).

A Fase 1 mexe no Palco, e por isso só uma tarefa cai. “Abrir o próximo evento seguindo a banda” passou a ser contada a partir do Início. O backup ganhou uma rolagem, porque a tela de Ajustes cresceu com a seção “No palco”; a F3.8 o leva a 4 ações.

A Fase 2 leva três tarefas ao número do desenho: achar uma música, ensaio avulso e montar evento. As 51 ações do backup são quase todas a rolagem da lista da própria tela; a F3.8 cuida dela. Nas 167 cenas comparáveis com 2026-12-24, os textos cortados foram de 41 para 1, os estouros de 3 para 0, os botões sem nome de 19 para 4 e os textos abaixo de 12 px de 668 para 391 (325 deles no editor de cifra e na importação de áudio, que são da Fase 4). A altura da cifra no Palco e no Estudo não mudou.

A Fase 3 leva as duas que faltavam: o backup e a aprovação de um músico. Com isso, seis das sete tarefas estão no número do desenho; a sétima é da Fase 4. Entrar numa banda, que a auditoria não contou, é ler o QR e confirmar o nome. Nas 167 cenas comparáveis, nenhum texto sai cortado e nada estoura. Os textos abaixo de 12 px continuam em 391.

A Fase 4 leva a última: do áudio até a cifra salva são 8 toques, contados agora pelo instrumento, da Biblioteca e com a letra para depois. As sete tarefas estão no número do desenho. O Estudo passou a mostrar mais cifra do que o desenho previa. Nas 156 cenas comparáveis com 2026-12-24, os textos abaixo de 12 px foram de 603 para 49 (partitura, dicionário, glossário, Biblioteca larga e a lista de acordes do Estudo largo, todos na Fase 5), nenhum texto sai cortado e nada estoura.

A Fase 5 não muda essas contagens. Nas 153 cenas comparáveis com 2026-12-24, os textos abaixo de 12 px foram de 603 para 0, os textos com contraste abaixo de 4,5:1 de 74 para 27, nenhum texto sai cortado e nada estoura. Alvos de toque com 48 px ou mais: de 86% para 97%.

| Quanto da tela mostra a cifra | Hoje | Fase 0 | Fase 1 | Fase 4 | Proposta |
|---|---|---|---|---|---|
| Palco no celular (393×851) | 67% | 67% | **74%** | 74% | 71% |
| Palco no iPhone 8 (375×667) | 50% | 58% | **67%** | 67% | 69% |
| Palco no notebook (1440×900) | 75% | 75% | **80%** | 80% | 83% |
| Estudo no celular (393×851) | 28% | 40% | 40% | **70%** | 66% |
| Estudo no iPhone 8 (375×667) | 8% | 24% | 24% | **62%** | 57% |

No notebook e nos tablets a música da foto agora cabe inteira, em colunas: antes faltava rolar 440 px a 1440×900 e 540 px a 1280×800. No iPhone 8 o Palco ficou em 67%, abaixo dos 69% do desenho e acima dos 65% do aceite.

## Aceites

- **(a)** Cada entrega fecha com um teste que falha sem a mudança e passa com ela. Quando houver número, registra o antes e o depois.
- **(b)** Texto novo entra em pt-BR, en-US e es-419 no mesmo commit, com `pt_PT` e `es_ES` onde a forma mudar. A revisão das chaves novas foi aceita pelo responsável como **aceite assistido** na [E-011](E-011-prontidao-de-entrega-conformidade-e-registro.md) em 2026-12-25 (não é revisão nativa; en-US/es-419 seguem sem falante nativo declarado); o termo de uso foi dispensado (só e-mail de contato).
- **(c)** Tela mexida é conferida em 375×667, 393×851, tablet e 1440×900, sem texto cortado nem rolagem lateral.
- **(d)** A tela acesa (F0.2) é provada no emulador Android e conferida nos aparelhos durante o ensaio. No iOS, vale o simulador ([ADR-0070](../adr/0070-portao-e-escopo-do-alpha-da-banda.md) §1).
- **(e)** Nada do que a auditoria listou como ponto forte piora.
- **(f)** No fim de cada fase, as sete tarefas são contadas de novo no app, e a tabela acima ganha a coluna medida. A partir da Fase 1, três a cinco pessoas da banda repetem as tarefas delas.

## Pausa e retomada

- Se o ensaio for marcado antes do fim da Fase 0, entram primeiro as entregas que o roteiro usa: F0.1, F0.2, F0.3, F0.4, F0.5 e F0.8.
- A Fase 1 ia começar depois do ensaio. Em 2026-12-25 o dono mandou prosseguir (*"Sim, e prossiga com a próxima fase"*). O que o ensaio mostrar entra como ajuste do que já estiver pronto.
- Nenhuma entrega espera decisão do dono.

## Riscos abertos

- O ganho é projeção, e ninguém da banda foi observado usando o app. O ensaio é a primeira prova.
- Dez entregas mexem em `song_reader_page.dart` (F0.1, F0.3 e F1.1 a F1.8). Precisam ir uma de cada vez.
- Palco, Estudo, editor e importação desenham a cifra com o mesmo componente desde a F0.1. Um erro nele aparece em todas.
- F0.4, F0.7, F2.3 e F5.3 mexem no núcleo em Rust: pedem bindings novos e auditoria de segurança da ponte.
- A tela acesa (F0.2) foi provada em emulador e simulador, não nos aparelhos da banda. No Linux a tela ainda apaga, e no Windows só o código foi analisado.

## Como medir de novo

O instrumento da auditoria está no repositório, em [`apps/kentron_app/medicoes/ux/`](../../apps/kentron_app/medicoes/ux/medidor.dart). Usa as telas reais e a ponte real, com um acervo inventado. Não toca na biblioteca de quem roda e fica fora da suíte normal. Leva cerca de um minuto:

```bash
cd apps/kentron_app
flutter test medicoes/ux
```

No fim, imprime só o que mudou em relação a 2026-12-24, comparando com três tabelas guardadas: [medidas das 168 cenas](../audits/2026-12-24-auditoria-de-ux/medidas.csv), [ações por tarefa](../audits/2026-12-24-auditoria-de-ux/tarefas.csv) e [defeitos provados](../audits/2026-12-24-auditoria-de-ux/provas.csv). Defeito corrigido passa de “sim” para “não”. As fotos ficam em `build/ux/fotos/`. Desde a F0.1 cada acorde conta como um texto, então a contagem de textos das telas com cifra sobe sem que a tela tenha mais coisa.

## Encerramento

Ao concluir cada entrega: marcar a linha aqui e atualizar `docs/CONCLUSION.md`, `docs/PENDING.md` e `CHANGELOG.md`. O épico fecha com as seis fases medidas, ou quando o dono descartar o que sobrar, com o motivo registrado.
