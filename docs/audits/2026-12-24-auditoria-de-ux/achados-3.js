// Avaliação: Banda, Casa e o que atravessa todas as telas.
T.push({ g: 'Banda', id: 'ENT', nome: 'Entrar numa banda', arq: 'banda_page.dart',
  veredito: 'A entrada por QR com número de quatro dígitos é segura e simples. O caminho até ela, não.',
  pensa: '“Mostraram um QR. Onde eu leio?”',
  bom: 'QR, texto para quem não tem câmera e aprovação de quem lidera.',
  hoje: [['banda-sem-cel', 'Hoje, sem banda', [[1, 352, 172]]], ['banda-entrar-cel', 'Hoje, entrando', [[2, 332, 262]]]],
  prop: [['bandaSem', 'Proposta, sem banda'], ['bandaEntrar', 'Proposta: ler o QR'], ['bandaEntrar2', 'Proposta: esperar aprovação']],
  gaps: [
    [2, 'Não explica para que serve', '“Escolha o grupo ativo”, para quem ainda não tem grupo.', 'Uma frase e dois caminhos: “Recebi um convite” e “Vou conduzir a banda”.', 3, 'P'],
    [2, 'Pede tipo e nome do aparelho antes do convite', '“Ler o QR” é o terceiro item do diálogo, só com contorno. O nome vem preenchido com o modelo do aparelho, e é assim que a pessoa aparece para os outros.', 'Câmera primeiro. O convite já diz a banda; depois, só o seu nome.', 3, 'M'],
  ],
  fn: `Criar um grupo | 163×48, cheio | muda | “Criar”, em segundo lugar: só uma pessoa por banda faz isso.
Entrar em outro grupo | 209×48, contorno | muda | “Ler o QR do convite”, em primeiro.
Tipo (banda, coral…) | 1º campo ao entrar | sai | Quem criou já escolheu.
Seu nome na banda | 2º campo | muda | Depois do QR, já com o nome que a pessoa usa no app.
Ler o QR | 121×48, contorno | muda | Abre direto na câmera.
Texto do convite | 248×116 | muda | “Colar convite”, para quem está sem câmera.
Pedir para entrar | apagado até haver convite | muda | O pedido sai assim que o nome é confirmado.
Número de quatro dígitos | depois do pedido | muda | Grande, com “Diga este número para Ana”.` });
T.push({ g: 'Banda', id: 'BAL', nome: 'Banda, para quem lidera', arq: 'banda_page.dart',
  veredito: 'O pedido de entrada, a única coisa urgente aqui, está 417 px abaixo do fim da tela.',
  pensa: '“Edu está na minha frente, com o celular na mão, esperando eu aprovar.”',
  bom: 'O número igual nos dois aparelhos impede que um estranho entre.',
  hoje: [['banda-lider-longa-cel', 'Hoje, a página inteira', [[5, 250, 116], [3, 262, 566], [2, 352, 1034], [1, 368, 1262]], 0, 1560, 851]],
  prop: [['bandaLider', 'Proposta'], ['bandaConvite', 'Proposta: convidar']],
  gaps: [
    [3, '“Aprovar” fica fora da tela', 'O botão está a 1.268 px do topo; a tela tem 851. O QR aberto empurra o resto para baixo.', 'Pedido no topo, com o número grande. Depois, aviso também no menu e no Início.', 0, 'P'],
    [2, 'O convite só copia texto', 'O app já tem a função de compartilhar do sistema [[pubspec.yaml:36]].', '“Enviar por mensagem”, além do QR.', 3, 'P'],
    [2, 'Âncora, condutor e sucessor', 'Três papéis com nome de rede, em 24 textos do app.', '“Aparelho principal”, “quem conduz” e “reserva”, com uma linha que explica cada um. “Líder” fica para a pessoa. Código e ADRs não mudam.', 3, 'P', 1],
    [2, '“Cifras da banda” mostra o código da música', 'A frase usa o identificador interno, não o título [[enviar_a_banda.dart:334]].', 'Nome da música e de quem enviou.', 3, 'P'],
    [1, 'Títulos em maiúsculas espaçadas', '“MINHAS BANDAS E CORAIS”, “CONVIDAR UM MÚSICO”.', 'Títulos comuns, maiores.', 3, 'P'],
  ],
  fn: `Lista de grupos | primeiro cartão | muda | Com um grupo, o nome vira o título. Com dois ou mais, a lista continua em cima.
Criar um grupo, Entrar em outro grupo | primeiro cartão | muda | Menu ⋮.
QR do convite | sempre aberto, 332 px | muda | Abre ao tocar em “Convidar músico”.
Copiar o texto do convite | contorno | fica | Ao lado de “Enviar por mensagem”.
Encerrar convite | texto | fica | Junto do QR.
Recusar e Aprovar | 1.268 px abaixo do topo | muda | Primeiro cartão da tela.
Menu ⋮ de cada músico | à direita | fica | Passar a liderança e remover.
Encerrar a banda neste aparelho | fim da página, em vermelho | muda | Menu ⋮, último item. A confirmação continua.
Cifras da banda | cartão no fim | muda | “Chegou da banda”, com o nome da música.` });
T.push({ g: 'Banda', id: 'BAM', nome: 'Banda, para quem participa', arq: 'banda_page.dart',
  veredito: 'É uma lista de aparelhos. Falta o botão que importa: seguir.',
  pensa: '“Já entrei. E agora?”',
  bom: 'Mostra que está conectado e quem está na banda.',
  hoje: [['banda-membro-cel', 'Hoje', [[1, 352, 562]]]],
  prop: [['bandaMembro', 'Proposta']],
  gaps: [[2, 'Não há o que fazer nesta tela', 'Para acompanhar, a pessoa sai daqui, abre uma música e procura “Rede”.', '“Ana está no palco agora · Seguir Ana”.', 3, 'M']],
  fn: `Lista de grupos | primeiro cartão | muda | Título da tela; trocar fica no ⋮.
Criar um grupo, Entrar em outro grupo | primeiro cartão | muda | Menu ⋮.
Músicos | lista com nome de aparelho | muda | Com o nome pedido depois do QR, a lista mostra pessoas.
Seguir | não existe | entra | A razão de estar na banda.
Próximo com a banda | não existe | entra | O próximo evento, sem passar pela Agenda.` });
T.push({ g: 'Banda', id: 'PES', nome: 'Pessoas e formações', arq: 'comunidade_page.dart',
  veredito: 'Cadastro completo para uma tarefa rápida.',
  pensa: '“Quem toca domingo?” A pessoa quer tocar em cinco nomes, não preencher fichas.',
  bom: 'Já sabe trazer do contato do aparelho e guardar formações prontas.',
  hoje: [['comunidade-pessoa-cel', 'Hoje, nova pessoa', [[1, 330, 612], [3, 364, 84]]], ['comunidade-formacao-cel', 'Hoje, nova formação', [[2, 290, 430]]]],
  prop: [['pessoas', 'Proposta']],
  gaps: [
    [2, 'Formulário longo, contatos por último', 'Nome, telefones, e-mails, funções e duas chaves antes de “Escolher contato do aparelho”.', '“Trazer dos contatos” primeiro; só o nome é obrigatório.', 3, 'P'],
    [2, 'O campo “Banda/grupo” mostra um código', 'Vem preenchido com “local”, valor interno.', 'Tirar do formulário.', 3, 'P'],
    [1, 'Difícil de achar', 'Só no fim de Ajustes. O botão de atualizar se chama “Tentar novamente”.', 'Entrar também pela Banda e pelo “Quem toca” do evento.', 3, 'P'],
  ],
  fn: `Tentar novamente | topo, 48×48 | sai | A lista se atualiza sozinha.
Adicionar pessoa | 165×48 | muda | “Nova pessoa”, flutuante.
Adicionar formação | 181×48 | muda | Aba “Formações”.
Vincular aparelho | 169×48 | muda | Dentro da pessoa.
Nome | 1º campo | fica | O único obrigatório.
Telefones e E-mails | 244×80 cada | muda | “Mais”.
Funções (vírgula) | texto livre | muda | Etiquetas: violão, voz, baixo…
Líder e Administrador | duas chaves | muda | “Mais”, com uma linha que explica cada uma.
Escolher contato do aparelho | último, 244×48 | muda | Primeiro.` });

T.push({ g: 'Casa', id: 'PRI', nome: 'Primeiro uso', arq: 'onboarding_page.dart',
  veredito: 'Bonito e curto, mas pergunta notação musical antes de perguntar o que a pessoa veio fazer.',
  pensa: 'Quatro pessoas chegam: quem recebeu um convite, quem tem repertório, quem vai liderar e quem trocou de aparelho.',
  bom: 'Três passos, sem conta, sem cadastro, e diz que tudo fica no aparelho.',
  hoje: [['primeiro-uso-cel-1', 'Hoje, passo 1', [[3, 270, 312], [5, 48, 766]]], ['primeiro-uso-cel-2', 'Hoje, passo 2', [[1, 196, 610], [2, 196, 646], [4, 372, 500]]], ['primeiro-uso-cel-3', 'Hoje, passo 3', [[6, 356, 306]]]],
  prop: [['primeiroUso', 'Proposta, passo 1'], ['primeiroUso2', 'Proposta, passo 2']],
  gaps: [
    [3, 'Quem recebeu um convite não acha a porta', 'Nenhum dos três passos fala em banda. No ensaio, todos menos quem lidera chegam assim.', '“Entrar na minha banda” é a primeira resposta.', 3, 'M', 1],
    [2, 'Quem trocou de aparelho também não', 'Restaurar backup não aparece.', '“Trazer um backup”.', 3, 'P'],
    [2, 'A primeira pergunta é técnica', '“Anglo-americano, Latino, Alemão, Nashville”.', 'Segundo passo, com exemplo: C D E, Dó Ré Mi, 1 2 3.', 3, 'P'],
    [1, 'No iPhone 8, o quarto cartão fica escondido', 'O passo 2 rola, sem sinal de que há mais.', 'Quatro respostas que cabem em 667 px.', 3, 'P'],
    [1, '“Pular” só existe no passo 1', 'Nos outros, só Voltar.', 'No topo, nos dois passos.', 3, 'P'],
    [1, '“Declaro a licença” parece uma caixa e é um cartão', 'E tudo presume culto: “Prepare o próximo culto”, “Agenda do culto”.', 'Uma caixa de verdade, na primeira importação; “evento” no lugar de “culto”.', 3, 'P'],
  ],
  fn: `Notação (4 opções) | passo 1, 361×56 cada | muda | Passo 2, com exemplo que muda na hora.
Pular | passo 1, rodapé, 66×48 | muda | Topo, nos dois passos.
Começar preparação | passo 1, 286×52 | sai | Tocar na resposta já avança.
Importar áudio, cifra, pasta, planilha | passo 2, 335×41 | muda | Um cartão, “Montar meu repertório”, que abre as seis origens.
Novo evento | passo 3 | sai | Cedo demais: ainda não há música.
Declaro a licença | passo 3, 327×64 | muda | Na primeira importação, quando faz sentido.
Voltar | passos 2 e 3 | fica | Certo.
Entrar no app | passo 3, 278×52 | fica | Último botão do passo 2.
Entrar na minha banda | não existe | entra | Abre a câmera.
Trazer um backup | não existe | entra | Abre a restauração.` });
T.push({ g: 'Casa', id: 'INI', nome: 'Início', arq: 'home_page.dart',
  veredito: 'Deveria responder “o que eu faço agora?”. Hoje mostra três músicas e dois eventos quaisquer.',
  pensa: 'Abriu o app na quinta à noite: tem ensaio sábado, faltam duas cifras e alguém quer entrar na banda.',
  bom: 'Agenda e Biblioteca na mesma tela, com a contagem de cada uma.',
  hoje: [['inicio-cheio-cel', 'Hoje, em 24 de dezembro', [[4, 370, 158], [3, 262, 262], [2, 372, 372], [1, 64, 546]]]],
  prop: [['inicio', 'Proposta']],
  gaps: [
    [3, 'Mostra os eventos errados', 'Pega os dois primeiros da lista [[home_page.dart:409]]: em 24 de dezembro, um casamento de fevereiro e um culto de novembro.', 'O próximo evento pela data, com “Abrir no palco”.', 0, 'P'],
    [2, 'O toque não abre o que foi tocado', 'No evento, abre a Agenda [[home_page.dart:472]]; na música, a Biblioteca [[home_page.dart:332]].', 'Abrir o evento; abrir a cifra.', 3, 'P', 1],
    [2, 'Três músicas sem critério', 'São as três primeiras da biblioteca [[home_page.dart:263]].', 'As últimas que você abriu, com onde parou.', 3, 'M', 1],
    [2, 'Quem tem repertório não vê o Início', 'Com uma música ou mais, o app abre na Biblioteca [[tela_inicial.dart:16]].', 'Abrir no Início quando há evento nos próximos sete dias.', 3, 'P', 1],
  ],
  fn: `Menu ☰ | topo, 48×48 | fica | Certo.
Importar áudio | 164×48, no alto | muda | “Adicionar”, na Biblioteca.
Três músicas | 343×53 cada | muda | “Continuar”: as últimas abertas.
Abrir biblioteca | 154×48 | sai | Já está no menu.
Dois eventos | 343×98 cada | muda | O próximo em destaque; o seguinte embaixo.
Abrir agenda | 138×48 | muda | “Agenda”, ao lado do título.
Esperando por você | não existe | entra | Pedidos de entrada, cifras que faltam, backup atrasado.` });
T.push({ g: 'Casa', id: 'NAV', nome: 'Menu e navegação', arq: 'menu_principal.dart',
  veredito: 'Cinco destinos claros. O problema é saber onde se está e como voltar.',
  pensa: '“Onde estou? Como volto?” Ninguém deveria precisar pensar nisso.',
  bom: 'Cinco áreas, sempre as mesmas, com alvos de 304×52 px.',
  hoje: [['ajustes-cel', 'Hoje: que tela é esta?', [[1, 104, 56]]], ['menu-cel', 'Hoje, menu aberto', [[2, 270, 134], [3, 270, 186]]]],
  prop: [['menu', 'Proposta: menu, o padrão'], ['menuBarra', 'Proposta: barra, para quem escolher'], ['areasDoApp', 'Onde se escolhe, em Ajustes']],
  gaps: [
    [2, 'Treze telas escondem o próprio nome no celular', 'Abaixo de 430 px a barra mostra só o logotipo [[lib/src/design/kentron_widgets.dart:121]]. Outras quinze telas mostram o título.', 'Nome da tela na barra, sempre. O logotipo fica no menu.', 0, 'P'],
    [2, 'O Voltar do Android fecha o app', 'Testei: depois de trocar de área pelo menu não há para onde voltar [[menu_principal.dart:57]].', 'Voltar leva ao Início; no Início, sai.', 0, 'P'],
    [2, 'Dois toques para mudar de área', 'No notebook já existe barra inferior; no celular, menu.', 'Menu ou barra inferior: a pessoa escolhe em Ajustes.', 3, 'M', 1],
  ],
  fn: `Início, Biblioteca, Agenda, Banda, Ajustes | 304×52 cada | fica | Nomes e ordem certos.
Logotipo na barra | todas as telas principais | muda | Só no menu; na barra entra o nome da tela.
Contadores no menu | não existem | entra | “313”, “sáb”, “1 pedido”: respondem sem abrir.` });
T.push({ g: 'Casa', id: 'AJU', nome: 'Ajustes', arq: 'ajustes_page.dart',
  veredito: 'As funções mais importantes estão no fim de uma página de mais de 2.500 px.',
  pensa: '“Onde faço backup?” “Como aumento a letra?” Quem entra aqui já sabe o que quer.',
  bom: 'Cada opção vem com exemplo: “bemóis (Eb, Ab, Bb)”.',
  hoje: [['ajustes-cel', 'Hoje', [[4, 250, 330], [1, 196, 838]]]],
  prop: [['ajustes', 'Proposta']],
  gaps: [
    [2, 'Importar, Backup e Pessoas ficam no fim', 'A mais de 2.100 px do topo, depois de idioma, notação, compasso, versão, diagnóstico e privacidade.', '“Músicas e dados” primeiro.', 2, 'P'],
    [2, 'Nada sobre o palco', 'Tamanho da letra e tela ligada não têm lugar.', 'Seção “No palco”.', 1, 'P'],
    [1, 'Apaga as escolhas de compasso sem perguntar', 'O toque apaga na hora [[ajustes_page.dart:262]].', '“Desfazer”.', 2, 'P'],
    [1, 'Dez opções sempre abertas', 'Idioma, acidentes e notação mostram todas as alternativas e ocupam a primeira tela inteira.', 'Uma linha por ajuste, com o valor em uso.', 2, 'P'],
  ],
  fn: `Idioma | quatro linhas de 56 px | muda | Uma linha: “Idioma · Português”.
Acidentes | duas linhas de 56 px | muda | Uma linha: “Acidentes · bemóis”.
Sistema de notação | quatro linhas de 72 px | muda | Uma linha: “Notação · C D E”.
Aceitar sozinho a atualização da banda | chave | muda | Vai para a tela da Banda.
Contagem regressiva do aviso | chave | muda | “No palco”.
Guardar escolhas de compasso | chave e botão | muda | “Exibição”, com “Desfazer” ao apagar.
Menu ou barra inferior | não existe | entra | “Exibição”: a pessoa decide como trocar de área.
Versão, licença, diagnóstico, privacidade | meio da página | muda | “Ajuda e sobre”, último item.
Importar áudio, Backup, Restaurar, Stems, Pessoas | fim da página | muda | Primeira seção.
Refazer o primeiro uso, Glossário | fim da página | muda | “Ajuda e sobre”.
Tamanho da letra, Manter a tela ligada | não existem | entra | Seção “No palco”.` });
T.push({ g: 'Casa', id: 'BKP', nome: 'Backup', arq: 'backup_page.dart',
  veredito: 'O passo mais importante, guardar fora do aparelho, é o que o app não faz sozinho.',
  pensa: '“Se eu perder o celular, perco as cifras?” A pessoa quer um sim ou não e um botão.',
  bom: 'Prévia antes de restaurar, com novas, iguais e conflitos. Nada é trocado sem mostrar.',
  hoje: [['backup-cel', 'Hoje', [[3, 270, 126], [4, 150, 258], [2, 372, 560], [1, 196, 836]]]],
  prop: [['backup', 'Proposta']],
  gaps: [
    [4, 'No celular, o backup fica dentro do próprio app', 'A pasta é a do aplicativo [[backup_page.dart:106]]: perdeu o aparelho ou desinstalou, o backup vai junto. “Salvar cópia” existe, mas é um ícone na lista, depois.', 'Ao terminar, abrir “Salvar em…” do sistema. Se a pessoa cancelar, dizer que o backup está só neste aparelho.', 0, 'P'],
    [3, 'O botão vem depois de 313 caixas', '47 rolagens. A página tem a altura de mais de 30 telas.', 'Botão no topo. Escolher música por música é opcional.', 3, 'P'],
    [2, 'Não diz quando foi o último', 'Nem aqui, nem no Início, nem em Ajustes.', '“Último backup há 23 dias”, nos três lugares.', 3, 'P'],
    [1, 'Detalhe de arquivo', '“918 B” por música.', 'Número de músicas e tamanho total.', 3, 'P'],
  ],
  fn: `Voltar | topo, 48×48 | fica | Certo.
Conferir | topo, 48×48, ícone de recarregar | muda | Ao lado de cada backup guardado, com a palavra.
313 caixas de música | 359×64 cada | muda | Uma linha: “Escolher música por música”.
Gravações e stems | listas seguintes | muda | Três chaves, com o tamanho de cada parte.
Lixeira de cada stem | na lista de stems, 48×48 | fica | “Ver e apagar”, na linha dos stems, abre a lista com ela.
Backup | fim da página | muda | Primeiro cartão: “Fazer backup agora”.
Salvar cópia | ícone na lista | muda | “Levar para fora”, com a palavra. O caminho do arquivo continua escrito embaixo. O nome respeita a ADR-0034: nada de “compartilhar”.
Restaurar | fim da página | fica | A prévia é o ponto forte da tela.` });
T.push({ g: 'Casa', id: 'STE', nome: 'Stems guardados', arq: 'stems_page.dart',
  veredito: 'Cumpre o que promete: total, tamanho por item e confirmação.',
  pensa: '“O celular está cheio. O que posso apagar sem perder nada?”',
  bom: 'Explica que o stem pode ser refeito e que a gravação e a cifra continuam.',
  hoje: [['stems-cel', 'Hoje, vazia', [[1, 340, 196]]]],
  nota: 'A foto é do estado vazio; a lista foi avaliada pelo código.',
  prop: [['stems', 'Proposta']],
  gaps: [[1, 'Só apaga um por vez', 'Cada item tem o seu botão de excluir, sem ordem por uso.', '“Liberar 1,6 GB parados há 60 dias” e seleção de vários.', 5, 'M']],
  fn: `Tentar novamente | topo, 48×48 | sai | A lista se atualiza ao abrir.
Excluir | por item | fica | Confirma antes.
Total usado | topo | fica | Responde à pergunta principal.
Liberar os parados | não existe | entra | Um toque, com o ganho escrito no botão.` });
T.push({ g: 'Casa', id: 'USO', nome: 'O que a banda tocou', arq: 'uso_page.dart',
  veredito: 'O dado é ótimo para escolher repertório; a forma é de auditoria.',
  pensa: '“O que a gente tem tocado demais? O que está esquecido?”',
  bom: 'Conta sozinho, a partir da agenda, sem ninguém anotar nada.',
  hoje: [['uso-cel', 'Hoje: “Relatório de uso”', [[2, 250, 128], [1, 250, 284]]]],
  prop: [['uso', 'Proposta']],
  gaps: [
    [2, 'Nove cartões dizem a mesma coisa', '“8× (versão não declarada)” e “sem ficha”, em cada um.', 'Uma barra por música e uma linha só para as fichas que faltam.', 5, 'P'],
    [1, 'Sem período nem última vez', 'Não dá para saber se foi este mês.', '30 dias, 3 meses ou tudo; data da última vez; “paradas há mais tempo”.', 5, 'M'],
  ],
  fn: `Resumo em cinco linhas | topo | muda | Uma frase.
Cartão por música | lista | muda | Nome, barra, vezes e última data em uma linha.
Sem ficha | botão em cada cartão | muda | “9 músicas sem ficha de direitos · Completar”.
Período | não existe | entra | 30 dias, 3 meses, tudo.
Paradas há mais tempo | não existe | entra | Ajuda a variar o repertório.` });

const TRA = [
  [2, 'O erro do sistema aparece na cara do músico', '39 avisos de rodapé colam o texto técnico na frase (93 pontos no código; parte já vai para um detalhe recolhido).', 'Um componente só: o que houve, o que fazer e “Ver detalhe”.', 0, 'M'],
  [2, 'Dourado com três sentidos', 'Valor musical (tom, BPM), item escolhido (editor) e botão de ação (importação).', 'Dourado para acorde, valor musical e aviso; verde para ação e escolha.', 5, 'P'],
  [2, 'Obra, música e cifra', '45, 23 e 68 vezes nos 1.088 textos em português. Também “Palco” e “Modo Palco”, “grupo” e “banda”.', '“Música” para a peça, “cifra” para o texto com acordes; “obra” só em direito autoral.', 2, 'P'],
  [2, 'Nenhuma resposta ao toque', 'Nenhuma chamada de vibração no app; o DESIGN.md pede resposta imediata [[DESIGN.md:21]].', 'Vibração leve em três momentos: avisar a banda, virar de música e aprovar alguém.', 1, 'P'],
  [1, 'Texto abaixo de 12 px', '669 dos 3.976 textos medidos (17%).', 'Mínimo de 12 px em etiqueta e 14 em leitura.', 5, 'P'],
  [1, 'Datas em formato de arquivo', '“2026-12-27” em Evento, Ensaio e Evento recebido.', 'Uma função de data por idioma, usada em todas as telas.', 2, 'P'],
];
