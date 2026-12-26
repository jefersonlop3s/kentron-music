// Plano: fases e entregas. entrega = [nome, GAPs que fecha, onde mexe, porte, pronto quando, depende de]
const FASES = [
  { n: 0, nome: 'Confiança', quando: 'Antes do ensaio da banda',
    alvo: 'Nada no app pode mentir, apagar ou sumir no meio de um ensaio.',
    e: [
      ['Acorde preso à sílaba', 'PAL1', 'song_reader_page.dart e um componente novo', 'M', 'De 320 a 1440 px de largura e com letra de 100% a 200%, cada acorde começa na mesma posição da sua sílaba. Vira teste automático.', ''],
      ['Tela acesa', 'PAL2', 'Palco, Ensaio, projeção e o canal nativo do app', 'P', 'Quinze minutos sem toque nos aparelhos da banda e a tela continua acesa. Ao sair, ela volta a apagar no tempo do aparelho.', 'Licença do pacote passa na regra do repositório'],
      ['Nome da música e estado verdadeiro', 'PAL3 PAL4 PAL10 PAL12', 'song_reader_page.dart', 'P', 'O nome aparece inteiro em 360, 375 e 393 px. Sem sessão, nenhum texto diz “Sincronizado”.', ''],
      ['Eventos na ordem da data', 'AGE1 AGE4 INI1', 'agenda_page.dart, home_page.dart, bridge.rs', 'M', 'O primeiro cartão é sempre o próximo evento. Repetir pergunta qual e quando, e nunca cria evento sem data.', ''],
      ['Ensaio com os dados do evento', 'ENS1', 'ensaio_page.dart', 'P', 'Evento com capo 2 e 92 BPM abre no ensaio com capo 2 e 92 BPM.', ''],
      ['Editor de evento não perde trabalho', 'EDE1 EDE5', 'agenda_editor_page.dart', 'P', 'Sair com mudança sempre pergunta: pela seta, pelo gesto e pelo Voltar do Android.', ''],
      ['Remover com volta', 'BIB2', 'library_page.dart e bridge.rs', 'M', '“Desfazer” devolve cifra, anotação e gravação. A pasta só some quando o aviso fecha.', ''],
      ['Pedido de entrada no topo', 'BAL1', 'banda_page.dart', 'P', 'Aprovar sem rolar, em 393×851 e em 375×667.', ''],
      ['Backup que sai do aparelho', 'BKP1', 'backup_page.dart', 'P', 'O backup termina em “Salvar em…”. Se a pessoa cancelar, a tela diz “só neste aparelho”.', ''],
      ['Monitor sem botão de enfeite', 'MON1 MON4', 'monitor_de_projecao_page.dart', 'P', 'Nenhum controle visível sem efeito.', ''],
      ['Nome da tela e Voltar', 'NAV1 NAV2', 'kentron_widgets.dart, menu_principal.dart', 'P', 'Nas 28 telas o nome aparece em 360 px. O Voltar do Android passa pelo Início antes de sair.', ''],
      ['Frases de erro', 'TRA1 PAL11', 'um componente novo, usado em 39 avisos', 'M', 'Nenhuma mensagem mostra nome de classe, função ou caminho.', ''],
      ['Cinco acertos pequenos', 'AGE5 BIB3 DAD1 IMP2 EST3', 'cinco telas, um acerto em cada', 'P', 'O último lápis é tocável, a página nova abre no topo, os nove campos rolam no iPhone 8, todo avançar tem verbo e “Excluir stems” sai de cima da cifra.', ''],
    ] },
  { n: 1, nome: 'Palco', quando: 'Depois do ensaio, com o que ele mostrar',
    alvo: 'Ler e conduzir sem mirar na tela.',
    e: [
      ['Tamanho da letra', 'PAL5 AJU2', 'song_reader_page.dart, ajustes_page.dart', 'M', 'Cinco tamanhos, com a letra em IBM Plex Sans e o acorde em JetBrains Mono, iguais em todo aparelho. A escolha continua depois de fechar o app.', 'F0.1, acorde preso à sílaba'],
      ['Virar sem mirar', 'PAL6', 'song_reader_page.dart', 'M', 'Tocar na metade de baixo, seta ou pedal avança meia página, e a última linha lida continua visível.', ''],
      ['Mais cifra na tela', 'PAL7 PAL9', 'song_reader_page.dart', 'P', 'A cifra ocupa 70% da altura ou mais em 393×851 e 65% ou mais em 375×667.', ''],
      ['Seguir com um toque', 'PAL8', 'song_reader_page.dart, banda_page.dart', 'M', 'Do Início ao palco, seguindo quem conduz, em 2 toques.', ''],
      ['Avisar sem esconder a cifra', 'LID1 LID2 LID3', 'song_reader_page.dart', 'M', 'A folha de avisos cobre no máximo 40% da tela, e a estrofe em uso continua visível, em 393×851 e em 375×667.', ''],
      ['Tela grande de verdade', 'GRD1', 'song_reader_page.dart', 'M', 'A música da foto cabe inteira em 1280×800, sem rolar.', 'F0.1, acorde preso à sílaba'],
      ['Quem acompanha e o que vem', 'GRD2 GRD3', 'song_reader_page.dart', 'M', 'A lista mostra nome e estado, e muda quando um aparelho sai da rede.', 'Já é pendência registrada'],
      ['Detalhes do palco', 'OUV1 TRA4 PAL13', 'links_de_audio.dart, song_reader_page.dart', 'P', 'A gravação do aparelho vem primeiro. Avisar, virar e aprovar vibram. A linha de quem toca só aparece quando ligada, e nunca no modo de direção.', ''],
    ] },
  { n: 2, nome: 'Achar e preparar', quando: 'O dia a dia de quem monta o domingo',
    alvo: 'Menos toques entre a ideia e a lista pronta.',
    e: [
      ['Busca na Biblioteca', 'BIB1 BIB9', 'library_page.dart', 'M', 'Qualquer uma das 313 músicas em até 3 ações.', 'Trecho da letra fica para depois: pede índice no núcleo'],
      ['Linhas e filtros que se explicam', 'BIB4 BIB5 BIB6 BIB7', 'library_page.dart', 'P', 'Nenhuma palavra cortada. A ordem em uso está escrita. ▶ aceso quer dizer que tem gravação. O “+” começa por importar áudio.', ''],
      ['Colar do jeito que vier', 'COL1 COL2 COL3 COL4', 'leitor de cifra no núcleo, library_page.dart', 'M', 'As duas formas da mesma música dão os mesmos acordes. Título repetido pergunta antes de gravar.', ''],
      ['Montar o evento', 'EDE2 EDE3 EDE4 EDE7 EDE8', 'agenda_editor_page.dart', 'M', 'Seis músicas em até 18 ações, com Salvar sempre à vista.', ''],
      ['Agenda que responde', 'AGE2 AGE3 AGE6 AGE7', 'agenda_page.dart', 'P', 'O próximo evento é o maior cartão. Nenhum ícone sem nome.', 'F0.4, ordem da data'],
      ['Evento legível no celular', 'EVE1 EVE2 EVE3 EVE4 EVE6', 'evento_da_agenda_page.dart', 'P', 'Tom, capo e BPM de cada música aparecem em 360 px, sem rolar de lado.', ''],
      ['Datas por extenso', 'EVE5 EDE6 REC1 TRA6', 'uma função de data, usada em quatro telas', 'P', 'Nenhuma data aparece como 2026-12-27, nos três idiomas.', ''],
      ['Ensaio avulso', 'ENS2 ENS3', 'ensaio_page.dart', 'P', 'Cinco músicas escolhidas em até 9 ações, com Iniciar sempre à vista.', 'F2.1, o mesmo componente de busca'],
      ['Evento recebido', 'REC2', 'importar_agenda_page.dart', 'P', 'A prévia lista cada música pelo nome, com “nova”, “igual” ou “diferente da sua”.', ''],
      ['Projeção limpa', 'PRO2', 'projection_page.dart', 'P', 'Três segundos sem toque e só a letra fica na tela.', ''],
      ['Ajustes pela ordem de uso', 'AJU1 AJU3 AJU4', 'ajustes_page.dart', 'P', 'Importar, Backup e Pessoas na primeira tela.', ''],
      ['Dados da música', 'DAD2 DAD3', 'library_page.dart', 'P', '“Completar” nunca troca o que foi digitado.', ''],
      ['Uma palavra para cada coisa', 'TRA3', 'textos dos três idiomas', 'P', '“Obra” só aparece em direito autoral.', ''],
    ] },
  { n: 3, nome: 'Entrar e não perder', quando: 'Quando a banda crescer além de quem já conhece o app',
    alvo: 'Quem chega acha a porta. Quem troca de aparelho não perde nada.',
    e: [
      ['Primeiro uso por propósito', 'PRI1 PRI2 PRI3 PRI4 PRI5 PRI6', 'onboarding_page.dart', 'M', 'Quem tem convite chega à câmera em 1 toque. As quatro respostas cabem em 375×667.', 'Fim do alpha da banda'],
      ['Entrar pela câmera', 'ENT1 ENT2', 'banda_page.dart', 'M', 'Ler o QR e confirmar o nome: nada mais antes do pedido.', ''],
      ['Convidar e receber', 'BAL2 BAL4 BAL5', 'banda_page.dart, enviar_a_banda.dart', 'P', 'O convite sai por mensagem ou por QR. A cifra que chega tem nome, não código.', ''],
      ['Banda de quem participa', 'BAM1', 'banda_page.dart', 'M', '“Seguir” aparece sempre que alguém conduz.', 'F1.4, seguir com um toque'],
      ['Nomes dos papéis', 'BAL3', 'textos dos três idiomas', 'P', 'Nenhuma tela diz âncora ou sucessor, “Líder” só aparece como função da pessoa, e cada papel tem uma linha que explica.', ''],
      ['Pessoas em um toque', 'PES1 PES2 PES3', 'comunidade_page.dart', 'P', 'Cadastrar alguém só com o nome ou direto dos contatos.', ''],
      ['Início que responde “e agora?”', 'INI2 INI3 INI4', 'home_page.dart, tela_inicial.dart', 'M', 'Nos sete dias antes de um evento, o app abre aqui. Cada toque abre exatamente o que foi tocado. O pedido de entrada aparece aqui: aprovar custa 2 toques.', ''],
      ['Backup em um botão', 'BKP2 BKP3 BKP4', 'backup_page.dart', 'P', 'Backup em até 4 ações, sem rolar, com o tamanho à vista antes de gerar. A data do último aparece em três lugares.', 'F0.9, backup que sai do aparelho'],
      ['Menu ou barra, à escolha', 'NAV3', 'menu_principal.dart, ajustes_page.dart', 'M', 'Em Ajustes, a pessoa escolhe menu ou barra inferior. Com a barra, mudar de área custa 1 toque. A escolha continua depois de fechar o app.', ''],
    ] },
  { n: 4, nome: 'Estudar e importar', quando: 'Quando o palco estiver firme',
    alvo: 'Tirar uma música com uma mão no instrumento.',
    e: [
      ['Estudo com a cifra grande', 'EST1 EST2 EST4 EST5 EST6', 'study_page.dart', 'M', 'A cifra ocupa 65% ou mais em 393×851 e 55% ou mais em 375×667. Voltar e avançar 5 s têm alvo de 48 px. Com stems, o que está tocando fica sempre escrito, e as sete opções de ouvir abrem em 1 toque.', 'F0.1, acorde preso à sílaba'],
      ['Importar áudio em língua de ensaio', 'IMP1 IMP3 IMP4 IMP5 IMP6', 'audio_import_page.dart', 'M', 'Um botão cheio por etapa. A cifra aparece antes do botão que salva. Ninguém lê “Parabéns” sem cifra.', ''],
      ['Editor de cifra', 'EDC1 EDC2 EDC3 EDC4 EDC5', 'editor_de_cifra.dart', 'M', 'Dez trocas e dez ↶ devolvem a cifra idêntica. Dá para corrigir uma palavra sem ver código.', ''],
      ['Versões em palavras', 'HIS1 HIS2', 'revisoes_da_cifra_page.dart', 'M', 'Dá para entender a diferença sem conhecer ChordPro.', ''],
      ['Pasta, planilha e áudios', 'PAS1 PAS2 PAS3 PLA1 CAS1 CAS2 CAS3', 'três telas de importação', 'M', 'Nenhum caminho interno na tela. Só vem marcado o par com nome e duração. Parar mantém o que já entrou.', ''],
      ['Projeção e Monitor', 'PRO1 MON2 MON3', 'projection_page.dart, monitor_de_projecao_page.dart', 'M', 'Toda estrofe cabe inteira, de 393 a 1920 px. Quem opera vê agora e depois.', ''],
    ] },
  { n: 5, nome: 'Acabamento', quando: 'Em paralelo, quando sobrar espaço',
    alvo: 'As telas de consulta no mesmo nível das outras.',
    e: [
      ['Partitura', 'PAR1 PAR2 PAR3', 'score_page.dart', 'M', 'Todo controle com 48 px. Dois compassos por linha em pé, quatro deitado.', ''],
      ['Linha do baixo com ritmo', 'BAI1 BAI2', 'linha_do_baixo_page.dart', 'M', 'Cada nota no seu compasso, com a gravação tocando junto.', ''],
      ['Dicionário e glossário', 'DIC1 DIC2 GLO1 GLO2', 'shapes.rs e duas telas', 'P', 'D/F# mostra F#. Nenhum asterisco cru.', ''],
      ['Stems e relatório de uso', 'STE1 USO1 USO2', 'stems_page.dart, uso_page.dart', 'M', 'Liberar espaço em 2 toques. O relatório diz quando cada música foi tocada.', ''],
      ['Biblioteca em tela grande', 'BIB8', 'library_page.dart', 'M', 'Lista e música lado a lado a partir de 1000 px.', 'F2.1, busca'],
      ['Cor e tamanho de texto', 'TRA2 TRA5', 'kentron_theme.dart', 'P', 'Nenhum texto abaixo de 12 px. Dourado nunca é botão.', ''],
    ] },
];

// Tarefas medidas: ação = toque, rolagem ou palavra digitada.
const TAREFAS = [
  ['Achar uma música no meio da lista', 42, 3, '7 toques e 35 rolagens até a música 157 de 313', 'tocar na busca, digitar uma palavra, tocar no resultado'],
  ['Fazer um backup', 54, 4, '4 toques e 50 rolagens', 'menu, Ajustes, Backup, “Fazer backup agora”'],
  ['Ensaio avulso com 5 músicas', 47, 9, '9 toques e 38 rolagens', 'Ensaiar, cinco marcações com busca e Iniciar'],
  ['Montar evento com 6 músicas', 36, 18, '24 toques, 5 rolagens e 7 digitações', 'nome, data, hora, seleção em lote e Salvar'],
  ['Áudio até a cifra salva', 16, 8, '13 toques e 3 rolagens, contados no fluxo', 'arquivo, conferir, letra depois, salvar'],
  ['Abrir o próximo evento seguindo a banda', 6, 2, '6 toques', 'Abrir no palco, Seguir'],
  ['Aprovar um músico', 4, 2, '3 toques e 1 rolagem', '“Ver” no Início e Aprovar'],
];

// Quanto da altura da tela mostra cifra: [aparelho, largura, altura, hoje [y, h], proposta [y, h]]
const JANELAS = [
  ['Palco no celular', 393, 851, [172, 569], [166, 608]],
  ['Palco no iPhone 8', 375, 667, [172, 335], [132, 458]],
  ['Palco no notebook', 1440, 900, [116, 674], [72, 743]],
  ['Estudo no celular', 393, 851, [611, 240], [136, 565]],
  ['Estudo no iPhone 8', 375, 667, [611, 56], [136, 381]],
];

// Roteiro do ensaio da banda × o que hoje pode estragar a medida: [passo, risco, GAPs, o que fazer até lá]
const ENSAIO = [
  ['Criar a banda, entrar por QR, aprovar', '“Aprovar” está fora da tela, e quem chega não acha onde ler o QR.', 'BAL1 ENT1 ENT2 PRI1', 'A Fase 0 põe o pedido no topo. Para entrar, mostre o caminho antes: Banda, Entrar em outro grupo, Ler o QR.'],
  ['Seguir quem conduz por três trocas de música', 'Sem toque, a tela apaga no tempo do aparelho, e ele pode sair da rede. “Sincronizado” aparece mesmo sem sessão.', 'PAL2 PAL4', 'A Fase 0 resolve.'],
  ['Alguém não tem a música', 'Quem conduz vê quantos acompanham, não quem ficou para trás.', 'GRD2 LID3', 'A Fase 1 resolve: a lista diz o nome de quem está sem a música.'],
  ['Receber cifra e evento da banda', 'A agenda abre fora de ordem, e o aviso traz o código da música no lugar do nome.', 'AGE1 INI1 BAL4', 'A Fase 0 resolve a ordem. O nome da música vem na Fase 3.'],
  ['Tocar no tom do evento', 'Pelo Ensaio, capotraste e BPM chegam vazios. Na quebra de linha, o acorde cai na sílaba errada.', 'ENS1 PAL1', 'A Fase 0 resolve.'],
  ['Remover alguém e passar a liderança', '“Âncora” e “sucessor” pedem explicação na hora.', 'BAL3', 'Fica para a Fase 3. No dia, explique antes: sucessor é quem assume se o aparelho principal falhar.'],
];

// Respostas do dono em 2026-12-25: [pergunta, resposta, o que passa a valer, GAPs]
const DECISOES = [
  ['Barra inferior também no celular?', 'De opção de exibição em ajustes. O usuário decide', 'Ajustes ganha a escolha entre menu e barra. Quem não mexer continua com o menu. Em tela larga, a barra fica como está.', 'NAV3'],
  ['Abrir no Início quando há evento próximo?', 'Sim, bacana e traz informações relevantes', 'Nos sete dias antes de um evento, o app abre no Início; fora disso, na Biblioteca. O toque abre o que foi tocado, e as músicas são as últimas abertas.', 'INI4 INI2 INI3'],
  ['Importar áudio também no “+” da Biblioteca?', 'Boa, concordo', 'Vira o primeiro item do “+”. A entrada em Ajustes continua.', 'BIB7'],
  ['A sua anotação aparece no Palco?', 'Sim, vale a pena e é útil ao músico.. podemos ter informações que o modo maestro/direção não mostraria', 'Uma linha acima da cifra, desligada até a pessoa querer. É de quem toca: o modo de direção não a mostra. Começa pela anotação e pelo instrumento no evento.', 'PAL13'],
  ['“Aparelho principal”, “reserva” e “música” no lugar de “âncora”, “sucessor” e “obra”?', 'Sim.. melhor opções que os nomes de hoje', 'Mudam só os textos. “Líder” continua sendo a função da pessoa. Código, protocolo e ADRs não mudam.', 'BAL3 EDE8 TRA3'],
  ['A letra no palco em IBM Plex Sans?', 'Essa fonte de letra é universal para qualquer s.o., podemos redistribuir junto ou todos os s.o. já possuem hoje em dia? Se não houver, qual a substitui?', 'Nenhum sistema traz essa fonte, mas ela já vai dentro do app, e a licença permite. Fica igual em todo aparelho, sem substituta. Os acordes ficam em JetBrains Mono, que também já vai junto.', 'PAL5'],
  ['Na importação, ver a cifra antes de salvar?', 'Sim, acho importante.. salvar uma cifra também deve-se ser a exibida no modo estudo e nos acordes que são percorridos.', 'A cifra aparece na etapa, antes do botão que salva. E a cifra salva passa a mandar no Estudo inteiro: hoje o texto é o salvo, mas os acordes que passam vêm da análise.', 'IMP1'],
  ['Player do Estudo embaixo, no celular?', 'Sim, só não podemos perder as opções de ouvir as stems', 'O player desce para o alcance do polegar. O que está tocando fica sempre escrito acima da cifra, e um toque abre as sete opções de ouvir.', 'EST1'],
  ['No celular, os avisos numa folha sobre a metade de baixo?', 'Excelente, vamos mudar pois é usabilidade e eu não tinha está noção/visão e meu receio era não enchergar a cifra que é o principal', 'Folha só para quem conduz e só enquanto escolhe. Ela cobre no máximo 40% da tela, para a estrofe em uso continuar à vista, inclusive no iPhone 8.', 'LID1 LID2'],
  ['“Entrar na minha banda” na primeira tela?', 'Faz total sentido também. Recomendado', 'Entra depois do alpha. Até lá, a primeira abertura fica como está.', 'PRI1'],
];
