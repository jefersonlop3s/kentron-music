// Avaliação: Tocar e Preparar. gaps = [gravidade, problema, evidência, correção, fase, porte, depende de decisão?]
// fn = Função | onde está hoje | fica, muda, sai ou entra | o que fazer e por quê
const T = [];
T.push({ g: 'Tocar', id: 'PAL', nome: 'Palco', arq: 'song_reader_page.dart',
  veredito: 'A cifra é boa de ler, mas a tela pede a mão do músico: apaga, esconde o nome da música, solta o acorde da sílaba e só rola com o dedo.',
  pensa: 'As duas mãos no instrumento, o aparelho a um metro, pouca luz. A pessoa quer três respostas sem tocar na tela: que música é, que acorde cai nesta sílaba e o que vem depois.',
  bom: 'Contraste alto, tom e capotraste à vista, seções em dourado e fundo preto total quando se pede.',
  hoje: [['palco-evento-cel', 'Hoje, no celular', [[3, 132, 56], [7, 84, 26], [12, 24, 28], [9, 112, 92], [1, 66, 483], [5, 368, 236], [6, 368, 690], [4, 30, 792], [8, 160, 792]]]],
  prop: [['palco', 'Proposta, no celular'], ['palcoI8', 'Proposta, no iPhone 8']],
  gaps: [
    [4, 'O acorde sai da sílaba quando a linha quebra', 'Acordes e letra são dois textos separados [[song_reader_page.dart:1638]]. Na foto, o E de “conversa” cai sobre “Quem”. Em 7 cifras reais, 7 de 95 linhas (7%) trocam acorde de lugar em 393 px; no iPhone 8 são 11 (12%).', 'O acorde vira parte da sílaba: se a linha quebra, os dois descem juntos.', 0, 'M'],
    [4, 'Nada mantém a tela ligada', 'Nenhuma chamada no app nem nos projetos Android, iOS, macOS e Windows (busca: zero). O protótipo prometia “WakeLock ativo” [[preview/screens/stage_screen.dart:559]]. Sem toque, vale o tempo de tela do aparelho.', 'Manter a tela ligada em Palco, Ensaio e Projeção; ao sair, tudo volta ao normal.', 0, 'P'],
    [3, 'O nome da música some no celular', 'A barra leva voltar, próxima, contador e quatro ícones; em 393 e 375 px não sobra espaço para o título [[song_reader_page.dart:1069]].', 'Título na barra e, embaixo, “1 de 6 · Seguindo Ana”. Ouvir, Projetar, Monitor e Enviar à banda vão para o menu ⋮.', 0, 'P'],
    [3, 'Diz “Sincronizado” sem rede nenhuma', 'É o estado inicial, mesmo sem sessão [[song_reader_page.dart:1560]]. Num ensaio, vira resultado falso.', 'Dizer o que acontece: “Só neste aparelho”, “Seguindo Ana”, “Conduzindo, 3 músicos” ou “Sem sinal há 12 s”.', 0, 'P'],
    [3, 'A letra tem um tamanho só', '16 px fixos [[song_reader_page.dart:35]], sem ajuste em lugar nenhum do app.', 'Botão Aa com cinco tamanhos, lembrado por aparelho.', 1, 'M'],
    [3, 'Ler até o fim exige soltar o instrumento', 'A música da foto passa 905 px da tela; no iPhone 8, 1.187 px. Não há rolagem automática, toque na borda nem pedal; as setas do teclado só funcionam na Projeção. A rolagem por compasso está no roadmap, na R3 [[ROADMAP.md:195]].', 'Começar pelo barato: tocar na metade de baixo avança meia página; pedal e setas fazem o mesmo. A rolagem por compasso continua na R3.', 1, 'M'],
    [2, 'Próxima, anterior e contador aparecem duas vezes', 'Na barra e no rodapé. A cifra fica com 67% da altura no celular, 50% no iPhone 8 e 35% com o aparelho deitado.', 'Um rodapé de uma linha, com o nome da próxima música. No mock, a cifra fica com 71% no celular (75% sem a nota) e 69% no iPhone 8.', 1, 'P'],
    [3, 'Entrar na sessão é um diálogo a cada vez', 'Rede, ler o texto, Entrar [[song_reader_page.dart:929]]. Do Início até seguir a banda são 6 toques.', 'Quem já está na banda vê “Ana está no palco · Seguir” e entra com um toque.', 1, 'M'],
    [2, 'Trocar o tom não deixa marca', 'Depois da troca, nada mostra o tom original nem como voltar [[song_reader_page.dart:1235]].', '“Tom A · orig. G” e “Voltar ao original” no topo da lista.', 1, 'P'],
    [2, '“Abrir no Modo Palco” não abre no modo palco', 'Abre a leitura comum; o fundo preto é outro toque, na lua [[song_reader_page.dart:254]].', 'Entrar já com fundo preto.', 0, 'P'],
    [2, 'O erro mostra código', 'Quando Ouvir ou os links falham, a frase começa com “Closure: (String) => String” [[song_reader_page.dart:343]].', 'Frase curta com o que fazer.', 0, 'P'],
    [2, 'O botão de voltar não tem nome', 'O leitor de tela encontra um botão sem rótulo nas 16 capturas do Palco.', 'Rótulo “Voltar”.', 0, 'P'],
    [1, 'A sua anotação não aparece no palco', 'Ela vive só no Estudo, como a ADR-0060 decidiu.', 'Uma linha acima da cifra, desligada até a pessoa querer. É de quem toca: o modo de direção não a mostra.', 1, 'P', 1],
  ],
  fn: `Voltar | topo, 1º ícone, 48×48 | muda | Ganha nome para o leitor de tela.
Próxima (de cima) | topo, 2º ícone, 48×48 | sai | Repete a do rodapé e toma o lugar do nome da música.
Contador 1/6 | topo, no meio | muda | Desce para baixo do título, junto do estado da sessão.
Ouvir | topo, 48×48 | muda | Vai para o ⋮. No meio da apresentação ninguém abre a gravação.
Monitor de projeção | topo, 48×48 | muda | Vai para o ⋮.
Projetar | topo, 48×48 | muda | Vai para o ⋮.
Enviar à banda | topo, 48×48, só para quem está numa banda | muda | Vai para o ⋮, com o nome por extenso.
Contraste (lua) | topo, 48×48 | sai | O palco já abre preto; quem quer claro escolhe no Aa.
Tom | segunda linha, 45×48 | muda | Alvo maior, com o tom original ao lado.
Compasso e BPM | segunda linha | fica | Valores certos, no lugar certo.
Capotraste | terceira linha | muda | Sobe para a linha do tom e devolve 36 px à cifra.
Anterior | rodapé, à esquerda | muda | Só a seta, com 56 px.
Próxima (de baixo) | rodapé, à direita, 105×48 | muda | Vira o maior botão da tela e diz o nome da música seguinte.
Estado da sessão | rodapé, texto de 11 px | muda | Sobe para baixo do título, com o nome de quem conduz.
Rede | rodapé, 64×48 | muda | Tocar no estado abre “Seguir”, “Conduzir”, “Pausar” e “Desligar sync”.
Pausar | rodapé, 69×48 | muda | No menu do estado. Virar a página sozinho também pausa, e aparece “Voltar a seguir”.
Desligar sync | rodapé, 110×48 | muda | No menu do estado, com o mesmo nome.
Tamanho da letra | não existe | entra | Botão Aa na barra.
Meia página por toque, pedal ou seta | não existe | entra | Vira a página sem mirar.` });
T.push({ g: 'Tocar', id: 'LID', nome: 'Palco de quem lidera', arq: 'song_reader_page.dart',
  veredito: 'Avisar a banda funciona, mas toma a tela na hora em que a cifra mais importa.',
  pensa: 'Quem lidera decide em um segundo, tocando e cantando: “repete o refrão”. Precisa de um alvo grande, sem ler lista, e de saber se a banda recebeu.',
  bom: 'Os sete avisos são curtos e falam de música, não de sistema.',
  ordem: 'h0 h1 p0 p1',
  hoje: [['palco-lider-cel', 'Hoje, conduzindo', [[1, 372, 790], [3, 160, 750]]], ['palco-lider-cel-cues', 'Hoje, avisando a banda', [[2, 316, 282]]]],
  prop: [['palcoLider', 'Proposta, avisando a banda'], ['palcoLiderI8', 'Proposta, no iPhone 8']],
  gaps: [
    [2, 'Duas fileiras de botões comem a cifra', 'A janela da cifra cai para 495 de 851 px no celular e 311 de 667 no iPhone 8. Com um aviso no ar, 285 px (43%).', 'Um botão “Avisar” abre uma folha baixa; a cifra continua visível em cima.', 1, 'M', 1],
    [2, 'O diálogo de avisos cobre a cifra', 'Sete linhas de 280×36 px no meio da tela.', 'Folha na metade de baixo, botões de 56 px em duas colunas. Na tela dividida os avisos continuam fixos, como você já decidiu.', 1, 'M', 1],
    [2, '“0 em sync” não ajuda quem lidera', 'O aviso enviado responde “0 ACK”.', '“3 de 4 acompanham”; um toque mostra quem falta.', 1, 'P'],
  ],
  fn: `Cue | rodapé, 64×48 | muda | Vira “Avisar”, a palavra que a banda usa.
Talkback | rodapé, 82×48 | muda | Vira “Escrever…”, último botão da mesma folha.
Banda completa, Repetir refrão, Só teclado, A capella | diálogo, linhas de 36 px | muda | 56 px, com ícone e sem rolar.
Ponte direta, Espontâneo/vamp, Corte seco | diálogo, linhas de 36 px | muda | Nomes curtos: “Direto à ponte”, “Vamp”, “Corte seco”.
Aviso no ar | faixa no topo, largura toda | fica | É o que o DESIGN.md pede e se lê de longe.
“Próxima: Rio de Quinta” | quarta linha | sai | O nome já está no botão do rodapé.
“0 em sync” | rodapé, 11 px | muda | Vira frase com número de pessoas.` });
T.push({ g: 'Tocar', id: 'GRD', nome: 'Palco no tablet e no notebook', arq: 'song_reader_page.dart',
  veredito: 'A tela grande ganha margem vazia em vez de música.',
  pensa: 'Tablet na estante ou notebook de quem lidera. A pessoa espera ver a música inteira sem rolar e, se conduz, o que cada músico está vendo.',
  bom: 'O painel de avisos com teclas de 1 a 7 é o ponto mais forte do app em tela grande.',
  hoje: [['palco-evento-mac', 'Hoje, no notebook', [[1, 760, 300]]], ['palco-lider-mac', 'Hoje, conduzindo', [[2, 690, 884]]]],
  prop: [['palcoGrande', 'Proposta, no notebook'], ['maestro', 'Proposta, conduzindo']],
  gaps: [
    [3, 'Uma coluna estreita numa tela larga', 'No notebook a cifra usa menos da metade da largura e ainda rola 440 px; no tablet, 540 px.', 'Duas colunas quando há largura: a música da foto cabe inteira, com letra maior.', 1, 'M'],
    [2, 'Quem conduz vê quantos, não quem', '“0 em sync”, sem nomes. A visão por aparelho já é pendência registrada [[PENDING.md:59]].', 'Lista com nome e estado: na página, sem a música, sem sinal.', 1, 'M'],
    [1, 'As próximas músicas não aparecem ao lado de quem conduz', 'Já é pendência registrada [[PENDING.md:60]].', 'As três próximas no rodapé, com toque para pular.', 1, 'M'],
  ],
  fn: `Avisos de 1 a 7 | coluna esquerda, 544×48 cada | muda | As teclas ficam; em duas colunas sobra espaço para a lista da banda.
Talkback e enviar | coluna esquerda, 496×56 | muda | Vira “Escrever”, que abre o campo quando precisa.
Ícones do topo | à direita, 48×48 cada | muda | Vão para o ⋮, como no celular.
Anterior e Próxima | rodapé, nas pontas | muda | O nome da próxima música entra no botão.
Cifra em duas colunas | não existe | entra | Quebra por estrofe, sem partir linha.
Quem acompanha | não existe | entra | Nome e estado de cada músico.
A seguir | não existe | entra | Três próximas músicas.` });
T.push({ g: 'Tocar', id: 'PRO', nome: 'Projeção', arq: 'projection_page.dart',
  veredito: 'Limpa e legível. Falta ajustar a letra ao espaço e tirar os controles da frente do público.',
  pensa: 'A plateia lê de longe e só quer a letra. Quem opera olha para o palco, não para o telão.',
  bom: 'Fundo preto, uma seção por vez, setas do teclado e toque em qualquer lugar para avançar.',
  hoje: [['projecao-mac', 'Hoje, no telão', [[1, 1160, 330], [2, 690, 868]]], ['projecao-cel', 'Hoje, no celular', [[1, 366, 690]]]],
  prop: [['projecao', 'Proposta, no telão']],
  gaps: [
    [2, 'A letra não se ajusta ao espaço', '44 px fixos: no celular a quarta linha sai da tela; no telão sobra mais da metade da altura.', 'O maior tamanho em que a estrofe inteira cabe.', 4, 'P'],
    [3, 'O público vê os controles', 'Fechar, setas e contador ficam na tela o tempo todo [[projection_page.dart:264]].', 'Somem depois de 3 segundos e voltam ao mover o cursor ou tocar.', 2, 'P'],
  ],
  fn: `Fechar | topo, à direita, 48×48 | muda | Some com os outros depois de 3 s.
Seção anterior e próxima | rodapé, 48×48 | muda | Idem. As setas do teclado continuam.
Contador 1/5 | rodapé | sai | Interessa a quem opera; fica no Monitor.
“Verso 1” | acima da letra | sai | O público não precisa; fica no Monitor.
Tocar para avançar | tela inteira | fica | O maior alvo possível.
Tamanho automático | não existe | entra | Mede a estrofe e o espaço.` });
T.push({ g: 'Tocar', id: 'MON', nome: 'Monitor de projeção', arq: 'monitor_de_projecao_page.dart',
  veredito: 'Parece uma mesa de controle, mas dois botões não controlam nada.',
  pensa: 'Quem opera precisa ver o que está na tela agora, o que vem depois e ter um botão para apagar tudo se algo der errado.',
  bom: 'Mostra a mesma letra do telão, com a seção e a contagem.',
  hoje: [['monitor-cel', 'Hoje', [[2, 250, 158], [1, 188, 250], [3, 181, 654]]]],
  prop: [['projecaoControle', 'Proposta']],
  gaps: [
    [3, '“Slide preto” e “Limpar letra” não mudam o telão', 'Os dois só alteram o desenho desta tela [[monitor_de_projecao_page.dart:156]]. Quem confiar neles descobre na hora errada.', 'Tirar agora. Voltam como “Apagar tela” e “Tirar letra” quando a projeção receber o comando.', 0, 'P'],
    [2, 'Não mostra a próxima seção', 'Só “Verso 1 · 1/5”.', '“Agora na tela” e “Depois”, um embaixo do outro.', 4, 'M'],
    [2, 'Nomes de emissora de TV', '“Live lower-third”, “broadcast”, “blackout”, “clear”.', '“Agora na tela”, “Faixa para transmissão”, “Retorno do palco”.', 4, 'P'],
    [2, 'Um cartão que nunca mede', 'A telemetria diz sempre “sem medição”.', 'Esconder até existir medida.', 0, 'P'],
  ],
  fn: `Seção anterior e próxima | cartão do topo, 48×48 | muda | Descem para o rodapé, com o nome da próxima seção.
Slide preto (blackout) | 174×48 | sai | Volta quando agir no telão.
Limpar letra (clear) | 158×48 | sai | Volta quando agir no telão.
Telão principal | primeiro cartão | muda | Vira “Agora na tela”.
Live lower-third | segundo cartão | muda | “Faixa para transmissão”, recolhida.
Retorno de palco | terceiro cartão | muda | Recolhido; quem está no palco já tem o Palco.
Telemetria | fim da página | sai | Nunca tem dado.
Depois | não existe | entra | A próxima seção, para operar sem susto.` });
T.push({ g: 'Tocar', id: 'OUV', nome: 'Ouvir', arq: 'links_de_audio.dart',
  veredito: 'Honesta: diz quando vai abrir uma busca e quando existe um link salvo.',
  pensa: '“Como é mesmo essa música?” A pessoa quer a versão que a banda toca, de preferência sem internet.',
  bom: 'Linhas de 72 px, um serviço por linha, nada é prometido além do que acontece.',
  hoje: [['ouvir-cel', 'Hoje', [[1, 330, 540]], 446]],
  prop: [['ouvir', 'Proposta']],
  gaps: [[1, 'Não oferece a gravação que já está no aparelho', 'A folha lista só YouTube, Deezer e Spotify, mesmo quando a música tem áudio importado.', '“Neste aparelho” em primeiro, com a marca “sem internet”.', 1, 'P']],
  fn: `YouTube, Deezer, Spotify | linhas de 72 px | fica | “Busca por título e artista” avisa o que vai acontecer.
Editar links | última linha, 56 px | fica | Lugar certo.
Neste aparelho | não existe | entra | Toca a gravação importada, sem rede.` });

T.push({ g: 'Preparar', id: 'AGE', nome: 'Agenda', arq: 'agenda_page.dart',
  veredito: 'Tem tudo, na ordem errada.',
  pensa: '“O que vem agora?” Quase sempre a resposta é o próximo evento. O passado só interessa para repetir.',
  bom: 'Cada cartão já traz data, horário, número de músicas e quem toca.',
  hoje: [['agenda-cel', 'Hoje', [[3, 270, 28], [1, 14, 160], [7, 300, 210], [6, 24, 233], [2, 14, 274], [4, 316, 84], [5, 236, 760]]]],
  prop: [['agenda', 'Proposta'], ['agendaMenu', 'Proposta: repetir um evento']],
  gaps: [
    [3, 'Os eventos saem fora da ordem da data', 'Vale a ordem do nome do arquivo [[agenda_page.dart:125]]. Na foto: 20/02 de 2027, 29/11, 06/12, 13/12, 20/12, 27/12 e só então 26/12.', 'Ordenar pela data. O próximo em cima, maior, com “Abrir no palco”.', 0, 'P'],
    [2, 'Passado e futuro têm a mesma cara', 'Nenhuma marca de “hoje”, “próximo” ou “já foi”.', '“Próximos” e “Passados”, com dia da semana e “depois de amanhã”.', 2, 'P'],
    [2, 'Cinco ícones sem nome no topo', 'Importar, Ensaio, Exportar, Repetir e Relatório [[agenda_page.dart:508]]. “Importar agenda” aparece de novo logo abaixo [[agenda_page.dart:601]].', 'Um menu ⋮ com os nomes por extenso. “Importar agenda” fica à vista, como você pediu, e “Ensaiar” vai para o cartão do evento.', 2, 'P'],
    [3, '“Repetir” copia o evento errado e cria na hora', 'Usa o último pelo nome do arquivo [[agenda_page.dart:400]] e cria sem data e sem perguntar [[crates/kentron_ffi/src/bridge.rs:4545]].', 'Perguntar qual repetir e para quando, já sugerindo o próximo domingo.', 0, 'M'],
    [2, '“Novo evento” cobre o lápis do cartão', 'Em 393 px o botão fica sobre o último cartão visível.', 'Espaço no fim da lista; o lápis passa para dentro do evento.', 0, 'P'],
    [1, 'Texto miúdo', '36 dos 51 textos têm menos de 12 px; o ano tem 9.', 'Mínimo de 13 px.', 2, 'P'],
    [1, 'Horário repetido', '“17:00–21:00” e, embaixo, “Termina às 21:00 (4 h após o início)”.', 'Um horário só. A regra das 4 horas continua, e o motivo aparece quando outro evento corta o horário (ADR-0066).', 2, 'P'],
  ],
  fn: `Menu ☰ | topo, 48×48 | fica | Mesmo lugar em todas as telas principais.
Importar agenda (ícone) | topo, 48×48 | sai | Repetido.
Ensaio | topo, 48×48 | muda | Vira “Ensaiar” no cartão do evento.
Exportar para o calendário | topo, 48×48 | muda | Menu ⋮.
Repetir o evento anterior | topo, 48×48 | muda | Menu ⋮, perguntando qual e quando.
Relatório de uso | topo, 48×48 | muda | Menu ⋮, como “O que a banda tocou”.
Importar agenda (texto) | abaixo da barra, 164×48 | fica | À vista e com nome: quem recebe um evento procura por ela.
Cartão do evento | 393×113 | muda | Dia da semana, hora e número de músicas em duas linhas.
Lápis | à direita do cartão, 48×48 | sai | Editar mora dentro do evento.
Novo evento | flutuante, 149×56 | fica | Com espaço embaixo da lista para não cobrir nada.` });
T.push({ g: 'Preparar', id: 'EVE', nome: 'Evento', arq: 'evento_da_agenda_page.dart',
  veredito: 'No celular, esconde justo o que o músico foi buscar: tom e cifra.',
  pensa: '“O que vou tocar domingo e em que tom?” Na véspera, a pessoa confere a lista e ouve o que não conhece.',
  bom: 'Filtra a lista pelo que você toca e abre o palco com um botão.',
  hoje: [['evento-cel', 'Hoje', [[6, 124, 28], [5, 18, 88], [3, 226, 228], [4, 250, 322], [1, 300, 542], [2, 300, 600]]]],
  prop: [['evento', 'Proposta']],
  gaps: [
    [3, 'Tom, cifra e áudio ficam fora da tela', 'A tabela tem 620 px de largura mínima [[evento_da_agenda_page.dart:430]]. No celular só aparecem o número e o nome; o resto exige rolar de lado.', 'Cada música em duas linhas: o nome; depois tom, capo e BPM. ▶ à direita.', 2, 'P'],
    [2, 'Capotraste, BPM, compasso e emenda não aparecem', 'Estão gravados no evento, mas não na lista.', 'Entram na segunda linha de cada música.', 2, 'P'],
    [2, '“Abrir no Modo Palco” some ao rolar', 'O botão fica a 227 px do topo.', 'Fixo embaixo, ao lado de “Ensaiar”.', 2, 'P'],
    [2, 'Pergunta “Quem é você?” toda vez', 'A escolha vive só enquanto a tela está aberta [[evento_da_agenda_page.dart:109]].', 'Lembrar por banda, com “Trocar” ao lado.', 2, 'P'],
    [1, 'Data de máquina', '“2026-12-27” e “culto”, em etiquetas.', '“Domingo, 27 de dezembro · 10:00”.', 2, 'P'],
    [1, 'Quatro ícones cortam o título', '“Culto da …”. Um dos quatro é Excluir.', 'Enviar fica na barra; o resto vai para o ⋮, com Excluir por último.', 2, 'P'],
  ],
  fn: `Voltar | topo, 48×48 | fica | Certo.
Adicionar ao calendário | topo, 48×48 | muda | Menu ⋮.
Compartilhar agenda | topo, 48×48 | muda | Um botão com duas saídas: enviar à banda ou mandar o arquivo.
Editar evento | topo, 48×48 | muda | Menu ⋮, primeiro item.
Excluir evento | topo, 48×48 | muda | Menu ⋮, último item. A confirmação continua.
Data, tipo, horário, número | etiquetas | muda | Viram o subtítulo, em frase.
Participantes | etiquetas de 10 px | muda | “5 músicos”; abre ao tocar.
Abrir no Modo Palco | 196×48, no alto | muda | Rodapé fixo.
Ana, Bruno, Carla, Davi, Edu | cinco botões | muda | “Neste culto você toca violão e voz · Trocar”.
Tabela do repertório | rola 259 px de lado | muda | Lista em duas linhas, sem rolagem lateral.
Ensaiar | não existe aqui | entra | É o que mais se faz depois de conferir a lista.` });
T.push({ g: 'Preparar', id: 'EDE', nome: 'Editor de evento', arq: 'agenda_editor_page.dart',
  veredito: 'É a tela mais comprida do app, e um toque na seta de voltar apaga tudo o que foi digitado.',
  pensa: 'Montar o domingo é escolher músicas e dizer o tom. Escala, links e observações vêm depois, às vezes nunca.',
  bom: 'Guarda tom, capotraste, BPM e escala de cada música, não só uma lista de nomes.',
  hoje: [['editor-cheio-cel', 'Hoje, com 6 músicas', [[1, 24, 28], [6, 306, 196], [3, 372, 610], [4, 164, 826]]], ['editor-adicionar-cel', 'Hoje, escolhendo música', [[2, 316, 182], [7, 236, 366]]], ['editor-novo-cel', 'Hoje, evento novo', [[5, 262, 676], [8, 330, 782]]]],
  prop: [['editorEvento', 'Proposta'], ['adicionarMusicas', 'Proposta: escolher músicas']],
  gaps: [
    [4, 'Voltar joga tudo fora, sem perguntar', 'Testei: evento preenchido, seta de voltar, nada gravado e nenhuma pergunta. O editor de cifra já protege [[editor_de_cifra.dart:498]]; este não.', 'Rascunho guardado sozinho e, ao sair com mudança, “Salvar”, “Descartar” ou “Continuar”.', 0, 'P'],
    [3, 'O seletor fecha a cada música', 'Montar seis músicas custou 24 toques, 5 rolagens e 7 digitações [[agenda_editor_page.dart:261]].', 'Escolher várias de uma vez, com busca.', 2, 'M'],
    [3, 'Dez controles abertos por música', 'Com seis músicas a página passa 5.257 px da tela, quase sete telas, e Salvar é o último item.', 'Uma música aberta por vez; Salvar na barra.', 2, 'M'],
    [2, 'A escala vem antes dos músicos', '“Escala desta música” pede participantes que só aparecem no fim da página.', '“Quem toca” no rodapé, sempre à mão.', 2, 'P'],
    [2, 'Carregar formação troca os participantes sem avisar', 'A lista atual é apagada e substituída [[agenda_editor_page.dart:701]].', 'Somar à lista e oferecer “Desfazer”.', 0, 'P'],
    [1, 'Data digitada como 2026-12-27', 'Campo de texto livre, com um calendário ao lado.', 'Atalhos: próximo domingo, o seguinte, outra data.', 2, 'P'],
    [1, 'Código interno na lista de músicas', '“obra-000 · G”, com o artista antes do título.', 'Título em cima; artista e tom embaixo.', 2, 'P'],
    [1, '“Âncora do evento”, “Substituto 1”', 'Nomes de rede, não de banda.', '“Aparelho principal” e “Reserva”.', 2, 'P', 1],
  ],
  fn: `Voltar | topo, 48×48 | muda | Pergunta antes de descartar.
Histórico do evento | topo, 48×48 | muda | Menu ⋮; só depois de salvo.
Nome do evento | 361×56 | fica | Primeiro campo, como deve ser.
Data e calendário | 361×56 e 48×48 | muda | Atalhos com dia da semana.
Início e Fim | 128×56 cada, com relógio | fica | “Termina” passa a dizer “opcional”.
Links de reunião | 361×80, antes das músicas | muda | Desce para “Mais”.
Tipo | lista, 361×48 | muda | “Mais”, já com o tipo do último evento.
Adicionar música | 166×48 | muda | Abre a busca com caixas de marcar.
Transpor todas (− e +) | 40×40 cada | muda | 48 px, no ⋮ do repertório.
Arrastar e remover música | 48×48 | fica | Remover ganha “Desfazer”.
Tom, capotraste, BPM | por música | muda | − e + de 48 px, na música aberta.
Versão, compasso, nota, medley, escala | por música | muda | Numa segunda dobra: “Compasso, nota, emenda e escala”.
Carregar formação | 175×48 | muda | Dentro de “Quem toca”; soma em vez de trocar.
Adicionar participante | 199×48 | muda | Dentro de “Quem toca”.
Âncora, Substituto 1 e 2 | três listas | muda | “Aparelho principal” e “Reserva”, dentro de “Quem toca”.
Salvar evento | último item da página | muda | Na barra, sempre à vista.` });
T.push({ g: 'Preparar', id: 'ENS', nome: 'Ensaio', arq: 'ensaio_page.dart',
  veredito: 'Bom atalho, escondido atrás de um ícone, e que perde dados do evento no caminho.',
  pensa: '“Vamos passar as músicas de domingo.” Ensaio é quase sempre a prévia de um evento; só às vezes é avulso.',
  bom: 'Ensaia um evento inteiro com um toque, já no tom combinado.',
  hoje: [['ensaio-cel', 'Hoje', [[1, 347, 290], [2, 200, 836], [3, 24, 28]]]],
  prop: [['ensaio', 'Proposta']],
  gaps: [
    [3, 'O ensaio perde capotraste, BPM e compasso', 'Só os tons seguem para o palco [[ensaio_page.dart:79]]. Provei com um evento de capo 2 e 92 BPM: os dois chegam vazios. O tom chega certo.', 'Passar os mesmos dados que “Abrir no palco” passa.', 0, 'P'],
    [3, 'No ensaio avulso, “Iniciar” vem depois das 313 músicas', '38 rolagens até o botão.', 'Busca no topo e botão fixo embaixo, com a contagem.', 2, 'P'],
    [1, 'Só se chega aqui por um ícone da Agenda', 'Sem nome visível.', '“Ensaiar” no cartão do evento e no Início.', 2, 'P'],
  ],
  fn: `Iniciar ensaio, por evento | à direita do cartão, 48×48 | muda | Botão com a palavra “Ensaiar”.
Lista de eventos | todos, fora de ordem | muda | Os dois próximos; “Ver todos” para o resto.
Caixas das músicas | lista corrida de 313 | muda | Busca e “Tocadas há pouco”.
Iniciar ensaio avulso | fim da lista | muda | Fixo embaixo.
Texto de ajuda | três linhas no topo | sai | Os títulos já explicam.` });
T.push({ g: 'Preparar', id: 'REC', nome: 'Evento recebido', arq: 'importar_agenda_page.dart',
  veredito: 'Faz o certo: mostra antes de gravar. Falta dizer o que está chegando.',
  pensa: 'Quem lidera mandou o domingo por mensagem. A pessoa quer saber se é o evento certo e se vai mexer nas cifras dela.',
  bom: 'Prévia antes de gravar, com novas, iguais e conflitos contados.',
  hoje: [['importar-agenda-cel', 'Hoje', [[1, 272, 137], [2, 320, 186]]]],
  prop: [['importarAgenda', 'Proposta']],
  gaps: [
    [1, 'Data e tipo como no arquivo', '“2026-12-27 · culto · Evento novo”.', '“Domingo, 27 de dezembro, 10:00”.', 2, 'P'],
    [1, 'A prévia não diz quais músicas chegam', '“6 obra(s) nova(s) · 0 igual(is) · 0 conflito(s)”.', 'Lista com nome, tom e “nova”, “igual” ou “diferente da sua”.', 2, 'P'],
  ],
  fn: `Importar | à direita, no meio da tela | muda | Fixo embaixo: “Receber evento e músicas”.
Resumo em números | cartão | muda | Frase: “As 6 músicas entram na sua biblioteca”.
Agora não | só a seta de voltar | entra | Recusar também é uma escolha.` });
