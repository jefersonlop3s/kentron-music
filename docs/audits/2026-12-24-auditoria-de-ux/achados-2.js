// Avaliação: Repertório e Estudar.
T.push({ g: 'Repertório', id: 'BIB', nome: 'Biblioteca', arq: 'library_page.dart',
  veredito: '313 músicas e nenhum campo de busca.',
  pensa: 'A pessoa sabe o nome, um pedaço da letra ou o artista. Ninguém pensa “está na página 7”.',
  bom: 'Linhas de 72 px, artista e BPM à vista, menu completo por música.',
  ordem: 'h0 p0 h1 h2 h3 p1',
  hoje: [['biblioteca-cel', 'Hoje', [[4, 300, 28], [1, 170, 122], [5, 226, 170], [6, 296, 158]]], ['biblioteca-menu-da-obra-cel', 'Hoje, menu da música', [[2, 246, 660]]], ['biblioteca-virou-pagina-cel', 'Hoje, ao virar a página', [[3, 196, 776]]], ['biblioteca-mac', 'Hoje, no notebook', [[8, 760, 130]]]],
  prop: [['biblioteca', 'Proposta'], ['bibliotecaGrande', 'Proposta, no notebook']],
  gaps: [
    [3, 'Não há busca por texto', 'Achar a música 157 de 313 custou 7 toques e 35 rolagens; a última, 13 e 69. O glossário e o editor de evento têm campo de busca; a Biblioteca, não.', 'Campo fixo no topo: nome e artista primeiro. Trecho da letra vem depois, porque pede índice no núcleo.', 2, 'M'],
    [4, 'Remover apaga a pasta da música na hora', 'Só pergunta quando há anotação [[library_page.dart:797]]. Fica colado em “Editar dados”, sem volta.', 'A música some da lista com “Desfazer”; a pasta só é apagada depois.', 0, 'M'],
    [2, 'Virar a página deixa a lista no fim', 'A página 2 abre rolada 1.177 px, na última música. Para o leitor de tela, as setas se chamam “Música anterior” e “Próxima música”.', 'A página nova abre no topo, e as setas se chamam “Página anterior” e “Próxima página”.', 0, 'P'],
    [2, 'Cinco ícones sem nome', 'Agenda já está no menu; Recarregar é trabalho do app; a ordem em uso não aparece em lugar nenhum.', 'Etiquetas que mostram o estado: “Com áudio · 79”, “Por artista”.', 2, 'P'],
    [1, 'O mesmo toque abre telas diferentes', 'Música só com gravação abre o Estudo; com cifra, o Palco [[library_page.dart:1206]]. Nada na linha avisa qual das duas vem.', '“sem cifra” escrito na linha; o toque abre a cifra e ▶ abre o Estudo.', 2, 'P'],
    [2, 'Sinais sem explicação', 'Borda dourada na letra, a palavra “áudio” cortada em 8 de 12 linhas e um botão Anexar em toda linha.', '▶ aceso quando há gravação, apagado quando não há. Anexar vai para o ⋮.', 2, 'P'],
    [2, 'Importar áudio não está no “+”', 'Está no Início e no fim de Ajustes, não aqui, onde a pessoa procura.', 'Primeiro item de “Adicionar”.', 2, 'P', 1],
    [1, 'Na tela grande, quatro colunas vazias', 'Álbum, Ano, Faixa e Tom preferido mostram “—”. Os títulos das colunas não ordenam.', 'Lista e música lado a lado.', 5, 'M'],
    [1, 'Vazia, só ensina ChordPro', '“Adicione cifras colando texto ChordPro.”', 'As mesmas seis origens de “Adicionar”.', 2, 'P'],
  ],
  fn: `Menu ☰ | topo, 48×48 | fica | Certo.
Agenda | topo, 40×40 | sai | Já está no menu.
Adicionar (+) | topo, 48×48 | muda | Botão com a palavra “Adicionar”.
Ordenar por | topo, 48×48 | muda | Etiqueta que diz a ordem em uso.
Recarregar | topo, 40×40 | sai | O app recarrega ao voltar; puxar a lista faz o resto.
Filtrar | abaixo da barra, 40×40 | muda | Etiquetas; aplicam ao tocar, sem diálogo.
Linha da música | 393×72 | muda | Abre a cifra; diz “sem cifra” quando não há.
Quadrado com a inicial | à esquerda | sai | Repete a primeira letra do nome.
Anexar | à direita, 48×48 | muda | Menu ⋮.
Ações ⋮ | à direita, 48×48 | fica | Certo.
Páginas ‹ › | fim da lista | muda | A página abre no topo, com o artista como divisor.
Abrir no Estudo, Abrir no Modo Palco | menu da música, 1º e 3º | fica | Juntos, no alto.
Religar gravação | menu, 2º | muda | Só quando a gravação sumiu do lugar.
Editar cifra, Histórico, Editar dados | menu, 4º, 6º e 7º | fica | Bons nomes, com ícone.
Nova versão (outra língua) | menu, 5º | fica | Raro, mas é o único caminho.
Remover | menu, 8º, colado em “Editar dados” | muda | Separado por uma linha, com “Desfazer”.
Ordenação “Ensaio: artista · tom · andamento · compasso” | última opção | muda | Vira “Para ensaio”.
BPM mínimo e máximo, tom, compasso | diálogo de filtro | muda | Uma folha baixa por etiqueta.
Busca | não existe | entra | Nome, artista e, depois, trecho da letra.` });
T.push({ g: 'Repertório', id: 'COL', nome: 'Adicionar e colar cifra', arq: 'library_page.dart',
  veredito: 'Quem cola a cifra como ela aparece nos sites, com o acorde em cima da letra, perde todos os acordes.',
  pensa: '“Achei num site, copiei, vou colar.” A pessoa não sabe em que formato aquilo está.',
  bom: 'Em ChordPro, reconhece título, tom, seções e acordes de primeira.',
  hoje: [['biblioteca-mais-cel', 'Hoje, menu “+”', [[4, 296, 42]]], ['biblioteca-colar-cel', 'Hoje, colando', [[2, 312, 300], [1, 312, 470], [3, 312, 570]]]],
  prop: [['adicionar', 'Proposta: por origem'], ['colar', 'Proposta: colar']],
  gaps: [
    [3, 'O formato dos sites entra com zero acordes', 'Testei a mesma música nas duas formas. Em ChordPro: 2 acordes e o título. Com o acorde em cima da letra: 0 acordes, título vazio e 5 linhas que viraram letra. Não está nas pendências.', 'Reconhecer o formato, dizer “Reconheci 9 acordes” e mostrar como vai ficar.', 2, 'M'],
    [2, 'Pede “ChordPro”, um nome que o músico não conhece', 'É a única instrução do campo.', 'Aceitar do jeito que vier.', 2, 'P'],
    [1, 'Título repetido entra por cima', 'Vira nova versão da música que já existe; o aviso, com volta, só vem depois de gravar [[library_page.dart:239]].', 'Perguntar antes: nova versão ou outra música.', 2, 'P'],
    [1, 'O menu “+” é organizado por formato', 'Adicionar cifra, Importar cifra, pasta, planilha (.xlsx), Casar áudios.', '“O que você tem em mãos?”, com seis respostas.', 2, 'P'],
  ],
  fn: `Adicionar cifra | menu, 1º | muda | “Uma cifra copiada”.
Importar cifra | menu, 2º | muda | “Um arquivo de cifra”.
Importar pasta de músicas | menu, 3º | muda | “Uma pasta de músicas”.
Importar planilha (.xlsx) | menu, 4º | muda | “Uma planilha”.
Casar áudios com a biblioteca | menu, 5º | muda | “Áudios para músicas que já estão aqui”.
Um áudio | não existe aqui | entra | Primeiro item, se você concordar.
Campo de colar | 265×272, num diálogo | muda | Tela inteira, qualquer formato.
Título, artista e tom | não existem aqui | entra | Já preenchidos com o que foi reconhecido.
Cancelar | 81×48 | muda | ✕ na barra.
Salvar | 89×48 | muda | “Salvar na biblioteca”, fixo embaixo.` });
T.push({ g: 'Repertório', id: 'DAD', nome: 'Dados da música', arq: 'library_page.dart',
  veredito: 'Nove campos num diálogo que não rola.',
  pensa: 'Quase sempre a pessoa entra para corrigir o nome, o artista ou o tom.',
  bom: 'Aproveita os dados que já vêm dentro do arquivo de áudio.',
  hoje: [['biblioteca-editar-dados-cel', 'Hoje', [[3, 322, 256], [1, 322, 592], [2, 128, 667]]]],
  prop: [['dados', 'Proposta']],
  gaps: [
    [3, 'Os campos não cabem na tela', 'Estoura 1 px em 393×851 e 185 px no iPhone 8. Com o teclado aberto são 285 px, e os botões cobrem os campos [[library_page.dart:656]]. A faixa listrada é o aviso de teste do Flutter; no app instalado, o campo só aparece cortado.', 'Tela própria que rola, com o essencial em cima.', 0, 'P'],
    [2, '“Sugerir do arquivo” troca o que você digitou', 'Os campos são sobrescritos [[library_page.dart:711]].', 'Preencher só o que está vazio e dizer o que mudou.', 2, 'P'],
    [1, 'O raro vem antes do comum', 'Álbum, ano e faixa aparecem antes do tom.', '“Mais dados”, recolhido.', 2, 'P'],
  ],
  fn: `Título, Artista | 1º e 2º campo | fica | O essencial em cima.
Álbum, Ano, Faixa | 3º a 5º campo | muda | “Mais dados”.
Tom preferido | 6º campo, texto livre | muda | Terceiro lugar, com lista de tons.
Idioma, Adaptador, Obra original | 7º a 9º campo | muda | “Mais dados”.
Sugerir do arquivo | 173×48 | muda | “Completar”: só o que está vazio.
Cancelar e Salvar | fim do diálogo | muda | ✕ na barra e Salvar fixo embaixo.
BPM e compasso | não existem aqui | entra | Aparecem na lista, mas não dá para corrigir aqui.` });
T.push({ g: 'Repertório', id: 'EDC', nome: 'Editor de cifra', arq: 'editor_de_cifra.dart',
  veredito: 'Tocar na palavra e escolher o acorde é a ideia certa. Falta margem para errar.',
  pensa: 'Ouviu, achou o acorde errado, quer trocar ali mesmo e voltar a tocar.',
  bom: 'Edita direto na letra e pergunta antes de sair com mudança.',
  ordem: 'h0 h1 p0',
  hoje: [['editor-cifra-cel', 'Hoje', [[1, 292, 56], [5, 176, 98], [2, 316, 98], [3, 138, 246]]], ['editor-cifra-cel-acorde', 'Hoje, escolhendo acorde', [[4, 340, 196]]]],
  prop: [['editorCifra', 'Proposta']],
  gaps: [
    [2, 'Não dá para desfazer', 'Um toque errado troca o acorde; a saída é fechar sem salvar.', '↶ e ↷ na barra.', 4, 'M'],
    [2, 'Letra e seções só em código', 'Para corrigir uma palavra ou criar um refrão é preciso escrever ChordPro ou JSON.', '“Editar letra e seções” no próprio modo por toque.', 4, 'M'],
    [2, 'Palavras curtas são alvos pequenos', '31 dos 57 alvos têm menos de 48 px; “a” e “o” têm 23 de largura.', '52 px de altura e folga de toque em volta da palavra.', 4, 'P'],
    [2, 'Cinquenta acordes antes dos sete que a música usa', '12 notas, 12 maiores, 12 menores e 15 variações [[editor_de_cifra.dart:847]].', '“Nesta música” primeiro; o resto em “Outro acorde”.', 4, 'P'],
    [1, '“JSON” à vista do músico', 'É uma das três abas.', 'No ⋮, como “Texto (avançado)”.', 4, 'P'],
  ],
  fn: `Voltar | topo, 48×48 | fica | Já pergunta quando há mudança.
Salvar cifra | topo, em texto | muda | Botão cheio; apagado enquanto nada mudou.
Por toque | aba, 117×48 | muda | É o modo da tela; não precisa de aba.
JSON | aba, 70×48 | muda | Menu ⋮.
ChordPro | aba, 95×48 | muda | Menu ⋮.
Palavra | de 23 a 80 px de largura | muda | Alvo com folga; o acorde fica em cima, como na cifra.
Remover acorde deste trecho | topo da folha, 245×48 | muda | “Tirar”, ao lado da palavra.
Nota, maiores, menores, dissonâncias | folha com 51 botões | muda | Atrás de “Outro acorde”.
Desfazer e refazer | não existe | entra | O que mais falta para editar sem medo.
Ouvir daqui | não existe | entra | Confere o acorde na gravação sem sair da tela.` });
T.push({ g: 'Repertório', id: 'HIS', nome: 'Versões da cifra', arq: 'revisoes_da_cifra_page.dart',
  veredito: 'Guarda as 20 últimas versões. Falta dizer, em palavras, o que mudou.',
  pensa: '“Alguém mexeu nessa cifra. O que mudou? Quero a de antes.”',
  bom: 'Nada se perde ao editar, e o app explica por que a versão em uso não se apaga.',
  hoje: [['historico-cifra-cel-menu', 'Hoje, com o menu aberto', [[2, 330, 180], [1, 60, 230]]]],
  prop: [['historico', 'Proposta']],
  gaps: [
    [2, 'A comparação mostra ChordPro cru', 'As duas versões são comparadas linha a linha, no texto com colchetes [[revisoes_da_cifra_page.dart:429]].', '“3 acordes trocados no Refrão”, “Tom de G para A”.', 4, 'M'],
    [1, 'Tudo fica atrás do ⋮', 'Usar, comparar, fixar e apagar.', '“Comparar” e “Voltar para esta” à vista.', 4, 'P'],
  ],
  fn: `Usar esta versão | menu ⋮ | muda | “Voltar para esta”, à vista.
Comparar | menu ⋮ | muda | À vista, com a diferença em palavras.
Fixar | menu ⋮ | fica | Protege da limpeza automática.
Apagar | menu ⋮ | fica | Explica quando não pode.
“1 de 20 revisões guardadas” | topo | muda | Vira frase no fim da lista.` });
T.push({ g: 'Repertório', id: 'IMP', nome: 'Importar áudio', arq: 'audio_import_page.dart',
  veredito: 'O caminho em cinco etapas está certo (ADR-0054). O texto fala com quem programou, não com quem toca.',
  pensa: '“Tenho a gravação, quero a cifra.” A pessoa espera ouvir, conferir e salvar.',
  bom: 'Etapas visíveis, tudo no aparelho e um resumo honesto do que foi feito.',
  ordem: 'h0 p0 p1 h1 p2 h2 p3 h3 p4',
  hoje: [['importar-audio-cel-1b', 'Hoje, etapa 1', [[6, 146, 352], [2, 344, 766]]], ['importar-audio-cel-3a', 'Hoje, etapa 3', [[5, 316, 386], [3, 28, 531]]], ['importar-audio-cel-4a', 'Hoje, etapa 4', [[4, 344, 186], [1, 280, 582]]], ['importar-audio-cel-5', 'Hoje, etapa 5', [[1, 320, 296]]]],
  prop: [['importar1', 'Proposta, etapa 1'], ['importar2', 'Proposta, etapa 2'], ['importar3', 'Proposta, etapa 3'], ['importar4', 'Proposta, etapa 4'], ['importar5', 'Proposta, etapa 5']],
  gaps: [
    [3, 'Dá para concluir sem cifra e ganhar “Parabéns”', '“Confirmo a cifra e o tom” aceita cifra vazia; o resumo diz “Cifra: Não realizada”.', 'Mostrar a cifra antes de salvar, só confirmar cifra que existe e dizer no fim o que ainda falta.', 4, 'M', 1],
    [3, 'O botão de avançar é só “›”', 'Em quatro das cinco etapas [[lib/src/design/kentron_widgets.dart:403]].', 'Verbo no botão: Analisar, Continuar, Salvar cifra.', 0, 'P'],
    [2, 'Na letra, o maior botão é o mais técnico', '“Medir aderência” é dourado e ocupa a linha; “Sem letra”, que destrava a etapa, é o menor.', 'Três escolhas: colar, deixar para depois, transcrever.', 4, 'P'],
    [2, 'Três botões dourados iguais na cifra', 'Salvar, Medir afinação e Ver dicionário têm o mesmo peso. Embaixo, duas caixas que se excluem.', '“Salvar cifra” e “Em revisão”; o resto vira texto.', 4, 'P'],
    [2, 'Linguagem de laboratório', '“Transcrição (do ASR ou colada)”, “núcleo: mir_engine 0.1.0”, “aderência”.', 'Palavras de ensaio; o técnico fica em “Mais ferramentas”.', 4, 'P'],
    [2, 'A etapa 1 não diz que arquivo entrou', 'Só “Concluído”.', 'Nome, duração e “Trocar”.', 4, 'P'],
  ],
  fn: `Escolher arquivo de áudio | etapa 1, 361×48 | fica | Um botão, uma tarefa.
Compasso | etapa 1, lista | muda | Recolhido: “o app descobre sozinho”.
Voltar, duas vezes | barra e rodapé | muda | Um só, na barra.
› | rodapé, 64×48 | muda | Largura inteira, com o verbo da etapa.
Andamento, Tom, Compasso | etapa 2, três cartões | fica | Ganham “Corrigir” em cada um.
Modo avançado | etapa 2, 361×56 | muda | “Mais ferramentas”.
Obter partitura, Linha do baixo, Identificar instrumento, Separar stems, Importar stems | etapa 2 | muda | Saem do caminho; ficam em “Mais ferramentas” e no Estudo.
Letra e Transcrição | etapa 3, dois campos | muda | Um campo só.
Copiar letra para transcrição | etapa 3 | sai | Com um campo só, não faz falta.
Medir aderência | etapa 3, 361×48 | muda | Roda sozinha quando há letra e áudio.
Sem letra | etapa 3 | muda | “Deixar para depois”.
Salvar cifra | etapa 4, 361×48 no alto | muda | Rodapé, depois de ver a cifra.
Quatro afinações e Medir afinação | etapa 4 | muda | “Afinação”, recolhida.
Ver dicionário de acordes | etapa 4 | muda | Tocar no acorde abre o desenho.
Confirmo / Cifra em revisão | etapa 4, duas caixas | sai | Os dois botões do rodapé dizem o mesmo.
Ir para o Estudo | etapa 5, 361×48 | fica | Próximo passo natural.
Finalizar | etapa 5, 104×48 | muda | “Abrir no palco”.
Ouvir com o clique | não existe na etapa 2 | entra | O jeito mais rápido de conferir tom e andamento.` });
T.push({ g: 'Repertório', id: 'PAS', nome: 'Importar pasta', arq: 'importar_pasta_page.dart',
  veredito: 'Segura: não duplica nem move sem pedir. Falta mostrar o andamento.',
  pensa: '“São 49 músicas. Quanto falta? Posso parar?”',
  bom: 'A opção recomendada já vem marcada e explica por quê.',
  hoje: [['importar-pasta-resultado-cel', 'Hoje', [[1, 330, 222], [2, 306, 726], [3, 346, 806]]]],
  nota: 'O caminho interno da pasta foi coberto na foto.',
  prop: [['pasta', 'Proposta']],
  gaps: [
    [2, 'Caminho interno e “hash” na tela', '“Pasta padrão do app: /…/acervo” e “a deduplicação é pelo hash do arquivo”.', 'Nome da pasta e número de áudios.', 4, 'P'],
    [2, 'Sem contagem nem como parar', 'Só um círculo girando dentro do botão [[importar_pasta_page.dart:263]].', '“18 de 42 · Rio de Quinta” e “Parar”.', 4, 'M'],
    [1, 'O resumo não diz o que fazer', '“Novas: 42 · Repetidas: 6 · Copiadas: 0 · Movidas: 0 · Falhas: 1”.', 'Uma linha por resultado, com “Ver” na que falhou.', 4, 'P'],
  ],
  fn: `Escolher pasta | cartão, 162×48 | fica | Depois de escolhida, vira “Trocar”.
Manter, copiar ou mover | três opções abertas | muda | Uma linha com a recomendada e “Mudar”.
Importar | 702 px abaixo do topo | muda | Fixo embaixo, com a quantidade.
Parar | não existe | entra | O que já entrou continua.` });
T.push({ g: 'Repertório', id: 'PLA', nome: 'Importar planilha', arq: 'importar_export_page.dart',
  veredito: 'Já mostra tudo antes de gravar.',
  pensa: '“Minha lista está no Excel, com as minhas colunas.”',
  bom: 'Prévia com novas, repetidas e inválidas; nada é gravado antes de confirmar.',
  hoje: [['importar-export-cel', 'Hoje', [[1, 264, 168]]]],
  prop: [['planilha', 'Proposta']],
  gaps: [[1, 'Não diz que colunas espera', '“Escolha o export .xlsx do app atual.”', 'Mostrar o que entendeu de cada coluna e oferecer um modelo.', 4, 'M']],
  fn: `Escolher planilha | cartão, 178×48 | fica | Um botão, uma tarefa.
Colunas reconhecidas | não aparecem | entra | “Cantor → Artista”, com troca.
Corrigir linha com erro | só informa | entra | Leva à linha e ao motivo.
Baixar um modelo | não existe | entra | Para quem começa do zero.` });
T.push({ g: 'Repertório', id: 'CAS', nome: 'Juntar áudios', arq: 'casar_lote_page.dart',
  veredito: 'Acerta no essencial: nada é anexado sem confirmação.',
  pensa: '“Baixei os áudios. Ligue cada um à música certa e me mostre os duvidosos.”',
  bom: 'Explica o motivo de cada par: nome, duração ou os dois.',
  hoje: [['casar-lote-resultado-cel', 'Hoje', [[1, 330, 350], [2, 352, 458], [3, 352, 530]]]],
  prop: [['casar', 'Proposta']],
  gaps: [
    [2, 'O duvidoso já vem marcado', '“Título confere (sem duração para comparar)” entra com a caixa ligada.', 'Separar em Prontos, Confira e Sem par. Só os prontos vêm marcados.', 4, 'P'],
    [2, 'Sem par, o nome do arquivo some', 'No lugar aparece “nenhuma obra sem gravação com este título”, duas vezes.', 'O nome do arquivo em cima; o motivo embaixo.', 4, 'P'],
    [1, 'Não dá para escolher à mão', 'O arquivo sem par fica de fora.', '“Escolher” abre a busca da Biblioteca.', 4, 'M'],
  ],
  fn: `Escolher a pasta | 361×48 | fica | Certo.
Caixa por arquivo | 361×80 | fica | A linha inteira é tocável.
Caminho completo do arquivo | texto da linha | sai | Só o nome do arquivo.
Anexar 2 marcados | 361×48 | muda | “Juntar 1 áudio”, fixo embaixo.
Ouvir antes de juntar | não existe | entra | Resolve a dúvida em dois segundos de escuta.` });

T.push({ g: 'Estudar', id: 'EST', nome: 'Estudo', arq: 'study_page.dart',
  veredito: 'O acorde que anda com a gravação é o melhor recurso do app. Hoje ele tem 28% da tela.',
  pensa: '“De novo, do refrão, mais devagar.” A pessoa alterna entre ouvir, parar, voltar e tocar, sem tirar o olho da cifra.',
  bom: 'Destaca o acorde da vez e mostra agora e depois, com a contagem em segundos.',
  hoje: [['estudo-cel', 'Hoje, no celular', [[2, 304, 180], [5, 354, 232], [3, 320, 398], [6, 200, 554], [1, 372, 586], [4, 372, 650]]], ['estudo-i8', 'Hoje, no iPhone 8', [[1, 346, 590]]]],
  prop: [['estudo', 'Proposta, no celular'], ['estudoI8', 'Proposta, no iPhone 8'], ['estudoOuvir', 'Proposta, trocando o que ouve']],
  gaps: [
    [3, 'A cifra fica com 28% da tela', '240 de 851 px. No iPhone 8 sobram 56 px (8%), menos de duas linhas.', 'Player compacto, para uma mão; as ferramentas vão para o ícone de ajustes. O que está tocando fica escrito, com as opções de ouvir a um toque.', 4, 'M', 1],
    [2, 'Sem tempo e sem “voltar 5 segundos”', 'A barra não mostra minuto nem duração.', '0:14 de 4:12, com botões de −5 e +5.', 4, 'P'],
    [2, 'O maior botão da tela é “Excluir stems e separar novamente”', '294×48 px, logo acima da cifra. Ele confirma antes, mas está no lugar errado.', 'Vai para “O que ouvir”, no fim.', 0, 'P'],
    [2, 'Linha comprida some à direita', '“…já conhece essa con”: o acorde que vem depois não aparece.', 'Quebrar com o acorde preso, como no Palco.', 4, 'P'],
    [1, '“A”, “B”, “÷2” e “×2” sem explicação', 'Quatro botões de letra solta.', '“Trecho”: um toque no começo, outro no fim. Metade e dobro vão para os ajustes.', 4, 'P'],
    [1, 'Palhetada com alvo de 24 px', '102×24 px.', '48 px, dentro dos ajustes.', 4, 'P'],
  ],
  fn: `Voltar | topo, 48×48 | fica | Certo.
Editar cifra | topo, 48×48 | muda | Menu ⋮.
Compasso e luz | primeira linha | muda | Subtítulo da barra.
Ouvir: mix completa | lista, 192×48 | muda | Etiqueta com o que está tocando, na faixa do acorde. Um toque troca.
Barra de tempo | sem minutos | muda | Minutos e as seções da música, tocáveis.
Tocar | à esquerda, 56×56 | muda | 60 px no centro do rodapé, ao alcance do polegar.
− e + BPM | 48×48 cada | muda | Etiqueta “85% · 82 BPM”.
÷2 e ×2 | 64×48 cada | muda | Ajustes.
Clique do metrônomo | 48×48, alto-falante riscado | muda | Ajustes, com a palavra “Clique”.
A e B | 64×48 cada | muda | “Trecho”.
Excluir stems e separar novamente | 294×48 | muda | Fim de “O que ouvir”.
Excluir stems | 141×48 | muda | Idem.
Agora → Depois | faixa | fica | Sobe para junto da cifra.
Palhetada | 102×24 e oito casas | muda | Liga quem quer, nos ajustes.
Acorde da vez destacado | na cifra | fica | A melhor ideia do app.
Voltar e avançar 5 segundos | não existe | entra | O gesto que mais se repete ao tirar uma música.` });
T.push({ g: 'Estudar', id: 'PAR', nome: 'Partitura', arq: 'score_page.dart',
  veredito: 'Toca e acompanha o compasso. Os controles é que encolheram.',
  pensa: 'Quem lê partitura quer ver a frase inteira, não um compasso por vez.',
  bom: 'Partitura e tablatura da mesma gravação, com o compasso da vez aceso.',
  hoje: [['partitura-cel', 'Hoje', [[1, 376, 192], [2, 372, 384], [3, 372, 470]]]],
  nota: 'A clave aparece como um quadrado só na foto: a fonte musical não carrega no ambiente de teste.',
  prop: [['partitura', 'Proposta']],
  gaps: [
    [2, 'Controles de 26 px de altura', 'Tudo é encolhido para caber numa linha [[score_page.dart:604]].', 'Três botões de 48 px: Partitura, Tablatura, Piano.', 5, 'P'],
    [1, 'Avisos de diagnóstico', '“0 fora da afinação · 2 fora da grade · 1 cortada(s) no compasso · 3 nota(s) de baixa confiança”.', '“3 notas para você conferir”; o toque leva até elas.', 5, 'P'],
    [1, 'Um compasso por linha', '16 compassos viram 1.637 px de rolagem.', 'Dois por linha em pé, quatro deitado.', 5, 'M'],
  ],
  fn: `Cinco cartões (tom, compasso, andamento…) | topo, rolam de lado | muda | Subtítulo da barra.
Instrumento | texto de 10 px | muda | Subtítulo da barra.
Partitura polifônica (piano) | 130×26 | muda | “Piano”, 48 px.
Partitura e Tablatura | 62×26 cada | muda | 48 px.
Tocar | 50×50 | muda | O mesmo player do Estudo.
Velocidade 1× | 68×24 | muda | Etiqueta de 48 px.
A e B | 64×48 cada | muda | “Trecho”.
“Compasso 1 de 16” | texto | sai | O compasso aceso já diz.` });
T.push({ g: 'Estudar', id: 'BAI', nome: 'Linha do baixo', arq: 'linha_do_baixo_page.dart',
  veredito: 'Uma lista de notas sem ritmo.',
  pensa: 'O baixista pensa em compasso e acorde: “no G, duas no começo e uma no quatro”.',
  bom: 'As notas são grandes e fáceis de ler.',
  hoje: [['linha-baixo-cel', 'Hoje', [[1, 200, 102], [2, 340, 56]]]],
  prop: [['baixo', 'Proposta']],
  gaps: [
    [2, 'Notas sem compasso nem tempo', '“4 notas por linha”, numa grade corrida. A outra forma que você pediu, por batida, não foi feita.', 'Caixas por compasso, com o acorde em cima e o silêncio marcado.', 5, 'M'],
    [1, 'Não toca', 'O único botão da tela é Voltar.', 'O player do Estudo, com a nota da vez acesa.', 5, 'M'],
  ],
  fn: `Voltar | topo, 48×48 | fica | Certo.
Grade de notas | quatro por linha | muda | Por batida: quatro tempos em cada compasso, dois compassos por linha.
Acorde de cada compasso | não aparece | entra | É por ele que o baixista se guia.
Player | não existe | entra | Igual ao do Estudo.
Ver em tablatura | não existe aqui | entra | Leva à Partitura, que já desenha.` });
T.push({ g: 'Estudar', id: 'DIC', nome: 'Dicionário de acordes', arq: 'chord_dictionary_page.dart',
  veredito: 'Desenhos bons, com casas e número de dedos. Erra o nome de uma nota.',
  pensa: '“Como faz esse D/F#?” A pessoa quer uma posição fácil, agora.',
  bom: 'Várias posições por acorde, em violão e teclado, respeitando a afinação.',
  hoje: [['dicionario-cel', 'Hoje', [[2, 116, 106], [1, 136, 714]]]],
  prop: [['dicionario', 'Proposta']],
  gaps: [
    [2, 'D/F# mostra “Gb”', 'A terça de Ré aparece como Sol bemol: a tabela de nomes é fixa em bemóis [[crates/mir_engine/src/shapes.rs:196]], e a cifra segue outra regra.', 'A mesma grafia da cifra: D, F#, A.', 5, 'P'],
    [1, 'Listas de 24 px de altura', 'Violão e afinação, 105×24 e 244×24 px.', 'Dois botões de 48 px; a afinação desce para uma linha própria.', 5, 'P'],
  ],
  fn: `Glossário | topo, 48×48 | muda | “O que é acorde com baixo?”, ao pé do acorde.
Violão ou teclado | lista, 105×24 | muda | Dois botões de 48 px.
Afinação | lista, 244×24 | muda | Uma linha no fim; quase sempre é a padrão.
Notas do acorde | etiquetas “G · 1” | muda | Nota grande e o nome do grau.
Desenhos | dois por linha | fica | Claros e com número de dedos.
Todos os acordes em fila | 2.095 px de rolagem | muda | Etiquetas no topo; um acorde por vez.
Ouvir o acorde | não existe | entra | Confere de ouvido.` });
T.push({ g: 'Estudar', id: 'GLO', nome: 'Glossário', arq: 'glossario_page.dart',
  veredito: '267 termos e uma busca que funciona.',
  pensa: '“O que é rubato?” Uma pergunta, uma resposta curta.',
  bom: 'Definições de uma frase, em português claro.',
  hoje: [['glossario-cel', 'Hoje', [[1, 252, 391], [2, 372, 414]]]],
  prop: [['glossario', 'Proposta']],
  gaps: [
    [1, 'Asteriscos crus', '“Rubato (*Tempo Rubato*)”.', 'Itálico.', 5, 'P'],
    [1, 'A mesma categoria repetida em todo cartão', '“Dinâmica, Tempo, Expressão e Notação (Regência e Partitura)”, em cada termo.', 'Categorias como filtro, no topo.', 5, 'P'],
  ],
  fn: `Buscar termo | 361×48 | fica | No lugar certo.
Cartão do termo | lista | muda | Sem a categoria repetida; texto de 15 px.
Filtro por categoria | não existe | entra | Para quem quer ler, não procurar.` });
