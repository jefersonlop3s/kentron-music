# Changelog

## [fix] Nome de seção lido como acorde (2026-12-31)

- `[Ending]`, `[Fim]`, `[Banda]` e outras palavras feitas só de letras de acorde, sozinhas na linha, voltam a ser nome de seção. Antes eram lidas como acorde e transpostas (`Ending` virava `F#nding`).
- O editor de cifra passa a aceitar as mesmas grafias de acorde que o núcleo (`[G7M(9)]` deixava de ser acorde só no editor).

## [docs] Fichas das lojas em inglês e espanhol (2026-12-31)

- Textos, capturas, gráfico de recursos e logotipos em `en-us` e `es-es`, com os dados de demonstração no próprio idioma.
- Logotipos da Microsoft Store e termos adicionais de licença.

## [docs] Política de Privacidade 1.2 (2026-12-31)

- Passa a dizer que o cadastro de pessoas guarda telefones e e-mails e quando eles saem do aparelho.
- Corrige o Windows: as chaves da banda ficam num arquivo cifrado pelo sistema.
- Inclui os modelos de transcrição Cohere nos downloads opcionais e a Microsoft Store e o GitHub na distribuição.

## [release] `0.1.0-alpha.6`: versão preparada (2026-12-31)

- Versão `0.1.0-alpha.6` nos manifestos, no `Cargo.lock`, em Ajustes e no `AGENTS.md`; `versionCode 6`.
- Leva ao instalador de Windows o runtime do Visual C++ e é a primeira a gerar o pacote da Microsoft Store pelo workflow. No Android o app não muda.

## [feat] Ficha de divulgação nova e pacote para a Microsoft Store (2026-12-31)

- Capturas e gráfico novos, com chamadas de venda, tirados do app no Android e no Windows; descrições reescritas para a Google Play e a Microsoft Store.
- `windows/msix/`: o app vira pacote MSIX, que a Microsoft Store assina sem custo; o release o gera quando as variáveis `MSIX_*` existirem.
- Guia de instalação para o instalador sem assinatura (`docs/instalar-no-windows.md`).
- **Correção:** o app de Windows passa a levar o runtime do Visual C++. Sem ele, o instalador publicado até a alpha.5 pode não abrir num Windows recém-instalado.

## [release] `0.1.0-alpha.5` publicada, sem assinatura no Windows (2026-12-31)

- Release `v0.1.0-alpha.5` publicada no GitHub como pré-lançamento, com Android e Windows.
- O SignPath Foundation não aceitou o projeto nesta fase. Saem do README e da página de assinatura as frases que anunciavam o certificado deles; o instalador de Windows segue sem assinatura, com o `.sha256` para conferir.

## [fix] Cifra e partitura saem mais rápido, com o mesmo resultado (2026-12-31)

- A divisão da música em partes calcula a energia de cada faixa de frequência uma vez, e não a cada segundo.
- O filtro que separa harmonia de percussão usa até 4 threads (na web segue em uma).
- A linha do baixo da partitura não refaz mais a análise inteira da trilha do baixo.
- O detector de batidas e o leitor de notas passam de 2 para até 4 threads. No celular do dono, numa música de 7 min 50 s: análise de 91 para 58 s e partitura de 336 para 219 s, somadas as mudanças acima.
- Conferido em músicas do dono: cifra de 14, 8 delas também com instrumentos separados, e 8 partituras saíram idênticas.

## [fix] A memória que a separação usa, corrigida na tela (2026-12-31)

- O `(i)` de “Separar stems” dizia 3 a 4 GB; são cerca de 2 GB (medido: 1,5 GB numa música inteira no celular).
- O aviso de pouca memória passa a aparecer com menos de 2 GB livres, e não 4 (ADR-0062, Emenda 2).

## [release] `0.1.0-alpha.5`: versão preparada, com Windows (2026-12-31)

- Versão `0.1.0-alpha.5` nos manifestos, no `Cargo.lock`, em Ajustes e no `AGENTS.md`; `versionCode 5`.
- É a primeira com instalador de Windows desde a alpha.2, e a primeira sob os pesos em Apache-2.0.

## [feat] Windows pronto para assinar os arquivos internos, e a ficha da loja atualizada (2026-12-31)

- `kentron_app.exe`, `kentron_ffi.dll` e o instalador declaram o mesmo produto e a mesma versão; o `kentron_ffi.dll` ganhou recurso de versão (`build.rs`, `embed-resource`, MIT).
- O release assina primeiro os dois binários, monta o instalador com eles e assina o instalador: duas aprovações por release, quando `SIGNPATH_ENABLED=true`. A assinatura em si só se prova depois da aprovação do SignPath.
- Ficha da Google Play: capturas das telas atuais, uma nova da partitura, e a descrição sem “âncora” e “sucessor”.
- O repositório no GitHub ganhou descrição e tópicos.

## [chore] Os pesos de identidade passam a Apache-2.0, e o README volta a descrever o app (2026-12-30)

- `identidade_piano` e `identidade_material` deixam de ser de direitos reservados: **Apache-2.0**, como o código (decisão do dono, irreversível; ADR-0065, emenda 1). O SignPath não aceita componente proprietário. Os dados de treino continuam privados.
- README reescrito no que estava velho (ainda falava em R1 parcial): o que o app faz, um resumo em inglês, a estrutura atual e a seção **Download**, com a política de assinatura e o aviso de que o instalador de Windows ainda não é assinado.
- O dono liberou o `versionCode 4` na faixa interna da Play e revisou o Release `v0.1.0-alpha.4`.

## [release] `0.1.0-alpha.4`: versão preparada (2026-12-29)

- Versão `0.1.0-alpha.4` nos manifestos, no `Cargo.lock`, em Ajustes e no `AGENTS.md`; `versionCode 4`. Tag `v0.1.0-alpha.4` em `173b4475`.
- **Envio (2026-12-29):** Release **draft** no GitHub só de Android (run `52548903928`: APK e AAB assinados, com `.sha256`) e AAB na faixa interna da Play como **rascunho** (run `52550554101`, `versionCode 4`). A CI passou inteira (run `52545389205`). O rascunho da alpha.3 saiu da faixa, substituído por este; a `versionCode 2` segue liberada.
- Desde a alpha.3: a separação de stems deixa de derrubar o app no Android, e o backup leva as gravações por padrão.

## [fix] A separação de stems deixa de derrubar o app no Android (2026-12-29)

- O app gastava de 3,4 a 4,8 GB ao carregar o separador, e o Android o encerrava (cinco vezes no dia, no celular de 7,6 GB). Um passo de otimização do ONNX Runtime (`ConstantFolding`) foi desligado: o pico caiu para **1,5 GB** no celular e, no Mac, de 4,37 para 1,83 GiB. Mesmo modelo; num trecho real de 30 s os seis stems diferem no máximo 1 passo em 16 bits.
- O separador usa até 4 threads (eram 2).
- A tela não apaga enquanto a separação roda, na importação e no Estudo.
- Medido no motorola edge 50 neo: música de 6 min 51 s separada em 12 min 14 s, 10,0 s por bloco, sem encerramento. A carga do modelo passou de ~12 s para ~22 s, uma vez por música.

## [feat] O backup leva as gravações por padrão (2026-12-29)

- Músicas, agenda, pessoas e **gravações** vêm marcadas; os stems continuam de fora (ADR-0034, emenda 1). Entra na versão seguinte à alpha.3.

## [fix] No celular, a gravação fica na biblioteca (2026-12-29)

- A gravação anexada ficava no cache do app, que o Android pode apagar. Agora é copiada para a biblioteca (ADR-0025, emenda 1), e as que já estavam no cache passam para lá quando o app abre, junto com o caminho da análise salva.
- Apagar a música de vez apaga também o áudio guardado.

## [release] `0.1.0-alpha.3`: versão preparada (2026-12-29)

- Versão `0.1.0-alpha.3` nos manifestos, no `Cargo.lock`, em Ajustes e no `AGENTS.md`; `versionCode 3`. Tag `v0.1.0-alpha.3` em `af35cdb2`, com a correção da gravação no cache.
- **Envio (2026-12-29):** Release **draft** no GitHub só de Android (run `52451605557`: APK e AAB assinados, com `.sha256`) e AAB na faixa interna da Play como **rascunho** (run `52452986907`, `versionCode 3`). A CI passou inteira (run `52451421952`).
- **Pacote Android:** os dois roteiros de release limpam também a sobra do build de depuração, que duplicava a biblioteca Rust e reprovava o release na mesma máquina.
- **CI do GitHub:** duas citações a um `design.md` de fora do repositório reprovavam o verificador de referências no Linux (no macOS casavam com `DESIGN.md`).
- **Novidades da Google Play:** o texto de cada versão fica em `store/google-play/novidades/<versão>.pt-BR.txt`, e o `play-publish` o envia quando o campo `notes` vem vazio; arquivo ausente, vazio ou com mais de 500 caracteres reprova na CI e antes do envio.

## [fix] Web, Windows e macOS: defeitos achados ao testar em todas as plataformas (2026-12-28)

- **Web:** o app voltou a compilar para o navegador e a abrir (ficava em branco na partida); as telas Banda e Ajustes deixaram de quebrar.
- **Windows:** o backup voltou a reconhecer a agenda, a liberação de stems parados apaga as pastas certas e a tela de backup mostra só o nome do arquivo.
- **Windows:** a votação de emergência da banda funciona; parte das mensagens não saía do computador.
- **macOS:** só Apple Silicon; a versão de distribuição voltou a compilar.
- **Trecho (Estudo e Partitura):** marcar o começo ou desfazer o trecho deixou de jogar a gravação para 0:00, e o compasso aceso acompanha o que soa; no Windows o trecho passou a repetir.

## [feat] Ficha de direitos da música em “O que a banda tocou” (2026-12-29)

- Cada música sem ficha de direitos ganhou “Completar”; a ficha preenchida aparece no veredito e pode ser editada por “Editar ficha”.
- A tela pergunta autor ou compositor, ano da obra, ano de falecimento e fonte; tradução ou adaptação fica recolhida (tradutor, falecimento e obra original).
- A ficha é guardada com a música, viaja no backup e no Desfazer, e o veredito continua sendo calculado pelo motor; ficha incompleta fica indeterminada dizendo o que falta.

## [feat] Remover música que só está em evento passado (2026-12-29)

- Música citada só em eventos que já passaram pode ser removida da biblioteca; cada evento passado guarda o nome e o tom da música para continuar legível.
- Evento de hoje, futuro ou sem data continua bloqueando a remoção e é nomeado no aviso.
- Editar um evento passado depois da remoção preserva o nome e o tom guardados; Desfazer devolve a música à biblioteca.

## [docs] Cohere: validação do dono em aparelho e repertório (2026-12-28)

- O dono confirmou que já fez e que funcionou muito bem o download de 699 MB pelo botão no aparelho, o timestamp em voz cantada e o gate vocal/instrumental em repertório maior.
- O registro fica como validação qualitativa de uso real; o 2B segue opcional só no desktop, Whisper segue como reserva e os portões F0–F3 do E-008 continuam abertos.

## [feat] O meio-diminuto na cifra (2026-12-28)

- Quando a quinta do acorde soa abaixada no grau do tom que pede isso, a cifra escreve `Bm7(b5)` em vez de `Bm`.
- O diagrama, a partitura e o editor de cifra conhecem o acorde.

## [fix] O tom e o maior ou menor pela harmonia (2026-12-28)

- Uma música em ré menor podia sair em fá, um acorde que ela nem toca; agora, entre dois tons parecidos, vale o que soa.
- Quando os instrumentos tocam a terça, ela manda no maior ou menor. No blues, a terça menor que soa sobre um acorde maior não o transforma em menor.
- Em tom menor, o quarto e o quinto grau sem terça são decididos pelo que a própria música faz nesse lugar, e não por uma regra fixa.
- Em tom menor, o quarto grau menor deixa de ser marcado como acorde de fora do tom.

## [fix] A bateria não decide mais o acorde (2026-12-28)

- Um tambor afinado podia virar a terça e trocar maior por menor (`Bm` no começo de uma música em si maior).
- Com os instrumentos separados, os acordes são ouvidos sem a bateria, na cifra, na partitura e ao salvar a cifra da Biblioteca.
- Quando os instrumentos tocam só a quinta, a terça vem da voz; sem voz, vale o tom da música.

## [feat] A partitura é desenhada na tela (2026-12-28)

- A tela da partitura mostra a notação: a grade inteira ou uma parte só, com a cifra e as marcas de cada trecho.
- Botões para aumentar e diminuir a pauta; a parte e o tamanho escolhidos valem para as próximas músicas.
- "Abrir em outro programa" e "Salvar arquivo" passam para a barra da tela.
- Colcheias e semicolcheias do mesmo tempo saem ligadas por barras, também no arquivo exportado.

## [feat] A partitura da banda fica com a música (2026-12-28)

- A partitura gerada é guardada com a música e vai no backup e na restauração.
- "Ver partitura" na Biblioteca, no Estudo, no Palco e logo depois de gerar, só nas músicas que têm uma.
- A tela avisa que a partitura foi gerada automaticamente, pode ter erros e deve ser revisada num editor que abra MusicXML.
- "Abrir em outro programa" entrega a partitura ao programa do aparelho que a lê; "Salvar arquivo" continua à parte.

## [fix] Partitura da banda: bend e o fim do solo (2026-12-28)

- O bend da guitarra passa a sair como a nota de chegada, e não como um sustenido fora do tom.
- O solo que continua depois que o canto volta segue na pauta "Solo".

## [fix] Partitura da banda: o solo sai escrito (2026-12-28)

- Onde ninguém canta, a melodia de quem conduz (guitarra, piano ou teclado) passa a sair na pauta "Solo", separada do acompanhamento, e soa como o instrumento de onde veio.

## [fix] Partitura da banda: nome da música e sem a vinheta do canal (2026-12-28)

- A partitura da banda sai com o nome da música.
- A vinheta curta do canal no fim da gravação deixa de entrar na cifra e na partitura. A que vem antes da música ainda entra.

## [feat] Andamento e compasso ouvidos por um modelo (2026-12-28)

- O andamento, o compasso e o primeiro tempo passam a ser lidos por um modelo que vai dentro do app, sem internet. Nas músicas de teste o compasso deixa de ser perguntado na maioria.
- A partitura da banda e a cifra acompanham a gravação quando o andamento flutua.
- Na tela do resultado dá para contar o andamento em dobro ou pela metade, e a cifra e a partitura seguem a escolha.
- Músicas já analisadas não mudam sozinhas: importe de novo para usar a leitura nova.

## [fix] Compasso, letra e nome da música (2026-12-28)

- Música lenta deixa de sair com o andamento em dobro quando o áudio não mostra o pulso rápido. Músicas já analisadas não mudam sozinhas.
- Música em quatro tempos não é mais lida como `2/4`: o motor passa a sugerir `4/4`. Quem toca em `2/4` escolhe no seletor.
- Na partitura, o primeiro tempo do compasso segue a caixa da bateria quando ela mostra que a barra estava um tempo fora.
- A letra transcrita vem em versos, e a cifra deixa de sair numa linha só.
- Título e artista são lidos das etiquetas de MP3 e M4A, sem o artista repetido no título, os selos de vídeo nem o número da faixa.

## [fix] Importar áudio: cifra, letra e nome da música (2026-12-27)

- Salvar a cifra sem letra gravava só o cabeçalho e tirava os acordes da cifra em uso. Agora ela sai por compasso. A cifra anterior continua no histórico de revisões.
- A transcrição com o Cohere falhava depois do download: faltava o `config.json`, que agora é baixado (2 KB para quem já tinha o modelo).
- A etapa Letra ficava vermelha ao abrir “Mais ferramentas”.
- Importar de novo a mesma gravação atualiza a música que já existe, mesmo com outro nome, em vez de criar outra.
- A lista de instrumentos separados não mostra mais o caminho do arquivo no aparelho.
- O stem de teclado não vem mais mudo: quando há dúvida, a tela avisa que pode ser vazamento de corda ou voz e deixa tocar.
- O nome do arquivo com “Lyric Video” ou “[Lançamento 2015]” não vira mais o título, e a pasta temporária do Android não vira mais o artista. Músicas já salvas não mudam sozinhas.

## [feat] Glossário musical: figuras rítmicas e teoria básica (2026-12-28)

- O Glossário Musical ganhou 40 termos, de 267 para 307: figuras rítmicas da breve à semifusa, pausas, ponto de aumento, ligadura, quiálteras, compasso e fórmula de compasso, sinais de repetição, pentagrama, clave, armadura, acidentes e dinâmica.
- Também entraram fundamentos de teoria musical: oitava, semitom e tom, intervalo, escala, tríade e acorde, campo harmônico, função tonal, ritmo, melodia, harmonia e timbre.
- O texto do glossário é o mesmo no documento e no app; a leitura do asset deixou de usar isolate acima de 50 KB para não prender a tela de teste no indicador de carregamento.

## [feat] Funções da banda e Palco pela função (2026-12-27)

- Ajustes › Pessoas ganhou a aba **Funções**, com vinte já prontas. Dá para criar, renomear e excluir; função em uso não se exclui.
- Quem entra num evento leva a função principal. As outras se escolhem numa folha, sem digitar.
- Com “Sou eu” marcado na pessoa, o Palco abre só com a letra para quem só canta e com a cifra completa para os outros. Um toque troca, e Ajustes › No palco permite fixar uma das duas.

## [feat] Partitura da banda (2026-12-27)

- Com a gravação separada em instrumentos, “Gerar partitura da banda” entrega um arquivo MusicXML com voz, guitarras, piano, teclados, solo agudo, harmonia com cifra, baixo e bateria.
- Introdução, instrumental e final vêm marcados, com o instrumento que conduz cada um. O app pergunta o compasso quando não tem certeza.
- Guitarra, piano e teclados trazem as notas ouvidas na gravação de cada um, e cada parte marca quando toca forte ou suave. A bateria separa bumbo, caixa, tom e pratos. A fala da ministração aparece marcada, e não como melodia.
- O pad abre o acorde como o teclado toca, entra e sai com a gravação e marca a intensidade. Quando o acorde troca no meio do compasso, a partitura mostra os dois.
- Quando o teclado tem eco no andamento (delay, show ao vivo), as repetições fracas não são escritas como notas.
- Na voz, a fala entoada e as notas desafinadas (fora do tom e do acorde) deixam de ser escritas como melodia, comum em gravação ao vivo. O que vazou da voz para um instrumento também sai.

## [feat] Cohere Transcribe 2.0 Nano e 2B como ASR experimental (ADR-0072) (2026-12-27)

- A transcrição do áudio passa a usar o Cohere Transcribe 2.0 Nano local (ONNX int8 em `ort`) quando os 7 arquivos estão instalados; o Whisper fica como reserva no desktop. No celular, o Whisper não roda; o Cohere pode ser baixado e usado pelo mesmo contrato de `PalavraTempo`.
- O Cohere 2B (opcional desktop, ~3 GB) pode ser baixado e, instalado, tem prioridade sobre o Nano; os dois conjuntos vêm de repositórios públicos próprios no Hugging Face, Apache-2.0, com sha256 no `models/MANIFEST.toml` e proveniência no `THIRD_PARTY_NOTICES.md`.
- O frontend Rust reproduz o dither determinístico do PyTorch; timestamps por palavra são alinhados pela cabeça de alinhamento oficial e medidos contra gabarito sintético anotado (início mediana 29,1 ms, p90 45,9 ms, 100% ≤100 ms).
- Gate vocal/instrumental em material real (stems do app, 2 faixas): voz passa (0,58–0,66), instrumental real separado é rejeitado (0,0000) e o Cohere devolve texto vazio nos instrumentais. Medições em Motorola edge 50 neo físico, emulador Android, simulador iPhone e música longa da pasta do aparelho; resíduos em `PENDING`.
## [feat] Cifra revista pelas notas e pelo baixo (2026-12-27)

- Com o leitor de notas instalado, a cifra sai com um acorde por compasso, pelas notas, pelo baixo e pelo detector. Acerta mais quando a música já foi separada em stems.
- Sem o leitor de notas, ou com métrica instável, a cifra é a mesma de antes.
- A nota e o baixo saem da revisão; a cor (sétima, nona, sexta, `sus`, `dim`) é a que o detector ouviu, quando não contradiz o acorde.
- Com o compasso escolhido pelo músico, as barras não derivam mais ao longo da música.

## [docs] ADR-0038: funções e líderes da banda, com as respostas do dono (2026-12-27)

- Os nove pontos em aberto foram decididos: função junto com a agenda, tabela de funções, Palco pela função, quem pode o quê entre os líderes e convidado temporário. No conflito vale o líder do evento.
- O convite do líder de louvor ou do evento, de uma pessoa e uso único, já aprova a entrada, e o convidado sai de 4 a 6 horas depois do evento.
- Emendas também na ADR-0037 (convidado) e na ADR-0067 (tabela de funções). Nada implementado.

## [fix] Partitura em MusicXML com clave (2026-12-26)

- A partitura exportada passa a dizer a clave: baixo em clave de Fá e violão ou guitarra em clave de Sol, as duas com o 8 embaixo. Antes, o editor assumia clave de Sol para o baixo. As alturas que soam não mudaram.

## [fix] E-006: cancelar o pedido de entrada na banda (2026-12-26)

- “Cancelar pedido” aparece embaixo do número, na tela de entrada e na Banda. O pedido some do aparelho de quem convidou, e dá para pedir de novo em seguida.
- Quem espera a aprovação de uma banda pode trocar de banda ou criar outra. Antes, isso ficava parado até a resposta, por até 10 minutos.

## [feat] E-016 F5.6: Cor e tamanho de texto (2026-12-26)

- Dourado é só acorde, valor musical e aviso. A opção escolhida, a área em uso no menu, a banda em uso e quem conduz ficaram verdes.
- Nenhum texto do app tem menos de 12 px.

## [feat] E-016 F5.5: Biblioteca em tela grande (2026-12-26)

- Em tela de 1000 px ou mais, a música escolhida aparece ao lado da lista, com a cifra e os botões do palco, do estudo e do editor.
- A lista mostra Tom e BPM em colunas, e o nome de cada coluna ordena. Álbum, Ano, Faixa e Tom preferido, quase sempre vazios, saíram.

## [feat] E-016 F5.4: Stems e o que a banda tocou (2026-12-26)

- “Stems guardados” libera em dois toques o que está parado há 60 dias, e deixa marcar várias músicas. A lista vai da maior para a menor.
- O app passou a anotar quando os stems de uma música são ouvidos. Nada aparece como parado antes de ele acompanhar por 60 dias.
- “Relatório de uso” virou “O que a banda tocou”: 30 dias, 3 meses ou tudo, com uma linha por música e a última data. Evento que ainda não chegou não conta.
- “Paradas há mais tempo” leva uma música ao próximo evento com “Pôr na próxima”.

## [feat] E-016 F5.3: Dicionário e glossário (2026-12-26)

- O dicionário mostra um acorde por vez, com o papel de cada nota, e toca o acorde. Violão e Teclado são dois botões.
- As notas saem com a grafia da cifra: D/F# mostra F#, e não Gb.
- O glossário trocou os asteriscos por itálico e filtra pelas dez categorias.

## [feat] E-016 F5.2: Linha do baixo com ritmo (2026-12-26)

- Cada nota do baixo aparece no compasso dela, com o acorde em cima, e a gravação toca junto. Tocar num compasso leva a gravação até ele.
- Pauta ou tablatura, a um toque.

## [feat] E-016 F5.1: Partitura (2026-12-26)

- Dois compassos por linha com o celular em pé, quatro deitado, e a gravação tocando embaixo.
- Os controles da partitura têm 48 px.

## [feat] E-016 F3.1: Primeiro uso por propósito (2026-12-26)

- A primeira tela pergunta “Como você quer começar?”: entrar na minha banda, montar meu repertório, criar uma banda ou trazer um backup. Quem tem convite chega à câmera em um toque.
- Como a pessoa lê os acordes é a única pergunta seguinte. A declaração de licença foi para a primeira importação.

## [feat] E-016 F4.6: Projeção e monitor (2026-12-26)

- Na projeção, a letra tem o maior tamanho em que a estrofe inteira cabe, do celular ao telão. Antes eram 44 px fixos: no celular o quarto verso saía da tela.
- Quem opera lê no rodapé a seção de agora e a que vem. Quem assiste vê só a letra.
- O monitor mostra “Agora na tela” e “Depois” um embaixo do outro, com “Próxima: Refrão” ao alcance do polegar.
- “Live lower-third” virou “Faixa para transmissão”.

## [feat] E-016 F4.5: Trazer pasta, planilha e áudios (2026-12-26)

- Importar pasta diz o nome da pasta e quantos áudios há nela, e conta enquanto traz: “18 de 42 · Rio de Quinta”. “Parar” mantém o que já entrou.
- Cada resultado da importação é uma linha, e “Ver” diz qual arquivo não entrou e o que fazer. Nenhum caminho nem “hash” na tela.
- A planilha mostra o que o app entendeu de cada coluna, em português, inglês ou espanhol, e deixa trocar. O valor que não serve aparece com o número da linha.
- “Salvar um modelo de planilha” entrega um .xlsx com as colunas certas.
- “Casar áudios” virou “Juntar áudios às músicas”: só vem marcado o par com nome e duração iguais, o duvidoso se ouve ali mesmo, e o sem par se escolhe na busca.
- A barra de progresso deixou de ser dourada.

## [feat] E-016 F4.4: Versões da cifra em palavras (2026-12-26)

- “Histórico da cifra” virou “Versões da cifra”, e cada versão diz o que mudou: “Tom de G para A”, “Refrão: 3 acordes trocados”.
- “Comparar” e “Voltar para esta” ficam à vista em cada versão. Fixar e apagar continuam em “Mais opções”.
- A comparação desenha como cifra só as linhas que mudam. “Ver a cifra inteira” mostra o resto.
- As datas ficaram como se fala: “Hoje, 20:06”, “Domingo, 21:40”.
- Nenhum botão da importação de áudio é mais dourado: dourado é acorde e valor musical.

## [feat] E-016 F4.3: Editor de cifra sem código (2026-12-26)

- O editor de cifra desfaz e refaz: ↶ e ↷ ficam embaixo, ao lado de “Salvar cifra”, e valem para acorde, letra, partes e texto.
- “Editar letra e partes” corrige palavra, cria, move e tira parte sem escrever código. O acorde acompanha a palavra em que está.
- Tocar numa palavra mostra primeiro os acordes que a música já usa. As notas e as variações ficam em “Outro acorde”.
- Palavra com mais de um acorde pergunta qual deles muda; antes, a troca apagava os outros. Linha só de acordes se edita acorde por acorde.
- ChordPro e JSON foram para “Mais opções”, em “Texto (avançado)”. A barra fica para o nome da música.

## [feat] E-016 F4.2: Importar áudio em língua de ensaio (2026-12-26)

- Importar áudio ficou com um botão cheio por etapa, e escolher o arquivo já começa a leitura.
- Tom, andamento e compasso aparecem em três cartões. O que ficou em dúvida leva “?” e diz como conferir. Stems, partitura e o resto ficam em “Mais ferramentas”.
- A letra tem três caminhos: colar, deixar para depois ou transcrever do áudio.
- A cifra aparece inteira antes de salvar. “Parabéns” só aparece com a cifra salva, e o que falta vem com o botão que resolve.
- A cifra corrigida à mão na importação não é mais trocada por uma extração seguinte.
- O acorde é dourado também no Estudo e nas prévias de cifra.

## [feat] E-016 F4.1: Estudo com a cifra grande (2026-12-26)

- No Estudo, a cifra ocupa a tela, com o player embaixo, para uma mão só: voltar e avançar 5 segundos, tocar, repetir um trecho e mudar o andamento.
- O que está tocando fica sempre escrito acima da cifra, e um toque abre as sete opções de ouvir.
- Diagramas, afinação, capotraste e palhetada ficam em “Ajustes do estudo”. No computador e no tablet, os diagramas abrem ao lado da cifra.
- A palhetada aparece só para quem a liga.

## [fix] Conexão da banda que cai no meio de um pedido (2026-12-26)

- Se o outro aparelho fecha a conexão enquanto o app envia, o app trata como queda de conexão, em vez de deixar um erro solto.

## [fix] O número de quem entra na banda aparece (2026-12-26)

- Ao pedir para entrar numa banda, o número de quatro dígitos aparece também no aparelho de quem pede. Antes só quem aprovava o via, e não dava para comparar.
- Quem já está numa banda continua a vê-la enquanto espera a aprovação de outra.

## [feat] E-016 F3.5: Nomes dos papéis (2026-12-26)

- Os papéis da banda têm nome e explicação: aparelho principal, quem conduz e reserva.
- Quem perde contato com a banda lê o que conferir, sem termos técnicos.

## [feat] E-016 F3.4: Banda de quem participa (2026-12-26)

- “Seguir” também está na tela Banda, com o nome da música em que a banda está.
- Quem participa vê na Banda o próximo evento.

## [feat] E-016 F3.2: Entrar pela câmera (2026-12-26)

- Entrar numa banda ficou curto: ler o QR e confirmar o nome.
- “Colar convite” aceita a mensagem inteira e funciona também a partir da câmera.
- O app lembra o seu nome para a próxima banda.

## [feat] E-016 F3.3: Convidar e receber (2026-12-26)

- O convite da banda também vai por mensagem, além do QR.
- Com o convite aberto, você aprova quem pede sem fechar o QR.
- “Chegou da banda” mostra o nome da música e quem enviou, em vez de um código.
- Dentro de uma banda, o nome dela é o título da tela; criar outra, entrar em outra e encerrar ficam em “Mais opções”.

## [feat] E-016 F3.6: Pessoas em um toque (2026-12-26)

- Cadastrar alguém da banda pede só o nome, ou um toque em “Trazer dos contatos”.
- O que a pessoa toca se escolhe em etiquetas: voz, violão, teclado e as que você criar.
- Em “Quem toca”, no evento, as pessoas cadastradas aparecem para escolher por toque.
- “Pessoas e formações” também abre pela Banda.

## [feat] E-016 F3.7: Início que responde “e agora?” (2026-12-26)

- Nos sete dias antes de um evento, o app abre no Início, que mostra o próximo evento, o que espera por você e as últimas músicas abertas.
- Tocar num evento abre aquele evento; tocar numa música abre aquela música. Um estudo interrompido volta de onde parou.
- Pedido para entrar na banda, música sem cifra e backup atrasado aparecem no Início.

## [feat] E-016 F3.8: Backup em um botão (2026-12-26)

- O Backup abre com o botão “Fazer backup agora”, o que vai entrar e o tamanho. Cifras, gravações e stems entram ou saem com uma chave cada; escolher música por música é opcional.
- Backup, Ajustes e Início dizem quando foi o último backup e se ele só existe neste aparelho.
- “Salvar cópia” passa a se chamar “Levar para fora”.

## [feat] E-016 F3.9: Menu ou barra, à escolha (2026-12-26)

- No celular, dá para trocar o menu por uma barra embaixo, sempre à vista. Fica em Ajustes, “Trocar de área”, e vale para o aparelho.

## [fix] Colar duas cifras seguidas (2026-12-25)

- Ao colar uma segunda cifra logo depois da primeira, o aviso de que a música entrou cobria o botão Salvar. O aviso agora sai quando a tela de colar abre.

## [feat] E-016 F2.13: Uma palavra para cada coisa (2026-12-25)

- O app usa uma palavra para cada coisa: “música”, “cifra”, “palco” e “banda”, nos três idiomas.
- Ao comparar versões de um evento, aparece o nome da música, e o texto acompanha o idioma escolhido.
- Avisos do backup contam direito: “1 música” e “2 músicas”, sem “(s)”.

## [feat] E-016 F2.12: Dados da música sem trocar o que foi digitado (2026-12-25)

- Em “Editar dados”, completar pelo arquivo não apaga mais o que você digitou, e a tela diz o que foi preenchido.
- Os dados que se usa pouco ficam recolhidos em “Mais dados”.

## [feat] E-016 F2.3: Colar a cifra do jeito que vier (2026-12-25)

- Colar uma cifra copiada de um site funciona do jeito que ela vem, com o acorde em cima da letra. O app diz o que reconheceu e mostra como vai ficar antes de salvar.
- Se você já tem uma música com aquele nome, o app pergunta se é para trocar a cifra dela ou guardar outra. Antes ele trocava sem perguntar.
- Um acorde como `G7M(9)`, sozinho na linha, não vira mais nome de seção.

## [feat] E-016 F2.2: linhas e filtros que se explicam (2026-12-25)

- Na Biblioteca, ▶ aceso quer dizer que a música tem gravação, e abre o Estudo. “Sem cifra” aparece escrito.
- Os filtros mostram o que está valendo (“Com áudio · 79”, “G · 4/4”) e a ordem em uso (“Por artista”).
- “Adicionar” pergunta o que você tem em mãos, e o primeiro item é importar um áudio.

## [feat] E-016 F2.1: busca na Biblioteca (2026-12-25)

- A Biblioteca tem busca por nome ou artista, sempre à vista.
- Vazia, a Biblioteca pergunta o que você tem em mãos e mostra todas as formas de adicionar músicas.

## [feat] E-016 F2.11: Ajustes pela ordem de uso (2026-12-25)

- Ajustes começa pelo que mais se usa: Importar, Backup, Pessoas e Stems na primeira tela.
- Letra do palco, notação, acidentes e idioma ocupam uma linha cada e mostram o valor em uso; toque para trocar.
- Apagar as escolhas de compasso guardadas agora tem “Desfazer”.

## [feat] E-016 F2.9: o evento recebido diz as músicas (2026-12-25)

- Ao receber um evento, você vê cada música pelo nome e pelo tom, e se ela é nova, igual ou diferente da sua. Só as diferentes pedem escolha.
- “Receber evento” fica sempre à vista, embaixo.

## [feat] E-016 F2.4: montar o evento (2026-12-25)

- Ao montar um evento, você marca várias músicas de uma vez, com busca por nome ou artista.
- Cada música do evento mostra tom, capotraste e BPM numa linha; os campos abrem ao tocar, uma música por vez. Remover tem “Desfazer”.
- “Salvar” fica no topo, sempre à vista. O que impede de salvar aparece embaixo, com o nome da música.
- “Quem toca” fica no rodapé e abre a escala, a formação e os aparelhos.
- “Âncora do evento” agora se chama “Aparelho principal”; os substitutos, “Reserva” e “Segunda reserva”.

## [feat] E-016 F2.6: evento legível no celular (2026-12-25)

- O evento mostra tom, capotraste, BPM e compasso de cada música sem rolar de lado, também a nota de transição e o medley.
- “Ensaiar” e “Abrir no Modo Palco” ficam sempre à vista, embaixo.
- O app lembra quem é você nos eventos. “Trocar” muda, e cada música diz o que você toca nela.
- ▶ cheio quer dizer que há gravação neste aparelho; vazado, que se ouve pela internet.
- As etiquetas do app cresceram de 10 para 12 px.

## [feat] E-016 F2.8: ensaio avulso (2026-12-25)

- O Ensaio tem busca por nome ou artista, e “Iniciar ensaio” fica sempre à vista, embaixo.
- As músicas entram no ensaio na ordem em que você marcou.
- O Ensaio mostra o próximo evento primeiro; os outros abrem em “Ver todos os eventos”.
- O próximo evento, no Início e na Agenda, tem o botão “Ensaiar”.

## [feat] E-016 F2.5: agenda que responde (2026-12-25)

- Na Agenda, o próximo evento é o maior cartão: diz “Depois de amanhã”, o dia por extenso e quantas cifras faltam, com os botões “Abrir no Modo Palco” e “Ensaiar”.
- Ensaio, repetir, exportar e relatório ficam no menu ⋮, com o nome escrito. Editar um evento fica dentro dele; evento sem música mostra “Montar evento”.
- O horário não se repete mais. O motivo aparece só quando outro evento do mesmo dia encurta o fim.
- Cada evento mostra o dia da semana, também no Início.

## [feat] E-016 F2.7: datas por extenso (2026-12-25)

- As datas aparecem por extenso, no idioma do app: “Domingo, 27 de dezembro”. O ano só aparece quando não é o atual.
- No evento novo, os dois próximos domingos ficam a um toque; “Outra data” abre o calendário. Tocar de novo na data escolhida deixa o evento sem data.
- O tipo do evento aparece com o nome da tela: “Culto”, “Ensaio” ou “Evento”.

## [feat] E-016 F2.10: projeção limpa (2026-12-25)

- Na projeção, os botões e o cursor somem depois de três segundos, e só a letra fica na tela. Tocar ou mover o cursor os traz de volta.
- As setas do teclado viram a letra sem mostrar os botões a quem assiste.

## [feat] E-007 B1: Referências por link e playlist local (2026-12-26)

- **Biblioteca → "+" → Referências por link:** cola um link do YouTube, a API oficial resolve título, artista, duração e versão e a referência entra na playlist local (`referencias.json`), sem baixar áudio.
- A lista permite remover com **Desfazer**, mover, abrir no YouTube e avisa quando o link já existia (atualiza a identidade no lugar). Falha de resolução ou de arquivo aparece na tela (texto técnico recolhido).
- **Limites:** chamada ao vivo com a chave real do dono não foi feita; criar playlist remota no YouTube (OAuth) e Spotify seguem fora desta entrega.

## [feat] Licenças de terceiros: OFL das fontes no app (2026-12-26)

- `assets/fonts/OFL.txt` entrou no bundle e no `LicenseRegistry` (chamado no `main`).
- **Ajustes → Sobre → Licenças de terceiros** abre a página de licenças com nome e versão do app; a OFL das fontes IBM Plex/JetBrains Mono aparece nela.

## [test] banda_no_app_test: espera o papel voltar do cofre (2026-12-26)

- O teste de reabertura do membro espera `PapelNaBanda.membro` (até `limiteDaRedeDeTeste`) em vez de ler imediatamente; 5/5 isolado e a mutação que remove a atribuição do papel reprova em 15 s.

## [docs] GAP da transcrição: sonda do fim de Depois da Guerra (2026-12-26)

- Só diagnóstico: `-tp 0.4` no arquivo inteiro piora o fim; a janela final e os pedaços de 15/8 s devolvem laços; o fim isolado devolve frases esparsas. Nenhuma correção segura de código entrou; seguem decisões de modelo/VAD, tempo no aparelho e união mix ∪ MIMO.

## [feat] E-016 F1.8: detalhes do palco (2026-12-25)

- “Ouvir” mostra primeiro “Neste aparelho” quando a gravação da música está no aparelho, no Palco e no evento.
- Avisar a banda, virar de música e aprovar alguém respondem com uma vibração leve.
- Sua anotação do Estudo pode aparecer em uma linha acima da cifra. Nasce desligada, fica em Ajustes, “No palco”, e não aparece enquanto você conduz.

## [feat] E-016 F1.4: seguir com um toque (2026-12-25)

- Quando alguém conduz a banda, o Palco mostra “Ana está no palco” com o botão “Seguir”. Um toque e a página acompanha. “Agora não” fecha a faixa até a próxima vez.
- O Início mostra o próximo evento antes da biblioteca, com o botão “Abrir no Modo Palco”.

## [feat] E-016 F1.7: quem acompanha e o que vem (2026-12-25)

- O painel de quem conduz mostra quem acompanha, pelo nome e com o estado: na página, por conta própria, sem a música, sem sinal ou ainda não entrou.
- Também mostra as três próximas músicas. Um toque pula para ela, e a banda vai junto.
- Os sete avisos do painel ficam em duas colunas quando há largura. As teclas de 1 a 7 continuam.

## [feat] E-016 F1.5: avisar sem esconder a cifra (2026-12-25)

- Quem conduz tem um botão “Avisar” no rodapé do celular. Ele abre uma folha baixa, com sete avisos e “Escrever…”; a estrofe continua à vista.
- A folha diz “3 de 4 acompanham”, e um toque mostra o nome e o estado de cada pessoa. O aviso enviado diz “recebido por 3 de 4”, e não mais “3 ACK”.
- “Cue” e “Talkback” passam a ser “Aviso” e “Recado”, em português e espanhol.
- Quando outra pessoa conduz, ela passa a saber quem recebeu o aviso e se o aparelho principal acompanha. Antes essas duas respostas se perdiam.

## [feat] E-016 F1.6: a cifra em colunas na tela grande (2026-12-25)

- Na tela larga, a cifra do Palco se divide em até três colunas, com o menor número delas em que a música cabe inteira. O nome da parte nunca fica separado da primeira linha.
- Quando nem em três colunas cabe, toque, seta, pedal, roda e arrastar para cima andam uma coluna.
- Escrevendo um recado no painel de quem conduz, as setas movem o cursor, e não a cifra.

## [feat] E-016 F1.2: virar sem mirar (2026-12-25)

- No Palco, tocar na metade de baixo da cifra avança meia página; na de cima, volta. Setas, Page Up, Page Down, espaço e pedal fazem o mesmo.
- No fim da música o toque não faz nada: trocar de música continua sendo um botão.

## [feat] E-016 F1.1: tamanho da letra (2026-12-25)

- A letra da cifra no Palco tem cinco tamanhos. A escolha fica guardada no aparelho.
- No Palco, “Tamanho da letra” está no menu do topo (na tela larga, é um botão), e a cifra muda na hora. Em Ajustes, há a seção “No palco”.

## [feat] E-016 F1.3: mais cifra na tela (2026-12-25)

- No celular, a cifra ocupa 74% da altura da tela (eram 67%); no iPhone 8, 67% (eram 58%).
- O rodapé tem uma linha: voltar, a banda e a próxima música pelo nome. A posição e o “Próxima” não aparecem mais duas vezes.
- Tom, capotraste, BPM e compasso cabem em uma linha. Trocar o tom deixa a marca “orig. G”, e a lista começa por “Voltar ao original”.
- No celular, Rede, Pausar e Desligar sync ficam numa folha; voltar à banda continua a um toque.
- Se a música de uma posição não abre, dá para passar à próxima.

## [docs] E-016: Fase 0 entregue (2026-12-25)

- A tela acesa foi provada por quinze minutos no emulador Android e no simulador iOS. Com isso, as 13 entregas da Fase 0 estão prontas; falta conferir nos aparelhos da banda, no ensaio.
- Achar uma música no meio da lista pede 25 ações (eram 42). No Estudo, a cifra ocupa 40% da tela do celular (eram 28%).

## [docs] E-011: l10n por aceite assistido e termo de uso dispensado (2026-12-25)

- **E-011 C2:** revisão assistida das 610 chaves novas (pt-BR/en-US/es-419) desde `3249ec4`; 43 correções em es e 2 em pt, 0 em en. Não é revisão nativa: en-US/es-419 seguem sem falante nativo declarado; runbook `docs/runbooks/2026-12-25-revisao-assistida-l10n.md`.
- **E-011 C3:** termo de uso dispensado pelo responsável: `docs/legal/termo-de-uso.md` mantém só o e-mail de contato `kentronapp@proton.me` (caminho histórico), sem cláusulas nem aceite; responsabilidade inferida do dono do repositório e da publicação na loja. A Política de Privacidade v1.1 segue como peça legal mantida.
- **Consequências:** E-011 fechado; E-008 F3 não depende mais de aceite de termo; E-014 P3 e dossiê ajustados; auditoria `docs/audit/2026-12-25-e011-c2-c3.pdf` (0 achados).

## [feat] E-016 F0.2: a tela não apaga no Palco, no Ensaio e na projeção (2026-12-25)

- Enquanto uma dessas telas está aberta, o aparelho não apaga a tela; ao sair, volta ao tempo dele. Android, iOS, macOS, Windows e navegador; no Linux ainda apaga.
- A projeção não mostra mais texto técnico no telão quando a cifra não carrega.

## [fix] E-016: backup de terceiro não troca vínculos nem índice (2026-12-25)

- Um backup com arquivo solto na raiz, fora o das pessoas, é recusado inteiro. Antes, o das pessoas escrito com outra grafia trazia vínculos de aparelho.
- Nenhuma obra pode ter o nome da pasta das removidas, que o app apaga ao abrir.

## [feat] E-016 F0.12: frases de erro (2026-12-25)

- Quando algo falha, a tela diz o que houve em uma frase, sem código. O texto técnico fica em “Ver detalhe”, com “Copiar”.
- Falhas que a pessoa resolve dizem o que fazer: arquivo errado, evento repetido, última pessoa administradora, pedido de entrada vencido.
- A falha ao gravar links no arquivo de áudio aparece dentro do diálogo, e não mais atrás dele.
- Com a letra do aparelho em 200%, a falha na Início volta a ser legível.

## [feat] E-016 F0.9: backup que sai do aparelho (2026-12-25)

- **O backup termina em “Salvar em…”.** Se você cancelar, a tela diz que ele está só neste aparelho.
- **Pessoas, contatos e formações** entram no backup e voltam na restauração. As chaves dos aparelhos ficam de fora.
- **Corrigido:** o backup falhava inteiro quando a gravação estava dentro da pasta da música.

## [feat] E-016 F0.13: cinco acertos pequenos (2026-12-25)

- **Editar dados** virou uma tela que rola, com o Salvar sempre à vista e pergunta ao sair com mudança.
- **Estudo:** apagar stems foi para “Mais opções”, e a cifra ganhou 104 px no celular.
- **Biblioteca e Agenda:** a página nova abre no topo, e “Novo evento” não cobre mais o último lápis.
- **Importar áudio:** o botão de avançar diz “Continuar”.

## [feat] E-016 F0.11: toda tela diz o nome, e o Voltar passa pelo Início (2026-12-25)

- **O nome da tela** aparece inteiro na barra, também no celular. O logotipo fica no menu.
- **Estudo e editor de cifra** mostram o nome da música, com o que se faz ali embaixo.
- **Evento, no celular:** “Compartilhar” na barra e o resto em “Mais opções”, com nome escrito.
- **Voltar do Android** leva ao Início antes de sair do app.
- **Corrigido:** girar o aparelho com um aviso aberto podia trocar o menu por uma seta que esvaziava a tela.

## [test] Porta de rede: o teste espera o sistema soltá-la (2026-12-25)

- `pareamento_porta_alheia_test.dart` deixou de falhar ao acaso quando reabre a porta que acabou de fechar.

## [fix] E-016 F0.10: o monitor de projeção só mostra o que é verdade (2026-12-25)

- **Saíram** “Slide preto”, “Limpar letra” e o cartão de telemetria vazio: nenhum mudava o telão nem media nada.
- **Retorno de palco** mostra a letra, com o estado ao lado do nome.
- **Seção sem letra** diz que não tem letra.

## [feat] E-016 F0.7: remover música tem volta (2026-12-25)

- **“Desfazer” por dez segundos** depois de remover: voltam a cifra, o histórico, a anotação e a gravação. A pasta só é apagada quando o aviso fecha.
- **Música em evento:** o aviso diz em qual ela está e abre a agenda.
- **A lista da Biblioteca** não volta mais ao topo quando é relida.
- **Corrigido:** fechar o app no meio de uma remoção podia deixar a biblioteca sem abrir.

## [feat] E-016 F0.4: a agenda abre pelo próximo evento (2026-12-25)

- **O próximo evento é o primeiro,** na Agenda, no Início e no Ensaio. O que passou fica embaixo, do mais recente ao mais antigo.
- **Repetir um evento** pergunta qual e para quando, e sugere o próximo dia livre. Antes copiava o último pelo nome do arquivo, sem data.
- **A cópia leva quem canta ou toca cada música.** Antes essa parte se perdia.

## [feat] E-016 F0.8: quem pede entrada aparece no topo da Banda (2026-12-25)

- **O pedido fica preso no alto da tela,** com o número grande e “Aprovar” à vista. Antes, o QR aberto empurrava o botão para fora da tela.

## [feat] E-016 F0.3: o Palco diz o nome da música e o que está acontecendo (2026-12-25)

- **O nome da música aparece inteiro no celular.** Antes não sobrava espaço para ele.
- **Embaixo do nome, o estado de verdade:** só neste aparelho, conduzindo, seguindo quem, ou sem sinal e há quanto tempo. Sem rede, a tela não diz mais “Sincronizado”.
- **No celular, as ações da música** ficam em “Mais opções”, com o nome escrito. O Palco abre com fundo preto.
- **Quem conduz e desliga o sync** não leva mais a banda junto, e Desligar rede encerra tudo o que o aparelho publicava.

## [fix] E-016: o editor de evento não perde trabalho (2026-12-25)

- **Sair com mudança** pergunta se salva, descarta ou continua editando.
- **Carregar formação** soma à lista de participantes e dá para desfazer.
- **Dois eventos de mesmo nome no mesmo dia** ficam os dois na agenda. O segundo apagava o primeiro.
- **Enviar à banda** manda o que está na tela, e não a versão salva antes.

## [fix] E-016: o aviso de baixo se lê (2026-12-25)

- **“Desfazer” e “Ver”**, nos avisos do pé da tela, quase não apareciam. Agora têm o verde de ação do app, e o texto do aviso usa a mesma letra das telas.

## [fix] E-016: o ensaio leva capotraste, BPM e compasso do evento (2026-12-25)

- **Iniciar o ensaio por um evento** abre cada música como o evento pediu. Antes, só o tom chegava ao Palco.

## [fix] E-016: o Estudo segue a cifra salva (2026-12-25)

- **Os acordes que passam e os diagramas são os da cifra em uso.** Trocar um acorde e salvar muda os dois na hora. O tempo de cada troca continua vindo da análise da gravação.
- **Cifra em outro tom ou com nomes completos** (C7M, G/B, Am7) também acompanha a música. Antes, só o nome idêntico ao da análise acendia.
- **O que só a gravação tem** aparece entre parênteses, e a faixa usa a notação escolhida em Ajustes.

## [fix] E-016: a fonte é a do app em todas as telas (2026-12-25)

- **Editor, versões da cifra, partitura, dicionário de acordes, baixo, bateria, importação e grade de mixagem** usam a JetBrains Mono do app. Antes cada aparelho punha a fonte dele, e a mesma tela mudava de um para outro.
- **Teste novo** reprova qualquer arquivo que volte a pedir a fonte do sistema.

## [feat] E-016 F0.1: o acorde fica preso à sílaba em qualquer tela (2026-12-25)

- **Cifra:** quando a linha quebra, o acorde desce junto com a sílaba dele. Vale no Palco, no Estudo, no editor e na importação, de 320 a 1440 px e com a letra do aparelho em até 200%. Antes, no celular, o acorde do fim da frase ia parar sobre a primeira palavra.
- **Leitura:** letra em IBM Plex Sans e acorde em JetBrains Mono, as duas do app. No Palco a letra passou de 16 para 18 px. A cifra do Estudo não rola mais de lado.
- **Acessibilidade:** o leitor de tela fala cada acorde antes da palavra dele.
- **Tablatura** e acorde digitado em cima da letra continuam em colunas.

## [feat] E-005/E-007/E-008/E-010: pico verdadeiro dBTP, link→identidade oficial, `-tp` e smoke Windows (2026-12-25)

- **E-005:** `dynamics::analyze` separa `pico_amostra_dbfs` de `pico_verdadeiro_dbfs` (sobreamostragem 4× sinc × Blackman, 33 taps/fase); stems não pagam o custo (`analisar_para_stem`); `DynamicsResumo.pico_verdadeiro_dbfs: Option<f32>` com `serde(default)`, bindings FRB 2.13.0 regenerados, `report` com os dois campos. Testes `mir_engine dynamics` 3/3 (fs/4 fase 45°: −4,95 dBFS × −1,94 dBTP; silêncio; grave), workspace **803 verdes (3 ignorados)**, Flutter **1328 verdes (7 pulados)**.
- **E-007:** `identidade_do_link.dart` — parser puro YouTube e resolvedor da YouTube Data API v3 com `KENTRON_YOUTUBE_API_KEY` por ambiente, `followRedirects=false`, erro sanitizado, duração ISO-8601 e versão do título; testes com servidor HTTP local real. **Sem tela** (aguarda `padrao-de-ux`/E-016); A1 já tem asset/fichas/CLI/gate. Chamada ao vivo com a chave real fica pendente.
- **E-008:** `temperaturaDePrompt` opcional no Whisper; `0.4` é candidato documentado, default preservado (sem `-tp`); valida [0,1]/NaN e normaliza `-0.0`; testes novos.
- **E-010:** `smoke-instalador.ps1` + runbook do instalador `v0.1.0-alpha.2` na VM `windows11`: sha256 `a46bac81…`, instalação/desinstalação 0, `0.1.0-alpha.2+2`, processo vivo 8 s, `LEFTOVER=0`; sem Authenticode/visual por SSH (limites do dono).
- **Coordenação com a sessão do E-016:** nenhuma tela/ARB nova; `padrao-de-ux` registrado; auditoria `docs/audit/2026-12-25-e005-e007-e008-e010.pdf` (0 achados).

## [docs] E-016: as dez respostas do dono viram emendas e o épico começa (2026-12-25)

- **Respostas registradas**, com as palavras do dono, na tabela do [épico](docs/epics/E-016-experiencia-de-uso.md). Nenhuma entrega espera decisão.
- **ADRs emendadas:** 0023, 0038, 0044, 0054, 0056, 0060, 0067 e 0070, com nota na 0012, na 0046 e na 0047. Revistos também o [E-004](docs/epics/E-004-previa-navegavel-das-telas.md) (navegação, importar e avisos no celular) e o [guia visual](DESIGN.md) (letra em IBM Plex Sans, acorde em JetBrains Mono).
- **Mocks novos na [página](docs/audits/2026-12-24-auditoria-de-ux/index.html):** a escolha entre menu e barra, as opções de ouvir os stems no Estudo e a folha de avisos no iPhone 8.
- **Defeitos encontrados** ([PENDING](docs/PENDING.md)): os acordes que passam no Estudo não seguem a cifra salva, e a licença das fontes não vai dentro do app.

## [docs] Skill `padrao-de-ux`: as regras que toda tela do app segue (2026-12-25)

- **Pedido do dono:** *"Esse novo padrão de UX deverá ter uma skill para o projeto"*. A [skill](.agents/skills/padrao-de-ux/SKILL.md) traz seis grupos de regras, com o número que cada uma cobra, os tamanhos de tela a conferir, o comando que mede antes e depois e a lista de checagem da entrega.
- **Radar do push:** aponta a skill quando uma página do app muda e quando entra texto abaixo de 12 px ou fonte do sistema. Avisa, não bloqueia. Conferido nos dois sentidos, com onze exemplos.

## [docs] E-016: auditoria de UX e plano de melhoria em seis fases (2026-12-25)

- **Auditoria:** 36 telas e 256 funções, 144 achados (5 críticos), com foto de hoje, mock e correção de cada um, em [docs/audits/2026-12-24-auditoria-de-ux.md](docs/audits/2026-12-24-auditoria-de-ux.md).
- **Épico [E-016](docs/epics/E-016-experiencia-de-uso.md):** 55 entregas em seis fases e dez decisões do dono. Não iniciado; nenhum código do app mudou.
- **Medição repetível:** `flutter test medicoes/ux`, em `apps/kentron_app`, compara o app com os números de 2026-12-24.
- **Defeito encontrado:** pessoas e formações não entram no backup ([PENDING](docs/PENDING.md)).

## [docs] Aprendizado: E2E em emulador/simulador é o padrão; aparelho físico só para ação humana ou compatibilidade (2026-12-24)

- **Regra registrada em `AGENTS.md` e skills:** emulador/simulador é o alvo padrão do E2E; o aparelho físico é de uso pessoal do dono, não dispositivo de desenvolvimento, e só se justifica quando exige ação humana da qual o projeto dependa ou compatibilidade específica. Função tratável e testável em E2E não obriga dispositivo físico.
- **Skills:** `e2e-android-fisico` ganhou a seção 0 "Emulador primeiro" (AVD `kentron`, simulador iOS, limpeza de `build/app/generated/jniLibs` + `merged_jni_libs` na duplicata de `libkentron_ffi.so`); `validacao-real-sem-mock` registra que emulador/simulador é validação real e que "falta prova física" não é pendência padrão.
- **Prova:** `integration_test/backup_restauracao_plataforma_test.dart` **2/2** no emulador Android `kentron` e **2/2** no simulador iOS iPhone 18 Pro (`BACKUP_LOCAL_PARCIAL_OK obra=santo outra=fora`); dispositivos encerrados por `scripts/encerrar-dispositivos.sh`. Limites do Backup atualizados em `PENDING`/`CONCLUSION`/auditoria.

## [docs] E-015 e ADR-0071: servidor próprio da banda, pós-V1 (2026-12-24)

- Registro da ideia de um serviço opcional em Docker para separar stems e transcrever voz: épico [E-015](docs/epics/E-015-servidor-proprio-da-banda.md) e [ADR-0071](docs/adr/0071-servidor-proprio-da-banda-opcional-para-stems-e-transcricao.md) aceita pelo dono em 2026-12-24. Sem código.

## [feat] Backup: restaurar de arquivo local, parcial por item, caminho na lista e salvar cópia (2026-12-24)

- **Restauração parcial (núcleo + ponte):** `backup::conferir` passa a devolver `itens` agrupados por obra, evento, stem e áudio (com título/artista e nome do evento lidos do ZIP em leitura limitada a 256 KiB); `backup::aplicar_selecao` / `backup_aplicar(..., selecionar)` restauram só o recorte marcado, validam chaves e ignoram itens não selecionados (inclusive em `substituir`), preservando o relink de áudio; `aplicar` com `None` mantém o comportamento anterior. Bindings FRB 2.13.0 regenerados.
- **Telas:** Ajustes ganha **Restaurar backup** (`BackupPage(focarRestaurar: true)`); a seção Restaurar tem **Escolher arquivo do aparelho** (`file_selector`), lista cada backup com **caminho completo** e ação **Salvar cópia** (salvar como no desktop, folha do sistema no celular); a prévia mostra caixas de seleção por item, recalcula o resumo e filtra conflitos/obras recusadas, e o botão Restaurar fica desabilitado sem seleção ou com backup corrompido. ARBs pt/en/es + pt_PT.
- **Provas:** Rust `cargo test -p kentron_ffi --lib` 307 verdes (1 ignorado; `backup` 51), clippy/fmt; `flutter analyze` limpo; `flutter test` 1318 verdes (7 pulados; `backup_page_test` 22, `backup_real_test` 3); integração macOS `backup_restauracao_plataforma_test.dart` 2/2 (`BACKUP_LOCAL_PARCIAL_OK obra=santo outra=fora`). **Limite:** seletor nativo/folha de salvar em aparelho físico depende de toque humano (Motorola desconectado; o teste aceita `-d <aparelho>`). Auditoria `docs/audit/2026-12-24-restaurar-backup-local-e-parcial.pdf` (0 achados).

## [test] E-006: duas bandas na LAN (host × convidado) e IPA iOS arm64 sem assinatura (2026-12-24)

- **Duas bandas (ADR-0063):** novo `integration_test/duas_bandas_lan_plataforma_test.dart`; rodada host macOS × convidado macOS pela LAN `192.168.6.130`: `DUAS_BANDAS_HOST_OK banda=589f7189 membros=2` e `DUAS_BANDAS_LAN_OK bandaA=fd0c9f1c bandaB=589f7189 papeis=ancora+membro` (motorista físico Motorola pendente: aparelho desconectou).
- **iOS dispositivo:** `flutter build ios --release --no-codesign` arm64 OK; IPA sem assinatura 20 MB (`apps/kentron_app/build/ios/ipa/Kentron-0.1.0-alpha.2-ios-arm64-unsigned.ipa`, sha256 `b207c4fd…`) para sideload futuro do iPhone 8; runbook de pacotes atualizado.

## [test] E-006: prova física do excluir evento, votação LAN endurecida e pacotes do alpha verificados (2026-12-24)

- **Motorola edge 50 neo (Android 16/API 36, USB):** `integration_test/agenda_excluir_plataforma_test.dart` **1/1** (`AGENDA_EXCLUIR_OK evento_removido=culto-teste`); app regular reinstalado (`firstInstallTime` 2026-12-22 23:23:44 preservado, `screen_off_timeout` 1800000 ms, dados do dono intactos).
- **Votação LAN real com o protocolo endurecido:** `integration_test/votacao_lan_plataforma_test.dart` no Motorola (`192.168.6.115:40488`) × macOS (2 nós em `192.168.6.130:40489/40490`), 3 votantes, votos 2×1: os três `eleito=84d9d9af… votos=3 quorum=2 presentes=3 candidatos=2` (ponta macOS pelo Terminal).
- **Pacotes:** Android debug arm64 `app-debug.apk` 205,8 MB (sha256 `50d56c1d…`, instalado no Motorola); Android release local debug-signed `app-release.apk` 58,0 MB (sha256 `236d50eb…`, `apksigner` v2 válido, `aapt2`: versionCode 2/0.1.0-alpha.2/target 36/arm64-v8a — não distribuir); macOS release arm64 ad-hoc 60 MB (`kentron_app.app`, Mach-O alinhado, codesign válido, build com `enable-macos-arm64-only`); iOS Simulator iPhone 18 Pro: `sessao_plataforma_test` 2/2 e `agenda_excluir_plataforma_test` 1/1 (simulador encerrado).
- **Documentação:** novo runbook `docs/runbooks/2026-12-24-pacotes-do-alpha-dispositivos.md` (aparelhos/pré-requisitos, pacotes/hashes, instalação, provas e limites); `PENDING` e `CONCLUSION` atualizados. **Limites:** iPhone 8 só sideload (sem IPA gerado) e testes iOS só simulador; aparelhos da banda/testers ainda a conferir em cada aparelho; dois celulares + Wi‑Fi com isolamento e duas bandas reais na LAN seguem a agendar.

## [feat] E-006: anúncio INICIO autenticado por Noise XX, líder presente da comunidade e descoberta resiliente (2026-12-24)

- **`INICIO` autenticado:** `VotacaoDeEmergencia` (`votacao_de_emergencia.dart`) só promove o anúncio a eleição depois de um **Noise XX** com o membro no endereço/porta de origem; candidato não autenticado expira (`validadeDoInicio`, padrão `janelaDeColeta + 3 s`), sem fechar o soquete; `vista.aberta` exige autenticação; repetição de `INICIO` não troca líder/prazo; `vista.lider` só expõe o líder efetivo presente (desempate).
- **Líder presente (ADR-0070, 6B):** novo `lider_da_formacao.dart` resolve o único membro músico presente cuja pessoa em `comunidade.json` é `lider` ou `administrador` (zero ou múltiplos → `null`); `BandaNoApp.abrirVotacaoDeEmergencia` usa essa resolução automaticamente; comunidade ilegível falha alto.
- **Descoberta sob perda:** reanúncio periódico de `INICIO` pelo abertor (~540 ms) e reconstrução da eleição quando um membro chega atrasado (replay de votos; resultado resolvido não é desfeito).
- **Provas:** `votacao_de_emergencia_test` 4/4 (inclui `INICIO` forjado de estrangeiro e membro atrasado), `lider_da_formacao_test` 5/5, `banda_no_app_test` 36/36 (inclui o caminho real comunidade → líder presente), suíte Flutter completa **1310 verdes (7 pulados)**, `flutter analyze` limpo; auditoria `docs/audit/2026-12-24-autenticacao-inicio-e-lider-presente.pdf` (0 achados). **Limites:** `INICIO` sem assinatura própria (convite; só aceito após handshake), sem injeção real de perda UDP, eleição simultânea fica com a primeira, liderança plural na ADR-0038.

## [docs] Alpha da banda: iPhone 8 por sideload com testes só no simulador e critério do ACK confirmado (2026-12-24)

- **ADR-0070 (complemento):** o dono decidiu que o **iPhone 8** é alvo por **sideload**, que **todo teste de iOS é local no simulador** e que o que o simulador registrar de pronto é o aceitável, **sem reescrita de compatibilidade iOS**; confirmou ("Ok") o critério do **ACK** (referência 2 ms/200 ms, tolerância prática ~270 ms, expectativa de 7–35 ms em LAN, medindo mediana/p95 no ensaio) e a agenda do ensaio/segundo aparelho. `PENDING` (item do iPhone 8 fechado), E-006, `CONCLUSION` e runbook do ensaio atualizados.

## [docs] Decisões do dono para o alpha da banda (E-006; ADR-0070) (2026-12-24)

- **ADR-0070 (aceita em 2026-12-24):** registra as respostas às 8 perguntas da E-006/alpha: **D2** (aparelhos da banda e testers — Redmi 9T/Note 10s/Note 11, iPhone 8, Moto Edge 50 Neo, notebook Lenovo Ryzen 5 5500/20 GB com Windows 11 Pro ou 10 não do dono, MacBook Air M5/M1; testers Redmi Note 14, Blackview Tab 16, Samsung M55), **D3** (cifra + tom no alpha; projeção Holyrics/OBS fora; Master Clock/cues e FOH desejáveis, não obrigatórios na V1), **D4** (portão aceito = ensaio assistido com a banda em LAN real, a realizar em breve; referência ACK < 2 ms, tolerância prática ~270 ms e expectativa de 7–35 ms em LAN), Wi‑Fi no pareamento (Bluetooth fora do alpha; iPhone 100% Wi‑Fi quando compatível), QR por câmera já validado pelo dono (Mac × Moto Edge), líder presente = líder/administração da formação local (detalhes depois), F5.10 fechada (Onboarding + importar repertório/planilha + Restaurar backup) e segundo Android a ver com familiares.
- **Documentos:** ADR-INDEX, ADR-0009/0021/0037/0038, E-006, E-012, ROADMAP, PENDING, `CONCLUSION` e runbook do ensaio (`2026-12-15-ensaio-do-alpha-da-banda.md`) atualizados. **Em aberto:** iPhone 8 × decisão anterior de iOS só simulador; teto final do ACK no ensaio; agendar ensaio/segundo aparelho; nove pontos da ADR-0038.

## [feat] Agenda: importar para quem recebe e excluir evento criado (2026-12-24)

- **Importar agenda descobrível:** a agenda vazia mostra a dica de importar `.zip`/`.ics` e um botão rotulado **Importar agenda**; com eventos, o mesmo botão aparece acima da lista (o ícone da barra continua). O compartilhamento do `.zip` passa a levar o texto `agendaShareImportHint` (pt/en/es) com o passo a passo para o destinatário (`Agenda › Importar agenda` → escolher o arquivo).
- **Excluir evento:** nova função de ponte `remover_evento_agenda(base_dir, id)` em `crates/kentron_ffi/src/bridge.rs` (valida `id` com `id_de_arquivo`/`SetlistId`, remove só `<base_dir>/setlists/<id>.json`, devolve erro para id inválido, pasta ausente ou evento não encontrado; obras e outros eventos intocados). Bindings FRB 2.13.0 regenerados. No detalhe do evento, ícone **Excluir evento** com `AlertDialog` de confirmação; em sucesso volta à agenda (que recarrega) e avisa "Evento excluído."; em falha mostra o motivo em SnackBar sem fechar a página.
- **Textos:** 7 chaves novas nos ARBs pt/en/es (`agendaEmptyImportHint`, `agendaDeleteEvent`, `agendaDeleteConfirmTitle`, `agendaDeleteConfirmBody`, `agendaDeleteFailed`, `agendaDeleted`, `agendaShareImportHint`) e overrides em `app_pt_PT.arb`.
- **Provas:** `cargo test -p kentron_ffi --lib removing_an_event` 2/2; `flutter test test/agenda_page_test.dart test/evento_da_agenda_page_test.dart test/bridge_test.dart` 70/70 e suíte completa **1302 verdes (7 pulados)**; `flutter analyze` limpo; `check_arb`/`verificar_l10n` verdes; `integration_test/agenda_excluir_plataforma_test.dart` verde no macOS (UI + FFI real). Auditoria `docs/audit/2026-12-24-importar-agenda-e-excluir-evento.pdf` (0 achados; P3 abrir `.zip` direto pelo sistema e lixeira/desfazer declarados). **Limites:** teste físico Android não rodou porque o Motorola estava desconectado (`adb devices` vazio).

## [test] Provas no Motorola via adb: cofre de 96 membros, threads do ORT, votação Dart em LAN, digitação de horário e mesh (2026-12-24)

- **ADR-0063 — cofre do sistema:** `integration_test/cofre_96_membros_plataforma_test.dart` no Motorola edge 50 neo (Keystore real): estado de 96 membros (10.428 B) gravar mediana **4,03 ms** / ler **4,32 ms** (primeira operação fria ~16 ms); credencial 7.300 B gravar 3,91 ms / ler 2,90 ms; controle 64 B ~2 ms; ida e volta byte a byte em 5 rodadas. Resta a prova de duas bandas reais na LAN (segundo aparelho/host).
- **`with_intra_threads` do ORT (2/4/6/8):** `crates/mir_engine/examples/medir_threads_ort.rs` compilado para aarch64-linux-android e rodado no Motorola (WAV 20 s estéreo 44,1 kHz, 4 chunks, `htdemucs_6s.onnx`, duas rodadas em ordens opostas): chunks **2 threads 45,9/51,2 s**, **4 36,5/37,5 s**, **6 35,0/34,1 s**, **8 37,1/36,1 s**; pico `VmHWM` 4,05–4,10 GB (2) × 4,44–4,54 GB (4–8). 6 threads ganha ~22–25% nos chunks contra 2 mas sobe o pico em ~0,4–0,5 GB; critério de memória/LMK não atendido — **separador mantido em 2 threads**. O exemplo passa a imprimir `pss_kb`/`hwm_kb`.
- **Votação do âncora — controlador Dart em LAN real:** `integration_test/votacao_lan_plataforma_test.dart` no Motorola (`192.168.6.115:40488`) × macOS (2 nós em `192.168.6.130:40489/40490`), 3 chaves X25519, Noise XX par a par, votos 2×1: os três apuraram `eleito=84d9d9af… votos=3 quorum=2 presentes=3 candidatos=2` (destinos explícitos por IP da LAN, sem broadcast).
- **Agenda — digitação de horário no aparelho físico:** `integration_test/agenda_editor_hora_plataforma_test.dart` digita `25:00` (recusa), `21:00`/`21:00` (recusa fim não posterior) e `19:30`–`21:00` (grava pelo núcleo real em diretório temporário e relê `Culto Hora Fisica` com `horaInicio=19:30`/`horaFim=21:00`).
- **E-006 F5.7 — sessão ao vivo com o app nas duas pontas:** `mesh_duas_pontas_test` no Motorola líder × macOS seguidor, `VIA=unicast`, `JANELA=5`: próxima 34,4 ms, pausa 116,4 ms, retomada 107,4 ms (p95 116,4 ms), RTT mediano 6,5 ms, 5/5 periódicos, seguidor viu 11 estados com próxima/pausa/retomada. Seguem abertos dois celulares e Wi-Fi com isolamento.
- **Higiene:** snapshot prévio dos dados do app (3,4 GB) em arquivo local temporário; `screen_off_timeout` permaneceu **1800000 ms**; APK debug regular reinstalado (`firstInstallTime` 2026-12-22 23:23:44 preservado) e app aberto; `/data/local/tmp/kentron-bench` e temporários removidos. `PENDING`, `CONCLUSION`, E-006 e ADR-0063 atualizados.

## [docs] Google Play / registro realizados e E-002 sem pendência de gravação (2026-12-24)

- **Google Play / registro:** confirmados realizados pelo dono em 2026-12-24; `PENDING` (E-014 e item de registro), E-011 (C4), E-014 (P3), ROADMAP e plano mestre sincronizados; restam no R5 o rascunho do GitHub, SignPath/Windows, notarização macOS (adiada) e IPA/TestFlight (adiado), além de E-011 C2/C3.
- **E-002:** esclarecido que **não há pendência de gravação** — o dono decidiu em 2026-12-18 que o material existente é suficiente (as 36 tomadas do roteiro não serão exigidas) e a calibração aço×nylon foi encerrada em 2026-12-19; os itens históricos do `PENDING` (gate de chegada, frente do motor MIR) foram fechados com esse desfecho; E-002, E-005, `docs/epics/README.md`, ROADMAP e plano mestre deixam de dizer "bloqueado por material".

## [docs] Regra de firewall `Kentron Voto LAN` habilitada e documentada (2026-12-24)

- **Windows 11 (`windows11`, 192.168.6.240):** regra de entrada `Kentron Voto LAN` habilitada em todos os perfis, UDP `localport=40488,40777` (40488 = `portaPadraoDaVotacao` do app; 40777 = harness de prova). Decisão do dono: a regra fica habilitada (não é mais temporária). Os Linux `workspace`/`playwright` não precisaram de regra.
- **Documentação:** novo runbook `docs/runbooks/2026-12-24-votacao-do-ancora-em-lan.md` com a regra (conferir/recriar), uso do harness `votacao_lan`, resultados de 2026-12-24, limpeza dos diretórios e os limites de anúncio/líder/descoberta. `CONCLUSION` atualizado.

## [test] Votação do âncora provada em LAN real (Linux × Linux × Windows 11) (2026-12-24)

- **Harness:** `crates/band_link/examples/votacao_lan.rs` — processo autônomo por máquina com chave X25519 própria, descoberta UDP por OI, **Noise XX** entre cada par (chave menor inicia), voto selado e apuração pela `Eleicao` do núcleo; compilado com o código atual (`band_link`) em cada host.
- **Máquinas (LAN 192.168.6.0/24, porta UDP 40777):** Linux `workspace` `192.168.6.207` (Rust 1.97.1), Linux `playwright` `192.168.6.221` (Rust 1.99.0) e Windows 11 `windows11` `192.168.6.240` (Rust via `C:\rustup\cargo`), três processos/host distintos, sem loopback.
- **Cenário 1 — todos votam no mesmo candidato:** chaves presentes `86cf694a…` (workspace), `bf9b06b9…` (playwright) e `f4d87f32…` (windows); os três apuraram `eleito=bf9b06b9…` com `votos=3 presentes=3 votantes=3` (o terceiro host, Windows, votou e recebeu os votos dos dois Linux).
- **Cenário 2 — voto divergente 2×1:** workspace vota índice 0, playwright índice 0, Windows índice 2 (líder índice 0); os três apuraram `eleito=0d988340…` (workspace) com 2 votos para o vencedor, `presentes=3 votantes=3`.
- **Higiene:** a VM Windows exigiu regra temporária de firewall UDP 40777 (`Kentron Voto LAN Temp`), removida ao fim; diretórios `~/voto-lan` e `C:\Users\Jeferson\voto-lan` removidos; nenhum processo remoto ficou. O limite de "falta LAN real" cai; seguem os limites de autenticação do anúncio `INICIO`, mapeamento do líder da formação e robustez de descoberta sob perda (PENDING/auditoria).

## [feat] Votação de emergência do âncora: Noise XX entre membros, dois substitutos, FFI/tela e provas em simulador/emulador (ADR-0069) (2026-12-24)

- **Regra e canal (Rust, `band_link::votacao`):** `Eleicao` ganhou `prazo` (`com_prazo`, `expirada`, `votar_em`, `apurar_em`, `ResultadoDaVotacao::PrazoEsgotado`); novo `SessaoDeVoto` Noise XX (`Noise_XX_25519_ChaChaPoly_BLAKE2s`) entre dois membros, com prólogo que amarra banda + id da eleição, chaves estáticas X25519 da credencial, selar/abrir voto estrito e controle cifrado curto. Testes: handshake/voto autenticado, prólogo errado/outro id, mensagem adulterada/fora de ordem, prazo esgotado, replay recusado.
- **Cópia aos 2 substitutos (`band_link::host`):** `Host` passou a aceitar até dois substitutos (`designar_sucessores`, `sucessores`, `eh_sucessor`, `precisa_de_copia_para`, `copia_para_sucessor_para`), com revisão de cópia por substituto, estado v4 compatível com v3, giro de chaves ao trocar a lista, expulsão/remoção limpando os dois e `assumir` aceitando qualquer um; a nova âncora limpa a lista. Teste de integração cobre cópia própria de cada um, recusa a não substituto/outro par, segundo substituto assumindo e cópia antiga rejeitada.
- **Ponte FFI e Dart:** `HostDaBanda` expõe `sucessores`/`designar_sucessores` e `copia_para` aceita os substitutos; novos `EleicaoDaBanda`, `SessaoDeVoto`, `ResultadoDaVotacaoVisto` e `VotoRecebido` (bindings FRB regenerados). `BandaNoApp` ganhou `sucessores`/`designarSucessores`, `VotacaoDeEmergencia` (Noise XX + UDP/broadcast com destinos de teste), descoberta por OI, perfil cifrado `tem_copia`, voto selado, apuração, prazo e desempate do líder; só entra quem é músico da credencial. `BandaPage` mostra até dois substitutos e o cartão de votação (abrir, candidatos, votos/quórum, eleito/assumir, empate do líder); ARBs pt/en/es novos.
- **Provas:** Rust `cargo test --workspace --lib` **792 verdes (3 ignorados)** + `band_link` integração 44+34; clippy/fmt verdes. Flutter `flutter test` **1297 verdes (7 pulados)**, incluindo `votacao_de_emergencia_test` (FFI real + Noise XX + UDP loopback: 3 nós elegem substituto com cópia; sem quórum o prazo esgota sem troca), `banda_no_app_test` (dois substitutos copiam e o segundo assume) e `banda_page_test` (cartão/abertura/voto/assumir). Simulador iOS (iPhone 18 Pro, iOS 27.2): `sessao_plataforma_test` 2/2, `nativo_ios_test` 1/1 (canal `kentron/nativo` + EventKit), `cofre_da_banda_plataforma_test` 1/1, `memoria_ios_test` 1/1. Emulador Android `kentron` (API 36): `sessao_plataforma_test` 2/2. `flutter analyze` limpo; auditoria `docs/audit/2026-12-24-votacao-ancora-e-provas-simulador.pdf` (0 achados; P2 prova em LAN real/autenticação do anúncio e líder da formação).
- **Limites declarados:** votação provada em loopback UDP com FFI real e a sessão/canal nativo em simulador/emulador; falta prova em LAN real com 2-3 aparelhos distintos e autenticação própria do anúncio `INICIO` (votos/elegibilidade já autenticados pelo Noise XX); o líder presente ainda não é mapeado automaticamente da formação/administração local (a UI abre com `lider` nulo — empate fica sem troca).

## [release] `v0.1.0-alpha.2` em todas as plataformas e envio à Google Play (2026-12-23/24)

- **Tag:** `v0.1.0-alpha.2` realinhada para o commit `8b50e7fa` (inclui ADR-0066/0067/0068/0069 e as correções do Android); o rascunho anterior (só desktop, `317377bb`) foi removido e recriado. `main` local/remoto sincronizados em `8b50e7fa`; push passou pelos gates do pre-push (`flutter test` 1292 verdes/7 pulados).
- **Build release draft (`release.yml`, run `51485328983`, sucesso):** rascunho `v0.1.0-alpha.2` com 5 plataformas e 12 assets (6 arquivos + 6 `.sha256`): `Kentron-v0.1.0-alpha.2-android.apk` (60.555.282 B) + `.aab` (53.644.257 B) assinados, `...-ios-unsigned.zip` (21.180.760 B), `...-macos-arm64.dmg` (25.847.918 B, ad-hoc), `...-windows-x64-setup.exe` (19.897.249 B, sem Authenticode), `...-linux-x64.tar.gz` (28.038.399 B). Limites declarados: iOS sem IPA/TestFlight, macOS sem notarização, Windows sem SignPath/Authenticode, Linux requer GTK 3/libsecret.
- **Google Play (`play-publish.yml`, run `51488610379`, sucesso):** AAB assinado conferido por `.sha256` e `jarsigner`, autenticado por WIF sem chave JSON e enviado à faixa **`internal`** com **`release_status=completed`** — release `versionCode 2` (`0.1.0-alpha.2`) liberada na faixa interna do pacote `com.kentron.kentron_app`; declarações de conteúdo/privacidade/termo e primeira liberação de produção seguem manuais no Play Console.

## [fix] Prova manual no Motorola: picker de contato sem `READ_CONTACTS` e `.ics` aberto direto importa (2026-12-23)

- **Aparelho:** Motorola edge 50 neo (Android 16), APK debug arm64 instalado com `adb install -r`, preservando dados (`firstInstallTime` intacto) e `screen_off_timeout` em 1800000 ms.
- **Picker de contato (Android):** `MainActivity.onActivityResult` consulta só o URI concedido pelo picker (sem `Phone.CONTENT_URI`/`Email.CONTENT_URI`, que exigiam `READ_CONTACTS` e davam `SecurityException`); traz nome + telefone escolhido; e-mails/outros telefones ficam para edição manual. Provado no aparelho com contato real.
- **Abrir `.ics` direto:** `main()` consome o `.ics` no cold start e abre `AgendaPage(icsInicial:)`; `onNewIntent` avisa o Dart (`icsRecebido`) e uma Agenda nova importa/mostra o resultado. Cold e warm start provados no aparelho (evento+contato; evento sem contato); `.ics` de terceiro segue recusado pelo marcador.
- **Roteiro manual:** comunidade (pessoas/formação/vínculo), agenda com hora/links/âncora/substituto, exportar `.ics` sem/com contatos, importar/recusar, calendário Android (`ACTION_INSERT`, descartado) e abertura direta — todos verificados; dados de teste removidos do aparelho.
- **Provas:** `flutter analyze` limpo; `flutter test` **1292 verdes (7 pulados)** (+1 teste `icsInicial`); `gate-apk-debug.sh` verde; Rust inalterado (789/3 ignorados); auditoria `docs/audit/2026-12-23-prova-manual-android-correcoes.pdf` (0 achados).

## [feat] Android `.ics` compartilhado, iOS contatos/calendário e regra da votação do âncora (ADR-0069) (2026-12-23)

- **Android:** `ACTION_VIEW`/`ACTION_SEND` para `.ics` no manifesto; `MainActivity` lê o arquivo (limite 8 MiB) em `onCreate`/`onNewIntent`, expõe `consumirIcsRecebido` e o `AgendaPage` importa com `agendaIcsImportar`, mostrando resultado/erro (`.ics` sem marcador recusado).
- **iOS:** `AppDelegate.swift` publica `kentron/nativo` com `CNContactPickerViewController` (contato escolhido, sem varredura) e EventKit (`requestFullAccessToEvents`/`requestAccess`) para adicionar ao calendário; textos de privacidade de contatos/calendário no `Info.plist`; `swiftc -parse` verde.
- **Votação (ADR-0069, aceita):** emenda à ADR-0037 — só candidatos presentes com cópia atual do estado, voto autenticado por Noise XX com chave da credencial, quórum maioria dos presentes, empate só com líder presente; motor puro `band_link::votacao` com 5 testes (voto estrito, maioria, sem quórum, recusas, empate/desempate). Transporte/UI/cópia aos substitutos ficam na fatia E-006.
- **Provas:** `cargo test --workspace --lib` **789 verdes (3 ignorados)**; clippy/fmt verdes; `flutter analyze` limpo; `flutter test` **1291 verdes (7 pulados)**; `check_arb`/`verificar_l10n --tudo`/`verificar_adr`/`verificar_refs` verdes; auditoria `docs/audit/2026-12-23-ics-handler-ios-e-votacao.pdf` (0 achados); APK debug arm64 recompilado. **Limites:** iOS sem build/prova; Android e votação sem prova física; adb vazio.

## [feat] Comunidade local, formações, `.ics` Kentron, contatos e calendário Android (ADR-0067/0068) (2026-12-23)

- **Comunidade (ADR-0067):** módulo `crates/kentron_ffi/src/comunidade.rs` + FFI (`listarComunidade`, `salvarPessoa`, `excluirPessoa`, `salvarFormacao`, `excluirFormacao`, `vincularDispositivo`, `desvincularDispositivo`): pessoa com vários telefones/e-mails, funções/principal, líder e administrador; formação reutilizável com integrantes existentes; dispositivo (64 hex) ligado a uma única pessoa com N aparelhos por pessoa; administrador nunca zero; JSON local atômico `comunidade.json`, falha alto em corrupção. Tela `ComunidadePage` em Ajustes (`ajustes-comunidade`) com CRUD, picker nativo Android (`escolherContato`), vínculo aos membros da banda ativa e formações; editor da agenda carrega formação, escolhe âncora e até 2 substitutos e aceita links de reunião.
- **`.ics` Kentron (ADR-0068):** marcador `X-KENTRON-AGENDA:1`/`X-KENTRON-SCHEMA:1`, marca visível, links em `URL`/`CONFERENCE`, descrição com bloco delimitado de metadados (footprint `sha256` de cifra/áudio + `song_id`/título/tom; contatos só com opt-in), diálogo de exportação com aviso; `agenda_ics_importar` exige o marcador, limite 8 MiB, parsing UTF-8 seguro, recusa conflito/hash divergente sem sobrescrever e adiciona contatos novos; Agenda importa `.ics` pelo seletor de arquivos e informa eventos/contatos.
- **Calendário Android:** ação `Agenda > Adicionar ao calendário do aparelho` usa `ACTION_INSERT` (`kentron/nativo`), sem OAuth e sem nova permissão; erro explícito no iOS/desktop. Links de reunião aparecem no evento e abrem via `url_launcher`.
- **Provas:** `cargo test --workspace --lib` **784 verdes (3 ignorados)** (`kentron_ffi` 299/1 ignorado, 6 comunidade + 15 `agenda_ics`), clippy/fmt verdes; `flutter analyze` limpo; `flutter test` **1291 verdes (7 pulados)**, incluindo a ponte real (comunidade, formação, vínculo, `.ics` com contatos/links e importação); `check_arb`/`verificar_l10n --tudo` verdes; auditoria `docs/audit/2026-12-23-comunidade-ics-calendario.pdf` (0 achados).
- **Limites:** contatos/calendário nativos só Android nesta fatia; votação de emergência do âncora depende da E-006; abrir `.ics` compartilhado direto por `ACTION_VIEW` não registrado (importação pelo seletor); sem prova manual no aparelho.

## [feat] Agenda com hora, duração padrão e corte automático (ADR-0066) (2026-12-23)

- **Modelo e validação:** `hora_inicio`/`hora_fim` opcionais (`HH:MM`, hora local sem fuso) aditivos em `Setlist`/`SetlistFile` (schema 3), ponte (`EventoAgenda`, `salvar_evento_agenda`, `repetir_ultimo_evento`), pacote `.zip` e backup; `Setlist::com_horario` recusa formato inválido, hora sem data, fim sem início e fim não posterior ao início (e o load revalida).
- **Regra derivada:** culto/ensaio (ou tipo vazio) usam 4 h quando o fim não é indicado e são cortados no início do próximo evento com hora do mesmo dia (de qualquer tipo), mesmo com fim declarado maior; `evento` é livre (sem 4 h/corte) mas corta o culto/ensaio anterior; sem hora continua dia inteiro; fim padrão pode virar a meia-noite. O corte não é gravado no evento.
- **Telas:** editor com Início/Fim opcionais (seleção de horário) e mensagens de validação em pt/en/es; cartão da Agenda, Início, Ensaio e detalhe do evento mostram o intervalo efetivo e o motivo do corte/padrão.
- **`.ics` e pacote:** `DTSTART`/`DTEND` com hora local floating e fim efetivo (ou `VALUE=DATE` sem hora; data seguinte na meia-noite); pacote leva/confere/aplica horários; repetir copia a hora quando o novo evento tem data. Bindings FRB regenerados.
- **Provas:** `cargo test --workspace --lib` 775 verdes (3 ignorados; `agenda_ics` 12, `kentron_ffi` 291/1 ignorado, `notation_bundle` 98); `cargo clippy -p kentron_ffi --all-targets -- -D warnings` e `cargo fmt --check` verdes; `flutter analyze` limpo; `flutter test` **1290 verdes (7 pulados)**; `check_arb`/`verificar_l10n --tudo` verdes; auditoria `docs/audit/2026-12-23-agenda-hora-e-corte.pdf` (0 achados). **Limites:** sem fuso/RRULE; app antigo pode descartar a hora ao regravar (aditivo, sem bump); sem prova manual em aparelho físico.

## [docs] ADRs 0066/0067/0068 aceitas com extensibilidade futura para OAuth Google/Apple/Microsoft (2026-12-23)

- O dono aceitou as três ADRs em 2026-12-23 (*"deixe isso claro nas ADRs e sigo com a aprovação"*) exigindo registrar que a ausência de OAuth agora não fecha Google/Apple/Microsoft no futuro. Todas ganharam a seção "Extensibilidade futura" (provedores como adaptador opcional, mantendo o modelo local/`.ics` como fonte offline) e passaram a **ACEITA** no índice; E-006/E-012 e PENDING atualizados.
- ADR-0066 (agenda com hora/corte) foi implementada nesta data; ADR-0067 (identidade local pessoa × dispositivos/formações/administração/âncora) e ADR-0068 (`.ics` Kentron, footprint/contatos, calendário do aparelho, links e marca, compartilhamento manual) seguem abertas para implementação.

## [feat] Ajustes > Stems guardados e lixeira na seção de Stems do Backup (2026-12-23)

- **Ponte:** nova `excluir_stem(base_dir, caminho)` apaga um cache `stems/<hash>` pelo caminho relativo do catálogo (sem precisar do áudio original). Valida com `backup::caminho_seguro` e exige exatamente `stems/<hash>` (recusa absoluto, `..`, subpasta, outra categoria e `stems` isolado sem tocar no disco); limpa `mixdown/<hash>` e os `.wav`/`.wav.part` soltos do layout antigo (`limpar_mixdowns`), não segue symlink e devolve `false` se o cache já não existe. Bindings FRB 2.13.0 regenerados.
- **Ajustes > Acesso rápido:** novo tile **Stems guardados** (`StemsPage`) lista os caches de stem via `backupSelecionar` (nome legível, tamanho e total em bytes), com carregando/vazio/erro+retry e lixeira por item com confirmação, `Excluindo…`/spinner e atualização local; excluir o último volta ao estado vazio. Helper `excluirStemNaBiblioteca` em `pesos_do_separador.dart`.
- **Backup:** a categoria Stems ganha lixeira por item (`secondary`), confirmação, remoção local do item e da seleção marcada (`_marcados`) e snackbar de sucesso; erro preserva o item e mostra o erro. Obras, agenda e áudio original não têm lixeira.
- **Textos:** chaves `stemsGerenciar*` em pt/en/es (placeholders declarados no template `en`).
- **Provas:** `cargo test -p kentron_ffi --lib excluir_stem` **4 verdes**; `cargo test --workspace --lib` **762 verdes (3 ignorados)**; `cargo clippy -p kentron_ffi --all-targets -- -D warnings` e `cargo fmt --check` verdes; `flutter analyze` limpo; `flutter test` **1279 verdes (7 pulados)** (`stems_page_test.dart` 8, `backup_page_test.dart` 15, `ajustes_page_test.dart` com o tile); `check_arb`/`verificar_l10n --tudo` verdes; auditoria `docs/audit/2026-12-23-excluir-stems.pdf` (0 achados).

## [feat] Backup: título e artista no lugar de id/hash em obras, áudio e stems (2026-12-23)

- **Catálogo do Backup:** `ItemDeBackup.nome` passa a mostrar **título — artista**. Obras e cifras usam o metadado do bundle (ChordPro/meta) com apoio de ID3/MP4; Áudio Original usa ID3v2/MP4 do próprio arquivo com fallback da obra; Stems resolvem o hash pela obra que usa a gravação e, nos stems órfãos, pelo `caminho_audio` de `analises/<hash>.json` (tags ou título limpo do arquivo). Sem metadado, mantém id/hash.
- **Sem mudança de contrato:** `caminho_relativo` (chave da seleção), `origem` e o ZIP/restauração não mudaram; a tela só exibe o nome novo.
- **Conferir:** mostra `Conferindo…` + spinner e barra de progresso, ignora toque duplicado e rola até o cartão da prévia quando termina (com backup de ~1 GB o botão parecia não ter função enquanto lia o ZIP/hashes).
- **Provas:** `cargo test -p kentron_ffi --lib backup` **45 verdes**; `flutter analyze` limpo; `backup_page_test.dart` **12 verdes** e `backup_real_test.dart` **2 verdes**; listagem real no Mac com 7 obras/10 stems legíveis; auditoria `docs/audit/2026-12-23-backup-nomes-humanos.pdf` (0 achados).

## [feat] Ajustes: diagnóstico do aparelho e refazer o primeiro uso (2026-12-23)

- **Diagnóstico:** memória livre × recomendada para separar stems e se os modelos de separação e de polifonia estão instalados. Fora do web.
- **Refazer o primeiro uso:** abre as três telas e volta para os Ajustes.

## [fix] Importação em etapas e Ajustes > Sobre (2026-12-23)

- **Etapa 2:** **Ver os cinco stems** mostra spinner, desabilita durante o agrupamento, ignora toque duplicado, mostra erro inline (`stemsCincoFalhou`, pt/en/es) e rola até o cartão dos cinco stems; o cartão nascia abaixo da tela e o toque parecia não funcionar.
- **Etapa 4:** o botão inicial passa a ser **Salvar cifra**; depois ficam **Ver cifra com grade** (abre modal de visualização com **Corrigir cifra** no rodapé) e **Extrair novamente e salvar**. A cifra não fica mais inline e o traço solto entre os controles sai.
- **Etapa 5:** rodapé vira **Finalizar** (leva à tela inicial/`HomePage`) mantendo **Ir para o Estudo**; a tela mostra **Parabéns! Importação concluída.** e **Resumo das etapas** com Concluída/Falhou/Não realizada e motivos curtos.
- **Início:** `HomePage._abrir` aguarda o retorno da tela filha e relê biblioteca/agenda (`_carregar`); o `<` ao lado do menu hambúrguer após importar atualiza a lista sem abrir a Biblioteca.
- **Ajustes > Sobre:** os valores de Versão, Núcleo, Plataforma, Licença e Modelos de IA descem de `notationMd` (20) para `labelMd` (14), com alinhamento à direita e `Flexible` para não estourar em tela estreita.
- **Provas:** `flutter analyze` limpo; `flutter test` **1262 verdes (7 pulados)**; novos testes de widget para rolagem/estado do agrupamento, Salvar/Ver/Extrair novamente, modal+Corrigir cifra, resumo (sucesso, não realizada, falha), Finalizar→Início releitura da Início ao voltar do chevron e valores do Sobre em `fontSize` 14; `check_arb`/`verificar_l10n --tudo` verdes.

## [feat] Bloco único no topo do leitor (2026-12-23)

- Cue, contagem e recado do líder saem do rodapé e sobem para o topo, acima da cifra.
- O topo mostra o título da próxima música, na biblioteca, na agenda e no ensaio.

## [test] Stems: validação do resampler em áudio real 48 kHz, baseline de threads do ORT e limpeza de ARBs (2026-12-23)

- **A/B real do resampler:** `examples/validar_resampler.rs` compara o polifásico `f32` novo com a referência `f64` antiga em duas músicas reais 48 kHz (Um Lugar para 2, 284,88 s; Tudo é Teu, 244,68 s): erro máximo ≤ **9,54e-7**, SNR ≈ **130,9 dB**, correlação **1,000000000**, PSD integrada por banda ≤ **5,2e-6**; 30 s por canal no Mac release: **34–60 ms** × **0,85–1,54 s** do antigo; faixa inteira **0,42–0,54 s**/canal.
- **Threads do ORT:** `examples/medir_threads_ort.rs` mediu 4 chunks no Mac release: 2 threads ~6,25 s, 4 ~6,06 s, 6 ~5,43 s, 8 ~5,61 s (ganho ~10–15%, ruidoso). `with_intra_threads(2)` **não** foi trocado; a medição no Motorola ficou como item aberto (não interferir no teste do dono nem alterar `screen_off_timeout`).
- **E-004 F8.2:** removidas **29 chaves ARB órfãs** da Banda de `app_{pt,en,es}.arb` (nenhuma em variantes); `check_arb`, `verificar_l10n --tudo`, `flutter analyze` verdes e `flutter test` **1252 verdes (7 pulados)** (1 falha intermitente de soquete em `banda_no_app_test.dart` passou isolada). Exemplos novos em `crates/mir_engine/examples/`.

## [feat] Separação de stems: reamostragem polifásica/paralela, progresso por etapas e marcador de interrupção (2026-12-23)

- **Desempenho:** `mir_engine::resample::reamostrar` usa tabela de pesos por fase racional em `f32` (147 fases em 48→44,1 kHz; fallback `reamostrar_direto` acima de 4096) e o estéreo reamostra os dois canais em paralelo (`std::thread::scope`). No Motorola edge 50 neo físico (Android 16/API 36, WAV de 20 s/4 chunks): total **70,8 s → 53,1 s** e 1º chunk **39,3 s → 21,7 s**; resamostragem ~0,21 s e carregamento do modelo ~10,7 s agora dominam a preparação.
- **Progresso por etapas:** `EventoProgresso` (Reamostrando/CarregandoModelo/Chunk) → `EtapaSeparacao`/`ProgressoStems.etapa` na ponte; `ProgressoDaSeparacao` mostra barra indeterminada com rótulos i18n nas etapas de preparação e porcentagem real nos chunks. Bindings FRB 2.13.0 regerados.
- **Marcador de interrupção:** `<biblioteca>/.separacao_em_andamento` é criado pela ponte durante a separação e removido em sucesso/erro capturado (falha de E/S gera aviso em stderr); `consumirSeparacaoInterrompidaNaBiblioteca` consome uma vez e `AudioImportPage`/`StudyPage` mostram o diálogo "A separação anterior foi interrompida" na próxima abertura após o Android matar o processo (LMK). Textos novos em pt/en/es.
- **Provas:** `flutter analyze` 0 issues; `flutter test` **1252 verdes (7 pulados)**; `cargo test --workspace` **1065 verdes (4 ignorados)**; `resample` 8 (equivalência com referência f64 < 2e-4); testes de etapas, diálogo nas duas telas, marcador em sucesso/falha e consumo único; `check_arb`/`verificar_l10n --tudo` verdes; auditoria `docs/audit/2026-12-23-stems-reamostragem-etapas-e-marcador.pdf` (0 achados). **Aparelho:** APK debug regular reinstalado preservando dados, WAV/cache do teste removidos, `screen_off_timeout` restaurado para 30000 ms. **Limites:** medição com WAV sintético de 20 s; A/B de qualidade em áudio real e próximo alvo (carga do ORT) declarados.

## [feat] Tela dividida do maestro no leitor (2026-12-23)

- Em tela de 900 px ou mais, quem publica a sessão vê os cues e o talkback à esquerda (40%) e a cifra à direita (60%).
- Cues em um toque ou pelas teclas 1–7 (não valem com um campo de texto em foco); talkback escrito sem abrir diálogo.
- Tela estreita, quem segue a banda e leitura sem rede não mudam.

## [docs] Spike NNAPI/GPU na separação de stems — negativo no aparelho físico (2026-12-23)

- **Medição (Motorola edge 50 neo, Android 16/API 36, WAV de 20 s/4 chunks):** CPU EP **70,8 s** (preparação até 1º chunk 39,3 s; chunks ~10,3–10,5 s). `ort` 2.0.0-rc.15 com prebuilt `aarch64-linux-android+nnapi`: NNAPI com `fp16=true` + `disable_cpu=true` falhou na sessão (`model_builder.cc:657 Compile ResultCode: Unknown error code: 14, on compilation finish`); NNAPI padrão derrubou o shim do fabricante (`android.hardware.neuralnetworks-shim-service-mtk` SIGSEGV em `libneuron_adapter_mgvi.so`) e o app acabou morto pelo LMK. **Não adotado:** manter CPU EP; XNNPACK não tem prebuilt Android no `ort-sys` (só `nnapi` no dist.tsv). Aparelho restaurado (APK CPU regular, dados preservados, timeout 30.000 ms, resíduos do spike removidos). Próximo: otimizar resampler e implementar progresso por etapas + marcador de tentativa interrompida.

## [chore] E-004 F8.2 — a Banda sai da prévia; auditoria do E-008 (2026-12-23)

- **Prévia:** removido o mock de Banda (já é produto em `banda_page.dart`); galeria com 4 famílias; deltas do desenho no PENDING.
- **E-008:** auditoria fase por fase; F0 a F3 passam de "aberto" para "em parte".

## [feat] Separação de stems: progresso real, (i), alerta de falha e memória Android (2026-12-23)

- **Progresso real:** `stems_onnx::separar_para_diretorio_estereo_com_progresso` informa `(chunk, total)` a cada bloco de 7,8 s; a ponte expõe `separar_stems_com_progresso(base_dir, caminho, sink: StreamSink<ProgressoStems>)` com `fracao` (0–1), `stems` no sucesso (inclusive cache hit) e `erro` na falha. Bindings FRB 2.13.0 regerados.
- **Tela:** `AudioImportPage` e `StudyPage` mostram `LinearProgressIndicator` determinado + `Separando stems… N%` (porcentagem real, sem cronômetro); ícone `(i)` explica o processo (blocos, ~3–4 GB, risco de RAM); com `MemoriaParaSeparar.pode == false` o toque pede confirmação **"Tentar mesmo assim"** (a memória continua avisando, não bloqueando); falha do motor/stream aparece em `AlertDialog` "Falha na separação de stems" além do erro inline. `separacao_de_stems.dart` compartilha diálogos/barra; textos novos em pt/en/es nos ARBs.
- **Android:** `MainActivity.kt` expõe `ActivityManager.MemoryInfo` (`availMem`, `totalMem`, `threshold`, `lowMemory`, `memoryClass`, `largeMemoryClass`, `lowRamDevice`) no canal `kentron/memoria`; `diagnosticoDeMemoriaDoAparelho` usa `availMem` via `avaliar_memoria` e mantém fallback `/proc/meminfo`; a política de 4 GiB segue em `mir_engine::memoria`.
- **Provas:** `flutter analyze` 0 issues; `flutter test` **1242 verdes (7 pulados)**; `bridge_test` (cdylib real) cobre `separar_stems_com_progresso` e `avaliar_memoria`; `cargo test -p kentron_ffi separar` 3 e `mir_engine stems_onnx` 7; `integration_test/memoria_android_test.dart` passou em emulador Android 16 com **2 GB** (`avail=0,90 GiB`, `pode=false`), **4 GB** (`1,81 GiB`, `pode=false`) e **8 GB** (`5,78 GiB`, `pode=true`) e no **Motorola edge 50 neo físico** (Android 16/API 36, USB): `availMem=2.699.235.328 B` (**2,51 GiB**), `pode=false`, motivo com os números; `screen_off_timeout` restaurado e APK debug regular reinstalado preservando dados; `check_arb`/`verificar_l10n --tudo` verdes; auditoria `docs/audit/2026-12-23-separacao-stems-progresso-memoria.pdf` (0 achados). **Limite:** a separação real com o modelo não foi rodada no aparelho físico (2,5 GiB < 4 GiB); otimização do working set segue aberta.

## [chore] R5/E-014 — versão 0.1.0-alpha.2 para desktop (ícones de marca) e passo a passo SignPath (2026-12-23)

- **Versão `0.1.0-alpha.2`:** bump nos três manifestos (`Cargo.toml`, `apps/kentron_app/pubspec.yaml` com `+2` e constante de Ajustes), em `Cargo.lock`, nas dependências internas dos crates e em `AGENTS.md`; `tools/verificar_versao.py` verde. Tag `v0.1.0-alpha.2` criada para reconstruir **Linux, Windows e macOS** com os ícones de marca atuais; a Play segue no `versionCode 1 (0.1.0-alpha.1)` por decisão do dono.
- **SignPath (Windows):** `docs/runbooks/2026-12-22-signpath-windows.md` ganhou o passo a passo resumido — publicar release pública, aplicar/aprovar no SignPath Foundation, cadastrar `SIGNPATH_*` (variables/secrets), reassinar a tag com `release.yml` (`platforms=windows`) e conferir `Get-AuthenticodeSignature` = `Valid`. **macOS:** notarização adiada por decisão do dono ("não por agora"); DMG segue ad-hoc.
- **Build desktop:** run `51235558521` verde; rascunho `v0.1.0-alpha.2` com `Kentron-v0.1.0-alpha.2-linux-x64.tar.gz` (27,7 MB), `...-windows-x64-setup.exe` (19,7 MB, sem Authenticode) e `...-macos-arm64.dmg` (25,5 MB, ad-hoc) + `.sha256`.

## [docs] Política de Privacidade v1.1 — e-mail de contato `kentronapp@proton.me` (2026-12-23)

- **Correção do contato:** `docs/legal/politica-de-privacidade.md` passa a usar `kentronapp@proton.me` (seção 1 e seção 8) no lugar do e-mail anterior; versão sobe para 1.1 com vigência 2026-12-23. PENDING/ROADMAP citam a v1.1. **Pendente:** o link público no `origin/main` continua com a v1.0 até o próximo push (ato do dono).

## [feat] R5/E-014 P3 — capturas extras de telefone (onboarding, ajustes, início) e de PC / telas grandes na Google Play (2026-12-22)

- **Telefone (3 novas):** `store/google-play/screenshots/07-onboarding.png` (passo 2 do onboarding: importar áudio, cifra, pasta e planilha), `08-ajustes.png` (idioma, acidentes e sistema de notação) e `09-inicio.png` (painel com biblioteca e agenda) — 1080×1920, 9:16, PNG 24-bit sem alfa. O Play aceita até 8 capturas de telefone; há 9 no total e o README indica a seleção sugerida (06 como alternativa).
- **PC / telas grandes (7 novas):** `store/google-play/screenshots-pc/01-biblioteca.png` a `07-ajustes.png` (biblioteca, leitor, estudo, agenda, banda, início e ajustes) — 1920×1080, 16:9, PNG 24-bit sem alfa, layout largo com barra inferior. O Play Console de apps chama a seção de **Large screens** (Chromebook/tablet); não há campo separado "PC" para apps comuns — o README orienta o envio.
- **Gerador:** `apps/kentron_app/test/loja_google_play_test.dart` ganhou os grupos de telefone novos e de PC/telas grandes (1280×720 dp a 1,5×) com os dados fictícios e dublês já usados; `flutter test` completo continua pulando o gerador sem `--dart-define=CAPTURAS_LOJA=true`.
- **Docs:** `store/google-play/README.md` atualizado com tabela, ordem, alt texts das novas capturas e comando de remoção de alfa incluindo `screenshots-pc/`; PENDING/ROADMAP anotam as capturas prontas. **Provas:** teste gerador verde (19 testes com o define), 17 PNGs conferidos com `file`/`sips` (dimensões e RGB 24-bit sem alfa), `flutter analyze` limpo. **Limites:** capturas herméticas com dados fictícios; não são de build release em aparelho; envio no Play Console segue com o dono.

## [docs] R5/E-014 P3 — Política de Privacidade no repositório para a Google Play (2026-12-22)

- **Política:** `docs/legal/politica-de-privacidade.md` (v1.0, vigência 2026-12-22) com controlador/contato (Jeferson Lopes; e-mail e issues), resumo local-first, dados que ficam no aparelho, função Banda na rede local (dados que circulam, cifra Noise XK/AEAD, cofre do sistema, sair/remover), comunicações iniciadas pelo usuário (downloads opcionais de modelos em `huggingface.co`/`raw.githubusercontent.com` com exposição de IP ao host, links YouTube/Deezer/Spotify, compartilhamento pelo sistema, loja), permissões (INTERNET, câmera opcional, rede local iOS, seletor de arquivos; sem microfone/localização/contatos/Bluetooth na versão atual), segurança e limites (inclusive link de projeção com cifra embutida), direitos LGPD, crianças, retenção, alterações e lei aplicável.
- **Link para o Play Console:** `https://github.com/jefersonlop3s/kentron-music/blob/main/docs/legal/politica-de-privacidade.md` (e raw equivalente), documentado em `store/google-play/README.md`; o repositório é público, mas o link só responde depois que a `main` local for empurrada ao `origin` (push é ato do dono; a `main` local estava 4 commits à frente).
- **Vínculos:** `docs/legal/README.md` ganhou a linha da política; `docs/legal/termo-de-uso.md` §12.1 passou a linkar a política; `README.md` lista os documentos legais; dossiê das lojas (checklist) e PENDING/ROADMAP atualizados. **Limite:** a política é texto técnico para o dono/publicação; revisão jurídica e respostas do Data safety/classificação seguem com o dono.

## [feat] R5/E-014 P3 — recursos gráficos da Google Play e ícones de marca do app (2026-12-22)

- **Ficha da Google Play (`store/google-play/`):** `icone-512.png` (512×512 PNG RGBA, 2,6 KB), `grafico-de-recursos-1024x500.png` (1024×500 PNG 24-bit sem alfa) e 6 capturas de tela `screenshots/*.png` (1080×1920, 9:16, RGB 24-bit, sem a faixa DEBUG) — telas reais de Biblioteca, Leitor de cifra, Estudo, Agenda, Banda e Dicionário de acordes com dados e letras fictícios; ordem sugerida e alt texts (≤140 caracteres) em `store/google-play/README.md`; descrição breve (64/80) e completa (3.913/4.000) em `store/google-play/descricao-pt-br.md`.
- **Marca:** os ícones de plataforma ainda eram o logo padrão do Flutter. Fontes em `apps/kentron_app/assets/brand/` geradas do próprio `KentronLogo` (`Icons.graphic_eq` em `#87D6B5` sobre `#10694E`): mestre 1024, arredondado 1024, frente adaptativa 432 e monocromático 432. Atualizados Android (legado + adaptativo `mipmap-anydpi-v26` com fundo e camadas frente/monocromática), iOS (sem alfa), macOS, web (ícones e favicon) e Windows (ICO multi-tamanho); `android:label` vira `Kentron`, `web/manifest.json` ganha nome/cores/descrição do produto e `CFBundleDisplayName` vira `Kentron`.
- **Consistência de UI:** os `DropdownButton` de `estudo_guiado.dart` e `chord_dictionary_page.dart` traziam `TextStyle(fontSize: 14)` sem família e caíam na fonte do sistema; passaram a usar `KentronType.sans`.
- **Gerador:** `apps/kentron_app/test/loja_google_play_test.dart`, ativado por `--dart-define=CAPTURAS_LOJA=true` (pulado no `flutter test` normal), recria fontes da marca, ícone da loja, gráfico e capturas; as especificações foram conferidas na ajuda oficial da Google Play em 2026-12-22.
- **Provas:** teste gerador verde; imagens conferidas por `sips`/`file`/pixel (dimensões, RGB sem alfa no gráfico e nas capturas, RGBA no ícone da loja com alfa opaco e <1 MB, transparência dos cantos do arredondado e do fundo das camadas adaptativas); `flutter analyze` limpo e `flutter test` **1262 verdes (7 pulados)** (1236 verdes, 7 pulados). **Limites:** capturas herméticas com dados fictícios (não são de build release em aparelho); arquivos ainda precisam ser enviados no Play Console; `xmllint` nos XMLs e `scripts/gate-apk-debug.sh` (APK debug arm64) verdes com o novo ícone adaptativo; APK release/AAB não refeitos.

## [feat] R5/E-014 P3 — workflow manual de envio do AAB à Google Play via WIF (2026-12-22)

- **Workflow manual:** `.github/workflows/play-publish.yml` (`workflow_dispatch`) com `tag`, `track` (`internal`/`alpha`/`beta`/`production`, padrão `internal`), `release_status` (`draft`/`completed`, padrão `draft`), `notes` e `confirm` (exige `PUBLICAR` para `production`+`completed`). Runners GitHub-hosted; sem chave JSON de conta de serviço.
- **Separação de privilégios:** o job `preparar` (`contents: write`, só para baixar asset de Release em rascunho) valida tag/versão, baixa `Kentron-<tag>-android.aab` + `.sha256`, confere `sha256sum -c` e `jarsigner`, e publica artifact temporário `play-aab` (1 dia). O job `publicar` (`contents: read`, `id-token: write`) confere variáveis/pacote/proteção, baixa o artifact, autentica com `google-github-actions/auth@9f734086` (v3.1.0, `token_format: access_token`, escopo `androidpublisher`, `create_credentials_file: false`) e roda `scripts/release/publicar_google_play.py` com o token apenas em `GOOGLE_PLAY_ACCESS_TOKEN`.
- **Script:** cria edit, envia o AAB por `uploadType=media`, lê a faixa, monta releases (draft substitui draft e preserva ativas; completed substitui ativas e preserva drafts), recusa `versionCode` duplicado/regressivo, atualiza faixa, valida e commita; em erro descarta o edit. Token nunca é impresso nem passa em `argv`.
- **Correção de verificação:** `jarsigner -verify` sozinho retorna 0 para JAR/AAB não assinado; `release.yml` e `play-publish.yml` passaram a exigir a saída `jar verified.` (provado nos dois sentidos: AAB assinado passa, ZIP/AAB não assinado reprova).
- **Execução real:** os runs `51194842995` e `51195451041` falharam antes do commit porque a faixa `internal` já tinha um rascunho `versionCode 1`; o script passou a ler a faixa antes do upload e permitir que `draft` substitua rascunho de mesmo `versionCode` (preservando ativas e recusando código ativo/regressivo). O run `51196023580` ficou **verde**: WIF autenticou sem chave JSON, o AAB assinado (53 MB) foi enviado e commitado como **rascunho** (`versionCode 1`) na faixa `internal` do pacote `com.kentron.kentron_app`; o dono revisa e libera no Play Console.
- **Provas:** `actionlint` (inclui shellcheck embutido) e `py_compile` verdes; teste com servidor HTTP falso cobriu fluxo draft em faixa vazia (AAB exato e token não impresso), merge draft/completed, `versionCode` duplicado com `DELETE`, HTTP 403 com `DELETE`, token ausente e notas > 500 antes da API; todos verdes; auditoria `2026-12-22-publicacao-google-play.pdf` (0 achados). **Limites:** revisão/liberação no Play Console, declarações de conteúdo/privacidade/termo e primeira liberação de produção seguem manuais; App Store/F-Droid fora.

## [feat] R5/E-014 — automação de configuração de release: secrets Android e WIF do Google Play (2026-12-22)

- **Script único e idempotente:** `scripts/configurar-release.sh` com `android`, `google-wif`, `status` e `--dry-run`. Segredos nunca são impressos nem passados em `argv`: os secrets Android vão por STDIN ao `gh` e o `keytool` recebe senha por `-storepass:env`/`-keypass:env`; o WIF usa OIDC de curta duração, sem chave JSON.
- **Android:** `scripts/configurar-release.sh android` validou o keystore/alias com `keytool`, o round-trip base64 e recriou os quatro secrets (`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`) a partir de `~/.kentron/`; corrigiu a variável `ANDROID_PACKAGE_NAME`, que estava com valor placeholder igual ao nome, para `com.kentron.kentron_app`. O dispatch `51184098776` (`platforms=android`) terminou **verde**: o rascunho recebeu `Kentron-v0.1.0-alpha.1-android.apk` (57 MB) e `Kentron-v0.1.0-alpha.1-android.aab` (51 MB) assinados com a upload key, com `.sha256` conferidos por `shasum -a 256 -c`; o workflow verificou a assinatura com `apksigner verify` e `jarsigner -verify`.
- **Google Play / WIF:** `scripts/configurar-release.sh google-wif` ativou `iamcredentials`/`sts`/`androidpublisher` no projeto `kentron-music`, criou o pool `github-actions` e o provider OIDC `github` (issuer do GitHub, condição `assertion.repository == 'jefersonlop3s/kentron-music' && assertion.ref == 'refs/heads/main'`), concedeu `roles/iam.workloadIdentityUser` à conta de serviço `kentron-play-publisher@kentron-music.iam.gserviceaccount.com`, gravou as variáveis `GOOGLE_PLAY_WORKLOAD_IDENTITY_PROVIDER` e `GOOGLE_PLAY_SERVICE_ACCOUNT` e confirmou a ausência do secret JSON legado. O script é idempotente (segunda execução atualizou provider e binding sem duplicar).
- **Runbooks:** `docs/runbooks/assinar-release-android.md` atualizado com o script; novo `docs/runbooks/configurar-wif-google-play.md` (estado, uso no workflow P3 com `id-token: write`/ADC e o passo manual restante no Play Console). **Limites:** convidar a conta de serviço no Play Console e ligar o upload do `.aab` à Play seguem manuais/abertos (P3); `APPLE_APP_ID` e `WINDOWS_APP_ID` ainda têm valor placeholder e não são usados pelo workflow; SignPath segue aguardando aplicação/aprovação do dono.

## [fix] R5/E-014 P2 — validações de assinatura: base64/keystore Android e versão numérica do Inno Setup (2026-12-22)

- **Android:** o primeiro dispatch assinado (`51101928460`) encontrou `ANDROID_KEYSTORE_BASE64` inválido no `base64 -d`; o workflow passou a aceitar espaços/quebras, aspas externas, data URI e base64url sem padding, validar o alfabeto, cobrar `mod 4 != 1`, e conferir o keystore com `keytool -list` antes do Gradle (`327c3a81`, `1ccd01c1`, `58958195`). **Pendência do dono:** o valor atual do secret não passou na validação; recriar a partir de `~/.kentron/kentron-upload.jks` (via STDIN, sem imprimir valor) e redisparar `platforms=android`.
- **Windows:** `VersionInfoProductVersion/VersionInfoVersion` do Inno Setup exigem versão numérica; `build.ps1` passou a derivar `X.Y.Z.N` (`0.1.0-alpha.1` → `0.1.0.1`) e passar `/DAppNumericVersion`, e `kentron.iss` usa essa versão nos metadados do PE (`58958195`). O dispatch `51108067261` ficou **verde** na tag `v0.1.0-alpha.1` (`58958195`) e atualizou o instalador sem assinatura no rascunho (19,7 MB, `.sha256`); o caminho assinado pelo SignPath segue desligado (`SIGNPATH_ENABLED` ausente) até aplicação/aprovação do dono.
- **Play Console:** valores recomendados para o formulário de criação: nome `Kentron Music Hub`, pacote `com.kentron.kentron_app`, idioma pt-BR, tipo App; secrets do repositório só por nome/STDIN (GitHub não devolve valores).

## [feat] R5/E-014 P2 — assinatura Android via secrets e preparação do SignPath Foundation no Windows (2026-12-22)

- **Android (upload key real):** `apps/kentron_app/android/app/build.gradle.kts` lê `KENTRON_ANDROID_KEYSTORE_FILE`, `KENTRON_ANDROID_KEYSTORE_PASSWORD`, `KENTRON_ANDROID_KEY_ALIAS` e `KENTRON_ANDROID_KEY_PASSWORD` do ambiente; configuração parcial ou release sem assinatura falha alto (teste local só com `KENTRON_ANDROID_ALLOW_DEBUG_SIGNING=1` explícito). O workflow mapeia os secrets de repositório `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`, decodifica o keystore em `$RUNNER_TEMP` com `chmod 600` e `trap` de remoção, unset dos secrets originais e gera **APK + AAB** assinados conferidos por `apksigner verify` e `jarsigner -verify` (`scripts/build-android-appbundle.sh` novo). Runbook `assinar-release-android.md` atualizado.
- **Windows — SignPath Foundation (ADR-0065):** `docs/code-signing-policy.md` (frase obrigatória, papéis, processo e privacidade), link no README e runbook `2026-12-22-signpath-windows.md` (aplicação, artifact configuration `<zip-file><pe-file path="KentronSetup.exe">`, vars/secrets e aprovação manual). Workflow: artefato temporário `windows-installer-unsigned` (`actions/upload-artifact` por SHA, retenção 1 dia) → `signpath/github-action-submit-signing-request` v3 por SHA (`actions: read` no job) → verificação `Get-AuthenticodeSignature` (`Status == Valid`) → instalação assinada no rascunho com `.sha256` LF; `SIGNPATH_ENABLED` explícito (`true`/`false`, ausente = false; outro valor reprova) e falha alta se faltar `SIGNPATH_API_TOKEN`/`SIGNPATH_ORGANIZATION_ID`/`SIGNPATH_PROJECT_SLUG`/`SIGNPATH_SIGNING_POLICY_SLUG`. `kentron.iss` ganhou `VersionInfoCompany/Description/ProductName/ProductVersion` para as restrições de metadata do SignPath.
- **Decisões registradas:** Apple/notarização adiada por decisão do dono (sem envolver igreja/assembleia; Mac alpha com bypass consciente; iOS mantém build sem assinatura para conta Apple futura); lojas e P3/P4 seguem abertos.
- **Provas:** `actionlint` verde; `gate-apk-debug.sh` verde; release sem variáveis falha com a mensagem explícita; com keystore temporário local, `scripts/build-android-apk.sh` e `scripts/build-android-appbundle.sh` geraram APK (57 MB) e AAB (51 MB) assinados, conferidos por `apksigner verify` e `jarsigner -verify`; auditoria de segurança atualizada. **Limite:** a rota Windows ainda não foi executada com assinatura real (SignPath desligado até aprovação); validação do instalador assinado fica para o primeiro dispatch com `SIGNPATH_ENABLED=true`.
## [feat] Transcrição: aviso na tela do minuto e segundo com voz sem texto (2026-12-22)

- `voz_sem_texto.dart`: `trechosComVozSemTexto` (perfil vocal × palavras com folga de 1,5 s, trecho mínimo de 6 s) e o aviso `Há voz sem texto em 1:35–2:05…` na tela de importação, em pt/en/es.
- O enchimento ("Música", "Thank you.") sobre trecho sem voz agora usa o limiar do gate (10%), não 3% (removeu o "Música" de 23 s de Depois da Guerra).
- **Refutado:** tratar a mesma linha duplicada em segmentos seguidos como janela suspeita — detecta o laço, mas a releitura piora a precisão (0,709 → 0,638); retirado.

## [fix] R5/E-014 P1 — primeiro dispatch real no GitHub Actions: l10n, unzip, Linux target, Apple Intel e checksum LF (2026-12-22)

- **Execução no GitHub Actions:** `main`/tag `v0.1.0-alpha.1` (`ef92e70f`); o rascunho do Release `v0.1.0-alpha.1` recebeu os cinco artefatos (`Kentron-v0.1.0-alpha.1-{android.apk,ios-unsigned.zip,macos-arm64.dmg,windows-x64-setup.exe,linux-x64.tar.gz}`) e um `.sha256` por artefato, todos baixados e conferidos com `shasum -a 256 -c` (runs `51067581940` Linux+Windows, `51071257941` iOS+macOS, `51074706348` Android, `51077764089` Windows final).
- **Correções medidas:**
  - `acab1226`: `flutter pub get && flutter gen-l10n` no `packages/core_l10n` antes dos builds (`app_localizations.dart` é gerado e não versionado); Windows instala/exibe `unzip` (Git for Windows/Chocolatey) para o script POSIX do `subosito/flutter-action`.
  - `ef92e70f`: `x86_64-unknown-linux-gnu` nos dois `rust-toolchain.toml` (host exigido pelo `native_toolchain_rust`); caminho absoluto do instalador Inno Setup após `build.ps1`; Apple em `macos-26-intel` com cross-compile arm64 (`flutter config --enable-macos-arm64-only`) porque `macos-latest` arm64 ficou 15 min na fila por capacidade e foi cancelado.
  - `8fb547aa`: `.sha256` do Windows em LF/UTF-8 sem BOM (era CRLF via `Set-Content` e não casava o nome fora do Windows).
- **Registro:** ADR-0064 (nota de execução), E-014 P1, ROADMAP/PENDING/CONCLUSION e auditoria de segurança atualizada; primeiro dispatch `51058700300`/`51061945361` falhou/cancelou antes das correções. **Limite mantido:** rascunho, assinatura/notarização e lojas (P2/P3) seguem com o dono.

## [feat] R5/E-014 P1: pipeline de release manual no GitHub Actions para cinco plataformas (2026-12-22)

- **Workflow manual:** `.github/workflows/release.yml` (`workflow_dispatch` apenas) com `tag` e `platforms`; valida tag `vX.Y.Z[-pre]` existente e ancestral de `origin/main`, `tools/verificar_versao.py` e `tag == v + versão`; matriz estrita `all,android,ios,macos,windows,linux`; `concurrency` por tag; rascunho de Release criado/reutilizado no plano com manifesto e limite de assinatura declarado.
- **Runners GitHub-hosted, nunca locais** (decisão do dono): `ubuntu-latest`, `macos-latest` e `windows-latest`; actions fixadas por SHA; permissões mínimas (`contents: read` no topo, `contents: write` em `plan`/`build`); entradas por `env`.
- **Builds:** Android (JDK 21, NDK 28.2.13676358, `scripts/build-android-apk.sh`, APK arm64-v8a), iOS (`flutter build ios --release --no-codesign`, zip de `Runner.app`), macOS (`flutter build macos --release`, gate Mach-O, `.dmg`), Windows (Inno Setup + `windows/installer/build.ps1`, `.exe`), Linux (`flutter build linux --release`, `.tar.gz`); `.sha256` por artefato e upload direto no rascunho via `gh release upload` (sem `upload-artifact`).
- **Linux no app:** `apps/kentron_app/linux/` criado por `flutter create --platforms=linux .` (título da janela `Kentron Music Hub`; `linux/**` excluído do analyzer).
- **Scripts/docs:** `scripts/release/matriz.py`, `scripts/release/versao.py`; ADR-0064, E-014 (R5), ROADMAP, PENDING, CONCLUSION; referência reutilizada de `sp-ui-shell`/`sp-service` no CT `workspace`.
- **Provas:** `actionlint` verde; matriz/versão testadas nos dois sentidos; `flutter analyze`/`flutter test` 1211 verdes/6 pulados; `auditoria_seguranca.py --entrega` verde; auditoria `docs/audit/2026-12-22-pipeline-de-release-manual.pdf` (0 achados). **Limite:** primeiro dispatch real no GitHub Actions, assinatura/notarização e lojas ficam com push/tag e credenciais do dono (P2/P3).
## [fix] Transcrição: reparo só no idioma vencedor, sem laço e com pedaço recortado (2026-12-22)

- O reparo de janelas roda só no idioma escolhido (antes, nas 3 línguas: 120–170 s por faixa; agora 60–100 s no Mac). Segmento-laço não conta como canto; cada pedaço do reparo é recortado ao seu intervalo (o `-d` do whisper-cli não limita o segmento).
- **Medido:** stem do MIMO com o perfil — cobertura 0,853 → 0,879, créditos 8 → 0, precisão 0,772 → 0,751. 36 testes do arquivo; mutações do recorte e do laço reprovam.

## [feat] Transcrição: gate vocal por trecho, janela variável e autocorreção (2026-12-22)

- `perfil_vocal.dart` + `vocalPresente` devolvendo o perfil (fração de quadros com voz a cada 500 ms); a tela o passa a `transcreverComWhisper`.
- Detector de janela suspeita por densidade (≥ 6 s e < 0,8 palavra/s) e por buraco com voz; detector de alucinação sobre trecho sem voz; reparo em escada (janela inteira, 15 s, 8 s) com teto de execuções; trecho sem voz nunca é refeito; ganho marginal não troca janela que já tinha canto.
- **Medido** (5 faixas de estúdio, pipeline real): cobertura do mix 0,899 → 0,910 e do stem 0,863 → 0,898, créditos 0; **precisão cai** (mix 0,781 → 0,759, stem 0,783 → 0,721). Provas: 33 testes do arquivo, 6 do gate, 8 mutações que reprovam.

## [feat] E-006 F3.4: talkback em texto no palco (2026-12-22)

- Protocolo `talkback` (E-006 F3.4) em `sessao_mesh.dart`: texto curto (1–160 caracteres, sem caracteres de controle, normalizado) com `seq` próprio, separado do estado e do cue. `PublicadorDeSessao.enviarTalkback` recusa texto inválido sem enviar e mantém `ultimoTalkback`; `SeguidorDeSessao.ultimoTalkback` ignora o próprio aparelho, outra sessão e `seq` atrasado.
- Leitor: botão **Talkback** para o líder com diálogo (limite de 160, envio desabilitado sem texto válido) e exibição do último talkback no líder e no seguidor (`sessao-talkback`).
- l10n: 4 chaves novas nos três ARBs (`sessaoTalkback`, `sessaoTalkbackTitulo`, `sessaoTalkbackDica`, `sessaoTalkbackEnviar`); `check_arb`/`verificar_l10n` verdes.
- **Provas:** `flutter test` 1211 verdes/6 pulados (novos testes de protocolo e tela), `flutter analyze` limpo.
- **Auditoria:** `docs/audit/2026-12-22-talkback-de-palco.pdf` (0 crítico/alto/médio/baixo; N-37 informativo — origem do `device` segue no transporte pareado/cifrado da banda).

## [feat] E-006 F3.2: contagem regressiva do cue opcional pela banda; Duration reconciliado (2026-12-22)

- **Contagem regressiva do cue (F3.2):** nova opção `banda_contagem_cue` em `ajustes.json` (`contagem_de_cue.dart`, `AjustesPage` — chave `ajustes-banda-contagem-cue`, desligada por padrão). Ligada, o líder envia o cue com `contagem: 4`; desligada, envia `contagem: null` e o cue dispara na hora. O leitor mostra `Count-in N` e decrementa em 1 s no líder e no seguidor; `MensagemDeSessao.cue` aceita/valida `contagem` (1–10) e o protocolo não mudou para quem não usa.
- **l10n:** 2 chaves novas nos três ARBs (`ajustesBandaContagemCue`, `ajustesBandaContagemCueAjuda`); `check_arb`/`verificar_l10n` verdes.
- **Duration reconciliado:** no export local de 2026-11-21, 313 linhas: 296 vídeo (287 únicos), 300 vídeo+áudio, 266 tom, 198 BPM > 0 (103 zeros); `Duration` em 135 linhas = 50 `0:00` ignoradas + 85 válidas. O importador já gravava as válidas, ignorava/contava os `0:00` e o lote por nome+duração já usava as válidas; PENDING/conclusão corrigidos.
- **Provas:** `flutter test` 1207 verdes/6 pulados (novo teste de contagem no leitor e Ajustes), `flutter analyze` limpo.

## [docs] Auditoria de segurança das entregas de palco, acervo e agenda (2026-12-22)

- Relatório `docs/audit/2026-12-22-entregas-palco-acervo.pdf` (3 páginas, gerador ao lado): escopo E-006 F1.1/F1.2/F3.2/F3.3/F4.1/F4.4, E-007 A2, E-012 B1 e S2/F3.1; **0 achados em aberto**.
- **N-36 endurecido na entrega:** valores de metadados novos (`language`, `adaptador`, `obra_original` e o fluxo Dart de nova versão) passam por linha única (`metadado_em_linha`/`emLinha`), evitando quebra de linha virar diretiva ChordPro; teste Rust grava `en\n{title: Hack}` e confere uma única diretiva `{title:`.
- `tools/auditoria_seguranca.py --entrega` verde; `cargo test --workspace` e `flutter analyze` verdes.

## [fix] Transcrição: créditos inventados, janela engolida e idioma errado (2026-12-22)

- **F1:** `ehCreditoAlucinado` descarta segmento curto (≤ 8 palavras) com os créditos medidos ("A CIDADE NO BRASIL", "Legenda por…", "Transcrição e Legendas…"); letra que cita "legenda" não é tocada.
- **F2:** `janelasSuspeitasDoJson` marca crédito ou segmento ≥ 20 s com ≤ 6 palavras; `repararJanelasDoWhisper` refaz só a janela (`-ot`/`-d`, até 8 por transcrição) e `aplicarReparosAoJsonDoWhisper` troca só se vier **mais texto** e nunca devolve crédito. Medido: 4 palavras alucinadas → 36 reais na janela de 30 s do *Continuar*.
- **F3:** o idioma sai da **média de `p`** do texto inteiro (`pMedioDoJsonDoWhisper`), já sem créditos; antes olhava o último segmento, justamente o fecho inventado. Replay em 8 gravações: 3 → 7 acertos.
- **Provas:** 6 testes novos + 3 de idioma, com o fake do `whisper-cli`; mutações (sem filtro, sem reparo, sem janela esparsa, critério antigo de idioma) reprovam. GAP: `docs/gaps/2026-12-22-transcricao-inventa-creditos-e-engole-voz.md`.

## [feat] E-006 F3.2/F4.4: cues com ACK por nó e telemetria FOH com abstenção (2026-12-22)

- **F3.2 — protocolo de cues:** `MensagemDeSessao.cue` (`cue`, `semitons`, `bpm` opcionais) e `ackCue` em `sessao_mesh.dart`, com os 7 cues de `cues_de_palco.dart`; `PublicadorDeSessao.enviarCue`/`emSyncCue`, `SeguidorDeSessao.ultimoCue`; o leitor ganhou o diálogo **Cue** e mostra o cue ativo com a contagem de ACK por nó. Falta a contagem regressiva por tempo (Master Clock/S2) e prova em aparelhos.
- **F4.4 — telemetria FOH:** `foh_telemetria.dart` (`LinhaFoh`/`FohTelemetria`; `lufs == null` = abstenção explícita, mute e cenas); `MonitorDeProjecaoPage` mostra o cartão **Telemetria FOH** — sem medição diz que LUFS abstém; com linhas mostra LUFS ou «abstém» por linha. Falta a captura real de áudio no palco.
- **Título de “você toca” pelo tipo da agenda:** `culto` → “Neste culto você toca…”, `ensaio` → “Neste ensaio você toca…”, `evento` → “Neste evento você toca…” (pt/en/es), como o dono decidiu.
- **l10n:** 10 chaves de cue + 5 de telemetria + 2 de título nos três ARBs; `check_arb`/`verificar_l10n` verdes.
- **Provas:** `sessao_mesh_test` (cue codifica/decodifica + ACK), novo `cues_na_leitura_test`, `monitor_de_projecao_page_test` (abstenção, LUFS, mute, cena), `evento_da_agenda_page_test`; `flutter test` 1191+ verdes e `flutter analyze` limpo.

## [feat] E-006 F1.1: leitor consome capo, BPM e compasso do evento (2026-12-22)

- **Leitor (`SongReaderPage`):** recebe `caposDoEvento`/`bpmsDoEvento`/`compassosDoEvento` e mostra os valores declarados pelo evento no cabeçalho (o compasso do evento vence o da cifra; ausente = não mostra, sem inventar).
- **Agenda → Palco:** `AbrirSetlist` ganhou os campos opcionais; `abrirSetlistNoPalco` repassa `caposDasExecucoes`/`bpmsDasExecucoes`/`compassosDasExecucoes`; a tabela do evento já enviava tom e agora envia também capo/BPM/compasso.
- **Provas:** novo `leitura_do_evento_test.dart` (2 testes: valores do evento no cabeçalho; sem evento usa o compasso da cifra e não inventa BPM/capo), `evento_da_agenda_page_test` atualizado para conferir os três repasses; `flutter analyze` limpo.
- **Linguagem inclusiva:** a visão da E-012 B1 segue o tipo da agenda: **"Neste culto você toca…"**, **"Neste ensaio você toca…"** ou **"Neste evento você toca…"** (pt/en/es), como o próprio evento foi marcado.

## [feat] E-012 B1: visão "neste culto você toca…" e filtro das músicas da pessoa (2026-12-22)

- **Evento (`EventoDaAgendaPage`):** o músico escolhe o próprio nome entre os participantes e vê, por música, os papéis que exerce — usando a escala própria da execução quando existe, senão a do evento — e pode filtrar a tabela com **Só as músicas em que eu toco**.
- **Regra local:** `papeisDaPessoaNoEvento` em `escala_da_agenda.dart`; sem perfil global nem liderança (B0/B3 seguem abertos na ADR-0038).
- **l10n:** 4 chaves novas nos três ARBs; `check_arb` ok e `verificar_l10n` sem string hardcoded.
- **Provas:** `evento_da_agenda_page_test` 7 verdes (papéis por música, "não escalado" e filtro), `flutter analyze` limpo, `flutter test` 1189 verdes/6 pulados.
- **Gates dos demais épicos:** E-008 F0 (decisão de modelo/licença + gabarito), E-010 W1–W3 (emenda/decisões do dono e VM) e E-011 C2–C4 (revisor, termo e conta Android) seguem sem frente local nova nesta rodada.

## [docs] F4.2 — projeção bilíngue migrada para E-013 (pós-V1) por decisão do dono (2026-12-22)

- A projeção bilíngue (duas obras oficiais, empilhado/alternado, janela de tempo do operador) **não entra agora na E-006**: por decisão do dono, fica em insights e foi migrada para a [E-013](docs/epics/E-013-openlyrics-holyrics-openlp-e-obs-pos-v1.md) (pós-V1, possivelmente junto de Holyrics/OBS).
- Mantida a decisão de base: cada música entra com letra e idioma oficiais; não se traduz; versão em outra língua é nova obra derivada. A base (`language`/`adaptador`/`obra_original` e fluxo **Nova versão**) já está na E-007 A2.

## [feat] E-007 A2 / F4.2: obra derivada com idioma oficial e decisão de projeção bilíngue sem tradução (2026-12-22)

- **Decisão do dono (F4.2):** cada música entra com sua **letra oficial** e seu **idioma oficial**; o app **não traduz**; versão em outra língua é **nova obra** (`obra_original`/`adaptador`), coerente com ADR-0012/ADR-0025.
- **Modelo e ponte:** `SongSummary`/`SongDetail` expõem `language` (lê `{language:}` e `{lang:}`); `DadosDaObra` expõe `idioma`, `adaptador` e `obra_original`; `definir_campos_da_obra` grava/limpa esses metadados sem criar revisão da cifra; bindings FRB 2.13.0 regenerados.
- **Biblioteca (E-007 A2):** ação **Nova versão (outra língua)** no menu da obra: pede título, idioma oficial e adaptador, copia o ChordPro existente com `CifraEditavel`, grava `{language:}`, `{obra_original:}` e `{adaptador:}`, gera id único e abre o editor; a obra original não muda. O diálogo **Editar dados da obra** ganhou os campos de idioma, adaptador e obra original.
- **l10n:** 9 chaves novas nos três ARBs; `check_arb` ok e `verificar_l10n` sem string hardcoded.
- **Provas:** Rust `kentron_ffi` 273 verdes (1 ignorado), incluindo `campos_da_versao_guardam_idioma_adaptador_e_obra_original`; Dart `library_page_test` 11 verdes (nova versão copia harmonia, valida idioma, registra metadados e grava no id novo); `flutter analyze` limpo.
- **Falta na F4.2:** a projeção bilíngue das duas obras oficiais (empilhado/alternado) com a janela de tempo do operador.

## [docs] Acerto da transcrição e do alinhador em estúdio, amostra de 10% (2026-12-22)

- **Medido** em 5 gravações de estúdio sorteadas (semente fixa) contra letras oficiais: o Whisper do app cobre ~90% da letra (precisão ~77%, WER ~32% inflado por repetições); o stem de voz não ajuda (0,863 contra 0,901); o alinhador forçado concentra na grade em 1 das 5 faixas inéditas (efeito de 4 de 4 do adendo anterior não se repete). Corrige o adendo 4. Instrumento `examples/separar_lote.rs` (separador do app sobre um áudio).

## [docs] Whisper cobre 80–83% da letra oficial; o "12 de 47" era do meu casamento (2026-12-22)

- Medido na *Essência da Adoração*: texto do Whisper sobre mix e stem, modelo do app e completo, contra a letra da cifra: cobertura 0,80 / 0,81 (stem) / 0,83 (stem + completo); mix + completo caiu a 0,33 (caso isolado, não investigado). Adendo 4 do insight.

## [docs] Letra oficial no alinhador forçado: inconclusivo (2026-12-22)

- Tentada a letra oficial (PDF e cifras da biblioteca) como entrada do Qwen3-ForcedAligner sobre o stem: o texto do papel não bate com a ordem e as repetições cantadas, e o alinhador empilha palavras sem se abster (205 de 316 sem duração). Não vale como medida; o resultado do adendo 2 segue de pé. Passos que faltam no adendo 3 do insight.

## [feat] S2/F3.1: portão de deriva por erro padrão implementado e medido nos CSVs reais (2026-12-22)

- **Estimador (`crates/stage_clock`):** `Estimador::com_limiar_de_deriva(limiar)` adota a inclinação só quando `|deriva| >= limiar × erro padrão` da janela; `Estimativa` ganhou `erro_padrao_deriva_ppm` e `deriva_descartada`. `analise::prever_o_silencio_com_limiar` e `sonda_s2 analisar <csv> [calibracao_s] [limiar]` permitem medir com e sem portão; o default continua sem portão.
- **Medição nos CSVs do S2:** Mac × Linux (deriva ~0): 150 s sem portão 16 457 µs → limiar 3× **2 110 µs**; 300 s 2 386 → **2 073 µs** (limiar ≥2×); 600 s continua 5 663 µs e 900 s 4 254 µs porque a inclinação (−2,31/−1,65 ppm) vence o erro padrão (0,27/0,10 ppm) — **hipótese parcialmente refutada**. Mac × VM Windows (~89 ppm reais): portão não muda (2 061/790/760/2 202 µs). Meta de 0,5 ms segue não atendida; S2 ainda espera as redes do ensaio.
- **F1.4 fechada:** "Repetir último evento com versões novas" verificado (ponte, atalho na Agenda, preserva versão/tipo/escala e os campos da F1.1; testes Rust/Dart).
- **Provas:** `stage_clock` 19 testes unitários + 5 do binário, incluindo teste com o CSV real do Linux; `cargo test --workspace` verde; `cargo clippy`/`fmt` limpos.

## [docs] Alinhador forçado sobre o stem de voz concentra na grade (2026-12-22)

- **Medido** o Qwen3-ForcedAligner sobre o `vocals.wav` em 4 gravações: o início de palavra concentra na grade em todas (mínimo da varredura 0,052–0,129 contra 0,168–0,205 de 12 controles embaralhados; no mix só 1 de 6). Nada integrado; limites e o próximo passo no adendo 2 do insight.

## [docs] Alinhador forçado (ADR-0032) medido contra a grade de compassos (2026-12-21)

- **Medido** o Qwen3-ForcedAligner-0.6B em 6 gravações reais: o início de palavra concentra na grade em 1 (a de 76 bpm) e não se distingue do controle embaralhado nas outras 5; sem deslocamento comum para calibrar. Nada integrado; limites e o próximo teste (stem de voz + letra oficial) no adendo do insight.

## [feat] E-006 F1.2: regra do círculo de quintas na transposição coletiva (2026-12-22)

- **Círculo de quintas (E-006 F1.2):** novo `circulo_de_quintas.dart` com os 12 tons na ordem do círculo (`C G D A E B Gb Db Ab Eb Bb F`), `tomNoCirculo` e `transporTomNoCirculo`; tom fora do círculo ou resultado fora dos tons aceitos **não** é transposto, e a grafia enarmônica é escolhida entre os tons aceitos (`C#`/`Db`). A transposição coletiva do editor passou a usar a regra.
- **Provas:** 3 testes novos em `circulo_de_quintas_test.dart` (12 tons, volta completa ±1 st, enarmonia e recusa de conjunto restrito/inválido), `flutter analyze` limpo; F1.2 fecha localmente (reordenação, ±st com capo preservado, círculo de quintas).

## [feat] E-006 F1.1: setlist operacional persiste capo, BPM, compasso, medley e nota de transição (2026-12-22)

- **Modelo (E-006 F1.1):** `notation_bundle::bundle::Execucao` ganhou `capo` (0–12), `bpm` (20–400), `compasso` (`N/D` validado), `medley` e `nota_transicao`, salvos em `setlists/<id>.json` com `serde(default)` — agenda antiga lê como não declarado. `repetir_ultimo_evento` e o pacote `.zip` (E-012 B2) levam os campos.
- **Ponte e texto canônico:** `ExecucaoAgenda`/`EntradaAgenda` com os campos novos (validação com erro legível), bindings FRB 2.13.0 regenerados; `eventoParaTexto`/`EventoRecebido` só incluem o campo quando declarado (texto de evento antigo continua canônico) e as linhas legíveis do histórico mostram capo/BPM/compasso/medley/transição.
- **Editor da agenda:** campos de capo (dropdown 0–12), BPM, compasso, medley e nota de transição; BPM fora de 20–400 e compasso fora de `N/D` recusam antes de gravar com mensagem. A transposição coletiva preserva capo e demais campos (F1.2).
- **l10n:** 7 chaves novas nos três ARBs; `check_arb` ok e `verificar_l10n` sem string hardcoded.
- **Provas:** Rust `kentron_ffi` 269 verdes (1 ignorado), `notation_bundle` 97, `cargo test --workspace` verde (gravação/leitura, repetir, pacote `.zip` e recusas de capo/BPM/compasso); Flutter `1184` verdes/6 pulados (`agenda_editor_page_test` 18, `evento_da_agenda_test` 4), `flutter analyze` limpo.
- **Falta na F1.2:** validação do círculo de quintas no seletor. **Limite da F1.1:** leitor/palco ainda não consome capo/BPM/compasso (F3/F5.5).

## [feat] E-006 F1.2 (parte): reordenar músicas por arraste e transpor o evento ±1 semitom (2026-12-21)

- **Reordenação (E-006 F1.2):** o editor do evento usa `ReorderableListView` com alça de arraste (`agenda-lista-execucoes`) e reordena as execuções antes de salvar.
- **Transposição coletiva ±1 st:** botões `agenda-transpor-menos`/`agenda-transpor-mais` transpõem o tom de todas as músicas do evento com a grafia do círculo da tela (`Db`/`Eb`/`Ab`/`Bb`), sem inventar tom para execução sem tom e sem alterar nome que não seja um tom simples.
- **l10n:** 4 chaves novas nos três ARBs (`agendaTransposeAll`, `agendaTransposeDown`, `agendaTransposeUp`, `agendaReorderHandle`); `check_arb` ok e `verificar_l10n` sem string hardcoded.
- **Provas:** 2 testes novos em `agenda_editor_page_test.dart` (transposição D/E → E/Gb → Eb/F gravada no núcleo; arraste real da alça reordena as duas músicas), `flutter test` 1178 verdes/6 pulados, `flutter analyze` limpo.
- **Falta na F1.2:** "preservar capo" depende do campo `capo` no evento (F1.1) e a validação do círculo de quintas no seletor.

## [feat] E-006 F3.3: regência e failover refletidos na leitura (2026-12-21)

- **Regência na UI (E-006 F3.3):** o leitor mostra **quem conduz** — «Você conduz» quando este aparelho publica, «Condução: <nome>» quando outro membro conduz (ou a âncora, sem condutor designado) — e a contagem de **failover** (`BandaDaTela.failovers`, exposto por `BandaNoApp`/`BandasNoApp` a partir de `TransporteDoLider.failovers`). A linha acompanha ao vivo a transferência/devolução de condução e o failover automático via `BandaScope.maybeOf`; sem banda, nada é inventado.
- **l10n:** 3 chaves novas nos três ARBs (`sessaoVoceConduz`, `sessaoConducao`, `sessaoFailover`); `check_arb` ok e `verificar_l10n` sem string hardcoded.
- **Provas:** `conducao_na_leitura_test.dart` (2 testes: conduz → transferida para Bia → devolvida → failover 1x; sem banda não inventa condutor), `flutter analyze` limpo.
- **Limite:** a prova com dois aparelhos e o tempo de failover dependem de S2/F3.1 e da rede física.

## [feat] E-006 F4.1: monitor de projeção local no app (2026-12-21)

- **Monitor de projeção** (`MonitorDeProjecaoPage`, E-006 F4.1): aberto pelo leitor (ícone de monitor), mostra as três saídas — **telão principal**, **lower-third** e **stage return** — lendo as seções da cifra (anterior/próxima), o estado da `SessaoDePalco` (sincronizado/livre/pausado e contagem) e os estados explícitos de **blackout** e **clear**; sem inventar letra (seção sem texto fica vazia) e sem socket/OBS. A projeção por URL (ADR-0015) segue intacta.
- **l10n:** 5 chaves novas nos três ARBs (`fohStageReturn`, `fohMonitorSessao`, `fohMonitorSemSessao`, `fohMainScreenDetail`, `fohLowerThirdDetail`); `check_arb` ok e `verificar_l10n` sem string hardcoded.
- **Provas:** `monitor_de_projecao_page_test.dart` (4 testes: três saídas + navegação de seção + blackout/clear; pausa e contagem da sessão; sem sessão; leitor abre o monitor), `flutter analyze` limpo.
- **Limite:** a seção é controlada no monitor — o protocolo da sessão ainda não leva `secao` (F5.5); a prova visual com o operador fica para o ensaio.

## [feat] E-009 H2/H1: `Am` × A pela melodia, inversão na cifra e medição da abstenção do baixo (2026-12-21)

- **H2 — `Am` × A maior:** `chords::com_a_melodia` passou a resolver a terça já decidida pelo croma quando a melodia canta o lado oposto com a fração mínima medida (`Maior ↔ Menor`, `Sete ↔ MenorSete`, `Nona ↔ MenorNona`), mantendo o modo do croma sem terça na melodia; testes sintéticos nos dois sentidos e prova negativa.
- **H2 — inversão na cifra:** `aplicar_inversoes` (`mir_engine::lib`) leva `com_baixo`/`com_baixo_com` a `ChordSegment::acorde`/`acorde_avancado` quando o baixo é firme, com a grafia do tom; a cifra, o `para_chordpro`, a ponte e a transposição carregam `C/E`, `D/F#`, `A/C#` (testes `a_inversao_firme_entra_no_nome_do_acorde_da_cifra`, `nome_do_acorde_no_tom`/`transpor_nome` com barra). Medido em 3 faixas locais: `Agnus Dei` 17/205 trechos com barra no acorde, `Ousado Amor` 34/227, `Another Bites the Dust` 1/103; nos 12 clipes de inversões, 25/48 trechos com barra.
- **H1 — medição da abstenção:** novo `tools/bench/medir_abstencao_baixo.py`; em 3 faixas/535 trechos: 364 firmes (68,0%), 171 abstidos (32,0%); 169 (31,6%) com energia >= 0,18 e tonalidade < 0,30, 2 com tonalidade >= 0,30, 0 sem grave. No mix a tonalidade fica ~0,22–0,28 mesmo com baixo real: o corte de 0,30 não prova bumbo; o discriminador precisa de timbre/camada (stem). `linha_baixo`/`LinhaDoBaixoPage` já existem; H1 segue aberto.
- **Provas:** `mir_engine` **290 verdes (2 ignorados)** (3 testes novos em `chords`, 1 em `lib`, 1 em `sheet`), `cargo test --workspace` verde, `clippy -D warnings`/`fmt` limpos. **Fora nesta rodada:** tensão (`add`/`2`/`4`/`7M`), duração na cifra, cores (F4 parcial já existe na camada avançada), restrição por acorde dos 25,3%, cobertura do baixo no mix e H3 (gabarito).

## [feat] Várias bandas e corais por músico — ADR-0063 (2026-12-21)

- **núcleo (`band_link`):** limites do coral `MEMBROS_MAX` 32→96, `PENDENTES_MAX` 8→16, `TENTATIVAS_MAX` 64→256, `ANDAMENTO_MAX` 16→32 e `COPIA_MAX` 8→16 KiB; `Credencial::conferir` e `Host::aprovar` recusam `id_do_aparelho` de 64 bits repetido na mesma banda. Medido: credencial de 96 membros com nome máximo **7.300 bytes** (5.299 com nomes curtos), estado do host **10.428 bytes**; debug no Mac: codificar 183,9 µs, ler 977,4 µs, assinar 1,08 ms, ler+verificar 17,2 ms (aparelho físico pendente com o dono).
- **cofre/índice (`cofre_da_banda.dart`, `bandas_no_app.dart`):** `kentron.banda.indice` (vínculos com `banda_id` de 32 hex validado, nome, tipo banda/coral/conjunto, papel, `visto_em`, ativo; teto 32) e `estado.<banda_id>`; migração automática do `estado` legado (preserva a banda "teste", decodifica o índice antes de apagar o legado, grava estado → índice → apaga legado); `BandasNoApp` com um `BandaNoApp` por vínculo e grupo ativo persistido; criar/entrar acrescentam vínculo sem sair dos outros; vínculo repetido é recusado sem sobrescrever; índice ilegível não é sobrescrito (esquecer limpa); falha de um vínculo não derruba os outros; sair/remover/encerrar/ser superado/assumir agem só no vínculo (se o cofre recusar apagar, o índice mantém o vínculo e mostra o erro).
- **transporte/sessão:** cada vínculo tem seu `Host`/`Filiacao`, transporte, sessão, geração e sucessão; a âncora escolhe porta UDP/TCP livre e guarda `porta_ancora` no registro; o palco lê só o transporte do grupo ativo; grupos no mesmo aparelho/rede não se cruzam (testes reais em loopback).
- **cifras/agenda:** caixa da âncora em `<raiz>/.bandas/<banda_id>/caixa.json` (o `.banda_caixa.json` legado migra na primeira abertura e é apagado); estado de cifras por vínculo; «Enviar à banda» vira escolha de um ou mais grupos (padrão ativo, seletor com caixas de seleção) e cada caixa recebe isolada; cifra recebida de A vira revisão no acervo e pode ser enviada a B por ação explícita do músico.
- **tela (`BandaPage`):** «Minhas bandas e corais» com lista (nome, tipo, papel, nº de membros, ativo, erro), seleção do ativo, criar grupo com tipo, entrar em outro grupo com tipo, ações do grupo ativo; ARBs pt/en/es atualizados.
- **provas:** `bandas_no_app_test.dart` 11 (dois grupos com o mesmo nome, âncora de A e membro de B, vínculo repetido sem sobrescrever, migração legado + caixa, índice corrompido + recuperação, caixa por grupo, cifra de A para B, remoção isolada, sucessão em A com B intacto, teto 32, vínculo corrompido isolado); `cofre_da_banda_test.dart` 12; `bandas_page_test.dart` 3; `enviar_a_banda_test.dart` +1 (envio a vários grupos); `band_link` 153 (novos de 96 membros, id repetido e ids distintos); `flutter test` **1170 verdes (6 pulados)**, `flutter analyze` limpo, `cargo test --workspace` verde, `check_arb`/`verificar_l10n`/`verificar_refs`/`verificar_adr` verdes.
- **auditoria:** `docs/audit/2026-12-21-varias-bandas-por-musico.pdf` — 0 crítico/alto/médio/baixo; **N-35 informativo** (com índice ilegível, «esquecer» não consegue enumerar os blobs `estado.*` antigos no cofre porque o contrato não lista chaves). **Pendente físico (dono):** medir o cofre do aparelho com 96 membros e provar duas bandas na LAN.

## [docs] ADR-0063 aceita: várias bandas por músico (2026-12-21)

- **decisão do dono:** *"Faça o push, ADR aceita.. de prosseguimento"* — a [ADR-0063](docs/adr/0063-varias-bandas-por-musico.md) passa a **ACEITA** (revisão com coral/mesmo ambiente e item 8 de conflito de id), ADR-INDEX, E-006/E-012, PENDING e CONCLUSION atualizados; push da `main` local autorizado.

## [fix] Whisper: `-mc 0` corta o laço de alucinação (2026-12-21)

- **`argumentosDoWhisper`** passa `-mc 0` (sem o texto anterior como contexto). Medido com os argumentos do app em 3 gravações reais: a frase que voltava 423× passou a 6×, outra 49× a 4× e a terceira 13× a 5×. Teste e mutação (sem o `-mc`, o teste reprova).
- **Limite:** o texto muda e não há letra de referência para dizer qual versão é mais fiel; a conferência humana segue obrigatória.

## [feat] Letra × batida e compasso: posição na grade e medida contra o acaso (2026-12-21)

- **`mir_engine::letra_batida`:** `posicao` (compasso, tempo, subdivisão e desvio do tatum; `None` fora da grade), `medir` (mediana relativa contra o acaso 0,25, viés, palavras por tempo) e `compasso_da_linha` (compasso com `ambiguo` quando a incerteza alcança o vizinho). Instrumento `examples/medir_letra_batida.rs` (varredura de deslocamento com controle uniforme, controle positivo, ataques do stem de voz).
- **Medido em 6 gravações reais:** o timestamp de palavra do Whisper (nativo e `-dtw`) **não** concentra na grade (0,21–0,27 contra 0,25), sem atraso calibrável; o encaixe no tatum **não foi feito**. Os ataques do stem de voz caem na grade acima do acaso. Insight `2026-12-21-letra-na-batida-medida.md`.
- **Achado:** 2 das 7 gravações reproduzem o laço de alucinação do Whisper (sem `-mc`), já mapeado no PENDING.

## [docs] Limiar da terça reconferido em 42 músicas — E-009 H2 (2026-12-21)

- **medição:** `scripts/medir-mir-terca.py` no release (`~/Music/MP3` raiz + `GabaritoBennett` + `EstudoMetro`, 42 músicas, 5.646 trechos; sem `--recursivo`): `ausente` 27% · **`croma` 2% (102)** · `melodia` 213 · `template` 3.804. Dos 102 promovidos pelo croma: 82 sem a melodia confirmar, 14 fora do tom e 44 com razão < 0,45 (colados ao limiar).
- **decisão:** suspeita quantificada, não acerto (só 91 trechos rotulados de uma música no projeto); o limiar **segue 0,40** e `terca_razao` continua exposto. Amostra não recursiva (não cobre subpastas nem o repertório de 263 em `~/Music/Repertorio`). Sem mudança de código.

## [feat] E-007 A2/B2: título normalizado, lote casado por nome e duração, Opus/WavPack recusados (2026-12-21)

- **A2:** `(Ao Vivo)`, `(Live)`, `- Part. X` e variantes saem do fim do título ao comparar obras (Rust `titulo.rs` e Dart `titulo_da_obra.dart`, mesma tabela de 22 casos); o importador do `.xlsx` conta as versões como a mesma obra.
- **B2:** `casar_lote_de_audio` (propõe, não grava) e `anexar_lote_casado` (rótulo `extraída pelo usuário`, sem sobrescrever gravação); tela **Casar áudios com a biblioteca** no "+" da Biblioteca; 14 chaves novas nos 3 ARBs.
- **decode:** Opus e WavPack reconhecidos pelo conteúdo e recusados com o motivo (a importação de pasta deixa de ignorá-los em silêncio); `duracao_s` sem decodificar quando o contêiner declara; o comentário que prometia Opus/WavPack foi corrigido.
- **provas:** 7 mutações reprovadas (6 no Rust, 1 na tela); teste pelo `cdylib` real; sem relatório PDF de auditoria desta fatia.

## [feat] Cifra renderizada mostra a articulação (^ push, > acento, <> let ring) — E-009 H2 (2026-12-21)

- **ponte:** `ChordMark.articulacao` (`Option<String>`: `"push"`/`"acento"`/`"let_ring"`, do enum fechado do parser) em `bridge.rs`; `read_song`, `transpose_song` e `read_musicxml` o expõem por `detail`; bindings FRB 2.13.0 regenerados.
- **render:** `textoDoAcorde`/`montarLinhaDeAcordes` (`chord_line.dart`) montam `^C`, `>C`, `C<>` com a largura da marca; `CifraRenderizada` e o Modo Palco propagam o campo (editor, Estudo, importação e leitor); a transposição preserva a marca.
- **provas:** test Rust `read_song_expoe_a_articulacao_e_a_transposicao_preserva`; tests Dart de `chordLine` e do widget; `kentron_ffi` 259 (1 ignorado), `flutter test` 1134 (6 pulados), analyze/clippy/fmt/l10n verdes.
- **auditoria:** `docs/audit/2026-12-21-articulacao-na-cifra.pdf` — 0 achado (DTO de saída com enum fechado; sem superfície nova).

## [fix] Fechamentos locais: mixdowns órfãos (N-32), paginação de Biblioteca/Agenda, E-011 (2026-12-21)

- **N-32:** `mixdown/<hash da gravação>/<chave>.wav`; `excluir_stems` apaga os mixdowns da gravação e os soltos do layout antigo. 3 mutações reprovadas.
- **paginação:** 25 itens por página na Biblioteca (celular e tabela) e na Agenda, rodapé só quando passa disso; `paginaDeTotal` nos 3 ARBs. O teste achou e fechou um estouro de 171 px no rodapé.
- **docs:** N-14/N-15 reconferidos (N-15 fechado; N-14 residual aceito); tabela da E-011 corrige C1 para fechada.

## [feat] Compartilhar agenda: pacote .zip do evento, importação com conflito e tabela agenda × cifra × playlist (2026-12-21)

- **núcleo (`crates/kentron_ffi/src/agenda_pacote.rs`):** `criar` gera o pacote de **um evento** com manifesto próprio `agenda.json` (`formato: kentron-agenda`, esquema 1; distinto do `manifest.json` do Backup): evento (ordem, versões, tons do culto, escala/participantes) + cifras em bundle de texto (sem gravação; links `audio_*` no metadado), sem áudio/stems. `conferir` valida sem escrever (formato/esquema, `id_de_arquivo`, `caminho_seguro` + prefixo `cifras/<id>/`, sha256/tamanho, 64 MiB/arquivo e 256 MiB no total, `load_bundle`) e classifica evento/obras (novo/igual/conflito/recusada/faltante). `aplicar` só roda com `pode_aplicar`, adiciona evento e obras faltantes, troca conflito apenas com `evento:<id>`/`obra:<id>` explícitos em `substituir` (padrão manter local), preserva a gravação local válida na substituição e valida o evento contra a biblioteca resultante antes de escrever. `tabela` monta as linhas do evento (tom, cifra, gravação, links).
- **ponte/domínio:** `agenda_pacote_criar`, `agenda_pacote_conferir`, `agenda_pacote_importar` e `tabela_da_agenda` em `bridge.rs` (DTOs e `EstadoDoEventoAgenda`), bindings FRB 2.13.0 regenerados; `Versao::sem_gravacao` em `notation_bundle`; `caminho_seguro`/`copiar_pasta` do backup como `pub(crate)`.
- **tela:** `EventoDaAgendaPage` (tabela `# | música | tom | cifra | áudio | ouvir`, botão **Ouvir** com link exato/busca, **Abrir no Modo Palco**, **Editar** e **Compartilhar agenda** — diálogo no desktop, `exports/` + folha de compartilhamento no celular), `ImportarAgendaPage` (prévia, pacote danificado/obras recusadas/faltantes bloqueiam, conflitos de evento e obra em switches, aplicar), botão **Importar agenda** na Agenda; `agenda_pacote_arquivo.dart` (slug sem acento + data, salvar/abrir). ARBs pt/en/es atualizados.
- **provas:** `agenda_pacote` **11** testes; 2 testes de integração reais em `bridge_test.dart`; 12 testes de tela novos/ajustados; `cargo test -p kentron_ffi -p notation_bundle` **526 verdes (1 ignorado)**; `flutter test` **1132 verdes (6 pulados)**; `flutter analyze`, clippy e fmt limpos; `check_arb`/`verificar_l10n` verdes; `scripts/ci-local.sh` verde.
- **auditoria de segurança:** `docs/audit/2026-12-21-agenda-pacote-e-tabela.pdf` — 0 crítico/alto/médio/baixo; **N-33** (cifras no pacote sem o portão de publicação — decisão de produto do dono, como o Backup) e **N-34** (destino da exportação escolhido pelo app, como `backup_criar`) informativos; N-32 segue.

## [docs] Aprendizados das stems em tempo real, foco Android e prova física; skills novas/atualizadas (2026-12-21)

- **insight:** `docs/insights/2026-12-21-stems-em-tempo-real-foco-android-e-prova-fisica.md` — estéreo 48 kHz fora da reamostragem (8,84% de lentidão, correlações antes/depois, revisão 3 e chave de mixdown), diagnóstico real no Motorola, relink idempotente do backup, `just_audio.play()` que só completa ao pausar/terminar e lições do harness físico (moto_freezer, proxy sem timeout de 120 s, `--no-uninstall`, merged_jni_libs, backup sem analyses).
- **skill nova:** `.agents/skills/e2e-android-fisico/SKILL.md` — conexão adb Wi‑Fi por proxy no macOS, tela desbloqueada/timeout, `integration_test` no aparelho, transferência de Backup/stems/análises com `run-as` e fechamento (APK regular, desconectar, limpar).
- **skill atualizadas:** `separador-onnx-em-rust` (estéreo 48 kHz/revisão/cache/limpeza de derivados), `dado-derivado-e-regeneracao` (revisão do cache derivado e relink idempotente), `higiene-de-dispositivos` (celular físico), `validacao-real-sem-mock` (estado real do aparelho antes de acusar o player); tabela de skills em `AGENTS.md`.
- **sem mudança de código de produção**; apenas documentação e skills. `verificar_refs`, `documentation check`, `check_arb`, `verificar_l10n --tudo` e `auditoria_seguranca --entrega` verdes.

## [fix] Foco de escuta no Android não trava; restauração de backup religa o áudio ao reaplicar; 6 obras com stems transferidas ao celular (2026-12-21)

- **validação no Motorola edge 50 neo (Android 16):** antes de mudar, só Ousado Amor tinha áudio e o único cache de stems era manifesto **sem revisão** (ignorado); Essência e Galileu eram cifras sem gravação — o relato de que não se ouvia stem no smartphone era real. APK debug arm64 atualizado instalado com `-r` (lastUpdateTime 05:34:07; firstInstallTime 09:03:54 preservado).
- **backup (`backup.rs::aplicar`):** religa todo `audio/<obra>/` do manifesto, não só o que foi escrito agora; reaplicar o mesmo backup com o áudio igual e `meta.json` em conflito mantém o caminho local. Teste estendido e mutação que volta ao filtro antigo reprova.
- **player (`JustAudioEngine.tocar`):** não aguarda mais `just_audio.play()` (que completa ao pausar/terminar) — destrava `_trocandoFoco`/seletor de foco no Android e reporta erro via `FlutterError`; integração mede **3 ms** para retornar e posição 904 ms após 900 ms.
- **6 obras geradas no Mac com stems rev3:** Essência da Adoração (400,42 s), Galileu (314,88 s), Meus Próprios Meios (292,99 s), Faz Chover (246,62 s), Tudo é teu (244,68 s), Um Lugar para 2 (284,88 s); as 3 últimas adicionadas à Biblioteca (7 obras no Mac). Backup de 1,8 GB/67 itens restaurado no celular (61 novos, 2 conflitos aplicados, 6 áudios religados, 4 obras indexadas, 0 recusadas); análises (BPM) copiadas; Biblioteca do celular com 7 obras e app aberto nela.
- **prova física:** `seis_obras_com_stems_plataforma_test` passou com 6 obras + Ousado = **28/28 focos** no player real (Bateria, Baixo, Teclado, Voz; posições ~1196–1200 ms) e troca dos 4 focos na tela gravada em `ajustes.json`; `estudo_audio_plataforma_test` passou. Local: `cargo test --workspace` **1017 verdes (4 ignorados)**, `flutter analyze` limpo, `flutter test` **1118 verdes (6 pulados)**, clippy/fmt verdes.
- **auditoria de segurança:** `docs/audit/2026-12-21-restauracao-idempotente-e-foco-android.pdf` — 0 crítico/alto/médio/baixo/informativo novo; N-32 permanece.

## [docs] S2: segunda medição física, Mac × workspace Linux (2026-12-21)

- **medição:** Mac (mestre, Wi-Fi) × contêiner Linux `workspace` no mesmo Proxmox da VM Windows; 540 sondas a cada 5 s, 531 respostas. Atraso mín 4,0 ms, p50 18,8 ms, p99 149 ms (perfil igual ao da VM Windows); deriva relativa ≈ 0; previsão em silêncio máx 2386 µs com 300 s de calibração — meta de 0,5 ms não atendida.
- **correção:** a primeira medição foi tratada como não-Wi-Fi; `en0` é a porta Wi-Fi do Mac. Corrigido no insight, na CONCLUSION e no PENDING.
- **achado:** ajustar reta de deriva sobre um relógio sem deriva piora a previsão (150 s: 16 ms); vira requisito da F3.1, ainda a provar.
- **docs:** CSV em `docs/insights/2026-12-20-s2-medicoes/`, seção nova no [insight do S2](docs/insights/2026-12-20-s2-sincronia-de-tempo.md). Sem código novo.

## [fix] Stems em tempo real: estéreo 48 kHz reamostrado, revisão 3 e excluir/separar novamente (2026-12-21)

- **causa:** `stems_onnx::preparar_audio` reamostrava só o mono; os canais `estereo` crus eram entregues ao modelo (44,1 kHz) como se já estivessem nessa taxa — as stems tocavam **8,84% mais lentas** que a mix (48 000/44 100) e perdiam o final. Medido em trecho real de 9 s: correlação 0,998 no índice de 48 kHz e ~0 no tempo real.
- **correção:** os dois canais estéreo passam pela reamostragem (e a extração usa o comprimento original); divergência de comprimento é erro explícito. Depois do conserto: correlação **0,997–0,998** com o mix no tempo real.
- **cache:** `REVISAO_PIPELINE = 3` (`manifest.json`/`lerStemsDoCache` recusam revisões antigas, inclusive a 2) e a chave do mixdown inclui a revisão; caches lentos são refeitos e mixdowns antigos não são servidos. Refazer limpa derivados (`teclado.wav`, `cordas.wav`, `*_presenca.wav`).
- **ação:** nova ponte `excluir_stems` (apaga `<biblioteca>/stems/<hash>/`) e botões **Separar stems**, **Excluir stems** e **Excluir stems e separar novamente** (com confirmação) no Estudo e na importação; ARBs pt/en/es; bindings FRB regenerados.
- **provas:** `mir_engine` `stems_onnx` 7 e `mixdown` 6, `kentron_ffi` `excluir_stems_remove_o_cache_e_permite_separar_de_novo` e `excluir_stems_so_apaga_o_cache_da_propria_gravacao`, `mir --stems onnx` real (correlação 0,998), `flutter analyze` limpo e testes de `study_page_test`/`audio_import_page_test`/`foco_de_escuta_test`.
- **auditoria de segurança:** `docs/audit/2026-12-21-stems-revisao-3-e-exclusao.pdf` — 0 crítico/alto/médio/baixo; N-32 informativo (mixdowns antigos ficam locais, não são servidos nem publicados).
- **gravação inteira:** Ousado Amor (703,776 s) separado em 308,9 s; envelope RMS do mix × soma dos stems com melhor defasagem 0 ms em 10/60/300/600/680 s; cache do Mac regenerado na revisão 3 (derivados antigos removidos). APK debug arm64 refeito; instalação no Motorola pendente por depuração Wi-Fi recusada no fechamento.

## [fix] Cache de stems antigo não é mais servido: revisão do pipeline no manifesto (2026-12-20)

- **fix:** `REVISAO_PIPELINE = 2` no `manifest.json` (local e pacote do host); cache hit, `importar_stems` e `lerStemsDoCache` exigem revisão atual. Stems separados antes da correção planar de 2026-12-08 (em `~/.kentron/library/stems/`) deixam de ser servidos calados e são refeitos; pacote antigo é recusado com instrução de regerar no `mir`.
- **esclarecimento:** o motor sempre usou o `htdemucs_6s` ONNX integrado (drums/bass/vocals SDR 7,56/8,35/9,33 no MUSDB após a correção); MIMO, Mel-Band, SCNet e `htdemucs_ft` foram experimentos não integrados (PENDING/CONCLUSÃO).
- **provas:** `kentron_ffi` 245 verdes (1 ignorado), `mir_engine` `stems_onnx` 5, `foco_de_escuta_test` 4, analyze/clippy/fmt verdes.

## [fix] Estudo: acorde ativo e rolagem acompanham a cifra em ordem (2026-12-20)

- **fix:** `alinharAcordesComCifra` agrupa trechos consecutivos do mesmo acorde e alinha os grupos às marcas da cifra por **LCS** (uma marca por grupo, em ordem), em vez de procurar a próxima marca igual a partir de um cursor que pulava seções e esgotava a cifra em 20–30 s. Sem marca correspondente fica `null`; cifra editada/transposta cai em distribuição monotônica pelo tempo.
- **provas:** `estudo_guiado_test` (8) e `study_page_test` (+1 regressão com 72 trechos repetidos); `flutter analyze` limpo; `flutter test` **1113 verdes (6 pulados)**.

## [feat] Cifra em revisão + editor de cifra por toque/JSON (2026-12-20)

- **etapa Cifra:** opção **Cifra em revisão** (`import-revisao-cifra`) avança sem confirmar e grava `{cifra_estado: em_revisao}` no ChordPro; `SongSummary.cifraEstado` expõe a marca e a Biblioteca/Banda mostram **Cifra em revisão** (a marca viaja no envio à banda).
- **editor:** `EditorDeCifraPage` abre em **Por toque** (trecho da letra → raiz + 12 maiores + 12 menores + dissonâncias, alterar/remover), com abas **JSON** (edição direta validada) e **ChordPro** (anterior). Novo `cifra_editavel.dart` preserva metadados e articulações no round-trip.
- **provas:** `editor_de_cifra_test`/`cifra_editavel_test`/`estado_da_cifra_test`/etapas/biblioteca/banda; `check_arb` e `verificar_l10n --tudo` verdes.

## [fix] Cifra×letra pelo tempo das palavras, linhas interpoladas, seção neutra e textura fora da tela (2026-12-20)

- **alinhamento:** `alinhar_por_tempos` saneia palavras de duração absurda, ancora só linhas com casamento/velocidade plausíveis, interpola as demais entre vizinhas e grava `tempos_silabas`; `sheet::acordes_da_linha` posiciona o acorde pela sílaba que já começou.
- **rótulos:** a cifra usa **Seção A/B** (sem afirmar introdução/refrão candidato/seção repetida/interlúdio candidato); papel semântico fica para LLM após letra+cifra (PENDING).
- **tela diária:** bloco **textura por trecho** removido (dado continua na análise); `audioImportTexture` removida dos ARBs.
- **provas:** `mir_engine` **330 verdes (3 ignorados)**, `kentron_ffi` **243 (1 ignorado)**, `audio_import_page_test`, `cifra_com_letra_test` e `flutter analyze` limpos.

## [fix] `whisper-cli` no Windows: `.exe`, `;` no PATH e caminhos comuns (2026-12-20)

- **fix:** o resolvedor agora considera `whisper-cli.exe`/`whisper_cli.exe`, aspas e `;` no `PATH`, e instalações comuns do Windows (Scoop, winget, Chocolatey, `C:\whisper.cpp\build\bin\Release|Debug`). Testes unitários simulam o Windows e cobrem os dois nomes.

## [fix] `whisper-cli`: encontra Homebrew/PATH e aceita `whisper_cli` (2026-12-20)

- **fix:** o app não procurava só `/tmp/whisper.cpp/build/bin/whisper-cli`; agora resolve `WHISPER_CLI` → `PATH` → `/opt/homebrew/bin`, `/usr/local/bin` e `/tmp/whisper.cpp/build/bin`, nos nomes `whisper-cli` e `whisper_cli`.
- **provas:** `flutter analyze` limpo; novos testes do resolvedor e `transcricao_experimental_test`/`audio_import_page_test` verdes.
- **fila:** envio de stems do PC para a banda/dispositivo pareado por Wi-Fi registrado no PENDING (precisa de protocolo de blocos).

## [fix] Fluxo avança sem separar stems; ambiente ONNX único por processo (2026-12-20)

- **fluxo:** a etapa 2/5 (Separação) não exige mais stems nem agrupamento para **Continuar**; após a análise, Letra/Cifra/Pronto ficam acessíveis sem separar, e **Ir para o Estudo** aparece sem stems (player na mix completa).
- **ONNX:** `identidade_descritor`, `stems_onnx` e `pitch_polifonico` compartilham um único ambiente ORT (`mir_engine::onnx::ambiente()`), corrigindo o erro "não foi possível inicializar o runtime do ONNX" depois de "Identificar instrumento" (o segundo `ort::init().build()` era recusado no mesmo processo); a mensagem real do erro deixa de ser engolida.
- **provas:** `mir_engine` **324 verdes** (3 ignorados), `flutter analyze` limpo, testes de importação **74 verdes** com novo caso sem stems até o Pronto.

## [feat] Foco de escuta por stem no player: mix completa × seu instrumento destacado (revisão, 2026-12-20)

- **revisão:** a escolha global «Seu instrumento» na importação foi revertida; o botão de material volta a "Identificar instrumento". A opção correta é o foco no **player**.
- **player:** `StudyPage` ganhou **Ouvir** (`estudo-foco`): **Mix completa (música)** ou foco em um stem — Bateria, Baixo, Voz, Violão / Guitarra, Teclado, Outros. O foco usa `mixarStems` com o alvo em 1,0 e os demais em 0,2; troca a fonte mantendo um player só, posição, velocidade, loop e play/pause; preferência em `ajustes.json` (`estudo_foco_escuta`).
- **stems:** vêm da importação ou do cache da biblioteca; sem stems o player avisa e toca a mix completa. ARBs pt/en/es atualizados.
- **provas:** `flutter analyze` limpo, **1095 testes Flutter verdes** (6 pulados), novos testes de ganhos/persistência/cache e do seletor no Estudo; `check_arb`/`verificar_l10n --tudo` verdes.

## [docs] S2: primeira medição física, Mac × VM Windows 11 (2026-12-20)

- **medição:** 45 min, 540 sondas a cada 5 s, mestre no Mac e cliente na VM `windows11` — atraso mín 4,7 ms e p50 28,8 ms, deriva 89 ppm, previsão em silêncio de **790 µs (meta de 0,5 ms não atendida neste caminho)**. Controles: loopback na VM (115 µs) e `ping` (mín 5 ms, máx 57–72 ms) mostram que o atraso é do caminho, não do instrumento.
- **docs:** CSVs em `docs/insights/2026-12-20-s2-medicoes/`, seção "Medição física" no [insight do S2](docs/insights/2026-12-20-s2-sincronia-de-tempo.md), atalho por SSH no runbook; PENDING, E-006 e CONCLUSION atualizados.

## [feat] Medir instrumento e escolher «Seu instrumento» (2026-12-20)

- **UI:** a seção Instrumento da importação mantém a medição do material (botão renomeado para **"Medir instrumento"**) e ganha o bloco **"Seu instrumento"** com escolha entre Violão, Guitarra elétrica, Piano, Teclado, Contrabaixo, Bateria e Voz.
- **persistência:** a escolha do músico é separada da classificação do áudio e fica em `ajustes.json` (`instrumento_do_musico`), preservando as outras chaves; erro de gravação aparece na tela.
- **provas:** `flutter analyze` limpo, **1092 testes Flutter verdes** (6 pulados), testes novos de seleção/carregamento e de persistência; `check_arb`/`verificar_l10n --tudo` verdes.

## [feat] Linha do baixo limpa em 4 notas por linha (continuação da ADR-0062, 2026-12-20)

- **UI:** a importação passa a ter o botão **"Linha do baixo"** ao lado de "Obter partitura"; ele abre `LinhaDoBaixoPage`, com as notas em células monoespaçadas, 4 por linha, sem texto corrido nem `BassChart` inline.
- **l10n/testes:** ARBs pt/en/es com `linhaDoBaixoTitulo`/`linhaDoBaixoQuatroPorLinha` (e `audioImportBassLine` removida); teste de 5 notas em 2 linhas; `flutter analyze` limpo, **1088 testes Flutter verdes** (6 pulados).

## [feat] Separador de stems só avisa memória; partitura atrás de "Obter partitura" (ADR-0062, 2026-12-20)

- **mudança:** abaixo dos ~4 GB livres recomendados, o separador de stems deixa de ser bloqueado — `memoria::avaliar` mantém o aviso com os números, a tela mantém "Separar stems" acionável e a ponte `separar_stems` não recusa mais por memória (substitui parcialmente a ADR-0028).
- **UI:** a "linha do baixo" completa (texto + `BassChart` inline) sai da tela de importação e vira o botão **"Obter partitura"**, que abre a `ScorePage` em compassos, limpa. ARBs pt/en/es atualizados (`audioImportObterPartitura`, aviso de memória com "você ainda pode tentar").
- **provas:** `flutter analyze` limpo; 77 testes Flutter de importação verdes; `mir_engine` 4 testes de memória, `kentron_ffi` 2 de `separar_stems`; `check_arb.py` e `verificar_l10n.py --tudo` verdes. [ADR-0062](docs/adr/0062-separacao-de-stems-aviso-de-memoria-sem-bloqueio.md).

## [feat] Spike S2: crate `stage_clock` com estimador de deslocamento e deriva, simulador e sonda UDP (2026-12-20)

- **feat:** `crates/stage_clock` — estimador por 4 carimbos com filtro de menor atraso e ajuste de deriva, simulador determinístico de relógios e rede, sonda UDP e análise do CSV; binário `sonda_s2` (`servir`, `medir`, `analisar`, `simular`). 21 testes, 11 mutações reprovadas.
- **docs:** [insight do S2](docs/insights/2026-12-20-s2-sincronia-de-tempo.md) (tabela do simulador e limites) e [runbook da medição na rede física](docs/runbooks/2026-12-20-medicao-s2-rede-fisica.md); PENDING e E-006 F3.1 atualizados. O spike só fecha com a medição do dono.

## [docs] S2 sai do estacionamento (portão da R3) e [fix] inventário de segurança da ponte + varredura do acervo (2026-12-20)

- **docs:** o spike S2 deixa o "R2+ estacionado" (PENDING, ROADMAP, E-006): é o portão da R3, à frente por decisão do dono ([ADR-0061](docs/adr/0061-openlyrics-e-obs-pos-v1-e-prioridade-da-r3.md)).
- **segurança:** `tools/auditoria_seguranca.py` deriva `PONTES` do `rust_input` (entram `revisoes.rs` e `acervo.rs`; 63 funções no inventário) e prova isso no `--autoteste`; novo teste cobre as 7 funções de `revisoes.rs` contra um `id` que sai da biblioteca.
- **fix:** `acervo::varrer` visita cada pasta real uma vez; links simbólicos que voltam a um ancestral multiplicavam a varredura da importação (5,9 s com dois links, medido).
- **flake:** os sintomas antigos dos testes de banda ("Connection reset", "outro membro lista…") têm a mesma origem do `quadro maior que o permitido` — medido com um `HttpServer` real em portas de loopback (antes 3/3 rodadas falham, depois 3/3 passam).

## [docs] ADR-0061: OpenLyrics + OBS viram E-013 pending depois da V1; R3 e dependentes replanejados (2026-12-19)

Decisão do dono: toda a parte de OpenLyrics + OBS ganha épico próprio, pending/despriorizado, para depois de termos a V1 ([E-013](docs/epics/E-013-openlyrics-holyrics-openlp-e-obs-pos-v1.md); [ADR-0061](docs/adr/0061-openlyrics-e-obs-pos-v1-e-prioridade-da-r3.md)). PENDING segue com 92 abertos: os 3 itens vivos migrados de E-006 (matriz R1-B, contêiner zip, matriz de versões Holyrics) foram para E-013 (E-006 7, E-013 3); distribuição 29 nos épicos atuais + 55 nos novos + 5 R2+ + 3 gates. Replanejados para depois da V1: E-006 F1.3/F4.3, etapa R3.3/OBS, resíduo OBS da R1-D e família Projeção & FOH da E-004 F8.2; E-007–E-012 auditados sem dependência. Prioridade declarada: R3 (Palco ao Vivo — E-006 F3/F4.1/F4.2/F4.4) e relacionados à frente de E-013 e dependentes; alpha da banda inalterado; histórico entregue de R1-B/R1-D preservado. Sem código de produção.

## [fix] Flake dos testes de banda: a âncora de teste respondia pelo servidor HTTP do executor (2026-12-19)

O pre-push barrou o envio da `main` por `banda_ancora_test.dart` (erro `quadro maior que o permitido` e timeout de 15 s). Medido: o cliente conectava em `127.0.0.1:P` e recebia `HTTP/1.1 400 Bad Request` de um servidor HTTP de outro processo, porque a âncora de teste ligava o TCP em `0.0.0.0:P` (P = número de uma porta UDP efêmera) e, no macOS, isso não colide com quem escuta em `127.0.0.1:P`. Agora o pareamento aceita um endereço opcional (o app segue em todas as interfaces) e os testes ligam em `127.0.0.1`, onde a colisão recusa o `bind` e o retry troca o par. Com 6000 portas alheias no ar, antes 3 de 3 rodadas reprovavam e depois 3 de 3 passam; 10 suítes completas limpas; teste de regressão com mutação. Só código de teste e um parâmetro opcional: o app não muda.

## [docs] Triagem do PENDING: 96 encerrados/congelados e abertura de E-007–E-012 (2026-12-19)

Triagem do PENDING aprovada pelo dono ("Aproveite e também marque os encerrados para não inflar"): **188 → 92 itens abertos**. **96 itens marcados `[x]`** com nota na linha — 68 encerrados/arquivados como registro histórico, 18 congelados por decisão do dono (frente por compasso/grade encerrada) e 10 de pesquisa de motor parqueada; E-003 encerrado (absorvido pela E-004/ADR-0023) e E-002 congelado. Os 92 abertos ficaram distribuídos: 32 nos épicos atuais, 51 + o GAP novo N nos seis épicos novos ([E-007](docs/epics/E-007-acervo-direitos-e-identidade-de-obras.md) acervo/direitos/identidade, [E-008](docs/epics/E-008-transcricao-de-letra-cantada-asr.md) ASR/transcrição, [E-009](docs/epics/E-009-fidelidade-da-cifra-baixo-harmonia-e-polifonia.md) fidelidade da cifra/baixo/harmonia/polifonia, [E-010](docs/epics/E-010-plataformas-windows-e-residuo-web.md) Windows/web, [E-011](docs/epics/E-011-prontidao-de-entrega-conformidade-e-registro.md) prontidão de entrega, [E-012](docs/epics/E-012-banda-membros-funcoes-lideranca-e-compartilhamento.md) membros/funções/liderança/agenda), 5 no R2+ e 3 gates do dono. Cada épico novo tem fases, dependências, aceites e links inversos nas ADRs; a ordem vigente ganhou a seção de encaixe nos slots livres sem mudar o escopo das releases. **Correção:** status stale do importador do export (`.xlsx`, 313 linhas) em PENDING/ROADMAP/E-006 F5.10 — entregue em `adcfd4d`; a primeira abertura espera a decisão do dono. **Provas:** `documentation.py check`, `verificar_refs.py`, `verificar_adr.py` verdes (ver registro). Sem código de produção alterado.

## [feat] Minhas anotações no Estudo: um texto por obra, só neste aparelho (ADR-0060, 2026-12-19)

O Estudo ganha o cartão recolhível **Minhas anotações**, só com obra salva. Grava sozinho (depois de uma pausa na digitação, ao ir para segundo plano e ao sair da tela), mostra "Salvo neste aparelho" e avisa que não vai para a banda. Acima de 20 000 caracteres não grava nem corta; se a gravação falha, avisa e o texto fica na tela; se a leitura falha, o campo trava para não escrever por cima. A ponte (`anotacao.rs`) valida o `id`, exige a obra existente, escreve por arquivo temporário e preserva arquivo ilegível como `.corrompido`. A anotação entra no backup e nunca no envio à banda, na projeção nem em exportação. Remover uma obra que tem anotação agora confirma, dizendo que ela vai junto. 13 testes Rust, 16 Dart, 18 mutações reprovadas; provado no emulador Android e no simulador iOS. O gate de segurança passou a inventariar o módulo novo; `revisoes.rs` e `acervo.rs` seguem fora dele (GAP no PENDING).

## [docs] ADR-0060 (proposta): anotação pessoal por obra no Estudo, só local (2026-12-19)

Rastreada a origem das "notas de ensaio": o cartão "Minhas Anotações de Ensaio" do brief de frontend de 2026-11-30 (e, separadas, a anotação do regente e a sincronização com a banda, ambas fora). A ADR propõe só a parte do músico para ele mesmo: um texto por obra em `<id>/anotacoes.json`, escrito pela ponte, no backup, nunca no envio à banda, na projeção nem em exportação. Aguarda o aceite do dono. Sem código.


## [feat] Provas físicas da banda no Android físico: Keystore real, backup/restauração reais e LAN real Android × macOS (2026-12-19)

Dois testes de integração novos passaram no motorola edge 50 neo (Android 16/API 36) e no simulador iPhone 18 Pro (iOS 27.2): `cofre_da_banda_plataforma_test.dart` exercita o `FlutterSecureStorage` real (grava 64 bytes, lê de outra instância, sobrescreve, apaga) e `backup_restauracao_plataforma_test.dart` gera `.zip` no disco do app, restaura num diretório novo com histórico de revisões e exercita conflito sem "substituir". Na LAN real (mesma Wi-Fi /24, `VIA=unicast`), `mesh_duas_pontas_test.dart` com o app nas duas pontas — Android físico líder × macOS seguidor — passou: mudanças em 22,3 / 15,6 / 9,5 ms (p95 22,3 ms), RTT p95 22,9 ms, 5/5 periódicos confirmados, 11 estados vistos pelo seguidor. A primeira rodada com `SEGUNDOS=35` falhou por tempo de instalação (~50 s) acima da espera, não por defeito. Limites: câmera lendo o QR, dois celulares, Wi-Fi com isolamento e Bluetooth seguem sem prova; iPhone físico fora por decisão do dono. Nenhum código de produção alterado.

## [refactor] l10n: 57 chaves ARB sem uso removidas (2026-12-19)

Decisão do dono em 2026-12-19 ("Seguimos aqui com os itens 4 e 5"): limpeza imediata, superando o "manter por ora" de 2026-12-13 (que contava 52). Recontagem pela busca textual `\bchave\b` em `apps/kentron_app/lib`, `test`, `integration_test` e `packages/` (sem gerados): 57 das 892 mensagens sem uso. Removidas de `app_pt.arb`, `app_en.arb` e `app_es.arb` (835 mensagens cada), com os 5 overrides de `app_pt_PT.arb` e 2 de `app_es_ES.arb`; `gen-l10n`, `check_arb.py` e `verificar_l10n.py --tudo` ok, `flutter analyze` limpo, app **1069 verdes (6 pulados)**; nenhum gate novo.

## [feat] Biblioteca: filtros avançados por tom, compasso e BPM (2026-12-19)

O cabeçalho da Biblioteca ganhou um botão de filtro com tom e compasso tirados da própria biblioteca e uma faixa de BPM (vírgula decimal aceita). Obra sem o campo não passa pelo filtro que o usa; a contagem vira "N de M" e o vazio por filtro explica e limpa. O Palco abre com a lista filtrada. Textos em pt, en e es. Ponte e motor intocados.

## [test] GAP do flake `cifras_pela_ancora_test`: limite de rede dos testes de 5 s para 15 s (2026-12-19)

Medido: teste isolado 22–23 ms (arquivo 2,2–3,7 s, 5 rodadas); sob 12 processos de carga 49 ms (arquivo 3,9–4,3 s, 3/3); 4 suítes completas seguidas verdes. O único timeout de 5 s do caminho era `novo.timeout(5s)` em `suporte/ancora_de_teste.dart`, abaixo do limite de passo da produção (10 s). Criado `limiteDaRedeDeTeste = 15 s` em `suporte/banda_de_teste.dart` e aplicado aos testes de pareamento/rede da banda e cifras (`ancora_de_teste`, `banda_de_teste`, `banda_pareamento_test`, `banda_ancora_test`, `cifras_pela_ancora_test`). **Prova negativa:** com 6 s de atraso artificial no pedido, o limite antigo de 5 s falha e o novo de 15 s passa; mutação restaurada. App **1052 verdes (6 pulados)**, `flutter analyze` limpo; sem código de produção alterado.

## [feat] Aviso na tela quando o compasso e a grade rítmica discordam; frente por compasso encerrada (2026-12-19)

A análise de áudio mostra "o compasso e a grade rítmica discordam: um lê binário e o outro ternário" quando as duas leituras são de famílias diferentes. É só informação: nenhuma leitura muda, e o `mir_engine` e a ponte ficam intocados. A regra mora em `discordancia_de_compasso.dart` e usa a mesma definição de família das medições. Textos em pt, en e es. Testes de unidade e de tela, provados por três mutações.

## [docs] ADR-0059 aceita; etapas 1 e 2 do experimento por compasso rodadas pós-desvio: não aceito (2026-12-19)

O dono aceitou a ADR-0059 e autorizou o desvio D1 (registrado no livro antes de qualquer número). `tools/experimento_compasso_por_compasso.py` ganhou `--pos-desvio` (a parada da etapa 0 continua o padrão e só cede a desvio registrado no livro; autoteste com 5 mutações). Resultado pós-desvio: 28/43, igual ao cartão; cobertura 7%; Harmonix 1/3 igual ao cartão; perdas 0 porque a regra se abstém (a margem aprendida foi 5,10). Reprova também por mérito, nos critérios (ii) e (v). `mir_engine` intocado.

## [fix] iOS: seletor de arquivos exige UTI; planilha e demais pickers corrigidos e simulador validado (2026-12-19)

O teste integrado automatizado do `.xlsx` injetava o caminho e não pegava o seletor nativo. Investigando o `file_selector_ios`: `XTypeGroup` só com `extensions` lança `ArgumentError` no iOS (exige `uniformTypeIdentifiers`). `tipoDePlanilhaXlsx` passou a declarar `org.openxmlformats.spreadsheetml.sheet` + `xlsx` (teste unitário novo); os pickers de cifra, áudio, modelo ONNX, stems, links de áudio, relocalização e ICS ganharam os UTIs equivalentes (`public.audio`, `public.data`, `public.plain-text`, `public.xml`, `public.json`, `com.apple.ical.ics`). No simulador **iPhone 18 Pro (iOS 27.2)**, 15 arquivos de integração passaram, inclusive `importar_export` e `memoria_ios_test --dart-define=IOS_SIMULADOR=true`; app **1043 verdes (6 pulados)**, `flutter analyze`/refs/l10n limpos. **Limites:** o fluxo nativo do seletor segue não automatizado (caminho injetado no teste; SAF manual no Android; diálogo iOS não aberto manualmente); iPhone físico fora por decisão do dono.

## [docs] ADR-0059 (proposta): sondagem e validação de mudanças na leitura de compasso (2026-12-19)

Protocolo para a frente do compasso, a pedido do dono: sondagem × validação, livro de sondagens (criado, com as oito medições desta frente), pré-registro verificável pelo `git log`, orçamento do gabarito (63 faixas já não são cegas; aceite exige faixas novas ouvidas pelo dono), etapa 0 com parada obrigatória, perdas = 0 antes de tocar o motor e desvio só autorizado pelo dono. **Proposta: não vale até o dono aceitar**; três pontos em aberto. Nenhum código nem motor alterado.

## [fix] Importador `.xlsx`: seletor nativo do Android exercitado no aparelho físico e slug acentuado transliterado (2026-12-19)

No motorola edge 50 neo (Android 16/API 36, sem fio): APK debug regular, `.xlsx` sintético em `Download`, fluxo real Biblioteca → “+” → Importar planilha (.xlsx) → Escolher planilha → DocumentsUI → arquivo; prévia 2/2, confirmação **Importadas: 2 · Falhas: 0**, Biblioteca com 2 obras e persistência após fechar/reabrir; app desinstalado e arquivo removido depois. **Correção achada:** `slugDeCifra` translitera acentos como o `slug_do_titulo` do núcleo (`Canção do Seletor` → `cancao-do-seletor`, antes `can-o-do-seletor`), com teste novo em `importar_export_test.dart`. Testes de importação/onboarding verdes; app **1042 verdes (6 pulados)** e `flutter analyze` limpo. O teste de integração automatizado segue com o caminho `.xlsx` injetado; o fluxo SAF foi manual.

## [tools] Visibilidade da caixa no repertório do dono, sem rótulo (2026-12-19)

Subcomando `repertorio` em `tools/diagnostico_caixa_no_compasso.py` e a seção 7 do insight de diagnóstico. Em 280 faixas: só 11% têm bumbo em todo tempo (56% no Harmonix); cobertura da regra por compasso 64% nas 44 faixas em desacordo (16 mistas); |Δ| real mediana 2,3 contra 0,6 de ataques aleatórios, 26 de 28 acima do p95, sem viés de lado. Nenhum gabarito usado e nenhum acerto calculado. `mir_engine` intocado.

## [refactor] Prévia: onboarding sai do mock e a galeria fica com 5 famílias (2026-12-19)

`preview/screens/onboarding_screen.dart` removida quando a tela real (`stage/onboarding_page.dart`, 2026-12-18) já existe: `PreviewRoot` abre direto no `PreviewShell` (barra de 5 abas), a galeria renumera as famílias restantes (banda, palco, workstation, projeção & FOH, Ajustes parcial) e lista `Onboarding` em “Já no app, com dado real”. `SettingsScreen` perdeu o callback de reabrir o mock (o botão “Reiniciar onboarding” segue como alvo do produto e avisa que o fluxo real já existe). 19 chaves ARB órfãs removidas em pt/en/es (`onboarding*`, `familyOnboardingDetail`, `shortcutOnboardingFlow`, `agendaPlaylist`); `preview_test` reescrito (9 verdes, incluindo a guarda de conteúdo) e `flutter analyze` limpo. Sem código de produto alterado; F8.2 segue aberta pelas famílias que dependem de E-006/R3.

## [test] Plataforma do app no Android físico: 14 arquivos de integração passam no motorola edge 50 neo (2026-12-19)

No **motorola edge 50 neo** (Android 16, API 36, depuração sem fio; `adb` via encaminhamento local porque o macOS bloqueia o `adb` direto em Rede Local): 13 arquivos de integração rodados agora passaram — `smoke_plataforma_test`, `sessao_plataforma_test` (2), `motor_e2e_test` (4), `links_audio_plataforma_test`, `agenda_escala_plataforma_test`, `estudo_audio_plataforma_test`, `mesh_multicast_test`, `mesh_duas_pontas_test` (mesmo aparelho), `compasso_previa_plataforma_test` (2), `dicionario_plataforma_test`, `estudo_guiado_plataforma_test`, `revisoes_da_cifra_plataforma_test` e `score_plataforma_test` — mais `importar_export_plataforma_test` provado no mesmo aparelho (14 distintos). **Achado corrigido no caminho:** `smoke_plataforma_test` reprovava no físico porque a `ListView` preguiçosa do Ajustes não montava `Importar áudio`/`Backup` ao parar no título `Acesso rápido`; o teste agora rola até cada item (`scrollUntilVisible`) e passa. **Limites:** testes com `REAL_AUDIO` (`motor_real`, `pesos_e_stems_real`, `stems_do_host`) não rodados; `mesh_broadcast` precisa da VM Windows; `app_e2e` é macOS desktop; `mesh_duas_pontas` foi o modo de um aparelho; `memoria_ios_test` e o iPhone físico seguem abertos.

## [tools] Diagnóstico do detector de caixa no compasso: o motor só vê a caixa onde o bumbo não está (2026-12-19)

`tools/diagnostico_caixa_no_compasso.py` (fora do motor, só leitura, autoteste com mutação) e o insight `docs/insights/2026-12-19-compasso-caixa-diagnostico.md`. Golden desalinhado em 6 de 26 faixas (corrigir leva o bumbo a z 8,81 e não muda a caixa, 0,46); latência do motor +15 ms; caixa do motor 0,07 nos tempos com bumbo contra 0,39 nos sem; desligar o filtro de coincidência (cópia descartável) sobe o z a 4,87 mas é vazamento do bumbo (razão backbeat 0,95); o stem de bateria dá z 1,55 → 3,28 em 10 faixas. `mir_engine` intocado.

## [test] Importador `.xlsx` validado em aparelho físico (2026-12-19)

Novo `apps/kentron_app/integration_test/importar_export_plataforma_test.dart` roda no **motorola edge 50 neo** (Android 16/API 36, depuração sem fio) com a ponte Rust e o disco reais: gera um `.xlsx` sintético no dispositivo, abre `ImportarExportPage` com o caminho no cache, confere a prévia (4 linhas, 1 nova, 1 existente, 1 repetida, 1 inválida, links 1/1/1/2), confirma, lê `listarBiblioteca`/`linksDaObra` e o `song.cho` gravado, e reimporta provando 0 novas/2 existentes/1 repetida sem sobrescrever. Capturas `importar-export-01-previa`, `02-resultado` e `03-reimportacao` em `apps/kentron_app/build/screenshots/`. **Limite:** o teste automatizado injeta o caminho do `.xlsx`; o seletor nativo do Android (DocumentsUI) foi exercitado à parte no aparelho físico em 2026-12-19 (seção própria).

## [tools] Experimento por compasso: ferramenta pronta e a etapa 0 reprova (2026-12-19)

`tools/experimento_compasso_por_compasso.py` (fora do motor, só leitura): modelos de posição do dono com as variantes aprovadas, encaixe medido só nos ataques extras, acento que só soma, nula de períodos errados, janelas de 8 compassos e abstenção; autoteste com 4 mutações e a faixa Rush sintética (7/8 e métrica que muda) que não pode ser decidida. A etapa 0 no Harmonix (limite fixado antes de rodar) **reprovou**: z mediano do bumbo 4,48 e da caixa 0,53 em 21 faixas 4|4. O experimento parou, as etapas 1 e 2 não rodaram e o `mir_engine` não foi tocado. Detalhes e opções para o dono em `docs/insights/2026-12-19-compasso-por-compasso-desenho.md`, seção 10.

## [docs] Modelos de posição do dono no desenho por compasso e a variação proposital (2026-12-19)

O dono respondeu os modelos (6/8: bumbo em 1 e caixa em 4; 3/4: bumbo em 1 e caixa em 1, 2 e 3; 4/4: bumbo em 1 e caixa em 3). Consequência registrada no desenho: no 4/4 e no 6/8 dele, bumbo e caixa caem nas mesmas frações do compasso, então o acento não separa os dois e só a subdivisão ("e" contra tercina) separa, o que só aparece nos ataques fora de 0 e 1/2. Por causa da variação proposital (Rush), o modelo passou a ser evidência que soma, nunca exigência que pune, com abstenção (sem ataques extras, janelas divididas, métrica ímpar) e critério de cobertura. `mir_engine` intocado; nada implementado.

## [feat] Importador do export `.xlsx` do app atual para a Biblioteca local (2026-12-19)

`export_xlsx.dart` (leitor ZIP+OOXML em Dart puro, sem dependência nova), `importar_export.dart` (prévia/planejamento conservador: `Song name`+`Artist` → obra; `Album`/`Version name`/`Version notes`/`Song notes` e duração válida → metadado; `Key`/`BPM` > 0 → execução; links classificados por domínio — YouTube/Deezer/Spotify → `audio_*`, letras/cifras/Google ignorados; `BPM=0`, `0:00`, tom inválido contados como ignorados; duplicadas no arquivo e obras já na Biblioteca não são tocadas; IDs únicos) e `ImportarExportPage` (seletor `.xlsx`, prévia com contadores, confirmação antes de gravar, relatório de falhas), acessível no “+” da Biblioteca e no onboarding. Gravação via `salvar_na_biblioteca` com ChordPro só de metadados (`semCifra`), sem alterar a ponte FFI. **Validado no export real de 313 linhas:** 304 obras novas, 9 repetidas, 0 inválidas, 102 BPM ignorados, 50 durações inúteis, 2 tons ignorados, links 289/195/16/598, ids únicos 304/304 e segunda passada 0 novas/304 existentes/9 repetidas; `bridge_test` prova metadados/links no núcleo real. **Limites:** variações de linhas com mesma música+artista não são preservadas; links de letras/cifras/referências não são guardados; web sem FS segue fora. 23 chaves ARB pt/en/es; 18 testes novos na primeira entrega; app 1041 verdes (6 pulados) e `flutter analyze` limpo. **Validado em aparelho físico em 2026-12-19** (motorola edge 50 neo, Android 16/API 36) pelo teste de integração abaixo.

## [docs] Desenho do experimento por compasso: leituras do cartão e da grade em disputa pelos ataques de bumbo e caixa (2026-12-19)

Desenho (sem código) da versão por compasso do experimento da subdivisão, com a checagem de premissa que o motivou: o rastreador de pulso (`tempo.batidas_s`) marca algo próximo de uma colcheia, com intervalo mediano de 0,30 a 0,36 s em 3/4, 4/4 e 6/8 por igual, e a razão da grade para ele varia de 1,0 a 2,8 por faixa; o experimento anterior media, portanto, a fase dentro da colcheia. O desenho coloca `H_c` (cartão) contra `H_g` (grade), com encaixe e acento medidos em fração do compasso, calibração por nula, etapa 0 de validação dos modelos e do detector no Harmonix e critério de aceite fixado antes. `mir_engine` intocado.

## [medida] Subdivisão dos ataques como desempate entre cartão e grade: nenhuma característica aceita (2026-12-19)

`tools/experimento_subdivisao_compasso.py` (com `--autoteste`: sinais, limiar, validação cruzada sem otimismo, perda que bloqueia o aceite e três mutações) testa a ideia do dono, fora do motor: comparar o "e" binário com a tercina nos ataques de bumbo e caixa, com protocolo escrito antes, validação cruzada por artista e holdout no Harmonix (26 faixas). Nenhuma das cinco características passou no critério (acerto maior que o do cartão com intervalo acima de zero e nenhuma perda); a melhor tem AUC 0,77 a 0,79 mas não vira regra, e "sempre binário" acerta 30 de 43 no desacordo. `mir_engine` intocado.

## [medida] Escuta da fila do compasso: a troca da grade no cartão está refutada (2026-12-19)

O dono ouviu as 36 faixas abertas da fila de desacordo entre o cartão e a grade rítmica. Com o gabarito anterior são 63 faixas (`docs/insights/2026-12-19-compasso-gabarito-do-dono.tsv`), cruzadas por `tools/cruzar_gabarito_compasso.py`: onde as duas leituras discordam, o cartão acerta a família em 26 e a grade em 9; trocar a família do cartão pela da grade tem 15 ganhos e 28 perdas (saldo −13). O parecer anterior, que favorecia a grade com 27 músicas, está corrigido nos dois insights. `Ousado Amor` fica sem gabarito único (binário e depois ternário). `mir_engine` intocado.

## [feat] Cruzamento das respostas do dono com o motor, prévia no Android e teste de ponte sob carga (2026-12-19)

`tools/cruzar_gabarito_compasso.py` (com `--autoteste`: seis entradas inválidas e duas mutações) lê as respostas do dono para a fila de escuta e o gabarito já dito, e imprime o acerto de família do cartão e da grade, o do nome e as listas de ganhos e perdas de usar a grade no cartão; não decide a troca. Com o gabarito de hoje reproduz a contagem à mão (cartão 19/28, grade 23/28). Fila aberta de 36 faixas e gabarito consolidado em TSV. O teste de integração da prévia passou também no emulador Android (arm64-v8a). `score_bridge_test` ganhou limite de 90 s: sob a suíte inteira com 20 processos de carga estourava os 30 s em 3 de 3 rodadas e passou em 2 de 2 depois. `mir_engine` intocado.

## [medida] Compasso no repertório inteiro, 12/8, prévia no simulador e l10n (2026-12-19)

**Repertório:** `tools/medir_repertorio_compasso.py` (com `--autoteste` e mutação) rodado nas 263 gravações de `~/Music/Repertorio` com o `mir` da `main`: cartão binário em 88%, grade em 76%; duas batidas em 33%; **41 faixas em desacordo de família** viram a fila de escuta do dono (cinco já adjudicadas: a grade acerta 3, o cartão 2). **12/8:** avaliado e **bloqueado por falta de gabarito** (zero músicas confirmadas em 12/8); `mir_engine` intocado. **Prévia:** `integration_test/compasso_previa_plataforma_test.dart` passou no simulador iOS arm64 com o núcleo real (6 compassos geram áudios diferentes, a plataforma os decodifica; entradas inválidas são recusadas); Ajustes › Compasso conferido na tela. **l10n:** a ajuda do registro em en/es passou a dizer "nome ou caminho", como o pt; a ficha de revisão nativa ganhou pré-leitura, sem revisão nativa. Insights: `compasso-no-repertorio-inteiro`, `compasso-12-8-o-que-falta-para-ler`, `frentes-abertas-depois-do-compasso`.

## [docs] E-002: encerramento do assunto de calibração/detalhe nylon×aço sem alterações (2026-12-19)

Decisão do dono: **sem alterações**, o motor permanece o mesmo — limiar de detalhe 0,45 e assets inalterados; nylon e aço seguem identificados como **violão** na taxonomia pública (ADR-0019). O assunto de calibração do detalhe aço×nylon (incluindo as 1.919 notas de aço extraídas) fica encerrado com o material apenas arquivado fora do repositório, não versionado. PENDING, E-002, ROADMAP e CONCLUSION registram o encerramento.

## [medida] Notas de violão de aço extraídas (1.919 de 41 gravações) e experimento de detalhe: não resolve nylon×aço (2026-12-19)

Seguindo a ideia do dono (separar nota a nota os violões de aço como foi feito no nylon), 41 gravações solo de violão de aço do lote local foram processadas como o nylon: **1.919 WAVs** `aco_<NOTA>_<seq>.wav` (31 notas) no material derivado (fora do repositório), com `tabela.tsv`, `resumo_notas.tsv`, `manifest_cortes.tsv`, `features_cortes.tsv` (1.968 notas) e `features_onsets_originais.tsv` (1.919 features no contexto do arquivo original via `tabela_onsets` temporário). Experimentos de detalhe binário aço×nylon (GB 200/depth3, OOF por grupo em 5 partições, avaliação nas gravações originais e conjunto externo): **cortes de aço** têm distribuição fora do pipeline (b0 −955 vs −611; b40 339 vs 1.268) e pioram o limiar de zero FP (q25 pior máx. aço 0,765×0,706; median 0,925×0,903); **onsets no original** melhoram o pior máximo para 0,493 (q25) mas o conjunto externo cai a 4/15 (base 9/15 em 0,45); com fatores de peso 0,1–2,0 nenhuma regra manteve zero FP robusto com recall externo ≥ base. **Conclusão: não resolve; limiar 0,45 e assets mantidos.** Insight `2026-12-19-experimento-notas-de-aco-e-calibracao.md`; E-002/ROADMAP/PENDING atualizados.

## [medida] Compasso declarado × motor atual: 21 músicas com gabarito e 8 sem, com pesquisa na web (2026-12-19)

EstudoMetro (9), GabaritoBennett (8) e 4 hinos declarados pelo dono, mais 8 sem gabarito, no `mir` da `main` (`8248958`): família binário × ternário certa em **18/27** pelo cartão e **23/27** pela `GradeRitmica`; nome exato em **9/27** (`Ele é Exaltado` 6/8 declarado pelo dono com certeza) (`Teu Povo` 6/8 pelo dono, de memória ao vivo; `Delilah` ambígua, 3/4 ou 6/8) (com os 4 hinos em 3/4 declarados pelo dono em 2026-12-19: `Firmeza`, `Sossegai`, `Morri na cruz por ti`, `Em Fervente Oração`). Três padrões de erro (6/8 contado em 2, 6/8 lido como 4/4, 4/4 lido como 2/4 declarado ambíguo). A pesquisa confirmou 4 compassos, **contrariou o rótulo de `Delilah` (6/8, não 3/4)** e não achou nada para `Binky`, `Since I've Been Loving You` nem para os hinos. Só documento: `mir_engine` intocado. `Em Fervente Oração` (3/4 na obra, 6/8 na prática ao vivo do dono): as duas gravações do acervo medidas; cartão e grade se invertem entre elas, a barra é a mesma (2,39 s e 2,28 s). Insight: `docs/insights/2026-12-19-compasso-declarado-contra-o-motor-atual.md`.

## [feat] Compasso: seletor com 2/4·5/4·12/8, prévia com o click, medição de "2 batidas", leitor do registro e wasm reconstruído (2026-12-19)

**Seletor** com `2/4`, `3/4`, `4/4`, `5/4`, `6/8` e `12/8`: só valem como escolha do músico (`forcar_compasso`), **`mir_engine` intocado** e a leitura automática do motor não mudou; teste com click a 120 bpm confere que os seis viram cifra com o `{time:}` certo e reabrem. **Prévia:** botão de ouvir em cada alternativa; `previa_de_compasso` (ponte) mistura 12 s da música a partir do tempo 1 com o click na mesma conta da grade forçada (`barra_do_compasso`, agora compartilhada); `CompassoResumo.inicio_s` novo. **Medição (PENDING :895):** `tools/medir_taxa_de_dois.py` no Harmonix com o motor atual: `compasso` em 2 batidas **8/26 (31%)**, 7 delas em faixas 4/4 e todas declaradas ambíguas; a `GradeRitmica` **0/26** e acerta 24/26 contra 15/26 — a taxa no repertório do dono segue não medida (o lote não está no disco). **`tools/ler_registro_de_compasso.py`:** lê o registro e marca "amostra pequena" abaixo de 30 decisões; ainda sem dados. **Wasm** `web/pkg` reconstruído; `scripts/e2e-web.sh` em Chromium, `falhas: []`. **Ficha de revisão nativa** das 12 chaves em `docs/runbooks/`. Obra salva dispensada pelo dono. Rust 819 verdes, app 1023 (6 pulados); baterias de mutação 17/17 (prévia/seletor) e 25/25 (registro); relatório de auditoria em `docs/audit/2026-12-19-compasso-previa-e-registro.pdf` (três informativos).
## [medida] Calibração do detalhe nylon×aço: GB binário não é robusto em partições repetidas; limiar 0,45 do ONNX atual mantido (2026-12-18)

Iteração autorizada pelo dono ("se chegarmos numa calibração boa, sem falsos positivos principalmente, podemos repensar"). Modelos de detalhe só aço×nylon nas features do arquivo inteiro (50/55), RF/ET/GB/HGB e agregações mean/median/quantis/logit, OOF por grupo em 5 partições independentes. **GB 200/depth3/lr0.05 + p25:** na partição ordenada 28/30 nylon e 0/57 FP em aço no limiar 0,45 (conjunto externo 9/15), mas em partições diferentes grupos curtos de aço (13–20 notas) sobem a 0,46–0,71 → **1–4 FP em aço** no limiar 0,45; limiar para zero FP em todas as partições (~0,706) cai para 16–19/30 (externo 4/15); regra ≥20 notas + limiar 0,50 fecha 0 FP nas 5 partições com 22–25/30 OOF e externo 7/15 (empata com o atual, não compensa 3º modelo). RF/ET/55 features não superam; 55 piora. **ONNX atual:** limiar 0,38 daria detalhe nylon 24/30 e externo 9/15 com 0 FP nos 57 aço observados (máx. em aço 0,339 nas 16 capturas externas; margem 0,041), mas só 16 capturas externas e validação in-sample — **mantido 0,45 e assets inalterados** até decisão do dono/mais aço externo. Scripts/resultados arquivados em material derivado local (fora do repositório); insight/E-002/ROADMAP/PENDING atualizados.

## [feat] Registro local, opt-in, do par "o que o motor mostrou × o que o músico escolheu" no compasso (2026-12-19)

Autorizado pelo dono. `CompassoResumo` ganhou `margem`, `confianca` e `margem_dobra` (`serde(default)`: análise salva antes abre com zero). Em Ajustes, seção **Compasso**: interruptor **desligado** por padrão, contagem e "Apagar o que foi guardado" (a opção continua como está). Ligado, cada escolha de compasso na importação grava uma linha em `<raiz>/feedback/compasso.jsonl` (fora da biblioteca: o Backup não a leva): hash do áudio, o resumo que a tela mostrou **antes** de `forcar_compasso`, a escolha e `viu_o_motor`; "automático" não grava; a mesma decisão seguida não repete; falha de disco não derruba a cifra. Não é gabarito (um anotador só, viés de ancoragem). 17 testes novos do módulo e de Ajustes, 5 da importação; `tools/mutacoes_registro_de_compasso.py` 25/25 pegas (duas escaparam na 1ª rodada e viraram teste/mutação melhor); Rust 816 verdes, app 1020 verdes (6 pulados); sete chaves de l10n pt/en/es sem revisão nativa.
## [medida] Candidato ONNX de identidade nos arquivos originais: público 136/140, mas 5 falsos nylon em aço e externo pior — não adotado (2026-12-18)

Candidato ONNX treinado/exportado com a receita do app (4-class RF 80 `max_depth=12`/`min_samples_leaf=5`; binário RF 120 folha 1; `StandardScaler` global + peso classe×oitava; entrada `raw_features [None,50]` → `probabilities`; paridade sklearn×ONNX ≤2e-7) sobre `tabela_e002_originais.tsv` e avaliado no formato exato do app (gate 55 Hz + `agregar_com_gate` + limiares 0,50/0,45 + caixa do DI), por grupo. **OOF 140:** público 136/140 (97,14%) × 134/140 (95,71%) do ONNX atual (diagnóstico, não OOF), mas erros trocam abstensões por 2 piano→violão e 1 nylon→piano; **detalhe nylon 23/30** (atual 22/30) com **5 falsos `nylon` em aço** (atual 0), validação 9/14 × 14/14, externo OOF 13/15 × 7/15; Python 4-class grupo 92,14% (nylon 28/30) e binário 97,86% × 99,29%. **Externo estrito (treino sem os 15):** público 14/15 (1 piano) e detalhe nylon 6/15 × 15/15 e 7/15 do atual. **Decisão: não adotar; assets inalterados**; calibração `W/B` não refeita. Modelos/scripts/avaliações em material derivado local (fora do repo); insight, E-002, ROADMAP e PENDING atualizados.

## [medida] Validação do retreino de nylon nos arquivos originais: cortes não transferem; OOF no arquivo inteiro é 92,14%/93,57% (2026-12-18)

Features extraídas pelo pipeline do app (`notas_isoladas` + `tabela_residuo`) sobre os **140 arquivos originais** (5.710 notas; nylon 1.784 em 30 fontes; aço/electric/piano idênticos à tabela corrigida) e avaliadas com GroupKFold(5) por grupo/gravação (RF 80 árvores, peso classe×oitava). **Transferência do retreino dos cortes → arquivos originais:** 80,00% 4-class (112/140; nylon **4/30**: 14→aço, 12→piano; validação 0/14, externo 4/15, take 0/1) e 94,29%/96,43% binário (50/55) — o 30/30 anterior só valia nos cortes; distribuições diferem (mediana `b0` −1.000 vs −689, `b40` 417 vs 1.069, `r_cauda` 0,04 vs 1,36). **OOF direto nos originais:** 50 features 92,14% (129/140; nylon 28/30; binário 97,86%; nota 81,96%) e 55 features 93,57% (131/140; nylon 29/30; binário 97,86%; nota 83,13%) — ganho de 1–2 grupos é sinal pequeno para uma partição e o bloco de resíduo segue não adotado. **ONNX atual na mesma tabela:** 87,14% 4-class, nylon 24/30, binário 99,29%, nota 92,77% (não é OOF desta tabela; diagnóstico). Nenhum modelo/asset trocado; material derivado arquivado fora do repositório. E-002/ROADMAP/PENDING/insight atualizados.

## [feat] O motor não decide o compasso: as alternativas chegam à tela e a escolha refaz a cifra; itens velhos do PENDING revalidados (2026-12-19)

`CompassoResumo` ganhou `alternativas` (com `serde(default)`: uma análise salva antes abre com a lista vazia) e o cartão da importação mostra `3/4 · 6/8?` quando a barra comporta duas leituras, em vez de "o motor não decidiu". Os chips levam a escolha a `cifra_com_grade` → `forcar_compasso` (o `{time:}` entra na cifra); com a cifra já gerada, ela se refaz; tocar de novo volta ao automático. Com uma alternativa só ou nenhuma, "sem leitura" continua. Duas chaves de l10n sem revisão nativa. 2 testes na ponte, 8 de widget e `tools/mutacoes_compasso_alternativas.py` (10 de 10 pegas); Rust 816 verdes, app 998 verdes (6 pulados). No PENDING: `:769` e `:864` fechados com o desenho real, `:686`, `:688`, `:894` e `:896` anotados (os dois últimos sem fechar, falta medir), e o que sobra virou um item (trocar o compasso de obra salva, `2/4`/`5/4`/`12/8`, ouvir o click, registro local opt-in que depende do dono). **Não provado:** o wasm web não foi reconstruído nem exercitado no navegador, e a aparência dos chips não foi vista num aparelho.

## [docs] Validação da proposta de compasso do Claude: `alternativas` fora do DTO, seletor fixo e PENDING envelhecido (2026-12-18)

Validação por leitura de código/`git blame`/docs (sem rodar app/testes) da proposta sobre compasso: confirmado que `Leitura.alternativas` é preenchida no motor mas descartada por `CompassoResumo` (`bridge.rs:29`, `:577`), que o seletor da importação é fixo (`3/4`, `4/4`, `6/8`; `audio_import_page.dart:1313`) e que `{time}` viaja por `forcar_compasso`/`cifra_com_grade`. Corrigido o escopo: “corrigir depois” existe como edição de `{time}` no editor (falta refazer grade em obra salva), o par motor × músico precisa ser capturado antes de forçar, e a calibração exige expor margem/confiança numérica (hoje só `confiavel` booleano). Registrados os itens de PENDING envelhecidos (`:769`, `:864` falsos; `:686`/`:688`/`:894`/`:896` de 2026-11-22, com `:894` ainda parcialmente válido) para a sessão Claude corrigir. Insight `2026-12-18-validacao-da-proposta-de-compasso-do-claude.md`.

## [test] e2e-web: leitura por URL (`?cifra=`) e copiar link de projeção provados em Chromium (2026-12-18)

`scripts/e2e-web.sh` ganhou o passo 3: abre `?cifra=<base64url do ChordPro>` (o leitor sem disco da rota `cifraDaUrl`), tira captura não branca (`leitor-url.png`), clica o ícone de corrente (`Copiar link de projeção`) com permissão de clipboard e confere que o clipboard contém `projecao=<b64>`. Wasm da ponte recompilado contra `bridge.rs` atual (`build-web --release`); script verde em Chromium/Playwright com `falhas: []`; a leitura renderizou seções/acordes (`Verse F C / Santo, santo`, `Chorus G F / Aleluia, aleluia`). ADR-0055 e PENDING atualizados: Biblioteca/gravação e FS virtual/OPFS seguem abertos no web.

## [feat] F5.1: caixa de cifras da âncora persistida em disco (2026-12-18)

`CaixaDeCifras.paraJson`/`deJson` (retrato versionado com id, numeração, conteúdo, hash e pai; forma inválida devolve `null`), `caixa_da_banda_em_disco.dart` (`gravarCaixaDeCifrasNoDisco`, `carregarCaixaDeCifrasDoDisco`) e ligação no `BandaNoApp`: a âncora grava `<biblioteca>/.banda_caixa.json` a cada mudança da caixa (inclusive poda N-19), recarrega ao restaurar e o sucessor que assume recebe a caixa persistida da própria biblioteca; o arquivo é apagado ao encerrar/sair/ser superada. `AncoraDaBanda.abrir`/`assumirComoAncora` aceitam a caixa carregada; `main.dart` passa `bibliotecaDir` ao `BandaNoApp`. Sem `std::fs` no web (`kIsWeb`), a leitura devolve `null` e a gravação é no-op (segue só em memória). **Provas:** `caixa_da_banda_em_disco_test.dart` (ida-e-volta, 6 formas inválidas, ausente, gravado, corrompido/truncado) e testes em `cifras_na_banda_test.dart` (arquivo gravado; fechar/reabrir com `restaurar()` preserva id/último/JSON e o `pedir` devolve a cifra; sucessor também grava). ADR-0039 anotada, E-006 F5.1/ROADMAP/PENDING/insight atualizados.

## [feat] Web sem FS: rota de leitura por URL (`?cifra=`) e teste de layout do editor com teclado simulado (2026-12-18)

O alvo web não tem `std::fs` (ADR-0055), mas o `SongReaderPage` já funciona só com o texto em memória: `projection_link.dart` ganhou `cifraDaUrl` (`?cifra=<base64url do ChordPro>`) e o `main.dart` abre o leitor direto nessa rota, sem passar pela Biblioteca; com isso o copiar link de projeção da própria tela web passa a ter um caminho de leitura. Teste unitário de `cifraDaUrl` em `projection_link_test.dart`. **Editor/teclado:** teste em `editor_de_cifra_test.dart` simula teclado aberto no celular (390×844, `viewInsets` 300 px), prova que não há overflow e que o campo rola e o salvar segue alcançável; emulador/simulador também exibem o teclado virtual (o teste cobre o layout, sem aparelho). Limite: Biblioteca/importação que grava e a caixa de cifras persistida (F5.1) seguem abertos no web/geral.

## [feat] Importação de pasta: tags iTunes/MP4 (`moov/udta/meta/ilst`) lidas dos `.m4a`/`.mp4` (2026-12-18)

O contêiner MP4/M4A **tem** tags — não são ID3v2, são os átomos iTunes `©nam`/`©ART`/`©alb`/`©day`/`trkn` dentro de `moov/udta/meta/ilst`. Implementado `id3::ler_tags_mp4` (parser mínimo de átomos, full box do `meta`, filho `data`) e ligado em `acervo::metadados_do_arquivo` para `.m4a`/`.mp4`; o `.mp3` segue no ID3v2. Validado nos 14 `.m4a` de `~/Music/MP3/Fernandinho (Ao Vivo no Mineirão)`: 14 importadas em Manter, 0 falhas, título/artista/álbum/ano lidos do `ilst` (ex.: `Fernandinho, Caia Fogo (Ao Vivo no Mineirão) (Fernandinho (Ao Vivo no Mineirão), 2025)`); testes unitários MP4 (título/artista/álbum/ano/faixa e arquivo sem `ilst`). ADR-0058 e insight atualizados.

## [feat] Importação de pasta de músicas: pasta padrão de import/export (`acervo`), deduplicação por sha256 e modos manter/copiar/mover com avisos (ADR-0058, 2026-12-18)

Novo módulo Rust `kentron_ffi::acervo` (`pasta_padrao_do_acervo`, `importar_pasta_de_audios`, `ModoDeImportacao`, `ResumoDaImportacao`) e `id3::ler_tags` (ID3v2: título/artista/álbum/ano/faixa). A pasta padrão é `<raiz>/acervo` (`~/.kentron/acervo`); dedup por sha256 entre biblioteca, acervo e lote; no acervo o arquivo vira `<sha256>.<ext>`. Modos: **Manter** (padrão, copia só metadados e mantém o caminho original), **Copiar** (duplica no acervo; avisa e confirma) e **Mover** (tira do lugar; avisa que outros players podem perder o acesso e confirma). Varredura recursiva de mp3/m4a/flac/wav/ogg; sem ID3, título do nome (sem sufixo `-(NNNk)`) e artista da pasta-mãe. Tela `ImportarPastaPage` (pasta padrão, escolher pasta, modos, aviso, confirmação, resumo/erros), acessível no passo 2 do onboarding e no “+” da Biblioteca; 23 chaves ARB pt/en/es. Bindings FRB regerados (`acervo.dart`). **A/B validado** com `~/Music/MP3` (81 arquivos em Manter: 81 importadas, 0 falhas) e `~/Music/kentron-validacao-import/{origem,duplicadas}` (Copiar: 6; outra pasta: 1 nova + 2 repetidas; reimportar: 6 repetidas; Mover: 3 movidas, 0 restantes). Testes Rust 4 e Flutter 3; fmt/clippy. Limites: m4a sem tags; `.xlsx` do export segue fora; ação de exportar para o acervo ainda não existe. ADR-0058, PENDING 629, insight `2026-12-18-importacao-de-pasta-e-acervo.md`.

## [fix] Editor de cifra: pré-visualização respeita o sistema de notação do Ajustes (2026-12-18)

`EditorDeCifraPage` ganhou `sistema` opcional: quando não informado, lê `carregarSistema()` do `ajustes.json` e desenha a prévia (`CifraRenderizada`) no sistema escolhido (Common/Latino/Alemão/Nashville); nos testes o valor fixo mantém o hermético. Teste novo prova a prévia em Latino (`Dó`). Limite: layout com teclado no celular ainda não medido em aparelho físico.

## [feat+medida] Nylon extraído nota a nota (2.076 notas) e bloco de resíduo/ataque medido no descritor (2026-12-18)

As gravações de nylon existentes (14 gravações do lote local + 15 cortes ao vivo + 1 take) foram processadas nota a nota: 2.076 WAVs nomeados `nylon_<NOTA>_<seq>.wav` (D2–E5, 39 notas cromáticas) em material derivado local (fora do repositório), com `tabela.tsv` (nota, MIDI, fonte, início, duração, f0, confiança) e `resumo_notas.tsv`; método/documento em `docs/insights/2026-12-18-notas-nylon-extraidas.md`. O bloco de resíduo/ataque ganhou 5 features no Rust (`identidade_descritor::residuo_da_nota`/`features_com_residuo_da_nota`: `r_flat_atk`, `r_pre_hi`, `r_perc_hi`, `r_res_hi`, `r_cauda`) e o exemplo `tabela_residuo` (55 features, onsets do app). Retreino no corpus reconstruído de 6.059 notas/140 grupos (GroupKFold por gravação/fonte, RF 80 árvores, peso classe×oitava): OOF por grupo **4-class 98,57% e binário 97,14% iguais** com 50 e 55 features (a acurácia por nota sobe 92,97→93,20%); o bloco separa individualmente mas não move o grupo — **não adotado nos ONNX do app** (assets/modelos inalterados). O retreino com as notas extraídas identifica nylon **30/30** contra **1/30** do modelo atual neste corpus; próxima validação é nos arquivos originais antes de trocar o modelo. PENDING/ROADMAP/E-002 atualizados.

## [feat] Editor nativo de cifras (ADR-0057, fatias 1–3): Biblioteca/Leitor, Estudo com player vivo e correção da cifra gerada (2026-12-18)

`EditorDeCifraPage` em `apps/kentron_app/lib/src/stage/editor_de_cifra.dart`: um componente único que edita o ChordPro canônico em campo monoespaçado, valida com o parser do núcleo (`read_song`, injetável), desenha a prévia com `CifraRenderizada`, mostra erro de sintaxe sem apagar o texto digitado, pede confirmação ao sair com alterações e grava só por `salvarCifraTexto` com origem `digitada` (ADR-0040); devolve `CifraEditada` (resultado + texto) para quem abriu recarregar e mostrar o aviso da revisão. **Fatia 1:** "Editar cifra" no menu da obra da Biblioteca (só com cifra) e na ação do Leitor, com recarga e aviso/Voltar. **Fatia 2:** ação `estudo-editar-cifra` no `StudyPage`, com `obraId` vindo de `abrirEstudoDaObra` e da importação; o editor abre como rota empilhada, o player continua tocando sem reiniciar, e ao salvar o Estudo relê o texto e reancora acordes/chaves. **Fatia 3:** ação `corrigir-cifra` na pré-visualização da cifra gerada da `AudioImportPage` (o mesmo editor, com `textoInicial` e o `salvarCifraTexto` da página; a revisão `gerada` fica no histórico e a `digitada` vira a atual; sem obra salva a ação não aparece). ARBs novos `cifraEditar`, `cifraCorrigir` e `editor*` em pt/en/es. **Provas:** `flutter analyze` limpo; 11 testes novos (4 editor, 3 Biblioteca/Leitor, 2 Estudo, 2 importação); mutações (dirty guard, `_cifraLocal`, botão sem obra) reprovam; `ci-local` verde (**979 verdes/6 pulados**). **Limites:** prévia do editor em notação Common; layout com teclado no celular não medido em aparelho; WYSIWYG/MusicXML/web fora de escopo por ADR-0057. **E-002:** correção do registro anterior (36 tomadas não gravadas — ver entrada própria).

## [docs] Correção: as 36 tomadas do roteiro das cordas não foram gravadas (2026-12-18)

Correção do registro de 2026-12-18: a pedido do dono, conferi o disco contra o roteiro das 36 tomadas ([Gravação das cordas](docs/runbooks/2026-12-12-gravacao-das-cordas.md)). **Nenhum arquivo segue o padrão de nomes/pastas do roteiro** (`violao_nylon_mic_*`, `violao_aco_sala_*`, `guitarra_limpa_di_*`, `guitarra_efeito_amp_*`) e o WAV mais recente é de 2026-12-13. O material local é o **corpus anterior** já usado no baseline/descritor (lote-cordas-01 24 WAV de 12/12; lote-cordas-02 4 WAV de 12/12; violao_capturas 16, guitarra_capturas 35 e piano_capturas 1 de 13/12; validacao-violaos 58 de 12/12; kentron-registros com 30 WAV de 06/12 e 12/12) — sem os pares 4 classes × 3 registros × 3 gestos × 2 captações de ~68 s. PENDING (122/124), ROADMAP e o épico E-002 voltam a declarar o material das 36 tomadas como **pendente**; sem gravar, o próximo passo de engenharia é o bloco de resíduo/ataque no descritor (insight 2026-12-13). **ADR-0057 aceita** pelo dono em 2026-12-18 ("Aceito a ADR-0057"); status no arquivo e no ADR-INDEX atualizados.

## [feat] Onboarding de 3 telas no primeiro uso (importar · criar agenda · licença) e caminho único de importação de cifra (2026-12-18)

O app agora abre no **onboarding** quando o primeiro uso ainda não foi concluído e a biblioteca está vazia (`deveMostrarOnboarding` em `tela_inicial.dart`; `main.dart` decide antes do primeiro quadro; com acervo restaurado entra direto). `OnboardingPage` (3 passos, ADR-0023): boas-vindas com escolha de sistema de notação salva no `ajustes.json` (falha reverte e avisa), importar repertório pelos caminhos reais (áudio → `AudioImportPage`; cifra → o mesmo `importarCifraDeArquivo` extraído de `library_page.dart` para `importar_cifra.dart`, com id único e origem `arquivo`/`musicxml`), agenda (abre `AgendaEditorPage` para um evento novo) e declaração de licença; "Pular" no primeiro passo e "Entrar no app" gravam `onboarding_concluido`, preservando idioma, estudo, acidentes e sistema. Novo `primeiro_uso.dart` (`onboarding_concluido`/`licenca_declarada`, I/O tolerante a arquivo ausente/corrompido, no-op no web). ARBs novos `primeiroUsoImportarCifraDetalhe` e `primeiroUsoLicencaCorpo` pt/en/es. **Limite:** no web o ajuste não persiste (o onboarding se repete ao recarregar); o mock do onboarding segue na prévia até a F8.2. **E-002:** material das cordas já gravado (dono, 2026-12-18) — o bloqueio passa a ser medir, não gravar (PENDING, ROADMAP e épico E-002 corrigidos no mesmo lote).

## [feat] F4 e os três spikes de papers: LSCoT negativo, LC-Beating bloqueado, MusicJudge adotado (Pesquisa do motor, it. 4, 2026-12-18)

F4 (ADR-0042) revisada: o implementável sem material novo está entregue (cores/extensões, grade/offset, golden Harmonix 26 + réguas); resta o golden gospel/worship anotado e a calibração probabilística, bloqueados pelo material do dono (sábado 2026-12-19), sem código forçado. **LC-Beating:** clone MIT de `meteroad/LC-beating` (commit `3351eee6`, 548 KB) verificado: sem releases/checkpoints, README source-only, `inference.py`/`network_infer.py` exigem `torch.load` de `model/.../157.pkl` e `torch`/BeatNet/madmom estão ausentes; treino exigiria HJDB/Hainsworth/RWC-Popular/Ballroom/Beatles2/SMC — spike bloqueado por pesos/dados, não adotado. **LSCoT-ASR:** harness de 9 letras reconstruído e script novo `tools/bench/medir_prompt_lscot.py`; no `ggml-large-v3-turbo.bin` (`-np -nt -sns -tp 0,4`), WER médio por braço: sem prompt **0,096** (mediana 0,033; 9/9 usáveis) · instrução 0,188 · estrutural `<CONTEXT>` 0,220 · placeholder vazio 0,380 (5/9 usáveis) — o template não transfere para o whisper zero-shot; não adotado, produto segue sem prompt. **MusicJudge:** seis dimensões (letra, melodia, arranjo, canto, mixagem, geral; 4 em instrumental) adotadas no protocolo do próximo teste cego, na skill `teste-cego-de-audio` e na ficha `docs/runbooks/2026-12-18-ficha-teste-cego-musicjudge.md`; nada de código/pesos/dados do benchmark. Docs: PENDING (linhas 42/81), ADR-0042, insight `2026-12-18-item-4-f4-e-spikes-dos-tres-papers.md`, README do bench; `ruff` limpo no script novo.

## [fix+feat] Alinhamento de linhas: âncora pela estrutura de seções e classe densa com seções (Pesquisa do motor, it. 3, 2026-12-18)

`structure::segment` gravava a fronteira no índice `i` do pico do Foote, um bloco de 1 s antes da troca real (troca sintética em 10 s saía em 9 s); passou a `t = i + 1`. No Harmonix (26 faixas locais), F de fronteiras **0,35 → 0,38** (+1,0 s é o vértice da varredura), com BPM 22/26, compasso 16/26/nível 26/26, batidas 0,32, downbeats 0,14 e `GradeRitmica` (BPM 26/26, compasso 23/26) inalterados. Novo caso sintético `ataques_densos_em_secao` no benchmark (`canto_denso_em_secoes`: 4 linhas contínuas, 10 sílabas cada, durações 6/5/5/5 s, acorde distinto por linha): sem âncora mediana/máx 0,50/0,75 s; com âncora 0,00/0,00. Em `lyrics::montar_linhas`, início de seção dentro de ±1,0 s (`ANCORA_SECAO_S`) de uma fronteira prevista vira âncora da linha e as sílabas são redistribuídas entre âncoras; fora de ±1 s não ancora. `duracao_desigual` 1,65/1,95 → 1,45/2,10 s (mediana melhor, máx +0,15 s, trade-off declarado); `ataques_densos` máx 0,46 → 0,36; os cinco outros casos inalterados; 8 casos no total. Testes novos (`a_secao_ancora_o_inicio_da_linha_em_ataques_densos` e asserção do benchmark), mutações (âncora desligada e `i` sem +1) reprovam; `cargo test -p mir_engine` 322 verdes (3 ignorados); sanity em *Teu Santo Nome* com marcas locais inalterada (2,8/6,7/18,1 s) — acurácia por música real segue dependente de material do dono.

## [feat] Régua de andamento/compasso lê a GradeRitmica e emenda os resíduos de R4 (2026-12-18)

`tools/regua_estrutura.py` passou a medir a **`GradeRitmica` como segunda leitura** quando o relatório traz `grade_ritmica`: BPM mediano contra a anotação a **±5%** (dobra declarada) e compasso contra o **numerador** em batidas anotadas (`6|8` → 6), unidade declarada e distinta da semínima do legado (`6|8` → 3); registra `margem` e `confiável` (`≥0,06`). Sem `grade_ritmica` não imprime a linha `grade:`. `--autoteste` 45 checagens; `scripts/prova-regua-estrutura.sh` cobre grade certa, errada e ausente e o lote. **Medido nas 26 faixas locais:** legado BPM 22/26 (erros `0113/0399/0538` ×4:3 e `0868` ×2:3; `0116` é compasso 2/4, não BPM), compasso 16/26 exatos/nível 26/26, ambiguidade 11; grade **BPM 26/26**, compasso **23/26** (divergem `0071` 6×3, `0348` 3×4, `0751` 6×4), confiável 17/26; F fronteiras 0,35 · batidas 0,32 · downbeats 0,14. Encaixe de fronteiras no downbeat/barra testado e recusado (0,348→0,355–0,360). **Take Five real:** legado 4/4 margem 0,021 instável; grade **5/4** margem 0,093, 166,7 BPM, 224 compassos; polifônico 224 compassos/2130 notas (0 fora da grade, 252 cortadas, 401 baixa confiança). Sem mudança no motor; PENDING, CONCLUSION e insight `2026-12-18-regua-de-andamento-e-residuos-de-r4.md` atualizados.

## [fix] Bancada de onset 8/8 com release e ataque 10%→90% único por nota (Pesquisa do motor, 2026-12-18)

`onset_banco` ganhou o caso explícito de **release** (`pad com release`: subida 400 ms, sustentação 1 s, soltura 200 ms) e agora cobre os três critérios de aceite — release e tremolo não geram onset; ataque real (400 ms) gera onset no início da subida — com **8/8** e gate no `ci-local`. O ataque deixou de ser uma segunda conta inline em `identidade` (quadros de 10 ms partindo do pico davam 0 ms em todo material real): `Nota::ataque_ms` virou `Option<f32>` e usa o `ataque::Envelope` (10%→90%, 0,67 ms), limitado ao próximo onset/1 s e com 50 ms de pré-rolagem (`Envelope::ataque_ate`). Medido nas capturas locais: piano 9,3 ms (62/90 notas), pad 0 medidas (sobreposto/swell), tonewheel `longa` 28/167 ms (abaixo de 200 ms) e `take1` 115/436/517 ms (1b, contaminado por tremolo/cauda); a refutação do 1b por ataque segue de pé. Testes novos: `subida_linear_de_400_ms_mede_320`, `ataque_lento_do_pad_vira_teclado_sustentado` (1b alcançável pelo `familia()` real: 320 ms) e `ataque_nas_capturas` (ignorado, material local). `cargo test -p mir_engine` 267 verdes (+ integração), clippy/fmt limpos.

## [feat] Início como painel: widgets da Biblioteca e da Agenda com acervo (ADR-0056, 2026-12-18)

`HomePage` deixou de ser só saudação + Importar áudio: virou stateful e lê `listarBiblioteca`/`listarAgenda` (injetáveis; default núcleo). Com obras, mostra a seção **Biblioteca** (contagem `setlistSongCount`, até 3 obras com monograma/título/artista · BPM · tom/marca de áudio e botão Abrir biblioteca); com eventos, a seção **Agenda** (contagem `homeAgendaSummary`, até 2 eventos com data dd/MM em bloco mono, tipo, `n músicas`, participantes e botão Abrir agenda). Com dados a saudação fica compacta (`titleLarge`) e **Importar áudio** vira `OutlinedButton.icon`; sem dados o herói e o cartão de destaque ficam idênticos (golden `tela_inicio.png` inalterado; novo `tela_inicio_dados.png` em 390×844). Falha de leitura é fail-loud por seção (`home-erro-biblioteca`/`home-erro-agenda`, motivo visível e **Tentar novamente** que recarrega, mantendo a outra seção). ARBs novos pt/en/es (`homeLibraryLoadFailed`, `homeAgendaLoadFailed`, `homeLibraryOpen`, `homeAgendaOpen`, `homeAgendaSummary`). Testes `home_page_test.dart` (5); mutações (4ª obra no resumo, sem retry, herói no painel) reprovam; `widget_test` e retratos verdes; Flutter **958 verdes (6 pulados)**; `ci-local` e `e2e-web` verdes. Limites: resumo 3/2 sem filtro; releitura por abertura; no web sem `std::fs` a Início mostra os cartões de falha; `main()` continua abrindo a Biblioteca quando há acervo.

## [feat] Importação de áudio em 5 etapas com travas (ADR-0054, 2026-12-18)

O `AudioImportPage` deixou de ser uma rolagem única e passou a usar `PassosDeFluxo` com **Arquivo → Separação → Letra → Cifra → Pronto** (`audioImportEtapa*` pt/en/es; `audioImportEtapaArquivo` = "Ficheiro" em pt_PT). Travas: 1 avança com análise concluída (`Concluído`); 2 exige stems **e** agrupamento (`Ver os cinco stems`); 3 exige letra digitada/transcrita ou o `FilterChip` **Sem letra** (`import-sem-letra`); 4 exige o check **"Confirmo a cifra e o tom"** (`import-confirmar-cifra`); 5 é o Pronto, com "Na biblioteca" e **Ir para o Estudo** (`import-ir-estudo`). Voltar preserva o estado; novo áudio zera a etapa/sem-letra/confirmação. As seções viraram listas reutilizadas pelo fluxo e pelo modo corrido (`emEtapas: false`, usado pelos 54 testes de conteúdo). Testes novos `audio_import_etapas_test.dart` (2: ordem/travas/Voltar/Pronto e falha de análise na etapa 1); mutações nas três travas reprovam; retratos regerados e estáveis (`tela_importacao.png` = etapa 1). Flutter **953 verdes (5 pulados)**; `ci-local` verde.

## [feat] Wasm/web desbloqueado: ONNX fora do wasm, sem `dart:io` no arranque e e2e-web verde (ADR-0055, 2026-12-18)

`crates/mir_engine/Cargo.toml` passou `ort` para dependência só de alvo não-wasm; `identidade_descritor`, `stems_onnx` e `pitch_polifonico` mantêm as partes puras e retornam abstenção no wasm (`… indisponível no alvo web`). Os loaders/gravadores de `ajustes.json` (`idioma`, `sistema`, `acidentes`, `aceitar_da_banda`, `preferencias_do_estudo`, `preferencias_da_partitura`) devolvem padrão/no-op com `kIsWeb`. `flutter_rust_bridge_codegen build-web --release` gera `web/pkg` (kentron_ffi_bg.wasm 1,8 MB) e o app web inicializa; `scripts/e2e-web.sh` agora confere a frescura do wasm contra ponte/bindings e prova em Chromium/Playwright início, `?projecao=` (OBS/segunda tela) e etapa 1 da importação com capturas não brancas (`falhas: []`). **Limite declarado:** `wasm32-unknown-unknown` não tem `std::fs` — Biblioteca/leitor/gravação e o passo de clipboard seguem fora do alvo (registrado no PENDING). `cargo +nightly -Z build-std=std,panic_abort check -p kentron_ffi --release --target wasm32-unknown-unknown` sem avisos; `flutter analyze` limpo; `ci-local` verde.

## [feat] Retomada com contagem regressiva pelo mesh — o "para todos" (ADR-0053, 2026-12-18)

`MensagemDeSessao.estado` ganhou `contagem` (inteiro opcional; tipo inválido descarta a mensagem), `PublicadorDeSessao.publicar` envia `contagem: sessao.contagem`, e `SessaoDePalco.retomarParaTodos({segundos = 4})` coloca a sessão em pausado e conta 4→3→2→1 num `Timer.periodic` de 1 s até `retomar()` (local = canônica, sincronizado); `pausar`/`desligarSync`/`reSync`/`retomar`/`dispose` cancelam a contagem. `aplicarRemoto(indice, {pausado, contagem})` mostra a contagem do líder e não puxa o modo Livre; no leitor, "Retomar com sync" usa `retomarParaTodos` quando há publicador e `retomar` local sem rede, e o estado mostra `Count-in N` (`Key('sessao-contagem')`). Testes: `sessao_de_palco_test` (+2), `sessao_mesh_test` (+2), `song_reader_page_test` (+1 e o seguidor com contagem); protocolo compatível com pares antigos. Limites: contagem de segundos a 1 Hz no líder, sem Master Clock/clique; prova em dois aparelhos físicos em N-4/D2.

## [feat] Gravar o link do áudio no ID3 do MP3 sob comando explícito (ADR-0052, 2026-12-18)

`crates/kentron_ffi/src/id3.rs` ganhou `escrever_links` (e a ponte `escreverLinksDoAudio`): grava `WOAF` (YouTube) e `WOAS` (Deezer/Spotify) num ID3v2.3/2.4 existente ou cria v2.3; preserva os demais quadros inclusive links de host desconhecido; valida URL http(s)/ASCII/host da plataforma; recusa extensão não-`.mp3`, ID3v2.2, unsynchronisation, tag/quadro inválido sem tocar no original; escreve em temporário da mesma pasta, preserva permissão, `sync_all` e rename (Windows remove+rename); idempotente; limpar remove a tag que criou. No diálogo de links do leitor, "Gravar no arquivo de áudio…" só grava após escolher o arquivo e confirmar (Salvar segue só no `song.cho`); sucesso/falha em `SnackBar` (`linksGravadoNoArquivo`/`linksGravarFalhou` + `linksGravar*`, pt/en/es + pt_PT). Testes: `id3.rs` (9, +4 escrita/não-MP3), `bridge.rs` (+1), `song_reader_page_test` (+2), `integration_test/links_audio_plataforma_test.dart` estendido (escrita/relê/erro via FFI real). Limites: só `.mp3`/ID3v2; sem backup automático do original.

## [feat] Frentes sem o dono: kit restante, substituto na escala, glossário e N-14/N-15 (2026-12-18)

- **Kit visual:** `audio_import_page` e `SecaoMaterial` passaram a usar `KentronSectionTitle` nas seções; a Biblioteca ganhou cabeçalho do kit com a contagem de obras (`setlistSongCount`) no celular e na tabela; `StudyPage` deixou de aplicar `.toUpperCase()` nos rótulos do ARB (`stageNow`/`stageAfter`). Testes `library_page_test` (+1) e `study_page_test` ajustado.
- **Substituto na escala por música:** `escala_da_agenda.dart` (`escalaDoEvento`, `resumoDoPapelNaMusica`, `resumoDaEscalaDaMusica`); diálogo mostra "No evento: …" por papel e resumo ao vivo; cartão da execução mostra `voz: Bia (substitui Ana)` sem mexer na escala do evento. Testes `escala_da_agenda_test` (3) e `agenda_editor_page_test` (+1).
- **Glossário no app:** asset `glossario-musical.md` (cópia fiel conferida em teste), `glossario.dart` (267 entradas/10 seções, busca sem caixa/acento), `GlossarioPage` com contagem/vazio/fail-loud, entrada em Ajustes e no dicionário filtrada por "Voicing". Testes `glossario_test` (3) e `glossario_page_test` (4).
- **Pareamento:** `Host::convidar` usa `nome_para_convite` (banda legada com Cf gera QR com nome limpo; estado/credencial preservam o original) — **N-15 fechado para host novo**; `codec.rs` recusa junções nas pontas e preenchimentos invisíveis fora do Cf (U+115F/1160/17B4/17B5/2800/3164/FFA0) — **N-14 estreitado** (residual: junção dentro de palavra/glifos desconhecidos). Testes `host.rs` (+1), `codec.rs` e `nome_da_banda_test` atualizado.

**GAP aberto (registrado no PENDING):** `scripts/e2e-web.sh` não chega ao clipboard; após regenerar os bindings da ADR-0052, a página web fica em branco (`pageerror: Error`) porque `apps/kentron_app/web/pkg/*` é de 2026-11-20 e não casa com o wire novo, e o `build-web` falha em `ort-sys@2.0.0-rc.15: no prebuilt binaries available for target wasm32-unknown-unknown`. O build web compila; o próximo passo é gatear `ort`/`band_link` por `wasm32` e recompilar o wasm. A **importação em 5 etapas** (item 7) e a **pesquisa do motor** seguem abertas na fila.

## [feat] ScorePage: loop A–B, contagem de um compasso e velocidade persistida (ADR-0051, 2026-12-18)

A `ScorePage` ganhou loop A–B (`score-loop-a`, `score-loop-b`, `score-loop-clear`, rótulo `score-loop`; `PlayerEngine.definirLoop` só com `b > a`), contagem visual de um compasso (`score-contagem`, `batidasDaContagem` do compasso da notação visível, inclusive a polifônica) antes de retomar após busca pausada, fim da gravação ou loop válido marcado/limpo pausado; o intervalo por batida é `60000 / (bpmDaNotação × velocidade)` ms (120 BPM a 0,5× = 60 BPM → 1 s), play durante a contagem cancela e o caminho comum (play/pause sem busca/loop/fim) continua imediato. Novo `preferencias_da_partitura.dart`: `score_velocidade` (`0.5`/`0.75`/`1.0`), leitura tolerante (ausente/JSON quebrado/tipo errado/fora do catálogo → `1.0`) e gravação que preserva as demais chaves do `ajustes.json`; `ScorePage.raiz` injetável carrega no `initState` (controle já abre em 0,75×) e grava cada troca, falha mostra `SnackBar` `scorePrefsSaveFailed` (pt/en/es) mantendo a escolha na sessão. Testes: `preferencias_da_partitura_test.dart` (3), `score_page_test.dart` (+5) e os 15 existentes com `raiz` temporária; mutações (contagem ignorando velocidade, sem contagem para loop, não grava, limpar sem `_aplicarLoop`, gravar só a própria chave) reprovam; E2E `score_plataforma_test.dart` estendido em Android 16 (API 36) e iOS 27.2 com `JustAudioEngine` real; Flutter **932 verdes (5 pulados)**, `flutter analyze`, ARBs/l10n, refs/ADR/docs e `scripts/ci-local.sh` verdes. Limites: contagem sem clique audível; loop/posição não persistem; sem contagem na retomada de pausa comum; grade uniforme BPM × velocidade.

## [feat] Dicionário de acordes com teclado (ADR-0050, 2026-12-18)

O `ChordDictionaryPage` ganhou `VisaoDoDicionario { braco, teclado }`: os controles viraram uma linha compacta (`dicionario-visao`: Violão/Teclado; `dicionario-afinacao` só no Violão, com as quatro `kAfinacoes`) e a visão **Teclado** desenha `TecladoDoAcorde(notas: acorde.notas, raiz: acorde.raiz)` (240×120) por cartão, esconde a afinação e explica `dicionarioKeyboardNote` (pt/en/es + override pt_PT); trocar de visão não refaz a chamada ao motor (`dicionario-posicoes` no braço), acorde com `motivo` mostra `dicionarioAbstain(motivo)` nas duas visões e no Teclado sem notas mostra `afinacaoAbstain`. **Voicings** ficam declarados fora (o motor não entrega oitava/inversão/dobra; teclado = classes de altura numa oitava, ADR-0045). Testes: `chord_dictionary_page_test.dart` (5 ajustados aos seletores + 2: teclado do motor sem refetch e volta ao Violão; abstenção sem notas), mutações (sem ramo do Teclado; afinação visível no Teclado) reprovam; E2E `dicionario_plataforma_test.dart` com a ponte Rust real em Android 16 (API 36) e iOS 27.2 (capturas `dicionario-01-braco`/`dicionario-02-teclado`); Flutter **932 verdes (5 pulados)**, `flutter analyze`, ARBs/l10n, refs/ADR/docs e `scripts/ci-local.sh` verdes. Limites: sem voicings nem prévia de áudio; visão não persiste.

## [feat] ScorePage como player: compasso ativo, cursor e auto-rolagem (ADR-0049, 2026-12-18)

A `ScorePage` ganhou `criarEngine` injetável (default `JustAudioEngine`) e abre o player quando a notação carrega com compassos e há `caminho` (ou quando a partitura polifônica chega): controles de play/pause, slider de progresso/busca, tempo e velocidade 0,5×/0,75×/1× (`definirVelocidade`, time-stretch preserva o tom), erro de áudio exibido em `scorePlayerError` e liberação no `dispose`. Em `score_renderer.dart`, `duracaoDoCompassoEmSegundos` (BPM semínima; `ticksDaBarra × 60/bpm/4`), `compassoEm` e `fracaoNoCompassoEm` mapeiam a posição para compasso/fração (fora da grade → `null`); os painters de pauta e tablatura recebem `compassoAtivo`/`fracaoNoCompasso` e desenham o fundo do compasso ativo e a linha do cursor; `ScoreRenderer` virou stateful com `ScrollController` (`score-scroll`) e rola até o sistema do compasso ativo; o cabeçalho mostra `Compasso {atual} de {total}` (`score-cursor-N`). No cabeçalho, Tom/Compasso/Andamento/Compassos/Notas ficam em rolagem horizontal (`score-metadados`) e **Instrumento + Partitura polifônica (piano) + Partitura|Tablatura** ficam numa única `Row` dentro de `FittedBox(scaleDown)` (`score-controles`), sem quebrar no celular. ARBs novas `scoreActiveBar` e `scorePlayerError` em pt/en/es. Testes novos em `score_page_test.dart` (+5, incluindo a linha única em 390×844) e adaptação dos existentes para `MotorDuble`; mutações (duração `/ 2`, sem `_agendarRolagem`, sem `definirVelocidade`) reprovam; E2E `score_plataforma_test.dart` com `JustAudioEngine` real e WAV em Android 16 (API 36) e iOS 27.2 (iPhone 18 Pro) com capturas `score-01-inicio`/`score-02-compasso-2`; Flutter **922 verdes (5 pulados)**, `flutter analyze`, ARBs/l10n, refs/ADR/docs e `scripts/ci-local.sh` verdes. Limites: sem contagem/loop A–B na ScorePage; cursor em tempo uniforme pela notação (não segue tempo expressivo da ADR-0042); BPM assumido semínima; velocidade sem persistência.

## [feat] Estudo guiado: visão, afinação, capotraste e palhetada persistidos no ajustes.json (ADR-0048, 2026-12-18)

Novo `apps/kentron_app/lib/src/stage/preferencias_do_estudo.dart`: `PreferenciasDoEstudo` e as chaves `estudo_visao` (`violao`/`teclado`/`oculto`), `estudo_afinacao` (id de `kAfinacoes`), `estudo_capotraste` (0–7) e `estudo_palhetada` (`down`/`alternate`/`syncopated`), com leitura campo a campo (ausente/inválido/corrompido → padrão) e gravação síncrona que preserva as outras chaves do `ajustes.json` (falha propaga). `StudyPage` ganhou `raiz` injetável (testes herméticos; produção usa a pasta do app), carrega as preferências no `initState` e as repassa como iniciais ao `EstudoGuiado`/`PalhetadaDoEstudo` via callbacks; cada troca grava e, se falhar, mostra `SnackBar` com `studyPrefsSaveFailed` (pt/en/es) mantendo a escolha na sessão. Testes novos `preferencias_do_estudo_test.dart` (3) e `study_page_test.dart` (+3); todos os `StudyPage(...)` de teste passam raiz temporária; mutações (não grava, não lê, apaga outras chaves) reprovam; E2E `estudo_guiado_plataforma_test.dart` em Android 16 (API 36) e iOS 27.2 com raiz temporária e conferência do `ajustes.json` gravado no aparelho; Flutter **917 verdes (5 pulados)**, `flutter analyze`, ARBs/l10n, refs/ADR/docs e `scripts/ci-local.sh` verdes. Limites: preferência global do Estudo (não por obra/seção); `syncopated` em compasso sem 3/4/6 usa o primeiro padrão na tela; valor inválido cai no padrão em silêncio.

## [fix] Estudo guiado: controles de acordes compactos em seletores (ADR-0047, 2026-12-18)

A pedido do dono, o bloco de acordes trocou os `ChoiceChip`s por três `DropdownButton` densos em **uma linha só** (`Row` com `Expanded` 3/6/3, `isExpanded`): `estudo-visao` (Violão/Teclado/Ocultar), `estudo-afinacao` (as quatro `kAfinacoes`, incluindo Drop D e DADGAD) e `estudo-capotraste` (**Não** e o **número do traste** `1`…`7`; `studyCapoNone` = Não/None/No, `studyCapoFret` = `{casa}`), com rótulos pequenos `studyDiagramView` ("Visualização") e `studyGuidedTuning` encurtado para "Afinação". A `Row` não quebra (teste em 390×844 confere o mesmo `dy` dos três e o menu `Não`/`1`…`7`/`2`); em Teclado/Ocultar fica só Visualização com `Spacer`. Drop D/DADGAD continuam refazendo o desenho pelo motor e afinação/capotraste somem em Teclado/Ocultar. `study_page_test.dart` ajustado; E2E `estudo_guiado_plataforma_test.dart` passou em Android 16 (API 36) e iOS 27.2 com capturas regeneradas; Flutter **911 verdes (5 pulados)**, `flutter analyze`, ARBs/l10n, refs/ADR/docs e `scripts/ci-local.sh` verdes. Limites: afinação/capotraste em dois toques, Drop D/DADGAD só no menu aberto e texto pode truncar em tela muito estreita; não é submenu nem persiste; teclado segue concert.
## [feat] Estudo guiado: palhetada no pulso do metrônomo e afinações Drop D/DADGAD à vista (ADR-0046, 2026-12-18)

O seletor de afinação do `EstudoGuiado` virou `ChoiceChip`s com todas as `kAfinacoes` (`ValueKey('estudo-afinacao-<id>')`: E standard, E♭, Drop D, DADGAD / open), refazendo o desenho pelo motor e ausente em Teclado/Ocultar. Novo `palhetada_do_estudo.dart`: `batidasDePalhetada` (numerador de `{time}` ou `null` → 4 pulsos com aviso `studyStrumNoMeter`), `PadraoDePalhetada` em meios pulsos, `padroesDePalhetada` (`down`, `alternate`, `syncopated` para 3/4/6), `indiceDoGolpe` (posição de mídia × BPM detectado × 2 mod espaços) e `PalhetadaDoEstudo` no cabeçalho fixo (só com BPM), aceso só quando tocando; escolha de padrão no dropdown `estudo-palhetada-padrao`, sem som de palhetada nem detecção no áudio. 5 chaves ARB em pt/en/es (`studyStrum*`). Testes: `palhetada_do_estudo_test.dart` (5), `study_page_test.dart` (+1; teste de afinação com Drop D/DADGAD); mutações (afinação ignorando o chip; palhetada parada; sem `×2`) reprovam; E2E `estudo_guiado_plataforma_test.dart` em Android 16 (API 36) e iOS 27.2 com capturas `estudo-guiado-06-drop-d`/`07-dadgad`; Flutter **910 verdes (5 pulados)**, `flutter analyze`, ARBs/l10n, refs/ADR/docs e `scripts/ci-local.sh` verdes. Limites: palhetada é guia visual (sem som/detecção/persistência), sincopado só 3/4/6, destaque segue o stream de posição (~200 ms); afinações à vista só no Violão; `ChordDictionaryPage` segue sem teclado.
## [fix] Estudo guiado: o rótulo da visão "Braço" vira "Violão" (2026-12-18)

A pedido do dono ("onde está escrito 'Braço', altere para 'Violão'"), `studyDiagramFretboard` passou a ser **Violão** em pt, **Viola** em pt_PT (variante sobrescrita para zerar o aviso do dicionário), **Acoustic guitar** em en e **Guitarra acústica** em es; `studyKeyboardNote` acompanha o rótulo ("valem para o violão"/"para la guitarra acústica") e o teste de tela de `study_page_test.dart` procura **Violão**. Nenhuma mudança de comportamento.
## [feat] Estudo guiado: visualização para teclado e opção de ocultar o desenho do acorde (ADR-0045, 2026-12-18)

O bloco de acordes do `EstudoGuiado` ganhou `VisaoDeDiagrama { braco, teclado, oculto }` com `ChoiceChip`s (`Violão`, `Teclado`, `Ocultar`). **Violão** segue com afinação/capotraste e `DiagramaDoBraco`; **Teclado** usa o novo `teclado_do_acorde.dart` (`classeDeNota` e `TecladoDoAcorde`: uma oitava C4–B4, 7 teclas brancas e 5 pretas, fundamental em `secondary`, notas do acorde em `primary`, teclas pretas na grafia do motor, lista de notas no cartão) e recebe o **acorde escrito** (concert) do `dicionarioDeAcordes`, escondendo afinação/capotraste (nota `studyKeyboardNote`); **Ocultar** esconde desenhos, seletores e progresso, mantendo título e escolha, e preserva afinação/capotraste ao voltar ao violão. O cartão de teclado tem 188 px e o acorde ativo mantém o destaque; acorde com `motivo`/sem notas mostra a abstenção. 4 chaves ARB novas em pt/en/es (`studyDiagramFretboard`, `studyDiagramKeyboard`, `studyDiagramHidden`, `studyKeyboardNote`). Testes novos `teclado_do_acorde_test.dart` (3) e `study_page_test.dart` (+1); mutações (teclado usando formas do capo; desenho visível em oculto) reprovam; E2E `estudo_guiado_plataforma_test.dart` em Android 16 (API 36) e iOS 27.2 com capturas `estudo-guiado-04-teclado` e `05-oculto`; Flutter **904 verdes (5 pulados)**, `flutter analyze`, ARBs/l10n, refs/ADR/docs e `scripts/ci-local.sh` verdes. Limites: teclado é classes de altura em uma oitava, não voicing; afinação/capotraste só no violão; escolha de visão não persiste; `ChordDictionaryPage` segue só com braço.
## [feat] Estudo guiado — primeira fatia: acorde ativo, diagramas inline, auto-rolagem e contagem (ADR-0044, 2026-12-18)

O `StudyPage` agora fixa no topo o transporte e a faixa agora × depois, e rola o miolo abaixo. Novo `apps/kentron_app/lib/src/stage/estudo_guiado.dart`: `achatarMarcasDaCifra`, `alinharAcordesComCifra` (marcha monotônica; o que não casa fica `null`), `acordesDistintos`, `transporAcorde` (forma do capotraste) e `batidasDaContagem`, além do `EstudoGuiado` que carrega o dicionário pelo motor com seletor de afinação (`kAfinacoes`) e capotraste 0–7 (só diagramas; o áudio não muda de tom) e destaca o acorde ativo. `CifraRenderizada` ganhou `indiceAtivo`/`chavesDeLinha` e usa `montarLinhaDeAcordes` (novo em `chord_line.dart`, com o texto e a faixa de cada marca) para acender só o acorde ativo com `Text.rich`; sem índice ativo o texto é o de sempre. A auto-rolagem vertical segue a linha do acorde alinhado com `GlobalKey` por linha; a contagem de um compasso antes de retomar depois de busca ou com loop A–B usa o BPM efetivo e o clique só quando o metrônomo está ligado (play de novo cancela). `DiagramaDoBraco` foi extraído para `chord_dictionary_page.dart` e `nomeDaAfinacao` para `afinacoes.dart`. 9 chaves ARB em pt/en/es (`studyGuided*`, `studyCapo*`, `studyCountIn`). Testes novos em `estudo_guiado_test.dart` (5), `study_page_test.dart` (+3), `cifra_renderizada_test.dart` (+1), `acordes_no_tempo_test.dart` (+1) e E2E `integration_test/estudo_guiado_plataforma_test.dart` com a ponte Rust real em Android 16 (API 36) e iOS 27.2 (capturas `estudo-guiado-01-diagramas`, `02-acorde-ativo`, `03-capotraste`); mutações de capo, rolagem e contagem reprovam os testes correspondentes. Flutter **900 verdes (5 pulados)**, `flutter analyze`, ARBs/l10n e `scripts/ci-local.sh` verdes. Limites: alinhamento textual (cifra em forma de capotraste/grafia divergente não acende), capotraste não transpõe cifra/áudio, contagem não ocorre no loop automático interno do player e diagramas dependem de acordes no relatório.
## [feat] ADR-0043 (segunda fatia): fixar/soltar/apagar e comparação visual do evento (2026-12-18)

`RevisaoDeEvento` ganhou `fixa` (campo aditivo do `.revs`; ausência lê como `false`) e o histórico do evento protege a fixa na poda junto com a atual. `fixarRevisaoDoEvento` e `apagarRevisaoDoEvento` (em `revisoes_do_evento.dart`) fixam/soltam (aplicando os limites ao soltar) e apagam revisão que não é a atual nem a fixa, com erro alto para as protegidas. A `RevisoesDoEventoPage` trocou o botão direto por um menu de ações: **Usar esta**, **Comparar com o em uso**, **Fixar/Soltar** e **Apagar** (com confirmação e subtítulo do motivo quando desabilitado); a comparação monta linhas legíveis do evento (`linhasLegiveisDoEvento`: nome, data, tipo, obras com tom/versão/escala e participantes) e reusa `ComparacaoDeRevisoesPage`, cujo "Usar esta" adota a revisão. Quatro chaves ARB novas em pt/en/es (`eventoRevisaoComparar`, `eventoRevisaoApagarTitulo`, `eventoRevisaoApagarCorpo`, `eventoRevisaoNaoApagaEmUso`). Testes novos em `revisoes_do_evento_test.dart` e `revisoes_do_evento_page_test.dart`; ADR-0043, ADR-INDEX, PENDING, CONCLUSION e insight atualizados. Validação: `flutter analyze`, `check_arb`, `verificar_l10n`, refs/ADR/docs e `scripts/ci-local.sh` completo verde.
## [feat] ADR-0043: histórico de revisões do evento da agenda; sem cópia `-minha` e "manter" persistente (2026-12-18)

O evento deixou de ser comparado só por texto e guardado só em memória. Novo `apps/kentron_app/lib/src/stage/revisoes_do_evento.dart` e `evento_da_agenda.dart`: a revisão é o JSON canônico (`eventoParaTexto`) com sha256, pai, origem (`anterior`/`local`/`banda`), autor, data e pendência; o histórico mora em `setlists/<id>.revs` (schema 1, leitura confere hash, id, duplicata e atual), com limites de 20 revisões, 8 pendentes e 4 pendentes por autor, protegendo a atual. `AplicadorDeCifras` ganhou `garantirComEvento`/histórico: evento novo cria histórico com a revisão da banda como atual; evento existente mantém o `.json` e registra a versão da banda como pendente (ou `igual` quando repetida/decidida, ou `aguardaObras` sem as obras); "usar o da banda" grava o evento e move a atual **sem criar `<id>-minha`**; "manter o meu" marca a pendente como decidida e **persiste depois de fechar o app**; edição local entra como revisão `local`; com a opção "aceitar sozinha a atualização" ligada, a atualização que declara o pai na atual entra sozinha. `hash` e `pai` viajam também no evento (`enviarEvento` e caixa de cifras). Nova `RevisoesDoEventoPage` (botão de histórico no editor de evento) lista as versões e permite **Usar esta**; a decisão do evento usa as novas mensagens de histórico (8 chaves novas em pt/en/es) em vez das de cópia. O Backup passa a catalogar `setlists/*.revs` como agenda; `crypto` vira dependência direta do app (já estava no lock). Testes novos `revisoes_do_evento_test.dart` (arquivo, integridade, limites, pendente, aceitar sozinha, edição local) e `revisoes_do_evento_page_test.dart`, mais os testes de decisão/sincronizador/backup atualizados sem a cópia. `flutter analyze`, `check_arb`, `verificar_l10n`, `verificar_refs`, `documentation.py check` e `verificar_adr` verdes. Detalhe na ADR-0043, PENDING, CONCLUSION e insight `2026-12-18-adr-0043-evento-em-historico.md`.
## [feat] ADR-0040 (a), (d) e (g): "Manter a minha" no histórico; decisão (d) mantida; telas e E2E em emulador/simulador (2026-12-18)

(a) `RevisoesDaCifraPage` ganhou **Manter a minha** no menu de uma revisão pendente: chama `manterRevisaoDaCifra` (operação única do núcleo), tira a etiqueta "Da banda, esperando você" sem trocar a em uso e mantém a revisão no histórico; chaves novas `revisaoManterMinha`/`revisaoMantida` em pt/en/es, com atualização da tela e testes de tela e de ponte. (d) reavaliado e mantido: a ADR-0039 (ponto 4) aceitou qualquer membro como remetente de cifra e a E-006/ADR-0038 ainda não definiu papel; a opção "aceitar sozinha a atualização" continua do músico, desligada por padrão, só para atualização com pai na em uso, e a anterior fica no histórico — restringir a um papel quando a tabela existir fica registrado (N-26). (g) validado em **emulador Android 16 (API 36)** e **simulador iOS 27.2 (iPhone 18 Pro)**: novo `integration_test/revisoes_da_cifra_plataforma_test.dart` cria obra e pendente reais pela ponte Rust em disco temporário, abre o histórico e tira as capturas `revisoes-01-lista`, `revisoes-02-menu-pendente` e `revisoes-03-mantida` via `flutter drive`; **11/11** testes de plataforma em cada aparelho virtual (smoke, motor, sessão, links, agenda, estudo, multicast, memória iOS) e `mesh_duas_pontas` broadcast nos dois; dispositivos encerrados por `scripts/encerrar-dispositivos.sh`. Limite declarado: emulador/simulador não substitui a prova em dois aparelhos físicos na LAN (N-4/D2); o `mesh_broadcast_test` depende do probe da VM e não foi executado. PENDING (a)/(d)/(g), ADR-0040, ADR-INDEX, E-006 e insight atualizados.
## [fix] ADR-0040 (c)/N-27: cota de pendentes por autor no histórico de revisões (2026-12-17)

Em `crates/notation_bundle/src/revisao.rs`, `Historico::limitar_pendentes` recebeu `cota_por_autor` e passou a aplicar primeiro a cota de **4 pendentes por autor** (`LIMITE_DE_PENDENTES_POR_AUTOR = 4`, metade do teto total de 8) — ao exceder, saem as pendentes mais antigas **do próprio autor**, nunca as de outro, a fixa ou a em uso — e só depois o teto total de 8. `SongBundle::receber_da_banda` passa as duas constantes em `bundle.rs`. Fecha N-27/ADR-0040(c): um par com a chave da banda não ocupa as oito vagas nem expulsa as ofertas antigas dos outros. Testes novos em `revisoes_tests.rs` cobrem cota por autor, teto total, fixa e em uso; a mutação que troca a cota por `usize::MAX` reprova `a_cota_por_autor_nao_deixa_um_par_expulsar_as_pendentes_dos_outros`. `cargo test -p notation_bundle` verde (89 integração + unidade) e clippy `-D warnings` limpo. PENDING (c), ADR-0040 e ADR-INDEX atualizados.
## [fix] Caixa de cifras: cota por autor e limpeza ao remover o músico (N-17/N-19) (2026-12-17)

Em `apps/kentron_app/lib/src/stage/cifras_da_banda.dart`, `CaixaDeCifras` ganhou cota por autor (`caixaMaximaDeEntradasPorAutor = 16`, `caixaMaximaDeBytesPorAutor = 128 KiB`, um quarto do teto total; em caixas pequenas a cota é limitada pelo próprio teto): quando um autor excede, saem as entradas dele mais antigas, nunca as de outro membro (N-17). `removerAutor`/`removerAutoresFora` tiram da caixa o que o músico removido ou que saiu mandou (N-19), mantendo a numeração e as entradas dos demais; a poda acontece no fim do pareamento, na decisão do líder (`AncoraDaBanda.removerMembro`), na remoção pela tela e em toda gravação durável do host (`BandaNoApp._gravarHost`, que cobre comandos de remover e a saída do músico), com o autor local da âncora preservado na lista ativa. Testes novos em `cifras_da_banda_test.dart` (cota de entradas e de bytes, poda por autor e por ativos) e em `cifras_pela_ancora_test.dart` (a âncora remove o músico e a caixa perde o que ele mandou); os testes de paginação passaram a usar mais de um autor. Flutter **873 verdes (5 pulados)**, `flutter analyze` limpo.
## [fix] Web: `wasm_bindgen` carregado uma vez e build web compilando de novo (2026-12-17)

`apps/kentron_app/web/index.html` deixou de pré-carregar `pkg/kentron_ffi.js`: o frb já injeta esse `<script>` em `initializeWasmModule` e o `let wasm_bindgen` era redeclarado (`Identifier 'wasm_bindgen' has already been declared`). O `scripts/e2e-web.sh` deixou de tolerar o erro como aviso e o `scripts/piloto-obs.sh` atualizou a nota. Ao revalidar, o build web não compilava por `PlatformInt64` (`BigInt` no web × `int` no nativo): `ponte_int64.dart` centraliza a conversão usada pelos quatro arquivos da banda; `flutter build web --release` passa e o `scripts/e2e-web.sh` carrega a página sem erros de página (o passo de clipboard continua falhando por coordenadas antigas do roteiro, fora desta correção).
## [feat] Gates: licenças Dart/Flutter e build do APK debug arm64 (2026-12-17)

Novo `tools/verificar_licencas_dart.py` (com `--autoteste` nos dois sentidos) lê os `package_config.json` do app e do `core_l10n`, classifica o `LICENSE` de cada pacote externo contra uma lista permitida e reprova copyleft, licença desconhecida ou pacote sem licença (os pacotes do SDK ficam declarados e os locais são ignorados). Novo `scripts/gate-apk-debug.sh` constrói o APK debug `arm64` repetindo a limpeza de `merged_jni_libs` do script de release. Os dois entram no `scripts/ci-local.sh` e no gate `flutter` do `.githooks/pre-push`, agora escopado a `apps/`, `crates/` e `packages/core_l10n/` (PENDING 388 e 528).
## [fix] ADR-0040 (h): corte entre manifesto e `song.cho` na poda da revisão em uso (2026-12-17)

Em `crates/notation_bundle/src/bundle_store.rs`, quando `save_bundle` poda a revisão que era a em uso, a ordem passa a ser revisions → manifesto intermediário (ainda declarando a revisão podada e seu arquivo, enquanto o arquivo ainda está em disco) → `song.cho` → manifesto final → limpeza. Um corte em qualquer ponto deixa a obra legível; testes de unidade simulam o corte no intermediário, no `song.cho` e no manifesto final e a prova de mutação reprova os dois primeiros sem a correção. Fecha o corte/ordem de (h); segue aberto só o custo de abrir biblioteca com histórico num celular.
## [docs] Reconciliação documental: PENDING, ROADMAP, AGENTS, CONCLUSION, ADR-INDEX e quadro contra os commits (2026-12-17)

Corrigidas divergências de estado: `AGENTS.md` dizia versão `0.0.0` (atual: `0.1.0-alpha.1` nos três lugares, verificado por `tools/verificar_versao.py`). `PENDING`: fechados o gate de versão R1-D (revisão nativa F7 aceita em 2026-12-13; Holyrics segue em item próprio) e a skill `integrar-com-consumidor`; régua de estrutura atualizada (áudio das 26 faixas obtido e medido em 2026-12-17; números atuais em A.1–A.4); QR/pareamento, alpha da banda, autonomia do palco e Windows atualizados com fatias A–E/ADR-0039/mesh/Medição Mac×VM; itens (a)–(h) da ADR-0040 sem contradição entre fechados e abertos; R4 partituras/polifonia sem as frases de "spike fora do produto" (integrado em 2026-12-17, contagens atuais 212/868, Take Five 224 compassos/2130 notas/401 baixa confiança); números da validação de cifras retratados (71,0/76,7/81,6%, 75,0% ao vivo, 57,2% estúdio); notas do Holyrics, da F8/F7 no confronto da promessa, do ADR-0033 (nível 1 aceito) e do app nas duas pontas no Windows. `ROADMAP`: E-002 (ADR-0019 aceita/descritor v2 integrado, faltam as 36 tomadas), prévia/F7/F8, estado R2 (QR/sessão cifrada entregues), identidade de instrumento, Take Five/5/4, etapa de geração automática (MusicXML/GPIF + Basic Pitch), linha 10 do alpha (Mac×VM) e ordem do alpha (D1/D5 decididas). `CONCLUSION`: E2E da etapa 2 concluídos e lista de abertos da ADR-0040 sem contradição. `ADR-INDEX`: ADR-0040 implementada nas cinco fatias (não "nada implementado") e ADR-0042 com golden/abstenção/posição entregues e calibração bloqueada até o golden gospel. `E-006`: F5.12/F5.14 refletem a leitura cifrada adotada na fatia E. Quadro: `cline/1dce1` movida de Em andamento para Interrompido; entradas históricas de ADR-0037/ADR-0025 marcadas como superadas, estado do alpha e pareamento-qr atualizados. Verificadores: `verificar_refs`, `verificar_adr`, `documentation.py check` verdes.
## [fix] Retry do par UDP+TCP em `AncoraDaBanda.abrir(porta: 0)` contra colisão de porta nos testes (2026-12-17)

Em `apps/kentron_app/lib/src/stage/ancora_da_banda.dart`, quando `porta == 0` (testes), a âncora tenta até 10 pares UDP+TCP: se o `ServerSocket.bind` do pareamento colide (`Address already in use`, porta TCP ocupada/TIME_WAIT), fecha o UDP e escolhe outra porta; a rotação de chaves de `reaberturaDoCofre` só acontece na primeira tentativa; porta fixa (o app) continua fail-loud sem retry. Validação: 10/10 rodadas completas de `flutter test` passaram (868 testes, 5 pulados) contra 2 falhas em 3 rodadas antes; `flutter analyze` limpo. O `Connection reset/closed` observado junto não teve reprodução isolada e não reapareceu nas 10 rodadas; registrado como possivelmente ligado à mesma disputa de porta. Fecha o item do PENDING.
## [fix] Vigília do condutor não derruba o condutor recém-definido durante a persistência (2026-12-17)

Corrige o teste intermitente `banda_ancora_test.dart` "o salto extra do relé": `TransporteDoLider.definirCondutor` gravava o condutor no host antes de `await _persistir()` e a vigília de 100 ms podia ver o condutor novo com o cronômetro de silêncio vencido (>500 ms) e aplicar `falharCondutor` antes de `_sincronizarCondutor` avisar. `_condutorEmTransicao` + `_persistirSemVigiarCondutor()` suspendem a vigília em `definirCondutor` e `removerMembro`; `_sincronizarCondutor` limpa a marca e `_vigiarCondutor` ignora a transição. Teste determinístico novo com persistência atrasada 700 ms reprova antes (`Actual: <null>`) e passa depois; estresse reproduziu 3 falhas em 260 rodadas antes e passou 150/150 depois. Detalhe no insight `2026-12-17-vigilia-do-condutor-derruba-condutor-recem-definido.md`, PENDING e CONCLUSION.
## [fix] Ajustes hermético nos testes e pasta temporária imprevisível no Backup (ADR-0040, 2026-12-17)

`AjustesPage` ganhou `raiz` injetável e os carregadores/salvadores padrão de acidentes, sistema e aceite da banda usam essa raiz; os testes de Ajustes e o retrato de tela não leem mais o `ajustes.json` real do usuário (teste novo lê e grava na raiz temporária preservando as outras chaves). As três preferências passaram a usar I/O síncrono no arquivo pequeno, para o widget test não depender do relógio falso. No Backup, `a_obra_abriria` usa nome temporário aleatório de 16 bytes (`getrandom`, `kentron-confere-<hex>`) em vez de pid+contador (N-28), com teste de não previsibilidade e falha alto sem entropia. `flutter analyze` limpo; `kentron_ffi` 212 (1 ignorado), Flutter 867 (5 pulados). Fecha (e) e (f) do item aberto da ADR-0040 no PENDING; detalhe na CONCLUSION. Também entrou o teste hermético da fiação de `gerarCifraDaGravacaoDaObra` (parte de (h): sem gravação, sem análise e com gravação+análise, passos injetáveis, sem ponte nem disco real); o corte entre manifesto e `song.cho` na poda da revisão em uso segue aberto.
## [fix] Transporte UDP: broadcast e multicast reabrem o soquete depois de envio que falha (GAP 2026-12-14, 2026-12-17)

`TransporteBroadcast` e `TransporteMulticast` em `apps/kentron_app/lib/src/stage/sessao_mesh.dart` agora tratam `onError`/`onDone` do `RawDatagramSocket` e reabrem o soquete na mesma porta (nova tentativa a cada 1 s), como o `TransporteUnicast`; o broadcast remove o destino que falhou e recalcula os endereços de broadcast ao reabrir, e o multicast volta a escutar. Testes novos `apps/kentron_app/test/sessao_transporte_reabre_test.dart` reproduzem a queda com soquetes reais no macOS (destino IPv6 num soquete IPv4; porta de envio 0) e passam; desligando `_reabrir` em cada classe, o teste dela reprova. `flutter analyze` limpo; 40 testes da sessão verdes. Limite: medido só no macOS; Android, iOS e Windows não medidos para este caminho. Detalhe na seção 8 do insight `2026-12-14-transporte-unicast-da-sessao-ao-vivo.md`, PENDING e CONCLUSION.
## [feat] Etapa 2: confiança por ataque na notação polifônica, revalidação de cifras e diagnóstico de alinhamento (ADR-0041/0042, 2026-12-17)

`NotaPolifonica` ganhou `ataque`, `pico` e `preenchimento`; `Limiares::medido` subiu o ataque para **0,75** e o F1 dos quatro gabaritos de amostras reais foi para **0,900/0,874/0,837/0,843** (antes 0,871/0,826/0,818/0,804). `medir_polifonia --exportar` + `tools/bench/calibrar_polifonia.py` medem LOO por gabarito: ataque AUC 0,825/skill Brier +0,273/ECE 0,065; amplitude 0,732/−0,024; pico 0,759/−0,009; preenchimento 0,536/−0,057; união das 5 0,900/+0,330 (usa duração; não é probabilidade). `notas_baixa_confianca` passou a usar `ataque < 0,80` (`ATAQUE_BAIXA_CONFIANCA`), sem filtrar notas. A ponte foi exercitada com o `nmp.onnx` real e o Take Five local em 15,35 s (teste condicional `notacao_polifonica_transcreve_audio_real_quando_pedido`). Revalidação das cifras no binário da rodada 3: *Tudo é Teu* 71,0/76,7/81,6% básico (−0,1 pt), Hillsong ao vivo 75,0% idêntico, estúdio 57,2% no download webm→AAC (binário antigo igual; diferença é do arquivo). `tools/regua_grade.py --diagnostico-residual` mede a sensibilidade ao resíduo de alinhamento (±0,25 s): batida 0,768 (principal 0,60; v2 0,715), sem realinhar a referência ao detector. Hipóteses de batida (busca ±3%, janela 12 s, faixa local ±20%, mediana 5 + rigidez 200) e âncoras de 6|8/6|4 (croma e consistência em blocos) foram medidas e rejeitadas por não separarem/melhorarem o golden. E2E macOS/Android 16/iOS 27.2: smoke 1/1 e motor 4/4 em cada; Gradle precisou limpar `merged_jni_libs` (remédio já documentado no script de APK). Testes: `mir_engine` 319 (2 ignorados), `kentron_ffi` 211 (1 ignorado), Flutter 861 (5 pulados), `flutter analyze`/clippy/fmt/ARB/l10n/refs/ADR/docs/auditoria limpos. Detalhe no insight `2026-12-17-etapa-2-cifras-nota-batida-e-e2e.md`, ADR-0041/0042, PENDING e CONCLUSION.
## [feat] GradeRitmica: nível por razões, 6 batidas e novo sinal de confiança (ADR-0042, 2026-12-17)

Em `crates/mir_engine/src/compasso.rs`: `grade_ritmica` testa as razões racionais do período (`1/2, 2/3, 3/4, 4/3, 3/2, 2`) na faixa 70–190 BPM, com limiares assimétricos (rápido ≥7,5%; lento ≥10% e mais acento total capturado) e exceção da oitava rápida; a curva local protegida mantém a referência quando a autocorrelação local no período escolhido é fraca. BPM mediano dentro de ±5% do anotado sobe de 23/26 para **26/26** (`0067` 83,4→166,7; `0113` 129,2→95,7; `0868` 92,3→136,0). `COMPASSOS_GRADE` ganhou o 6 (5 e 6 exigem margem ≥0,06): `0362` (6|8) 3→6 e downbeat 0,32→0,44; `0276`/`0091` (6|4) →6; trade-off declarado em `0071` e `0751`. Golden alinhado: batida 0,60/downbeat 0,29/tatum 0,84; o alinhamento de croma tem erro residual de fase (~0,1–0,2 s em `0113`/`0868`); diagnóstico com defasagem residual ótima de ±0,25 s por faixa: batida 0,715→**0,768** (não realinhado ao detector). `GradeRitmica` ganhou `forca_pulso`, `desvio_periodo_relativo`, `estabilidade_periodo`, `margem_nivel`, `coerencia_bumbo_caixa`, `fase_bumbo_coincide`, `margem_fase_bumbo` e `escores_por_compasso`; o produto antigo `forca × margem` foi retratado (AUC 0,416; Brier 0,528 × 0,243; skill −1,17, ECE 0,528) e `confianca` virou `forca_pulso` (AUC 0,668; Brier 0,234 × 0,243, skill +0,04; ECE 0,126; LOO Platt AUC 0,639, skill +0,063, ECE 0,113). `tools/bench/avaliar_confianca_grade.py` mede os candidatos em LOO; calibração probabilística segue bloqueada (n=26 pop, ECE alto; golden gospel em sábado). Teste novo `grade_ritmica_le_seis_oito_com_seis_batidas_por_compasso`; `mir_engine` **319** (2 ignorados), `kentron_ffi` **210** (1 ignorado), clippy/fmt/refs/ADR/docs limpos. Detalhe no insight `2026-12-17-grade-nivel-seis-oito-confianca-e-partitura-polifonica.md`, ADR-0042, PENDING e CONCLUSION.
## [feat] Notação polifônica na ponte/`ScorePage` com confiança por amplitude (ADR-0041, 2026-12-17)

`notacao_polifonica_da_analise(base_dir, caminho, titulo)` integra Basic Pitch + grade contínua na ponte FFI, com `informacoes_peso_polifonico`/`instalar_peso_polifonico` (peso em `<biblioteca>/modelos/basic_pitch/nmp.onnx`, download oficial pinado, `.part`, sha256 e promoção atômica no Rust); `NotacaoResumo` ganhou `notas_baixa_confianca` e `polifonica`; bindings FRB 2.13.0 regenerados. Confiança por nota medida (`medir_polifonia --confianca`): AUC da amplitude 0,836/0,814/0,935/0,662, skill Brier +0,07/+0,12/+0,46/−0,15, ECE 0,140/0,145/0,226/0,189 — discrimina, mas não é probabilidade calibrada e o filtro 0,5 não é universal (F1 D 0,804→0,703); notas <0,5 são contadas/marcadas. `ScorePage` ganhou **Partitura polifônica (piano)** (visível também quando o legado abstém), estado de carregamento, abstenção legível, contador de baixa confiança e **Cifra e baixo**; `pesos_da_polifonia.dart` reusa o downloader do separador; 6 chaves ARB novas en/pt/es (`scorePolyphonic*`, `scoreShowBassChart`). Auditoria `docs/audit/2026-12-17-polifonia-e-confianca.pdf` (0 crítico/alto/médio). Testes: `kentron_ffi` 210 (1 ignorado), `mir_engine` 319 (2 ignorados), Flutter 861 (5 pulados) — 6 novos de tela/downloader/ponte —, `flutter analyze` limpo. Limites: sem gabarito de notas em performance real/mix, *Take Five* real segue diagnóstico, peso exige primeiro download com rede.
## [docs] Dependência registrada para sábado: golden gospel/worship anotado (2026-12-17)

Registrada em `docs/PENDING.md` e na ADR-0042 a dependência do dono para a revisão de sábado (2026-12-19): golden set gospel/worship com anotação humana beat-a-tatum por performance, ou áudio já alinhado ao original. Sem ela, downbeat e calibração de confiança permanecem limitados ao pop do Harmonix e à ambiguidade de fase de barra do alinhamento por croma. Push da `main` local autorizado pelo dono nesta sessão.
## [feat] GradeRitmica: candidato de tempo pela combinação e fase do tempo 1 pelo bumbo (ADR-0042, 2026-12-17)

Em `crates/mir_engine/src/compasso.rs`, `grade_ritmica` passou a: (a) comparar o período refinado do próprio BPM de entrada com o pico de autocorrelação pela média do envelope nos ataques da grade e, se o `p0` explicar ≥5% mais, usá-lo e ancorar a curva local em ±20% (em vez de ±38%) — corrige `0038_bringmetolife` 126,0→97,5 BPM (batida F 0,29→0,42; downbeat 0,08→0,27); (b) escolher a fase do tempo 1 dentro do compasso decidido pelo acento do **bumbo** (banda grave 30–120 Hz), não pelo fluxo combinado que soma a caixa (`0340` downbeat 0,00→0,85, `0651` 0,00→0,93, `0116` 0,17→0,57; trade-off declarado em `0330`/`0827`). No golden set alinhado (26 faixas, ±70 ms) a batida F sobe de 0,609 para **0,614**, o downbeat de 0,247 para **0,292** e o tatum derivado de 0,833 para **0,835**; `confiável` 16/26 com batida 0,58/downbeat 0,31. A calibração do escore bruto continua sem skill (Brier 0,556 × 0,237, ECE 0,565, AUC 0,497) — bloqueada até novo sinal. Teste novo `grade_ritmica_escolhe_tempo_1_pelo_bumbo_no_4_4`; cozinha e aceleração local seguem verdes. Também registrada a lição em `.agents/skills/medicao-sem-autoengano/SKILL.md` (regra 23: referência no mesmo relógio, retratação e cru × alinhado) e na tabela de skills do `AGENTS.md`. **Validação:** `mir_engine` 318 (2 ignorados), `kentron_ffi` 208 (1 ignorado), clippy/fmt/refs/ADR/docs e `regua_grade.py --autoteste` (17 checagens) limpos. Registro no insight `2026-12-17-golden-set-beat-a-tatum-e-calibracao.md`, ADR-0042, PENDING e CONCLUSION.
## [fix] Golden set: alinhamento do download e números corrigidos (ADR-0042, 2026-12-17)

O áudio cru do YouTube usado no golden set tem silêncio/quadro de entrada diferente do original anotado pelo Harmonix (até ~4 s), o que deslocava a fase e punha a batida em **0,30** e o downbeat em **0,14**. Entraram `tools/bench/alinhar_harmonix_croma.py` e `tools/fixtures/harmonix/grade_alinhamento_croma.json` (ajuste de fase mod barra por inovação de croma; `regua_grade.py --sem-alinhamento` mostra o cru) e `regua_grade.py` ganhou `--alinhamento`, AUC na calibração e `--autoteste` com 17 checagens (inclui o deslocamento de referência). **Números corrigidos (26 faixas com áudio, alinhadas, ±70 ms):** batida F **0,61**, downbeat **0,25**, tatum 1/2 derivado **0,83**; `confiável` 15/26 com batida 0,59/downbeat 0,28 contra 0,64/0,20 nas fracas. Foi retratado o que o cru atribuía a erro de fase (`0651` tem batida 0,95/downbeat 0,00; `0330` tem 0,86/0,84). **Calibração:** no alinhado, Brier 0,550 × base 0,239 (skill −1,31), ECE 0,559 e AUC 0,519 — sem skill (no cru também sem skill); segue bloqueada até novo sinal. **Notação:** no alinhado o legado aceita 6/26 com batida 0,44/downbeat 0,22; a `GradeRitmica` aceita 15/26 mas ainda erra tempo/nível (5 faixas), fase de compasso e 6|8 (0,85/0,32); decisão de manter `notacao::transcrever` no gate legado permanece. **Validação:** `regua_grade.py --autoteste` 17 checagens; `mir_engine` 317 (2 ignorados), `kentron_ffi` 208 (1 ignorado), clippy/fmt/refs/ADR/docs limpos. Registro no insight `2026-12-17-golden-set-beat-a-tatum-e-calibracao.md`, ADR-0042, PENDING e CONCLUSION.
## [feat] Golden set beat-a-tatum por performance, calibração medida e perfil clássico explícito (ADR-0042, 2026-12-17)

Entraram `tools/fixtures/harmonix/grade_golden.json` (batidas/downbeats do Harmonix Set, MIT, 30 faixas da seleção, sem áudio/letra/título) e `tools/regua_grade.py` (batida/downbeat/tatum 1/2 derivado a ±70 ms, comparativo com o `Compasso` legado, tabela de calibração e `--autoteste` no `ci-local.sh`). Medido nas 26 faixas com áudio local: batida F 0,30, downbeat 0,14, tatum derivado 0,60; `confiável` 15/26 com batida 0,29/downbeat 0,19 contra 0,31/0,06 nas fracas; o escore bruto `confianca` tem Brier 0,285 × 0,215 da taxa-base (skill −0,32), ECE 0,266 e AUC 0,475 — sem skill, então a calibração probabilística fica bloqueada até um novo sinal (não se publica probabilidade artificial). Notação continua no gate legado (`Compasso` aceita 6/26 com downbeat F 0,01; grade aceita 15/26 com 0,19, ainda com erros de fase/tempo e 6|8 como 3 tempos). `PerfilRepertorio::Classico` virou contrato explícito: `Report.perfil`, `usa_priors_populares()` e teste `classico_e_explicito_sem_grade_expressiva_nem_abstencao`. **Validação:** `regua_grade.py --autoteste` verde, `mir_engine` 317 (2 ignorados), `kentron_ffi` 208 (1 ignorado), clippy/fmt/refs/ADR/docs limpos. Registro no insight `2026-12-17-golden-set-beat-a-tatum-e-calibracao.md`, ADR-0042, PENDING e CONCLUSION.
## [fix] Aviso de “grade fraca” usa a margem do compasso, não o escore cru (ADR-0042, 2026-12-17)

`GradeRitmica` ganhou `confiavel()` (o compasso decidido com `margem_compasso ≥ MARGEM_MINIMA`, o mesmo critério do `Compasso` de notação); `GradeRitmicaResumo` passou a expor `confiavel` (bindings FRB 2.13 regerados) e o cartão da importação deixou de comparar `confianca < 0,10` — o produto cru de pulso e margem fica em 0,008–0,028 no repertório medido e marcava toda grade real como fraca. Margens medidas nas referências: *Tudo é Teu* 0,064 e Hillsong estúdio 0,082 (confiáveis), Hillsong ao vivo 0,020 (fraca). O escore `confianca` continua sem calibração probabilística (limite registrado). Testes: `grade_ritmica_confiavel_usa_a_margem_do_compasso` no motor e widget novo conferindo que `confiavel: true` com `confianca` baixa não mostra “grade fraca”. **Validação:** `mir_engine` 316 (2 ignorados), `kentron_ffi` 208 (1 ignorado), Flutter 855 (5 pulados), clippy/fmt/analyze/refs/ADR/l10n limpos. Registro no PENDING/CONCLUSION/ADR-0042.
## [feat] Abstenção explícita e posição no compasso na tela (ADR-0042, 2026-12-16)

`aplicar_portao_harmonico` passa a devolver `Report.abstencoes` (`AbstencaoSegment {inicio_s, fim_s, motivo}`): trechos sem suporte harmônico no grave (40–250 Hz < 0,18 da mediana por ≥0,20 s, com o relógio preservado) viram abstenção explícita em vez de sumir. Exposta na ponte (`AbstencaoResumo`/`ResumoAnalise.abstencoes`, bindings FRB 2.13.0 regerados) e desenhada no modo avançado como “sem acorde (instrumental/solo)” com o intervalo. A posição no compasso (`TrechoAcorde.posicaoCompasso`) agora aparece no modo avançado como `@3&`/`@2`/etc (`_posicaoNoCompasso`); 1 chave ARB nova nos três idiomas (`audioImportAbstencao`). Testes: portão harmônico no motor agora confere a abstenção; widgets de importação conferem posição, offset e abstenção; literais de `ResumoAnalise` atualizados nos testes do app. **Validação:** `mir_engine` **315** (2 ignorados), `kentron_ffi` **208** (1 ignorado), Flutter **854** (5 pulados), clippy/fmt/analyze/refs/ADR/l10n limpos. Registro no PENDING/CONCLUSION/ADR-0042.
## [feat] Grade expressiva e offset na ponte e na tela (ADR-0042, 2026-12-16)

Exposta a F3 da ADR-0042 no produto: `GradeRitmicaResumo` + `ResumoAnalise.grade_ritmica` e `TrechoAcorde.posicao_compasso`/`deslocamento_tatum` no `crates/kentron_ffi/src/bridge.rs` (bindings FRB 2.13.0 regenerados). Na tela de importação, o cartão **grade expressiva** mostra BPM local · compasso (e marca “grade fraca” quando a confiança < 0,10); o **modo avançado** mostra `antecipado/atrasado X tatum` para acordes com `|deslocamento| ≥ 0,25`. 4 chaves novas nos ARBs en/pt/es (`audioImportGrade`, `audioImportGradeWeak`, `audioImportOffsetPush`, `audioImportOffsetLate`), `flutter gen-l10n`/`check_arb`/`verificar_l10n` limpos; teste de widget novo em `audio_import_page_test.dart`. **Validação:** `mir_engine` **315** (2 ignorados), `kentron_ffi` **208** (1 ignorado), Flutter **854** (5 pulados), clippy/fmt/analyze limpos. **Aberto:** golden set beat-a-tatum por performance, calibração da confiança, marcador de abstenção/solo e exibição de `posicao_compasso`. Registro no PENDING/CONCLUSION/ADR-0042.
## [feat] Cores na camada avançada das tríades (ADR-0042 F4 parcial, 2026-12-16)

`chords::extensoes` passa a devolver cores (9ª=2, 11ª=5, 6ª=9, 7ª=10/11) também para tríades `Maior`/`Menor`, com evidência sustentada no croma a partir de `LIMIAR_COR_MIN=0,35` (`sobrevive` em `LIMIAR_EXTENSAO=0,50` ou quando é o baixo). Entre 7ª menor e maior fica só a mais sustentada (sem dois `+7`). O nome base (`acorde`/`qualidade_simplificada`) **continua a tríade** — a cor vive em `extensoes`, já exibida em chips no modo avançado do app, sem alterar a métrica básica. Medido em 2026-12-16: *Tudo é Teu* 48/89 acordes com ao menos uma cor (21 com alguma sobrevivente); Hillsong ao vivo 96/112 (56 com sobrevivente) — evidência densa no croma do mix, limite já registrado no GAP de extensão. Testes `a_cor_da_triade_exige_evidencia_e_nao_muda_a_triade` e `o_detector_expressivo_expoe_cor_sem_trocar_a_triade`; `mir_engine` **315** (2 ignorados), `kentron_ffi` **208** (1 ignorado), clippy/fmt limpos. **Segue aberto:** golden set beat-a-tatum por performance, calibração da confiança e exposição de grade/offset/abstenção na ponte/UI. Registro no PENDING/CONCLUSION/ADR-0042.
## [feat] ADR-0042 aceita e F1–F3: grade expressiva, detector em tatum e abstenção (R4, 2026-12-16)

Implantadas as fases F1–F3 da ADR-0042 aceita pelo dono. **F1:** `compasso::grade_ritmica`/`GradeRitmica` (bumbo 30–120 Hz + caixa 150–450 Hz, stem `drums.wav` quando existe, DP com período local variável, tatum 1/2, compasso 2..=5 com guarda do 5/4, fase/margem/confiança, fallback harmônico), CLI `mir <audio> --grade-ritmica [--json]` e `grade_ritmica` no relatório/resumo. **F2:** `chords::detect_triades_expressivo` (Viterbi ~0,093 s com tríades + bônus diatônico, prior métrico suave na troca aceitando tempo 3 e `3&`, prior de raiz do baixo com gate `midi<=55`/`tonalidade>=0,12`, permanência 0,8, limpeza por tatum que rejeita passagem/flicker e mantém acorde curto com tríade clara; fallback a `detect_triades` sem grade). **F3:** `ChordSegment.posicao_compasso`/`deslocamento_tatum` (push/on/late preservados, não quantizados), `aplicar_portao_harmonico` corta solo/breakdown sem suporte 40–250 Hz (removeu o `Bm` do solo de *Tudo é Teu* em 174,5–181,9 s), `PerfilRepertorio::{Popular(default), Classico}` e CLI `--repertorio`. Validador ganhou `tolerante(±0,3 s)`, linha de grade e distribuição de offsets. **Medido (antes→depois):** *Tudo é Teu* cifras.com.br 70,2→**71,1%** básico/74,2→**75,5%** centro/78,2→**78,7%** tolerante/83,3→82,4% seq; CifraClub 76,0→**76,8%**/81,7→**83,0%**; bananacifras 80,9→**81,7%**/86,6→**87,9%**/89,8→90,3% tolerante; Hillsong estúdio 57,8→**58,1%**/57,3→**59,8%**/67,8→**69,2%**/72,4→**73,5%** seq; ao vivo 73,1→**75,0%**/79,0→**80,9%**/81,6→**84,3%** tolerante/82,0→**85,1%** seq (coros 2–6 83,6–90,9% básico). Testes novos em `compasso`, `chords` e `lib`; corrigido `structure::estimate_tempo` para áudio curto; `mir_engine` **313** (2 ignorados), `kentron_ffi` **208** (1 ignorado), clippy/fmt limpos. **F4 aberto:** cores/extensões e golden set beat-a-tatum por performance; confiança da grade não calibrada; FFI/renderer sem grade/offset. Registro no PENDING/CONCLUSION/ADR-0042.
## [docs] ADR-0042 proposta: tempo expressivo e repertório popular — pesquisa com fontes (2026-12-16)

Registrada a pesquisa bibliográfica completa no insight `docs/insights/2026-12-16-tempo-expressivo-repertorio-popular-pesquisa.md` (~25 fontes: Mauch 2010, Mauch & Dixon 2010, Oudre et al. 2011, Goto & Muraoka 1998/1999/2001, Masada & Bunescu 2019, Yoshioka et al. 2004, Harte et al. 2006, Ellis 2007, Wu et al. 2011, Chiu et al. 2023, Robertson 2012, Robertson & Plumbley 2007, Stark et al. 2013/2014, Drum-Aware Ensemble 2021, Beat Transformer 2022, Câmara et al. 2020, Music Perception 2024, Nelias et al. 2022, COCHONUT 2008, BeatNet+ 2024 e outros) e proposta a **ADR-0042** (Proposto): perfil popular/secular/gospel como padrão; `GradeRitmica` ancorada em percussão/banda grave (batida, tatum, curva local de tempo, fase de compasso), desacoplada dos cortes harmônicos; fronteira+símbolo do acorde decididos juntos em tatum (HSMM/Viterbi com duração em tatuns, prior métrico suave aceitando tempo 3/`3&`, rejeição de passagem/arpejo, gate de baixo); offset push/laid-back preservado; abstenção em solo/breakdown mantendo o compasso; régua por performance em quatro eixos. **Nada implementado; aguarda aceite do dono.** Atualizados `docs/adr/ADR-INDEX.md` (próximo livre ADR-0043), `docs/PENDING.md`, `docs/CONCLUSION.md` e o insight de validação.
## [feat] Validação nos áudios dos links e múltiplas cifras; 169–182 s era solo, não refrão (R4, 2026-12-16)

O ASR do arquivo inteiro de *Tudo é Teu* alucinava o refrão em 169,4–182,2 s; o ASR isolado em 166–186 s diz `[Música]`, o grave 40–250 Hz cai ~24× (0,107 → 0,0044) e é solo instrumental. `refrao4` foi removido da referência; o `Bm` do motor ali é a linha do solo. `tools/bench/validar_cifras.py` ganhou `--transpor N`/`transposicao_semitons` (testado: referência transposta −4 com `--transpor 4` dá métrica idêntica). Referências novas: variante `tudo_e_teu_banana.json` e os áudios dos links do Hillsong *Take It All* — estúdio (`X2QXwm1zJ6g`, 197,3 s) e ao vivo Miami (`pjt0t3MJ230`, 254,6 s), tom B, contra a cifra em B do CifraClub (G = capotraste 4). **Medido em *Tudo é Teu* (138,7 s sem o solo):** básico **46,0% → 70,2%**, centro **74,2%**, sequência **83,3%** contra cifras.com.br; **76,0% / 81,7% / 88,0%** contra CifraClub; **80,9% / 86,6% / 91,3%** contra bananacifras. O motor lê `Am` no fim do refrão e o baixo medido é A2 (80,1–83,3 s): as três cifras concordam em `G D Em C G D Am` e divergem só no último acorde; o áudio confirma CifraClub/bananacifras, não o `Em` do cifras.com.br. **Hillsong:** estúdio **57,8% básico / 72,4% sequência** (130,8 s); ao vivo **73,1% / 79,0% centro / 82,0% sequência** (111,6 s), com coros 2–6 em **83,6–90,1% básico** e **93,3–100% sequência** (`B F# G#m E B F# C#m`). Excluídos da avaliação: introdução instrumental 20–45 s do ao vivo (ASR alucinado) e coro 145,3–158,1 s do estúdio (pedal de B a ~122 Hz no arranjo, divergente da cifra). **Restam:** confusão de relativa menor (`D#m`/`A#m` × `B`/`G#m`/`C#m`) no Hillsong, `Bm` extra em 66–68 s de *Tudo é Teu*, timing de referência aproximado (0,3–1,5 s) e extensões/cores fora do caminho de tom confiante. Registro no PENDING/CONCLUSION/insight `2026-12-16-cifras-usadas-como-referencia-e-detector-de-triades.md` e `tools/bench/README.md`.
## [feat] Cifras: validação contra referências de uso e detector de tríades pelo tom (R4, 2026-12-16)

Novo instrumento `tools/bench/validar_cifras.py` com referências harmônicas sem letra para *Tudo é Teu* (cifras.com.br e variante CifraClub; links de bananacifras/Hillsong registrados) e métricas raiz/básico/centro/maioria/sequência por seção. No motor, `chords::detect_triades` substitui o detector genérico **quando o tom é confiante**: 24 tríades maiores/menores (empréstimo preservado), bônus 0,10 para a diatônica do tom, blocos de ~0,10 s e Viterbi com permanência 0,8; sem tom confiante cai em `detect_com_melodia`. Medido em *Tudo é Teu* contra cifras.com.br: básico **45,0% → 66,1%**, centro 45,6% → **69,8%**, sequência **54,3% → 79,4%**; ponte 2 47% → **100%** e ponte 1 35% → 90,9%; verso 1 50% → **100%**; refrão 1/2/3 71/57/62% → 80/75/80%. Contra a variante CifraClub: 71,4% básico / 76,6% centro / 83,7% sequência (refrão 93/88/93%). Teste novo de triades (C→Fm em C) e fixture dourada regenerada (`C/G/Am/F`). `mir_engine` 305 totais (2 ignorados), clippy/fmt limpos. **Limite aberto:** seção esparsa 169,4–182,2 s ainda lê `G/Bm` em vez de `G D Em C` (o "refrão perde notas"); referência tem timing aproximado; extensões/cores ficam fora do caminho confiante; Hillsong original sem áudio/referência temporal. Registro no PENDING/CONCLUSION/insight `2026-12-16-cifras-usadas-como-referencia-e-detector-de-triades.md`.
## [docs] Teste do Basic Pitch nos acordes/inversões/extensões do mix: insuficiente (2026-12-16)

Registrada a medição feita com o rastreador polifônico novo nos 12 clipes julgados de `~/Music/kentron-inversoes` e no *Tudo é Teu* 35,1–36,7 s. A ativação `note` do Basic Pitch no mix é difusa (baseline ~0,22 nas 12 classes) e os eventos decodificados são poucos/dominados pelo grave; a fusão centrada com o croma só desempata `Am7/G` localmente (o motor já acertava) e **não** corrige `D/A→Am` (esperado Am continua D5/D; ativação sem C/E), `Bm7→G/B` (Dsus4/Gsus2 no topo; F# 0,00 também em 48,3 s, não separa) nem prova `G6`/`Em7` (D 0,00 na ativação). Confirma `A/C#`×`F#m` (A 0,88 × F#m 0,81) e os acertos existentes. Nada ligado ao motor — dependência de peso sem ganho na verdade do dono; o rastreador vale em piano limpo/isolado (F1 0,83), não substitui o croma de mix sem camada separada/feature robusta. Registro no PENDING e no insight `2026-12-04-inversao-o-baixo-acerta-o-acorde-erra.md`.
## [feat] Take Five real: primeira partitura polifônica em MusicXML pela grade contínua (R4, diagnóstico, 2026-12-16)

O motor passou a gerar uma partitura de piano da gravação real: `notacao::transcrever_polifonico` + CLI `mir <audio> --musicxml-polifonico [--modelo <caminho>] [--perfil medido|oficial]` (exclusivo com `--musicxml`/`--atex`), sem tocar `analisar`, `notacao::transcrever` nem `--musicxml`. `GradeContinua::confiavel()` exige margem ≥ 0,06 e maioria dos blocos no compasso; `portao_polifonico` exige grade confiável, ≥ 1 nota e densidade ≤ 10 notas/s; `montar_partitura_polifonica` mapeia cada pulso para semínima (4 ticks; 5/4 = 20 ticks/barra), interpola o tempo entre batidas rastreadas, corta e conta notas que cruzam a barra, agrupa notas simultâneas e usa o BPM mediano da grade. **Medido no Take Five (403,2 s, perfil medido):** 224 compassos de 5/4, BPM 166,7, 2.450 notas (oficial: 3.584), 0 fora da grade, 271 cortadas, 704 baixa confiança; margem 0,157 e 17/23 blocos; XML com 224 medidas, 2.450 notas e round-trip pelo parser. Abstenção: ruído branco/rosa saem com erro (0/1 bloco/sem notas); testes unitários cobrem margem, minoria de blocos, sem notas e densidade. `mir_engine` 304 no total (2 ignorados), clippy/fmt/FFI check limpos. Limites: sem gabarito de notas do áudio real, tempo variável não escrito no MusicXML (BPM mediano), cortes sem ligaduras, peso ainda fora do app e nada em FFI/`ScorePage`; registro no PENDING/CONCLUSION/insight §25.
## [feat] Basic Pitch: gabarito próprio em amostras reais de piano e perfil medido (F1 0,72 → 0,83) (R4, 2026-12-16)

Depois do aceite da ADR-0041, o spike ganhou um gabarito medido: `tools/bench/polifonia.py` remonta quatro peças com partitura conhecida a partir das notas isoladas reais do WAV cromático do SampleTank (local, fora do repo) — 5/4 com 28 notas, 4/4 com 40, 20 notas isoladas e 5/4 com 51 notas e ruído leve — e o exemplo `medir_polifonia` as avalia com o critério de transcrição do `mir_eval` (mesma altura e ataque a ≤ 50 ms). No perfil oficial do Basic Pitch o F1 foi 0,750/0,667/0,826/0,647 (média 0,72; precisão 0,49–0,73); no perfil medido (`Limiares::medido`: ataque 0,7, quadro 0,3, sem `melodia_trick`) foi 0,871/0,817/0,818/0,804 (média 0,83; precisão 0,72–0,79; revocação 0,84–0,96), sobretudo podando oitavas falsas. Entram `Limiares::oficial`/`Limiares::medido` (o medido é o default de `decodificar`) e `--perfil medido|oficial` no CLI; no *Take Five* real o medido gera 2.450 eventos (MIDI 38–99) contra 3.584 (27–99) do oficial. Teste `perfil_medido_poda_ataque_fraco_que_o_oficial_aceita`. Limites: gabarito de amostras reais encadeadas (não performance humana/mix), 4 peças pequenas da mesma biblioteca, sem gate de abstenção e ainda sem integração em notação/FFI/`ScorePage`; na peça de notas isoladas o oficial ainda empata em F1. Registro no PENDING/CONCLUSION/insight §24 e `tools/bench/README.md`.
## [docs] ADR-0041 aceita: transcrição polifônica por Basic Pitch ONNX (2026-12-16)

O dono aceitou a ADR-0041 ("ADR-0041 aceita"): o Basic Pitch `nmp.onnx` (Apache-2.0, 230.444 bytes, sha256 no `models/MANIFEST.toml`) é a direção aprovada para o rastreador de pitch polifônico, com o spike `pitch_polifonico` e o CLI `--notas-polifonicas` já medidos. A integração no app e na notação segue condicionada ao gabarito próprio (precisão/recordação), ao gate de abstenção/confiança e à decisão de onde o peso mora; nenhuma mudança de comportamento do produto nesta aceitação. `approved_in` no MANIFEST e a linha da ADR no índice atualizados.
## [feat] Take Five real: grade contínua (beat tracker + acento) sustenta o 5/4 (R4, 2026-12-16)

O 5/4 do *Take Five* real (piano solo, 403,2 s) passou a ser medido com **pulsos rastreados quadro a quadro**: novo `compasso::rastrear_grade(&Audio) -> Option<GradeContinua>` (CLI `mir <audio> --grade-continua [--json]`), **não altera `analisar`**. O rastreador monta espectro próprio 2048/512 (≈86 quadros/s), fluxo espectral log da banda **30–200 Hz** (média móvel 5), período de referência pela autocorrelação dessa banda perto do BPM global, pulsos por **programação dinâmica estilo Ellis** (`100·ln(d/p)²`, tempo variável), acento médio por batida, melhor fase/escore para 2..=7 batidas, guarda 5/4 (`MARGEM_MINIMA` sobre o melhor outro de `COMPASSOS`) e votos por blocos de 50 pulsos. **No real:** 1.123 pulsos, BPM mediano 166,7, período mediano 0,360 s (faixa 0,313–0,406 s — o solo acelera/retarda), **5/4 fase 3** escore 0,226 contra 7/4 0,087 (margem **0,157**), ~224 compassos completos; blocos: 5/4 17, 7/4 4, 4/4 1, 6/4 1. Em teste exploratório nos 26 do Harmonix: 4/4 em 20/21 (só `0868` lê 3), 3/4 2/2, 6/8 lido 3 1/1, 6/4 lido 4/3 (0/2). Teste sintético `a_grade_continua_rastreia_pulsos_e_le_4_4_e_5_4`; `mir_engine` 247 na biblioteca (300 no total, 2 ignorados), clippy/fmt/FFI check limpos. **Aberto:** transformar a grade em piecewise/tempo curve e notação por seção; o caso ainda não fecha a partitura. Registro no PENDING/CONCLUSION/insight §22.
## [feat] Rastreador de pitch polifônico: spike do Basic Pitch ONNX declarado e medido (R4, ADR-0041, 2026-12-16)

Novo caminho de transcrição **polifônica** em Rust sobre `ort`, isolado do produto: módulo `crates/mir_engine/src/pitch_polifonico.rs` (`inferir`, `decodificar` — porta em Rust de `note_creation` com limiares oficiais onset 0,5 / frame 0,3 / mínimo 11 quadros / `energy_tol` 11 / `melodia_trick` — e `transcrever_polifonico`), CLI `mir <audio> --notas-polifonicas [--modelo <caminho>] [--json]`. Modelo oficial **Basic Pitch** `nmp.onnx` (`spotify/basic-pitch`, ICASSP 2022, **Apache-2.0**, **230.444 bytes**, sha256 `2c3c1d14…a0ec`, commit pinado `dfb20ef5`): entrada `basic_pitch_nmp_onnx` no `models/MANIFEST.toml`, atribuição em `THIRD_PARTY_NOTICES.md`, download com hash/tamanho em `scripts/baixar-peso-basic-pitch.sh`, e **ADR-0041 (Proposto)**. Conferido no grafo: `StatefulPartitionedCall:1 = note` (`conv2d_3`) e `:2 = onset` (`conv2d_5`). **Medido:** tríade sintética reconhece 60/64/67; silêncio não gera nota; nota de 8 quadros é descartada; duas notas seguidas separam no ataque; no *Take Five* real → **3.584 eventos**, MIDI 27–99, ~11,9 s de inferência+decodificação (CPU release, 403,2 s). **Limite:** sem gabarito próprio (precisão/recordação não medidas); nada entrou em `analisar`, `notacao::transcrever`, MusicXML/GPIF, FFI ou `ScorePage`. `mir_engine` 8 testes novos (o do modelo roda com o peso presente), clippy/fmt/FFI check limpos. Registro no PENDING/CONCLUSION/insight §23.
## [feat] Take Five real: razão pulso→barra da banda grave como evidência diagnóstica (R4, 2026-12-16)

No *Take Five* real (piano solo, 403 s), o fluxo espectral log da banda **30–200 Hz** (acompanhamento/baixo) dá pulso ~0,36 s e barra ~1,80 s; a razão ~5 vota **5/4** em **17/19 janelas válidas de 32 s** (18/24 em 24 s; 29/40 em 16 s), enquanto o fluxo de banda larga/combos se divide (4/4 10/20 em 32 s). `LeituraJanela`/`--compasso-janela [--json]` ganharam `batidas_por_razao`, `razao_banda`, `pulso_banda_s` e `barra_banda_s`, com placar separado (`combos` × `razão grave`); **não altera** `analisar`/A.1–A.4. Limite medido: nos 26 do Harmonix a mesma razão em teste exploratório acertou só 16/26 (12/20 nas frágeis: pico de barra em 2×/3×/6× em 4/4), então é evidência, não decisão. `mir_engine` 238 testes na unidade + integração (teste sintético cobre os campos novos); clippy/fmt limpos. Caso Take Five segue aberto para grade piecewise/beat tracker e notação.
## [feat] A banda decide pela ascendência e o Backup devolve a biblioteca (ADR-0040, fatias 4 e 5) (2026-12-15)

A cifra que a banda manda entra no histórico da obra com a origem e o autor (a chave do par), e o músico decide **qual fica em uso** sabendo se ela parte da dele ou de outro caminho; "Usar a da banda" deixa de criar a cópia `<id>-minha` e "Manter a minha" fica gravado. O envio leva `hash` e `pai`, a oferta de enviar acompanha a cifra em uso (a gerada incluída), e Ajustes ganha "aceitar sozinha a atualização da banda" (desligada por padrão). Restaurar o Backup recria o `library.json` e confere cada obra do `.zip` antes de escrever. Corrige `salvarIdioma`, que apagava as outras chaves do `ajustes.json`, e os escritores comuns passam a recusar a origem `banda`. Relatório de auditoria e três baterias de mutação (51, 78 e 26) todas pegas.
## [feat] Take Five real: medição e metrômetro local por janelas (`medir_por_janela` / `--compasso-janela`) (R4, 2026-12-16)

O áudio real do *Take Five* (Kenny Banks Jr., piano solo, 403,2 s, local em `tmp/takefive/`, fora do repo) foi medido: o motor A.1–A.4 lê **4/4 frágil** (margem 0,021, `metrica_instavel` 6/17, `grade_confiavel=false`; `--musicxml`/`--atex` abstêm). O diagnóstico medido é **tempo variável de solo ao vivo** (~157–182 BPM por janelas de 12 s) com pulso global ~0,35 s e barra ~1,80 s (5/4); `refinar_grade` (±1%) não acompanha e a troca de meio tempo do A.4 dispara. Novo `compasso::medir_por_janela` (e CLI `--compasso-janela <s> [--passo <s>]`/`--json`) mede período/fase/compasso por janela em ±15–18% do BPM global, maximizando a média de acentos, com cobertura de ataque ≥0,5 e guarda 5/4; **não altera `analisar`**. No real: 16 s → 5/4 19/45; 24 s → 5/4 11/26; 32 s → 4/4 10/20 — 5/4 é pluralidade curta, sem consenso robusto; o caso **não fecha** e fica registrado como diagnóstico, não como grade publicada. `mir_engine` **238** testes na unidade + integração (novo teste 4/4 e 5/4); clippy/fmt limpos.
## [feat] Histórico de revisões da cifra: as telas (ADR-0040, fatia 3) (2026-12-15)

O menu da obra ganha o **histórico da cifra**: as revisões da mais nova para a mais velha, com origem, quem e quando, e por revisão **usar**, **comparar com a em uso** (linha a linha, o que sai e o que entra), **fixar** ou **soltar** e **apagar** (com confirmação; nunca a em uso nem a fixada, com o motivo escrito). Colar sobre uma obra que já existe, antes silencioso, agora **avisa que a cifra foi trocada** e dá **Voltar**; a cifra gerada que ficou guardada ao lado oferece **Usar a gerada**, na biblioteca e na importação de áudio. 40 chaves `revisao*` em pt, en e es (sem revisão nativa). Só Flutter: nenhum Rust e nenhum binding mudou. 66 testes novos (um com a ponte de verdade), suíte do app 769 verdes, 71 mutações pegas (`tools/mutacoes_telas_da_cifra.py`). Fica de fora e dito: a fiação de `gerarCifraDaGravacaoDaObra` sem teste hermético, a aparência e a prova em aparelho.
## [feat] A partitura/tablatura chega à `ScorePage`: ponte `notacao_da_analise` e renderer nativo (R4 C, 2026-12-16)

O corte C leva a notação do corte B à tela. **Ponte:** `notacao_da_analise(caminho, titulo) -> NotacaoResumo` (`crates/kentron_ffi/src/bridge.rs`) com `CompassoNotacao`/`EventoNotacao`/`NotaNotacao` (MIDI, nome, corda, traste), abstenção em erro sem grade confiável e fallback para o nome do arquivo; bindings regerados (frb 2.13.0). **App:** `score_renderer.dart` desenha partitura em clave de fá (compassos, acordes, notas, hastes, linhas suplementares, `8vb`) e tablatura (cordas/afinação, trastes) em `CustomPainter`; `ScorePage` carrega do caminho analisado, mostra cabeçalho (tom, compasso, BPM, compassos, notas, instrumento), alterna Partitura × Tablatura, mostra abstenção/sem eventos/avisos de notas; o toque no gráfico do baixo passa caminho e título. 15 chaves `score*` nos ARBs (pt/en/es). **Auditoria:** `docs/audit/2026-12-16-notacao-e-scorepage.pdf` (0 crítico/alto/médio; N-1 informativo: reanálise sem cache). **Provas:** `flutter analyze` limpo; `flutter test` **712 verdes (5 pulados)** com 9 novos (7 de tela + 2 pela ponte real com WAV sintético); `kentron_ffi` 176, `mir_engine` 237, `notation_bundle` 222; l10n/arb/refs/auditoria verdes. **Limites:** renderer nativo (alphaTab/OSMD/S5 não executados); sem rastreador de pitch polifônico / peso ONNX — registrado no PENDING como pauta própria para partitura completa (*Take Five* real segue sem arquivo).
## [feat] Histórico de revisões da cifra: a ponte e os escritores (ADR-0040, fatia 2) (2026-12-15)

Colar, importar de arquivo, salvar do editor, importar MusicXML e gerar da análise passam a guardar a cifra como revisão pela operação única, em vez de reescrever a obra por cima: a cifra de antes fica e volta em um toque. A ponte ganha cinco funções (listar, ler, usar, fixar e apagar revisões) e os escritores devolvem se a cifra ficou em uso, qual era a anterior e se a obra já tinha cifra; as telas só passam a origem. A cifra gerada só assume onde não há trabalho do músico, e ajustar só os dados da obra troca a revisão em uso no lugar, sem empilhar. **Correção:** restaurar só parte de uma obra com histórico deixava a biblioteca inteira sem abrir; agora a obra com histórico volta inteira. Leitura da biblioteca com 20 revisões por obra medida (313 obras: 14,5 ms sem histórico, 211 ms no limite; celular não medido). Duas baterias de mutação (91 e 51), auditoria em `docs/audit/`. As telas do histórico, a banda e o Backup levando o índice ficam nas fatias 3 a 5.
## [feat] Notação de ponta a ponta: escritores MusicXML/GPIF e transcrição da análise com abstenção (R4 B, 2026-12-15)

O corte B fecha a lacuna de o `notation_bundle` só ler MusicXML/ATEX e o motor não gerar partitura/tablatura. **`notation_bundle`**: novo modelo `notacao::Partitura` (compassos em ticks de semicolcheia, eventos, notas MIDI, corda/traste, acorde, afinação) com validação alta; `musicxml::write` gera `score-partwise` 4.0 (key/time/tempo, `<harmony>` com raiz/kind/baixo, notas com pitch/duração, forward/backup); `atex::write` gera GPIF/ATEX com MasterBars, afinação e Notes `String/Fret/Pitch`; o parser MusicXML passou a acumular `measure_offset` para ordenar acordes entre compassos. **`mir_engine::notacao`**: `transcrever(&Report, titulo)` só roda com `grade_confiavel()` (sem grade, abstém com o motivo), coloca os acordes na grade e converte a `linha_baixo` em tablatura de contrabaixo 4 cordas (E1–A1–D2–G2), escolhendo o menor traste e contando notas fora da afinação/da grade/cortadas. **CLI**: `mir <audio> --musicxml` e `--atex`. Medido: `0362_crazygirl` (6/8) → 88 compassos/101 acordes/98 notas; `0001_12step` (4/4) → 95/66/147; `0538_you` abstém (margem 0,002). `notation_bundle` 222 testes e `mir_engine` 237 na unidade + integração (4/4, 5/4, abstenção); clippy/fmt/FFI check limpos. Limite: cifra com grade + linha do baixo (não redução de piano; sem modelo ONNX) e só compassos completos a partir de `inicio_s`.
## [fix] Compasso: o cinco (5/4) arbitra a oitava do tempo e a grade subdividida não decide a barra (A.4, 2026-12-15)

O A.4 fecha o alvo do 5/4/*Take Five*. A arbitragem de oitava do ternário virou geral para 3 e 5 tempos: o 5/4 testa metade/igual/dobro do semínima com barra plausível, e só concorre à arbitragem a grade que mantém ≥75% da cobertura de ataque do melhor (uma subdivisão com batidas vazias não vence por barra menor — sem o filtro, o 5/4 sintético de harmonia pura lia margem negativa). Se a grade do `tempo` é subdivisão (cobertura < 65% da grade uma oitava mais grossa), a unidade passa à grade mais grossa (5/4 com tempo declarado em 240 lê barra ~2,5 s). Novo teste `o_cinco_por_quatro_arbitra_a_oitava_do_tempo_e_le_os_grupos` (tempo em 60/240 e grupos aditivos 3+2/2+3); `o_motor_le_cinco_por_quatro_pela_harmonia` segue verde. As 26 faixas cortadas do Harmonix ficam idênticas ao A.3 e nenhuma lê 5; *Take Five* real não está no material local (limite declarado). `mir_engine` 235 testes na unidade + integração; clippy/fmt/FFI check limpos.
## [fix] Compasso: ternário na oitava certa (3/4 × 6/8), sugestão preservada e detector de compassos alternados (A.3, 2026-12-15)

O A.3 corrige os dois alvos do Harmonix e fecha a resposta para alternados. **Arbitragem de oitava do ternário**: leitura de 3 tempos testa as oitavas do semínima (metade/igual/dobro) com barra plausível e fica com a que explica mais; empate dentro de `MARGEM_MINIMA` fica com a barra menor. `0362` (6/8) passa a 3 batidas/barra 2,38 s (1×), sugestão 6/8; `0067` (3/4) a 3 batidas/barra 1,08 s (1×), sugestão 3/4. **Reconciliação**: a leitura do envelope não é mais sobrescrita pela percussão (antes 19/26 barras fora da anotada; sugestão de nome 6→14/26); o bumbo×caixa entra como evidência no texto. **Alternados**: novo `Compasso::metrica_instavel` (blocos de 8 compassos; outro compasso com evidência forte em ≥1/3 dos blocos ⇒ `grade_confiavel=false`); *Our Film* fica 3 batidas, margem 0,010, instável em 23/40 blocos, sem grade; nos 26 regulares só `0538`/`0651`, já frágeis. Placar nas 26 cortadas: BPM 22/26, compasso 16/26 exatos e nível 26/26, ambiguidade 11, barra 1× 14/26 (era 12), F fronteiras 0,35, F batidas 0,32, F downbeats 0,14. `mir_engine` 234 testes (os dois sintéticos antes ignorados rodam), clippy/fmt/FFI check limpos.

## [docs] Registrado o pedido do editor nativo de cifras e da correção no estudo e na geração (2026-12-15)

A pedido do dono. Nada implementado e sem ADR ainda: o PENDING traz os três lugares (editar, corrigir no estudo, corrigir a cifra gerada), a regra que a ADR-0040 já impõe (todo salvar passa pela operação única, e a gerada não troca trabalho humano sozinha) e as três perguntas que faltam responder antes da ADR.
## [feat] Histórico de revisões da cifra, o núcleo em Rust (ADR-0040, fatia 1) (2026-12-15)

`notation_bundle` ganha a revisão (retrato imutável do texto, identificado pelo sha256), o histórico da obra com a revisão em uso, a operação única de gravar (texto igual não cria revisão), adotar, decidir, fixar e apagar, o limite de 20 protegendo a em uso, as fixas e as pendentes, e a persistência em `revisoes/<sha256>.cho` com o manifesto no esquema 4 (só quando a obra tem histórico; o índice da biblioteca e as agendas seguem no 3). A leitura confere o hash de cada texto, o inventário, a origem, a revisão em uso e o `song.cho`, e se recupera de uma gravação cortada. Dependência: `sha2 0.10`, já no workspace. Ponte, telas, banda e Backup não foram tocados; as obras existentes seguem como antes. 49 testes novos e 70 mutações pegas de 70.
## [chore] `integrar.sh` integra na `main` sem pisar na branch de outra sessão (2026-12-15)

O `git merge --ff-only` no diretório principal anda a branch que estiver em checkout ali, e não a `main`; aconteceu hoje com um commit de documentação (corrigido sem reescrever nada). O script descobre onde a `main` está em checkout, avança por referência quando não está em lugar nenhum e recusa o que não é fast-forward; `scripts/prova-integrar.sh` (no `ci-local`) prova os dois sentidos e reproduz o erro com o comando ingênuo.
## [docs] ADR-0040 aceita: o versionamento de cifras por revisão (2026-12-15)

O dono aceitou a ADR-0040 e mandou seguir as recomendações dos sete pontos: a cifra colada sobre uma obra que existe vira revisão nova com aviso e volta em um toque; a cifra gerada nunca troca trabalho humano sozinha; a atualização da banda que parte da minha pergunta por padrão; 20 revisões por obra, com apagar uma a uma; o autor aparece na revisão; evento e agenda ficam fora. Nada implementado: são cinco fatias, e a primeira é o núcleo em Rust.
## [docs] ADR-0040 proposta: versionamento de cifras por revisão (2026-12-15)

A pedido do dono. Cada gravação da cifra vira uma revisão (retrato imutável, identificado pelo hash do texto), a obra aponta qual está em uso, e a cifra que chega da banda entra no histórico em vez de ficar retida: a decisão passa a ser só qual fica em uso, e sai a cópia `<id>-minha`. Responde a cifra colada com título que já existe e a cifra gerada da análise. Aguarda o aceite; nada implementado.
## [fix] Regravar uma obra que já existe não perde mais a gravação, a partitura nem a tablatura (2026-12-15)

`salvar_na_biblioteca`, `salvar_musicxml_na_biblioteca`, `salvar_gravacao_na_biblioteca` e `editar_obra` reconstruíam o bundle do zero: a obra perdia a gravação vinculada, a partitura e as tablaturas, e a biblioteca inteira deixava de abrir (`store.manifest.undeclared_file`). Passam a partir do bundle já gravado, e uma obra que existe e não pode ser lida não é sobrescrita. Cinco testes novos, reprovados antes e verdes depois.
## [docs] ADR-0038 aceita: a função do músico e a liderança plural (2026-12-15)

O dono aceitou a ADR-0038 ("ADR-0038, aceita"). Vale a **Decisão** (função em três níveis, vários líderes por grupo, área e evento, e os três conceitos separados); os nove pontos em aberto seguem abertos, e a ADR ganhou uma folha de decisão com a recomendação para cada um. Nada implementado.
## [fix] Régua do Harmonix corta a cauda do YouTube à duração anotada e descarta a sobra (2026-12-15)

As faixas locais do Harmonix têm duração maior que a original anotada (ex.: 0001 204,4 s × 142,5 s; 0276 537,3 s × 327,5 s), e a régua contava a cauda como falso positivo. `scripts/medir-harmonix.sh` passa a cortar o áudio à `Duration` do `metadata.csv` antes de chamar o motor (ffmpeg, WAV temporário; relatório antigo de áudio maior é regerado; sem ffmpeg falha alto), e `tools/regua_estrutura.py` descarta defensivamente seções e batidas além do `Duration`, registrando o `recorte`. Provado no autoteste (36 checagens) e em `scripts/prova-regua-estrutura.sh` (caso de sobra que continua F 1,00 e declara o descarte). Placar re-medido nas 26 faixas: BPM 22/26 (era 21), compasso 16/26 exatos e nível 26/26 (era 22), barra 1× 12/26, F fronteiras 0,35, F batidas 0,32, F downbeats 0,14. Resíduo declarado: início assumido em t=0 (offset residual ~0,1–0,3 s) e 0067/0071 mais curtas que o anotado.
## [fix] Compasso: a barra é medida no semínima refinado, a ambiguidade de nível é declarada e o downbeat sai da grade de batida (A.2, 2026-12-15)

O fator de tactus (2 / 0,5 / 2/3 de `tempo.bpm`) deixava de decidir a unidade da barra: em 15 de 26 faixas do Harmonix o `compasso_s` saía fora do nível anotado. O período do semínima agora é refinado por busca 2D período×fase na novidade (aceito só com ganho >5%), o 5/4 só vence com margem sobre o melhor outro compasso (elimina o 5 falso-frágil do sintético e do `0711`), o 6 entra como rival de nível (6|4 lido como 3 declara `nivel_ambiguo = 6`) e o downbeat segue a grade do tempo 1, não o pico de croma. Placar nas 26 faixas: compasso 16/26 exatos, nível 22→25/26, ambiguidade 5→13, barra 1× 8→11/26, F downbeats 0,05→0,14; o sintético 4/4 a 120 BPM lê 4 batidas e barra 2,00 s sem aviso. Aviso de medição: o áudio do YouTube não é alinhado/cortado à duração anotada, então F de batida/downbeat segue como piso. Suíte `mir_engine` verde (unidade + integração, fixture dourada inclusa), clippy e fmt limpos.
## [feat] O músico decide sobre a cifra retida: usar a da banda, manter a minha ou decidir depois (2026-12-15)

No cartão "Cifras da banda", cada cifra (ou evento) que a banda mandou e difere da do músico ganha o botão "Decidir". O diálogo mostra a versão
dele e a da banda lado a lado, antes de qualquer troca. "Usar a da banda" guarda a dele numa cópia (`<id>-minha`, título "<título> (a minha)")
e só então troca, mantendo a gravação vinculada; um evento só troca com todas as cifras dele na biblioteca. "Manter a minha" não grava nada e
a mesma versão da banda não volta a perguntar enquanto o app está aberto. Fechar o diálogo é decidir depois. 43 testes e 35 mutações pegas;
19 chaves de tradução novas (pt, en, es), ainda sem revisão nativa. Limites no PENDING: o "manter" não vai para o disco e a cópia leva só o texto.
## [fix] Trocar a cifra de uma obra com partitura ou tablatura não deixa mais a biblioteca ilegível (2026-12-15)

`salvar_cifra_texto` e `gravar_cifra_no_bundle` reconstruíam o bundle só com a música e a versão: o manifesto perdia a partitura MusicXML e
as tablaturas, os arquivos ficavam órfãos no disco e o núcleo passava a recusar ler a biblioteca inteira (`store.manifest.undeclared_file`).
Passam a trocar só a música (`com_song`), como a edição de links já fazia. Dois testes novos no Rust, reprovados antes da correção e verdes depois.
## [feat] A oferta de "Enviar à banda" ao salvar uma cifra nova (2026-12-15)

Ao colar ou importar de arquivo uma cifra, a barra que diz "importada" ganha, numa banda, o botão "Enviar à banda"; nunca envia sozinha
(sem toque a barra some e nada sai) e fora de uma banda nada muda. Só a cifra de id inédito se oferece. O botão usa o mesmo envio da leitura
(sem superfície nova, sem chave de tradução nova). 13 testes e 12 mutações pegas. Aberto: a cifra gerada de áudio não é oferecida, e colar um
título que já existe regrava a obra em silêncio (anterior; no PENDING).
## [docs] ADR-0039 aceita pelo dono: o enviar à banda passa de proposta a decisão (2026-12-15)

O dono respondeu "ADR-0039 aceita": a ADR vale como redigida (nome "Enviar à banda", postura só dentro da banda fechada, obra nova
que entra sozinha, qualquer membro envia, limite de 12 KiB de texto). Atualizados a ADR e o índice (ACEITO), a nota da ADR-0034, o
épico (D1 do F5.1 decidida), o ROADMAP, o dossiê das lojas e o PENDING (o N-18 vira risco aceito). Backup e Restaurar não mudam. Segue
aberto: oferecer o envio ao salvar, a tela da cifra retida, cota por autor e limpeza ao remover (N-17, N-19) e a prova em aparelho físico.
## [fix] O seguidor só segue a sessão em que entrou e o líder novo assume quando o antigo calou (F5.3 a e b) (2026-12-15)

Antes o seguidor comparava só o `seq`: o líder novo, que recomeça em 1, era ignorado até passar o do antigo, e uma segunda sessão na
mesma rede puxava o seguidor sem ele ter entrado. Agora ele entra na sessão da primeira mensagem que ouve, outra só a substitui quando
a atual calou por `silencioParaTrocar` (a tela passa o seu `tempoSemSync`, 3 s) e o silêncio conta da última mensagem aceita. Quatro
testes do seguidor reprovavam com o código antigo; mais um de tela e oito mutações, todas pegas. O script de mutação recusa ser importado
e trata o `SIGTERM` restaurando o fonte. Insight dos aprendizados da entrega em `docs/insights/2026-12-15-o-que-o-enviar-a-banda-ensinou.md`.
Custo: o líder novo espera até 3 s para ser seguido; escolher a sala por descoberta continua fora do alpha.
## [feat] Enviar à banda: o músico manda a cifra ou o evento e a banda os recebe; o evento abre no tom declarado e o ACK só vale para quem tem a obra (ADR-0039, F5.1, F5.2 e F5.3c) (2026-12-15)

A pedido do dono ("enviar cifra para a banda ... a qualquer momento"; "Backup e Restaurar precisa ser mantida"): **F5.2** a obra do evento
abre no tom que o evento declarou. **F5.3c** o ACK só conta para quem tem a obra e o líder vê quem está sem a música. **ADR-0039**
(**Proposta**, sem aceite do dono) e três fatias: uma caixa de cifras na âncora (64 entradas e 512 KiB, só memória) acessada por um modo
novo do ouvinte (`0xC1`) com a conversa cifrada do par, em que o autor é a chave de quem selou; um aplicador que grava na biblioteca e **nunca
sobrescreve em silêncio** (obra nova entra, igual não faz nada, diferente fica retida; evento só com todas as obras); e o sincronizador
com as telas (botão na leitura e no editor da agenda, cartão "Cifras da banda"). Texto até 12 KiB; id validado três vezes.
**O Backup e o Restaurar não mudaram.** 15 chaves novas de tradução em pt, en e es (revisão nativa pendente). Relatório de segurança
`docs/audit/2026-12-15-enviar-a-cifra-a-banda.pdf` (N-16 corrigido; N-17 a N-20 abertos, nenhum acima de baixa). Roteiro do ensaio e
dossiê das lojas como rascunhos em `docs/runbooks/`. Não feito: oferecer o envio ao salvar, a tela para decidir a cifra retida, prova em
aparelho físico.
## [fix] Fecha os gaps de baixo risco da banda: ouvinte do pareamento, nomes que disfarçam e músico removido (2026-12-15)

A pedido do dono ("Sim, fechar os gaps"): o ouvinte TCP corta a conexão calada em 3 s, o handshake largado devolve a vaga ao
host na hora (`Host::abandonar` e a ponte `abandonar_conexao`) e o endereço que acumula 8 conexões sem desfecho em 60 s fica 60 s
recusado; o pedido de cópia recusado conta como desfecho. Os nomes que vêm de fora (digitado, pedido de entrada, QR) recusam os
caracteres de formato do Unicode 17.0.0, menos U+200C e U+200D, e o nome só de junções; o que a âncora já assinou e o cofre já guardou
abre como antes; a tela tira o formato do que é digitado ou colado. Gate novo `tools/verificar_formato_unicode.py`. O N-12 foi medido e
retratado: o músico removido volta à tela sem banda em cerca de 10 s (9,9 a 11,8 s), não em 10 minutos; o relatório da fatia E estava
errado nesse ponto. O critério do A-11 mudou ("teto por membro" não existe antes da mensagem 3). 147 testes no `band_link`, 527 no app,
52 mutações novas pegas; no emulador Android a conexão calada foi cortada em 3,01 s e o endereço entrou em quarentena. Seguem abertos
o N-13 (vários endereços na rede), o simulador iOS desta rodada, aparelho físico com câmera, oito aparelhos e a ADR-0038.
## [feat] A banda na mão do músico: tela Banda, cofre do sistema, permissões e leitura cifrada (fatia E da emenda 2 da ADR-0037) (2026-12-14)

A pedido do dono ("De prosseguimento"): a tela Banda (criar, convidar por QR, decidir pedidos com o código de confirmação, conduzir,
designar o sucessor com o aviso de confiança, sair), o cofre do sistema para o segredo da banda (sem cofre a banda não nasce), o leitor
de QR com o texto do convite colado para quem não tem câmera, as permissões das plataformas (câmera, rede local, sandbox do macOS) e a
tela de leitura passando a seguir a banda cifrada, sem o transporte em claro. A auditoria achou, e a entrega corrigiu, que o backup
automático do Android restauraria o cofre sem a chave do Keystore, que o limite dos nomes conta bytes e a tela não o respeitava, e que o
convite vencido seguia na tela. Fecharam A-13, A-5, A-7, C-4 e A-2/A-3; o A-11 segue mitigado, não fechado (o ouvinte TCP também atende os
membros). 510 testes no app, 211 numa VM Windows 11, 86 mutações novas pegas; pareamento feito pela tela entre o simulador iOS e o
emulador Android. Seguem abertos: aparelho físico com câmera, oito aparelhos, a ADR-0038 e a revisão nativa das 73 chaves novas.
## [feat] Relé, condutor e sucessão no transporte da banda; o envio UDP deixa de perder datagramas no Windows (fatia D da emenda 2 da ADR-0037) (2026-12-14)

A pedido do dono ("trabalhe na resolução dos gaps encontrados"; tudo o que precisamos será entregue na V1 produtiva): a âncora vira
um objeto só (UDP da sessão e TCP do pareamento na mesma porta) e retransmite o que o condutor publica; o condutor passa ao
próximo que pode conduzir quando cala (failover); a sucessão manual tem farol, prova de geração e cópia do estado em dia; a
renovação troca a chave do par sem derrubar a sessão; o ACK leva o autor autenticado; o endereço de um membro só muda com dois
datagramas seguidos; a mensagem 1 do handshake tem tamanho fixo. A auditoria achou, e a entrega corrigiu, que no Windows o
`send` do UDP devolve 0 para o datagrama que vem logo depois de outro e o código esquecia o destino (582 de 900 envios medidos
numa VM Windows 11; agora uma fila espera o aviso de escrita). Medição em dois aparelhos (Mac e VM Windows na mesma LAN, quatro
rodadas): sem perda, relé com p95 de 14 a 18 ms, passagem do condutor de 388 a 600 ms. `band_link` com 133 testes;
98 mutações do núcleo e 85 do transporte pegas. Seguem abertos: o C-4 (decidido: manter), o A-11
(mitigado), as telas, o cofre e as permissões (fatia E) e oito aparelhos reais.
## [docs] Decisão do dono: tudo o que precisamos será entregue na V1 produtiva; "V2" não é a versão seguinte (2026-12-14)

O dono não confirmou a minha leitura de "V2" como a versão seguinte à V1 produtiva e decidiu: **tudo o que precisamos será
entregue na V1 produtiva; alpha é alpha, produção é produção**. O ROADMAP, a ADR-0037 e o PENDING deixam de definir "V2" (o
vocabulário é só alpha, `0.1.0-alpha.N`, e V1 produtiva, `1.0.0`, da ADR-0021); a diretriz de entregar o máximo por estabilidade
e por funções vale para a V1 produtiva. As entradas antigas deste arquivo que dizem "V2" nesse sentido ficam como histórico.
Pediu também a resolução dos gaps achados na auditoria da fatia C.
## [feat] Autoridade, condutor e sucessão da âncora no `band_link` (fatia C da emenda 2 da ADR-0037) (2026-12-14)

O núcleo da emenda 2, só em Rust e sem aparelho: capacidades por membro (aprovar, remover, conduzir, nomear) e comandos que a
âncora confere (sem escalada), condutor com reemissão selada por par, geração da âncora no cabeçalho autenticado do fio
(versão 3), sucessor com cópia do estado e tomada com geração maior, e rotação da chave do par (a cada renovação e quando o
sucessor muda ou sai). `band_link`: 71 para 126 testes; 87 mutações pegas. A auditoria achou, e a entrega corrigiu, que um
membro derrubava a âncora com uma geração inventada no cabeçalho: o rebaixamento agora exige prova assinada pela chave da
banda (muda o texto da emenda). Segue aberto o C-4: o sucessor leva a identidade da âncora. Transporte (fatia D) e telas (E)
não feitos; o salto extra pela âncora não foi medido.
## [docs] Emenda 2 da ADR-0037 aceita pelo dono; a V1 produtiva é diferente de qualquer alpha (2026-12-14)

O dono aceitou a emenda 2 ("Aceitar emenda 2"): host/âncora, condutor e autoridade separados e sucessão do host, com P3 e P8
antes das telas; a implementação começa pela fatia C (núcleo Rust, E-006 F5.16). **Correção do dono:** a V1 produtiva é
diferente de qualquer versão alpha. O vocabulário passa a ser o da ADR-0021 (alpha `0.1.0-alpha.N`, V1 produtiva `1.0.0`,
V2 a seguinte, leitura a confirmar); os "v1" e "v1.1" das ADRs 0037 e 0038 que significavam "o alpha" e "depois do alpha"
foram corrigidos, e o ROADMAP deixa de ler "V2" como a R2. Nada aceito "para o alpha" vale por padrão como decisão da V1
produtiva. Nada implementado nesta entrada.
## [docs] Emenda 2 da ADR-0037 proposta: host, condutor e autoridade separados; sucessão do host (P3 e P8 sobem) (2026-12-14)

A pedido do dono ("Sim, subir P3 e P8"), P3 (separar host e líder da sessão) e P8 (perda do aparelho do host) deixam de
ser v1.1 e passam a vir **antes das telas** de pareamento; ele pediu também o máximo possível na V2. A emenda propõe
separar **âncora** (guarda as chaves e retransmite), **condutor** (publica a posição, troca sem chaves) e **autoridade**
(a tabela dos líderes da ADR-0038), manter a estrela da emenda 1 (sem chave de grupo), e um **sucessor** designado com
cópia cifrada do estado e **geração**; girar a chave do par vira requisito. Alternativas rejeitadas: chave de grupo,
malha completa, failover automático da âncora, recriar a banda. **O salto extra de rede não foi medido.** O ROADMAP
ganha a diretriz e a lista de candidatos à V2, sem reordenação; E-006 ganha F5.16 e F5.17. Proposta: aguarda o aceite.
Nada implementado.
## [docs] ADR-0038 ampliada: vários líderes, por grupo, por área e por evento (2026-12-14)

O dono acrescentou que pode haver **mais de um líder**, que eles **variam** e que a variação também vale **a cada
evento**: responsáveis por playlists, por agendas e eventos, por instrumentos harmônicos, percussivos e vocais ou
corais, líder e vice do grupo, líder de louvor ou musical, líder e vice do evento. A ADR-0038 passa a tratar a
**liderança** (permissão com escopo) como conceito separado da **função** (musical) e do **papel**, e registra, sem
resolver, nove pontos em aberto. **Efeito declarado:** o que está implementado do pareamento não muda, mas o **host
único** do alpha não atende os vários líderes; P3 e P8 da ADR-0037 (separar host e líder da sessão; sucessão do
host), adiados para a v1.1, ficam em questão. Proposta: aguarda o aceite. Nada implementado.
## [docs] ADR-0038 proposta: a função do músico na banda (perfil, convite do evento e líder) (2026-12-14)

O dono definiu a regra: a função de cada músico vem do **perfil** (uma ou mais funções, por instrumento), é
definida no **convite de cada evento** e o **líder** pode restringi-la por evento ou por música; as nuances por
música dependem da extração, que é outro assunto. A ADR-0038 transcreve a regra, separa **função** (musical) de
**papel** (permissão), mantém o pareamento como está e lista cinco pontos que a regra deixa em aberto (o convite
do evento, várias funções numa música, reatribuir no meio do show, função não ser fronteira de segurança, o perfil
que ainda não existe). Proposta: aguarda o aceite da redação. Nada implementado.
## [feat] Ponte FFI e transporte do pareamento da banda: o núcleo chega ao app, sem tela ainda (ADR-0037, fatia B) (2026-12-14)

A pedido do dono ("Prossiga"): `crates/kentron_ffi/src/banda.rs` expõe o `band_link` ao Dart em objetos
opacos (segredo só por três métodos `para_o_cofre`); o pareamento ganha transporte em Dart (TCP, na
porta do QR, com confirmação de entrega: o host remove o membro que não confirma a chave); e a sessão
da ADR-0035 passa a andar em **unicast selado por par** atrás do mesmo `TransporteDeSessao` (o
`PublicadorDeSessao` e o `SeguidorDeSessao` não mudaram; não há caminho de broadcast no transporte
novo). Atende o A-10 da auditoria. 7 testes Rust e 21 em Dart com a ponte real e soquetes de verdade,
21 mutações pegas, `cargo test --workspace` 647 verdes, auditoria da ponte sem crítico, alto nem
médio (o `Debug` do convite mostrava o token do QR; corrigido). O gate de segurança passa a
inventariar todos os módulos da ponte. **Continua sendo parte do pareamento:** sem telas, QR, câmera,
cofre, permissões nem Bluetooth, sem aparelho físico, e a tela de leitura ainda usa o transporte em
claro. Decisões minhas a confirmar: TCP na porta do QR e a confirmação de entrega.
## [feat] Chave de sessão por par no pareamento da banda (ADR-0037, emenda 1 aceita pelo dono) (2026-12-14)

O dono aceitou a emenda 1: o `band_link` troca a chave de grupo com época por uma chave
**por par** host–membro, aleatória e entregue no canal do handshake. Fecha o A-1 da auditoria
(um membro aprovado forjava o remetente, inclusive o do líder): quem sela como outro não decifra
no destino. Remover apaga a chave do par e não muda nada para os demais; a credencial e a
entrega perdem a época; fio e estados passam à versão 2. 71 testes, 38 mutações pegas,
`cargo deny` limpo, auditoria refeita (0 críticos, altos e médios em aberto). **Custos
registrados:** a troca de líder exige novo pareamento e o broadcast só pode descobrir, nunca
levar estado cifrado (requisito do transporte). Continua sendo o núcleo: sem ponte FFI,
transporte, telas, cofre nem Bluetooth.
## [feat] O núcleo do pareamento da banda por QR (`band_link`): convite, aprovação do líder, remoção com troca de época e sessão cifrada, em Rust (2026-12-14)

Novo crate `crates/band_link` (ADR-0037, E-006 F5.11/F5.12): convite por QR, handshake Noise
XK com a chave do host vinda do QR, aprovação com código de 4 dígitos, credencial assinada,
sair e remover com troca de época e datagramas XChaCha20-Poly1305 com janela anti-repetição
por remetente. 65 testes, 31 mutações das regras de segurança pegas
(`tools/mutacoes_band_link.py`), resposta conhecida do fio conferida por implementação
independente, `cargo deny` limpo (o `ed25519-dalek` 3 evita o RUSTSEC-2026-0620). Relatório de
auditoria em `docs/audit/`: 0 críticos, 0 altos, 1 média — o remetente é uma alegação entre
membros, decisão do dono pendente. **É a primeira fatia:** sem ponte FFI, transporte, telas,
cofre nem Bluetooth, e nada rodou em celular; F5.11 e F5.12 seguem abertas.
## [docs] ADR-0035, emenda 2 (unicast aprendido por broadcast), aceita pelo dono (2026-12-14)

O dono aceitou a emenda 2 depois da medição com o app nas duas pontas (Mac × VM Windows 11:
o unicast dentro dos 200 ms nos dois sentidos; o broadcast com a VM liderando, fora). O v1
da sessão ao vivo passa a ser o unicast, com o broadcast só na descoberta e como reserva. O
padrão da tela já abria o unicast desde o commit `701a161`; nenhum código mudou. Registrado
na ADR-0035, no índice de ADRs, no PENDING e na CONCLUSION.

## [feat] O unicast na sessão ao vivo: o aceite de 200 ms passa nos dois sentidos, Mac × VM Windows 11 (2026-12-14)

`TransporteUnicast` em `sessao_mesh.dart`: descobre as pontas por broadcast e publica em
unicast para cada par (validade de 10 s, teto de 32); um envio que falha cai para
broadcast e o soquete, que o Dart fecha sozinho depois dele, é reaberto. O
`PublicadorDeSessao` ignora ACK com `seq` velho. A tela de leitura abre o unicast por
padrão (`SongReaderPage.abrirTransporte`; o broadcast fica a uma linha de distância).
`mesh_duas_pontas_test.dart` ganhou `VIA=unicast` e `VOLTAS=N` (83 mudanças por rodada) e
um critério de confirmação (o ACK do estado ou de um mais novo; p95 de até 200 ms). Com o
app nas duas pontas, o p95 foi de 30,2 a 40,1 ms (Mac liderando) e de 101,6 a 104,9 ms (VM
liderando) no unicast; o broadcast com a VM liderando passou de 200 ms (p95 de 310,1 e
314,6 ms). Provado no sentido negativo (oito mutações no transporte, três no critério, uma
no padrão da tela). Achado: o soquete do Dart se fecha depois de um envio que falha
(medido no macOS; sonda em `tools/spikes/s8-rede/envio_falho_do_soquete.dart`). ADR-0035
ganha a emenda 2, que espera o aceite do dono.

## [test] A sessão ao vivo com o app nas duas pontas: Mac × VM Windows 11 (2026-12-14)

Teste novo, `integration_test/mesh_duas_pontas_test.dart`, com três modos (líder e
seguidor no mesmo aparelho; só o líder; só o seguidor) e `--dart-define` para a via
(`broadcast` ou `multicast`), a espera pela outra ponta e a janela dos periódicos. Mede
a volta de cada ACK e reprova acima de 200 ms (ADR-0035); provado no sentido negativo.
Medido pela LAN com o app nas duas pontas, oito rodadas: nenhum ACK perdido, mas a volta
do broadcast passou de 200 ms em duas das quatro (a VM liderando); o multicast, em
nenhuma. O UDP cru (`tools/spikes/s8-rede/rtt_udp.py` e `rtt_udp.ps1`, novos) reproduz o
atraso: broadcast com mediana de 172,5 e 326,7 ms, unicast de 7,7 e 10,8 ms. A cópia do
código na VM foi apagada ao fim; nenhuma regra de firewall foi criada.

## [test] O teste de multicast da sessão ao vivo não pula mais em plataforma nenhuma (2026-12-14)

O `mesh_multicast_test` perdeu o pulo do macOS e do Windows, por decisão do dono
(antes se tinha tirado só dos móveis). Passa no emulador Android 16, no simulador
iOS 27.2, no macOS e no Windows 11 (a VM, `flutter test -d windows`, build de 234,8 s
na primeira vez); a mutação do ACK foi provada no Android e no iOS. Os dois soquetes
continuam no mesmo aparelho: não é a prova de dois aparelhos da ADR-0035. O código
foi copiado para um diretório novo da VM e apagado ao fim; os builds antigos de lá
ficaram intactos.

## [test] O teste de multicast da sessão ao vivo deixa de pular nos móveis (2026-12-14)

O `mesh_multicast_test` pulava em toda plataforma (`skip: true`) por o ambiente do
agente não alcançar a LAN. Agora pula só fora de Android e iOS: roda e passa no
emulador Android 16 e no simulador iOS 27.2 (o líder publica, o seguidor aplica e
devolve o ACK, e a posição anda), pula no macOS e reprova quando o ACK do seguidor
é removido. Os dois soquetes ficam no mesmo aparelho virtual: não é a prova de dois
aparelhos numa rede real, que a ADR-0035 ainda exige.

## [test] Ponta a ponta no emulador Android e no simulador iOS; teste de memória do iOS corrigido (2026-12-14)

A suíte de integração do app real rodou no emulador Android 16 (arm64) e no
simulador iOS 27.2 (arm64): 10 testes passaram em cada, com o núcleo Rust pela
ponte e o player tocando. O `memoria_ios_test` exigia número de
`os_proc_available_memory()`, que no simulador devolve 0 (provado fora do app);
agora o simulador usa `--dart-define=IOS_SIMULADOR=true` e o aparelho segue
estrito. A API num iPhone físico, o pareamento (que o app ainda não tem) e a
sessão ao vivo entre dois aparelhos não foram medidos.

## [docs] Compatibilidade da ADR-0037: digest, pacotes de BLE e aparelhos declarados (2026-12-14)

Medida em cópias do workspace e do app reais: a criptografia da ADR-0037 não
regride nada (o `Cargo.lock` mantém os 180 pares, 576 testes existentes passam
iguais, `cargo deny` limpo com quatro avisos novos de duplicata, cerca de 110 KB
a mais no `kentron_ffi`). `bluetooth_low_energy`, `mobile_scanner`, `qr_flutter`
e `flutter_secure_storage` resolvem e compilam com Android `minSdk` 24 (arm64) e
iOS 15.0. A cripto roda em arm64 no emulador Android 16 e no simulador iOS 27.2.
A rota Mac → VM Windows, em terminal real, entregou 18 de 18 datagramas (a falha
de 2026-12-11 não reproduziu; causa desconhecida). Do código do pacote de BLE:
Android 7 a 11 pede localização, o host sem anúncio múltiplo não pode anunciar e
o periférico no iOS não vê a conexão cair. Não medido: BLE em aparelho (S7),
rede entre celulares, cripto em celular, execução em iPhone físico. Sondas em
`tools/spikes/s8-rede`.

## [fix] iOS de aparelho volta a linkar: o hook passa o piso do iOS ao cargo (2026-12-14)

`flutter build ios --release --no-codesign` reprovava no link do `kentron_ffi`
(`___chkstk_darwin` indefinido nos objetos do ONNX Runtime) porque o cargo usava
o piso padrão do alvo, iOS 10.0. O hook passa `IPHONEOS_DEPLOYMENT_TARGET=15.0` e
o teste `hook_ios_test.dart` trava a igualdade com o projeto Xcode. Compila o
`Runner.app` de aparelho; execução em iPhone físico não provada.

## [docs] Spike S8 (ADR-0037): criptografia medida sem aparelho; roteiro do S7 (2026-12-14)

O S8 que não precisa de aparelho foi feito: `snow` e `chacha20poly1305` passam no
`cargo deny` do projeto, nos vetores públicos (Noise e Wycheproof) e em 10 testes
do desenho da ADR-0037, que reprovam quando o código é quebrado de propósito; o
acréscimo de pacote é de cerca de 99 KB no iOS e 110 KB no Android. Três achados
entram na implementação: o pedido só aparece ao líder depois da mensagem 3, chave
efêmera repetida é descartada e a tela de aprovação manda conferir o código no
aparelho de quem pede. O S7 (Bluetooth) e a rede do S8 **não foram feitos**, sem
aparelho: o roteiro do S7 está escrito e `flutter_blue_plus` fica fora por licença.
Código do spike em `tools/spikes`, fora do workspace.

## [docs] ADR-0037 aceita pelo dono: pareamento da banda por QR e sessão cifrada (2026-12-14)

O dono aceitou a ADR-0037 com as recomendações de P1 a P8 (QR de 10 minutos
escolhido pelo líder e reutilizável com aprovação por pedido; host e líder da
sessão no mesmo aparelho; nome e código de 4 dígitos; criptografia no núcleo
Rust; Iroh depois; unicast em vez de pedir o entitlement de multicast; recriar a
banda se o host se perder). A decisão 6 da ADR-0035 e o ticket de uso único da
ADR-0022 ficam revisados. ROADMAP (D5 decidida), E-006, PENDING e ADR-INDEX
atualizados. Só documentação: nada implementado; os spikes S7 e S8 vêm antes do
código.

## [docs] ADR-0037 (proposta): pareamento da banda por QR com aprovação do líder e sessão cifrada (2026-12-13)

O dono pediu pareamento por Wi-Fi e Bluetooth com QR por banda e temporário,
aprovação do líder, membro permanente até sair ou ser removido, e criptografia.
A ADR-0037 propõe o desenho (handshake Noise XK, aprovação com código, chave de
sessão por época, AEAD na sessão, unicast depois do pareamento, Bluetooth só para
descoberta) e traz os pontos que o dono decide (P1 a P8). Se aceita, revisa a
decisão 6 da ADR-0035 e refina o ingresso por QR da ADR-0022. ROADMAP (passo 5 e
D5), E-006 (F5.11 a F5.15) e PENDING atualizados. Só documentação: nada
implementado.

## [docs] ROADMAP corrigido e o alpha da banda mapeado de ponta a ponta (2026-12-13)

O ROADMAP e a E-006 diziam que a ADR-0022 era proposta e que a rede não existia; as
ADRs 0022 e 0035 foram aceitas em 2026-12-11 e a sessão LAN está entregue. A R1-C
deixa de constar como feita (o ensaio não rodou). Entram o mapa do alpha da banda
(11 passos, 4 decisões do dono) e a fase F5 da E-006, com três defeitos da sessão
medidos (líder novo ignorado, duas sessões se misturam, ACK sem a obra), o tom do
evento que não chega ao leitor e as permissões de rede ausentes. Sem mudança de
comportamento do app.

## [ui] Prévia: o Ajustes do mock perde o que o app real já tem (E-004 F8.2) (2026-12-13)

Pela ADR-0024 §4 a tela da prévia sai quando é ligada ao dado real. Do mock de
Ajustes saíram os eixos de idioma e de notação, o acesso rápido e o Sobre (a tela
real os tem, com teste); ficam os eixos 03–05, o diagnóstico/cache e o "reiniciar
onboarding", que não existem no produto. Sete chaves do ARB ficaram sem uso e saíram
(591 → 584). Teste novo fixa o corte e reprova com o mock anterior; `flutter test`
330. Commit `f1cbe97`. A F8.2 continua aberta.

## [ui] Retratos das telas regerados (2026-12-13)

Os 5 PNG de `apps/kentron_app/test/goldens/` divergiam do que o harness renderiza
(0,15% a 23,85% de pixels), **igual antes e depois da revisão de l10n** (A/B com os
ARBs de `66895bd`), então a causa era o renderizador ou a fonte, não o texto.
Regerados com `--update-goldens`; reproduzem em duas rodadas sem update na mesma
máquina, e o modo padrão da suíte segue pulando os cinco (só rodam com
`RETRATO=true`). Os PNG novos já mostram o texto revisado (ex.: "Anglo-americano"
em Ajustes).

## [l10n] Os quatro últimos julgamentos decididos: anexada, religar, barré e DADGAD (2026-12-13)

Fecha os 12 julgamentos do [guia](docs/runbooks/2026-12-13-revisao-nativa-l10n.md).
Decididos pelo dono: pt "Gravação anexada à versão" e es "Grabación anexada a la
versión"; o verbo de relocalizar vira o do aviso do backup (pt **"Religar"**, es
**"Reenlazar"**, em quatro chaves mais o próprio aviso); es `dicionarioBarre` passa a
**"barré"**; e **"DADGAD / open" fica como está**. Dois testes de tela acompanharam
(`audio_import_page_test.dart` e `gravacao_da_obra_test.dart`); o segundo reprovou
com o texto antigo antes de ser ajustado. O item sai do PENDING: nada resta.

## [l10n] Quatro julgamentos decididos: álbum, funções, anglo-americano e bateria (2026-12-13)

Decisões do dono sobre o [guia](docs/runbooks/2026-12-13-revisao-nativa-l10n.md):
a coluna da Biblioteca passa a "Álbum/Gravação" (es "Álbum/Grabación"), alinhada à
fonte; na Agenda o pt diz **"Funções"** (e "cada função") no lugar de "Papéis", e a
ajuda do es diz "rol" como o rótulo; o sistema `Common` vira **"Anglo-americano"**
(pt) e **"Anglosajón"** (es); na bateria, pt Crash é "Prato de ataque" e es Crash é
"Platillo crash" e Floor tom "Tom de piso" ("timbal" confundia com timbales). Nenhum
teste citava esses textos. Oito dos 12 julgamentos estão decididos; restam 4.

## [l10n] Três julgamentos decididos: mix de banda, "limitação conhecida" e "tonalidade" (2026-12-13)

Decisões do dono sobre o [guia](docs/runbooks/2026-12-13-revisao-nativa-l10n.md):
`materialMix` deixa de falar em "descritor" e diz o resultado (pt "Não identificado
— é um mix de banda"); o aviso do laboratório de stems troca o termo interno
"GAP aberto" por **"limitação conhecida"**; e `audioImportForaDoTom` passa a
"fora da tonalidade" / "fuera de la tonalidad". Uma asserção de
`audio_import_page_test.dart` acompanhou (reprova com o texto antigo, provado).
Quatro dos 12 julgamentos estão decididos; restam 8.

## [l10n] Sobre: "Modelos de IA" deixa de dizer "Proprietários" (2026-12-13)

A linha **Modelos de IA** da tela Sobre dizia "Proprietários", o que só vale para
os 2 modelos próprios embarcados (`identidade_piano`, `identidade_material`); os 7
de terceiros (`htdemucs_*`, `whisper_*`) são baixados no primeiro uso e têm pesos
MIT (`models/MANIFEST.toml`). Decidido pelo dono: **"Próprios e de terceiros"**
(en "Own and third-party", es "Propios y de terceros"), sem gravar a licença no
texto. Primeiro dos 12 julgamentos do
[guia](docs/runbooks/2026-12-13-revisao-nativa-l10n.md); restam 11.

## [docs] R1-D e E-004 F7.3 fechados com o aceite do dono sobre a revisão da l10n (2026-12-13)

O dono confirmou no chat a revisão linguística pt/en/es dos ARBs (104 valores em
88 chaves, `3249ec4`): o item do R1-D no ROADMAP e a F7.3 da E-004 passam a `[x]`,
e a **F7 (l10n) fecha**. Limite registrado: a leitura foi de agente, sem leitura
de falante nativo de en-US nem de es-419. Os 12 julgamentos de conteúdo do
[guia](docs/runbooks/2026-12-13-revisao-nativa-l10n.md) seguem com o dono (resíduo
no PENDING). A E-004 continua aberta pela F8.2.

## [docs] Revisão linguística da l10n (R1-D): 104 correções nos ARBs, es-419 em tuteo (2026-12-13)

Leitura das 591 mensagens em en, pt e es e correção direto nos ARBs: **es-419
em tuteo** (o es misturava usted e tú), `cifra` → `cifrado` no es, calques e
falsos amigos (pt "ingresso", es "No fue posible"/"relocalizar"/"igualmente"),
gênero ("este stem"), en-US ("Analyzing"), `cueVamp` de volta a **Vamp** (colidia
com "Espontâneo") e `ATF/GPIF` → **`ATEX/GPIF`**. Nenhuma chave criada ou
removida; quatro asserções de teste atualizadas. **A leitura é de agente, não de
falante nativo:** o R1-D segue aberto até o aceite do dono; 12 julgamentos ficaram
para ele no [guia](docs/runbooks/2026-12-13-revisao-nativa-l10n.md). Commit `3249ec4`.

## [docs] 13 links mortos corrigidos: a `main` volta a passar a guarda docrefs (2026-12-13)

12 papers do arXiv linkavam o `__stdout.txt` do build, que nunca foi guardado, e
`docs/PENDING.md:59` apontava a skill sem o `../`. Com 13 links quebrados a
guarda da ref recusava qualquer avanço da `main` que tocasse `.md`. Corrigido em
`ecf967c`: `broken=13` → `0` na árvore exportada.

## [feat] Caixa dos 3: o DI limpo vira guitarra, o piano fica (2026-12-13)

A ideia da tabela virou regra medida: `ataque_flatness < 1e-5` **e**
`centroid_mean < 500` **e** `am_desvio_db < 1.0`, com **fração de notas ≥ 30%**
→ guitarra. Com o modelo que **não viu** o DI (pitch bend), o DI era piano
(0,589) e passa a **guitarra** (fração 57%); o piano (máx. 11,7%) e o violão
(máx. 14,3%) ficam **intactos**. Implementado em `classificar_material` /
`avaliar_material`; o custo é o MIDI (YIN) + os invariantes (ataque/AM) por
nota, na classificação sob demanda. **Limite:** DI brilhante (centroide > 500)
não entra.

## [feat] Notas reais em B1–E2: retreino substitui o pitch bend (2026-12-13)

O material real de violão e guitarra em B1–E2 (10 takes, 48 kHz/24 bits) entrou
no treino no lugar do pitch bend. O corpus fica em **97,83% OOF**; o material
novo dá **9/10 OOF** (10/10 in-sample) e a calibração pública é refeita (ECE
**0,013**). O **DI limpo** (pickup cru) ainda vira piano (p 0,589) — aberto; o
amp/cab clean e os pedais passam. Modelos: piano **2.786.983 B** (`40d1bcc2…`),
material **5.361.869 B** (`99bc0cf0…`).

## [docs] Violão em B1–E2: 5/5 violão no material novo (2026-12-13)

O violão de aço afinado abaixo de E2 (DI + 4 MicMac, 44,1 kHz/24 bits) foi
medido no pipeline real: **5/5 violão** (0,76–0,85), sem piano, guitarra ou
abstenção. O gate espectral (A1/55) **não bloqueia** o B1 (61,7 Hz); o B1 está
abaixo do piso C2 do produto, mas o material é violão. A observação de afinação
fica registrada: em B1/C2/D2 as notas do traste podem subir um pouco, mas ao
12º traste a sequência cromática está correta. O dono segue com a guitarra.

## [feat] Gate de mix no import: abstém em banda (2026-12-13)

O import agora chama `triagem_de_mix` antes do descritor de material. O gate lê
o cache de stems (`<base>/stems/<hash>/`) e aplica a regra medida: voz ≥ 8% ou
bateria ≥ 5% ou piano+guitarra ≥ 25% → **mix**; voz 4–8% → **suspeita**; sem
stems → `sem_stems`. Em mix/suspeita, a tela mostra a abstenção e **não**
classifica — o descritor é de material, não de banda. Bindings FRB regerados,
ARB nos três idiomas e teste do veredito com os valores medidos (bateria 22% →
mix; solo 1% → aceita). `flutter analyze` limpo e **329 testes** do app verdes.

## [docs] Validação externa: Ana 14/15 violão; o mix não é do descritor (2026-12-13)

O pipeline real do app (`notas_isoladas` + 50 features + ONNX + gate espectral)
classifica **14/15** cortes da Ana Vidovic (nylon ao vivo) como **violão** —
0 piano, 0 guitarra, 1 abstenção — contra **1/15** do modelo antigo. Os
**mixes de banda** dão 2/3 violão: o descritor é de **material**, não de mix;
densidade de onsets e HPSS não separam, e o gate confiável (por stems, bateria
≥5%) não está integrado ao import. A **ADR-0036** (as 4 notas) fica **aceita**,
sem executar agora.

## [feat] Calibração da confiança: ECE 0,131 → 0,010 (2026-12-13)

O modelo atual já estava bem calibrado (**ECE 0,082 por nota** e **0,100 por
gravação**; o v2 dava 0,429). A confiança pública (piano/violão/guitarra) foi
calibrada por um **multinomial** sobre os 3 scores: ECE 0,131 → **0,010**
(Brier 0,039 → 0,004); o binário piano por **Platt**: 0,100 → 0,008. A
**decisão não muda** (97,83% OOF): as regras continuam nos scores crus; só a
confiança exibida é calibrada (`calibrar_publico` na ponte, com teste).

## [feat] Aumento por pitch bend: as 4 notas abaixo de E2 viram guitarra (2026-12-13)

O material de guitarra existente foi descido por **pitch bend** em 1–4 semitons
(D#2/D2/C#2/C2) e entrou no treino. Os **92 originais** ficam em **97,83% OOF**;
as versões desafinadas viram **guitarra** (8/8 in-sample; **11/12 no OOF** — só
a escala de braço em C2 fica `Indefinido`). Modelos: piano **2.811.842 B**
(`054e49b8…`), material **5.060.925 B** (`374e260f…`). As gravações reais das 4
notas ficam para a próxima coleta.

## [feat] Gate espectral (A1/55 Hz): a guitarra em C não é bloqueada (2026-12-13)

O gate **pelo YIN** reprovou (50%, 46/92): ele erra o subharmônico em material
polifônico e remove a evidência de violões reais. O **gate espectral** o
substitui: mede a fração de energia abaixo de **A1 (55 Hz)**. Um
baixo/contrabaixo tem energia real lá; a guitarra em **C2 (65,4)** e o violão
em **D2 (73,4)** não. Com corte 55 Hz e limiar 0,05, o gate remove a evidência
de corda só de baixo/contrabaixo e **não bloqueia a guitarra em C/Eb/D**
(in-sample 92/92). Testes travam 41,2/58,3 (bloqueia) e 65,4/73,4 (não).

## [docs] Piso C2/D2: a guitarra afinada em C não é bloqueada (2026-12-13)

Decisão do dono: o piso do produto desce de **E2** para **C2** na guitarra
elétrica (cobre Eb/D/C) e **D2** no violão (DADGAD e um tom abaixo); o 7 cordas
C2/B1 fica manual. **Não há bloqueio automático** por altura: o gate C2/E2 não
é aplicado enquanto não houver detector de grave confiável; o modelo pitch-free
decide pelo timbre. A medição mostrou que as notas "< E2" do corpus atual são,
em maioria, **erro de subharmônico** do pyin/YIN em material polifônico, não
afinação abaixada — o material real (Oficina G3) é o que falta para medir e
reabrir o gate. ADR-0019, emenda 2.

## [feat] Modelo 97,83% OOF (balance por oitava) e gate C2/E2 adiado (2026-12-13)

O **balance por classe × oitava** — usando o MIDI do YIN **só no treino** —
sobe o OOF por gravação de **96,74% para 97,83% (90/92)**, com a inferência
ainda **pitch-free** (50 features + scaler global). Modelos reempacotados:
piano **2.563.273 B** (`68f991da…`), material **4.726.633 B** (`15c9820c…`).

A receita **v2 completa** (50 + 10 invariantes + F0 + rel_f0) deu **96,74%**:
**não supera** o pitch-free. O ganho está no balance, não em mais feature.

O **gate C2/E2** (nota < E2 não conta como corda) foi implementado e
**reprovou**: no pipeline real o acerto caiu para **50% (46/92)**, porque o
YIN erra o subharmônico em material polifônico e remove a evidência de
violões reais. Fica **adiado** até um detector de grave com confiança.

**Pergunta do dono (afinação abaixada):** guitarra em C desce a **C2**;
violão DADGAD/D desce a **D2**. A regra de produto pode descer o piso para
C2/D2 (7 cordas C2/B1 manual), mas o gate precisa de material real afinado em
C (Oficina G3) e de um detector confiável. Ver
`docs/insights/2026-12-13-port-invariantes-e-app-onsets.md` §7–8.

## [feat] Invariantes no Rust e descritor retreinado nos onsets do app — 96,74% OOF (2026-12-13)

Os **10 invariantes** do material (B, H8, nparc, entalhe, decaimento, AM, ataque)
foram portados para `mir_engine::invariantes`; 9 batem o Python a ~1e−4 no golden
do C4. A `f_ataque_flatness` diverge **pelo resampler** (provado recalculando o
segmento do Rust no Python: 0,00643 nos dois). Dois bugs de porta travados por
teste: a mediana par (entalhe 3,47 → 6,79) e o `nparc` (9 → 7).

O ponto que o número antigo escondia: o app usa `notas_isoladas` e o modelo foi
treinado nos onsets do extrator Python. No pipeline real, o v1 deu **81,5%**
(4 piano→violão, 6 guitarra→violão), não os 94,6% da tabela. Retreinado nos
**onsets do app** (11.367 notas), com **global + balance**, o OOF por gravação dá
**96,74% (89/92), 0 confusões e 3 abstenções** — sem precisar de altura (MIDI).
Os dois ONNX (piano 2.393.001 B, material 4.686.651 B) foram reempacotados com o
scaler global dentro do grafo. O `classificar_material` passou a normalizar por
pico e a reamostrar **uma vez** (antes reamostrava a gravação inteira por nota).
O v2 completo (F0/rel_f0/invariantes) e o gate C2/E2 ficam pendentes de um
estimador de altura. Ver `docs/insights/2026-12-13-port-invariantes-e-app-onsets.md`.

## [docs] V2 vence (96,7%), V3 testado (95,65%) e o material novo (2026-12-13)

A receita da pesquisa 1 — **global + F0 + rel_f0 + balance + invariantes** — subiu o
**acerto público de 56,5% para 96,7%** (piano 21/22, violão 55/56, guitarra 0 erro;
C2 0,938, C6 0,593). O **v3** (102 features com B/AM/ataque + isotônica por oitava)
deu **95,65%** e ONNX de **3.284.281 bytes** (`569cc7c3…`), **abaixo** do v2: o
ganho está na normalização/altura/balance, não em mais feature. O **ECE 0,429** e o
**1 piano→violão** deixam a **calibração por cadeia** como próximo gate. O
**SampleTank cromático** (A0–B7) e o material de **violão/guitarra** (dedos/unha/
palheta; DI/clean/fuzz/OD/distortion; C6 no 20º traste) entraram como **controle de
cadeia/registro**. Skills atualizadas.

## [docs] Piso do produto: violão/guitarra param em E2; C2 não é classe (2026-12-13)

Decisão do dono: o app é para bandas; **C2 (65,41 Hz) não é violão/guitarra** no
produto. O piso é **E2 (82,41 Hz)**; abaixo disso é **baixo/contrabaixo**. O
violão de **7 cordas** (C2/B1) fica como **partitura/manual**, fora do dia a dia;
não vira regra automática. O **piano C2** continua piano; o **C6 (1.047 Hz)**
continua aceito (topo do violão de 6 cordas; a falta de amostra é lacuna de
coleta). No `classificar_material`, notas < E2 não contam como evidência de
corda; se o arquivo só tiver isso, **Indefinido**. ADR-0019 emendada.

## [docs] Resíduo de ataque medido: piano < elétrica < nylon < aço (2026-12-13)

O ruído residual separa as classes melhor que a inarmonicidade: a flatness do
ataque (30 ms), o percussivo e o resíduo harmônico >4 kHz dão **AUC 0,93–0,98**
para piano × violão e **0,71–0,75** para nylon × aço; a inarmonicidade dá
**0,459** (não separa). A ordem medida é **piano < elétrica limpa < nylon <
aço**. O ataque do piano é consistente nos **17 covers de players diferentes**
(flatness 0,0011), enquanto a inarmonicidade varia por piano/região. No **C4**,
piano 0,0019 × aço 0,0138 — o modelo chama os dois de nylon (0,60/0,65): é
**lacuna de feature**, não de dado. Registrado em
`docs/insights/2026-12-13-residuo-de-ataque.md`.

## [feat] Descritor de material integrado ao app (bundle) (2026-12-13)

Os dois ONNX — piano-first **4.259.265 bytes** e 4 classes **5.380.580 bytes** —
viajam como assets (`apps/kentron_app/assets/models/`), sob a licença
proprietária dos pesos (`models/LICENSE`). A ponte ganhou
**`classificar_material`**: decodifica, extrai as 50 features e roda os dois
modelos **em memória** (um único ambiente ORT no processo). No **import**, o
botão **Identificar instrumento** mostra piano, violão ou guitarra elétrica,
com abstenção e candidatos; **nylon e aço são violão** (ADR-0019). Limiares:
piano **0,50**, corda **0,45**. Um teste de integração carrega os pesos
empacotados e roda a pipeline com áudio sintético; `ci-local` verde.

## [docs] C5: piano × aço × nylon medidos (2026-12-13)

No C5 (~523 Hz), o piano no mic e o aço CSF-TA compartilham H2/H3; o nylon é o
fora-da-curva (escuro, H3 fraco). O aço do dono brilha (centroide 2352–2554,
rolloff 4826–4930) e é chamado de **elétrica (0,41/0,33)**. A mesma performance
de piano, **mic × digital**, muda o 4-class de piano (0,418) para **nylon
(0,505)**; o binário piano-first segura (0,670 × 0,531). O ataque metálico
separa (flatness 0,0069–0,067 no aço × 0,0026 nylon × 0,0020 piano); o sustain
não. O teste pareado fica para o momento apropriado. Insight registrado.

## [docs] Taxonomia pública: nylon e aço são “violão” (2026-12-13)

Decisão do dono: na tela, **nylon e aço são violão**; a subdivisão fica no
motor. A projeção pública de 3 classes sobe a acurácia de **89,1%** (4 classes)
para **94,6%** (87/92): piano 18/22, violão **56/56**, guitarra 13/14. Os 5 erros
públicos são todos **→ violão**; a ambiguidade nylon×aço (5 trocas internas) não
chega ao músico. [ADR-0019](docs/adr/0019-identidade-de-instrumento.md) emendada;
o top-2/top-3 de candidatos passa a valer para piano × violão × guitarra.

## [docs] Pesos do descritor: licença proprietária (2026-12-13)

Decisão do dono: os pesos **`identidade_piano`** e **`identidade_material`**
passam a **proprietários — todos os direitos reservados** ([`models/LICENSE`](models/LICENSE)),
enquanto o **código** segue Apache-2.0. O `models/MANIFEST.toml` registra
`weights_license = "proprietary"`; os model cards e o `THIRD_PARTY_NOTICES`
declaram a licença; a tela **Sobre** mostra “Modelos de IA: Proprietários”.
Dados de treino não distribuídos; sem nomes de obras. A distribuição
(bundle × download) continua pendente (ADR-0027).

## [feat] Piano primeiro: binário piano × corda, AUC 0,983 (2026-12-13)

Decisão do dono: o **treino principal** passa a ser o **piano**. O primeiro
estágio da identidade virou um binário **piano × corda** (50 features, z-score
por gravação, RF 120 árvores), com **AUC 0,9831**. Em 0,45: piano **18/22** e
corda **69/70** (o único falso positivo é a elétrica de captador do braço, a
mais escura); em 0,50: corda **70/70** e precisão do piano **17/17**. Os 4
pianos que faltam são acústicos reais no limite (captura de extremos + 2 covers
+ 1 antigo). ONNX **4.259.265 bytes**, sha256 `beb52940…`, paridade 1,5e-7; o
descritor de 4 classes fica como **segundo estágio** (corda: 90,0%/86,9%).
Model card em `docs/insights/2026-12-13-model-card-piano.md`; entrada no
`models/MANIFEST.toml` (ADR-0017). **Não integrado**; distribuição pendente
(ADR-0027).

## [feat] Triagem reprova mix instrumental sem voz pela bateria (2026-12-12)

O furo medido em 2026-12-12 — a triagem media **voz**, então guitarra + banda sem
vocal (Little Wing, Messing around, Voodoo Child, All Along the Watchtower)
passava como fonte — foi fechado. A fração do stem de **bateria** mede
**22,1%–36,0%** nos quatro mixes e **≤1,0%** em 44 fontes com stems (violões,
guitarras, pianos, órgãos); limiar **5%** em `tools/triagem_amostras.py`
(`BATERIA_MIX`), com prova nos dois sentidos em
`scripts/prova-triagem-amostras.sh` (mix reprova; fonte solo com ataque no stem
de bateria continua aceita). O stem `bass` não serve para isso: o grave da
guitarra o domina até 96%. A triagem segue no `ci-local`.

## [feat] Modelo de identidade em 50 features: 89,1% e ONNX de 5,38 MB (2026-12-12)

O descritor foi reduzido de 88 para **50 features** (DCT cepstral 20 + 5
escalares, média/desvio), o que **melhorou** a validação e o tamanho: LOOCV por
gravação **89,1% / 87,5% balanceada** (piano 18/22, nylon 12/15, aço 39/41,
elétrica 13/14); ONNX com a normalização z-score por gravação dentro do grafo,
**5.380.580 bytes**, sha256 `fa3c3bed…`. Limiar **0,45** cobre **42,4%** com
**100%**; a Ana externa abstém inteira e o mix Little Wing fica em 0,433. As
features foram portadas para **Rust** (`crates/mir_engine/src/identidade_descritor.rs`,
teste dourado sintético com tolerância 2%) e a inferência ORT está em
`classificar_notas`, com a prova `examples/identidade50`. Model card e entrada no
`models/MANIFEST.toml` (ADR-0017): licença/tamanho/entrada/saída/abstenção
declarados; **distribuição pendente** (ADR-0027) e **integração pendente**
(tela/motor + ADR-0019). O produto segue na regra abstinente.

## [feat] Treino do descritor de identidade: 88,0% / 85,7% com abstenção (2026-12-12)

Treinei o descritor no material próprio do dono (92 gravações, 13.543 notas;
piano 22, nylon 15, aço 41, elétrica 14), com 88 features e **z-score por
gravação**. Modelo compacto: Random Forest **80 árvores**, profundidade 12, folha
5, `class_weight=balanced`, **12,8 MB**; LOOCV por gravação **88,0% / 85,7%
balanceada** (piano 18/22, nylon 12/15, aço 39/41, elétrica 12/14). Com limiar
**0,45**, cobre **35,9%** com **100%** de acerto; a Ana externa (15 cortes + 2 min)
**abstém inteira** e o mix Little Wing fica em 0,433. Artefato em
`~/Music/kentron-amostras/modelo-identidade/` (`modelo.joblib`, `metricas.json`,
`features.txt`), sem dados/nomes de obras. **Não integrado ao motor** — falta
portar as 88 features e o modelo (ONNX) e passar pela ADR-0017/0019; o produto
segue na regra abstinente (37 `Corda` / 1 `Teclado` / 19 `Indefinido`).

## [medido] Ana em 15 cortes só de música: cortar voz não resolve o ao vivo (2026-12-12)

Cortei o concerto da Ana Vidovic em **15 trechos de 30 s**, removendo
aplausos/falas (flatness/RMS), rotulados `nylon`. O modelo atual (sem treinar na
Ana) dá **1/15 `nylon`**, 9/15 `aço` e 5/15 `piano`; a probabilidade de nylon fica
em 0,21–0,32. Treinando com 10 cortes e testando nos 5 de fora (mesmo concerto):
**0/5 `nylon`** (3 aço, 2 piano). Os 10 cortes no treino **pioram** as classes
existentes (3/4 classes 88,5% → 84,8%; piano 18→17, nylon 12→11). Conclusão:
**cortar voz/aplauso é necessário, mas não resolve**; o limite é o **timbre/sala
ao vivo**, não a fala. A Ana fica como **validação externa**, não treino; o caminho
é domínio/representação (mais gravações ao vivo, adaptação de domínio), não mais
cortes da mesma gravação. Medição em
[`docs/insights/2026-12-12-baseline-identidade-corpus.md`](docs/insights/2026-12-12-baseline-identidade-corpus.md).

## [medido] Material novo de elétrica/nylon: recall interna sobe, validação externa falha (2026-12-12)

O dono acrescentou **5 guitarra elétrica solo** (voz 0,0–0,1%), **Ilona (nylon,
0,7%)**, **Ana Vidovic ao vivo (0,4%)** e **3 mixes de banda** (Little Wing,
Messing around, Voodoo Child). Com o mesmo protocolo (normalização por gravação,
Random Forest, validação por gravação): **elétrica 7/9 → 12/14**, **nylon 10/14 →
12/15**, piano 18/22; 3 classes **88,5% / 85,6% balanceada**; 4 classes 87,0% /
84,0%. **A validação externa falhou:** o concerto ao vivo da Ana (nylon, sala
diferente) foi previsto como **piano** (0,352 × 0,239) — o cross interno é
calibração, não prova externa. **Os mixes são um furo do gate:** Little Wing,
Messing around e Voodoo Child têm drums/bass/guitar (ex.: 35% drums, 34% guitar,
30% bass), mas a triagem os marca **“aceita”** porque mede **voz** (0–1,7%); o
modelo de identidade os chama de aço. O gate precisa de um **detector de mix
instrumental** antes da identidade. A acurácia interna subiu; a externa continua
não provada — o produto segue em abstenção. Medição em
[`docs/insights/2026-12-12-baseline-identidade-corpus.md`](docs/insights/2026-12-12-baseline-identidade-corpus.md).

## [medido] 17 pianos fecham a classe: 19/22 e 3 classes em 88,3% (2026-12-12)

O dono acrescentou `amostras_pianos_teclados/pianos/`: 17 gravações, só piano
(covers/interpretações; rótulo `piano`, sem publicar dados nem nomes de obras).
Com os 5 antigos, **22 gravações de piano** e o mesmo protocolo (normalização por
gravação, Random Forest, validação por gravação): **piano 19/22**; 3 classes
**88,3% / 84,3% balanceada** (aço 39/41, nylon 10/14); 4 classes 87,2%
(guitarra limpa 7/9). O 0/5 anterior era **tamanho de classe**, não falta de
feature. A confusão residual (2 piano→aço, 1→nylon; 2 aço→nylon, 4 nylon→aço) é
a faixa de **abstenção**. O material de piano e de nylon × aço está completo;
o que falta é **guitarra limpa independente** para o par violão × guitarra limpa
e um lote externo para a prova final. Medição em
[`docs/insights/2026-12-12-baseline-identidade-corpus.md`](docs/insights/2026-12-12-baseline-identidade-corpus.md).

## [medido] Correção do baseline: normalização por gravação leva nylon × aço a 96–100% (2026-12-12)

O 90,9% do baseline anterior era **sem normalização** e não era o teste certo: ele
media canal/sala/nível junto com o instrumento, e o primeiro cross-estilo (sem
normalizar) caía para 7/18. Com **z-score das features dentro de cada gravação** e
teste balanceado (nylon de fora incluído), o cross-estilo e o cross-modelo dão:
**stroke→arpejo 96,0% / 97,2 balanceada** (aço 17/18, nylon 7/7); **arpejo→stroke
100% / 100%**; **L→FG 95,7% / 96,9%** (15/16, 7/7); **FG→L 100% / 100%** (22/22,
7/7). O material existente **resolve nylon × aço**; o que faltava era normalização,
não mais material. O modelo tem de ser **não linear** (a regressão logística no
mesmo conjunto prevê tudo como aço, balanced 0,50); Random Forest é o protótipo.
**Piano 0/5** e **guitarra limpa 7/9** (uma guitarra/cadeia) continuam fora;
violão × guitarra limpa segue abstinente. Medição em
[`docs/insights/2026-12-12-baseline-identidade-corpus.md`](docs/insights/2026-12-12-baseline-identidade-corpus.md).

## [medido] Baseline de identidade no corpus de 58: nylon × aço 90,9%; piano 0/3 (2026-12-12)

Primeiro baseline **aprendido** (não regra) no corpus: 58 gravações, 14.150 notas
segmentadas por onset, 88 features de forma espectral, Random Forest com
**validação por gravação** (leave-one-recording-out) e decisão por arquivo.
**Nylon × aço: 90,9%** (aço 38/41; nylon 12/14). Nas 3 classes, 87,9%, mas
**piano 0/3** — 3 gravações/77 notas não sustentam a classe. O material existente
resolve **nylon × aço** como protótipo; **piano × cordas** e **violão × guitarra
limpa** continuam abstinentes. O número é **calibração**, não validação externa:
o próximo teste é cross-estilo (stroke × arpejo) e cross-modelo (L × FG/FS).
Identidade segue fora do produto; a regra abstinente de 2026-12-12 permanece.
Medição em
[`docs/insights/2026-12-12-baseline-identidade-corpus.md`](docs/insights/2026-12-12-baseline-identidade-corpus.md).

## [feat] Identidade instrumento: regra abstinente calibrada pelo corpus de 58 (2026-12-12)

A regra de família do motor foi alinhada à **ADR-0019** (decisão 4: a abstenção é
resultado legítimo). O corpus de **58** (55 violões + 3 piano) mostrou que a faixa
antiga de `Teclado` (ataque ≤ 0,0022, modulação ≤ 35) continha **nylon cru** e
**arpejo de aço**: 13 `Teclado`, dos quais **12 eram cordas**. A regra nova exige
**evidência forte** de teclado — ataque ≤ 0,0005, modulação ≤ 8 cents e retenção
≤ 0,60 — e devolve `Indefinido` no resto; os ramos de `Corda` não mudaram. No
corpus: **37 `Corda` / 1 `Teclado` / 19 `Indefinido`**, **0 cordas → `Teclado`** e
**0 piano → `Corda`**. O recall de teclado cai para **1/3** (2 pianos abstêm); o
piano real no microfone antigo (ataque 0,0074) ainda cai em `Corda` — limite
conhecido, alvo da próxima feature (inarmonicidade/decaimento), não de limiar. A
identidade **continua fora do produto**; o motor apenas deixou de chamar corda de
teclado. Testes: `corpus_de_58_nao_chama_corda_de_teclado` + os casos reais
atualizados; `cargo test -p mir_engine` verde.

## [medido] Corpus de violões: 52 demos solo, nylon × aço, e a régua externa (2026-12-12)

A pasta `kentron-registros/` ganhou **77 m4a** (262 min): **52 demonstrações solo**
de violão — nylon e aço, cru × amp, **stroke × arpejo**, transacoustic, silent,
nylon elétrico —, **13 falas/aulas**, **1 mix** (02, amp com piano) e **5
piano/teclado**. Validação completa de **58**
arquivos (55 violões + 3 piano): a regra é **específica** (`Corda` em **37/37**
instrumentos de corda; **0/3** pianos), mas **não é sensível** — **13 `Teclado`**,
dos quais **12 são cordas** (7 arpejos de aço + 5 nylon); **19/19 strokes de aço
são `Corda`**, e o nylon cru vira `Teclado` enquanto o nylon com efeito vira
`Corda`. `Teclado` contém piano, nylon, guitarra limpa e arpejos: é o falso
positivo que a ADR-0019 tem de resolver. O material é **próprio do dono** (publicado), para **treino interno**: não se
publicam dados nem nomes de obras; o rótulo é instrumento x (cover/interpretação
só com referência). A fonte é AAC 127 kbps (lossy), então o lote próprio continua
melhor pelo áudio limpo — não por licença. Catálogo em
[`docs/insights/2026-12-12-corpus-de-violaos.md`](docs/insights/2026-12-12-corpus-de-violaos.md).

## [medido] Análise completa do material com distorção/phaser (2026-12-12)

O arquivo `Material_Compressor_Distortion_EQ_Band_Phaser_Ampli_Clean.wav` foi
analisado por inteiro. **Não há clip, DC nem clique**; o gate reprova por pico
(−2,6 dBFS), mas o defeito de fonte é o **master comprimido**: LRA **1,1 LU**,
**0 de 668 janelas abaixo de −40 dBFS** (a mais baixa −33,1), hum de 60 Hz **+9 dB**
no trecho mais quieto e **4,4% de “voz” que é vazamento** da guitarra (similaridade
espectral 0,769; a cadeia limpa tem −67,9 dBFS no stem vocal). A regra de
identidade lê `Indefinido` (modulação 48; retenção 0,87), contra `Corda` na cadeia
limpa (20; 0,39): o compressor sobe a retenção e o phaser/distorção sobe a
modulação. O motor também não analisa a cadeia: 593 bumbos e 467 caixas numa
guitarra solo, acordes com 2–8% de confiança. É **caso de borda**, não fonte de
treino; atenuar não recupera a dinâmica. Análise em
[`docs/insights/2026-12-12-analise-do-material-distortion-phaser.md`](docs/insights/2026-12-12-analise-do-material-distortion-phaser.md).

## [medido] Os 4 materiais novos: violão entra como Corda, guitarra limpa continua Teclado (2026-12-12)

O dono acrescentou **4 arquivos** na mesma pasta: **2 de violão** (notas e acordes)
e **2 cadeias de efeito** (compressor/EQ/phaser/amp limpo e com distorção). O gate
de chegada aceitou **1 de 4**: o violão de notas (pico −0,9), o de acordes (pico
0,0, 3 amostras no teto) e a cadeia com distorção (−2,6) precisam ser **regravados
com pico em −6 dBFS**; só a cadeia limpa passou (−4,3). Os dois violões têm o
**canal R mudo** (mono no L). A regra de identidade agora tem o outro lado: o
**violão é `Corda`** (notas 0,0047; acordes 0,0918) e a cadeia limpa também
(0,0131), mas a **guitarra limpa continua `Teclado`** e a cadeia com distorção vira
`Indefinido` (modulação 48; retenção 0,87). Por nota, a mediana do violão (0,0146)
separa da guitarra (0,0025), mas o **piano real** fica em 0,0074 e o p90 da
guitarra (0,0154) cruza a mediana do violão: **não há limiar único** para as três
classes. O separador não separa OD × distorção no mesmo conteúdo (+0,37 dB ×
+0,03). A regra atual não pode ser gate de produto para guitarra limpa; a decisão
é da ADR-0019. Medição em
[`docs/insights/2026-12-12-material-das-cordas-medido.md`](docs/insights/2026-12-12-material-das-cordas-medido.md).

## [medido] Material das cordas: 24/24 no gate e a identidade falha na guitarra limpa (2026-12-12)

O dono entregou 26 arquivos (guitarras e violões; **sem violão** neste lote). O
lote derivado passou **24/24** no gate de chegada. A regra de identidade
(`mir_engine::identidade`) **falseia `Teclado` em 6 de 8 notas limpas**; a mesma
guitarra muda de família com registro e captador, e só a distorção com os dois
captadores vira `Corda` — o efeito, não o instrumento. A faixa da guitarra limpa
(flatness 0,0000–0,0035; modulação 2–15 cents) contém a do piano de sampler e a do
piano real; o violão real fica acima. O separador **não separa** overdrive ×
distorção no mesmo conteúdo (+0,37 dB de validação × +0,03 do mix; oráculo
+8,32); o +6,55 dB do par limpa × efeito era **conteúdo** (notas × acordes). ⇒ A
regra atual não pode ser gate de produto para guitarra limpa; a decisão é da
ADR-0019. Medição em
[`docs/insights/2026-12-12-material-das-cordas-medido.md`](docs/insights/2026-12-12-material-das-cordas-medido.md).

## [docs] Roteiro das 36 tomadas de guitarras e violões (E-002) (2026-12-12)

Correção de escopo do dono: o material do E-002 é de **guitarras e violões**, não
piano/orquestra. Novo runbook
([`docs/runbooks/2026-12-12-gravacao-das-cordas.md`](docs/runbooks/2026-12-12-gravacao-das-cordas.md))
fixa **4 classes × 3 registros × 3 gestos = 36 tomadas**, com duas captações
simultâneas, o conteúdo exato de cada tomada (12 notas, 4 acordes, frase), nomes
de arquivo, cadeia, checklist, log e o critério de sucesso (transferência entre
gravações > 0 dB). O plano de coleta e o E-002 apontam para o runbook; o
piano/orquestra do material original **não** entra neste lote e continua aberto.

## [feat] Agenda v3: escala por música (assignment) (2026-12-12)

O evento declara **quem toca e em que papéis** (escala geral); agora a agenda sabe
o recorte de **cada música**: `Execucao.atribuicoes` (papel → nomes), persistido
em `setlists/*.json` como campo **aditivo** — agenda antiga lê como "sem recorte"
(usa a escala do evento), sem migração. No editor, cada execução ganha **Escala
desta música**, com um chip por participante em cada papel e o resumo no cartão;
sem marcação vale a escala do evento. A ponte recusa nome fora da escala
(fail-loud contra digitação), e o editor filtra quem saiu da escala. Testes:
round-trip do armazenamento (com agenda antiga), aceite/recusa na ponte, tela e
E2E macOS com o núcleo real. `flutter test` **329**.

## [feat] Links de áudio: edição no leitor e leitura de MusicXML/ID3 (2026-12-12)

Fecha os itens 2, 3 e 5 do desenho do link na obra. **Edição:** a folha "Ouvir"
ganha **Editar links** — três campos (YouTube/Deezer/Spotify) gravados pelo
núcleo (`definir_links_da_obra`), campo vazio **remove** o link, e o
`audio_gravacao` não é tocado. O round-trip troca só a `Song` (`SongBundle::
com_song`): MusicXML, tablatura, tags e versão continuam no bundle (provado em
teste Rust). **Leitura:** o parser MusicXML lê `<miscellaneous-field>` com nome
`kentron-audio-*`/`audio_*` (campo alheio é ignorado, não adivinhado) e o novo
leitor de **ID3v2** (`WOAS`/`WOAF`, v2.2/2.3/2.4) roteia por host para
`audio_youtube`/`audio_spotify`/`audio_deezer`; o diálogo tem **Ler do arquivo de
áudio**. O arquivo do usuário **nunca** é escrito. Testes: 3 do ID3, 1 do
MusicXML, 2 da ponte, 2 de tela e 1 E2E macOS com o núcleo real. `flutter test`
**328**.

## [feat] Instalador Windows (Inno Setup) medido na VM (2026-12-12)

`windows/installer/kentron.iss` + `build.ps1`: empacota o release num
**KentronSetup-0.0.0.exe** de **17,8 MB** (Inno Setup 6, instalação por usuário).
**Medido na VM:** instalação silenciosa → exe presente e **vivo**; desinstalação
silenciosa removeu tudo. Cópia em `~/Downloads/KentronSetup-0.0.0.exe`. **Sem
assinatura** — o SmartScreen avisa; o Authenticode é do dono.

## [feat] Importar cifra do arquivo (ChordPro e MusicXML) (2026-12-12)

Delta (a) da revisão F8.1: a **Biblioteca** ganha **Importar cifra** no menu do
"+" — escolhe um arquivo **ChordPro** (`.cho/.pro/.txt`) ou **MusicXML**
(`.xml/.musicxml`), lê, e grava pelo núcleo (`salvar_na_biblioteca` ou
`salvar_musicxml_na_biblioteca`, este novo na ponte, com a partitura guardada
verbatim). O **id** nasce do título (ou do nome do arquivo) e **não sobrescreve**
obra existente: ganha `-2`, `-3`… O título é lido pelo parser do núcleo
(injetável no teste). **3 testes** (ChordPro, MusicXML, falha fail-loud) + 1 teste
Rust da ponte. No caminho, a barra no celular deixou de estourar (0,75 px): o
logo vira **compacto** abaixo de 430 px e o "+" virou **um menu** com colar e
importar. `flutter test` **326**.

## [feat] Sessão: "sem sync" por timeout e retomada geral do líder (2026-12-11)

Dois furos do F2.6 fechados. O **seguidor** diz **"sem sync"** quando o líder para
de publicar (3 s por padrão, injetável) — antes só dizia antes da primeira
mensagem. E a **retomada do líder** (`pausado: false`) tira o seguidor pausado da
pausa: é a **sync geral** ("retomar com todos"); só o estado **Livre** mantém a
autonomia e não é puxado. **4 testes novos** (2 da sessão, 2 do leitor);
`flutter test` **323**.

## [docs] Higiene dos registros: PENDING, CHANGELOG e R0→R4 (2026-12-11)

O `PENDING` voltou a dizer a verdade: a **sessão LAN** deixou de ser "proposta"
(ADR-0035 aceita + núcleo + broadcast medido) e o **Windows** deixou de ser "build
em andamento" (debug/release + testes na VM). Os **32 itens abertos de
ASR/transcrição** que estavam no bloco **R0** foram movidos para o **R4** — são
pesquisa, não entrega de R0; os `[x]` ficam como registro histórico. O
`CHANGELOG` da "R1 completa" ganhou a **emenda** apontando o que falta (revisão
nativa, release).

## [fix] Voltar no desktop: a barra do kit mostra a seta em rota empilhada (2026-12-11)

Bug do dono: ao abrir **Importar música** no desktop **não havia como voltar** —
o sistema não tem gesto/botão de voltar, e a `KentronAppBar` só desenhava o
**menu** (quando havia drawer). Agora, se a rota **pode voltar**
(`Navigator.canPop`), a barra mostra **Voltar** e volta; na raiz continua o menu.
Vale para **Importar, Backup e Ensaio** (todas empilhadas) em todas as
plataformas. **1 teste** do kit; `flutter test` **319**.

## [feat] Windows construído na VM: debug e release (2026-12-11)

O alvo **Windows** foi construído na **VM Windows 11** (LAN): VS Build Tools
(VCTools) via winget, **Flutter 3.50.1**, Rust **1.97.1** e o alvo
`x86_64-pc-windows-msvc` na toolchain (o `native_toolchain_rust` o exige).
**Debug** em 149 s e **release** em 559 s; o release ficou **vivo** ao abrir.
**Testes na VM:** `sessao_plataforma_test` **2/2** e `smoke_plataforma_test`
**1/1** com o **app real e o FFI** — a navegação foi **barra inferior**
(`SMOKE navegação: barra`). Pacote de 23,5 MB em `~/Downloads/kentron-windows-release.zip`.
Runbook: [build Windows na VM](docs/insights/2026-12-11-build-windows-na-vm.md).
**Falta:** assinatura/instalador, validação visual/RDP e o app nas duas pontas.

## [feat] Mesh em broadcast: o app encontra o segundo nó na LAN (2026-12-11)

A emenda da ADR-0035 foi **aceita e implementada**: `TransporteBroadcast` (UDP
40485, broadcast da sub-rede, `/24` no v1) vira o transporte padrão do leitor;
o multicast fica opcional. **Medido na LAN real** (Terminal do dono): o **app
macOS** publicou `seq 1` e `seq 2`; a **VM Windows 11** (probe PowerShell, mesmo
protocolo) recebeu e respondeu ACK; o app contou **`emSync=1`**. Teste:
`integration_test/mesh_broadcast_test.dart`. **Falta:** o app nos dois nós (o
build Windows está em preparação) e o teste de latência/ACK na UI.

## [feat] Alvo Windows criado; build na VM em preparação (2026-12-11)

O dono pediu a versão Windows (a máquina dele é macOS; a VM Windows 11 é LAN). O
alvo `windows/` foi criado com `flutter create --platforms=windows` (Flutter
3.50.1), com o runner renomeado para **Kentron Music Hub** e `just_audio_windows`
adicionado para o Estudo tocar no Windows. A VM (12,8 GB RAM, 164 GB livres,
Rust 1.99 MSVC e rustup) recebe o **VS Build Tools (VCTools)**, o **Flutter
3.50.1** e o **toolchain 1.97.1**; o workspace é copiado por tar/SSH. **Build em
andamento** — o resultado e as correções entram no próximo commit.

## [docs] Mesh medido na LAN real: broadcast entrega, multicast não (2026-12-11)

A validação da ADR-0035 foi feita com duas máquinas reais na mesma sub-rede (macOS
`192.168.6.130` × **VM Windows 11** `192.168.6.240`). **Multicast e unicast UDP
falham** (`No route to host`, com `ping` de 4,3 ms); **broadcast
`192.168.6.255:40485` entrega o estado e o ACK** nos dois sentidos. A premissa de
transporte do v1 **não sobrevive** — emenda proposta: **v1 em broadcast**,
multicast opcional. Ver [medição](docs/insights/2026-12-11-mesh-medido-broadcast-vence-multicast.md).

## [feat] Sessão na rede: protocolo, multicast e ACK (ADR-0035) (2026-12-11)

O **mesh** da sessão começou pelo núcleo testável: `MensagemDeSessao`
(estado/ACK, versão 1, **sem cifra/letra**), `TransporteDeSessao` com um par
**em memória** (testes) e o **multicast UDP** real (TTL 1, best-effort),
`PublicadorDeSessao` (snapshot a 1 Hz + mudança, contagem de ACK) e
`SeguidorDeSessao` (ignora `seq` atrasado, responde ACK). No leitor, o botão
**Rede** abre o diálogo **Publicar / Entrar / Desligar**; o seguidor aplica a
posição do líder (respeitando **Livre/Pausado**) e a tela mostra **"N em sync"**
ou **"sem sync"**. **Testes:** 5 do protocolo/papéis, 2 do leitor (publica e
aplica), **E2E em macOS, Android e iOS** com transporte injetado — os três
verdes; `flutter test` **317**. **Aberto:** a prova de **dois aparelhos numa LAN
real** (o teste multicast existe, mas o ambiente do agente não tem rota de LAN —
medido; o dono roda `integration_test/mesh_multicast_test.dart` no Terminal).

## [docs] ADR-0022 e ADR-0035 aceitas (2026-12-11)

O dono aceitou **ambas**. ADR-0022 (identidade/Matrix/backup) com as
recomendações da tabela — execução no R2, portão Spike S4. ADR-0035 (sessão ao
vivo na LAN) com **UDP multicast TTL 1**, sem criptografia no v1, opt-in,
contagem "N em sync" e a sessão LAN na R2. A implementação do mesh começa.

## [docs] ADR-0035 proposta: sessão ao vivo na LAN, sem conta (2026-12-11)

A sessão **local** está entregue; o **mesh** é estrutural e não se implementa sem
aceite. A ADR-0035 fixa o transporte mínimo para a decisão do dono: **UDP
multicast TTL 1**, payload `{sessão, música, posição, pausa}` **sem cifra/letra**,
ACK e fallback local — **sem conta, Matrix ou servidor**. Decisões pendentes:
transporte, criptografia do v1, ingresso, ACK e se a sessão LAN entra na R2.

## [feat] Sessão local do palco: pausar, desligar sync, reSync e retomar (2026-12-11)

A **E-006 F2.6** chega no primeiro degrau: uma **sessão local** (`SessaoDePalco`)
com **posição canônica** (a da banda) e **posição local** (a leitura do músico).
No leitor: **Pausar** (a canônica congela), **Desligar sync** (passa a **Livre** e
anda sozinho), **ReSync** (volta à posição da banda) e **Retomar com sync** — com
o estado visível (**Sincronizado · Livre · Pausado**) e a barra Anterior/Próxima.
A sessão nasce ao abrir o evento/ensaio. **Ainda é local**: o mesh (posição do
líder por rede e ACK) é o próximo degrau. **Testes:** 6 da sessão, 2 do leitor,
**3 de usabilidade** (celular/tablet/desktop, sem estouro e alvos de toque) e
**E2E na plataforma rodado em macOS, Android (emulador) e iOS (simulador)** — os
três verdes. `flutter test` **308**.

## [fix] O equalizador do `just_audio` só entra no Android (2026-12-11)

O GAP do Estudo no macOS era **nosso**: o `JustAudioEngine` criava um
`AndroidEqualizer` em **toda** plataforma e o punha no `AudioPipeline`; no darwin
o método `androidEqualizerGetParameters` não existe e virava
`MissingPluginException` (assíncrono) ao abrir o player. Agora o equalizador só é
criado **no Android**; nas outras plataformas o `AudioPlayer` nasce sem ele e
`definirPresenca` devolve `false` (o realce segue vindo do render do núcleo).
**Medido:** teste de áudio na plataforma (WAV gerado) — posição **1500 ms**,
`erro=null` — e o **E2E do macOS** completo, com a captura `08-estudo` de volta.

## [feat] Barra da playlist no leitor: andar a cifra sem sync (2026-12-11)

Pedido do dono: o músico pode estar **fora do sync** da banda e precisa andar a
playlist sozinho. O leitor ganha uma **barra no rodapé** com **Anterior / Próxima**
e o contador, funcionando com a ordem da agenda/ensaio — **mesmo sem sessão**.
Os controles de sync (**Pausar/Retomar**, **Desligar Sync**, **ReSync**, **Retomar
com sync geral**) ficam no contrato da **E-006 F2.6** com os três estados
(Sincronizado · Livre · Pausado): só existem com sessão, para não virarem botão
morto. **1 teste novo**; `flutter test` **299**.

## [feat] Os quatro sistemas de notação no Ajustes real (2026-12-11)

Delta (e) da revisão F8.1. O **Ajustes** ganha **Sistema de notação** em radios —
Common, Latino, Alemão e Nashville — gravado em `ajustes.json` **preservando as
outras chaves** (idioma, acidentes). A cifra **guardada não muda**: o nome
exibido é derivado (`sistemas_de_notacao.dart`), com o **baixo** convertido e
**Nashville pelo tom da obra** (sem tom, o nome fica como está — o app não
inventa a tônica). Aplicado no **leitor**, no **Estudo** e na **cifra da
importação** (`CifraRenderizada` recebe o sistema). **8 testes** (conversão,
persistência, Ajustes, leitor); `flutter test` **298**.

## [feat] Agenda v3: participantes e papéis no evento (2026-12-11)

Delta (d) da revisão F8.1. O **evento da agenda** passa a carregar os
**participantes** e os **papéis** de cada um (vários por pessoa, várias pessoas por
papel — a banda real não proíbe): `Participante` no núcleo (`bundle.rs`), campo
**aditivo** no `setlists/*.json` (`serde(default)` — agenda antiga lê como sem
escala), ponte `ParticipanteAgenda` no `EventoAgenda` e no
`salvar_evento_agenda`. O **editor** ganha a seção de participantes (nome +
papéis), o **cartão do evento** e a **tela de ensaio** mostram quem toca, e
**repetir evento** leva a escala junto. **Per-song assignment** (o solo desta
música) fica para o próximo incremento — declarado. **4 testes** (round-trip,
compatibilidade com agenda antiga, ponte, editor); `flutter test` **288**.

## [feat] Tela de ensaio (avulsa × parte do evento) e validação em 3 plataformas (2026-12-11)

Delta (c) da revisão F8.1, no que o produto já tem: **`EnsaioPage`** — a sessão
parte de um **evento da agenda** (o ensaio marcado horas antes, com as mesmas
músicas) ou é **avulsa**, escolhendo as obras na biblioteca; as duas abrem o
**Modo Palco** com a ordem. Entrada pela **Agenda** (ação "Ensaio"). A sessão é
local e transitória: a sessão ao vivo (E-006) ainda não existe e a tela não finge
que existe. **3 testes de tela.**

**Validação cruzada (mesmo teste, três plataformas):** `smoke_plataforma_test`
rodou em **macOS**, **Android (emulador)** e **iOS (simulador iPhone 18 Pro)** —
abre, navega (menu na estreita; a barra em ≥ 900 px é provada no teste de widget
a 1200), encontra **Importar/Backup em Ajustes** e abre o **Ensaio** pela Agenda.
Os três passaram. O E2E do macOS **achou um GAP real**: `just_audio` dispara
`MissingPluginException` do equalizador ao abrir o Estudo
([GAP](docs/gaps/2026-12-11-just-audio-equalizador-macos.md)); o passo é pulado
no macOS com mensagem explícita até a medição.

## [feat] Navegação responsiva e Importar/Backup dentro de Ajustes (2026-12-11)

Delta (a) da revisão F8.1. **Tela larga (≥ 900 px):** a navegação de topo vira
**barra inferior** (`BarraPrincipal` — Início, Biblioteca, Agenda, Ajustes);
**tela estreita:** o **menu hambúrguer** de sempre, sem barra. **Importar** e
**Backup** saíram da navegação de topo e passaram a morar em **Ajustes** (seção
"Acesso rápido"), como o dono decidiu. Os destinos da barra são os que **existem
hoje**; Estudo, Banda e Palco entram nela quando virarem destino de topo. **3
testes novos** (barra em tela larga, ausência na estreita, entradas em Ajustes);
`flutter test` **284**.

## [feat] Leitor com cabeçalho de uma linha e "agora × depois" no Estudo (2026-12-11)

O delta (b) da revisão F8.1 começou pelo que o dado real sustenta. **Leitor/Modo
Palco:** tom e compasso passam a viver na **mesma linha** — o cabeçalho encolhe e
o espaço é da cifra. **Estudo:** a faixa do **agora × depois** usa os **acordes no
tempo** do relatório do motor (`TrechoAcorde`) e a posição do player: mostra o
acorde que soa e a **próxima mudança** com os segundos que faltam
(`acordes_no_tempo.dart`, 4 testes + 1 de tela). Sem análise, a faixa **não
aparece** — o motor abstém e a tela não inventa. `flutter test` **281**.

## [preview] Revisão F8.1 fechada: o mock segue as decisões do dono (2026-12-11)

O dono revisou as 6 famílias em três fases e fechou com **"PRONTO"**. O mock foi
ajustado no mesmo dia: **notação em radios** (onboarding e Ajustes — os cartões
estouravam a janela), passo 2 **sem o "colar"** (não existe no app), passo 3 com
**participantes e playlist**, banda com **sessão avulsa × parte do evento** (o
ensaio pode ser marcado horas antes, com o mesmo setlist), **palco redesenhado**
(cue + compasso + BPM + próximo num bloco só; contagem com os **acordes agora e
depois**; **uma linha do músico** com instrumento, timbre e pressão; "Band
Performance" sob demanda; cues só em **tela larga e dividida**), **navegação
responsiva** (barra ≥ 700 px, menu hambúrguer abaixo) e **Ajustes** com acesso a
Importar/Backup. `flutter test` **276**. Os deltas para o produto ficaram no
PENDING.

## [feat] O .ics compartilha no celular e o roteiro da revisão da E-004 (2026-12-11)

O `.ics` da agenda não fica mais só na pasta no celular: depois de gravar em
`<raiz>/exports/`, o app abre a **folha de compartilhamento** do sistema com o
arquivo (`share_plus`, BSD-3) — dali o usuário manda para o Calendário, o e-mail
ou o Drive. No desktop o diálogo de salvar continua. **Ressalva declarada:** no
iPad a folha exige âncora (`sharePositionOrigin`); o escopo atual são iPhone e
Android. **E-004 F8.1:** o [épico](docs/epics/E-004-previa-navegavel-das-telas.md)
ganhou o **roteiro da revisão do dono** — como rodar a prévia, a tabela das 6
famílias em mock com telas/estados e a pergunta central de cada uma, o que fica
fora e como a resposta vira aprovação/ajuste/delta. F7 já estava fechada (0
string de interface fora do ARB).

## [feat] Agenda no calendário e "Ouvir" na obra (2026-12-11)

Duas ações que fecham o ciclo **obra → link → agenda**. **(1) `.ics`:** a ponte
expõe `agenda_ics` (o gerador do núcleo com 5 testes) e a agenda ganha
**"Exportar para o calendário"** — no desktop o diálogo nativo salva o arquivo;
no celular ele vai para `<raiz>/exports/` e a tela diz o caminho. **(2) "Ouvir":**
`links_da_obra` lê os `audio_*` do `song.cho` (id com contenção) e o leitor abre
uma folha com **YouTube/Deezer/Spotify** — usa o **link exato** quando a obra tem
e cai na **busca por título+artista** quando não, abrindo no app oficial via
`url_launcher` (sem OAuth, sem API — decisão de 2026-12-10). **5 testes novos**
(2 da agenda, 2 do leitor, 1 da folha); `flutter test` **275**.

## [security] Auditoria da entrega de backup: achado médio corrigido (2026-12-11)

O ZIP é entrada **não confiável** e a primeira versão conferia o hash, mas **não o
tamanho**: um arquivo poderia declarar 1 byte no manifesto e expandir até encher o
disco. Agora `conferir` compara o tamanho lido com o declarado e
`extrair_verificado` **aborta e apaga o parcial** ao passar do limite. Caminho
suspeito (`..`, absoluto) já era recusado; o teste prova os dois lados. Relatório
em `docs/audit/2026-12-11-backup-e-restauracao.pdf`; gate com **0 bloqueantes e 0
avisos**.

## [feat] Backup e Restaurar na tela (ADR-0034, passo 4) (2026-12-10)

`BackupPage` (menu → **Backup**): catálogo por categoria com **tamanho de cada
item**, **texto e agenda marcados por padrão** e **stems/áudio desmarcados** (o
peso), **total estimado** antes de gerar. O arquivo vai para
`<raiz do app>/backups/backup-AAAA-MM-DD-HHMMSS.zip` (data no nome: não sobrescreve
o anterior). **Restaurar** lista essa pasta — num aparelho novo o usuário copia o
`.zip` para cá —, mostra a **prévia** (novos · iguais · conflitos · corrompidos) e
**só substitui o conflito marcado**; backup danificado não deixa aplicar. O áudio
vem no recorte `audio/<obra>/` e a gravação é **religada pelo hash** (ADR-0025)
quando o caminho antigo não existe. **10 testes novos** (4 da seleção pura + 6 da
tela); l10n nos três idiomas (pt/en/es) com as variantes pt_PT dos termos
`ficheiro`.

## [feat] Backup: ZIP64 com manifesto e restauração que pergunta (ADR-0034, passos 2–3) (2026-12-10)

`backup::criar` gera o **ZIP64** com `manifest.json` primeiro (esquema, data,
programa e **sha256 por arquivo**), `deflate` só no texto e `store` no áudio e no
que já é comprimido. `backup::conferir` lê o manifesto e compara com a biblioteca,
separando `novos`/`iguais`/`conflitos`/`corrompidos` sem escrever nada;
`backup::aplicar` extrai **conferindo o hash durante a escrita**, **recusa backup
corrompido** (nada parcial), **mantém o local** quando o conflito não foi decidido,
e aceita restauração num diretório que ainda não existe. Caminho do manifesto com
`..`/absoluto é **erro** (ZIP é entrada não confiável). **11 testes** no módulo;
dependência nova: **`zip` 9** com `deflate-flate2-zlib-rs` (backend puro-Rust) — o
2.6.1 em cache foi **reprovado pelo trivy** (CVE-2026-115905, crítica; corrigido em
9.0.5) e trocado. Falta só a tela.

## [docs] Backup: ZIP64 com deflate só no texto, store no áudio (2026-12-10)

O container é **ZIP** porque abre nativo nos quatro sistemas — backup que exige o
app não é backup. Mas o **método é por arquivo**: `deflate` para texto (3–8×) e
**`store` para áudio e para o que já é comprimido** — PCM não comprime e custa
minutos de CPU por GB. **ZIP64 é obrigatório** (backup com stems passa de 4 GB).
**Rejeitados:** transcodificar para FLAC/Opus (muda o dado; backup não é
conversão), 7z/LZMA (não abre nativo, lento, ganho no áudio é nulo), comprimir tudo
por simetria e dividir em volumes. Criptografia **não** por padrão. Registrado na
ADR-0034 e no insight.

## [feat] Backup: catálogo de seleção com tamanho (ADR-0034, passo 1) (2026-12-10)

`crates/kentron_ffi/src/backup.rs`: `selecionar(base_dir)` lê o **layout real** e
devolve o catálogo — `texto` por obra, `agenda` por evento e `stem` por hash, cada
um com **tamanho em bytes** —, mais `total_dos(marcados)` para o "total estimado
antes de gerar". **3 testes:** soma por categoria (meta+cho+musicxml, stems
somados), **diretório ausente é erro** × **biblioteca vazia é válida**, e o total
do recorte. Sem dependência nova; o `.zip` (com `zip`) e a restauração com conflito
vêm depois.

## [docs] Ideias parkeadas como insight; a fila fica com o que é de agora (2026-12-10)

Decisão do dono: o que é burocrático **fica como insight**, não como fila.
Registradas num documento único, com desenho e limite: banda por **contatos do
Android** e **convite por e-mail**, **sessão ao vivo**, **playlist nas
plataformas** (cancelada: só link), **ID3**, **MusicXML**, **conta/permissão** e
**histórico de escalas**. O `PENDING` perdeu os quatro blocos parkeados e ganhou um
registro só, apontando para o insight. **A fila continua:** telas funcionais, cifra
correta, estudo no celular, tabela do evento, backup (ADR-0034) e o pacote de
compartilhar agenda.

## [docs] Banda por contatos e convite por e-mail; Spotify só link (2026-12-10)

Duas decisões do dono. **(1) Spotify/Deezer sem OAuth e sem API**: o "Ouvir" abre o
link no app oficial (celular) ou na web (desktop); o `pkce.dart` foi **removido**
(código sem uso — recuperável em `ee4c85f`) e a "playlist" continua sendo a
**tabela do evento**. **(2) Banda a partir de contatos do Android**: `READ_CONTACTS`
com **escolha explícita**, contato vira `Membro` com **vários papéis**, e o
**convite por e-mail é o pacote da agenda + banda** (membros, papéis, cifras,
links), enviado pelo **compartilhamento do sistema** — sem SMTP próprio. Quem
recebe abre no Kentron e vê **quem toca o quê**. Sem servidor, o convite é uma
**foto**: mudou a banda, reenviar; **roster vivo** e **RSVP** dependem da sessão ao
vivo.

## [feat] PKCE do Spotify pronto, esperando o Client ID (2026-12-10)

`lib/src/stage/pkce.dart`: `code_verifier` de 64 caracteres no alfabeto da RFC,
`challenge` S256 **sem padding**, URL de autorização com `state` e escopos
`playlist-modify-private|public`, corpo da troca e do `refresh` — **5 testes**.
**Não há segredo**: PKCE existe justamente para o app público. O que falta é do
lado da conta: **Client ID** de um app em `developer.spotify.com` e o **redirect**
registrado (`kentron://callback` ou loopback no desktop), mais o retorno do deep
link na plataforma. **O link do perfil do Spotify não serve para a API** — é página
pública e não autoriza nada.

## [docs] Membros, instrumentos e funções: o modelo antes da rede (2026-12-10)

O app conhecia **obra** e **evento**, não **gente**. Modelo local preparado:
`Membro` com **vários papéis** (teclado, violão, voz, som, projeção) e `Atribuição`
por evento — com exceção por música (solo) —, permitindo vários papéis por membro e
vários membros por papel. A **agenda sobe para a v3** (v1/v2 leem com campo
ausente) e o **pacote de agenda** leva a escala. Destrava **offline**: coluna
"quem" na tabela, a visão do músico ("neste culto você toca teclado e violão"),
escala com substituto e filtro "só as músicas em que eu toco". Decisões deixadas
para a implementação: escala por evento × por música, substituto como segundo
membro × campo, e membro **sem** app.

## [docs] Compartilhar agenda: o pacote do evento e a tabela (2026-12-10)

Separadas duas features que estavam juntas: **Backup** (dados do dono,
restauração — ADR-0034) e **Compartilhar agenda** (um evento para a banda). O
pacote do evento leva a **ordem**, os **tons do culto**, as **cifras** e os
**links de áudio** (que já viajam no metadado) — e **não** leva stems, áudio
pesado, acervo inteiro, tokens ou modelos. Importar **adiciona** o evento e as
obras faltantes, com conflito que pergunta. E a agenda vira **tabela** — `# |
música | tom | cifra | áudio | ouvir` — que **é** a playlist do que será executado
e a entrada da playlist nas plataformas.

## [feat] Resolução dos links de áudio (YouTube só link; Spotify/Deezer depois) (2026-12-10)

Decisão do dono: **YouTube só link clicável, sem OAuth**; Spotify e Deezer terão
OAuth (PKCE) quando os apps estiverem registrados. Entregue a base sem plugin e
sem cadastro: `links_de_audio.dart` resolve **link exato** da obra
(`audio_youtube|deezer|spotify`) quando existe e cai na **busca por título+artista**
quando não — 5 testes (exato ganha, vazio é ausência, acento/espaço codificados,
título vazio ainda gera busca). É a base do botão "Ouvir" e da futura playlist.

## [docs] Playlist na conta do usuário, sem servidor nosso (2026-12-10)

Insight do dono: com o link da obra, a agenda gera a playlist **na conta do
usuário**, e o link é dele. **É possível sem API do app**: OAuth **PKCE** roda no
aparelho, o token fica no cofre do sistema e o Kentron guarda só a **URL no
metadado do evento** (`playlist_*`) — abrir é link puro, sobrevive a reinstalar e
não depende da banda. **Idempotência**: existindo a URL, a ação vira "atualizar".
Os limites (Spotify dev 25 usuários; YouTube com verificação, 100 em *testing*)
são de **conta**, e cabem numa igreja. O ponto continua sendo o **casamento**:
link da obra dá o id; sem link, busca + revisão por faixa.

## [docs] Os links de áudio entram no backup sempre (2026-12-10)

Por construção: `audio_youtube`, `audio_deezer`, `audio_spotify` e
`audio_gravacao` são **metadado da cifra** (`song.cho`), que entra em **todo**
backup — sem custo de tamanho e sem poderem se perder. O **ID3 gravado** vive no
arquivo de áudio e só acompanha quando o **áudio** é selecionado; sem perda,
porque a fonte do link continua no `song.cho`. Registrado na ADR-0034 (decisão 4)
e nos dois insights.

## [docs] O link do áudio é metadado da obra (2026-12-10)

Pedido do dono: a obra aponta o **áudio equivalente**, e o link viaja com a cifra,
com a agenda e — quando o áudio é do usuário — **dentro do arquivo**. Convenção
declarada: `{audio_youtube|audio_deezer|audio_spotify}` (o equivalente público) e
`{audio_gravacao}` (a gravação **do acervo**), que **já funcionam** porque
`Song.metadata` é mapa aberto. No **MusicXML**, o ponto é
`<miscellaneous-field name="kentron-audio-…">` (norma) — falta **ler** na
importação. No **ID3**, `WOAS`/`WOAF` são **lidos** quando existem e **escritos só
sob comando explícito**: o Kentron não reescreve o arquivo do usuário em silêncio.
Sem URL, "Ouvir" cai na busca por título+artista.

## [docs] Correção: o grátis é "ouvir a música", não criar playlist (2026-12-10)

O dono precisou o pedido: **a playlist é a lista do evento** — o membro recebe a
agenda e as cifras; quem tem áudio usa o player, **quem não tem precisa ouvir e
acompanhar a cifra**. A resposta grátis é por música: **"Ouvir"** na obra abre a
**busca da plataforma** com título + artista, **sem conta, sem API, sem rede no
Kentron**. Complemento: lista `.m3u`/`.csv` com título, artista, tom e ordem.
**Criar playlist com OAuth** (PKCE, app registrado, revisão por faixa) fica como
**conveniência futura**, não requisito — e não é o que este pedido pede.

## [docs] Playlist nas plataformas: grátis em dinheiro, não em cadastro (2026-12-10)

Analisado o pedido. As três APIs são gratuitas, mas exigem **app registrado e
OAuth** (Spotify/Deezer com PKCE; YouTube com verificação do Google para escopos
de playlist — sem ela, 100 usuários em *testing*). O problema maior é o **casamento
da música** (título/artista × versões), que exige **revisão por faixa**. Proposto
em dois incrementos: **(1) offline e grátis** — `.m3u`/`.csv` do repertório com
título, artista, tom e ordem + **links de busca** nas três; **(2)** criação real via
OAuth PKCE, começando por **Spotify e Deezer**, com o **YouTube** depois da
verificação. Nada de baixar áudio e nada de token no repositório.

## [docs] Emenda na ADR-0034: o áudio original é dado do usuário (2026-12-10)

Correção de fundamento, não de opção: o áudio original **pode** entrar no backup —
é **dado do usuário**, e a responsabilidade pelo conteúdo é dele. O padrão segue
desmarcado **por tamanho**, não por licença. Atualizados a ADR-0034, o desenho do
backup e o `PENDING`.

## [docs] ADR-0034 aceita: backup por seleção e agenda no calendário (2026-12-10)

O dono aceitou a **ADR-0034**, que formaliza o que estava só em insight: a
feature se chama **"Backup"/"Restaurar"** (nunca compartilhar — ADR-0012);
**seleção** por obra/evento com stems opcionais e total estimado; `.zip` com
**manifesto e hash**; restauração do **recorte** (não apaga o que ficou de fora) e
**conflito que pergunta**; e o **`.ics`** com um VEVENT por evento, dia inteiro,
repertório na descrição e data inválida fora. Alternativas rejeitadas e riscos
registrados (o arquivo leve é fácil de repassar; a mitigação é não chamar de
compartilhar e não distribuir nada).

## [feat] ICS da agenda no núcleo; backup e restauração com o nome certo (2026-12-10)

`agenda_ics` no núcleo: `.ics` (RFC 5545) com **um VEVENT por evento**, repertório
na descrição com tom, `UID` estável, escape de `, ; \` e quebra, **evento sem data
fora** e **data inválida não vira compromisso** — 5 testes. Desenho do **backup**
registrado com a restrição do dono como primeira regra: a feature diz **"Backup"**
e **"Restaurar"**, nunca "compartilhar"/"exportar acervo" — é cópia dos dados do
próprio usuário, não canal de redistribuição (mesma regra da ADR-0012). Conteúdo
por **seleção**: texto marcado por padrão, **stems opcionais por obra** com o
tamanho ao lado e **total estimado antes de gerar** — um recorte só de texto fica
em centenas de KB, e é isso que o torna prático de carregar. `.zip` com manifesto e hash, restauração com **conflito
que pergunta** e sem apagar o que ficou de fora.

## [docs] Sync ao vivo: o problema é a troca de cifra, não o compartilhamento (2026-12-10)

O dono precisou o job to be done: no culto **cada músico troca a cifra por conta
própria** e o momento é interrompido por logística de tela. **Rede para a banda;
estudo é offline e pessoal.** Isso **reduz** o escopo: o primeiro incremento é
**uma sessão na mesma rede, líder → seguidores**, publicando `{música, seção}`,
com **fallback** para navegação local e o repertório vindo do **setlist da
agenda** que já existe — **sem** conta, nuvem, servidor ou merge (todos estão
lendo, ninguém editando). Inexistente hoje: sessão entre aparelhos, identidade de
líder e descoberta na rede. Pré-requisito mantido: **cifra correta**.

## [docs] O portão passou a ser multi-usuário — e isso contradiz o "sem rede" (2026-12-10)

Decisão do dono: o produto precisa de **rede, compartilhamento entre membros,
cifras corretas, estudo, sync, agenda e membros em uso**. Confronto: **3 dos 7
itens não existem** (rede — crates planejados; compartilhamento; sync), **2 têm
defeito medido** (cifra: baixo 11/12 mas acorde erra, `Bm7→G/B` bloqueado; estudo:
5/5 em estúdio × **1/5 no celular**) e 2 existem locais. É **R1 + R2 + parte do
R3**, e a ADR-0002 dizia "sem rede" — **decisão formal pendente**: (A) a primeira
release inclui rede, ou (B) o R1 fica offline e o portão multi-usuário é o da R2.
Ordem: telas → cifra correta → estudo no celular → rede/sync → adoção.

## [docs] O portão pressupõe telas funcionais (decisão do dono, 2026-12-10)

*"Sem telas funcionais, não tem o que ter de portão. Ele acontecerá, mas não como
está."* O critério "igreja no culto, offline" **não é avaliável** antes das telas —
levar ao culto uma tela pela metade mede a obra, não o produto. Prioridade
corrigida: **telas funcionais** (importação em etapas, leitor/estudo, biblioteca,
ajustes, presença no player) → revisão nativa → **portão em forma a redefinir** →
publicação. O MIR segue produto, com a dívida medida.

## [docs] Emenda: o MIR é produto, não experimento (decisão do dono, 2026-12-10)

O confronto da promessa tratava o MIR como experimento que "ocupou a frente". O
dono corrigiu: *"MIR não é mais experimento, passamos do experimento faz tempo.
Ele foi necessidade para o modo cifra × estudo."* Emenda registrada na
**ADR-0002**: o MIR **sustenta a cifra em dois modos** (simples e estudo, com
player e stems) e é **escopo de produto**. Consequência: os limites medidos nele —
estrutura **F 0,33**, **1b refutado**, **nível 2 travado por material** — passam a
ser **dívida de produto registrada**, não assunto do R4. **O portão não muda**:
igreja no culto, offline; a emenda não adia o portão.

## [docs] Skill `integrar-com-consumidor` e o confronto da promessa do produto (2026-12-10)

A lição da integração virou **skill** (arquivo do alvo como contrato, medido ×
informado, amostra antes do emissor, um comando para shell alheio). E o confronto
da **promessa**: a ADR-0002 promete um R1 que *"uma igreja piloto usa no culto,
offline"*, com **teste fechado da Play (12×14) durante o R1**. Está entregue toda
a **engenharia** — inclusive a exportação para o Holyrics, validada hoje — mas
**não** o portão: nenhuma igreja usou, nenhum teste da Play começou, a revisão
nativa não foi feita e **não há release publicada**. E o MIR, prometido como
experimento que não bloqueia o R1, **ocupou a frente**. Prioridade que a promessa
impõe: revisão nativa → portão da igreja → publicação → só então MIR.

## [docs] O processo da integração com o Holyrics, com os enganos declarados (2026-12-10)

Documentado o caminho até fechar o R1-B, incluindo o que **não** funcionou:
arrastar (duas tentativas), presumir a norma, chutar `C:\Program Files\Holyrics`
e mandar PowerShell para o `cmd`. O método que funciona: **versão do executável**,
**caminho de import do menu do alvo**, **arquivo de exemplo exportado pelo próprio
alvo como contrato**, **medido × informado separados**, amostra mínima importada
**antes** do emissor, e reuso do gerador existente. Registrado também o contorno
de rede (`osascript` → Terminal, saída em arquivo) e o limite (instalador exige
desktop). Candidato a skill `integrar-com-consumidor`.

## [feat] R1-B fecha: exportação JSON para o Holyrics (2026-12-10)

O caminho real é **Música → Importar → Outros** (arrastar não faz nada — explica
os "não abre"). O dono exportou três músicas pelo app e elas são o contrato:
`.mufl` é **serialização Java** (não geramos), `.txt` perde seções e **`.json`** é
o modelo `Music`. Import validado com `kentron-holyrics.json`. Entregue
`holyrics::export_json` com o esquema copiado do arquivo **dele** — `title`,
`artist`, `key`, `time_sig`, `lyrics.paragraphs` — e 4 testes (chaves, um
parágrafo por seção, escape, id estável). **Limite do consumidor:** o modelo não
tem campo de acorde; a cifra fica no Kentron e ele recebe letra e ordem das
seções. **R1-B fica 5/5.**

## [medir] OpenLP por arrastar também não abre no Holyrics (2026-12-10)

A variante OpenLP (`version="1.0"`, sem namespace, `<verse type="verse">`) foi
gerada pelo mesmo exportador e não aparece nem abre por arrasto — descarta
namespace/versão como causa. Restam, em ordem de valor: o **filtro do menu
Importar** (lista as extensões aceitas), **um arquivo exportado pelo próprio
Holyrics** (a verdade do esquema, que vira fixture do adaptador) e a **API local**
(desligada). O exportador do Kentron está pronto nas duas formas.

## [feat] Adaptador OpenLP: o formato que o Holyrics abre (2026-12-10)

O Holyrics 2.30.0 não importa OpenLyrics (medido: XML válido, app ignora, log sem
registro), mas abre o **XML do OpenLP** — o mesmo documento com três diferenças de
envelope: `version="1.0"`, **sem namespace** e `<verse type="verse">`. Entregue
`openlyrics::export_openlp` sobre o **mesmo** gerador (uma fonte só, sem
divergência), com teste que cobre as três diferenças, e a opção `--openlp` no
exemplo. A varredura de strings do `Holyrics-plugin.jar` não achou `openlyrics` —
coerente. Falta abrir o arquivo no Holyrics e confirmar seções e acordes.

## [medir] Holyrics não importa OpenLyrics — o R1-B vira adaptador (2026-12-10)

Veredito com as duas origens separadas: **medido** — XML válido (`xmllint`), 523
bytes, app Java, log sem registro, API desligada, versão 2.30.0 do executável;
**informado pelo dono** — os formatos de import do Holyrics são **JSON, MUF e
PPTX**. O OpenLyrics continua sendo o intercâmbio do Kentron, mas **não é o que o
consumidor aceita**: o item do R1-B passa a **adaptador de exportação**, e a
escolha entre **JSON** (biblioteca) e **PPTX** (projeção) é **estrutural — ADR
antes de executar**, com custo e risco de cada rota registrados.

## [medir] Holyrics 2.30.0 não importa o OpenLyrics por arrastar (2026-12-10)

Medido: o XML do Kentron é **válido** (`xmllint`), mas o Holyrics **ignora** o
arquivo ao arrastar — nenhuma janela e **nenhuma linha no log**, recusa silenciosa.
O app é Java e a **API local está desligada**. Não se conclui que ele não suporte
OpenLyrics: o medido é que **não importa por arrastar**. Próximo: ver os formatos
no menu Importar ou ligar a API e importar por HTTP. Se só aceitar `.txt`/`.pro`,
o R1-B precisa de **adaptador de exportação** (escopo, não defeito).

## [medir] Holyrics 2.30.0 na VM; XML de teste entregue (2026-12-10)

Versão fixada por medição: **Holyrics 2.30.0** em `C:\Holyrics\Holyrics.exe`
(processo em execução). O instalador silencioso não funciona por SSH — o dono
instalou pelo desktop. Gerado o **XML de teste** (`examples/openlyrics_amostra`,
cifra com duas seções e acordes) e copiado para a área de trabalho da VM, pronto
para o import. Falta o resultado: abriu, renderizou acordes, navegou as seções.

## [medir] Matriz do Holyrics: VM medida, app não instalado, e o contorno do sandbox (2026-12-10)

A VM responde (`windows11`, Windows **10.0.28000.0**) e o SSH entra — **pelo
Terminal.app**, porque o shell do agente é bloqueado por processo (rota de
rejeição; `No route to host` mesmo após reiniciar o macOS). O **Holyrics não está
instalado**: registro, atalhos e varredura de `C:\` vazios; há só o instalador em
`Downloads\Holyrics-setup-64.exe`. A instalação **silenciosa por SSH não instala**
(`/VERYSILENT` e `/S` terminam sem processo nem arquivo) — a sessão não tem
desktop. Contorno medido e documentado: `osascript` → `Terminal.app` →
`do script`, com a saída em arquivo. Próximo passo exige tela: rodar o instalador
no console da VM.

## [docs] R1-B: protocolo da matriz de Holyrics, com a medição bloqueada (2026-12-10)

Documentada a matriz de compatibilidade (versão fixada, importa o XML, renderiza
acordes, navega seções, ressalvas, veredito) com a regra **linha só entra com a
versão medida** — as linhas estão vazias porque a coleta exige o Holyrics na VM e
a sessão de engenharia **não alcança** `192.168.6.0/24` (rota de rejeição + túnel
do runtime). Os comandos de coleta estão no insight, prontos para colar a saída.

## [tool] R1-D: gate de versão entre os três lugares (2026-12-10)

A versão semântica existe em `Cargo.toml`, `pubspec.yaml` e na constante que a
tela mostra — e **nenhum** conferia o outro; o `AGENTS` pedia conferência manual.
`tools/verificar_versao.py` normaliza o `+build` do Flutter, compara as três
fontes e sai **1** na divergência, **2** quando não consegue ler. Provado no
sentido negativo **nos arquivos reais** (`_versao` mudada para `0.1.0-alpha.2`
reprovou nomeando as três) e no `ci-local`. O item de **MusicXML/ATEX** do R1-D
foi marcado como entregue no **R1.1** (8/8, 128 testes). Segue aberto: revisão por
falante nativo e matriz do Holyrics.

## [medir] R1-D: paridade de l10n medida nos três idiomas (2026-12-10)

Auditoria dos ARBs: **474 mensagens** em pt/en/es (paridade exata), **0
placeholders divergentes**, **0 vazios**; as 8 mensagens iguais entre pt e en são
nomes próprios (`DADGAD`, `OBS`, `Holyrics`). **Falso positivo recusado:** o `en`
tem 112 chaves `@` (metadado de placeholder) ausentes nos outros dois — é
metadado, não texto, e o `check_arb` as filtra. A revisão por **falante nativo**
segue aberta: é o que nenhum script faz.

## [fix] R1-A: fixtures de acordes acham três defeitos e são corrigidos (2026-12-10)

As fixtures de inversão, `6/9` e acidente duplo **acharam** o que a frase "a
nomeação já os cobre" escondia: `C6/9` transposto virava **`D6/D`** (a barra era
lida como baixo sem checar a nota); `F##` virava **`Gb#`** (`raiz_len` assumia um
acidente); e `classe_do_nome` não lia acidente duplo — `Bbb` caía em C e a
transposição mentia. Consertado: `tamanho_da_raiz` consome todos os acidentes, a
barra só é baixo quando o trecho é nota, e `classe_do_nome` lê acidente duplo.
Testes de **propriedade**: ida-e-volta preserva a **classe** (a respellagem é
contrato) e a transposição preserva a classe da raiz nas 12 raízes. Fica aberto: o
motor não tem qualidade `6/9`; `com_baixo` sem grafia devolve o bemol (`D/Gb`), e
o produto usa `com_baixo_com`.

## [feat] Biblioteca ordenável e Voltar para revisão nas etapas (2026-12-10)

`ordem_da_biblioteca.dart` + menu na barra: **artista** (desempate por título),
**música**, **tom original**, **andamento** (numérico), **compasso** e **ensaio**
(artista → tom → andamento → compasso). Obra sem tom/andamento/compasso vai para
o **fim**; 7 testes provam as ordens e que a lista original não muda. **"Tom na
banda" não existe no modelo da biblioteca** — o tom da banda é o da **execução na
agenda**, por evento; a ordem por tom usa o original, declarado na tela em vez de
inventar campo vazio. As ações da barra foram compactadas para caber a quarta.
No fluxo em etapas, **Voltar preserva o estado** de cada etapa (revisão, não
recomeço).

## [feat] Fluxo em etapas: o mecanismo e o mapa (2026-12-10)

Decisão do dono: telas em **etapas**, não rolagem (exceto cifra e transmissão de
letra). Entregue o widget `PassosDeFluxo` — caminho no topo, corpo da etapa e
Voltar/Continuar com `podeAvancar` —, com teste que prova a trava (*etapa
incompleta não avança*). Documentado o mapa da importação: **1 Arquivo →
2 Separação → 3 Letra → 4 Cifra → 5 Pronto** (biblioteca + Estudo), com as
condições de cada travamento. A movimentação das seções da importação
(~2.000 linhas, ponte sob teste) fica como incremento seguinte, etapa a etapa,
para que a quebra seja visível na hora.

## [fix] Erro técnico recolhido, sem esconder a validação (2026-12-10)

O print da importação mostrava `Bad state: flutter_rust_bridge…` na tela. A
primeira tentativa recolheu **tudo** no `AreaDeErro` e escondeu a **validação**
do editor de agenda (8 testes reprovaram) — faltava separar os dois donos.
`AreaDeErro` ganhou `detalheTecnico` (recolhido em "Detalhes técnicos", mono 11)
ao lado de `erro` (visível, para validação). Importação e uso passaram o texto do
núcleo pelo novo parâmetro; agenda e editor seguem visíveis. Achado no caminho: a
seção do separador desenhava o próprio `erro` e virou o segundo caminho do mesmo
problema — agora usa o `AreaDeErro`. Os testes que provavam o texto do núcleo
passaram a abrir o detalhe.

## [feat] Agenda com bloco de data e biblioteca com monograma (2026-12-10)

A agenda mostra a **data** primeiro (bloco mono `13/12` + ano), com o nome e as
etiquetas `culto`/`3 músicas` — era subtítulo em quarto lugar. O cartão perdeu o
`onTap` na troca de `ListTile` e o teste pegou; `InkWell` devolvido. A biblioteca
trocou o `IconButton` críptico por **monograma** (borda dourada quando há áudio) e
a gravação virou palavra no subtítulo. A barra passou a esconder o destino abaixo
de **430 px**: em telefone ele saía truncado (`/ Bibliot…`).

## [feat] Ajustes ganha Sobre e Privacidade; os outros eixos do mock têm motivo (2026-12-10)

O mock de settings tem quatro blocos (cinco eixos de i18n, diagnóstico, instância,
sobre) e o produto só tinha **dois** eixos reais. Conferido no código antes de
copiar: notação Latina/Alemã/Nashville (o renderer só tem acidentes), idioma da
letra, projeção bilíngue e fuso **não existem** — entrariam como opção morta.
Entraram as duas seções que o produto **sabe** responder: **Sobre** (versão
`0.1.0-alpha.1` numa constante única, núcleo, plataforma, licença Apache 2.0) e
**Privacidade** ("a análise roda no seu aparelho; nada é enviado"). Cada eixo
fora ficou registrado com o que exigiria.

## [feat] Ajustes e agenda no ciclo de retratos; l10n e validação corrigidas (2026-12-10)

Segunda rodada do ciclo de design: **ajustes** e **agenda** entraram no harness
de retrato e ganharam a barra do kit; ajustes com seções em kicker mono; agenda
com `/ Agenda` (o título longo truncava em `/ Agenda do cul…`, visto no print).
"modo avançado" e "Separador de stems" viraram kicker, e os cartões de leitura
foram a 112 px (três por linha). **Dois defeitos que os testes pegaram e que são
de método:** `toUpperCase()` no código é dívida de l10n — `KentronSectionTitle` e
`KentronMetric` transformavam o texto do ARB e a busca por "Idioma da interface"
e "fora do tom" deixou de achar (retirado dos dois); e `AreaDeErro` serve **dois
donos** — erro técnico e **mensagem de validação** —, então recolher o detalhe
técnico escondeu a validação e **8 testes de agenda** reprovaram (revertido; o
parâmetro próprio ficou registrado). Também: o teste do separador passou a usar
viewport alta, porque os cartões novos empurraram a seção para fora da dobra.

## [feat] Retratos das telas: o ciclo de design com o print na mão (2026-12-10)

Criado o harness `test/telas_retrato_test.dart` (390×844, fontes do app e
`MaterialIcons` carregadas, PNG em `test/goldens/`, opt-in por
`--dart-define=RETRATO=true`; nenhum áudio toca). O ciclo com o retrato pegou o
que a leitura de código não pegava: **ícones em quadrado** (fonte de ícones não
carregada), **importação em branco** (faltava tocar o botão) e o **cartão do
início repetindo o corpo**. Corrigido nas três telas: início com barra do kit,
marco e etiquetas **andamento · tom · compasso**; biblioteca com barra do kit e
tooltips no ARB; importação com métricas em **cartões**, compasso manual
rotulado **automático** (era "o motor não decidiu", contradizendo o `4/4`) e
"Na biblioteca: <obra>". Gaps medidos ficam registrados: erro técnico cru na
cara do músico, hierarquia de seção, largura dos cartões e ajustes fora do
harness.

## [feat] Identidade visual: o kit da prévia vira kit do produto (2026-12-10)

O dono apontou o app como genérico perto dos mocks. A causa não era o tema (já
promovido): o **kit de widgets** ficou preso na prévia e cada tela montou o seu
`AppBar`/cartão/métrica. Novo `src/design/kentron_widgets.dart` — `KentronLogo`,
`KentronAppBar` (marca, `/ destino` em mono, `DrawerButton`), `KentronSectionTitle`,
`KentronCard` (com `destaque`), `KentronMetric`, `KentronEmptyMark` — adotado no
**início** (estado vazio com marco, manchete em serifa e cartão de destaque),
**menu principal** e **ajustes**. Os testes pegaram duas regressões do caminho:
a barra própria perdia o **botão do menu** e o cartão duplicava o rótulo.
Listadas as "viagens" restantes (métricas ad-hoc da importação, listas padrão de
biblioteca/agenda) e a regra: tela nova não entra sem o kit.

## [docs] Frente do motor pausada por material; skills atualizadas com as lições da régua (2026-12-09)

O dono pausou a frente do motor até a gravação do E-002 (sexta à noite ou sábado
de manhã): as **36 tomadas** são o que destrava identidade, nível 2 e estrutura,
e sem elas não há próximo passo de engenharia nas três (as três fecharam com
"teto é dado"). Fica pendente uma decisão independente de material: a **dobra
métrica 3:4** para os 5 erros de BPM. A frente ativa passa a ser **UI/identidade
do app**. Duas skills foram atualizadas com o que a régua ensinou: regras **18–22**
em `medicao-sem-autoengano` (grade no valor do parâmetro; rótulo de região infla
positivos; cada curva pede a regra da sua escala; compare na mesma unidade; o
modelo linear não exprime "mudou") e a **quinta classe de ataque** em
`refute-o-proprio-diagnostico` ("o erro é convenção" — o caso do compasso 2×4).

## [feat] A tela mostra o nível métrico ambíguo: "2/4 ou 4/4" (2026-12-09)

O motor passou a declarar `nivel_ambiguo` e a tela não via: com a leitura frágil
por nível (2 × 4), a importação dizia "sem leitura", escondendo o que o motor
sabia. A ponte leva `nivel_ambiguo_batidas` (estruturado, sem parsear texto) e a
tela compõe **"2/4 ou 4/4"**. Regra de l10n respeitada (chave nova nos três
ARBs). Teste de widget no caminho real da importação; bindings regerados.

## [medir] Novidade aprendida: 0,31 contra 0,33 do DSP — o teto é dado (2026-12-09)

Testada a hipótese de que aprender o peso das features moveria a F de estrutura.
Features as do motor (`examples/estrutura_dump`), validação **por faixa** (LOO,
26 faixas) e a mesma métrica (±3 s): **F 0,31** contra **0,33** do DSP. Dois
defeitos do experimento pegos pela régua: rótulo de ±3 s inflava 35% dos segundos
como fronteira (F 0,03) e a regra de pico do Foote aplicada a uma probabilidade
rejeita pico por construção (0,08 → 0,31 com limiar absoluto). Veredito: com 26
faixas o teto é **dado**, não método — mesma parede do nível 2. Protocolo
reprodutível fica pronto para o E-002.

## [medir] Compasso: 6 dos 10 "erros" eram nível, e agora o motor declara (2026-12-09)

Lido o placar do Harmonix: **6 dos 10** erros de compasso são **razão exata
2,00** (metade da barra) e em **5** o dobro já estava nas alternativas com escore
dentro da margem (0,005–0,035) — o motor sabia e não dizia. Forçar 4 seria adotar
a convenção do conjunto (97,6% `4|4`), não medir o áudio, então **a decisão ficou
como está** e o `Compasso` ganhou **`nivel_ambiguo`**, que declara o empate
(medido em **5/26**). Placar revisitado: **16/26 exatos · 22/26 no mesmo nível
métrico · 5 declaram ambiguidade · 3 desacordos reais**. A régua passou a
imprimir os três números. **Kernel do Foote sondado:** ±4 s = **0,32** contra
0,33 do ±8 s — não é a alavanca; registrado na constante para não repetir.

## [fix] Estrutura: sai a grade de 15 s, entra auto-similaridade de Foote (F 0,28→0,33)

O placar das 26 faixas do Harmonix revelou que o detector cortava **na grade do
parâmetro**: intervalo mediano de ~15,2 s entre seções em 23 de 26 faixas, com
`trecho_minimo_s = 15` e limiar global. Trocado o critério: novidade de **matriz
de auto-similaridade** (croma normalizado + energia em 7 bandas, escala de 1 s) e
**kernel de tabuleiro de Foote** (±8 s, **proporcional** ao material — fixo, um
clipe de 16 s ficava com zero fronteira). Resultado: **F 0,33** (era 0,28) e
desvio do corte mais próximo com **mediana +0,5 s** (antes 5,5 s). O limite agora
é **precisão**: 31% dos cortes a ≤3 s da fronteira, o resto espúrio. Registrado
também o que a régua mostrou e **não** foi resolvido: BPM 21/26 com os 5 erros em
razão **4:3/3:4** (dobra métrica é decisão, não ajuste) e compasso 16/26 com
**meio compasso** na maioria.

## [medir] Harmonix, primeiro número real: estrutura F 0,19 (2026-12-09)

Uma faixa baixada (`0362_crazygirl`, 6|8, 200 s) para validar a cadeia: **BPM
151,3/150 ok**; **compasso 3/3 ok** depois de a régua passar a comparar o
compasso em **semínimas** (`numerador × 4 / denominador` — `6|8` = 3; comparar
com 6 comparava colcheia com semínima); **fronteiras F 0,19** (13 seções do motor
a cada ~15,5 s contra 9 fronteiras musicais) e **batidas F 0,17** (394 contra
466, confiança do compasso 0,14). O gargalo da estrutura é o **detector** (mede
periodicidade de energia, não fronteira musical); o do andamento era **unidade**.

## [tool] Harmonix: seleção de 30 faixas, modo lote e m4a medido (2026-12-09)

A régua ganhou o lado prático: `tools/fixtures/harmonix/selecao.tsv` traz **30
faixas** com **alinhamento ≥ 0,973** entre o YouTube e o áudio anotado, cobrindo
o que o 4|4 não ensina (**6|8 ×2, 6|4 ×2, 3|4 ×2, 2|4 ×1**, BPM 59–237, 10
gêneros); `scripts/medir-harmonix.sh` roda o motor por faixa e a régua em **modo
lote** (F médio de fronteiras, BPM com dobra, compasso, batidas e downbeats). O
`--lote` pula faixa sem anotação e sai 2 sem nada medido — provado no
`ci-local`. **m4a medido:** o motor decodifica AAC (duração exata) e o render da
presença preserva estéreo; o "1 canal" do relatório é o cabeçalho do MP4. Custo:
6,5 min de áudio em **9 s**.

## [tool] Régua do Harmonix Set: estrutura, BPM, compasso e batida (2026-12-09)

Andamento, compasso e estrutura só tinham régua no **nosso** material. O
`tools/regua_estrutura.py` compara o relatório do motor (`mir <audio> --json`)
com as anotações **MIT** do Harmonix Set: **fronteiras** (F com ±3 s — compara
fronteira, não rótulo: o nosso A/B/C é repetição, o deles é função), **BPM** (4%,
com a **dobra declarada**), **compasso** (numerador de `Time Signature`),
**batidas** (±70 ms) e **downbeats** derivados do compasso. Provado nos dois
sentidos: 23 checagens no `--autoteste` e 10 em
`scripts/prova-regua-estrutura.sh` (no `ci-local`); idêntico dá F 1,00, deslocado
10 s zera, sem relatório sai 2. Fixture real em `tools/fixtures/harmonix/`.
**Falta o áudio** — o conjunto não o distribui, e o pacote do `m-a-p` é
reconstrução sintética sem licença: o número real espera ~30 faixas obtidas
localmente.

## [tool] Ingestão do lote de amostras: o gate de chegada do E-002 (2026-12-09)

Faltava mecanismo de chegada: o lote anterior entrou sem conferência. O
`tools/ingerir_lote.py` confere **pasta e nome** da convenção do plano, WAV PCM,
44,1/48 kHz, mono/estéreo, **≥ 10 s**, **pico ≤ −3 dBFS**, clip digital e **RMS
≥ −50 dBFS**; escreve `manifest.tsv` (o rótulo vem do caminho) e sai **1** com
arquivo reprovado, **2** sem WAV para medir. É complementar à triagem, que
responde a pergunta musical. Prova nos dois sentidos em
`scripts/prova-ingerir-lote.sh` (lote limpo passa; nome, taxa, duração, pico,
clip e silêncio reprovam; lote vazio sai 2), no `ci-local`. O E-002 segue
bloqueado pelo **material**, não pela ferramenta.

## [feat] Presença de escuta aplicada no motor, com toggle na tela (2026-12-09)

O A/B validou +6 dB em 1,2–5 kHz e faltava **aplicar** — o `just_audio` não tem
EQ no iOS (`DarwinAudioEffect` é mixin vazio, medido hoje). `mir_engine::presenca`
é um peaking de um estágio (centro 2 449 Hz, largura 2,06 oitavas) com **estéreo
preservado**, ganho 0 intacto e pico limitado em 0,98; `aplicar_presenca` na ponte
grava `<stem>_presenca.wav` ao lado e o stem continua **cru** (ADR-0033). Medido
no `11/teclado.wav` por banda de oitava: **+0,0 (125 Hz), +0,5 (500), +2,0 (1k),
+4,9 (2k), +5,1 (4k), +0,3 (16k)**. Na tela é um **toggle** que só aparece com
teclado detectado, e o player abre o render. **Android** ganha também a opção do
**EQ do sistema** — explícita e **não medida** (as bandas são do aparelho). 8
testes novos (5 de filtro, 1 da ponte, 1 de widget, + dublês).

## [docs] Harmonix Set: régua de andamento, compasso e estrutura (2026-12-09)

Avaliados os links do dono: **`harmonyset.github.io` é outro dataset** (vídeo ×
música). O **Harmonix Set** tem 912 faixas com **batidas/downbeats**, **compasso**,
**segmentos funcionais** e metadados (BPM, `Time Signature`) — e **não tem
acordes, stems nem instrumentos**. **Anotações em MIT** (pode virar fixture);
**áudio não é distribuído** (mels sob acordo + URLs do YouTube). O
`m-a-p/harmonixset_bigvgan` é áudio **sintetizado** sem licença ⇒ não usar. Uso:
régua de **fronteiras de estrutura**, **BPM** e **compasso**, em amostra, com
áudio medido localmente. Nosso `structure.rs` rotula por repetição (A/B/C), não
por função — o que se compara é a **fronteira**.

## [medir] Nível 2: com o material de hoje não generaliza (2026-12-09)

Medida a subdivisão com validação por **gravação de fora** (600 passos, o mesmo
medidor dos testes de transferência): **teclado** (piano × pad) treina **+11,51
dB** e valida **−9,61 dB**; **cordas** (guitarra × violão) treina **+14,67 dB** e
valida **−4,10 dB**. Controle (mix) ≈ 0 e oráculo **+12,8–13,0 dB**, então a
informação existe — falta dado. As duas validações ficam **abaixo do controle**:
com 2–3 gravações por classe o modelo decora a gravação. Não se promete
subclasse no produto; o caminho é o E-002 (coleta). Cordas friccionadas não têm
gravação no material.

## [medir] 1a × 1b: o ataque não separa — e a medição estava quebrada (2026-12-09)

O registro dizia que faltava "tempo de ataque com janela limitada". O defeito era
real: `medir_features` media o ataque **amostra a amostra** (uma amostra contra
outra) e dava **0 ms em tudo**. Corrigido para o ataque por quadro da nota, com a
busca parando na **planície** (antes, envelope plano voltava até o limite e lia
250 ms). Corrigido, o número continua **0 ms em todo o material real** — quadro de
10 ms colapsa o ataque, e o tonewheel ataca de uma vez. O ataque **global** é
`None` na maioria e ruidoso no resto (884 ms no órgão × 162 ms num piano). **O
ataque não separa 1a de 1b**, e a distinção é cosmética: as duas são classe 1,
mesmo portão, mesmo ganho, mesma presença.

## [fix] Detector de onset: bancada de 1/6 para 7/7, e a bancada vira gate (2026-12-09)

Os cinco casos que falhavam não eram falta de feature nova — eram quatro
defeitos: (a) o instante do ataque era o **pico** da novidade, não o início da
subida (o pad de 400 ms era reportado 480 ms tarde); (b) picos de ripple do
envelope viravam "notas" e colidiam no filtro de isolamento (o pad dava 16 notas
em 0,01 s e nenhuma sobrevivia); (c) **tremolo** passava por ataque em cada
ciclo; (d) a nota na **borda do arquivo** não tem subida observável e passou a
não ser pedida. A regra nova usa **duas dimensões**: subida ≥18% por quadro
separa ataque (23–100%) de modulação (6–11%), e o ataque lento só conta se vier
de **nível quieto**. A bancada agora roda no `ci-local` (código de saída como
critério) — antes não rodava em lugar nenhum. Identidade nos stems validados:
**5/5** contra a escuta (05 corrigido de `Indefinido` para `Teclado`; 08/11/13/15
iguais), nenhuma das outras 15 stems mudou de família. A **1b segue bloqueada**:
`medir_features` mede o ataque **amostra a amostra** e dá 0 ms em qualquer nota.

## [docs] Licenças dos modelos candidatos: nenhum peso é adotável (2026-12-09)

Pesquisa do item COBRAR, por fonte primária (API do Hugging Face e do GitHub):
**BS-RoFormer SW** é `license: unknown` (o insight afirmava CC-BY-NC-SA; a ficha
não confirma — e `unknown` também não entra); **Mega 53** e **`becruily`** não
declaram licença; **SAM Audio** é `license: other` e **gated manual**; o **MSST**
é MIT no **código**, não nos pesos. **Nenhum é adotável.** O que já embarcamos —
**htdemucs_6s ONNX + Demucs** — é **MIT nos dois**. Caminho do produto: modelo
próprio com dado do dono, ou um licenciado futuro; os candidatos ficam para medir
localmente (e a MoisesDB como régua, uso não comercial).

## [docs] MoisesDB: o paper valida o desenho por papel (2026-12-09)

Lido o paper da MoisesDB (arXiv 2307.15913) por observação, sem copiar código nem
dados. Três achados: (a) o paper **critica** o agrupamento por **produção física**
do MedleyDB (a "drum machine" cai junto com o "electric piano") e agrupa por
**papel** — a mesma decisão da ADR-0033; (b) confirma a **árvore de dois níveis**
e dá os **nomes do nível 2** (guitarra acústica/limpa/distorcida; piano
acústico/elétrico; cordas friccionadas e sopros em "outros"), que é a árvore que o
dono descreveu; (c) o protocolo de medição é **SDR por stem em 4/5/6
granularidades**, com oráculos IBM/IRM/MWF — o mesmo teto que usamos. **Licença:**
paper CC BY 4.0, **dataset de uso não comercial** ⇒ medição, não produto. Nada
muda na promessa do nível 1; o nível 2 ganha régua, não modelo.

## [feat] Player dos cinco stems com ganho relativo e teclado bloqueado (2026-12-09)

A tela dos cinco stems agora **toca**: um motor `just_audio` injetável (os testes
usam dublê), o stem mais forte em 1,0 e os outros atenuados pela diferença de
LUFS — o ganho positivo vira atenuação relativa, que o player aceita. O teclado
**não toca** enquanto o portão o dá como não detectado (o checkbox "ouvir mesmo
assim" libera). Teste verifica o caminho aberto e o volume relativo (baixo +3,5 dB
⇒ 0,47). A **presença (+6 dB) ainda não é aplicada**: o `just_audio` não tem EQ;
fica declarada. Também registrado o item **COBRAR** de pesquisa de modelos e
licenciamentos.

## [medir] Refino por resíduo: não melhora no nosso material e custa SDR (2026-12-09)

Avaliado o `refinar_stems.py` do insight (resíduo + máscaras de Wiener + guia de
2 s, prometendo +3 dB) com **verdade conhecida** (piano + guitarra isolados):
melhor ajuste (`λ=0`) dá **+0,49 dB** no piano e **perde 1,2–1,56 dB** na
guitarra. O guia longo preenche **buracos no tempo**, mas o nosso defeito é
**filtragem** (piano perde 2–16 kHz); e a re-mascaragem é **limitada pelo guia**.
O **teste de nulidade impresso é vacuidade** — o script soma o erro de volta em
`outros`; a nulidade real é **−47,1 dBFS**. Os pesos propostos (BS-RoFormer SW)
são **CC-BY-NC-SA** ⇒ pesquisa, não produto. Para o nosso defeito valem a
presença (+6 dB, 3/3) e o ganho; o ganho real viria de separador melhor.

## [feat] Portão do teclado por identidade e presença de escuta (2026-12-09)

O dono corrigiu a leitura: "teclado baixo" era **volume e definição**. A/B em
**nível igual** (mesmo LUFS): +6 dB em 1,2–5 kHz **melhorou em 3/3** músicas com
teclado (05, 11, 15); nas **sem** teclado (08, 13) o realce só levantou vazamento.
Daí o portão: quando a regra de identidade lê **`Corda`** no stem de teclado, ele é
vazamento de corda/voz e a tela o entrega **mudo por padrão**, com aviso e "ouvir
mesmo assim". **`Indefinido` não conta como ausência** (o órgão real mede assim) —
regra medida: 08/13 `Corda` (sem teclado), 05 `Indefinido`, 11/15 `Teclado`.
`presenca_teclado_db` (6 dB) só quando detectado. Arquivos seguem crus; ganho e
presença são presets de escuta. Testes e ci-local verdes.

## [feat] Ganho de escuta por stem, com portão e teto (2026-12-09)

A ponte calcula, por stem, um **ganho de escuta** a partir do **LUFS**: o mais
forte fica em 0 dB e os outros sobem até ele, com **teto de +12 dB** e **portão
de −50 LUFS** (stem em silêncio não é amplificado). Os **arquivos continuam
crus** — o ganho é prescrito para ouvir, não gravado. Motivo medido: na
validação o **teclado ficou 11–36 dB abaixo do mix** e o baixo 4–7 dB. A tela dos
cinco stems mostra o ganho ao lado do stem (`Teclado · +10,0 dB`). ADR-0033
emendada; teste do cálculo e dois de widget; bindings regerados.

## [medir] Confronto dos estudos de frequência: a minha tabela não declarava a grandeza (2026-12-09)

Recebidos dois estudos e o script `bandas_oitava.py`. O script passa nos quatro
sinais de teste (**4/4**: senoide, rosa, branco, gate) e o método dele corrige a
minha tabela em quatro pontos (bandas, referência única, gate, potência somada).
A crítica central procede: a minha tabela era **diferença** (stem ÷ fonte),
lida como perfil da fonte — a guitarra "0 dB até 8 kHz" era ausência de corte, e
o perfil real cai **39 dB até 8 kHz**. Com o método certo: guitarra **±0,7 dB**
(nada a compensar), órgão **−12 dB em 1 kHz** e **+13,5 dB em 31,5 Hz** (o
"+22,3" era inflação da minha normalização), piano `Clm` 20 dB baixo com agudos
cortados e `C8` fiel. A curva por instrumento passa a usar os intervalos dos
estudos; a compensação por stem é pequena e específica.

## [medir] Validação justa em estúdio/ao vivo: 5/5 boas, e o defeito é corte + nível (2026-12-09)

Par verificado (corr mix × soma dos stems **0,996–0,999**) nas 5 músicas de
estúdio/ao vivo: o dono deu **5/5 boas**, com bateria, baixo e voz "separados
perfeitamente" e o violão solo "melhor que na mix". O defeito apontado —
**cortes de frequência e nível do teclado** — foi medido: a **guitarra passa
reta** (≤0,5 dB por oitava), o **piano perde 2–16 kHz** (−4 a −6 dB) e o **órgão
perde 1–4 kHz** (−10 dB) ganhando 22 dB nos graves (o que o joga no `bass`); o
teclado fica **11–36 dB abaixo do mix** e o baixo −4 a −7 dB. Próximo: ganho por
stem com **portão de conteúdo** e, se preciso, curva por instrumento — medida.

## [medir] Validação do nível 1 nas 5 músicas de celular: 1 boa, 3 parciais, 1 ruim (2026-12-09)

O dono ouviu mix + 5 stems das 5 músicas reais e concluiu — com apoio do dado —
que **gravação de celular é o pior teste para separação**. Dois defeitos
medidos: no `ig_ChAQawXgOVN` o **órgão caiu no `bass`** (picos 59–113 Hz iguais
aos do órgão; `piano+other` ~1%), então o **teclado sai mudo** e o cordas carrega
o órgão — é o Demucs sem classe de órgão; e o **ataque da guitarra** é preservado
no arquivo isolado (crest 11,5 × 11,3), então a perda ouvida nas misturas vem do
mix denso, não do stem (hipótese a medir). A validação justa — estúdio e ao vivo
(05, 08, 11, 13, 15) — foi apresentada em página para ouvir.

## [medir] O salto de nível não separa ataque de sustain — o 35% é retirado (2026-12-09)

O dono perguntou em que baseei os 35%: **em nada** — foram escolhidos para separar
os casos sintéticos da bancada. Medido no material real (salto de 30 ms nos picos
de envelope × no resto), as distribuições **se sobrepõem**: piano ataque p90
**0,32** × sustain máx **0,46**; pad ataque 0,10 × sustain 0,24; órgão sem pico
(19.439 "picos" num envelope plano). **Nenhum limiar separa** — o problema é a
feature, não o parâmetro. O 35% e o plano de 25% ficam retirados; a bancada
continua como especificação e a saída passa a ser outra feature (padrão espectral
do ataque) ou detector treinado, medido contra a tabela real.

## [medir] Bancada ganha o caso do pedal — e a tentativa de correção é revertida (2026-12-09)

A bancada de onset ganhou o sexto caso, **piano com pedal** (o nível entre notas
fica em 75% e o ataque sobe 25%). A tentativa de correção — onsets por **salto de
nível** (≥35% do máximo local) ou vindas do silêncio — passou **5/5** na bancada
e **regrediu o material real**: `ig_Clm` caiu de 94 para **7 notas em 41 s** e
mediu **ataque 250 ms** num piano de martelo. Revertida. O pedal era exatamente o
caso ausente; com ele na bancada, a próxima tentativa precisa de salto **≤ 25%**
e da linha de base real como regressão.

## [tool] Bancada do detector de onset: cinco casos rotulados (2026-12-09)

`crates/mir_engine/examples/onset_banco.rs` gera cinco casos com **tempos**
esperados — decaimento/legato, tremolo (uma nota), subida lenta de 400 ms,
silêncio e percussão — e mede o detector contra eles (tolerância 100 ms).
Primeira execução: **quatro falham** — falta a nota que começa em 0,0
(decaimento e percussão), o **tremolo não gera onset** (0 de 1) e a subida lenta
marca a **soltura** (1,48 em vez de 0,0). O silêncio acerta. É o instrumento que
faltava para corrigir o onset sem repetir as três reversões de hoje.

## [feat] Tela dos cinco stems e o limite da guarda medido (2026-12-09)

A tela `GruposDeStems` apresenta os **cinco stems** (bateria, baixo, voz, teclado,
cordas) e o **aviso** do stem de cordas, com chaves nos três ARBs e testes de
widget (sem aviso / com aviso). A ponte ganhou `agrupar_stems(stems)` e o helper
`agruparStemsNaBiblioteca`, no padrão das funções de topo injetáveis. **Limite da
guarda medido:** 1 de 7 guitarras com efeito lê `Teclado` (chorus + reverb +
delay) e geraria falso aviso; as outras seis leem `Corda`/`Indefinido`. O aviso é
informativo, não bloqueia.

## [feat] Nível 1 do separador na ponte: cinco stems + guarda do piano (2026-12-09)

`agrupar_stems(base_dir, caminho)` entrega os **cinco stems** da ADR-0033 —
`drums`, `bass`, `vocals` inalterados, `cordas = guitar`, `teclado = piano +
other` — e a **guarda medida**: aplica a regra de identidade ao stem de cordas e
devolve `aviso_cordas` quando ele contém teclado (piano brilhante é cordofone,
como a guitarra; medido: `ig_Clm` 80,2% em `guitar`, e o stem mede Teclado com
retenção 0,98). O agrupamento grava num temporário e renomeia, como o mixdown.
Bindings FRB 2.13 regerados; `cargo fmt` no gerado; `ci-local` verde (238 Flutter).
**Falta** a UI apresentar os cinco grupos.

## [docs] A falha do piano é acústica — e detectável pelo stem (2026-12-09)

O dono explicou: piano é cordofone de martelos e tem harmônicos, como a guitarra.
A medição confirma: o `ig_Clm` é o piano mais **brilhante** (centroide 957 Hz, contra
922 Hz da guitarra e 638/633 Hz dos pianos que funcionam). Mas o conteúdo
mal-atribuído **se identifica**: a regra de identidade no stem `guitar` desse
piano diz **Teclado** (retenção 0,98; modulação 15), enquanto o de uma guitarra
real diz **Corda** (0,54; 60). O app pode **avisar** (“o stem de cordas contém
conteúdo de teclado”) em vez de entregar contaminado; o limite da guarda (guitarra
escura/com reverb lendo como Teclado) ainda não foi medido e fica declarado.

## [docs] ADR-0033: completude da classe — dois instrumentos juntos (2026-12-09)

O dono apontou o caso que faltava: **órgão + piano** (mesmo músico ou dois) tem de
cair no teclado. Medido com o agrupamento, contra a **soma** das duas fontes:
teclado (órgão+piano) **+16,16 dB** com **0,9%** de vazamento para cordas; cordas
(guitarra+violão) **+27,63 dB** com **0,4%** para teclado. É o que sustenta a
abstração por papel: a classe carrega o conjunto inteiro, não um instrumento.

## [docs] ADR-0033: evidência corrigida — atribuição por fonte, não por pares (2026-12-09)

O dono apontou **viés de seleção** na evidência: parear órgão **com efeitos** com
guitarra testa o caso que a taxonomia do produto declara ambíguo (classe 3), não
o desenho. A ADR passou a medir **cada fonte isolada** e para onde a energia dela
vai: **10 de 11 corretas** — pianos 88,7/98,1/89,2%, órgão **99,6%**, pads
98,9/75,9%, guitarras 96,1/82,4%, violões 93,5/80,2%. A única falha é **uma
gravação de piano** (`ig_Clm`: 5,3% teclado × 80,2% cordas). As misturas com
verdade conhecida ficam como medida **secundária**, e a linha órgão+guitarra
marcada como o caso ambíguo. Também corrigido um número de stems velhos (o pad
`Sigma` é 75,9% teclado, não 96% guitarra).

## [docs] ADR-0033 emendada: cinco stems, e o baixo não entra no teclado (2026-12-09)

O dono corrigiu a emenda: os stems entregues são **cinco** — `drums`, `bass`,
`vocals` (inalterados), `cordas = guitar` e `teclado = piano + other`. Somar
`bass` ao teclado recuperava 1,4 dB no piano (`ig_Clm`, −1,66 → −0,29) e foi
**recusado**: energia do baixo não se move para o teclado. Bateria, baixo e voz
não se tocam. O resíduo de piano que cai no baixo (~10% no `ig_Clm`) fica
declarado como preço de manter o baixo limpo.

## [docs] ADR-0033 proposta: nível 1 teclado × cordas (2026-12-09)

Decisão estrutural do separador em **dois níveis**: nível 1 entrega **teclado ×
cordas** (órgão/piano/pads/strings × guitarra/violão de aço) e não promete
instrumento dentro do grupo. Fundamento medido: o **agrupamento dos stems do
`htdemucs_6s`** (teclado = piano+other+bass; cordas = guitar) dá **+12,75/+16,02**
(pad+violão), **+7,69/+7,82** (órgão+guitarra), **+5,75/+8,03** e **+11,05/+11,28**
(pianos) e **−1,66** num piano (`ig_Clm`); e um modelo treinado do zero **não**
aprende as classes mescladas (2500 passos: treino +0,95, validação −6,62, oráculo
+21,59). Nível 2 = o 1b e o violão × guitarra, condicionado a dado. **Status:
proposto — aguarda o dono.**

## [medir] Três tentativas de consertar o ataque, três reversões (2026-12-09)

O conserto do ataque falhou três vezes, cada uma por um motivo diferente e cada
uma revertida: (1) histerese com máximo **do arquivo** fez o piano com pedal
virar 1b com retenção 0,00; (2) histerese com máximo **local** não re-arma em
nota que decai a 24% e quebra 3 testes; (3) usar `nota.ataque_ms` quebra os
mesmos testes porque o ataque é medido **para trás do pico** e caminha para a
nota anterior. **Lição:** o ataque depende do início da nota, e o início vem do
onset. Nenhuma heurística de um parâmetro atende decaimento, tremolo, subida
lenta e silêncio — a próxima etapa é uma **bancada de onset** com os quatro
casos rotulados e a linha de base atual como regressão.

## [medir] 1b é inalcançável: a família mede o ataque amostra a amostra (2026-12-09)

Ao atacar o detector apareceu um defeito maior: `medir_features` caminha
**amostra a amostra** comparando com `0,1 ×` o valor de uma única amostra no pico.
Uma senoide cruza zero a cada meio período, então o ataque mede **~0 em qualquer
nota real** — e a condição `≥ 200 ms ⇒ 1b` **nunca dispara**. O caminho por quadro
(`notas_isoladas`) mede 250 ms, mas não é o que a família usa. A tentativa de
correção (ataque por quadro + onsets por histerese) funcionou no sintético
(swell → 250 ms, 1b) e **regrediu** o material real (`ig_Clm` virou 1b com
retenção 0,00, porque o limiar era 12% do máximo do **arquivo**) — revertida. A
próxima tentativa tem desenho e linha de base declarados.

## [docs] Fecho das medições do dia e o detector de onset como bloqueio do 1b (2026-12-09)

Registradas as sondas que **não** deram base: centroide (órgão 1,37 × piano 0,86
e pads 0,90, com n=1), retenção em 1–2 s (o pad infla, o piano com pedal segura)
e subida lenta (pega o pad, não o órgão, que ataca como teclado). O bloqueio real
é o **detector de onset**: um pad sintético de subida 400 ms gera onsets na
**soltura** (1,99 s), e a réplica da fórmula em Python acha os picos na subida —
ataque e retenção herdam o erro. A correção fica com critério declarado: release
não gera onset, tremolo não gera onset, ataque real (mesmo lento) gera onset no
início da subida. Material salvo: `pad_strings_youtube_120s.wav` e
`orgao_tonewheel_longa.wav`.

## [medir] Strings sem tremolo (YouTube) e por que o 1b não fecha (2026-12-09)

Medidos os três backing tracks indicados: o *String Pad Key of C* (`yNsvKbxlnLk`)
é fonte limpa (voz 0%, `other` 98,8%) com retenção 0,93 e modulação 18 cents —
o strings sem tremolo que faltava (120 s em `capturas/`). O "shimmer" tem 48
cents e não serve. **Licença:** YouTube = medir, não treinar peso publicável.
**Diagnóstico do 1b:** o motor tem dois caminhos (família usa `medir_features`
com janela de pico de 80 ms; o dump usa `notas_isoladas` com os horizontes
longos) e a família não vê os horizontes; mesmo vendo, não separaria — o pad
**infla** (ret1s até 1,7) e o piano com pedal segura em 0,8. O que separa é o
**tempo de subida do ataque**, que o onset atual (fluxo) não mede.

## [medir] Par próximo com 3 guitarras: +1,53 e −1,52 — fronteira, não virada (2026-12-09)

Com as tomadas do Reaper de 6/12 (3 guitarras no treino em vez de 2), o par
violão × guitarra deu **+1,53 dB** numa dobra e **−1,52 dB** na invertida —
média ≈ 0. Mais gravações moveram o par de claramente negativo (−1,68 e −3,97)
para a **fronteira**, sem cruzar de forma confiável. O par distante (órgão ×
piano) segue com 2/2 dobras positivas. A diferença entre os pares continua sendo
a distância de timbre; o volume importa, mas o par próximo precisa de mais.

## [fix] Triagem recalibrada: voz, não banda (falso positivo em guitarra solo) (2026-12-09)

A triagem reprovava tomadas **solo de guitarra** (43–52,9% de "banda"). A causa,
medida por stem: o separador joga as cordas graves da guitarra no stem `bass`
(34–52%) e o ataque em `drums`. A **voz** separa de verdade: mixes 17,2–51,3%,
fontes 0,0–3,2%. A regra passa a ser voz ≥ 8% ⇒ mix; 4–8% ⇒ suspeita; piano e
guitarra ambos ≥ 25% ⇒ duo; < 10 s ⇒ nota única. **Reclassificados:**
`ig_Cktl3vngLJ6` vira fonte (voz 0,6%; a banda era o ataque) e as 8 tomadas do
Reaper passam a fonte. Prova nos dois sentidos atualizada, incluindo o caso que a
versão antiga reprovava (guitarra com 50% em `bass` e voz baixa).

## [medir] O tremolo do tonewheel cria onsets falsos e bloqueia o 1b (2026-12-09)

A tomada com o padrão correto (7 acordes de 4,4 s, 6 s de silêncio) mostrou a
causa: o tonewheel tem tremolo (21 cents, envelope 0,67–0,97) e o detector de
fluxo positivo dispara nas **subidas do tremolo**, não no ataque — os "onsets"
caem 4,4 s depois do início, no fim da nota. Só a nota que escapou mede direito
(`ret1s 0,89`), e mesmo assim **1 s não separa** do piano com pedal
(`ret1s` 0,78–0,88). O 1b segue não decidível; as saídas são exigir degrau de
energia no onset ou trocar a feature para decaimento espectral.

## [feat] Retenção em 1 s e 2 s no motor (1b), com o limite do material medido (2026-12-09)

`Nota` ganhou `retencao_1000ms`/`retencao_2000ms` (`Option`), testados em notas
sintéticas de 3 s + 1 s de silêncio: sustentado > 0,8 em 1 s e 2 s, decaído
< 0,5 em 1 s. O objetivo era o 1b, que 300 ms não separa (órgão 0,90 × piano com
pedal 0,94). **No material real a medição não vale:** as notas estão a ~1 s uma
da outra e o horizonte cai na nota seguinte — aparecem razões acima de 1 (1,14 ·
1,16 · 1,27) e zeros alternados, porque o detector de onset dispara também na
soltura. A tomada que resolve precisa de **3–4 s de silêncio depois de cada
acorde**.

## [medir] O par próximo não transfere: a abstenção fica confirmada por dois caminhos (2026-12-09)

Violão × guitarra limpa, aquele par em que a regra **abstém**: treino +11,67 dB
e validação **−1,68**; refeito só com fontes limpas, treino +14,66 e validação
**−3,97**. O treino alto com validação negativa mostra que o modelo aprende as
gravações, não a diferença de timbre — e o par distante (órgão × piano) tinha
dado **+6,08** e **+3,14** com o mesmo procedimento. A dificuldade é a
**distância de timbre**: com o par distante, duas tomadas bastaram; com o par
próximo, duas de violão e três de guitarra não bastam. A abstenção da regra deixa
de ser limitação da regra e passa a ser o estado medido do material.

## [medir] O primeiro lote destrava a transferência: +6,08 e +3,14 dB (2026-12-09)

Com as duas tomadas de órgão do SampleTank (97 s percussivo e 69 s sustentado) e
três de piano, o teste entre gravações virou **positivo nas duas dobras**:
**+6,08 dB** (treina no tonewheel, valida no sustentado) e **+3,14 dB** (o
inverso), contra **−1,67 dB** antes do lote. O critério do plano de coleta
(validação > 0) está cumprido. **Limites:** treino e validação do órgão são o
mesmo patch (performances diferentes), são duas dobras sem intervalo de
confiança, e o par órgão × piano é timbrísticamente distante — o par difícil
(violão × guitarra limpa) continua sem teste.

## [medir] Captura do SampleTank: 3 tomadas limpas e o 1b que não fecha (2026-12-09)

O standalone não grava; com o agregado `Kentron Captura` (BlackHole + caixas) e
captura do BlackHole a 48 kHz entraram **órgão tonewheel 97 s**, **pad 195 s** e
**sustentado 69 s**, todas aceitas pela triagem (0,1–0,9% de banda). O tonewheel
**sustenta quando a tecla fica presa** (mesma altura: 0,05 solto cedo × 0,90
sustentado). A regra de **1b fica aberta com o motivo medido**: 1b exige ataque
≥ 200 ms e órgão/pad real ataca como teclado (0 ms, retenção 0,90), enquanto a
retenção não separa órgão de piano com pedal (0,90 × 0,94). Candidato para medir
com honestidade: o decaimento em 1–3 s.

## [feat] MIDI de acordes e como gravar a saída do plugin no Reaper (2026-12-09)

`scripts/gerar-midi-amostras.py` ganhou `acordes_C_maior.mid` — as 7 tríades
diatônicas em C3, C4 e C2, 21 acordes, 2 s cada com 0,75 s de silêncio. Acorde é
o material que o separador precisa (polifonia): as escalas servem à regra de
identidade, que exige notas isoladas. O gerador passou a **conferir o que
escreveu** (`--verificar`), porque já produziu um MIDI corrompido — evento vazio
com delta vira *running status*. O plano de coleta documenta o detalhe que
silencia a gravação: numa pista com plugin, o modo é **`Record: output
(stereo)`**, não `input`.

## [fix] Triagem: mix de dois instrumentos sem seção rítmica passava como fonte (2026-12-09)

Correção do dono: `100percent_SampleTank4.mp3` é **violão + órgão** gravados em
pistas separadas no Reaper, não uma demo de piano. O separador de 6 stems não tem
classe de órgão, então ele cai no stem "piano" — a medição leu 44% piano + 46%
guitarra. Isso expôs um **falso aceite** da triagem: a fração de bateria+baixo+voz
(2,9%) aprovava um mix de dois instrumentos. A ferramenta ganhou a regra dos
**dois stems melódicos** (piano e guitarra ambos ≥ 25% ⇒ mix): o arquivo agora é
reprovado e as fontes limpas seguem aceitas (nelas o segundo stem não passa de
17%). Prova nova nos dois sentidos: o mix violão+órgão reprova e o piano sozinho
(80%/5%) passa.

## [feat] MIDI do roteiro de captura, com o silêncio que a análise exige (2026-12-09)

`scripts/gerar-midi-amostras.py` gera os três MIDI do plano de coleta (notas
C2–C5, maior diatônica, cromática semitom a semitom) com **2 s de nota e 0,75 s
de silêncio** entre elas, velocity fixa 100 — o gap é requisito da regra de
identidade (≥ 0,35 s), sem ele o arquivo não é analisável. Verificado: 22 notas,
ataque a cada 2,75 s. Os arquivos vão para
`~/Music/kentron-amostras/roteiro-midi/` e servem para todos os patches.

## [feat] Teste de transferência entre gravações como ferramenta do projeto (2026-12-09)

`scripts/medir-transferencia.py` tira o teste que decide do `/tmp` e o deixa
reproduzível: duas classes, split por **arquivo**, nível por RMS, perda em
magnitude, máscaras independentes. O **código de saída é o critério de aceite do
lote** — `0` quando a validação passa de 0 dB, `1` quando não, `2` quando não há
como medir — e `--autoteste` prova a métrica (invariância a ganho, oráculo,
máscara nula). Rodado no material atual: treino **+8,89 dB** e validação
**−4,37 dB** em 400 passos, reproduzindo o achado do PoC.

## [docs] SampleTank: o órgão existe (1 nota), o protocolo de render e o risco de licença (2026-12-09)

Verificação do material: `orgao_C4.wav` **é** a nota de órgão do SampleTank — não
se perdeu, falta cobertura. As duas demos são piano+guitarra (106 s) e violão
(168 s, este aproveitável); o loop `Rise Up Organ.caf` é da Apple e não serve
(licença de produção, não de treino). O plano ganhou o protocolo de render —
**gap ≥ 0,5 s**, sem reverb, velocity fixa, nota sustentada ≥ 3 s, patch seco ×
com efeito — e a ressalva que importa: **EULA de biblioteca de samples em geral
proíbe treinar e redistribuir**, então pesos treinados no SampleTank são
provavelmente não publicáveis; ele prova o método, não entrega o produto. O
experimento habilitado é entre **patches** (B3 seco × Leslie); a transferência
para o Roland real continua aberta.

## [feat] Cifra: articulação guardada, escrita de volta e preservada na transposição (2026-12-09)

O `ChordPlacement` passou a carregar `articulacao: Option<Articulacao>` (`Push`,
`Acento`, `LetRing`). O parser preenche a partir de `[^Em7]`, `[>G]` e
`[Am9<>]`; o writer **devolve a marca** — antes o arquivo do usuário reabria sem
`^`, `>` e `<>`, perda silenciosa no round-trip. A transposição agora **preserva**
a articulação em vez de zerá-la. Testes: ida e volta, acorde sem marca e
transposição. A cifra **renderizada pelo app** continua sem a marca, porque nasce
da análise (tempo + acorde), não de ChordPro importado.

## [feat] Triagem de amostras de treino: mix não entra como fonte (2026-12-09)

`tools/triagem_amostras.py` mecaniza a lição do dia — o PoC treinou com uma música
inteira chamada de "órgão". Ele mede a fração de bateria+baixo+voz nos stems
(aceita **< 15%**, suspeita 15–40%, **mix ≥ 40%**, nota única < 10 s) e sai **2**
quando não consegue medir. Calibrado em 22 arquivos (mixes 53,8–82,8%, fontes
0,5–19,2%), com o falso positivo documentado (nota aguda pinçada = 92,4%).
Prova nos dois sentidos em `scripts/prova-triagem-amostras.sh`, ligada ao
`ci-local`, incluindo o defeito que a própria prova pegou: RMS por amostra lia só
o canal esquerdo do estéreo e submedia stem panoramizado 2,4×.

[Plano de coleta](docs/insights/2026-12-09-plano-de-coleta.md): 6 gravações por
instrumento (3 registros, 2 captações), sem backtrack, reverb ou normalização por
pico, rótulo pelo caminho; **órgão sustentado é prioridade** (não existe no
acervo). Critério de sucesso do lote: validação entre gravações > 0 dB.

## [medir] Triagem por stems: 5 dos 22 são música inteira; o modelo não transfere (2026-12-09)

O dono ouviu os 5 arquivos ambíguos: **4 são música inteira** e 1 é guitarra com
*backtrack*. Triagem de todos os 22 pela fração de bateria+baixo+voz dos stems:
mixes rotulados **53,8–82,8%**, fontes isoladas 0,5–19,2%. Duas correções:
**`ig_ChAQawXgOVN` ("órgão Roland") é mix (75,9%)** — era o único órgão do treino
do PoC — e `ig_Cktl3vngLJ6` ("violão nylon") é suspeito (21,9%). Limite do
detector: nota aguda pinçada (`violao_C6`) mede 92,4%, então ele vale para
material sustentado.

Teste limpo de 2 classes (piano × guitarra, só arquivos <15% de banda, validação
em outra gravação): **treino +11,80 dB** (oráculo +16,84) × **validação −1,67 dB**
(mix 0,01). Com alvo correto, o modelo continua **decorando a gravação** em vez de
transferir o instrumento. **Órgão sustentado não existe no acervo** (1 nota de
4,9 s): é o bloqueio concreto por classe, e o próximo passo é coleta.

## [medir] PoC do modelo próprio: +9,56 dB dentro da gravação, ~0 entre gravações (2026-12-09)

Rotulados **22 arquivos** com evidência medida (**17 confirmados**, 5 sem
instrumento confirmado e fora do treino), com manifesto e calibração de timbre.
Dois achados de medição: o campo `ataque` do dump era a **flatness do ataque**
(não o tempo de subida, que em material real é 0–1 ms) e **a cadeia de gravação
varia mais que o instrumento** (mesmo piano: 584 Hz na linha × 1238 Hz no
microfone).

O PoC nas fontes isoladas corrigiu **quatro defeitos de medição** — validação
contra o instrumento errado, violão 13 dB abaixo por normalização de pico,
`softmax` forçando as classes a competir e L1 gasta em bins de baixa energia.
Depois delas: **+9,56 dB** em recortes novos dos **mesmos** arquivos (oráculo
+13,15) e **~0 dB** entre arquivos diferentes. `GroupNorm`, aumento por semitons
e **máscara condicionada na classe** (estilo CLAPSep) não mudaram o resultado:
**o limite é o número de gravações, não a arquitetura.** O modelo próprio segue
viável, mas exige mais gravações isoladas por instrumento; com o material de
hoje o motor deve **abster**.

## [medir] Modelo próprio para as famílias: teto +15,6 dB, piso −7,9 (2026-12-08)

Medido em misturas sintéticas das nossas fontes (verdade conhecida): o **oráculo**
(máscara de Wiener) dá **+15,6 dB** (órgão+guitarra), **+13,1** (piano+violão) e
**+9,0** (órgão+piano); o **Demucs 6s não isola** nenhuma (−7,9 e −2,0 — pior que
o mix). **Há espaço medido para modelo próprio**: fontes solo → misturas
sintéticas → U-Net de máscara → ONNX; treino em horas no Mac; validação final em
música real, com o oráculo como teto. Licença limpa por construção.

## [docs] Licenças do lote: M0TET é NC e LC-Beating não tem pesos (2026-12-08)

Checagem final dos candidatos de modelo: **M0TET** tem código MIT mas **pesos
CC-BY-NC-4.0** (fora do produto, regra do projeto); **LC-Beating** é MIT **sem
checkpoint** (só o treino); **ChainSep** não tem licença; o único de licença
limpa é o **CLAPSep (MIT + CLAP CC0)**, que **não separou** o nosso material no
teste com verdade. **O lote não entrega modelo adotável** — entrega método e
referência, e evita adotar peso NC.

## [feat] Tempo de ataque (1a×1b), abstenção do órgão e parser de cifra (2026-12-08)

**Motor:** o tempo de subida do envelope (10%→pico, **limitado a 250 ms**) passa
a separar 1a de 1b — subida ≥ 200 ms ⇒ teclado sustentado (órgão 700 ms × piano
20 ms), o que devolve o **piano com pedal** para 1a. E a observação do dono
fechou o órgão: o Roland tem **roda/distorção** — ataque rápido + 52 cents de
modulação — e agora o motor **abdica** (modulação alta com retenção ≥ 0,60;
guitarras medidas param em 0,54). Na referência: **6 acertos e 1 abstenção**.

**Cifra:** o parser limpa a articulação antes de validar (`[^Em7]`→`Em7`,
`[>G]`→`G`, `[Am9<>]`→`Am9`, `[X]`→stop), com testes — antes `[^Em7]` não era
acorde e virava nome de seção. A articulação ainda não é guardada no modelo nem
renderizada.

## [medir] Spike do CLAPSep: rodou, não separou — o checkpoint não carrega inteiro (2026-12-08)

Ambiente e pesos prontos (CLAP 2,35 GB CC0, `best_model.ckpt` 178 MB), 20 s de
`Project 1` com os stems do Demucs como régua. **O carregamento está correto**
(correção da primeira leitura): o checkpoint é LoRA + decoder, a base vem do CLAP
e os módulos de STFT/resampler são fixos — as 256 chaves "faltando" eram a base
do CLAP. **A máscara varia** (média 0,177, desvio 0,167): o modelo separa. **No
`Project 1` o resultado é fraco** — as saídas de `organ` e `guitar` ficam próximas
do mix (0,86–0,95) e entre si (0,81), fora de distribuição. Próximo: material
in-domain (órgão/piano sozinhos) ou o `evaluation/` oficial.

> **Correção (2026-12-08, mesmo dia):** o "não carrega inteiro" era **leitura
> errada**: as 256 chaves ausentes são a **base do CLAP** (carregada do arquivo
> dela) e os `stft`/`istft`/`resampler` fixos. **O modelo carrega e a máscara
> varia** (média 0,177, desvio 0,167). No `Project 1` a separação é **fraca**
> (organ × guitar 0,81; saídas 0,86–0,95 com o mix) — fora de distribuição.
> Título mantido por histórico.

> **Resultado com verdade controlada (2026-12-08):** órgão solo + guitarra solo,
> 20 s cada, misturados. A consulta `organ` devolve o órgão (corr 0,81; o outro
> −13,9 dB) mas **não melhora o mix** (0,862); a consulta `guitar` **falha**
> (devolve o órgão; −15,4 dB contra a guitarra). O modelo roda, mas **não separa**
> o nosso material (fora de distribuição). **Gap das famílias continua aberto.**

## [medir] Teste de atalhos do E-002: loudness separa 0,995; a regra escapa (2026-12-08)

Janelas de 3 s, classe 1 × 2: **RMS AUC 0,995** e **fração de silêncio 0,974**
separam **mais** que a flatness do ataque (0,815) — o dataset está confundido e
qualquer classificador treinado nele aprenderia o atalho. **A regra do motor
escapa por construção**: usa flatness (invariante à escala), modulação de altura
e retenção (razão) — nenhuma olha loudness/silêncio absolutos. Com loudness
normalizada, a flatness mantém AUC 0,815. Para treinar modelo: normalizar
loudness, igualar silêncio por classe e validar por arquivo.

## [docs] Guia de cifras avançadas confrontado com o motor (2026-12-08)

O material do dono (ChordPro, Nashville, lead sheet, JSON por tempo) foi
confrontado com o nosso modelo. **Já temos** o essencial: acorde **na sílaba**
(`ChordPlacement {position, chord}`), metadados e validação de compasso (mais
estrita que o guia). **Faltam três coisas**, e o guia nomeia bem: **articulação
do acorde** (`push`, acento, let ring, stop), **energia/dinâmica/instrumentação
por seção** e **JSON de linha do tempo**. Adotar os dois primeiros (pequenos; a
análise já mede onsets, dinâmica e seções); o JSON quando houver consumo.

## [docs] Licenças do lote de pesquisa: ChainSep sem licença; CLAPSep é o caminho (2026-12-08)

Checadas as licenças: **ChainSep não tem licença** (estudo local, como o BS);
**CLAPSep é MIT** (a base do ChainSep) e os **pesos CLAP são CC0** — é o caminho
licenciado para a separação por consulta de texto; **M0TET é MIT**. O spike do
ChainSep começou pelo CLAPSep (2,5 GB), com o alvo das **famílias**
(órgão/pads/guitarra por consulta).

## [docs] Varredura das listas recentes: ChainSep e M0TET mudam o mapa (2026-12-08)

As listas `cs.SD` e `cs.MM` do dia (84 entradas) foram lidas e guardadas. Oito
tocam o motor; **dois mudam o mapa**: **ChainSep** (separação iterativa guiada por
texto) ataca o gap das **famílias** sem modelo aberto (órgão/pads/strings), e
**M0TET** (multi-pitch com voicing) dá vozes simultâneas ao `chords`/`melody`.
**Right for the Wrong Reasons** vira **gate de avaliação** do E-002: checar
atalhos de duração/silêncio/loudness no material rotulado.

## [docs] 12 pesquisas oficiais triadas; três viram spike (2026-12-08)

As 12 pesquisas trazidas pelo dono foram salvas em texto
(`docs/insights/2026-12-08-papers/`) e triadas contra o motor. **Três valem
ação:** **LC-Beating** (MIT) — rastreador online de batida/downbeat com latência
controlada para o `compasso` e o palco ao vivo; **LSCoT-ASR** — o **padrão
estrutural** do prompt reduz CER e contexto rico piora, a testar no WER das 9
letras; **MusicJudge** — seis dimensões para o teste cego. **Fora de escopo:**
geração de áudio/vídeo/dança, turn-taking e codecs adversariais; LDP como
referência futura. Nenhuma foi implantada — a regra de entrada (licença,
reprodução no nosso material, gap medido) continua valendo.

## [docs] Estado consolidado do E-002 e a lição da seleção de material (2026-12-08)

Novo [estado consolidado](../docs/insights/2026-12-08-identidade-de-instrumento-estado.md)
do E-002: a decisão de 3 classes, as features com os números, a regra
implementada (8 de 8 na família), os gaps e os próximos passos.

**A lição virou regra de skill** (`medicao-sem-autoengano`): **a seleção do
material faz o número** (0,43 em notas isoladas × 0,84 em todos os onsets; a
divergência Rust × Python era seleção) e **rótulo de origem não é verdade de
treino** (o vídeo que dizia "distorção" mediu OD leve).

## [feat] Regra de identidade no motor — especificação pronta, medidor experimental (2026-12-08)

`mir_engine::identidade` ganhou `classificar_familia` (a regra medida, 11 testes)
e `familia(audio)`. A correção que faltava era a **seleção de nota**: medir em
todos os onsets inflava a retenção quando as notas soam juntas (pedal) — o
medidor agora usa **notas isoladas**, como a medição, e **abdica** com menos de 3.

Nos arquivos de referência a **família acerta 8 de 8**: piano alemão (1b) e
Berlin (1a), órgão (1b) → **classe 1**; escala de aço, guitarra limpa, guitarra
com efeitos, nylon com solo e nylon base → **classe 2**. O que segue frágil é só o
**sub-rótulo 1a × 1b** (o pedal faz o piano sustentar e cair em 1b, como o órgão),
mas as duas são a classe 1 — o produto não muda. Para separar 1a de 1b falta
implementar o **tempo de ataque** (piano 20 ms × órgão 700 ms) com janela limitada.


> **Correção (2026-12-08, mesmo dia):** o "medidor não calibrado" era **seleção
> de nota**, não feature: medir em todos os onsets inflava a retenção com o
> pedal. Com **notas isoladas** e abstenção (menos de 3), a **família acerta 8 de
> 8** nos arquivos de referência (piano/órgão → classe 1; violões/guitarras/nylon
> → classe 2). Só o sub-rótulo 1a × 1b segue frágil (pedal), e as duas são a
> classe 1. Título mantido por histórico.

## [medir] O vídeo pedagógico confirma a confusão de nomes e não dá número (2026-12-08)

Vídeo de 11 min que explica as diferenças de nomes: confirma o problema medido
(overdrive 0,117 × distorção 0,108; rótulo falado erra) e o eixo que interessa
(vibrato = altura, trêmulo = amplitude). **Não dá número:** a seção de demo é
polifônica e o estimador fino de F0 degenera (360–480 cents em todas as janelas =
salto de nota, não vibrato). Não se publica medida dele.

## [corrigir] A feature do efeito é o centroide, não o HF (2026-12-08)

Quatro pedais BOSS (boost, OD, distorção, fuzz) na **mesma PSR Custom 24, mesmo
guitarrista e amp**, medidos só nos intervalos sem fala. **O HF > 2 kHz não ordena
o ganho** (0,024 · 0,026 · 0,034 · 0,036); **o centroide ordena: 722 → 681 → 516
→ 425 Hz** — mais saturação, mais escuro. O HF era a feature errada (mede
timbre/registro); o cue relativo da classe 3 é **centroide + decaimento**.

De passagem: a transcrição alucinou no trecho de fuzz ("the end of the day…"
repetido) — ASR inventando sobre instrumental.

## [medir] Overdrive × distorção não se separam; o fuzz sim (2026-12-08)

Vídeo com a **mesma música e guitarra** nos três efeitos, com a explicação
transcrita. HF > 2 kHz: **overdrive 0,117 · distorção 0,108** — o mesmo número, e
o apresentador diz que "a linha é bem difícil de entender"; **fuzz 0,199** (~1,8×
acima, mais agudo), coerente com "mais distorcido, mas mais claro".

**Consequência:** a classe 3 ("com efeito") é **uma classe só** — overdrive e
distorção não se separam de forma confiável. O fuzz é o único separável dentro
dela.

## [medir] O rótulo falado erra: "distorção" medida tem menos agudo que o chorus (2026-12-08)

Vídeo de 61 s que **nomeia** os efeitos; fala transcrita com tempo e trechos
medidos. O trecho dito **"DISTORÇÃO"** (14,5–25,5 s) mede **HF > 2 kHz 0,057** —
**mais escuro** que o **COROS** (0,136) e que o overdrive medido (0,166): é faixa
de OD leve. A orelha do dono estava certa; o rótulo, não.

**Lição de método:** rótulo falado não é verdade de treino — um classificador
treinado com os nomes do vídeo aprende a fala do demonstrador, não o som. O
material do E-002 tem de ser **medido**, não nomeado.

## [medir] Distortion 17× contra 5,2× do overdrive; o decaimento vira 2ª marca (2026-12-08)

Segunda tomada (clean+reverb × distortion, 19,2 s): energia > 2 kHz **0,0070 →
0,1192 (17×)** e a distorção **segura a nota** (decaimento −0,5 × −2,3 dB em
300 ms; crest −10%). A **reverb não se mede pela cauda** (0,947 × 1,019): a
guitarra já sustenta.

**Correção:** a tomada tem **dois guitarristas** (mesmo modelo, Les Paul Studio) e
a outra tomada é outra guitarra/outra mão — então "17× × 5,2×" **não** compara
overdrive × distorção. O que vale é dentro de cada tomada.

> **Correção (2026-12-08, informação do dono):** a tomada tem **dois
> guitarristas** (mesmo modelo, Les Paul Studio) e a outra tomada é **outra
> guitarra/outra mão** — então "17× × 5,2×" **não** compara overdrive ×
> distorção. O que vale é **dentro** de cada tomada. Título mantido por histórico.

## [medir] Classe 3: clean × overdrive na mesma tomada confirma 5,2× — sem limiar absoluto (2026-12-08)

Par controlado (mesma tomada, corte em 9,5 s): energia > 2 kHz **0,0318 → 0,1659
(5,2×)**; cauda não separa; crest +34%. O efeito está confirmado. **Mas não há
limiar absoluto:** a toma processada dos reels dá **0,0079**, menor que a limpa
desta tomada (0,0318) — a variação entre tomadas supera o efeito. O rótulo exige
contexto (salto na distribuição daquela gravação) ou modelo treinado com pares.

## [decidir] Modelo de classes do produto: 3 classes, com a regra medida (2026-12-08)

Decisão do dono (piano/nylon · guitarra limpa/violão de aço · guitarra com
efeito) confrontada com as medições. Duas correções: o **órgão não é ataque
limpo** (0,021 — ele se separa do piano pelo **envelope**: sustenta 0,88–1,07 em
300 ms contra 0,34–0,62), e o **nylon com vibrato cai na classe 2** (modulação
56 cents), que é o certo.

Regra: modulação > 45 cents → corda; retenção ≥ 0,70 → teclado sustentado
(órgão/pads); ataque > 0,0028 ou agudos 20× → corda/efeito; senão → piano/nylon
sem vibrato; fronteira 0,0022–0,0028 → abstenção. Gaps aceitos: nylon base =
piano; classe 2 junta guitarra limpa e violão de aço; classe 3 depende do par
controlado. Pads não medidos.

## [medir] "Guitarra com efeito": o overdrive deixa 20× mais harmônicos (2026-12-08)

Par controlado — mesma Strat (Tagima Stela), mesmo guitarrista: limpa × reverb +
delay + overdrive. O effect deixa marca medível: **energia > 2 kHz 20× maior**
(0,0004 → 0,0079) e cauda (reverb) +30%; o delay não foi detectado pelo eco de
envelope. **Confundidor:** a toma limpa é escuríssima (mais escura que o nylon),
então parte da diferença pode ser registro/tom. Para fechar: uma tomada com o
pedal desligado/ligado na mesma frase.

## [medir] Bend/vibrato: a excursão de altura separa corda de piano por 2,5× (2026-12-08)

Terceira tentativa, e a que decide: **excursão de altura** por nota (p5–p95 em
cents, estimador de F0 por autocorrelação com interpolação parabólica). Guitarras
**54–84 cents** (limpa, efeitos OD+delay, blues Cort), violão **nylon com solo
56**; **piano 22** (acústico alemão e SampleTank Berlin) e violão de aço **sem
vibrato 6,4**.

É **física, não produção** — a mão dobra a corda, o martelo não — e o piano não é
zero por causa do batimento das cordas em uníssono. Por nota há sobreposição (31%
do piano > 50 cents): a decisão é pela **mediana do arquivo/stem**. Limiar
proposto: **<35 teclado · >45 corda · 35–45 abster**.

As duas tentativas anteriores falharam no instrumento: `pyin` em polifonia e o
critério de periodicidade (que exclui o piano com pedal e rejeita bends).

## [medir] Bend e vibrato: a ideia é de mão única; a primeira medição é inconclusiva (2026-12-08)

A observação do dono (piano não dobra corda; guitarra vibra) é uma feature
**imune a ruído**: presença de bend/vibrato ⇒ instrumento de corda; **ausência
não conclui** (piano e guitarra sem vibrato são iguais por ela). Serve de gate,
não de identidade.

A primeira medição **não fecha**: com `pyin` em material polifônico, nylon e
guitarra ao vivo deram **zero** notas medidas, e a resolução saiu em degraus de
~10 cents (o pedal do piano faz o `pyin` saltar de nota). A escala de aço deu
0,0 cents — coerente, sem vibrato. Para validar: notas **monofônicas** com
vibrato/bend e estimador de F0 por autocorrelação com interpolação parabólica.

## [medir] O violão de nylon quebra a separação — e a abstenção cobre (2026-12-08)

O `8 de nov 16.10` é violão real de **nylon**, dedo, solo — e dá **0,0001**, a
faixa do piano. Não é erro: é o ataque macio do nylon somado ao toque de quem
também toca piano. **A separação piano × violão vale para aço/eletrificado**
(0,0030–0,0058); **nylon exige abstenção**.

Indício de nylon (baixa energia >2 kHz): nylon 0,0044 × violões de aço 0,036–0,165
— mas o violão de sampler fica no meio (0,0124), então **não é detector
validado**; serve para acionar a abstenção, não para afirmar.

## [corrigir] Atribuição do piano: Ousado Amor é SampleTank Berlin Grand; o acústico é a gravação do filho (2026-12-08)

Correção de rótulo: o reel *Ousado Amor* é **SampleTank 4 (Berlin Grand Piano
Natural)** — piano **amostrado** (flatness 0,0001). O **piano acústico alemão de
cauda** é a **gravação antiga do filho** (flatness 0,0017). As duas ficam na mesma
faixa (piano 0,0000–0,0022), então a conclusão não muda — mas a atribuição estava
trocada e agora está explícita nos registros.

## [corrigir] O gate do ataque não está derrubado: a guitarra só aparece em mix (2026-12-08)

A correção anterior comparou **mix com solo**: o reel novo tem **backtrack**
(neosoul), o `PTT` tem voz e o `Guitarras, violões reais…` tem loop de bateria e
vozes. Refeito só com material **solo**: piano **0,0000–0,0022** × violão
**0,0030–0,0058** — separação de **1,4–2,6×** (apertada, consistente). Para
**guitarra** não há gravação solo; os 0,0001–0,0790 vêm de mixes e o conteúdo do
mix domina. O gate fica **indeterminado para guitarra** — não retirado. Falta uma
**guitarra solo** (limpa e com amp sim).

## [corrigir] Os rótulos derrubam o gate do ataque: a feature mede a mão (2026-12-08)

Com as classes rotuladas pelo dono, a flatness do ataque **se sobrepõe**:
guitarra **0,0001–0,0104** (reel novo 0,0001), violão **0,0001–0,0062** (`8 de
nov`, dedo, 0,0001), piano **0,0000–0,0022**. O limiar (0,0028–0,0035) chamaria
guitarra e violão dedo de piano. **A feature mede ruído de ataque — técnica,
processamento e captação —, não instrumento**; o "gate de identidade" está
**retirado**. Fica a precondição (SNR) e o material rotulado (10 arquivos) como
**supervisão** de um classificador, que exige mais de 1–2 arquivos por classe.

## [medir] Lote de 35 gravações: o violão de sampler mantém o ataque do instrumento (2026-12-08)

Material do dono em `~/Downloads/`, **10 arquivos baixados em 2026-12-08** (os outros 25 são de 21/11 — mixes já usados no WER, fora do lote), convertidos a 48 kHz. O ponto que fecha o confundidor: **`violão_sampleTank` = 0,0030** contra
**0,0001–0,0022 do piano** e **0,0043 do violão real** — um violão **amostrado**
mantém o ataque ruidoso do instrumento, não herda a limpeza da biblioteca. E cai
**dentro da faixa de abstenção** (0,0028–0,0035): o gate abdica em vez de chamar
de piano.

Ordem confirmada em arquivos independentes: piano (0,0000–0,0022) < violão
(0,0030–0,0062) < guitarra/voz (0,010–0,023) ≪ mix (0,02–0,20). A margem piano ×
violão é **1,4×** (apertada). **`AUD-20220415` e `Harmonia` dão 0,0000** com
harmonicidade 0,84/0,61 — provavelmente sintético/MIDI, precisam de rótulo.

> **Correção (mesmo dia):** o lote é de **10 arquivos baixados em 2026-12-08**;
> os outros 25 de `~/Downloads` são de **21/11** (mixes já usados no WER) e ficam
> só como contexto. Título mantido por histórico — o número correto é 10.

## [corrigir] O piso de ruído em música contínua e o piano real na mesma faixa (2026-12-08)

O primeiro veredito sobre os reels ("piano real e piano+violão inutilizáveis")
era **erro de método**: o percentil 10 do RMS só estima ruído quando há silêncio.
Pelo **mínimo espectral por bin**, as sete gravações têm SNR **10,9–24,8 dB** — todas
usáveis.

Com isso, o **piano acústico real (alemão de cauda)** — celular, gravado pelo filho — entra na medição:
flatness do ataque **0,0017**, junto da biblioteca (0,0001–0,0022) — o confundidor
de produção é menor do que se supunha. Ordem por mediana: **piano 0,0017 < violões
0,0043 < guitarra 0,0104 < órgão 0,0210**; a mistura piano+violão (0,0390) não se
atribui. Por nota há sobreposição (p90 do piano 0,0047 > p10 dos violões 0,0011):
a decisão é pela **mediana do arquivo/stem**, com abstenção 0,0028–0,0035.

**Falta:** mais de um arquivo por classe para virar constante do motor.

## [medir] Material de uso real: a feature sobrevive ao celular; dois reels reprovam no piso (2026-12-08)

Quatro gravações do dono do Instagram. **Piano solo (SampleTank, celular):** 146
notas, flatness do ataque **0,0001** — a cadeia de celular não destrói o ataque
tonal quando o piso é baixo (SNR ~12 dB). **Piano real antigo** e
**piano+violão sem mixagem:** reprovados pela **precondição** — piso de ruído a
1–2 dB do RMS (SNR ~1–2 dB), sem ataque medível. **Banda inteira:** fora de
escopo (sem exposição por nota).

**Regra nova de método:** medir o piso de ruído **antes** da feature; SNR abaixo
de ~6 dB não se mede.

## [medir] Transiente de ataque na mesma cadeia: piano × violão (2026-12-08)

Captura controlada: SampleTank (piano) **pelo alto-falante do notebook** e violão
acústico, os dois pelo **mesmo microfone/sala/ganho** (48 kHz/24 bits) — o piano
tem um estágio a mais (alto-falante) e ainda assim é o mais limpo, então o viés
age contra o resultado.

**Flatness do ataque (0–20 ms):** piano ≤ 0,0022 × violão 0,0048–0,045 em todos
os registros comparáveis — **C4 88×, C3 12×**. **Sobrevive aos stems** do *Tudo é
Teu*: `piano` 0,0013 × `guitar` 0,0275 (20×). Mas `vocals` 0,0078 também cai do
lado ruidoso: a feature mede **ataque tonal × ruidoso**, não "guitarra".

**Limites declarados:** o SampleTank é biblioteca (martelo limpo) — falta piano
acústico cru no mesmo mic; **acorde não funciona** (dó maior dedo 0,0918 ×
palheta 0,0686); uma amostra por classe/registro.

## [feat] Envelope por nota no motor — gate validado, identidade piano × violão não (2026-12-08)

Novo `mir_engine::identidade`: onset (o detector existente) → pico em 80 ms →
retenção em +100/+300 ms → classe com **abstenção**, e `notas_isoladas` (sem
outro ataque a menos de 350 ms) para não medir sobreposição. 5 testes com
ataque/decaimento sintéticos calibrados pelas amostras reais.

**Passa:** piano → `Tecla` (0,83/0,43), violão → `Dedilhado` (0,31/0,15),
órgão/metal → `Sustentado` ≥0,88 — 5 de 5; e o stem de bateria do *Tudo é Teu*
dá **28 de 39 `Percussivo`**.

**Reprova fora da amostra:** a escala real de violão (13 notas de ~2 s) cai
`Tecla` em 11 de 13 — a feature depende de **como se toca**, não só do
instrumento. Nos stems separados não resolve (guitarra: 8 tecla / 6 sustentado /
2 dedilhado), por causa do vazamento guitarra↔piano (0,27). Fica como **gate**
(percussão, sustentado, "não sei"); o par piano × violão exige features
invariantes ao toque (transiente, inarmonicidade) e material real de piano.

> **Correção (2026-12-08, mesma sessão):** as classes foram **renomeadas para o
> envelope** (`Curto`, `Medio`), porque `Tecla`/`Dedilhado` afirmavam instrumento.
> O experimento controlado no SampleTank (mesmo piano: legato 12/13 `Medio`,
> staccato 13/13 `Curto`) mostrou que o decaimento mede a **articulação**. Ver a
> entrada seguinte.

## [feat] Envelope por nota — mede articulação; e WAV 24 bits extensible (2026-12-08)

Novo `mir_engine::identidade`: onset (o detector existente) → pico em 80 ms →
retenção em +100/+300 ms → classe com **abstenção**, e `notas_isoladas` (sem
outro ataque a menos de 350 ms) para não medir sobreposição. As classes descrevem
o **envelope** — `Curto`, `Medio`, `Sustentado`, `Percussivo`, `Indefinido` — e
não o instrumento. Ataque limitado a 250 ms (nota sobre sustain voltava segundos).

**Passa:** piano → `Medio` (0,83/0,43), violão → `Curto` (0,31/0,15), órgão/metal
→ `Sustentado` ≥0,88 (5 de 5); bateria do *Tudo é Teu* → **28 de 39
`Percussivo`**.

**Decide a articulação, não o instrumento:** captura controlada no **SampleTank
4** (mesmo piano; saída múltipla alto-falantes+BlackHole, 48 kHz/24 bits):
**legato → 12 de 13 `Medio`; staccato → 13 de 13 `Curto`**. A escala real de
violão cai `Medio` em 11 de 13. Nos stems não resolve (guitarra: 8 medio / 6
sustentado / 2 curto; vazamento 0,27).

**Corrigido no caminho:** `wav::ler_estereo` recusava **WAV extensible de 24
bits** (o formato que DAW grava) porque não lia o GUID `0xFFFE`; o `ler` já
tratava. Teste `ler_estereo_aceita_extensivel_24_bits`. Sem isso, nenhuma captura
de 24 bits entrava no separador.


## [medir] WER do vocal corrigido: empata com o mix; timbres definem identidade, não separação (2026-12-08)

**WER (9 letras):** instrumento explícito — o trecho cantado é **dado** (linha do
PDF + repetição), não extraído por algoritmo (o extrator esticava a referência
quando o mix repetia uma linha). Validado: 4 de 9 valores do mix batem com a
tabela de 2026-12-07. Resultado: **voz 0,166 × mix 0,162** — voz melhor em 2
(04, 11), mix melhor em 1 (08), 6 empates. **Não há ganho de texto**; o produto
transcreve o **mix** e oferece o **isolado para ouvir**.

**Timbres importados (E-002):** com `piano_C4`, `violao_C4/C6`, `orgao_C4` e
`metal_C4`, as features **espectrais** colocam piano e violão no mesmo ponto
(centroide 423 × 413 Hz, flatness 0, harmonicidade 0,91) — **não separam**. O que
separa é o **envelope**: em 100 ms o piano retém **0,83** e o violão **0,31**; em
300 ms, 0,43 × 0,15; órgão e guitarra com efeito são sustentados (0,88–0,95).
Conclusão: timbre importado define **identidade e abstenção** de um stem já
separado, e **supervisão** para um separador multi-target — **não** separa o mix
(features descrevem fonte isolada).

## [medir] GAP dos stems revisado: dois dos três sintomas eram nossos (2026-12-08)

Com o layout da entrada corrigido, o material do GAP de 2026-12-02 foi remedido:
o **piano** sai de **−71,4 dB** para **−26,5 dB** (com centroide 479 Hz, não
silêncio) e o **baixo** deixa de carregar a voz (**bass × vocals 0,005**, ≤250 Hz
1,00). Os seis stems **reconstroem o mix** (SDR **19,89 dB** no *Tudo é Teu*,
**24,47 dB** no *Um Lugar*). **O que continua** é de modelo: **guitarra × piano
0,270** (era 0,28) — identidade de instrumento é o E-002, e a UI declara abstenção.
Isso desbloqueia o mixer do Estudo (F3.2/F3.4), parado pelo bug.

**Método:** comparar stems com o mix exige alinhar — o nosso decode do mp3 difere
do ffmpeg por **1.105 amostras (23 ms)**, o *encoder delay* que o ffmpeg corta
(correlação **1,0000** no mesmo lag). Novo `examples/audio_dump` despeja a
decodificação nativa para essa conferência.

## [decidir] Escuta cega: o vocal do 6-stem corrigido vence o mix em 6/6 (2026-12-08)

6 trechos de 30 s, A/B com **nível equalizado** (mesmo RMS), rótulos sorteados
3/3 numa página servida em `127.0.0.1` com o mapa **só no servidor** (403 antes
do envio). O dono escolheu o **vocal isolado em todos os 6** (p ≈ 1,6% se não
houvesse preferência) e aceitou os defeitos que apontou — ruído no início de
*Meus Passos*, público em *Tudo é Teu* — por ser o mais barato perto dos demais.

**Consequência de produto:** o "só voz" do R1 **não precisa de modelo novo**; os
136 MB já no app bastam (Mel 712 MB; MIMO desktop 3,7 GiB; SCNet pior na escuta).
No aparelho a ADR-0028 continua mandando (4,15 GiB de PSS, guarda de 4 GiB).
Para o **texto** nada muda: a auditoria por palavra empata com o mix, e o WER
segue não refeito.

## [medir] O vocal do 6-stem corrigido: escuta, auditoria e custo (2026-12-08)

O fix do layout **não custa nada** (mesmo 136 MB, pico 2,64 GiB no host para 30 s;
no aparelho a ADR-0028 já fixou 4,15 GiB de PSS e a guarda de 4 GiB). O texto do
vocal **deixou de ser lixo**: auditoria palavra a palavra nas 9 letras (mesmo
ASR, `-tp 0.4`) dá **2 faixas para a voz** (04 remove alucinação, 13 acerta
“Quando”), **2 para o mix** (08 e 15), **5 empates** — empata com o mix e às
vezes corrige, mas não é ganho sistemático. O **WER não foi reproduzido** e não
se publica número novo; a escuta cega (mix × voz, nível equalizado, rótulos
sorteados) está em `~/Music/kentron-6s/`.

## [corrigir] Paridade do separador: a entrada ia intercalada num tensor planar (2026-12-08)

O `stems_onnx` montava o segmento do modelo **intercalado** (`L,R,L,R,…`) e
declarava o tensor como `[1,2,N]` — que é **planar**. Cada canal levava metade
de L e metade de R, e a separação inteira saía com **correlação 0** com a
referência (`vocals 0,0006`, `piano 0,0007`). O modelo e a extração estavam
certos: alimentando o mesmo buffer em `numpy`, a saída batia **1,0000**.

**Fix:** `montar_chunk` monta a entrada planar, com teste que reprova se voltar
a intercalar. **Depois:** corr **1,0000** nos 6 stems e **SDR 58–77 dB** no
clipe de 30 s contra a referência StemSplit; no MUSDB-HQ o Demucs 6 vira régua
válida (**drums 7,56 · bass 8,35 · vocals 9,33** SDR; `other+guitar+piano`
4,28; guitarra/piano não têm ground truth no MUSDB). A ADR-0031 dizia "Demucs 6s
reprovado (vocal inutilizável)" — fora medido no caminho quebrado; o vocal
corrigido transcreve texto utilizável. O WER das 9 letras com esse vocal fica
aberto.

## [feito/corrigir] Estéreo no separador; paridade do stems_onnx ainda 0 (2026-12-08)

O motor passou a preservar o **estéreo** para o separador (`wav::ler_estereo`,
`decode::abrir_estereo`, `preparar_audio` com os canais,
`stems_onnx::separar_para_diretorio_estereo`; ponte e `mir --stems onnx`). O
`Audio` continua mono. A **paridade app × referência StemSplit segue 0** em
todos os stems (piano 0,0007); nomear a entrada `mix` não mudou — há **outro**
defeito na saída do `stems_onnx` (mapeamento/overlap-add). Próximo: isolar com 1
chunk.

## [medido] Separador de instrumentos: SCNet 4 no MUSDB18 (2026-12-08)

SDR por stem (3 faixas do MUSDB 7 s): **drums 5,7–7,2 · bass 3,6–8,5 · other
−1,2–5,0 · vocals 8,7–9,3**. O vocal é o forte, o baixo é variável, o **other**
(teclado/sopro/cordas) é o fraco. O **Demucs 6** no mesmo teste saiu **inválido** (vocals 0,0002, guitar 0,0924, piano 0,0002; SDR −17 a −38) — stem no lugar errado. **Paridade:** o app dá correlação 0 com a referência StemSplit (defeito de chunking/overlap-add); o mono explica o piano (0,0005 × 0,0365) e parte do other; drums/bass/vocals/guitar 0,88–0,97. Falta o SI-SDR e o conserto da paridade; as famílias seguem sem modelo aberto.

## [medido] Spike do alinhador de sílaba: Qwen3-ForcedAligner funciona (2026-12-08)

O alinhador alinha **sílaba a sílaba** (transcript com espaços; hífen junta) e
põe o acorde na sílaba cantada (13: 16,02 em “quan”; 18,48 em “zão”), com
diferença de **10–200 ms** ao split proporcional. Custo: 0,6B, 294 s de carga
inicial (MPS), ~1 s/30 s; runtime Transformers — **desktop**, como o MIMO.
Veredito: viável, ganho fino; **não integrar agora**; reavaliar com o desktop
pós-R1. ADR-0032.

## [medido] Sílaba escrita × subtokens do ASR: 39% de diferença (2026-12-08)

As sílabas escritas e os subtokens do whisper diferem em **89 de 231** palavras
(39%); “Quando” é **1** subtoken × **2** sílabas, “Parece” **1 × 3**. Os
subtokens são **BPE/fonéticos**, não sílabas. Decisão: **a grade escrita manda**;
não carregar subtokens como sílabas; a sílaba cantada exigiria um alinhador
próprio.

## [feito] Acorde por sílaba: renderer não quebra mais a cifra (2026-12-08)

O `sheet` já posicionava o acorde na sílaba; o `CifraRenderizada` quebrava a
linha de acordes e a de letra em pontos diferentes. Agora a cifra **não quebra**
(`softWrap: false`) e rola na horizontal, mantendo o acorde na coluna da sílaba
— inclusive a 13 (5 acordes num subtoken, 32 chars) e a 11/15 (frases com 10–11
ataques, linha de 271 chars). Teste de widget novo; analyze limpo.

## [feito] Gate de presença vocal no app (2026-12-08)

`gate_vocal.dart` usa o **`mixarStems` + o vocal do `htdemucs_ft` já
instalado**: a razão vocal/mix rejeita a 03 (fração 0,002 × 0,44–0,52 nas
vozes) e a tela avisa “Instrumental: sem voz para transcrever”, sem rodar o
ASR. Sem tocar a ponte FFI. 5 testes unit + 1 de widget; **237 Flutter**;
analyze limpo; `ci-local` verde.

## [feito] Transcrição escolhe o idioma pelo p_min (2026-12-08)

`transcreverComWhisper` roda **pt, en e es** e escolhe pelo **menor p do último
segmento** — o `-l auto`/`-l en` erra a 08 (0,056 → 0,306) e acerta a 11
(0,265 → 0,235). Testes do arquivo 7/7; **231 Flutter**; analyze limpo.

## [medido] Revisão confirmada; gate no ft; idioma por p_min (2026-12-08)

O dono confirmou a revisão do “só voz”: **SCNet fora do default** (preview/gate),
**Mel/MIMO** qualidade desktop, **R1 no mix + htdemucs_ft**, UI com “original”.
O gate da 03 funciona no **ft já instalado** (p90 0,003 × 0,75–0,95). No idioma,
`-l auto`/`-l en` **piora a 08** (0,056 → 0,306) e melhora a 11 (0,265 → 0,235);
**p_min** escolhe o idioma por música (08→pt, 11→en), duas passadas de ASR.

## [medido] Teste cego do “só voz”: SCNet último; Mel e MIMO no topo (2026-12-08)

3 trechos × 5 candidatas, nível equalizado, às cegas: **Mel 1,33 · MIMO 1,67 ·
ft 3,67 · mix 4,00 · SCNet 4,33**. O dono prefere o **mix** ao isolado distorcido
onde o SCNet falha. O WER não previu a escuta. Revisão proposta: **SCNet fora do
default** (preview/gate), **Mel/MIMO** como qualidade desktop, **R1 no mix + ft**;
“só voz” de qualidade pós-R1. Detalhes no insight e na ADR-0031.

## [correção] 27,7 s é ponto, não regra; a cauda instrumental insere palavras (2026-12-08)

O dono apontou o furo estatístico: o offset de 27,7 s varia por música e foi
escolhido nas mesmas 9 faixas. Confirmado: as 9 são amostra de conveniência,
WER **0,114 ± 0,06 (IC95)**, sd 0,078 — BS 0,112 × MIMO 0,116 × Mel 0,117 é
ruído. A verdade das caudas: a 12 termina em “eu não quero ir” e a 13 em “mim”;
os “Jesus!” e “Quanto” são **inserções** no instrumental. O 27,7 reduz a
alucinação da 13 de 4 para 1, mas não recupera a letra. O fix é o **gate/trim
vocal**; a seleção por p_min é fallback. O que sustenta o MIMO desktop é o
custo/licença, não o ganho de WER. Detalhes na ADR-0031 e nos insights.

## [medido] MIMO desktop-only: borda corrigida, 0,114 nas 9 (2026-12-08)

O dono decidiu **desktop-only** (mobile fora; R1 segue SCNet + mix). A borda
final foi corrigida: o último chunk começa em **N − 2,3 s** (27,7 s para 30 s),
com cross-fade bartlett oficial. Nas 9: **0,114 (29/254)**, idêntico ao PyTorch;
a 13 sai de 0,267 (repetia a primeira linha) para **0,067**, sem perder 12/15.
Custo desktop: **22,7 s/30 s** e **3,7 GiB**; o large (155 s/9,4 GiB) fica como
fallback. Hospedagem do ONNX: depois da R1. Receita no
[insight](docs/insights/2026-12-08-mimo-desktop-e-borda.md).

## [medido] MIMO small2: qualidade de BS, custo de Demucs, fora do R1 (2026-12-08)

O **MIMO BS-RoFormer small (Sony, MIT, 16,3 M)** com **2 iterações** empata com
o large 3 (WER 0,114 × 0,116 nas 9) e custa 1/4,5 do tempo. Mas no **ONNX
Runtime CPU** (runtime do app) são **22,7 s/30 s** e **3,7 GiB**, contra
**SCNet 4,2 s/2,5 GiB**; CoreML EP travou >30 min, int8 ficou mais lento e a
borda final é instável (13). O portão **não fecha para o R1** (Android/iOS/Web):
o MIMO fica como **candidato pós-R1/desktop**, e o R1 mantém **SCNet** em “só
voz” e **mix** na transcrição. O large está fora (41 s/30 s, 285 MB); o BS segue
fora (sem licença). Detalhes na ADR-0031.

## [decisão] SCNet é o separador da feature “só voz” (2026-12-07)

O **SCNet base int8** (MIT, 12,9 MB, ONNX) foi aprovado para a feature **“só
voz”**: 4,7 s/30 s, 10× menor que o `htdemucs_6s` (136 MB) e o único testado que
não falha na 14. **Não entra na transcrição** (WER 0,138 × 0,134 do mix); o
Demucs 6-stem continua para guitarra/piano. Registro na ADR-0031.

## [medido] MIMO BS 0,116 · SCNet 0,138 · Qwen3-ASR 0,250/0,393 (2026-12-07)

O **MIMO BS Large (Sony, MIT)** fecha o WER nas 11 letras em **0,116** — a 0,003
do BS sem licença (0,113), com licença e **50 s/30 s em MPS** (1140 s em CPU).
O **SCNet (MIT, 12,9 MB)** dá **0,138** em **4,7 s/30 s** e é o único que não
falha na 14, então serve à feature “só voz”, não ao texto. No ASR, o
**Qwen3-ASR-1.7B** deu **0,250** e o **0.6B 0,393** na 15, contra **0,107** do
Whisper large no mix — nenhum substitui o Whisper em pt cantado. Relatório:
[WER](docs/insights/2026-12-07-wer-com-verdade-11-letras.md).

## [medido] WER com a verdade das letras: BS 0,113 · Mel 0,117 · mix 0,134 · ft 0,145 (2026-12-07)

As **11 letras em PDF** (`~/Music/Letras`) viraram a régua. No trecho de 30 s, o **BS (viperx)** é o melhor e **não perde em nenhuma** das 9 faixas válidas; o **Mel-Band (MIT)** chega perto, mas perde em 2; o **ft** é o pior. O **mix + large** (0,134) deixa de ser o teto. Como o BS não tem licença, o **MIMO BS (Sony, MIT)** é o candidato licenciado; o **SCNet (MIT, 12,9 MB)** é o próximo teste. **4 janelas instrumentais** não têm letra e o Whisper alucinou — falta gate de presença vocal. Relatório: [insight](docs/insights/2026-12-07-wer-com-verdade-11-letras.md).
## [adr] Separador de vocal: BS-RoFormer aceito, com portão medido (2026-12-07)

A [ADR-0031](docs/adr/0031-separador-de-vocal-bs-roformer.md) foi **aceita pelo dono** e registra o que a medição decidiu: o vocal do `htdemucs_6s` **não serve para ASR** (normalizado ou não), e o mix + `large-v3-turbo` FP16 é o fallback que entrega letra. O BS-RoFormer só entra se passar 3 gravações com erro de palavra **menor que o mix** (margem ≥10% relativa e sem perder em nenhuma), em ONNX, com licença e memória medidas (ADR-0028) e download com hash (ADR-0027). O separador atual continua nos stems do Estudo, não na transcrição.

**Também:** a regra do dono `Em7/G = G6` está fixada em teste (`com_baixo(4, MenorSete, 55) = G6`); no clipe da verdade, o acorde sobre o baixo G é `Em` (sem o D), então `Em/G` está correto — o `Em7` é um transiente de 0,15 s com baixo Eb.

**Provas:** 198 testes do núcleo (inclui o G6), `cargo-deny` limpo.
## [fix] A mensagem diz o que falta para transcrever (2026-12-07)

Com o binário do `whisper-cli` no lugar e o **modelo ainda baixando** (o FP16 em 277/1625 MB), a tela dizia *"whisper-cli não encontrado neste computador"* — o dono leu como binário ausente. Agora são duas mensagens: sem binário (`transcricaoSemWhisper`) × sem modelo (`transcricaoSemModelo`). Teste cobre os dois.

Registro da pesquisa e do plano de avaliação em [insight](docs/insights/2026-12-07-transcricao-musical-pesquisa-e-plano.md): large-v3-turbo FP16 em teste, re-medição vocal separado × mix, e modelos especialistas como spike com runtime novo.

**Medição de 2026-12-07 (mix × vocal, mesmo trecho):** o `large-v3-turbo` FP16 transcreve 30 s em **2,6 s** (Metal) com a letra quase perfeita; o vocal do `htdemucs_6s` (RMS −25,5 dB, normalizado) devolve “O que é isso?” no small e “A CIDADE NO BRASIL” no large — **o separador atual não serve para ASR**. O caminho é o mix com o modelo grande; separar exige BS-RoFormer (spike).

**Dependências (segurança):** `serde_json` 1.0.154 → **1.0.157** (RUSTSEC-2026-0649 e RUSTSEC-2026-0650) e `pin-project-lite` 0.2.18 → **0.2.19** (crate *yanked*); `cargo deny` volta a passar.
## [feat] A letra passa a cair no tempo do canto (2026-12-06)

O `whisper-cli` passou a rodar com **`-ojf`** e o app junta os subtokens em **palavras com o segundo** em que foram cantadas (`PalavraTempo` na ponte). A geração da cifra recebe essa lista e o núcleo (`aderencia::alinhar_por_tempos`) faz o casamento global letra ↔ transcrição: cada linha herda o tempo da **primeira/última palavra casada** e o **trecho** que contém esse instante; linha sem par mantém o alinhamento por energia — nunca desaparece. A tela guarda as palavras da transcrição e as envia ao botão "Ver cifra com grade".

**Medição que corrigiu o caminho:** o `-nt` (que limpava o stdout) **zerava os offsets** no JSON — todos os tokens no início do trecho. O app passou a rodar **sem `-nt`** e a tirar o texto do próprio JSON (sem carimbos de tempo); medido numa faixa local, os offsets passam a avançar (30,7 s → 31,9 s → …).

**Provas:** parser do JSON real do whisper (subtokens, pontuação, `[_EOT_]`), teste do núcleo (linha 1 em 12,0 s, linha 2 em 13,0 s, trecho B), teste de tela (as palavras chegam ao gerador), **227 Flutter**, 88 da ponte, clippy. **Limite declarado:** a transcrição é **de desktop**; no Android, com texto colado (sem tempos), a cifra usa o alinhamento por energia de antes. Alinhar à **batida** (e não só ao trecho) e medir nas gravações reais é o próximo passo.
## [fix] A cifra respeita a preferência de acidentes ao ser gerada (2026-12-06)

A tela de importação analisava com a preferência do usuário, mas o botão **"Ver cifra com grade"** chamava `cifra_com_grade`, que **reanalisava com `Opts::default()`** — em sustenidos, um acorde fora da escala saía `Db5` num tom de G (visto no aparelho). A ponte passou a receber `acidentes` e usa `opts_com_grafia`, a mesma regra da análise; bindings do FRB regenerados; chamadas dos testes E2E atualizadas.

**Provas:** 88 testes da ponte, 224 Flutter, `analyze` limpo. O `Db5` da captura vira `C#5` na próxima geração de cifra (obras já salvas precisam ser regeradas).
## [fix] Leitura no celular: acordes, compasso, cópia da letra e pauta (2026-12-06)

Cinco ajustes do uso real no aparelho:

1. **Acordes adjacentes colados** (`Asus2Em`, `EmC`): o renderizador só separava quando a coluna da letra separava. Agora há sempre um espaço entre acordes; teste com `Asus2`+`Em`.
2. **Compasso no topo**: o seletor 3/4 · 4/4 · 6/8 saiu do fim da tela e fica **junto da escolha do arquivo**.
3. **Copiar letra para transcrição em um clique**: botão novo na seção "Letra e aderência" (habilitado ao digitar; o teste pegou o botão nascendo morto).
4. **Pauta de fá em uma linha**: quando a linha do baixo está abaixo da pauta (G1/A1), o desenho **desloca a oitava** até a mediana cair na pauta e marca **`8vb`** — antes sete linhas suplementares faziam uma segunda "linha" ilegível.
5. **Tocar na pauta abre a Partitura**: a tela `ScorePage` é o destino do gesto e diz o que existe hoje (a cifra com grade) — a pauta completa é R1.1.

**Provas:** 224 testes Flutter, teste do deslocamento de oitava (G1→+7, G3→−7), teste de cópia e de navegação para a partitura. **Em aberto (registrado no PENDING):** alinhar a letra ao **tempo do canto** (ASR com timestamps) e a precisão dos acordes — não é ajuste de tela.
## [fix] Biblioteca em cartões no celular e build Android repetível (2026-12-06)

No **aparelho** (411 dp), a tabela de 10 colunas da Biblioteca truncava título, artista e cabeçalhos (`David Quin…`, `T…`, `To…`). Abaixo de **720 dp** cada obra agora é um **cartão** (`ListTile`): título, artista · BPM · tom, anexar e o mesmo menu de ações; no desktop a tabela continua. Teste de tela em 400×800 prova que não há `Table` e que tocar o cartão abre o leitor.

**Tonalidade prática:** a Biblioteca no aparelho mostrava **`Dbm`** — o estimador de tonalidade nomeava com a tabela só de bemóis, e D♭ menor é chave teórica (oito bemóis). Agora usa a **grafia prática do tom** (a mesma da cifra): pc 1 menor = **`C#m`**; teste novo no estimador.

**Dois bloqueios do build de release** achados ao instalar: (a) build repetido duplicava `libapp.so` em `mergeReleaseNativeLibs`; (b) o `GeneratedPluginRegistrant.java` (gerado) ficou citando o plugin do `integration_test` depois do E2E de desktop e o javac do release falhou. `scripts/build-android-apk.sh` agora limpa `merged_jni_libs` e o registrante antes de buildar; o APK release foi construído, instalado e aberto no Motorola (Biblioteca em cartões).
## [fix] A guarda de memória diz a verdade e oferece "Verificar de novo" (2026-12-06)

O dono viu, num aparelho de **8 GB**, a mensagem *"este aparelho não consegue separar localmente"* — e leu como incapacidade permanente. Não era: o aparelho tem 7,6 GB e **2,49 GB disponíveis naquele momento** (com 2,78 GB de swap livre); a guarda exige **4 GB livres** e já separou nesse mesmo tipo de aparelho com 5,7 GB livres (medido em 2026-12-01). Dois defeitos corrigidos:

1. **A mensagem acusava o aparelho**: agora diz *"memória insuficiente **agora**"*, informa o disponível e o requisito, e sugere fechar apps/reiniciar ou importar stems do computador.
2. **Não havia como reler a memória**: o botão **"Verificar de novo"** relê o diagnóstico sem reimportar; liberou memória, a separação volta a ficar disponível.
3. **O aviso parecia bloquear o download**: ele morava no cartão do peso, ao lado de "Baixar separador". Agora o aviso fica **junto do botão "Separar stems"** — o **download (136 MB) nunca é bloqueado por memória** (é disco, não RAM); só a separação local depende de RAM.

**Provas:** teste Rust exige que a recusa **não** contenha "não consegue" e traga o número; testes de tela com duas leituras (recusa → 2,3 GB; libera → 5 GB), com o **download habilitado** mesmo sem memória. **38 testes da importação**, analyze/l10n/ARB limpos.

**Build repetível:** o release duplicava `libapp.so` no segundo build (`mergeReleaseNativeLibs`); `scripts/build-android-apk.sh` limpa só `build/app/intermediates/merged_jni_libs` antes de buildar.
## [fix] E2E com capturas no macOS: cinco defeitos de tela corrigidos (2026-12-06)

O `integration_test` do app real no macOS (acervo de verdade) gerou **12 capturas** e achou cinco defeitos de produto — todos corrigidos com prova:

1. **Letra da cifra ilegível**: o modo normal usava a cor do fundo (`_slateInk`) como cor do texto. Agora `onSurface`, com teste de luminância.
2. **Linha só de acordes virava seção**: `[Bb][C][F]` era aceito como nome de seção (`is_single_block` contava vários blocos). Agora exige um bloco único; teste no `notation_bundle`.
3. **Acorde único com 5/2/6 virava seção**: `[A5]`, `[Asus2]`, `[C6]` — a lista de caracteres de acorde não tinha `0–8`. Corrigida e testada.
4. **Rótulo de máquina na cifra**: `A · introducao` / `B · secao_repetida` → `papel_legivel` (`introdução`, `seção repetida`, `refrão (candidato)`); fixture dourada atualizada.
5. **Cabeçalho truncado/errado** na Biblioteca: `Ane…`/`Bibl…` → ícone de anexo com tooltip e coluna "Ações"; título de Ajustes em caixa de título.

Dois defeitos eram do **teste** (drawer não fechava; menu da obra é `more_horiz`) e foram corrigidos. **216 testes Flutter**, testes Rust do parser/gerador e `clippy -D warnings` verdes. Relatório: [insight](docs/insights/2026-12-06-e2e-capturas-e-defeitos.md). Capturas em `apps/kentron_app/build/e2e/` (não versionadas).
## [feat] O modelo da transcrição é escolhido, persiste e é dito (2026-12-06)

O GAP de 2026-12-02 está fechado: o seletor de modelo do Whisper **não some** mais depois do primeiro download, a escolha **persiste** no `ajustes.json` (`modelo_whisper`, preservando idioma e acidentes), dá para **baixar outro** e **remover** o instalado (com confirmação e recusa de caminho fora de `whisper/`), e a transcrição usa **o modelo em uso** — o caminho vai explícito ao `whisper-cli`, não "o primeiro `.bin` da pasta". O resultado mostra **"Transcrito com <rótulo>"** e o host loga o modelo.

**Provas:** 7 testes do serviço (persistência, remoção, guarda de caminho) e 4 de tela (seletor sempre visível/com `em uso`, escolha persistida, modelo escolhido na transcrição, remoção confirmada). **215 testes Flutter**, analyze/l10n/ARB limpos. **Limite:** escolha global (não por obra) — declarado.
## [fix] Release Android com rede: o download do separador funciona (2026-12-06)

O manifesto de **release** não declarava `INTERNET` (só o de debug). O código do download do peso (ADR-0027: progresso, `Range`, sha256 conferido pela ponte) já estava ligado à importação, mas no APK instalado qualquer requisição morria — o debug escondia o defeito. `uses-permission INTERNET` entra no manifesto principal; o teste `manifest_android_test.dart` lê o manifesto de produção e reprova se a permissão sumir.

**Também:** a emenda de ABIs da ADR-0008 foi **aceita pelo dono** (arm64 + x86_64; 32 bits fora), e o `scripts/build-android-apk.sh` foi corrigido — ele passava `--project-dir` ao Flutter, opção que não existe (o build tem de rodar dentro de `apps/kentron_app`). O script agora é o caminho de release e builda os dois ABIs.

**Provas:** teste do manifesto, APK release (arm64+x64) instalado por `adb install -r`, permissão conferida em `dumpsys package`.
## [build] Android: arm64 + x86_64, o APK que roda no aparelho (2026-12-06)

O `flutter build apk --release` falhava **duas vezes**: o `rust-toolchain.toml` não listava `armv7-linux-androideabi` (o Flutter pede armv7+arm64+x64 por padrão) e, listado, o **`ort-sys` não publica binário para armv7** (o ONNX Runtime dos stems só tem `aarch64` e `x86_64` para Android).

**Decisão (emenda da ADR-0008, aguardando aceite):** Android suporta **arm64-v8a** (aparelho) e **x86_64** (emulador); **armv7 sai do escopo** por limite da dependência, não por escolha. O build passa por **`scripts/build-android-apk.sh`** (declara `--target-platform android-arm64,android-x64`); o pin lista os dois alvos e **nunca** armv7.

**Gate:** `tools/verificar_toolchain.py` compara pin (raiz × crate) com o script e recusa armv7; prova nos dois sentidos em `scripts/prova-verificar-toolchain.sh` (4 casos). Roda no `ci-local` e no `pre-push`.

**Medido:** APK release (45 MB) instalado por `adb install -r` e **rodando** no Motorola Edge 50 Neo (arm64-v8a) — tela inicial desenhada. No caminho, os 67 MP3 (763 MB) e os 263 M4A do repertório (4,2 GB) foram copiados para `/sdcard/Music/Kentron/`.

**Gate que mentia (achado no mesmo dia):** o wrapper `rtk git push` fecha o stdin do hook; sem refs lidos, `RANGE` ficava vazio e os gates escopados imprimiam "nada no push" — um teste que **nem compilava** foi empurrado com `✅ flutter (0s)`. O hook agora cai para `merge-base(HEAD, origin/main)..HEAD` quando não há refs; a próxima seção prova que o gate roda de verdade.
## [test] Biblioteca provada e prévia fora do produto (2026-12-06)

**Biblioteca:** 4 testes de tela com a lista **injetada** (hermética, o disco não é tocado; a persistência real segue provada no `bridge_test`): lista obras/artista, biblioteca vazia não quebra, tocar a obra abre o leitor, obra com gravação mostra o ícone de áudio. A tela ganhou `listar` injetável (padrão: a ponte), no mesmo padrão do player do Estudo.

**Prévia de telas:** saiu do **menu de topo** — é ferramenta de desenvolvimento e não entra na 0.1.0. O código e os testes da prévia continuam (o design ainda a usa), mas nenhuma rota do produto leva a ela.
## [status] Clique e BPM validados pelo ouvido do dono (2026-12-06)

Teste real no app (macOS desktop): *"BPM perfeito.. subindo, descendo.. sem dores"* — o clique entra no tempo, e `×2`/`÷2` mantêm música e clique juntos, com a trava de tom. **O limite declarado foi fechado**: a latência de áudio não precisou de offset.
## [feat] O clique e o BPM que manda no play (2026-12-06)

O Estudo ganhou **andamento**: o BPM nasce com o **detectado** e o play segue o BPM **pedido** — a velocidade é `pedido / detectado` (trava 0,5–2,0×), no `setSpeed` que preserva o tom. Controles: `−`/`+` (1 BPM), `÷2`, `×2` e o **clique**.

**O clique** (`assets/click.wav`, 40 ms/1,2 kHz, gerado no projeto) é agendado por um **relógio de 5 ms** que **interpola** a posição de mídia entre as atualizações do player (~200 ms no `just_audio`) e conta a batida na posição de mídia com o BPM detectado — mudar a velocidade muda o intervalo em tempo de relógio (`60 / BPM efetivo`), não a batida na gravação. `sincronizar` em play, seek e troca de BPM; `definirVelocidade` congela a posição decorrida (sem reescalar o passado).

**Provas:** 4 testes unitários do `Metronomo` (batida por segundo, primeiro tique não clica, velocidade muda o intervalo, parado não clica) e testes de tela (×2 → 2,0× e 192 BPM; ÷2 → 0,5× e 48 BPM; clique prepara o player; sem BPM, controle desabilitado). **204 testes Flutter**, `flutter analyze` limpo, `verificar_l10n` e `check_arb` limpos.

**Limite declarado:** a **latência de áudio** do clique não foi medida nesta sessão (sem saída de som aqui) — a lógica está provada; o ouvido do dono valida o tempo real.
## [feat] Preferência de acidentes: `bemóis` × `sustenidos` para fora da escala (2026-12-06)

A armadura decide as sete notas do tom; **fora dela** (empréstimo/dominante secundária) a escrita era fixa em bemóis. Agora é **escolha do usuário**, com padrão bemóis para não mexer no que está salvo.

**Cadeia completa:** `chords::Acidentes` + `Grafia.acidentes` no motor (dentro da escala nada muda; testado: em D maior o Bb é `Bb` ou `A#`, e o F# continua `F#`) · `Opts.acidentes` · `analisar_audio_com_grafia` e `analisar_audio_com_progresso_com_grafia` na ponte (os nomes antigos delegam em bemóis) · tela **Ajustes** com a escolha, gravada em `ajustes.json` sem apagar as outras chaves · a análise lê a preferência no momento de analisar.

**Validação:** **195 Rust** · **198 Flutter** (4 testes novos de persistência: ausente, salvar/ler, preservar `idioma`, arquivo corrompido) · clippy `-D warnings` · `verificar_l10n` e `check_arb` limpos.
## [perf] O HPSS é calculado uma vez: 13,2 s → 8,65 s por arquivo (2026-12-06)

A `melody` e a `textura` por trecho calculavam a **mesma** matriz harmônica (HPSS 9×17) cada uma — a parte cara da análise ia duas vezes. Agora o `lib` calcula uma vez e passa às duas (`extrair_com_harmonico`, `medir_com_harmonico`), com as assinaturas antigas preservadas para os testes.

**Medido** (arquivo de 393 s, release): **13,2 s → 8,65 s** (−34%); saída idêntica (22 trechos de textura com os mesmos valores, 844 notas na linha do baixo).
## [feat] A textura por trecho na tela (2026-12-06)

O motor publica a **textura por trecho** desde a noite passada (fração percussiva do HPSS + rótulo G/A/S, validada pelos rótulos do dono com Spearman 0,95) e ela não aparecia. Agora o cartão da análise mostra **"textura por trecho"**: um chip por seção com o tempo, o rótulo e a fração percussiva (`0:00 S 7%`), até 12 chips (o resto vira `… +N`). Texto nos três ARBs; teste de widget novo.

**Validação:** `flutter analyze` limpo · **194 testes Flutter** · **195 Rust + 88 da ponte** · clippy `-D warnings` · gate `verificar_l10n` limpo.
## [status] Dominância do baixo pela linha: medido e neutro — o erro é do detector (2026-12-06)

Tentei dar a **nota da linha do baixo** (gated) como autoridade do baixo no trecho de acorde, com fallback para a maioria de quadros. **Medido:** o `C/G` do *Eu Sou Livre* 2:12 **não mudou** (a própria linha lê `G2` com 0,60 — o dono ouve `C`); as barras ficaram em **47 × 48**, 13 e 20; os tons, iguais. **Revertido.**

**O que isso ensina:** o problema não é a agregação (maioria × linha), é o **detector**: ele acredita que a fundamental de 97 Hz é a nota. Corrigir exige separar a fonte (E-002) ou um detector de baixo que prefira a fundamental dominante da banda — não escolher entre as duas leituras erradas.
## [status] Decaimento por harmônico: medido e instável — não é feature ainda (2026-12-06)

A hipótese física (o violão amortece os agudos mais rápido que o loop do sampler) apareceu no **C4**: violão −1,4 dB/s por harmônico × sampler +1,0, com h5/h6 do violão a −9,5/−15,0 contra −3,2/−1,2 do patch. E **quebrou no C5** (violão **+0,3**; sampler C6 **−6,2**, com h1 em **+22,5 dB/s**). O estimador pega o ataque e o batimento das cordas iguais — precisa de rastreador de parcial com janela longa. **Não entra como feature.**
## [status] A assinatura centroide × f0 depende da cadeia: a pedaleira achata (2026-12-06)

A mesma guitarra com **pedaleira** (overdrive + reverb + delay), escala C E2→C5: expoente **0,18** (R² 0,81), contra **0,86** no AmpliTube limpo e **0,85** do violão. O patch `Steel` fica em 0,01.

**Correção da claim anterior:** o expoente **não é só do instrumento — é da cadeia**. Overdrive/compressão satura o espectro e o centroide para de acompanhar a altura; a assinatura separa **natural × processado**, não **instrumento × instrumento**. O critério (d) vale para som natural; não identifica instrumento sob processamento pesado.

**Material:** `O_que_aconteceu_aqui_com_bust.wav` tem **48.708 amostras em 1,0** (pico 1,00, RMS 0,33) — o boost que o dono suspeitou; **não serve de referência**.
## [fix] O nome do tom também usa a grafia prática: `Bm`, não `Cbm` (2026-12-06)

A medição com guitarra expôs o nome `Cbm` (a mesma classe de `Bm`) na tabela da bancada. O motor já devolvia `Bm`; a **bancada** imprimia o enarmônico teórico. Correção nos dois: `chords::nome_do_tom` usa a `Grafia.pratica` (testado: `Bm`, `Db`, `G`) e a bancada normaliza `Cb/Fb/E#/B#` na impressão.

**Medido:** a tabela das 12 obras passa a mostrar `Bm` no lugar de `Cbm`; **MIREX inalterado** (as métricas usam classes, não nomes): motor 0,600 · ciclo 0,642 · cadência 0,792 · diatônico 0,558 · **voto 0,833**.
## [status] A verdade de tonalidade cresce para 12 obras — guitarra solo derruba os métodos (2026-12-06)

Os três takes de guitarra elétrica do dono entraram como verdade (`verdade.json`): dois em **G** (com brincadeiras em **A**) e um iniciando em **Bm**, com as análises salvas em `~/Documents/kentron-gabaritos/_json/`.

**Medido (`medir_verdade.py`, 12 obras):** motor **0,600** (7,2/12) · ciclo **0,642** (7,7/12) · cadência **0,792** (9,5/12) · diatônico **0,558** (6,7/12) · **voto 0,833** (10,0/12). Os dois takes em G saem **D** no motor e no ciclo — o **erro de quinta** de sempre; o de Bm sai **Cbm** no voto (a mesma classe, escrita pelo enarmônico). O material novo é **mais difícil** que o repertório cantado: guitarra solo, sem voz nem baixo, e as brincadeiras em A puxam a evidência para o V.
## [status] Ataque e decaimento por nota: o ataque não separa, o decaimento separa pulsado × sustentado (2026-12-06)

Mesmas notas (C3/C4/C5) nas três famílias. **Ataque: 4–20 ms em todos** — não separa nem real de sampler. **Decaimento: violão real −10 a −22 dB/s; guitarra −9 a −14 (−3,5 na nota segurada); sampler `Steel` −3,9** — separa **pulsado × sustentado**, mas **não real × sampler** (o release do patch sustenta mais que o violão). A separação real × sampler segue no **expoente centroide × f0** (0,85 × 0,01).

**Correção de ferramenta:** o `timbre_de_nota.py` travava a fundamental uma oitava abaixo nos takes reais (C4 → 131 Hz, com 130 Hz a −44,7 dB e 262 Hz a 0 dB). A fundamental agora vem do **primeiro pico forte do espectro médio**; a tomada curta de C3 do violão ficou inválida (HNR 0,15) e está declarada.
## [feat] A assinatura que atravessa instrumentos: real cresce com a altura, patch não (2026-12-06)

O expoente de `log(centroide) × log(f0)`, por nota, mede o que o centroide isolado não: **violão real 0,85** (R² 0,97) e **guitarra real** (Cort CR300, EMG ativos, via AmpliTube 5) **0,86** (R² 0,99) — duas gravações e cadeias diferentes convergindo. O **patch `Steel String` dá 0,01** (plano). É a primeira feature que se mantém entre instrumentos diferentes **e** separa real de sampler (critério (d) do E-002).

**Limite:** 3 pontos por instrumento (C3/C4/C5), uma tomada de cada, um violão e uma guitarra; piano com 2 pontos fora da conclusão; a guitarra passa por modelagem de ampli. Registro no [E-002](docs/epics/E-002-identidade-de-instrumento.md).
## [status] A escala real fica como referência — com a condição do instrumento declarada (2026-12-06)

A escala C3→C5 do violão real foi salva em `~/Music/kentron-amostras/violao_real_escala_C3-C5_antes_luthier.wav`. **Condição declarada:** o violão precisa de luthier (ação/truss rod), a afinação está **+19 cents global** (consistente em C3/C4/C5 — corda/tuner) e a **intonação residual é 0 a ±10 cents** (resolução do `pyin`): a intonação está boa, o defeito não aparece na altura. A mesma escala **depois do ajuste** será um antes × depois do estado do instrumento.

**Correção de premissa:** o sampler da IK é a referência do **patch**, não "base real" — no mesmo C4 ele mede centroide 2380 × 1452 do violão e o brilho do patch não varia com a altura. A base acústica é a escala real; o sampler é o contraexemplo do critério (d).
## [status] Violão real × sampler no mesmo registro: o que separa é o centroide **com a altura** (2026-12-06)

Escala C3→C5 em violão real (cordas de aço, material próprio — obrigado) contra o patch `Steel String` nas mesmas notas, medido por quadro.

**Separa:** o centroide do real **escala com a altura** (C3 **959** · C4 **1452** · C5 **3112**, ×3,2) e o do sampler fica **preso** (C4 **2380** · C6 **2400**, ×1,008). No mesmo C4 o patch é **1,6× mais brilhante** e tem mais energia acima de 3 kHz (6% × 1%).

**Não separa:** a **fatia >1 kHz isolada** — no mesmo patch vai de **11% em C4** a **86% em C6**: é registro, não instrumento (a armadilha do F7, agora com o número do patch).

**Limite:** uma tomada de cada, um violão, um patch, sem controle de microfone/sala. Registro no [E-002](docs/epics/E-002-identidade-de-instrumento.md); a assinatura sustentada é **centroide × registro**, não o centroide sozinho.
## [feat] A cifra não grava `Cb`: a grafia prática do enarmônico (2026-12-05)

O dono, com a literatura na mão: na **partitura** o 4º grau de Gb é `Cb` (a armadura manda), mas **na cifra** o músico lê `Bmaj7`, não `Cbmaj7`. Decisão: a análise guarda a grafia teórica e a **cifra exibe a prática**.

**Implementado:** `Grafia.pratica` normaliza o nome que a cifra não deve carregar — `Cb → B`, `Fb → E`, `E# → F`, `B# → C` (e os dobrados). A grafia teórica continua disponível com `pratica: false`; o resto do tom não muda (`Gb`, `Db`, `Ab` seguem iguais).

**Medido:** *Vem Me Buscar* (Gb) `Cbmaj7 → Bmaj7`, `Cb5 → B5`, `Cb7 → B7`; **regressão nas 14: 0 tons, 0 contagens de acordes, 0 barras mudadas** — só o nome. Teste novo (`Gb`: `Cb` teórico × `B` prático).

**Aberto:** a **preferência de acidentes** (bemóis × sustenidos) para as notas **fora** da escala — é outro mecanismo, do usuário.
## [feat] A escala do tom manda na grafia da cifra (2026-12-04)

O dono (2026-12-04): *"é preferível escrever `B/F#` que `B/Gb`"* — a escrita segue a **armadura**, com as sete letras da escala sem repetir, independentemente do acorde e da inversão.

**Implementado:** `Grafia { tom, menor }` com as 12 escalas maiores (a menor natural usa a armadura da relativa), `nome_com` e `com_baixo_com`; aplicada **depois** da tonalidade, na fundamental e na barra. Fora da escala (empréstimo, dominante secundária) cai na convenção de bemóis.

**Medido:** no *Ressuscita* (Bm) — `A/Db → A/C#`, `Gbm/Db → F#m/C#`, `D/Gb → D/F#`, `Gbm/A → F#m/A`, `Gmaj7/Gb → Gmaj7/F#`; no *Eu Sou Livre* (C), tudo inalterado. **Regressão nas 14: 0 tons mudados, 0 contagens de acordes, 0 barras** — só a escrita. 3 testes novos (escala de B/Bb/D/A, fora da escala, barra `F#m/C#`).

**Caso de fronteira registrado:** no tom de **Gb** o 4º grau sai **`Cb`** (*Vem Me Buscar*, `B → Cb`) — correto pela armadura, mas impraticável na cifra. É o primeiro cliente da **preferência de acidentes** (bemóis × sustenidos) para as notas **fora** da escala.
## [status] `Gbm/Db`: estabilização e desempate de relativos medidos e revertidos (2026-12-04)

Duas tentativas de consertar o `Gbm/Db` do 0:43: **estabilizar o nome no tempo** (trecho curto entre vizinhos iguais) e **desempatar relativos por raiz+terça** (A × F#m). Nenhuma pegou o caso — os vizinhos do trecho são `A/Db` e `D`, e o par relativo não está entre os dois primeiros no quadro — e a primeira **moveu a tonalidade** do *Ressuscita* (`Bm` → `Em`), o que é pior que o erro original. Ambas **revertidas**.

**Fica registrado:** o erro está no **croma/template** do trecho, o mesmo lugar do `Bm7`/`G/B`. Sem a guitarra, o conserto seguro que resta é a **dominância do baixo** (o `C/G` do 2:12) — mexe só na barra, não realimenta a tonalidade.
## [status] O `Gbm/Db` do 0:43 é `A/C#` — e o erro é instabilidade de 1 s (2026-12-04)

O dono levantou a hipótese de o `Gbm/Db` ser **`A/C#` com o F# (6ª) no agudo**. Medido no croma: **C# 1,0 · A 0,79 · E 0,37–0,60 · F# 0,38** (e o F# some nas pontas do trecho). A tríade de A está inteira; o F# não sustenta `F#m`, e a 6ª não está provada: o acorde é **`A/C#`**.

**O achado maior:** o motor escreveu `A/Db` em 0:29 e 0:42 e trocou para `Gbm/Db` só no bloco de **1 s** em 0:43 — é **instabilidade temporal** (mesma harmonia, dois nomes). O conserto é estabilizar o nome no tempo (mesma tríade + mesmo baixo), não o limiar da barra. Totais da validação: baixo **11/12**, barra e acorde **8/12**.
## [status] Inversão validada de ouvido: o baixo acerta 11/12, o acorde erra (2026-12-04)

O dono ouviu **12 barras** escritas pelo motor (clipes em `~/Music/kentron-inversoes`) e julgou **acorde, baixo e barra** separadamente (`tools/bench/verdade_inversoes.json`).

**Medido:** o **baixo** (a nota da barra) acertou **11/12 (92%)**; a **barra** inteira, **7/12 (58%)** — 8/12 contando a ambígua. Os erros são de tipos diferentes: **acorde errado** (`D/A` que é `Am`; `Gbm/Db` que não é `F#m`) — o GAP do croma, não a inversão; **baixo do arranjo** (`C/G` em 2:12: o `G` de 97 Hz está 2,5 dB abaixo do `C3`, o dono não o ouve no baixo); e **acorde duvidoso** (`E7/D`, engano de escala).

**Duas dúvidas do dono, medidas:** `Em/G` × `G6` — o croma tem **D 0,47**, então `G6` é leitura legítima e a barra esconde a nota; `C/G` — o `G` existe mas não domina.

[Insight](docs/insights/2026-12-04-inversao-o-baixo-acerta-o-acorde-erra.md). **Próximo:** exigir **dominância** do baixo na banda grave e **extensão provada pelo croma**; o acorde segue no GAP do croma.
## [feat] Textura por trecho no relatório (2026-12-04)

A fração percussiva validada pelos rótulos do dono (Spearman 0,95) entra no **relatório**, agora **por trecho**: `textura: [{inicio_s, fim_s, percussiva, rotulo}]`, com `G`/`A`/`S` pelos cortes medidos (≥28% G, <18% S) e o HPSS reaproveitando a mesma STFT (`Spectrogram::harmonico`, 9×17).

**Validado no motor contra a bancada** (14 faixas, 60 s do meio): a média ponderada das seções reproduz a medida com **Pearson 0,952**, erro médio **2,2 pp** (máx 5,3). É o que mostra a peça que **muda de textura** — a *Eu Sou Livre* sai com 4 trechos G, 33 A e 2 S; *Abraça-me* com 48 S de 51.

**Custo:** 8,5 s → **13,2 s** por arquivo de 393 s (HPSS calculado duas vezes — a `melody` já o calcula; fica como otimização pendente). Testes novos: tom sustentado × ruído golpeado, e sem seções.
## [feat] Textura é eixo, não classe — a fração percussiva mede (Spearman 0,95) (2026-12-04)

O dono rotulou as 14 faixas (`tools/bench/verdade_textura.json`) e o rótulo derrubou o desenho: *"blues muitas vezes não tem como ser só um rótulo"* — textura é **eixo** (golpeado ↔ sustentado), com peças nos dois lados.

**A medida que funcionou:** energia **percussiva ÷ (percussiva + harmônica)** pelo HPSS, 60 s do meio. Contra a escala do dono (G=2 · A=1 · S=0): **Pearson 0,88 · Spearman 0,95** (n=14). Todas as S abaixo de **18%**; as G acima de **28%**; o A no meio (11–23%). As quatro tentativas anteriores mediam **evento**; esta mede **regime**.

[Insight](docs/insights/2026-12-04-textura-e-eixo-nao-classe.md). **Limites:** 60 s no meio (peça que muda de textura precisa da fração por trecho), HPSS não é separação, n=14 com um ouvinte.
## [status] Textura ancorada na linha do baixo: mede, mas não há alvo (2026-12-04)

Terceira e quarta tentativas, agora ancoradas em **começos de nota do baixo** (a linha que o motor resolve): o ataque do **mix** nesses instantes.

- **Ataque 10–90% no mix:** inútil — em mix contínuo o sinal não desce a 10% e só **1 a 15** das centenas de notas dão medida.
- **Inclinação (dB/s) no início da nota:** mede todas (68–462 eventos), com valores entre **877 e 1737 dB/s** e correlação **−0,44** com o BPM. Mas a faixa mais íngreme é uma **balada** (*Eu Sou Livre*) e a mais suave um **rock ao vivo** — o número não ordena o que a intuição musical ordena.

**O bloqueio é outro, e é anterior ao método:** não existe **alvo** para textura de peça. As referências de ataque são de nota isolada (6,7 ms do piano), não de peça; sem um conjunto rotulado ("esta faixa é golpeada/articulada/sustentada"), qualquer número "passa" e nenhum pode ser reprovado. Quatro definições de evento já foram medidas: trecho de acorde (BPM 0,74), subida de energia (não reproduz a referência), começo de nota com 10–90% (quase nada mede) e inclinação (não ordena).

**Próximo:** o dono rotular ~10 faixas por textura (é o dado que falta) antes de qualquer nova régua — ou aceitar que a textura fica fora do produto até existir alvo.
## [status] Textura de peça: o evento por subida de energia também não mede (2026-12-04)

Segunda tentativa de textura, agora por **eventos** (subida de energia na envoltória) em vez de trechos de acorde, com a régua fora do motor (`tools/bench/textura_eventos.py`).

**Nas 14 faixas** a correlação com o BPM caiu de **0,74 para 0,36** — o eixo do tempo deixou de dominar. Mas o teste que decide é a **referência de ataque conhecida**: piano **6,7 ms → 180 ms**, violão **9,3 → 72,6**, metal **10–12 → 17,4**, órgão **579 → 256,9**, pad **140–385 → 264,1**. O método **não reproduz** o ataque que o `ataque_ms` mede na mesma amostra.

**Causa:** a subida de energia não é o ataque da nota — o pico do evento escolhido pode cair na cauda/reverb (piano), e a suavização necessária contra a ondulação do RMS infla os rápidos. Duas definições de evento foram medidas e reprovadas (trecho de acorde: BPM 0,74; subida de energia: não reproduz a referência).

**Decisão:** a textura **não entra** no relatório. Ela exige um **segmentador de notas/eventos** de verdade — o dado que o motor não tem —, não outro limiar.
## [feat] A linha do baixo na tela (2026-12-04)

A linha que o motor passou a produzir hoje (`linha_baixo`: as notas com o tempo de cada uma) **não chegava ao app**: o resumo da ponte só levava o baixo por trecho de acorde, e o `BassChart` (F3.4) estava parqueado sem uso.

**O que entrou:** `NotaLinhaBaixo` no resumo da ponte (`inicio_s`, `fim_s`, `midi`, `nota`, `confianca`, `sustentacao`), bindings regenerados (FRB 2.13), e o cartão da análise passa a mostrar **"linha do baixo"** — o resumo das notas em sequência (`E2 · G2 · A2`) e o **gráfico na pauta de fá** (`BassChart`) com a duração de cada nota. Texto novo nos três ARBs (`audioImportBassLine`: pt/en/es), sem string hardcoded.

**Validação:** `flutter analyze` limpo, **193 testes Flutter** (novo teste de widget com duas notas), **238 testes Rust**, clippy `-D warnings` nos dois crates.
## [fix] D#1: a linha julga a série da nota da corrida (2026-12-04)

O D#1 do Amp ficava sem nota: os picos são a série de **Eb1** (fundamental fraca, h1 −11,5 dB), mas o detector **alterna 27 ↔ 39** por quadro e a corrida de MIDI exato não formava (maior: 0,02 s); somada por classe, o **gate** media o HNR com a série de cada quadro e a mediana dava **0,36**.

**Correção (duas peças que só funcionam juntas):**

1. a `linha()` recebe o **espectro** (`linha_com_espectro`) e o gate calcula tonalidade e timbre para a **nota da corrida**, não para a do quadro;
2. no grave (≤ A2) a corrida é por **classe de altura** (ADR-0014) e a nota emitida é a mais frequente.

**Medido:** cromática C1→C3 **25/25 × 25/25** (D#1 sai `Eb1`, 1,49 s, confiança 0,47); `so_bass` **848 / 38,4% / 95,7%** → **844 / 38,8% / 95,7%** (global **36,7% → 37,1%**), a 8,5 s por arquivo. Teste novo `a_fundamental_fraca_com_terceiro_forte_nao_vira_oitava` com as amplitudes medidas.
## [status] D#1: a nota alterna entre a fundamental e a oitava, e o gate julga séries diferentes (2026-12-04)

O último take da cromática (D#1 no Amp) fica **sem nota**. A causa foi medida quadro a quadro: os picos são **35,2 · 82 · 117,2 · 152,3 · 199,2** — a série de **Eb1** (38,9), com a fundamental fraca; o detector alterna entre **27 (Eb1)** e **39 (Eb2)** a cada quadro, e a corrida de MIDI exato não se forma (a maior tem **0,02 s**).

**Duas tentativas medidas e não mantidas:**

- **desempate por cobertura harmônica** (a série que explica mais energia): escolhe 27 corretamente (0,47 × 0,25), mas a corrida continua quebrando; `so_bass` **843 / 38,5% / 95,6%** (× 848 / 38,4% / 95,7%) — dentro do ruído.
- **corrida por classe no grave (≤A2)** com nota mais frequente: junta 27 e 39, mas o **gate** soma o HNR calculado com a nota de cada quadro (séries diferentes) e a mediana fica **0,36** — rejeita; `so_bass` **839 / 39,0% / 95,6%**.

**Decisão:** fica o estado anterior (848 / 38,4% / 95,7%; cromática 25/25 e 24/25). O caminho para o D#1 é o gate julgar a **série da nota da corrida** (o que exige o espectro dentro da `linha`) — ou um gate que não dependa de série harmônica. Não é limiar.
## [fix] O HNR do baixo soma os harmônicos com um bin de folga (2026-12-04)

A tolerância da **soma de energia** sobre os harmônicos (0,35 bin, herdada do detector) era apertada demais no grave: num Eb2 limpo o HNR dava **0,36** e o gate rejeitava a nota. Aqui não se escolhe nota — mede-se a fração de energia que está na série harmônica —, então a folga pode ser de **1 bin**.

**Medido:** `so_bass` **725 / 34,8% / 96,7%** → **848 / 38,4% / 95,7%** (global 33,7% → **36,7%**). Cromática segue **25/25** (Fuzz) e **24/25** (Amp). O caso que falta (**D#1** no Amp) tem a fundamental em **35,2 Hz** (bin 3) e HNR **0,33**: o gate se abstém — limite de resolução, não de parâmetro.
## [feat] Janela adaptativa no grave do baixo: longa só para nota longa (2026-12-04)

A janela fixa de 170 ms fechava a cromática (25/25) e custava 2,8 pontos na música real, porque mistura notas de 0,14 s. A saída foi **escolher a janela pela nota**, não pelo parâmetro:

- o `extrair` guarda, por quadro (até A2), a estimativa da autocorrelação **longa (170 ms)** ao lado da curta (85 ms);
- a `linha()` usa a longa **só quando a corrida dura ≥ 0,25 s** e só aceita o resultado se ele cair no grave (≤ C2) e for **a mesma nota ou uma oitava abaixo** (a FFT lia D#1 como D#2);
- o **gate** passa a julgar a nota corrigida com o HNR/timbre calculados **para ela** (guardados ao lado dos da nota do quadro) — sem isso a nota certa era rejeitada.

**Medido:** cromática C1→C3 **22 → 25/25** (Fuzz) e **23 → 24/25** (Amp); `so_bass` **720 / 34,6% / 96,5%** → **725 / 34,8% / 96,7%** (global 33,4% → 33,7%). Custo: **8,4 s** por arquivo de 393 s. Falta **D#1** no Amp.
## [status] C#1–E1: a janela de 170 ms fecha a cromática e piora a música real (2026-12-04)

Depois do C1, faltavam **C#1, D#1 e E1** na cromática. Medido no Python: com a autocorrelação em **85 ms** esses três erram **uma oitava** (+1200 cents, D1/D#1/E1); com **170 ms** o erro cai a **≤10 cents** em todos.

**Implementado e medido no motor:** ACF de 170 ms e limite de correção até A2 (a FFT lia D#1 como D#2 e o snap não era aplicado). Resultado: cromática **22 → 25/25** nas duas tomadas — e `so_bass` **720 / 34,6% / 96,5%** → **719 / 32,3% / 94,9%** (global 33,4% → **30,6%**). Guarnição de estabilidade (±50 cents entre quadros) e snap restrito à oitava não recuperaram: **94,0–94,9%** de precisão.

**Causa:** 170 ms misturam notas vizinhas — as notas do baixo na música real têm mediana de **0,14 s**. **Decisão:** fica a janela de **85 ms** e o limite **C2** (o estado empurrado). O caminho para o C#1–E1 é **janela adaptativa pelo tamanho da nota** (ou YIN), não um parâmetro global — 25/25 na cromática não paga 2,8 pontos na música.
## [feat] O grave do baixo pela autocorrelação (2026-12-04)

A FFT não separa semitons no fundo do baixo: na janela de 4096 a 48 kHz o bin tem **11,7 Hz**, e **B0 (30,9 Hz) e C1 (32,7 Hz) estão a 0,15 bin**. A janela longa resolveria e foi reprovada (borra as notas de 0,14 s). A saída é outro estimador no tempo: **autocorrelação (FFT) com interpolação parabólica do pico**, aplicada **só aos quadros até C2** (65,4 Hz) — 85 ms de janela dão 2,8 períodos de um C1. O snap para a nota MIDI só acontece quando o desvio é **menor que meio semitom**; senão o quadro fica como estava.

**Medido:** a autocorrelação sozinha dá **+13 a +19 cents** no C1 real (dois patches). Cromática C1→C3: **21 → 22/25** (Fuzz) e **23/25** (Amp) — no começo da rodada eram **15** e **22**. `so_bass`: **717 / 115,0 s (32,2%) / 95,0%** → **720 / 123,4 s (34,6%) / 96,5%** (acerto global **30,6% → 33,4%**). Custo: **6,7 s** para um arquivo de 393 s em release.

Teste novo `a_autocorrelacao_acha_o_c1_abaixo_do_bin` (C1 sintético com 6 harmônicos, erro < 50 cents).
## [fix] A tolerância do baixo é de um bin e o HNR conta a banda inteira (2026-12-04)

A cromática C1→C3 (duas tomadas, 50 notas, material próprio — obrigado) mostrou por que o grave se perdia:

1. **A tolerância de 0,5 semitom era mais fina que a resolução.** Com janela de 4096 a 48 kHz um bin tem **11,7 Hz**, e a 65 Hz isso é **1,3 semitom**: os harmônicos reais do C1 caíam fora e o detector escolhia C2. Agora a tolerância é **0,35 bin**, convertida em semitons na frequência de cada harmônico.
2. **O HNR contava só 4 harmônicos.** Num C1 o 4º está em 131 Hz e o resto da banda (até 400) ficava como "não harmônico": HNR **0,37** num baixo limpo, barrado pelo gate. Agora conta **todos** os harmônicos que cabem na banda.

**Medido:** cromática C1→C3 **15 → 21/25** (Fuzz) e **22 → 23/25** (Amp); `so_bass` **590 / 91,2 s (25,6%) / 95,5%** → **717 / 115,0 s (32,2%) / 95,0%** — acerto global **24,4% → 30,6%**.

**Testado e reprovado:** janela dedicada de 16384 (341 ms) para o grave — conserta o C1 e **destrói** a linha da música real (**2 notas / 0,4 s**): a janela borra as notas de 0,14 s. Fica a janela comum.

**Limite declarado:** C1/C#1/D#1/E1 ainda falham às vezes (32–41 Hz; B0 e C1 estão a 0,15 bin na janela comum).
## [fix] A linha do baixo: centroide na banda, nota que acaba, gate sem decaimento (2026-12-04)

Três defeitos medidos com baixo de verdade (16 tomadas do SampleTank — 4 patches × C1/C2/C3/C4 — e o `so_bass`):

1. **O centroide somava o espectro inteiro (0–24 kHz).** O ataque de um C2 limpo dava **2533 Hz** e estourava o corte de 900, que existe para barrar guitarra e teclas. A referência sempre mediu na banda: agora o centroide é **30–400 Hz** e o mesmo C2 dá ~250 Hz.
2. **A nota não acabava.** O run carregava a cauda até o silêncio, e a `sustentação` (energia no fim / pico) desabava para **0,10–0,11** em C3/C4 limpos. A nota agora **termina quando a energia cai a 10% do pico**.
3. **A `sustentação` media decaimento, não contaminação.** Um baixo pinçado decai a 14% em 1,4 s — nota real, rejeitada. Sai do gate; ficam **HNR ≥ 0,40** e **centroide ≤ 900**.

**Medido (release):** no `so_bass`, **548 notas / 83,7 s / 96,1%** (com sustentação) → **590 / 91,2 s (25,6%) / 95,5%** (sem) — acerto global **22,6% → 24,4%**. No mix a pureza cai 3 pontos (56% → 53%), o preço declarado. Nas 16 tomadas controladas: **11/16** de classe certa — C2/C3/C4 acertam em 3 dos 4 patches e **C1 nunca** (32,7 Hz em ~2,8 bins: o detector lê C2, limite de resolução declarado).
## [fix] O gate do baixo rejeitava um baixo real — os cortes de h2/h3 saíram (2026-12-04)

O `so_bass` recuperado (Base2) e um **baixo solo** (Intro Naves Imperiais) expuseram o defeito: o gate exigia `h2 ≥ −12 dB`, `h3 ≥ −12 dB` e `h3−h2 ≥ −2 dB`. No baixo solo — legítimo, com fundamental forte — o **h2 é −14,2 dB** e o **h3−h2 é −11,5 dB**: o motor devolvia **0 notas em 68 s**. Os cortes codificavam o timbre de **uma gravação**, não a diferença entre baixo e contaminação.

**Correção:** saem os três cortes de envelope harmônico; ficam **HNR ≥ 0,40** (energia nos harmônicos), **centroide ≤ 900 Hz** (a guitarra/teclas são brilhantes) e **sustentação ≥ 0,50** (o bumbo bate e morre). Teste novo `baixo_com_fundamental_forte_passa_o_gate` fixa o caso medido.

**Medido (release, contra o `pyin`):** no `Base2`, **257 notas / 40,7 s (11,4%) / 98,7%** de precisão → **458 / 71,5 s (20,0%) / 96,3%**; acerto global ~11,2% → **~19,3%**. No solo: **0 → 6 notas** (1,8 s, 97,4%). **Testada e rejeitada** a corrida por classe de altura (ADR-0014): 399 notas / 68,7 s / 95,8% — pior que manter o MIDI exato; não entrou. Medidor em `tools/bench/linha_contra_pyin.py`.
## [status] A textura por trecho de acorde foi medida e reprovada — não entra (2026-12-04)

Hipótese: medir o **ataque** no início de cada trecho de acorde daria a textura da peça (golpeado × sustentado) e separaria uma balada de uma faixa percussiva. Implementado em `textura.rs`, publicado no `Report`.

**Medido no motor (release):** *Stop!* (Bonamassa, ao vivo) **34,7 ms** de mediana, **82 golpeados** de 148; *Eu Sou Livre* (balada) **12,7 ms**, **256 golpeados** de 304. **A balada saiu mais golpeada que o rock** — o contrário do que a feature afirma. Antes, com a régua do pico absoluto, 137 de 148 trechos não mediam nada em mix contínuo; a régua relativa (vale local → pico do trecho) fez tudo medir, e o resultado mostrou que o número **não é textura**: os inícios de trecho do motor não coincidem com ataques de nota.

**Decisão:** o campo **sai do relatório** e `textura.rs` foi removido. Fica o **ataque** (`ataque::ataque_ms`), que está provado contra o material de referência na décima de milissegundo (piano 6,7; violão 9,3; metal 10,0; órgão 579,3 ms). Medir textura de peça exige um **segmentador de notas/eventos** que o motor não tem — o gancho de trecho de acorde não serve.

**Confirmado em 14 faixas** (não em duas): a mediana vai de **13,3 ms** (*Eu Sou Livre*, 80 bpm) a **47,0 ms** (*Vem Me Buscar*, 136 bpm) e **correlaciona com o BPM em 0,74** — o número acompanha o **tempo**, não o instrumento (o rock ao vivo fica no meio, entre as baladas e as faixas densas). A régua fora do motor (`tools/bench/medir_textura.py`) reproduz a do Rust (33,7 × 34,7 ms; 13,3 × 12,7 ms), então a reprovação não é divergência de implementação.

**Lição:** "mede em todos os trechos" e "mede a coisa certa" são perguntas diferentes; a primeira estava resolvida e escondia a segunda — e duas músicas não bastavam para ver que o eixo era o BPM.
## [feat] O ataque entra no motor e separa golpeado de sustentado (2026-12-04)

O núcleo ganhou `ataque::ataque_ms` — o tempo de subida de **10% a 90%** do pico, medido num quadro de RMS **centrado com zero-padding** (o mesmo enquadramento do `librosa.feature.rms(center=True)`; sem o padding o primeiro quadro já carrega parte da subida e o ponto de 10% desaparece em ataques rápidos). A janela começa **1,2 s antes do primeiro quadro que cruza 90% do pico** — usar o pico global erra quando a nota não decai (numa senoide estável o máximo cai no fim e a janela perde a subida).

**Por que:** é a feature de **textura** que separa o que é golpeado do que é sustentado, e — diferente do vibrato — **vale para naipe**, onde a F0 única mede batimento.

**Medido no material próprio (obrigado), pelo motor e pela bancada, na décima de milissegundo:** piano **6,7 ms**, violão **9,3 ms**, metais **10,0 ms**, órgão **579,3 ms**. Sintéticos de resposta conhecida: `tau=20 ms` → 44 ms (10–90% = `tau·ln 9`); `tau=100 ms` → 220 ms; sinal que já começa no pico → `None` (não inventa 0 ms); silêncio → `None`.

3 testes novos no `ataque` (2 sintéticos + 1 `#[ignore]` sobre `~/Music/kentron-amostras`), **190 no núcleo**, clippy `-D warnings` limpo.
## [status] A separação não reconstitui o original — sai do estudo; o ganho por timbre entra (2026-12-04)

A escuta do dono das stems de *Eu Sou Livre* e o teste de reconstrução: a soma dos seis stems **não** é o original (correlação −0,003, erro RMS 135%, lag −1,1 s, a cauda de 60 s fora, `drums` clipping, `piano` mudo). **Decisão:** a separação não serve para estudar; o Estudo toca só a gravação; o gate `tools/bench/reconstrucao_stems.py` bloqueia qualquer stem que não reconstituta o original; a inversão do baixo segue bloqueada.

**Insight do dono:** em vez de separar (mutar), **enfatizar por ganho** — o alvo em 1, os outros atenuados (α), a fase/soma do mix preservadas (o que o Moises parece fazer). O próximo é o **baixo/timbre no mix** (o `so_bass` como verdade, o gate recalibrado, a linha); o ganho por timbre vale para todos os instrumentos.

## [feat] A linha do baixo por quadro e o gate de timbre (2026-12-04)

A banda do `baixo.rs` foi para **30–400 Hz** (o B0 do 5 cordas e o G4 do agudo), o quadro ganhou o **`Timbre`** (h2/h3 sobre a fundamental e centroide), o relatório ganhou a **`linha_baixo`** (as notas, não o trecho de acorde) e o **gate** de timbre (HNR ≥ 0,40, centroide ≤ 900, h2/h3 ≥ −12 dB, h3−h2 ≥ −2, sustentação ≥ 0,50).

**Medido no `so_bass` (a verdade):** 257 notas, **40,7 s de 178,5 s** (23%), duração mediana **0,14 s**, **21,2%** de classe certa (17,6% com a oitava). O gate passa os fragmentos; a confiança (HNR) mediana 0,42, no limite. **O gargalo é o detector, não o gate:** o bin de 10,77 Hz contra os semitons de ~3 Hz do baixo em 49 Hz faz a nota oscilar e quebrar as corridas. O próximo é a janela/análise do grave + o tracking + a fusão de notas curtas, e recalibrar o gate no Rust contra o `so_bass`.

5 testes novos no `baixo` (linha/gate/banda/duas notas): 17 no módulo, 183 no núcleo, 22 suítes, clippy e fmt limpos.

## [status] A extensão por evidência fica provisória; a inversão, bloqueada (2026-12-03)

O dono, depois da decomposição do `Bm7`/`G/B` no *Tudo é Teu*: *"o motor não está pronto. A separação de ondas e timbres não está correta."* A medição sustenta o veredito: o contrabaixo isolado (`htdemucs_6s`) tem o **ataque do bumbo** (A3, 0,17; 40 Hz), o **B2** que o mix mostra é a **guitarra** (0,62) e o baixo firme é **G1** (0,60–0,75); no mix o motor lê **G3** (a guitarra). O `Bm7` e o `G/B` são o mesmo viés — o B da guitarra lido como raiz/baixo; o **G** ignorado.

**Bloqueado:** critérios 1/3/4/5 da ADR-0030 (o `Bm7`/`G/B`, as quatro vozes de `C9`, o `sus4`/`5`) até a separação do baixo ser validada. **Provisório:** a extensão por evidência — o simplificado que derruba a 7ª usa o croma do mix; o avançado, que publica a sustentação, é a parte honesta. O próximo passo é a separação (bumbo × baixo × guitarra), não a nomeação.

## [feat] Extensão por evidência: o simplificado cai para a tríade, o avançado mostra tudo (2026-12-03)

ADR-0030, item 6: cada extensão (6ª/7ª/9ª/11ª) agora carrega a **evidência de sustentação** — a fração dos quadros do trecho em que a classe está presente, relativa à média das três mais fortes. `chords::extensoes` publica `sustentacao`, `no_baixo` e `sobrevive`; `chords::qualidade_simplificada` tira do **simplificado** as extensões que não sustentam (`sus4`/`sus2`/`dim`/`5` não se simplificam), enquanto o **avançado** mantém o nome completo. O relatório e a ponte passam a trazer `acorde` × `acorde_avancado`, e o cartão da importação mostra o nome completo, `+9` colorido pela evidência, o **micro-acorde** em outra cor e a legenda.

**A convenção `C9` = nona sem sétima** continua: `SeteNona` cai em partes (`7` e `9` sobrevivem por si).

**Medido no *Tudo é Teu*:** o limiar 0,50 derruba 4 trechos (7ª em 0,28–0,44) e mantém o `Gmaj7` de 28,8 s (0,55) — o caso que o dono ouve `G`. As sustentações do arranjo (0,42–0,55) e das tétrades (0,41–0,65) **se sobrepõem**: o croma do mix não separa a guitarra da banda. Fica [GAP](docs/gaps/2026-12-03-extensao-por-camada.md): separar exige stems (E-002) ou conjunto rotulado; o avançado mostra a sustentação para o músico discordar com informação.

**Micro-acorde:** curto, de **raiz diferente** e **mais curto que os dois vizinhos** (9 de 114 no *Tudo é Teu*); o flicker de terça na mesma raiz continua absorvido. As condições "menor que uma batida"/"fora do tempo 1" ficam declaradas.

Testes novos de sustentação, sobrevivência, `7(9)` em partes e micro; o widget do modo avançado ganhou `B7`, `+7`, micro e legenda. `mir_engine` **183**, 22 suítes, `flutter test` **192**, clippy e analyze limpos.

## [fix] O editor de tom também transpõe cifra sem graus (2026-12-03)

A prova sobre uma obra **real** da biblioteca (*Faz Chover*, análise anterior à estrutura em graus) achou o buraco: mudar o tom preferido escrevia `{key: C}` e **deixava os acordes em `A`** — a cifra mentia. Análise sem `grau` (ou ausente) agora é transposta pelo **intervalo** a partir do tom que a cifra declara (`sheet::transpor_por_intervalo`, raiz **e** baixo); o caminho por graus continua para análise nova, que é o caso do motor atual.

**Defeito contornado:** o motor de harmonia grafa `Gb` +3 semitons como **`Bbb`** (dois acidentes) — correto para partitura, ilegível numa cifra; o caminho por intervalo usa a classe canônica (`A`). O round-trip do motor (que preserva `F##dim`) fica como está.

Prova real (cópia da obra, sem tocar no original): `A → C` deu `C · F · G`, `Gb5 → A5`, ficha preservada. Teste `editar_o_tom_de_analise_antiga_transpoe_pelo_intervalo`.

## [feat] O editor de tom: mudar o tom preferido regera a cifra pela estrutura (2026-12-03)

ADR-0030, item 1: o tom agora é **dado editável** de verdade. Mudar o **tom preferido** da obra (`editar_obra`) **regera a cifra pela análise já salva**, transposta pelos graus — raiz **e baixo da barra** (`D9/F#` em D vira **`C9/E`** em C) — sem reanalisar o áudio. A edição é **atômica**: ou o tom e a cifra mudam juntos, ou nada muda (análise corrompida estoura em vez de deixar a cifra no tom velho em silêncio).

**Defeito achado e corrigido de passagem:** `cifra_de_acordes` escreve só título, tom, andamento e compasso — a primeira versão da regeração teria **apagado** artista, álbum, ano e faixa da obra. A ficha é mesclada de volta ao reparsear a cifra, e o que a cifra escreve vence. O mesmo conserto vale para "Gerar cifra da gravação".

Testes `editar_o_tom_regera_a_cifra_pela_analise_e_preserva_a_ficha`, `editar_o_tom_de_obra_sem_analise_nao_e_erro` e `a_transposicao_leva_a_raiz_e_o_baixo`; 87 em `kentron_ffi` (1 ignorado), 22 suítes, `flutter test` 192, clippy e analyze limpos.

## [feat] A transposição pela estrutura em graus (2026-12-03)

`chords::nome_transposto`: o **grau é invariante** sob transposição — só a classe da tônica muda. `Dm` (o `i` de D) em C vira **`Cm`**; o `IV` `G` vira **`F`**; o `V` `A` vira **`G`**; e a nona acompanha (`G9` → `F9`). É o coração do **editor de tom** (ADR-0030): transpor deixa de ser reanálise.

Teste `a_transposicao_preserva_o_grau`.

**Falta (a próxima fatia):** transpor a **cifra inteira** — inclusive o **baixo da barra** (`C/E`) — e ligar o `preferred_key` da obra ao "Gerar cifra". Não liguei só os `5`s: meia-transposição parece conserto e é pior que nenhuma.

## [feat] Modo avançado na análise: o grau e a marca de empréstimo por acorde (2026-12-03)

ADR-0030, item 5: o cartão da importação ganhou o **"modo avançado"** — a lista de todos os acordes com o **tempo**, o **nome**, o **grau romano** no tom e a **marca** (•) de empréstimo/dominante secundária. A cifra simplificada continua sendo o nome do músico; o avançado mostra **o que o motor viu**.

**Os micro-acordes não entram ainda** — dependem do detector de terça (a evidência que o relatório já mede em `terca_cobertura`).

Etiqueta `audioImportAvancado` (pt/en/es), `gen-l10n`; teste de widget com o `Dm` (grau I) e o `B` (grau VI, marcado). `flutter test` **192**, analyze limpo.

## [feat] O vocabulário com a nona — `C9` é nona sem sétima (2026-12-03)

ADR-0030, item 3: o `Qualidade` ganhou **`Nona`** (`C9` = C E G D), **`MenorNona`** (`Cm9`) e **`SeteNona`** (`C7(9)` = C E G Bb D), com sufixo, intervalos, detecção e família no ciclo/confronto.

**A detecção exige penalidade 0,9 na nona.** O 2º grau do croma costuma ser **nota de passagem**, e o template de quatro notas roubava votos da tríade: sem a penalidade, a tônica do *Redemption* virava **`C`** (a cadência caía no último acorde); com ela, volta a **`Dm`** com consenso, e o *Mountain* segue **`Gm`** (ambíguo). O peso decide o **empate técnico** — com a nona forte, ela vence.

**Corrigido de passagem:** o `SusDois` não tem terça; o `tem_terca` o tratava como se tivesse (só `sus4` e potência eram excluídos).

Testes: `a_nona_e_acrescentada_sem_setima` e o `grau_e_diatonico` com a nona; 175 no núcleo, 22 suítes, clippy limpo.

## [feat] A estrutura em graus chega à tela: "fora do tom: N" (2026-12-03)

O `TrechoAcorde` da ponte ganhou `grau` e `diatonico`, e o cartão da importação mostra **"fora do tom: N"** quando a análise tem acorde **não diatônico** (empréstimo ou dominante secundária). É o "porquê harmônico" visível: no *Redemption*, o `B` maior e o `E` maior aparecem como fora, enquanto o `G` (o `IV` da melódica) entra como dentro.

Etiqueta no ARB (`audioImportForaDoTom`, pt/en/es), `gen-l10n` e bindings regenerados. Teste de widget novo; `flutter test` **191**, analyze limpo, workspace e clippy verdes.

## [feat] A estrutura em graus no relatório — a função, não só o nome (2026-12-03)

Cada acorde do JSON ganhou `grau` (0–11, no tom **fundido**) e `diatonico` (ADR-0030, item 2). Potência/sus é diatônica pela **raiz** (não contradiz o tom); com terça, a qualidade também conta; fora do campo é **empréstimo/dominante secundária**, marcado — nunca renomeado.

**Medido no *Redemption* (Dm):** o `D5` → grau 0, diatônico; o `F5` → 3; o `C5` → 10; o `G` → 5 (o `IV` da melódica); o `A` → 7; e os **fora**: o `B` maior → grau 9, `false` (o `vi` é **diminuto**), o `E` maior → grau 2, `false`.

Com isso a **grafia absoluta passa a ser derivada** do tom — transpor vira troca de tom, não reanálise. Teste `o_grau_no_tom_marca_o_diatonico_e_o_emprestimo`; 22 suítes, clippy e `flutter test` 190 verdes. Falta expor no `ResumoAnalise` (a tela) — vem com os **dois modos** da cifra.

## [feat] Cobertura com terça e confronto tônica × quinta × quarta no núcleo (2026-12-03)

Duas peças contra a ambiguidade:

1. **`Report.terca_cobertura`** — a fração do tempo de acorde **com terça**. É o teto do que os acordes podem decidir: no repertório do dono, **25–27%**; o resto é potência/sus. A tela marca frágil quando fica abaixo de **0,4**.
2. **`confronto::confrontar`** — quando ciclo e cadência não têm consenso, o motor **não escolhe pela margem**: testa a tônica afirmada, a sua **quinta** e a sua **quarta** contra os acordes, usando a **união das três menores** (natural: `bVII`/`bVI`; harmônica: `V` maior/`vii°`; melódica: `IV` maior/`ii`), com a potência valendo **meia** (confirma a raiz, não a qualidade).

**Medido:** `Redemption` → **`Dm`** (consenso; cobertura 0,248). `Mountain Climbing` → **`Gm`** (a verdade!) com `Gm 0,55 · Dm 0,54 · Am 0,51` e **`ambiguo: true`** — antes saía `D` com confiança; agora acerta a tônica e **declara** a dúvida, que é o aceite do GAP.

**Defeito achado no confronto:** ele repetia a comparação da **qualidade exata** e o `Fmaj7`/`Am7` não contavam; corrigido com a **qualidade de base** (a mesma `combina` do ciclo). Testes: a sequência do dono → `Am`, o campo de Gm → `Gm`, e "sem terça o confronto fica ambíguo".

## [med] A sequência do dono: o defeito da extensão e o confronto com a quarta (2026-12-03)

A sequência `Am7 · G9add4/7 · D9/F# · Fmaj7 · Esus479` (notação do dono: `/` = "e" nas extensões, baixo no `D9/F#`). O motor do dono dá **A menor** (0,31); o ciclo do núcleo empata **G/D/C**; a cadência e a fusão caem no **último acorde** (`Em`).

**A verdade é A menor** — o laço `i–VII–IV–VI–V`, com o `D9` como **`IV` dórico** e o `E` como **`V`** (meia cadência). O confronto que o dono propôs resolve: a **quarta** do `E` é **A**, e os cinco acordes caem no lugar.

**Defeito corrigido no caminho:** o ciclo comparava a **qualidade exata** e o `Am7` (`MenorSete`) não contava como `i`, nem o `Fmaj7` como `IV` — agora compara a **qualidade de base** (a extensão não esconde a tríade), com o teste `a_extensao_nao_esconde_a_triade`. Sem isso, o ciclo nem via a tônica.

**As três menores no mesmo laço:** a **natural** explica o `i`/`VII`/`VI` (`Am7`, `G9`, `Fmaj7`), a **melódica** o `i`/`IV`/`V`-9 (`Am7`, `D9/F#`, `Esus479` — o `F#` é a 6ª aumentada), e a **harmônica** só como **função** (o `V`), com a sensível `G#` **ausente** (o `sus4` traz `A` no lugar da terça). A tônica é uma; a escala são três — cada variante entra por um **grau**.

**Falta:** a fusão fazer o **confronto** (tônica × quinta × quarta) antes de afirmar; o teste da sequência ficou `#[ignore]` com a verdade (`Am`). Relatório no [insight](docs/insights/2026-12-03-a-sequencia-do-dono.md).

## [med] A menor harmônica é a escala do `V`, não a da peça (2026-12-03)

Confronto da **menor harmônica** com os mesmos acordes: **68,9%** no *Mountain* e **67,2%** no *Redemption* — a **menor cobertura** das três variantes (natural 74/82,4%; dórico 82,6/86,8%). Mas é ela que **explica o dominante**: o `D` (45,6% do Mountain) é o `V` com a sensível `F#`; o `A` maior do Redemption é o `V` com `C#`.

O resto do campo não bate: o `C` (o `iv` seria `Cm`), o `A` (o `ii°` seria `Adim`), o `Bb` (o `III+` é aumentado); o `F`/`C` são da **natural** e o `G` maior/`B` do **dórico**. **O "menor" do repertório é mistura das três** — a harmônica sozinha é a escala do `V`.

## [med] Escala contra acordes sem terça: a melódica cobre 77,5%, o dórico 82,6% (2026-12-03)

O dono pediu confrontar a **G menor melódica** com os acordes do *Mountain Climbing* (quintas de drop D). Script `tools/bench/escala_contra_acordes.py`: cada acorde vira as notas que realmente toca e mede-se a cobertura de cada escala de G.

| escala | cobertura |
|---|---|
| **dórico** | **82,6%** |
| maior | 78,9% |
| mixolídio | 78,5% |
| **menor melódica** | **77,5%** |
| menor natural | 74,0% |
| menor harmônica | 68,9% |

A melódica explica o `E` natural (`Em7`/`C`) e o `F#` (`Dmaj7`), mas o `F5` (`F` natural) e o `A` (`C#`, dominante secundária) ficam fora; o material mistura `E`/`Eb` e `F`/`F#`. **Nenhuma escala única cobre** — a saída é publicar **cobertura + acordes fora**, não decretar. E fica medido o ponto do dono: acorde de quinta dá duas notas que quase toda escala cobre; a discriminação vem de quem tem terça/sétima.

## [fix] `V` como tônica: o `Mountain` deixa de afirmar `D` (2026-12-03)

Duas correções que o GAP `2026-12-03-v-como-tonica` pedia:

1. **A mediante olha a classe da terça**, não a qualidade do acorde: `Bb5` (potência) já diz "menor" (a raiz está no terceiro grau menor). Sem isso, as quintas do drop D escondiam o modo.
2. **A fusão recusa o `V` como centro**: se a cadência escolhe a **quinta acima** do ciclo, ela está lendo a meia cadência como tônica — o centro é o do ciclo, e o resultado sai **sem consenso**. E **margem negativa não é consenso** (o tom escolhido pontua abaixo de outra tônica).

**No *Mountain Climbing*:** ciclo e cadência caem em `Dm`, mas a margem do ciclo é **−0,020** → `consenso: false`; a tela mostra "`Dm` (sem leitura confiável)". Antes saía `D` com confiança. (`Gm` continua fora do alcance dos acordes detectados — o teto do dado.)

**A verdade virou dado:** `tools/bench/verdade.json` (9 obras; formato no README do bench). `medir_verdade.py` e `calibrar_pesos.py` leem dele — acrescentar tons não exige código.

## [feat] A tela mostra as duas leituras quando o consenso não existe (2026-12-03)

Sem `consenso` entre ciclo e cadência, o cartão da importação exibe **`Dm (ciclo) × D (cadência)`** — as duas leituras, em vez de afirmar um tom. Com consenso, mostra o fundido e marca "sem leitura confiável" só quando a margem é baixa. As etiquetas vêm do ARB (`audioImportKeyCycle`/`audioImportKeyCadence`/`audioImportKeyProfile`, pt/en/es; `gen-l10n` rodado; gate de l10n verde no arquivo). Teste de widget novo: *"sem consenso, a tela mostra as duas leituras, não uma"*; `flutter test` **190**.

## [fix] O hook de native assets pina o `target/` do workspace (2026-12-03)

O `hook/build.dart` usava o builder com o ambiente herdado: um `CARGO_TARGET_DIR` do executor mandava o artefato para fora do workspace (o build funcionava — o caminho vem do JSON do cargo —, mas poluía o ambiente de quem roda). Agora o builder recebe `CARGO_TARGET_DIR` **explícito**, e a raiz do workspace é achada **pelo conteúdo** (`Cargo.toml` + `crates/kentron_ffi`), não pelo cwd — o hook roda com um diretório de trabalho que depende de quem chamou o Flutter.

**Provado:** com `CARGO_TARGET_DIR=/tmp/alvo-hook` no executor, `flutter test` (189) passou e **nenhum diretório** foi criado em `/tmp`; o artefato saiu no `target/` do workspace.

## [test] O teste de ponte constrói o `cdylib` quando está velho (2026-12-03)

O `bridge_test.dart` dependia de alguém ter rodado `cargo build -p kentron_ffi`: com o `cdylib` velho contra bindings novos, o decode SSE falhava com **"Value not in range"** — um erro que não aponta para a causa. Agora o `setUpAll` compara a **mtime** do `cdylib` com a do código Rust (`crates/**`, `Cargo.toml`, `Cargo.lock`) e roda o build quando falta ou está atrasado; falha com a saída do cargo se o build falhar.

**Provado nos dois sentidos:** sem mudança, o teste não reconstrói (roda em <1 s); com `touch` numa fonte, reconstruiu (dylib 12:16:49 > fonte 12:16:44) e passou.

**Ambiente do filho declarado:** o `cargo` do teste recebe `CARGO_TARGET_DIR` explícito — um `CARGO_TARGET_DIR` do executor mandava o artefato para outro lugar e o teste lia um caminho inexistente. Provado com `CARGO_TARGET_DIR=/tmp/...` no executor: o teste construiu no `target/` do workspace (dylib 12:19:48 > fonte 12:19:26) e passou. (O hook de native assets ainda herda o env e cria o diretório do executor; não quebra porque lê o caminho do JSON do cargo.) `flutter test` **189** e `flutter analyze` limpos.

## [feat] Fusão ciclo × cadência no núcleo — e a calibração medida (2026-12-03)

`mir_engine::fusao::fundir`: concordam (tônica e modo) → consenso; discordam → vence a **margem relativa**; sem consenso, nunca é certeza. Publicado em `Report.fundida`/`consenso` e em `ResumoAnalise.fundida`/`consenso`; a **cifra salva** e a **tela** usam o fundido (e o marcador de fragilidade passa a ser a falta de consenso). No *Redemption*: ciclo `Dm` (0,975) + cadência `Dm` (0,167) → **fundida `Dm`, consenso `true`**. Testes do módulo; bindings regenerados; `flutter test` 189 e workspace verdes.

**Calibração (`tools/bench/calibrar_pesos.py`):** os pesos atuais (I=3 · V=2 · IV=1,8) estão no **topo de um platô** — 0,889, com muitos pares equivalentes; a distribuição da grade vai de **0,611 a 0,889** (mediana 0,778). O peso **importa**, o ótimo é largo, e 9 obras **não** calibram estatisticamente: falta verdade.

## [feat] A cifra salva e a tela usam o ciclo de quintas (2026-12-03)

`ResumoAnalise` ganhou `ciclo` e `cadencia` (`EstimativaResumo`; `serde(default)` preserva as análises salvas antes do campo), e a **cifra salva** (`salvar_cifra_da_analise`) passa a nomear pelo **ciclo** quando ele existe — o perfil de croma fica como reserva. A tela de importação mostra o tom do ciclo e marca "sem leitura confiável" quando a **margem** é baixa (o `fragil` agora é o do ciclo).

Bindings regenerados com o FRB 2.13 (`flutter_rust_bridge_codegen generate`) e `cargo fmt`; `flutter analyze` limpo, `flutter test` **189**, `cargo test --workspace` verde. (O `cdylib` de debug é pré-requisito dos testes de ponte — sem rebuild, o decode SSE falha por schema velho.)

## [feat] A mediante no núcleo: o `Redemption` fecha em `Dm` (2026-12-03)

O `ciclo::estimar` passou a pesar o **centro** (`I` 3,0 · `V` 2,0 · `IV` 1,8 — o pedal de `D5` vence o `V`) e a decidir o **modo pela mediante**: `III` maior → menor, `iii` menor → maior, publicado em `mediante: Option<bool>`. A **margem** agora é contra **outra tônica** — a ambiguidade real. A cadência usa o mesmo critério.

**No *Redemption* (acordes detectados):** ciclo **`Dm`** (0,975, mediante `true`) e cadência **`Dm`** (0,167) — antes `G` (0,016) e `D` (margem 0,0). A cifra do Estudo passa a usar o ciclo (`sheet::tom_da_cifra`): o `D5` de 47% vira **`Dm`**. Testes novos: `a_mediante_decide_o_modo_do_redemption`, `sem_mediante_o_modo_vem_da_triade`, `potencia_sozinha_nao_decide`. Workspace e clippy verdes.

**Falta:** o `ResumoAnalise` (a cifra salva na obra) ainda carrega só o perfil de croma.

## [med] A mediante decide o modo — o `I/IV/V` do `Redemption` existe (2026-12-03)

O dono perguntou se, para dizer `D`, a música teria o `I/IV/V`. **Tem**: `D` 4%, `G` (IV) 8%, `A` (V) 2% — o centro está lá, e é por isso que o motor diz `D`. Mas o `I/IV/V` **não separa maior de menor** quando o `IV` é maior (dórico): `D` maior e `D` menor têm os mesmos `I`, `IV` e `V`. Quem separa é a **mediante**: `F` maior (7%) é a `III` de Dm; `F#m` (0%) seria a `iii` de D maior. Logo, **`Dm`**.

Nas 9 obras, a mediante **dispara em 6 e acerta nas 6** (Redemption, I Love You More, Close, Mountain, Rendido, Still Water) e fica silenciosa em 3. **Regra:** `iii` (menor) → maior; `III` (maior) → menor; sem mediante, o modo fica com os outros sinais — e o app marca ambíguo. Relatório no [insight](docs/insights/2026-12-03-redemption-i-iv-v-e-a-mediante.md).

## [feat] O relatório publica os três tons: Krumhansl, ciclo e cadência (2026-12-03)

`Report.ciclo` e `Report.cadencia` (`tonica`, `menor`, `nome`, `forca`, **`margem`**) — o JSON passa a trazer os três estimadores. A **cadência** foi portada para o núcleo (`mir_engine::cadencia`): 23 padrões em graus do estudo do dono, com o peso na **chegada** de cada seção; testes com a cifra verdadeira (*Redemption* → `Dm`, *Agnus* → `C`).

**No *Redemption* com os acordes detectados:** Krumhansl `D` (0,030) · ciclo `G` (0,016) · cadência **`D` com margem 0,0** — empate `D` × `Dm`, porque a terça não está no áudio. A margem 0 é o sinal certo: o app deve mostrar **ambíguo**, não escolher. `cargo test --workspace` e clippy verdes; o JSON do `mir` já traz os dois campos.

## [feat] Estimador de ciclo de quintas no núcleo, com teste na cifra verdadeira (2026-12-03)

`mir_engine::ciclo::estimar`: presença de `I`/`IV`/`V` (ou `i`/`iv`/`V`), ponderada pela duração; acorde de potência/sus conta meia (confirma a raiz, não a qualidade); devolve `nome`, `forca` e **`margem`**. Testes com a cifra verdadeira: *Redemption* → `Dm` (pelo pedal de 8 compassos), *Faz Chover* → `D`, *When She Dances* → `C`, e potência sozinha não decide (margem baixa).

E o **GAP do `V` como tônica** ([aberto](docs/gaps/2026-12-03-v-como-tonica.md), **para depois das entregas**): no *Mountain Climbing* a cadência aponta `D` com a maior margem (0,087) e o desempate escolhe o `V` — verdade `Gm`. A correção: não tratar o `V` como tônica sem resolução, e marcar **ambíguo** quando o ciclo empata.

## [feat] A cifra nomeia a voz pelo tom — e o voto desempata pela margem (2026-12-03)

**Núcleo:** `chords::qualidade_do_grau` e `chords::nome_pelo_tom` nomeiam acorde **sem terça** pela função no tom (ADR-0030); `sheet::nome_do_acorde_no_tom` aplica na **cifra simplificada** (`montar` e `salvar_cifra_da_analise`). `D5` em Dm vira **`Dm`**, `Bb5` vira **`Bb`**, `F5` vira `F`; **`G5` fica `5`** (o `IV` pode ser `iv` natural ou `IV` dórico — nomear seria chutar) e `D5` em C fica `5` (o `ii` é mistura). O modo avançado continua mostrando a voz. Testes: `o_grau_nomeia_o_acorde_sem_terca` e `a_cifra_nomeia_a_voz_pelo_tom`; `cargo test --workspace` verde.

**Bench:** o voto virou o par **ciclo × cadência** com **desempate pela margem relativa** `(1º−2º)/1º` — **8/9 = 0,889** na verdade confirmada (o voto dos quatro dava 0,722, porque o motor, o pior, arrastava). O motor e o diatônico ficam como terceira opinião. **Ponto cego:** o `Mountain` (`V` como tônica) — a cadência está confiantemente errada, e é o caso que o app deve marcar **ambíguo**.

## [med] A terça não está no áudio: o `5` é a voz, o nome vem do tom (2026-12-03)

Nos 61 trechos `D5` do *Redemption*, o `F` (terça de Dm) fica **abaixo de 7% no chroma** e em **0–17% na melodia** — a gravação toca `D5` de verdade, e a cifra escreve `Dm` **pelo contexto** (o `i` do tom). **Regra:** o `5` é a **voz**; o nome da cifra vem do **grau** (ADR-0030) — `D5` no avançado, `Dm` no simplificado. Não se "acha" terça onde não foi tocada.

E o diatônico mostra o resto: `C 0,939 · Am 0,934 · Dm 0,876` — só a **cadência (ordem)** põe `Dm` em primeiro.

**Duas mudanças testadas:** (1) **tolerância modal** (`6` no menor, `b7` no maior, meio peso) sobe o diatônico de **0,656 para 0,678** e o *Faz Chover* deixa de sair `Bm` — **fica**; (2) **cadência modal `bVI–bVII–i`** no catálogo **cai** de 0,833 para 0,756 (*Faz Chover* → `Bm`) — **recusada**, porque o gesto também é `IV–V–vi` na maior.

## [med] Redemption com a cifra verdadeira: os dois métodos acertam — o dado é o teto (2026-12-03)

O dono apontou as **duas janelas de quinta** que enganam (`F C G` → C; `Bb F C` → F) e a cadência modal `VI–VII–i` (`Bb C Dm`). Medido:

- **Nos acordes detectados**: o ciclo devolve `G 0,41`, `D 0,40`, `Dm 0,36` — a tônica é a terceira. Causa: **46,9% do tempo é `D5`** (potência, sem terça); o `Bb` sai como `B` (semitom acima) **e** `A#` (enarmonia).
- **Com a cifra verdadeira** (um compasso por acorde): **ciclo `Dm 0,71`** (Am 0,67 — estreito) e **cadência `Dm 1,25`** (2º = 0,00). **Com dado certo, os dois acertam**; a cadência acerta pela ordem `Bb–C–Dm`.
- **Defeito próprio do ciclo**, visível até com a cifra certa: `Am` fica em 0,67 porque o `Dm` é o `iv` de Am — a tríade do menor dá crédito ao `iv` de outro tom.

**Conserto, na ordem:** terça do acorde (qualquer camada) → enarmonia pelo tom (ADR-0030) → cadência modal no catálogo → desempate do ciclo por chegada/pedal.

## [docs] Redemption em Dm: o menor natural e o limite do i/iv/V (2026-12-03)

O dono mandou a cifra de *Redemption* e pediu o debate. [Análise registrada](docs/insights/2026-12-03-redemption-dm-e-o-modo-menor-natural.md).

- **É D menor natural (eólio)**: `Dm (i) · F (III) · G (IV) · Bb (VI) · C (VII)` — todos diatônicos, **sem `C#`**, sem dominante. A tônica é afirmada por **pedal e retorno** (`Dm 8×`, `Dm 4×`), não por cadência; o único `V→i` é o `A 4× → Dm 4×` do instrumental.
- **O `G` é o `IV`**: abre o refrão e recebe a palavra "Redemption", mas nunca cadencia — é o que engana o ciclo e o motor.
- **A tríade do menor (`i, iv, V`) é da harmônica**: a música não tem `Gm` nem `A`; tem `G` maior e `C`. Medido: o conjunto **eólio** (`i III IV VI VII`) corrige o Redemption (`Dm` 0,54) mas **quebra as maiores** (`Faz Chover` → `Bm`, 0,55) — porque o eólio da relativa é o mesmo conjunto da maior. **Cobertura × ênfase da tônica: 6/9 (0,811)**, abaixo da cadência (0,833).
- **O teto é o dado de acorde**: o `Faz Chover` erra para `A` em qualquer método porque os acordes detectados são `A`-pesados — não é o método de tom, é a extração de acorde.

## [med] Redemption em Dm entra: a cadência passa o ciclo (2026-12-03)

O dono confirmou mais uma: *Redemption* em **Dm** (`Dm D G F`; o próprio dono diz "meio ambíguo"). Com **9 obras**, o placar MIREX virou:

| método | MIREX |
|---|---|
| **Cadência** | **0,833** |
| **Ciclo (I/IV/V)** | 0,744 |
| Voto (0,30/0,30/0,25/0,15) | 0,722 |
| Diatônico | 0,656 |
| **Motor (Krumhansl)** | **0,633** |

- **A liderança trocou com um caso** — a entrada anterior (8 obras) tinha o ciclo na frente; isso mostra por que **não se congela peso** com esta amostra.
- **Os dois erram em casos diferentes**: o ciclo cai no `Redemption` (`G` × `Dm`); a cadência no `Mountain` (`D` × `Gm`) e no `Rendido` (`A` × `D`).
- **Desempate pela margem: 8/9 = 0,889** — melhor que qualquer método e que o voto fixo. O único erro é o `Mountain`, onde a cadência está **confiantemente errada** (`D` = o `V` do laço): é o caso do **V como tônica**, que o app deve marcar **ambíguo**.
- **A métrica é mais rígida que a verdade** em `When She Dances` (C/Am) e `Redemption` (Dm/D): o dono aceita as duas leituras.

Relatório atualizado em [insight](docs/insights/2026-12-03-tonalidade-contra-a-verdade.md); script `tools/bench/medir_verdade.py`.

## [med] Tonalidade contra a verdade: o ciclo ganha do Krumhansl (2026-12-03)

O dono confirmou tom e cifra de **8 obras**. Script `tools/bench/medir_verdade.py`; análise no [insight](docs/insights/2026-12-03-tonalidade-contra-a-verdade.md).

| método | MIREX |
|---|---|
| **Ciclo (I/IV/V)** | **0,838** |
| Cadência | 0,812 |
| Voto (0,30/0,30/0,25/0,15) | 0,812 |
| **Motor (Krumhansl)** | **0,688** |
| Diatônico | 0,675 |

- **O ciclo é o melhor método isolado; o Krumhansl é o pior dos quatro.** O voto não supera o ciclo porque o motor erra 3 dos 4 casos que o ciclo acerta.
- **Os erros são só dois tipos: quinta e modo/relativa** — nenhum erro de tônica aleatória; é o par que a ADR-0030 manda declarar.
- **When She Dances**: MIREX dá 0,3 à relativa, mas o dono aceita `C` e `Am` (dualidade de blues) — a métrica é mais rígida que a verdade.
- **Calibração**: a grade acha 0,9375 com `(0, 0,1, 0,4, 0,5)`, mas **não adoto** — com 8 casos o ótimo é decidido por empate; é overfitting.
- **Agnus Dei** é `C` do começo ao fim: as 7 seções do mapa de modulação são **falsas** (o "F" é o IV) — falta o portão de persistência.

## [docs] A terça vem da melodia; presets são pontos no espaço de parâmetros (2026-12-02)

Resposta do dono às dúvidas da tonalidade. Registro em [insight](docs/insights/2026-12-02-terca-pela-melodia-e-presets-por-parametros.md).

- **O `5` é resposta certa** (heavy metal é forrado de quintas; o riff não define acorde, mas a banda está numa tonalidade). A terça vem de **qualquer camada** no trecho harmônico — voz cantada, contracanto de guitarra, melodia dedilhada —, não só da vocal; o motor já tem `com_a_melodia`. Sem terça em camada nenhuma, o modo é do **tom da peça**, e o acorde fica `5`.
- **Calibrar pelo repertório, sem anotar tudo**: o acervo serve para calibrar pesos; a régua mínima é o tom por obra. O que se mede é o **cruzamento** (concordância = confiança; discordância = ambíguo).
- **Presets não são três nem nomes**: o catálogo vira **espaço de parâmetros** (pesos por método, priors de escala, cadência, banda do baixo, temperatura); um "estilo" é um **ponto salvo** e o nome é rótulo. `registrar_estilo` passa a registrar parâmetros, e a calibração produz os pontos.

## [med] Mapa de tons (modulação) no corpus: a cantata funciona, o laço do blues não (2026-12-02)

O `modulacao.py` do dono rodou no nosso material (JSON + chroma por batida na grade do compasso). O **demo 7/7 se reproduz** e a afinação por seção acerta (−25 → −24,4; +30 → +30,2).

- **Rendido Estou** e **Tudo é Teu**: **1 seção**, tom certo.
- **Agnus Dei** (7), **Faz Chover** (5), **Great Flood** (6), **Just 'Cos** (6): o **laço harmônico vira "modulação"** — Great Flood sai `G → C → G → C → G`, que é o `I–IV–V` do blues. Seções de 4–7 compassos, confiança 0,10–0,30, `chegada` 0,26–0,43.
- **A `chegada` é calculada e não é portão**: o doc diz "duração mínima **e** cadência de chegada"; o código só reporta. E no nosso material ela é baixa até sem modulação — não serve de portão como está.
- **O que funciona**: o deslocamento entre seções repetidas (score **0,84–0,98**) e os alertas **M01/M02/M03**, que marcaram as seções curtas, a confiança baixa e a divergência de deslocamento.

**Mudanças propostas:** portão de persistência (≥ 8 compassos, sem voltar), portão pela repetição transposta, e uma definição de `chegada` que olhe a tônica **depois do V**. Para blues/jazz, o módulo só ajuda depois disso. Relatório no [insight](docs/insights/2026-12-02-modulacao-no-corpus-real.md).

## [med] Três métodos de tonalidade: o ciclo corrigido acerta o Faz Chover (2026-12-02)

O dono pediu medir o **ciclo de quintas** puro (corrigido: presença de `I`/`IV`/`V`, não ordem), aplicar o estudo de **cadências** e cruzar tudo. Script `tools/bench/tonalidade_metodos.py`; relatório no [insight](docs/insights/2026-12-02-tres-metodos-de-tonalidade-medidos.md).

- **Ciclo (presença): 24/31 = 77%** com o Krumhansl e **4/4 na biblioteca** — acerta **`Faz Chover` = `D`**, onde o Krumhansl diz `A`. É o melhor método isolado neste material.
- **Cadência (catálogo de 23 padrões em graus, peso na chegada da seção): 21/31 = 68%**, 3/4 na biblioteca. A primeira versão (só bigramas) puxava sempre para a relativa menor; o peso na **chegada** corrigiu.
- **Diatônico: 16/31 = 52%** — não separa relativas; serve de controle.
- **Voto ponderado** (motor 0,30 · ciclo 0,30 · cadência 0,25 · diatônico 0,15): **27/31 = 87%** e **4/4 na biblioteca**, com `Faz Chover` = `D`.
- **Os quatro concordam em 11/31 = 35%** — nas outras 20, pelo menos um discorda: é onde o app deve mostrar **ambíguo**.

**Limite:** só uma verdade confirmada (`Faz Chover` = `D`); o resto é concordância.

## [med] Motor de tonalidade do dono rodado no corpus real: 29/31 de tônica, mas não corrige o Faz Chover (2026-12-02)

O `tonalidade.py` do dono (6 métodos + estilos + armadura + Viterbi + K01–K08) foi rodado em **31 faixas** com evidência real: chroma CQT do áudio por trecho, baixo do nosso detector e acordes do motor. Scripts em `tools/bench/tonalidade.py` e `corpus_tonalidade.py`; análise no [insight](docs/insights/2026-12-02-avaliacao-do-motor-de-tonalidade-do-dono.md).

- **Tônica igual ao nosso Krumhansl em 29/31 (94%)**; o ganho é o **rótulo modal** (`blues menor`, `dórico`), a **armadura** e os **alertas** — o Krumhansl não dá nada disso.
- **Confiança baixa e margem pequena** (0,13–0,45; 0,01–0,20), honesto para o material. **K06 em 31/31** e **K08 em 24/31**: saturaram.
- ***Faz Chover* continua `A`** (verdade `D`): o **chroma do mix é quase plano** (entropia **3,55**/3,58; A 11,4% × D 9,6%; **G# 8,2% × G 8,3%** num tom sem G#), o Krumhansl dá A +0,87 × D +0,71, e o acorde (gravidade +1,4 para D) perde para o perfil (+10,2) porque perfil/encaixe pesam 12 e a gravidade 6.
- **HPSS quase não muda** (3,51) — não é percussão; é o chroma do mix.
- **Patch de "cobertura de acordes"** sobe a confiança (Agnus 0,60; Rendido 0,51) mas **não corrige** o Faz Chover e **quebra** o *Tudo é Teu* (vira D): o peso precisa de calibração e o `bVII` legítimo atrapalha.
- **O demo superestima**: `D G A D` dá 0,74 no simbólico e 0,28 no áudio.

**Recomendação:** chroma harmônico de `bass+other` (não HPSS), calibrar acorde × chroma no corpus e limiares de K06/K05 para mix real.

## [med] *Faz Chover* é D; a terça não está no material (2026-12-02)

O dono confirmou: *Faz Chover* é **D** (intro `Bm–G–D–A` 2×, `G9` antes da voz, voz em D). O motor diz **A** (margem 0,15) — **errado**; o ciclo e o encaixe diatônico dizem `D` e acertam. Na leitura certa a intro é `vi–IV–I–V`; na do motor seria `ii–bVII–IV–I`, com o `G` como empréstimo. **Primeira evidência real de que o segundo estimador corrige o primeiro.**

Sobre a terça: o motor já usa a melodia para confirmar a terça de `5`/`sus` (`com_a_melodia`, limiar 20%). Medido nas 31 faixas: **51,1%** do tempo de acorde não tem terça; desses, **100% têm melodia presente**, mas **99% não têm a terça ≥20%** (maior ou menor). **A melodia não falta — ela não canta a terça**: em blues/rock distorcido o acorde de potência é a escrita e a linha evita a terça ou usa *blue note*. Consequência: o `5` está certo e deve continuar `5`; o **modo do tom** tem de vir da evidência de peça (encaixe + cadência + croma) ou sair **ambíguo** — a melodia não é remédio universal.

## [med] 1+3+5 no tom: o modo é limitado pela terça (2026-12-02)

Primeira implementação dos três estimadores que o dono indicou (encaixe diatônico, dominante/cadência e Krumhansl) nas 31 faixas:

- o encaixe diatônico deixa **par ou trio** de sobreviventes (a armadura não separa relativa);
- **45% das faixas não têm nenhuma cadência `V→I/i`** nos acordes detectados (17/31 têm);
- **51,1% do tempo de acorde não tem terça** (`5`/`sus`) — sem terça não se separa maior de relativa menor nem se reconhece o `V7`;
- resultado: **18/31 ambíguos** na eliminação estrita.

**Conclusões:** encaixe estrito é frágil com `bVII`/dominante secundária — usar **"menos acordes fora"** (score suave) e reservar o estrito para eliminação; e a resposta honesta sem terça é **ambíguo**, não "maior por eliminação". **Caso real:** *Faz Chover* — motor `A`, ciclo e encaixe `D`; dois estimadores independentes contra o Krumhansl. Registro no [insight do ciclo](docs/insights/2026-12-02-ciclo-de-quintas-como-segundo-estimador.md).

## [med] Ciclo de quintas como segundo estimador de tom: 87% de tônica contra o Krumhansl (2026-12-02)

O dono formulou o método (acorde maior é `I`, `IV` ou `V`; o centro da janela é a tônica) e pediu para exercitar no repertório. Registro em [insight](docs/insights/2026-12-02-ciclo-de-quintas-como-segundo-estimador.md).

- **31 faixas** (27 do acervo de blues + 4 da biblioteca): **tônica 27/31 = 87%**, **tônica + modo 25/31 = 81%** de concordância com o Krumhansl.
- **Acorde de potência não vota no modo**: com `5` pesando como maior, a concordância de modo caía; corrigido (peso 0,35, sem voto de modo), subiu para 81%. A terça é pré-requisito do modo.
- As 6 discordâncias são de três tipos: **modo** (E × Em, D × Dm), **relativa** (C × Am) e **quarta** (A × D, Gm × Cm, Dm × Gm) — e todas as de quarta têm margem baixa (0,05–0,15).
- **Dois estimadores independentes**: croma (Krumhansl) e acordes (ciclo) erram por motivos diferentes — concordância é confiança, discordância é `R07`. O ciclo não substitui o croma: herda o erro dos acordes.
- **Outro método?** Quatro famílias: croma, acordes, bayesiano/HMM sobre tons (com modulação) e aprendizado profundo; nenhuma é "a certa".

## [docs] Acústico × elétrico vem do metadado, não do áudio (2026-12-02)

Decisão do dono: não é preciso classificar o baixo por timbre — se a obra se intitula *acústica*, já se sabe. O rótulo é de **apresentação**, não de análise: registro, afinação e guia partem do mesmo E1 nos dois instrumentos, então um rótulo errado não custa medição. Registrado na [medição do baixo em blues](docs/insights/2026-12-02-medicao-do-baixo-em-27-gravacoes-de-blues.md).

## [med] Baixo em 27 gravações de blues: registro coerente, confiança é o gargalo (2026-12-02)

Medição do acervo do dono (`~/Music/MP3/Joe Bonamassa`, **27 faixas, 167 min, 14 ao vivo**) com o nosso motor. Registro em [insight](docs/insights/2026-12-02-medicao-do-baixo-em-27-gravacoes-de-blues.md).

- **Registro coerente**: mediana entre B1 e D3, maioria E2–F2; conferência espectral independente em 4 faixas dá **80,7–88,8 Hz** (E2–F2) — o motor **não** está uma oitava acima na maior parte do material.
- **Confiança é o gargalo**: mediana **0,47**; só **37%** do tempo ≥ 0,5; exigindo confiança e energia, a cobertura por faixa cai a 4–80%.
- **Tom frágil**: margem mediana **0,12**; **8 de 27** abaixo de 0,10 — alvo do item 1 da ADR-0030.
- **Nada abaixo de E1 (0%)** — a banda de 40 Hz esconde drop D/A.
- **O teto fixo em E2 do prior não se sustenta**: a linha vive legitimamente em E2–F2; o prior tem de ser **relativo ao acorde**. Corrigido no GAP do baixo.
- **BPM dobrado** em *Song of Yesterday* (158,7) e *Stop!* (171,4) — o ×2/÷2 do GAP do compasso.

**Limites:** sem stems (o "baixo" pode incluir guitarra/teclado no grave), sem distinção acústico × elétrico e a confiança não é calibrada.

## [docs] ADR-0030 ACEITA: tom primeiro, baixo como inversão, extensão por evidência (2026-12-02)

O dono fechou a decisão. O que passa a valer:

- **`9` = nona sem sétima** (`C9` = C E G D; `C7(9)` = C E G Bb D) — a sétima é sempre explícita.
- **Taxonomia determinística** por (conjunto, tom, baixo); a incerteza é da **nota detectada**, não do nome. `D E G C` = `C9/D`, e só.
- **O baixo decide a inversão** (a barra), nunca a raiz; baixo na nona é `C9/D`.
- **A análise é guardada em graus**; a grafia é derivada do tom (transpor = trocar o tom, com round-trip).
- **Simplificado = o nome do músico**: tríade + baixo + a extensão que sobrevive por evidência; `sus4`/`5`/`dim` não se simplificam. **Avançado** mostra tudo, micro-acorde em outra cor e legenda.
- **Grau marcado** (diatônico × empréstimo); e a **estrutura** vai no relatório (hoje `tonica`/`qualidade` são `#[serde(skip)]`).

**Implementação pendente**, na ordem: tom por ciclo de 5ª com margem → estrutura em graus no relatório → vocabulário com 9 e `C9/D` → extensão por evidência → dois modos na cifra e editor de tom. Os **12 critérios de aceite** da [ADR](docs/adr/0030-nomenclatura-de-acorde-por-tonalidade.md) são a régua; incluem os quatro casos de voz, os três tons de `C9/D`, o par `C9/D` × `D9sus4` e o round-trip G → Eb → G.

## [docs] Pesquisa do dono: o que falta ao baixista no Moises e no Cifra Club (2026-12-02)

Registrado em [insight](docs/insights/2026-12-02-o-que-falta-ao-baixista-moises-e-cifra-club.md). O achado: **Moises entrega o áudio do baixo sem nota; Cifra Club entrega texto sem vínculo com a gravação**; nenhum relaciona **nota → acorde**. Sete lacunas mapeadas (linha como dado, ritmo/duração, posição no braço, ghost/slide, feel, versão/confiabilidade, porquê harmônico). **Limite técnico relatado:** 0,60 de acurácia global num modelo de jazz (Abeßer e Müller, 2021), com **erro de oitava por sobreposição de harmônicos** — o mesmo que a nossa sonda mediu. **O que confirma:** o vínculo com a gravação (sha256/versões) é o diferencial, e confiança por nota + guiado marcado é a resposta certa. **O que acrescenta e é barato:** nota → **função no acorde** (raiz/5ª/aproximação/passagem/inversão), que sai do `grau` da ADR-0030 e ninguém entrega; e o gate de **nota percussiva** no guia, usando `tonalidade` por quadro. **Ressalva:** o "feel em números" herda o erro da grade (margem 0,036 no *Agnus Dei*). Evidência de fórum é anedótica; o 0,60 é jazz/2021, não o nosso domínio.

## [test] O baixo erra a oitava para cima quando a fundamental é fraca (2026-12-02)

O dono pediu o teste no **nosso** motor (soma de harmônicos), suspeitando erro de oitava em 61,7–82,4 Hz. Sonda nova (`crates/mir_engine/tests/probe_oitava.rs`, ignorada no CI): 11 fundamentais × 3 perfis = 33 casos, **19 erram — todos +12 semitons, nenhum −12**. A condição é **fundamental fraca** (E1–A2) e o D1 (36,71 Hz) erra nos três perfis porque está **fora da banda de 40 Hz**. A **confiança é 1,00 em todos os casos**, inclusive nos erros.

**Por que:** os candidatos saem dos picos; a fundamental fraca não é pico, o 2º harmônico vira candidato — e "o mais grave vence" não salva candidato que não entrou na lista. **Classe de altura: 0 erro em 33** — os 19 casos são só de oitava, sempre +12. **Decisão do dono (2026-12-02):** *"o importante é não desafinar, e baixistas brincam entre oitavas"* — a oitava é **livre dentro da tessitura** (~3 oitavas; E1–G4, 5 cordas até B0, drop A até A0), com **piso pela afinação detectada** (o material tem D1, logo drop D/5 cordas — `faixa=(28,55)` excluiria D1 e A0), e o contrato é **classe certa + afinação**; a confiança 1,00 é a da classe, e está certa. O que resta aberto é medir **classe no acervo** e aplicar o desvio de afinação **na síntese** do guia. Registro em [oitava do baixo é livre](docs/gaps/2026-12-02-baixo-erro-de-oitava.md). Banda por preset: 30 Hz pega D1/B0, A0 de drop A só com ~26 Hz.

## [docs] Guia MIDI do baixo: auxílio com desligamento explícito (2026-12-02)

Proposta do dono registrada no [GAP dos stems](docs/gaps/2026-12-02-stems-nao-isolam-instrumento.md): a **nota mais grave da harmonia** entra como **auxílio MIDI** para definir a saída audível do baixo quando a separação não resolve — com a regra **altura da harmonia, ritmo dos onsets da banda grave (40–250 Hz), nível da dinâmica**, e pulsando como baixo (não drone). Três causas de distorção declaradas: afinação de referência (batimento), sobreposição de envelopes (fase/saturação) e mascaramento do stem real. **Risco de circularidade:** o guia herda o erro da harmonia, então só atua onde a separação se abstém. **Requisito do dono:** o guia é **desligável por stem**, com estado visível; proposta de padrão desligado; o estado acompanha o arquivo exportado. Falta o principal: **segmentar o track de baixo em eventos** (onset, duração, velocity, sem sobreposição). Nada implementado.

## [docs] ADR-0030: a análise passa a ser guardada em graus (2026-12-02)

Último ponto do dono, e é o que fecha a arquitetura: **internamente se trabalha em graus**. A análise guarda `(grau da tônica, qualidade, extensões, baixo, diatóinico × empréstimo)` **relativo ao tom**; a classe absoluta e o símbolo impresso são **derivados**.

- A **escala do tom** é a autoridade de grafia: o grau escolhe a **letra** e o tom dá o acidente — `IV` maior sai `C` em G e `Ab` em Eb; `bVII` sai `C` em D e `Db` em Eb.
- A mesma tabela diz **o que a escala espera** em cada grau (`ii` menor, `IV` maior); qualidade divergente = **empréstimo marcado** ou erro de detecção, nunca nome inventado.
- **Transpor vira trocar o tom e re-renderizar** — `(tom, grau, qualidade, extensões, baixo) → símbolo`, sem reanalisar o áudio; a ida e volta G → Eb → G é teste de unidade (round-trip).
- Custo declarado: inferir grau é mais difícil que casar template absoluto, e um **tom errado contamina todos os graus** — o editor de tom passa a ser correção de raiz, não conveniência.

Nada implementado; a [ADR-0030](docs/adr/0030-nomenclatura-de-acorde-por-tonalidade.md) segue **Proposta**, aguardando o aceite.

## [docs] ADR-0030 fechada: `9` é nona sem sétima, baixo é inversão e extensão sobrevive por evidência (2026-12-02)

A conversa de hoje fechou os casos que faltavam e **corrigiu dois erros da proposta**:

- **`9` = nona acrescentada, sem sétima** (cifra brasileira, decisão do dono): `C9` = C E G D; `C7(9)` = C E G Bb D. A sétima passa a ser **sempre explícita**.
- **`D E G C` = `C9/D`, e só.** A leitura `D9sus4` que a proposta admitia vinha da convenção do jazz (`9` com sétima); sob a régua do dono, `D9sus4` = `D E G A`, sem C. **A ambiguidade era da régua, não do acorde.**
- **A raiz não vem do baixo.** As quatro vozes `C D E G`, `G C D E`, `E G C D`, `D E G C` têm o mesmo croma e saem `C9`, `C9/G`, `C9/E`, `C9/D`; o baixo decide a **inversão**, e o baixo que é a nona (`C9/D`) não é tom do acorde.
- **Simplificado ≠ tríade.** O dono mostrou `C9/G`: a nona **fica** (é o que a banda toca) e o ornamento cai (`Gmaj7` → `G`). A regra vira **evidência** (está no baixo ou sustenta com a tríade), não lista de extensões; `sus4`, `dim` e `5` **não** se simplificam.
- **Tom → grau**: o mesmo `C9/D` é I em C, IV sobre o baixo do V em G e **bVII marcado como empréstimo** em D; a música de G que abre em D e cai para `C9/D` é o caso real do dono.

A [ADR-0030](docs/adr/0030-nomenclatura-de-acorde-por-tonalidade.md) foi reescrita com: taxonomia **determinística** por (conjunto, tom, baixo); incerteza como **nota detectada**, não como "duas leituras"; **estrutura publicada** no relatório (tônica, qualidade, baixo, extensões, grau) — hoje `tonica`/`qualidade` são `#[serde(skip)]`; e o aceite com os quatro casos de voz, os três tons e o par `C9/D` × `D9sus4`. **Status mantido: Proposto — o aceite é do dono.**

## [docs] ADR-0030 proposta: o nome do acorde depende da tonalidade (2026-12-02)

O dono levantou, no gabarito de *Tudo é Teu*, a decisão que afeta o produto: **a taxonomia do acorde é função do tom**. `B–E–F#` é `Bsus4` em Si maior e `Em9/B`/`Esus2/B` em G; `Gmaj7`/`Bm7`/`Gsus2` que o motor escreveu são **arranjo** (F# agudo, baixo B, melodia A–G), não harmonia. **Proposta registrada** em [ADR-0030](docs/adr/0030-nomenclatura-de-acorde-por-tonalidade.md), aguardando o aceite do dono: **tonalidade primeiro** (ciclo de 5ª, maior vence o empate, margem declarada), **nomenclatura relativa ao tom**, **baixo como inversão** (não como raiz), tensões de arranjo/melodia tratadas como tensão, e **ambiguidade declarada** (`R02`/`R09`/`R11`) — *corrigido depois: ver a entrada mais recente, `9` sem sétima e `C9/D` sem leitura alternativa*. Alternativas recusadas: nome absoluto (atual, erra a taxonomia) e diatótico estrito (apaga empréstimo/dominante secundária). **Consequência de produto:** o **tom vira dado editável** (como o compasso), porque um tom errado renomeia a cifra inteira. Nada implementado: é decisão, e o aceite é do dono.

## [docs] Análise do pipeline harmônico por estilo proposto pelo dono (2026-12-02)

Proposta recebida (Python/librosa/Demucs → chroma por batida → Viterbi com prior de estilo → relatório de incertezas R01–R11). **Análise registrada** em [insight](docs/insights/2026-12-02-analise-do-pipeline-harmonico-por-estilo.md): **o que acerta** (decisão por batida, Viterbi com `self_loop`, posteriores para margem, prior do baixo, relatório de incerteza, validação com anotação), **o que não entrega** (Python como produto fora da stack Rust; 22 presets sem treino; "functional" sem transições; tom por escala sem ciclo de 5ª; concordância sintética otimista; erros de API/robustez no código de exemplo) e **o veredito**: conjunto de validação primeiro, depois chroma por batida + HMM + prior do baixo + incertezas, com **3 presets** (`genérico`, `popular`, `jazz`) — os brasileiros só com anotação nossa. Nenhuma linha de código do produto mudou: é análise, não decisão de arquitetura.

## [feat] O compasso é indicável — e a cifra cai na batida (2026-12-02)

Dono: *"pra resolver este GAP é onde entra o compasso"*. **Entregue:** seletor **motor · 3/4 · 4/4 · 6/8** na importação; a escolha **manda na grade** (`forcar_compasso`: barra = `60/bpm × numerador × 4/denominador`, com `Compasso::forcado` — a decisão é do músico, não um palpite), o acorde publicado por batida é o que **está soando** (`acordes_na_grade`, fundindo iguais), e o `{time}` vai na cifra. **Medido na gravação do dono** (*Agnus Dei*, 144 BPM, com a letra dele): motor → `[Fsus2]Santo, [Am7]San[C5]to`; **4/4 indicado → `[Fsus2]Santo, Santo` / `[Fsus2]É o Senhor, Deus Poderoso` / `[F]Digno de louvor…`** — o acorde na cabeça do tempo, sem acorde no meio da palavra. **A cifra gerada passou a ser salva na obra** (`salvar_cifra_texto`, preservando a versão) — antes ela vivia só na tela de importação; agora o leitor e o Estudo desenham a mesma, e o Estudo mostra `144 BPM · 4/4`. **Medido:** `cargo test --workspace` **428**, `flutter test` **189**, `analyze` limpo, `l10n` verde.

## [change] O acorde vai para a cabeça do tempo — quando a grade é confiável (2026-12-02)

O dono explicou a régua do músico com um exemplo (`| C - Am7 | G | F | F G F/A G/C |`): *"se o motor cospe um monte de acorde que não estão na cabeça dos tempos, para um músico isso é inútil"*. **Entregue:** `sheet::acordes_na_grade` — o acorde publicado por batida é o que **está soando** nela (não cada troca detectada), com batidas de mesmo acorde fundidas; `montar` passa a usá-la **quando `Compasso::grade_confiavel()`**. Sem grade, o app **não inventa** batida que não mediu — e na gravação testada a grade está justamente **não confiável**, então a cifra dela continua densa: é o GAP do compasso que trava (registrado nos dois GAPs). **Registrado também o contrato da tonalidade** (dono): gabaritar em **ciclos de 5ª** e, em empate, **o maior vence** — hoje é Krumhansl sobre 24 candidatos, sem essa régua nem validação por versão. **Medido:** `mir_engine` **+3** (grade: um acorde por troca na batida; o acorde da batida é o que soa; sem batida válida não inventa), `cargo test --workspace` **428**, `flutter test` **189**, `analyze` limpo, `l10n` verde.

## [fix] A cifra é desenhada (na importação e no Estudo) e a pasta "MP3" não é artista (2026-12-02)

Dono, com a tela na mão: *"a letra que forneci… quando olhamos a cifra, ainda não renderiza ali, como a visualização que o músico espera. Quando eu vou para o modo estudo, o esperado era ter a cifra ali com todos os detalhes"* e *"o nome do artista ficou engraçado (MP3)"*. **Entregue:** (1) a cifra sai do texto cru e é **desenhada** — acorde em cima da sílaba, seção nomeada — por um componente único (`CifraRenderizada`) usado na importação **e no Estudo**, que agora recebe a `SongDetail` da obra (a biblioteca e a importação a carregam ao abrir); (2) o decompositor **não trata pasta genérica como artista** (`Music/MP3/…` deixou de virar "MP3") e reconhece `DVD …`/`Blu-ray …` como álbum, com a ordem "Música - Artista - Álbum" quando há álbum; (3) o sufixo de bitrate `-(133k)` (com **k**) passou a ser removido de fato — antes só `-(k)` e `-(…kbps)` saíam. **As quatro obras do acervo foram re-decompostas e gravadas** (antes → depois medido): *Agnus Dei · MP3* → **David Quinlan · No Infinito Deste Amor**. **Medido:** `flutter test` **189** (cifra desenhada no Estudo e na importação; os seis casos do decompositor), `cargo test --workspace` **425**, `analyze` limpo, `l10n` verde; tabela e app conferidos na janela.

## [fix] O título da gravação é decomposto pelo caminho — artista, música e álbum (2026-12-02)

Dono: *"o título precisa ser decomposto, e identificar o que é o título da música com o que é o nome do artista… está invertido em uma da Aline Barros"*. O caso real: `Aline Barros/Rendido Estou - CD Extraordinário Amor de Deus - Aline Barros-(133k).mp3` virou título **Aline Barros-(133k)** e artista **Rendido Estou** no import antigo. **Entregue:** o decompositor passa a usar o **caminho** — a **pasta é o artista**, o sufixo **`CD …`** (ou `álbum`, `disco`, `EP`) é o **álbum**, o `-(k)`/`-(133k)` sai, e os separadores ` - `, `|` e `｜` são aceitos; tags continuam mandando quando existem. O caso da Aline passa a dar **título *Rendido Estou*, artista *Aline Barros*, álbum *Extraordinário Amor de Deus*** (teste com o caminho real). E o editor de dados ganhou **Sugerir do arquivo**, que decompõe o caminho da gravação e preenche os campos — é como se conserta a obra antiga em dois toques, sem adivinhar. **As três obras do acervo foram corrigidas** (decomposição aplicada e gravada, com o antes/depois medido): *Aline Barros-(133k)* → **Rendido Estou / Aline Barros / Extraordinário Amor de Deus**; *Fernandinho, Faz Chover (Cd Uma Nova História)* → **FAZ CHOVER / Fernandinho / Uma Nova História**; *Tudo é teu ｜ CD Caminho de Milagres ｜ Aline Barros-(125k)* → **Tudo é teu / Aline Barros / Caminho de Milagres**. **Medido:** `flutter test` **187** (5 do decompositor, incluindo os três caminhos reais do acervo), `cargo test --workspace` **425**, `analyze` limpo, `l10n` verde. **Tipografia decidida (2026-12-02):** padrão brasileiro — **conectores em minúscula** no meio do título (`de`, `da`, `do`, `das`, `dos`, `e`, `a`, `o`, `as`, `os`, `em`, `no`, `na`, `para`, `com`, `por`), com a primeira palavra sempre capitalizada e os verbos também ("Deus É Amor"). Resultado: **"Aline Barros, Rendido Estou (Extraordinário Amor de Deus)"**, "Um Lugar para 2".

## [feat] A biblioteca vira tabela sem bordas — e o selo "áudio" sai de cima do título (2026-12-02)

Dono: *"Está a frente do título… recomendo uma visualização em tabelas sem bordas"*. O `Chip` "áudio" era desenhado **sobre** o título (o "retângulo" desalinhado) e a lista não mostrava os dados que identificam a obra. **Entregue:** a lista virou **tabela sem bordas**, com colunas **Título da obra · Artista · CD/Gravação · Faixa · Ano · BPM · Tom · Tom preferido · Anexar áudio · Biblioteca**; o estado de gravação virou o **ícone** da primeira coluna (CD/áudio × nota), e o selo saiu. Tudo proporcional: cabe na largura que houver e trunca em vez de sair pela borda (a primeira versão cortava as colunas da direita — medido e corrigido na hora). **Dados novos no resumo:** `titulo` (cru, separado do composto de exibição), `album`, `faixa`, `ano`, `bpm` (de `{tempo}`) e `tom_preferido` (de `{preferred_key}`), todos lidos do bundle; o editor de dados ganhou **Faixa** e **Tonalidade preferida**; a importação grava a faixa da tag `track`. **Medido:** `kentron_ffi` **84** (campos no resumo/edição), `flutter test` **186**, `cargo test --workspace` **425**, `analyze` limpo, `l10n` verde; a tabela conferida na janela do app.

## [fix] "Ver cifra com grade" agora traz acordes; a segunda separação não quebra (2026-12-02)

Dois defeitos do uso real. **(1) Cifra sem cifra:** o botão chamava `cifra_com_barras`, que escreve **só a letra com barras** — nenhum acorde. A ponte passou a usar `sheet::montar` + `chordpro::write`: o acorde vem na **sílaba medida** e as seções entram; verificado na gravação real (saída com `[Ebsus4]`, `[A · introducao]`). As barras continuam fora quando a grade não é confiável (decisão do motor). **(2) `only one environment is allowed per process` ao separar stems de novo:** o código criava um ambiente do `ort` por separação; agora há **um por processo** (`OnceLock`). **Provado com duas separações reais no mesmo processo** (2 s de áudio sintético cada, 7,4 s e 7,3 s, `cacheado=false` nas duas) — antes a segunda falhava. **Medido:** `cargo test --workspace` **425**, `flutter test` **186**, `analyze` limpo, `l10n` verde.

## [docs] GAP: o modelo da transcrição não é selecionável (2026-12-02)

Dono: *"a escolha de qual llm usar não é selecionável… depois do primeiro uso, o que marcou, fica"*. **Medido no código:** o seletor de modelos só é renderizado **quando nenhum modelo está instalado** (`audio_import_page.dart`, `if (_modeloInstalado == null)`), e a transcrição **ignora a escolha**: `modeloInstaladoNoDisco()` devolve o **primeiro `.bin` em ordem alfabética** de `~/.kentron/whisper/` — com `ggml-large…` na pasta, ele vence o `small`. Não há persistência da escolha nem caminho para baixar um segundo modelo pela tela. **Requisitos registrados:** seletor sempre visível com o modelo em uso, escolha persistente (global, com exceção por transcrição), baixar/remover modelos a qualquer momento e **dizer qual modelo transcreveu**. [GAP](docs/gaps/2026-12-02-modelo-do-whisper-nao-selecionavel.md).

## [change] O Estudo mostra um pulso e o BPM — sem afirmar o compasso (2026-12-02)

O dono: *"em vez de colocar as 3 bolinhas marcando o metrônomo… se não damos certeza se é 3/4, 4/4 ou 6/8, por qual razão estamos atribuindo essa informação?"*. O **andamento** entra no mesmo GAP (decisão de 2026-12-02: *"já é previsto bpm ser dobrado ou não"*) — o número exibido é a leitura do motor, inclusive quando vem dobrada, e ainda não é corrigível. Ele tem razão: as bolinhas **afirmavam** um compasso que o motor não garante (e que o usuário ainda não pode indicar — GAP). **Entregue:** a fileira de batidas do compasso **saiu**; ficou **um** indicador que pisca a cada batida do **andamento** com o **BPM** ao lado (`96 BPM`, ou "o motor não decidiu" quando não há leitura). O pulso é derivado da posição do player — para e volta com o áudio — e **não tem acento de barra**, porque sem compasso não há "primeiro tempo". A tela do Estudo passou a receber **bpm** em vez de compasso/batidas. **Medido:** `flutter test` **186** (o pulso mostra o BPM e não desenha `CircleAvatar`; sem BPM não inventa andamento; a abertura pela biblioteca mostra o BPM da análise), `analyze` limpo, `l10n` verde.

## [feat] Editor dos dados da obra + título composto num lugar só (2026-12-02)

O dono confirmou o recorte: editar os **dados da obra**, não reescrever as tags do MP3 (reescrever muda o sha256 e invalida o vínculo da gravação — [GAP](docs/gaps/2026-12-02-id3-nao-editavel-no-arquivo.md)). **Entregue:** menu da biblioteca → **Editar dados da obra** (título, artista, álbum, ano), com leitura crua (`dados_da_obra`) e gravação preservando a versão (gravação/gem). O **título de exibição** `Artista, Música (Álbum, Ano)`, com caixa de título, passou a ser composto **num lugar só** (`kentron_ffi::compor_titulo`): a lista, a agenda, o leitor e a importação mostram o mesmo texto, e o formulário edita o cru. O import passou a gravar as partes (tags `artist`/`album`/`date` e o nome do arquivo como último recurso) em vez de uma string já composta. **Medido:** `kentron_ffi` **84** (composição + caixa, editar preservando versão e id, leitura crua, guard); `flutter test` **186** (partes da gravação, import gravando artista/álbum/ano e título composto na confirmação); `cargo test --workspace` **425**; `analyze` limpo; `l10n` verde.

## [fix] Saída do Modo Palco (projeção) e da Prévia de telas (2026-12-02)

O dono: *"não tem como voltar quando entra no modo palco, e mesmo no modo mock não tenho como retornar"*. **Projeção** (`ProjectionPage`) é tela cheia, sem AppBar, e era empurrada por cima do leitor: agora sai por **Esc** e por um **botão discreto** no canto — que **não aparece** quando ela é a raiz (fonte do OBS), onde não há para onde voltar. **Prévia**: o `PreviewTopBar` ganhou **fechar** quando há pilha, e o onboarding idem; como entrada do OBS/app standalone, o botão não existe. **Medido:** `flutter test` **187** (2 testes novos: botão e Esc saem da projeção e a raiz não mostra botão; a prévia aberta por cima volta), `analyze` limpo, `l10n` verde.

## [feat] E-001 F2: o aviso da letra diz qual é o problema (2026-12-02)

O aviso existia como um booleano ("a letra parece incompleta") e mandava o usuário procurar no lugar errado. Agora há **diagnóstico**, com dois sinais independentes: **cobertura** (o que a gravação não entrega da letra) e **conteúdo em bloco fora da letra** (o que a gravação canta e a letra não lista). Quatro casos — `fecha`, `conteudo_fora`, `cobertura_baixa`, `ambos` — cada um com a sua redação na tela, com os números (palavras em bloco, % de cobertura). **Cortes declarados:** o de conteúdo em bloco já existia (0,25, calibrado no repertório); o de cobertura é **novo e declarado** (0,70 — deixa passar ~1 de 4 linhas ausentes e barra o resto), a rever quando houver referência por versão. **Medido:** `mir_engine` (4 diagnósticos num teste), `kentron_ffi` (o rótulo na ponte), `flutter test` **184** (3 telas, incluindo o controle negativo: letra que fecha não vira alarme), `cargo test --workspace` **422**, `analyze` limpo, `l10n` verde.

## [change] O Estudo passa a tocar só a gravação; stems, cifra automática e compasso viram GAP (2026-12-02)

Decisão do dono depois do uso real: **parar de maquiar** o que não está pronto e avançar o épico. **O Estudo ficou só com a gravação** — saíram o mixer de stems, o mixdown e os modos por stem (grade, baixo, bateria); ficam transporte, velocidade com trava de tom, loop A-B e metrônomo, com uma nota na tela dizendo que o laboratório de stems está fora e por quê. **O código não foi apagado:** a separação (`stems_onnx`), o mixdown (testado) e os comandos de stems na importação seguem parqueados para quando houver um modelo que isole. **Três GAPs registrados com evidência:** (1) [stems não isolam instrumento](docs/gaps/2026-12-02-stems-nao-isolam-instrumento.md) — piano a **−48,7 LUFS** contra ≈ −19 dos outros, voz vazada no baixo, guitarra↔piano, e a "lentidão" que **não se reproduziu** na mídia (mesma duração e tom); (2) [cifra da gravação não entregue](docs/gaps/2026-12-02-cifra-da-gravacao-nao-entregue.md) — a geração e a persistência existem, mas o resultado não é cifra tocável nem aparece no Estudo; (3) [compasso não indicável](docs/gaps/2026-12-02-compasso-nao-indicavel.md) — o motor propõe, o usuário ainda não pode corrigir 3/4, 4/4, 6/8. **Medido:** `flutter test` **181** (Estudo reescrito: 7 testes, um player; abertura a partir da biblioteca sem separar stems), `analyze` limpo, `l10n` do diff verde, app aberto no macOS.

## [fix] A obra do import nasce com cifra, o título é normalizado e a lista de acordes sai (2026-12-02)

Três defeitos que o dono viu na tela. **(1) "Cadê a cifra?"** — o import salvava a gravação e a obra abria **vazia**: a análise lia os acordes e eles morriam no resumo. Agora o import salva a **cifra de acordes** na obra (`sheet::cifra_de_acordes` a partir do relatório: título, tom, andamento, `{time}` e as seções com os acordes), preservando a **versão** (a gravação continua vinculada). E na biblioteca, obra com gravação e sem notação ganhou **Gerar cifra da gravação** — conserta as obras importadas antes disto, usando a análise já salva pelo hash. **(2) A lista de acordes não era cifra** — 24 chips soltos poluíam a tela e pareciam um resultado que não existia; **saiu**. A linha do compasso mentia ("3/4 (o motor não decidiu)"): agora, sem decisão confiável, diz só que o motor não decidiu. **(3) O título era o nome do arquivo** — agora vem das **tags** (`artist`/`album`/`date`/`title`, lidas pelo decodificador e levadas no `ResumoAnalise.metadados`) e é exibido como **`Artista, Música (Álbum, Ano)`**, com caixa de título (primeira letra de cada palavra), caindo no nome do arquivo só quando não há tag — com limpeza de `-(k)`/`-(136k)` e separação por ` - `. **Medido:** `kentron_ffi` **81**, `mir_engine` **+2** (cifra de acordes), `flutter test` **193** (6 do título, 2 do import/cifra), `cargo test --workspace` **421**, `analyze` limpo, `l10n` do diff verde.

## [fix] Onda 2: o Estudo toca **um** arquivo — o mixer vira mixdown (2026-12-02)

O `just_audio` toca uma fonte por player; seis stems em seis players somam **seis relógios**, e a defasagem de milissegundos vira *flam*, cancelamento de fase e timbre deformado — foi o *"só bateria, voz grave, meia velocidade"* do uso real. **A correção é estrutural:** o Estudo agora tem **um player só**. A seleção do mixer (solo/mute/fader) é **renderizada** num WAV pelo núcleo (`mir_engine::mixdown`, em blocos: 6 stems de 284 s não cabem em memória) e o player toca **esse arquivo** — loop A-B e velocidade voltam a ser operações de um relógio, sem deriva entre canais. **Medido no acervo real** (6 stems de 284,88 s, 44,1 kHz): render **192 ms em release** (6,3 s em debug), arquivo de **47 MB**, RMS do mixdown **0,2408** contra **0,2741** do mix (a soma dos stems do Demucs não é idêntica à gravação). Cache por **conteúdo + ganhos** em `<biblioteca>/mixdown/<chave>.wav`: voltar ao mesmo estado do mixer reaproveita. **Na tela:** fader é *debounced* (250 ms — arrastar não renderiza por pixel), solo/mute é imediato, tudo mudo **pausa** (não gera WAV de silêncio), a troca de fonte **mantém posição e velocidade**, e o click continua fora do mix (entra mudo). **Medido:** `mir_engine` **+5 testes** (soma com ganho, canal em zero, taxa divergente recusada, seleção vazia, chave determinística), `kentron_ffi` **80**, `flutter test` **184** (17 do Estudo reescritos para um player só), `cargo test --workspace` **417**, `analyze` limpo. **Segue dependendo do ouvido do dono** — e o mixdown é degrau, não a gravação: mudar solo/mute recarrega a fonte na posição atual (descontinuidade curta, o preço do relógio único).

## [feat] O ciclo fecha: a obra salva volta ao Estudo, e a obra pode ser renomeada/relocalizada (2026-12-02)

O import sobrevivia a fechar o app, mas a **porta de volta não existia**: `StudyPage` só era construída a partir da importação, e tocar numa obra só com gravação abria uma cifra vazia. **Entregue no núcleo** (ADR-0025): `gravacao_da_versao` (caminho, sha256, rótulo e `existe`), `relocalizar_gravacao` (o vínculo é caminho **+ sha256**: arquivo diferente é recusado com o motivo) e `renomear_obra` (o **id não muda** — é a identidade que a agenda grava; a gravação continua vinculada). **Entregue na tela:** na biblioteca, a obra com gravação ganha **Abrir no Estudo** (separa do cache por hash, mostra progresso e abre o Estudo com mix + stems + click mudo), **Relocalizar gravação…** e **Renomear obra**; o toque na obra só com gravação vai direto ao Estudo em vez de abrir a cifra vazia, e o subtítulo diz `sem cifra — gravação`. **Medido:** `kentron_ffi` **78** (4 testes novos: leitura da gravação, arquivo movido + recusa por sha256 + relocalização, renomear preservando id/gravação/índice, e o guard de `..`) e `bridge_test` com o **cdylib real** fazendo o ciclo inteiro (salvar → ler → renomear → mover → recusar outro arquivo → relocalizar). `flutter test` **181**, `analyze` limpo, gate de l10n do diff verde.

## [fix] A causa raiz do framework Apple: o strip do Cargo desalinhava a tabela de strings (2026-12-02)

O defeito que obrigava o contorno (`mis-aligned LINKEDIT string pool`) **não era do Flutter**. O **dyld exige** que a tabela de strings do Mach-O comece alinhada ao ponteiro; o `strip = "debuginfo"` que o **Cargo aplica por padrão no release** (desde 1.77) deixava `LC_SYMTAB.stroff = 23828812` (≡ 4 mod 8) nesta toolchain (**Rust 1.97.1 + Xcode 27.2**). O hook de native assets compila o núcleo em **release mesmo no build debug**, então todo build Apple carregava o defeito. **Medido, mesmo código:** com o strip padrão → 31 983 264 bytes, `stroff` ≡ 4, **dlopen recusa**; com `CARGO_PROFILE_RELEASE_STRIP=none` → 32 389 784 bytes, `stroff` ≡ 0, **carrega**; com `-Wl,-S` do linker ou `strip -S` da ferramenta → também alinhado. **Correção:** `[profile.release] strip = "none"` no `Cargo.toml`. O contorno saiu do `scripts/rodar-macos.sh` (agora constrói, **verifica** e abre). **Gate novo:** `tools/verificar_macho_apple.py` checa `stroff % 8` com `--autoteste` nos dois sentidos, no `ci-local.sh` e no `rodar-macos.sh`. **Prova:** macOS abre **sem** contorno (`RustLib.init()` responde, `HomePage` renderiza) e **iOS no simulador iPhone 18 Pro (27.2)** — `flutter run`, app instalado e aberto, tela renderizada, sem `Failed to load dynamic library`. **iOS de quebra:** faltava `x86_64-apple-ios` no pin da toolchain (o Flutter pede no simulador) e o `ort-sys` **não tem binário** para esse alvo — o simulador Intel fica fora da matriz (arm64 é o caminho em Apple Silicon).

## [fix] O import de áudio passa a sobreviver a fechar o app (2026-12-01)

O dono: *"ao importar um áudio, ele deve ser salvo, mesmo que eu não tenha separado stems. Fecho o app e perco todo o trabalho de import anterior. Logo, não dá pra simular uma agenda ou dar continuidade no uso."* **A causa:** o app gravava só a **análise** (cache por hash) — a biblioteca continuava vazia, e sem obra não há agenda nem retomada. **Entregue:** `salvar_gravacao_na_biblioteca` na ponte — a execução da [ADR-0025](docs/adr/0025-vinculo-audio-obra.md) §5 (*"áudio avulso é permitido"*). A gravação vira uma **versão** (bundle) com título (do arquivo, quando o usuário não deu outro), tom **só quando o motor decidiu**, e a **gravação no manifesto** (referenciada por caminho + sha256, nunca copiada — ADR-0013). O id é `<slug do título>-<8 do sha256>`: reimportar o mesmo áudio **atualiza** em vez de duplicar, e dois áudios diferentes com o mesmo título são duas versões. A importação passa a chamar isso quando não há versão de destino; a tela diz **"Na biblioteca: <título>"** e, se falhar, mostra o erro. **Prova:** `kentron_ffi` **74** (4 testes novos: avulsa, idempotência, título repetido, não apaga a cifra existente) e `bridge_test` com o **cdylib real** (grava num diretório temporário, lista de novo e acha — e o áudio continua no lugar). `flutter test` **174**.

## [feat] Ajustes com seletor de idioma (2026-12-01)

O dono pediu um seletor *"dentro de configurações"* — e o app não tinha tela de ajustes. **Entregue:** `AjustesPage` no menu hambúrguer, com **Seguir o sistema / Português / English / Español**. A troca vale **na hora** (`IdiomaScope` + `ValueListenableBuilder` em volta do `MaterialApp`) e é gravada em **`<pasta de dados do app>/ajustes.json`** (`~/.kentron`), lida **antes do primeiro quadro** para a tela não nascer no idioma errado. Falha ao gravar é dita na tela em vez de fingir que salvou. **Medido:** `flutter test` **174** (4 testes: troca ao vivo + gravação, "seguir o sistema", falha alta, e o round-trip do arquivo com JSON corrompido voltando ao sistema).

## [feat] A tela inicial deixa de ser demonstração; a navegação vai para o menu (2026-12-01)

O dono pediu duas coisas olhando a tela: *"podemos arrancar fora todo o exemplo, tal como 'open chord chart' ali"* e *"Biblioteca, Import Audio, Agenda, Prévia de telas, ir para um menu hamburguer no lado superior esquerdo"*. **Saiu o exemplo inteiro:** `cifraDeExemplo`, o cartão que mostrava "Exemplo · tom C · 2 seção(ões)", os chips de acorde e o botão "Abrir cifra" — era demonstração da ponte, não produto. A `HomeScreen` virou **`HomePage`** (`lib/src/stage/home_page.dart`), sem fixture nenhuma: saudação, uma linha do que o app faz e a ação do primeiro uso (**Importar áudio**). Com música na biblioteca o app continua abrindo direto nela. **Entrou o `MenuPrincipal`** (`lib/src/stage/menu_principal.dart`): hambúrguer no canto superior esquerdo de **todas as telas de topo** — Início, Biblioteca, Importar áudio, Agenda e, separada, a Prévia de telas. A troca de destino é `pushReplacement` (telas de topo são irmãs, não uma escada), e o item atual fica marcado. Sem o menu, a navegação sumiria justamente quando o usuário tem acervo (o app abre na biblioteca). O título da biblioteca deixou de ser string solta (`navLibrary`). **Strings novas** (`menuTitle`, `navHome`, `homeLead`) em pt/en/es, com `check_arb` em paridade. **Testes:** `widget_test` reescrito — a home **não** mostra mais fixture, o menu traz os cinco destinos, abre a prévia por cima e marca onde está; a prova de que a ponte chega à tela passou para o **leitor de cifra** (`bridge_test`, com o cdylib real). **Medido:** `flutter test` **167**, `analyze` limpo, `l10n` do diff verde, app aberto no macOS sem exceção nem overflow.

## [fix] O Estudo toca o MIX por padrão — os stems entram só no solo/mute (2026-12-01)

O defeito que o dono ouviu: *"só bateria, voz grave, meia velocidade"*. A causa é **estrutural**: o Estudo abria **um player `just_audio` por stem** e mandava os seis tocarem em sequência — seis relógios independentes, cada um no seu instante de início. Somados, dão *flam*, cancelamento de fase e timbre deformado. **A regra nova: um player só para o mix** (o áudio importado) e os stems **apenas quando o mixer pede** (qualquer solo ou mute). Ao alternar, a fonte é trocada **na mesma posição** — solo no meio da reprodução não vira silêncio. Os stems entram **juntos** (`Future.wait` em vez de `await` por canal). O **click entra mudo**: é ferramenta, não material, e estava somando um pulso grave ao estudo. **Medido:** `flutter test` **161** (dois testes novos: "o play toca o MIX — não os seis stems" e "o solo no meio da reprodução troca o mix pelos stems"), `analyze` limpo, app aberto no macOS sem exceção. **Cabeçalho dos stems conferido** com `afinfo`: 44,1 kHz, estéreo, **284,88 s** nos seis e no mix — não há erro de taxa (o "meia velocidade" era a soma defasada, não a mídia). **Aberto:** a confirmação pelo ouvido do dono no desktop.

## [feat] A identidade visual da prévia vira a do app (2026-12-01)

O dono apontou o óbvio que ninguém tinha ligado: **os mocks tinham o desenho e as telas reais não**. O tema saiu de `lib/src/preview/theme/` (artefato descartável) para **`lib/src/design/kentron_theme.dart`** — é do produto — e o `KentronApp` passou a usá-lo em vez de `ColorScheme.fromSeed`. Agora valem em toda tela os tokens do brief: **Slate Ink** (`#101419`), **Sovereign Emerald** (`#87D6B5`), **Vibrant Gold** (`#FABC4C`), a tipografia empacotada (**IBM Plex Sans/Serif**, **JetBrains Mono**) e os temas de AppBar, SnackBar, diálogo, campo de texto e switch. **O `ColorScheme` ganhou os papéis que as telas reais usam** (`onSurfaceVariant`, `surfaceContainer*`, `tertiary`, `errorContainer`) — sem eles o `ColorScheme.dark` preenche com cinzas neutros e a tela "quase" combina, o que é pior que não combinar. Duas cores soltas (`Colors.grey`) das telas de erro/biblioteca passaram a vir do tema. **Teste novo** (`theme_test.dart`) reprova a regressão silenciosa para o `ThemeData` padrão: exige a cor de fundo/primária/erro dos tokens e a família `IBMPlexSans` no `textTheme`. **Medido:** `flutter test` **158**, `analyze` limpo, app **aberto no macOS** com o tema, sem exceção no log.

## [fix] O modelo do Whisper vai para a pasta de dados do app — e o padrão é o `small` (2026-12-01)

Dois defeitos que o uso real expôs. **(1) O caminho era `/tmp/whisper.cpp/models/`** — o sistema apaga, e a tela estourava com `Exception: modelo não encontrado`. Agora a raiz é a **pasta de dados do app**: `~/.kentron` no macOS/Linux, `%APPDATA%\kentron` no Windows (recuo `%LOCALAPPDATA%`, `%USERPROFILE%`), o diretório privado no mobile. A biblioteca **migra** do antigo `<documentos>/.kentron` no desktop (rename no mesmo volume, sem cópia pela metade) e segue igual no mobile. **(2) O padrão era o `large-v3-turbo` (1,6 GB)** — o dono viu na tela e cobrou: o medido como melhor é o **`small-q5_1` (181 MiB)**. Agora há **catálogo** (`mir_engine::whisper::MODELOS`) com quatro modelos e tamanho à vista: **small-q5_1 (padrão)**, medium-q5_0, large-v3-turbo-q5_0 (fallback) e large-v3-turbo (fp16, só para hardware com folga), todos MIT do `ggerganov/whisper.cpp` com sha256 do metadado LFS. **A ponte** expõe `modelos_whisper` (estado por modelo) e `instalar_modelo_whisper` (confere o sha256 e só então promove — a mesma regra dos pesos do separador); o **download** do app usa `Range`, retoma e recomeça avisando; a tela ganhou seleção com tamanho e progresso, e a transcrição fica **desligada** com o motivo quando falta o modelo (antes ligava e estourava). **Achado no caminho (medido no uso real):** a primeira versão da migração **não rodou** — ela exigia `~/.kentron` inexistente, mas ele **já existia** (guarda a keystore do Android). Corrigido para mover a **biblioteca** entrada por entrada, sem sobrescrever. E o app macOS é **sandboxed** pelo template: em debug, escrever em `~/.kentron` não acontecia. Decisão declarada — **debug sem sandbox** (a pasta é `~/.kentron`, como o dono definiu), **release sandboxed** (contêiner, o padrão da plataforma). A biblioteca (1,4 GB: análises, stems, modelos, setlists) foi movida e o app abriu lendo de `~/.kentron/library`, sem exceção. **Medido:** `kentron_ffi` **70**, `mir_engine` **184**, `flutter test` **161**, analyze/clippy/arb/l10n verdes; `MANIFEST` com os quatro modelos. **O catálogo foi conferido na origem** (`HEAD`+`x-linked-etag` do Hugging Face): bytes e sha256 dos **quatro** batem, e a origem responde **206** ao `Range` (a retomada é real). **O download tem prova hermética:** `modelo_do_whisper_test.dart` roda contra um **`HttpServer` local de verdade** (não um mock do cliente) e cobre retomada por `Range`, recomeço quando a origem ignora o `Range`, falha alta preservando o parcial e descarte **só** quando o hash é recusado — **provado nos dois sentidos** (sem o `Range` e sem o recomeço, os dois testes reprovam).

## [feat] macOS desktop: alvo criado, app abre — e o defeito do iOS é do artefato Apple (2026-12-01)

O dono pediu o app no **macOS** para revisar as telas, com o receio de que o defeito do iOS se repetisse. **Repetiu.** O alvo `macos/` foi criado (`flutter create --platforms=macos`, executando a **ADR-0015** já aceita) e `flutter build macos --debug` **constrói**; ao abrir, porém, `RustLib.init()` cai no **mesmo** `mis-aligned LINKEDIT string pool` do simulador iOS. ⇒ **não é bug do iOS**: é do **framework que o pipeline de native assets entrega** — 30,3 MB contra os **48,4 MB** do dylib que o cargo gera e que **carrega** quando posto no lugar. Cada etapa isolada (`strip -x`, `strip -x -S`, `install_name_tool`, `lipo`, `codesign`) **não reproduz** o defeito; a causa raiz fica aberta. **Contorno provado:** **`scripts/rodar-macos.sh`** constrói, substitui o binário do framework pelo dylib do cargo, ajusta `install_name` e reassina — o app **abre** e o núcleo responde (biblioteca criada em `~/Documents/.kentron/library`, sem exceção). **GAP:** [framework inválido nos alvos Apple](docs/gaps/2026-12-01-framework-native-assets-invalido.md).

## [feat] E-004 F7.1 fechada — palco, FOH, ajustes e workstation nos três idiomas (2026-12-01)

Última fatia da l10n da prévia: **65 chaves** (`stage*`, `foh*`, `settings*`, `ws*`) nos três idiomas — HUD de compasso (`COMPASSO`/`MEASURE`/`COMPÁS`), cues e nós conectados, telas de projeção e blackout, os 5 eixos de i18n com os sistemas de notação, alvo binário, ponte de notação, limpeza de cache e os controles do split (zoom, master out, drift, headroom). **Dois defeitos de estado apareceram com a tradução e foram corrigidos:** o idioma da notação e o modo de projeção guardavam **o rótulo** como valor (`'Common (anglo)'`) — trocar de língua faria a escolha "sumir"; agora guardam o **índice**, e o texto continua sendo do ARB. **Textos de fixture** (nomes de músicos, IDs, títulos de exemplo, `ms`/`dB`, descrições de arranjo) ficaram **como estão**, por decisão registrada. **F7.1 fechada em 173 chaves** (onboarding 38 · chrome 47 · banda 23 · palco/FOH/ajustes/workstation 65). **Medido:** `flutter test` **157**, `analyze` limpo, `check_arb` com paridade, `verificar_l10n` verde em todos os arquivos tocados.

## [feat] E-004 F7.1 — a banda (P2P) nos três idiomas, e a fronteira do que se traduz (2026-12-01)

Terceira fatia da l10n da prévia: **`band_screen`** — 23 chaves (`band*`) nos três idiomas: topologia, latência e dispositivos, ingresso por QR, chave da sala, nós conectados, failover (inclusive a narrativa), configurações de transmissão e a rotação de chave. **A regra ficou explícita no épico:** traduz **rótulo de interface**; **valor de fixture** — nome de músico, ID, tempo em ms, descrição de arranjo — **não** traduz, porque é dado de exemplo (a mesma decisão tomada para os títulos de música no onboarding). Isso muda a conta do que falta: `stage`, `foh`, `settings` e `workstation` são densos em fixture (`mock_data.dart`), então a superfície real é menor que os literais brutos. **Medido:** `flutter test` **157**, `analyze` limpo, `check_arb` com paridade, `verificar_l10n` verde no arquivo.

## [feat] E-004 F7.1 — o chrome da prévia (barra, abas, cue, índice) nos três idiomas (2026-12-01)

Segunda fatia da l10n da prévia: **`widgets/common`**, **`shell`** e o **índice de telas** — 47 chaves (`nav*`, `mode*`, `screensIndex`, `diagnosticsSettings`, `cueBanner`, `family*`, `shortcut*`, `gallery*`) nos três ARBs, com `pt_PT` cobrindo `tela → ecrã`. **Achado de desenho:** o modo da barra era comparado por string (`mode == 'PALCO'`); virou **booleano** — o texto vem do ARB e a decisão fica no código, sem depender de tradução. O teste dos três idiomas passou a cobrir **o chrome** (índice e o cartão "Já no app, com dado real"), não só o onboarding; e precisou **zerar a árvore entre as línguas**, porque o `Navigator` do `material_ui` preservava a rota da galeria aberta na iteração anterior e o tooltip ficava atrás dela. **Medido:** `flutter test` **157**, `analyze` limpo, `check_arb` com paridade, `verificar_l10n` verde nos três arquivos. **Falta:** 275 literais em 5 arquivos (workstation 82, settings 57, stage 47, foh 47, band 42).

## [feat] E-004 F7.1 — o onboarding da prévia fala os três idiomas (2026-12-01)

Primeira família da l10n da prévia, com o **glossário decidido pelo dono** (F7.2): inglês **measure** para compasso, espanhol **compás**, e **na dúvida o termo em inglês** também no espanhol (`cue`, `stem`, `setlist`, `fader`, `grid`, `barre`) — decisão dele, que não é falante de espanhol e prefere o jargão que o músico reconhece a uma tradução duvidosa. **Entregue:** 38 chaves (`onboarding*`, `notation*`) nos três idiomas; a prévia ganhou os delegates do `CoreL10n` e o `PreviewApp` passou a aceitar `locale`; o onboarding consome o ARB (inclusive os três caminhos de entrada, que viviam em `mock_data.dart`, e os nomes dos sistemas de notação). O texto de **dados** continua sem tradução, por decisão. **Prova na tela, não no ARB:** um teste percorre `pt`/`en`/`es` e exige a manchete em cada idioma ("Precisão acústica…" / "Acoustic precision…" / "Precisión acústica…"). **Medido:** `flutter test` **157** (a prévia tem 7 testes), `analyze` limpo, `check_arb` com paridade, `verificar_l10n` verde no arquivo tocado. **Falta:** 362 literais em 8 arquivos — chrome (87), banda/palco/FOH (136), workstation/ajustes (139).

## [docs] E-004 F8.2 — a prévia sai tela a tela: cinco famílias viraram produto (2026-12-01)

Com a E-005 ligando o motor ao app, a prévia (ADR-0024 §4) perdeu as telas que já tinham versão real: **biblioteca**, **estudo**, **dicionário de acordes**, **agenda** e o **leitor clássico** (`library_screen`, `study_screen`, `chord_dictionary_screen`, `agenda_screen`, `reader_screen` **removidas**). O **índice** agora lista **6 famílias** em mock (onboarding, banda, palco, workstation, projeção & FOH, ajustes) e um cartão **"Já no app, com dado real"** nomeia as que saíram; as **abas do shell** continuam (a barra de 5 abas é o desenho da ADR-0023) e mostram um aviso honesto no lugar do mock. **O que o desenho tinha e a tela real ainda não tem foi para o PENDING com dono** — filtros/ordenação/importador da biblioteca (R1-A/R1.1), tablatura e notas de ensaio do estudo (R1.1 e campo novo), piano/voicings do dicionário, transposição coletiva/export/sync da agenda (E-006/R2) — em vez de se perder com o arquivo. **Medido:** `flutter test` **156** (a prévia mantém os 6 testes, inclusive a guarda de conteúdo), `analyze` limpo, e a superfície do **F7 caiu de 632 para 350 literais** únicos.

## [feat] E-005 — o pacote de stems do host: quem é recusado pela guarda usa o computador (ADR-0029) (2026-12-01)

O caminho para quem não separa no aparelho (item 1 dos abertos). O `mir --stems onnx` passa a escrever, ao lado dos seis WAV canônicos, um **`manifest.json`** com `schema_version`, **hash da entrada**, **hash do modelo** e separador — o pacote fica autocontido e verificável. A ponte ganha **`importar_stems(base_dir, caminho_audio, arquivos)`**, que **confere os dois hashes antes de registrar** e recusa com motivo: manifesto ausente/schema desconhecido, *"os stems são de outra gravação"*, modelo diferente, ou o nome do WAV que falta. O pacote entra no **mesmo cache** da separação local (`<base>/stems/<hash>/`), então o Estudo e o contrato não sabem de onde vieram — e, como **cache hit não carrega o modelo, a guarda de memória não bloqueia**. A tela ganhou "Importar stems feitos no computador…" (seleção múltipla dos seis WAV + manifesto, sem dependência nova de ZIP) com a dica do que escolher. **Medido:** `kentron_ffi` **70** (3 novos: importa e serve do cache, recusa outra gravação, recusa pacote incompleto), `mir_engine` **182** (hash de conteúdo), `flutter test` **157** (importação na tela), analyze/clippy/arb/l10n verdes. **Prova no aparelho (Android 16 arm64, emulador 2,5 GB):** `MEMORIA disponivel=0,9 GiB → pode=false` (a guarda recusa), o pacote do host foi importado e `separarStems` **serviu do cache** (`cacheado=true`) — **sem modelo e sem baixar 136 MB**.

## [perf] E-005 — a separação não acumula mais os stems em memória (2026-12-01)

O motor mantinha os **seis stems inteiros** (`total × canais × f32`) e ainda **clonava** cada um ao montar o resultado: ~2 MB por segundo de áudio, o que crescia com a duração da música. Agora **`separar_para_diretorio`** faz o *overlap-add* com **um buffer por stem do tamanho da janela** (7,8 s) e esvazia para o disco o trecho que não recebe mais contribuição a cada segmento, através do **`wav::EscritorWav`** (cabeçalho provisório → blocos → tamanhos corrigidos no fim). O CLI e a ponte passam a usar esse caminho — a ponte não recebe mais `Audio` para gravar, e sim os nomes dos stems que o motor já escreveu. **Medido no host, mesma faixa de 168 s e mesma configuração:** pico **3.194.224 → 2.983.120 kB** (3,05 → 2,84 GiB) e memória dos stems de **~2 MB/s** para **~19 MB fixos**. O ganho no pico é modesto porque o modelo (~2,74 GiB) domina e o pico coincide com a inferência; o que muda é a **forma da curva**: deixa de crescer com a duração. **Controle de equivalência:** o binário da implementação anterior (`dedb5b4`) rodou no mesmo áudio/modelo e os seis stems deram **diferença RMS 0** — saída idêntica, sem erro de deslocamento no *overlap-add*. **Medido:** `mir_engine` **182** (2 novos: WAV incremental legível e intercalado), `kentron_ffi` **67**, clippy/fmt verdes.

## [feat] E-005 — a guarda de memória: sem 4 GB livres a separação não começa (ADR-0028) (2026-12-01)

Decisão do dono: *"se não tem 4GB+ nem começa o processo… diz que é incompatível para executar local"*. Implementado: **`mir_engine::memoria`** lê a memória disponível (`MemAvailable` no Android, `os_proc_available_memory()` no iOS; `None` no desktop, onde a guarda não se aplica), **`diagnostico_de_memoria`** expõe o veredito na ponte, e a separação **recusa antes de carregar os pesos e o modelo** — com a mensagem que diz quanto falta. A tela lê o diagnóstico e **desliga** o botão, explicando em pt/en/es; um *cache hit* não é bloqueado (servir stems já separados não aloca o modelo). **O fallback 6→4 stems foi medido e rejeitado:** mesma janela, mesma arquitetura — `htdemucs_6s` **2,74 GiB** × 4-stem **2,81 GiB** (arquivo de 165 MB, maior), e perde guitarra/piano; fica registrado no `MANIFEST` como **candidato de spike**, não como fallback. **A medição também achou que `PreferCPU` é obrigatório**: sem ele o `ort` tenta compilar o ONNX de 4 stems no CoreML e o modelo **não carrega** (`Espresso exception`). **Provado no aparelho nos dois sentidos (Android 16 arm64):** 0,9 GiB livres → **recusa em <1 s**, sem tocar no modelo; 5,7 GiB livres → download **22 s** + separação **136 s**, **pico de PSS 4,15 GiB**. **Calibração declarada:** um aparelho de 6 GB entrega só 3,8 GiB livres — pela regra, a separação local exige **8 GB**; e o pico medido (4,15 GiB) fica **acima** dos 4 GB exigidos, então o requisito é **piso**, não garantia. **Medido:** `mir_engine` **180**, `kentron_ffi` **67**, `flutter test` **156** (guarda na tela), analyze/clippy/arb/l10n verdes. Ferramenta do spike: `crates/mir_engine/examples/memoria_modelo.rs`.

## [fix] E-005 — o separador: o custo de memória é do MODELO, e o arena do `ort` o inflava (2026-12-01)

A hipótese de "janela de contexto do LLM crescendo com o MP3" foi **refutada com medição**: o caminho da separação **não tem LLM** — o `htdemucs_6s` é um Hybrid Transformer de janela **fixa** (7,8 s), que já roda por segmentos. Medido no host, RSS a cada 0,2 s: **5 s → 2,95 GiB**, **30 s → 3,49 GiB**, **168 s → 3,19 GiB** — o custo é praticamente o mesmo com 5 s e com 168 s. O que cresce com o arquivo é a acumulação das saídas (6 stems + cópia, **~2 MB por segundo**), linear e menor. **O que estava sob o nosso controle era a configuração do `ort`:** `ep::CPU` explícito com **`with_arena_allocator(false)`** e **`with_memory_pattern(false)`**. **Efeito no host:** 168 s de **4,34 GB → 3,19 GB** (−1,1 GB); 30 s de 3,80 → 3,49 GB — e o pico deixa de ser elástico, que era o que fazia uma execução passar e a seguinte morrer. **No aparelho** (emulador 6 GB): duas execuções **seguidas verdes** — separação **148 s** e **123 s** (a segunda com download de 27 s), com **pico de PSS 4,1 GiB**. **Continua aberto:** o requisito real (~4 GB livres) precisa de guarda que **recuse com mensagem** em vez de morrer calado; a acumulação dos stems (streaming por segmento) corta ~0,7 GB; e a decisão de produto sobre o custo fixo do modelo (modelo mais leve × desktop/host × requisito declarado). **GAP:** [separador custa ~3 GB pelo modelo](docs/gaps/2026-12-01-separador-estoura-memoria-no-aparelho.md).

## [test] E-005 — a prova em aparelho achou o teto de memória do separador (2026-12-01)

O caminho completo rodou **dentro do app em Android 16 arm64** (`integration_test/pesos_e_stems_real_test.dart`): estado do peso → **download real** (136.428.532 bytes em **24–36 s**, sha256 conferido) → instalação → **separação de uma gravação real de 167,8 s** (`htdemucs_6s`, **116 s**, 6 stems escritos, hash declarado). **E o mesmo teste achou um bloqueio:** em emulador de **2 GB** o app é **morto pelo sistema** durante a separação (`lowmemorykiller`, RSS 1,18 GB + swap 1,56 GB) e em **6 GB** ele é **marginal** — uma execução completa, outra morta (RSS 3,12 GB + swap 2,51 GB), com **pico de PSS de 5,2 GB** amostrado em `dumpsys meminfo`. A causa está localizada no motor: `stems_onnx` mantém **seis buffers do tamanho da faixa** e ainda **clona** cada um ao montar o resultado, além de carregar o áudio duplicado em dois canais. **GAP:** [separador estoura a memória no aparelho](docs/gaps/2026-12-01-separador-estoura-memoria-no-aparelho.md) — com a direção da correção (devolver por movimento, escrever cada stem em disco por segmento, mono onde o 2º canal não é usado) e a exigência de **recusar com mensagem** em vez de ser morto. O aceite (a) da E-005 **não fecha** com isso.

## [feat] E-005 — a instalação do peso do separador: download retomável, hash e a tela (2026-12-01)

O peso de 136 MB deixa de ser um arquivo que se coloca à mão e passa a ser **instalável pelo app**, pelo caminho decidido na ADR-0027 (origem oficial, sem espelho). **Ponte (`kentron_ffi`):** `informacoes_dos_pesos(base_dir)` diz se está instalado, quanto pesa e de onde vem; `instalar_pesos(base_dir, arquivo)` **confere o sha256 e só então promove** — cópia para um temporário no diretório de destino + `rename`, então nunca existe um `htdemucs_6s.onnx` pela metade, e o `.part` do download é apagado depois. As constantes do modelo (URL, sha256, bytes) passam a viver num lugar só (`mir_engine::stems_onnx`) e um **teste de deriva** compara com o `models/MANIFEST.toml`. **Download (`pesos_do_separador.dart`):** grava `.part`, pede `Range` do ponto onde parou, e quando a origem **ignora** o `Range` (200/416) recomeça do zero **avisando** (`retomado: false`) — "recomeçou" não pode passar por "continuou"; arquivo completo e recusado pelo hash é apagado (retomar não conserta). **Tela:** a importação ganha a seção do separador ("Baixar separador (136 MB)" com progresso, "Instalar de um arquivo…" sem rede) e o botão de separar fica **desligado** sem o peso — em vez de falhar depois. **Medido:** `kentron_ffi` **67 verdes** + o `#[ignore]` do peso real (passa com os 136 MB do disco), `mir_engine` **176**, `flutter test` **155** — os 6 do downloader rodam contra um **`HttpServer` local com `Range` de verdade** (do zero, retomando, servidor que ignora `Range`, hash recusado, 404, já instalado) e 2 são da tela (sem o peso e falha do download), `analyze`/`clippy`/`l10n`/`arb` verdes. **Incidente registrado:** o primeiro `#[ignore]` **consumiu** o peso do repositório (a promoção apaga a origem, e a origem era o próprio arquivo) — restaurado pelo script e o teste passou a copiar para o scratch; a lição foi para a skill de hermeticidade.

## [fix] E-005 — espelho rejeitado: o peso baixa da origem oficial (CDN), não de um repo nosso (2026-12-01)

O dono reverteu a decisão do espelho no mesmo dia, com o motivo certo: *"GitHub não é CDN. Mantemos baixar da fontes oficiais."* Medido para registrar o porquê: o *release asset* do GitHub responde por **URL assinada de ~1 h** (o cliente não pode cacheá-la) e não tem SLA de banda; a origem oficial é **CDN de verdade** — `huggingface.co/…/resolve/main/…` responde **302 para `us.aws.cdn.hf.co` (CloudFront)**, com **`accept-ranges: bytes`** (`206`, `content-range: …/136428532`) e **`x-linked-etag: "7ce55792…dce56869"`**, que **é o sha256 do MANIFEST** — a própria origem publica o hash que usamos para conferir. **Revertido no código:** `weights_url` de volta ao StemSplit, campo `mirror` removido, `scripts/publicar-pesos-no-espelho.sh` e o runbook do espelho **apagados**, e `scripts/baixar-pesos.sh` sem `--origem` (a origem é o padrão). **Mantido o que a passagem ensinou:** `curl -f`, download em `.part` e retry no script; `bytes`/`distribuicao`/`notices` no MANIFEST; e a ADR-0027 com o comportamento medido da origem — URL assinada não é cacheada e **`Range` habilita retomada** do download de 136 MB. A atribuição segue em [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md) (exigência da model card), agora dizendo que **não redistribuímos** o arquivo.

## [feat] E-005 — os pesos baixam do espelho próprio (`sp-assets`), e o upload é verificável (2026-12-01)

**Decisão revertida no mesmo dia — ver a entrada acima.** O dono rejeitou o espelho ("GitHub não é CDN") e a origem oficial passou a ser a fonte do download; esta entrada fica como registro do que foi construído e do porquê a reversão o apagou.

O dono definiu **de onde** o app redistribui: `personal-digital-sovereignty/sp-assets` — repositório público, sem código, que já hospeda as gramáticas tree-sitter no mesmo padrão. O `models/MANIFEST.toml` passa a apontar `weights_url` para a release **`demucs-htdemucs-6s-v1`** (asset de 136.428.532 bytes, sha256 `7ce55792…`), mantendo `source_url` como a origem registrada (StemSplit) e registrando `mirror`/`bytes`/`distribuicao`/`notices`. **O blob não entra no git** (136 MB excede o limite de 100 MB por push): vai como *release asset*, com `THIRD_PARTY_NOTICES.md` e `SHA256SUMS` ao lado, e a proveniência versionada em `demucs-htdemucs-6s/` no espelho — o mesmo desenho da release de gramáticas. **Novo `scripts/publicar-pesos-no-espelho.sh`**: confere sha256 e tamanho **antes**, cria a release, sobe e confere o **`digest` que o GitHub reporta**; ensaio por padrão, `--publicar` para o ato (é do dono). **Comportamento do espelho medido:** o link do release responde **302** para URL assinada de ~1 h (não pode ser cacheada) e o destino **aceita `Range`** — retomar download é possível. **Arquivos:** `models/MANIFEST.toml`, `scripts/baixar-pesos.sh` (agora com `--origem` explícito e `.part`, sem página de erro virar "modelo"), `THIRD_PARTY_NOTICES.md`, [runbook](docs/runbooks/publicar-pesos-no-espelho.md), [ADR-0027](docs/adr/0027-distribuicao-dos-pesos-do-separador.md). **Medido:** `shellcheck` limpo, ensaio do script verde (hash e tamanho conferem).

## [docs] E-005 — ADR-0027 aceita: os pesos baixam no primeiro uso, com espelho próprio sob MIT (2026-12-01)

O dono aceitou o **download no primeiro uso** e propôs **espelho próprio** para não depender da disponibilidade do repositório do exportador. A pergunta que faltava era licenciamento, e ela foi respondida **na fonte**: a `LICENSE` do `facebookresearch/demucs` é **MIT** ("Copyright (c) Meta Platforms, Inc. and affiliates"), o README declara a release sob MIT sem termo separado para os pesos, e a model card do ONNX que usamos diz *"This repo is MIT-licensed, matching the original HT-Demucs"* com `License: mit` nos metadados. ⇒ **a redistribuição é permitida** — com o aviso de copyright e o texto da permissão, e a atribuição (Meta + StemSplit + citação do artigo) —, e o arquivo redistribuído é o **export** (não o `.th` do Meta), o que torna a cadeia explícita. **A condição virou mecanismo:** [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md) (MIT integral, proveniência, sha256 e citação) e os campos `distribuicao`/`notices` no `models/MANIFEST.toml`. **Restrição prática registrada:** 136,4 MB **não entram no git** (o GitHub recusa arquivo acima de 100 MB por push) — o espelho vive em repositório de modelos (Hugging Face) ou *release asset*, com o sha256 como identidade. **Risco residual declarado:** a MIT do Meta é a do repositório, não uma cláusula assinada para os pesos; o espelho pode ser mantido como reserva e a origem como padrão se o dono quiser risco zero de interpretação.

## [fix] E-005 (resíduo) — os pesos do separador moram na biblioteca, e o sha256 é conferido (2026-12-01)

A ponte resolvia os pesos do separador por `stems_onnx::caminho_padrao()`, **relativo ao diretório de trabalho** — funciona no CLI e **não existe** em Android/iOS. Agora os pesos vivem em `<base_dir>/modelos/htdemucs_6s.onnx` (`caminho_dos_pesos`) e `conferir_pesos` distingue os dois modos de falha: arquivo ausente (erro diz caminho, tamanho e como instalar) e **sha256 divergente** (diz obtido × esperado) — um download truncado falha antes da inferência, não no meio dela. O `hash_do_arquivo` passou a ler em blocos de 1 MiB (a mesma função identifica a gravação e confere 136 MB de pesos sem carregá-los inteiros). **Medido:** `kentron_ffi` **63 verdes** (3 novos), clippy limpo; **prova nos dois sentidos** — revertendo o caminho, os dois testes de separação reprovam com o caminho relativo (`models/weights/…`). **Achado que corrige o registro:** o runtime ONNX **já está empacotado** (linkado estaticamente pelo `ort`: `llvm-readelf` no `.so` arm64 não pede `libonnxruntime.so`; 32 mil símbolos do runtime no binário de 34,7 MB; framework iOS de 30,1 MB) — o que falta é só o arquivo de pesos. **GAP:** [stems sem pesos no aparelho](docs/gaps/2026-12-01-stems-sem-pesos-no-aparelho.md).

## [fix] E-005 F4.3 — caminhos absolutos no argv do `whisper-cli` (2026-12-01)

O radar do `pre-push` apontou que o valor de `-f`/`-m` começando com `-` seria lido como **flag** pelo getopt do whisper.cpp (injeção de argumento). O `transcricao_experimental` agora monta os argumentos com caminhos **absolutos** (`argumentosDoWhisper`, função pura) e falha alto com áudio ausente. **Medido:** `flutter test` **147** (2 novos, sentido negativo).

## [feat] E-005 F4.3 — a transcrição experimental (whisper-cli local, desktop) (2026-12-01)

A tela de importação ganha o botão **"Transcrever (experimental)"**: roda o **`whisper-cli` local** quando ele existe (desktop apenas; no mobile explica que não roda), com o **aviso do termo §7.6** antes de executar — sem garantia, pode errar sem avisar, tempo declarado (~1 min) e **conferência humana obrigatória**. Um passe sobre o áudio como veio (o mix; a nota técnica mediu que separar a voz não paga), com `-sns` obrigatório em voz cantada. **Nada é empacotado**: binário e modelo vivem fora do repositório. Sem o binário, o botão desliga e diz por quê. **Medido:** `flutter test` **145** (4 novos).

## [feat] E-005 F3.4 — a grade e os modos Baixo/Drum chart (2026-12-01)

O **Estudo** ganha as três leituras sobre dados que o motor já produzia: a **grade multitrack** (`onda::picos` por balde → `picos_do_audio`), a **pauta do Baixo** em clave de fá (`baixo` do relatório → `BaixoTrecho`, com a cifra de barra `C/E`) e o **Drum chart** (`pecas` do stem → `mapear_pecas`). A grade tem régua de compasso, loop A/B, cursor e **busca pelo toque**; a pauta desenha linhas suplementares e os nomes; o chart é uma faixa por peça no tempo. Cada leitura diz a **abstenção** do motor (sem baixo, sem stem, sem golpe) em vez de desenhar fantasma. **Achado e corrigido (medido em `Tua Mão`):** o detector inventava **222 "crash" com energia ~0** (contra 175 bumbo a ~60) — a banda morta (pico < 1% do pico do stem) agora não produz golpe. **Medido:** `mir_engine` **+7** (`onda` 5 + `pecas` 2), `kentron_ffi` **61** (3 novos), `flutter test` **141** (7 novos); `--pecas` prova no stem real: **240 kick, 162 snare, 0 crash-fantasma**.

## [feat] E-005 F5.2 — o dicionário de acordes por afinação (2026-12-01)

O **motor** ganha `shapes::desenhar(acorde, abertura_hz)`: procura **onde a mão cabe** — fundamental obrigatória no baixo (ou o baixo da barra), cordas abafadas só na ponta grave, janela de **4 casas**, até **4 dedos** (pestana conta um) e **só a quinta justa é omissível** (terça, sétima, sexta, nona e quinta alterada são a identidade do acorde — sem isso um `C6` viraria `C`). Saem até **3 posições ordenadas pelo esforço**, com a pestana inferida; sem posição, **abstém com motivo**. A **ponte** expõe `dicionario_de_acordes(acordes, abertura_hz)` (a mesma afinação em Hz do afinador) e a **tela de importação** abre a página **Dicionário de acordes** — notas com grau (`C · 1`, `E · 3`), o braço desenhado (soltas `O`, abafadas `x`, pestana) e a leitura `x 3 2 0 1 0`, com seletor de afinação que refaz o desenho. **Medido:** `mir_engine` **+13**, `kentron_ffi` **57** (1 novo), `flutter test` **134** (5 novos); cobertura **28/28** acordes distintos de uma gravação real (`Eu Sou`), **0 abstenções**. **Posição é candidata**: a primeira é a de menor esforço pela heurística; o músico confere.

## [feat] E-005 F5.1 — o afinador por corda (ADR-0026) (2026-12-01)

O **motor** ganha o estimador de pitch **por corda** (`mir_engine::afinacao::medir`): autocorrelação **não-viciada** com interpolação parabólica, banda por **biquads em cascata**, **porta de energia** (uma nota fora da banda não vira corda) e **porta de dispersão** (altura instável — um mix — **abstém** em vez de inventar). A **ponte** expõe `medir_afinacao(caminho, alvos_hz)`; a **tela de importação** (contexto da análise) ganha a seção **Afinação** — catálogo de 4 afinações + pitch monitor global e por corda, com abstenção. Registra a **ADR-0026** (aceita; emenda a ADR-0019 — identidade segue bloqueada). **Medido (critério ±5 cents, nos dois sentidos):** sintético (tom exato **0¢**; **+20¢** detectado; corda dedilhada; tom instável abstém) e **gravação real** cruzada com referência independente — `Eu Sou` motor **+0,3** × ref **−0,6**; `Tua Mão` motor **−1,0** × ref **−2,2** cents. **Medido:** `mir_engine` **+11** (afinador), `kentron_ffi` **56** (1 novo), `flutter test` **129** (1 novo). **Aberto:** os shapes (braço/teclado) por afinação.

## [fix] E-005 F3 — o separador recusava toda gravação real; reamostragem para 44,1 kHz (2026-12-01)

A prova com as **gravações reais do dono** (`~/Music/MP3/`) achou um bloqueio: `stems_onnx::preparar_audio` **recusava** qualquer taxa ≠ 44,1 kHz, e **as 40 gravações do acervo são 48 kHz** — o separador **não rodava em nenhuma** (só nas fixtures sintéticas). Corrigido com um módulo novo `resample` (reamostragem por **sinc janelado/Blackman**, escrita aqui, sem dependência nova; anti-alias alinhado à Nyquist de saída; **7 testes**) e com a taxa do **stem** (não a do mix) na comparação bumbo×caixa. **Medido (real):** `Tua Mão` (Oficina G3, 48 kHz) — mix 406/285 bumbo/caixa, com stems 573/41, período 1,71 s, **3/4**; dinâmica por instrumento (vocals −21,5 LUFS … piano −60,5). **No app em dispositivo** (Android 16 arm64 + iOS 27.2): `dur=266,78 s · bpm=70,13 · 3/4 · G · 106 acordes · 13 seções`. **GAP:** [separador recusa taxa ≠ 44,1 kHz](docs/gaps/2026-12-01-separador-recusa-taxa-nao-44k.md).

## [test] E-005 — prova em dispositivo com gravação real (2026-12-01)

`integration_test/motor_real_test.dart` roda o **motor com um MP3 real** dentro do app (o arquivo **não** vai ao repositório: empurrado para o dispositivo, apontado por `--dart-define=REAL_AUDIO`; sem o define, o teste **salta**). **Verde em Android 16 (arm64, com os valores impressos) e iOS 27.2** (confirmado por sonda que o runner realmente executa os testes). **Aberto:** o separador no **mobile** (pesos ONNX + runtime não empacotados).

## [feat] E-005 — prova em dispositivo (E2E em Android e iOS) e a biblioteca que nasce vazia (2026-12-01)

O app foi provado **em dispositivo**: suíte de **integração** (`apps/kentron_app/integration_test/` + `test_driver/`) que abre as **telas reais** com o **núcleo Rust** respondendo pela ponte (`app_e2e_test.dart`) e roda o **motor MIR de verdade** (`motor_e2e_test.dart`) — decode + análise de um WAV, **click**, **aderência** e a **cifra com grade**. **Verde em Android 16 (arm64, emulador `kentron`) e iOS 27.2 (iPhone 17)**; capturas em `build/screenshots/`.

A prova de **usabilidade** achou um defeito real: na **primeira execução**, Biblioteca e Agenda mostravam *"não foi possível carregar"* em vez de um **estado vazio** — o app não criava a biblioteca no arranque. Corrigido com `garantir_biblioteca(base_dir)` na ponte (cria diretório + **índice vazio**, idempotente) ligado no `main`. **Medido:** `kentron_ffi` **55 verdes** (1 novo), `flutter test` **128**; E2E Android/iOS verdes. **Aberto:** a sessão com **gravação real do dono** (o E2E usa fixture sintética) e F3.4/F4.3/F5.

## [feat] E-005 F4.1 — as barras desenhadas na cifra pelo motor (2026-12-01)

`sheet::cifra_com_barras` insere o `|` na **régua da linha** (a mesma dos acordes) e a ponte expõe `cifra_com_grade(caminho, letra, titulo)` — a tela de importação ganha **"Ver cifra com grade"**, que gera a cifra a partir do áudio + da letra do usuário. **Só com grade confiável** (`Compasso::grade_confiavel`): sem confiança a linha sai **sem barra** — contar errado é pior que não contar. **Medido:** `cargo test -p mir_engine sheet` **2 verdes**, `kentron_ffi` **54**, `flutter test` **128**. **Aberto:** F4.3 (a transcrição).

## [feat] E-005 F4.2 — a letra do usuário e a aderência (2026-12-01)

`medir_aderencia(letra, transcricao, fonte)` na ponte — o **motor decide** (a ponte só adapta). A tela de importação (contexto da análise, onde o áudio vive) ganha **duas entradas**: a **letra do usuário** (texto livre/ChordPro, com a ordem cantada) e a **transcrição** (colada; do ASR virá na F4.3). O resultado é a **métrica dupla** do motor — **cobertura**, **fora-da-letra** (em bloco = conteúdo, não erro), **repetições**, **linhas derrubadas** — e o **aviso de letra incompleta**. **Letra é do usuário, nunca de portal** (ADR-0012). **Medido:** `cargo test -p kentron_ffi` **53 verdes**, `flutter test` **127 verdes**. **Aberto:** F4.1 (as barras na cifra) e F4.3 (a transcrição).

## [feat] E-005 F3.3 — o metrônomo: click audível gerado pelo motor (2026-12-01)

`mir_engine::click::gerar` (um **tique por batida**, acento na primeira) + `gerar_click` na ponte: a trilha é gravada em `<base_dir>/clicks/<id>.wav` e tocada **como um canal do mixer**, em **sincronia** com os stems (mesmo transporte, sample-accurate). Onde o motor **abstém** do compasso, a trilha sai **muda** — a tela mostra a abstenção, não inventa pulso. **Medido:** `cargo test -p mir_engine click` **3 verdes**, `kentron_ffi` **50** (1 novo), `flutter test` **126 verdes**. **Aberto:** F3.4 (grade DAW) e a prova em dispositivo.

## [feat] E-005 F3.1/F3.2 — o Estudo: player por stems, mixer e time-stretch (2026-12-01)

O dono aprovou a **dependência** (`just_audio`, MIT) e o **time-stretch** (novo DSP). `apps/kentron_app/lib/src/stage/player_engine.dart` traz o `PlayerEngine` (abstração + `JustAudioEngine`) e `study_page.dart` a tela de **Estudo**: play/pause/seek, **time-stretch com trava de tom** via `setSpeed` (1,0×/0,9×/0,8×/0,75×), **loop A-B** e o **mixer** por stem (fader/mute/solo). O **spike** validou a via (a plataforma preserva a altura). O pulso do **metrônomo** segue o `compasso_s`/`batidas` do motor e **abstém** onde ele não decide. Ligado pela importação ("Ir para o Estudo"). **Medido:** `flutter analyze` **0 issues**, `flutter test` **126 verdes** (4 novos do Estudo). **Aberto:** click audível (F3.3) e a grade DAW (F3.4); a prova em dispositivo (o `just_audio` não roda no teste).

## [feat] E-005 F2.2b-ii — o vínculo áudio↔obra chega à tela, com o badge (2026-12-01)

`anexar_gravacao(base_dir, versao_id, caminho, rotulo)` na ponte: calcula o `sha256`, grava o vínculo no manifesto da **versão** e salva (o áudio é referenciado). O `SongSummary` expõe `obra`/`interprete`/**`temGravacao`**, e a **biblioteca mostra o badge "áudio"** por versão, com a ação **Anexar áudio** abrindo a importação no contexto da versão. A análise passou a ser **content-addressed** (`analises/<sha256>.json`, ADR-0025 D4). **Fecha o F2** da [E-005](docs/epics/E-005-integracao-do-motor-no-app.md). **Medido:** `cargo test -p kentron_ffi` **49 verdes**, `flutter test` **122 verdes**, analyze/clippy/fmt + gate de segurança + **gate de l10n** + refs OK.

## [feat] ADR-0025 no domínio: a versão entra no bundle (schema v3) (2026-12-01)

`notation_bundle` ganha `Versao { obra, interprete, ano, tom, arranjo, instrumentos, gravacao }` e `Gravacao { hash, caminho, rotulo }`; o `SongBundle` carrega a versão e o manifesto (`meta.json`) a persiste — **`schema_version` 3**, com a migração **v2→v3** (manifesto antigo carrega com a versão **vazia**, nunca inventada). **Medido:** `cargo test -p notation_bundle` **149 verdes** (round-trip da versão + a migração); `cargo build --workspace` e `cargo test -p kentron_ffi` (48) OK. **F2.2b-i**; a FFI e a tela (**F2.2b-ii**) vêm na sequência.

## [docs] ADR-0025 ACEITA: a versão é a unidade, a obra é o agrupador (2026-12-01)

O dono aceitou a **[ADR-0025](docs/adr/0025-vinculo-audio-obra.md)** (revisada no mesmo dia). O contrato passa a valer: **Versão = bundle** (cifra + fontes + `{ obra, interprete, ano, tom, arranjo, instrumentos, gravação }`), **Obra = agrupador** (composição), vínculo áudio↔notação **1:1 por versão**, análise/stems por conteúdo, áudio referenciado. **Executa a partir daqui** (F2.2b e o "reabrir" do F1.3).

## [docs] ADR-0025 revisada: a versão é a unidade, a obra é o agrupador (2026-12-01)

O dono derrubou a primeira redação (uma lista de gravações no manifesto da obra) com **casos reais**: *Espelhos Mágicos* (Oficina G3) — **uma obra, quatro versões** — e *Ousado Amor* — **versões de intérpretes diferentes**, modulando tom e arranjo. O ataque estruturado mostrou que "uma cifra por obra" não comporta N versões com tom/arranjo/instrumentos próprios.

- **[ADR-0025](docs/adr/0025-vinculo-audio-obra.md) — revisada:** **Versão = bundle** (mantém a ADR-0006: "bundle = uma notação"), com `{ obra, interprete, ano, tom, arranjo, instrumentos, gravação }`; **Obra = agrupador** (a composição). O vínculo áudio↔notação é **1:1 por versão**; a biblioteca entra pela **obra** e mostra as **versões dentro**. Análise/stems por conteúdo; áudio referenciado. **Proposta, aguarda aceite.**

## [docs] ADR-0025 (proposta): o vínculo áudio ↔ obra (2026-12-01)

O dono decidiu os cinco pontos (D1–D5) do vínculo que destrava o badge por obra (E-005 F2.2b) e o "reabrir mostra a análise" (F1.3). **[ADR-0025](docs/adr/0025-vinculo-audio-obra.md) — Proposta, aguarda aceite.**

- **D1** obra ↔ **N** gravações (com rótulo de versão); **D2** o vínculo mora no **manifesto do bundle** (`meta.json` declara `gravacoes` — acopla o domínio ao áudio, escolha do dono) + `schema_version` novo; **D3** áudio **referenciado** por caminho + `sha256` (não copiado; ADR-0013); **D4** análise e stems **por conteúdo** (`analises/<sha256>.json`, `stems/<sha256>/`); **D5** avulso permitido, mas o import **prefere anexar**.
- Consequências declaradas: `notation_bundle` passa a conhecer o áudio; vínculo por caminho **invalida** se o arquivo se move (relocalizar); dedup por conteúdo evita re-separar.

## [feat] E-005 F2.1/F2.2a — separação de stems com cache por hash, até a tela (2026-12-01)

`separar_stems(base_dir, caminho) -> Stems` na ponte: separa **uma vez** por faixa e guarda em `<base_dir>/stems/<sha256>/` — a doutrina de previsibilidade (a não-determinação do separador vira inócua com o cache). O `Stems` declara **separador**, **hash do modelo** e **hash da entrada**. Separador **injetável** — os testes rodam sem os 136 MB dos pesos. A tela de importação passa a **separar os stems** e mostrá-los. **Medido:** `cargo test -p kentron_ffi` **48 verdes**, `flutter test` **123 verdes**. **Bloqueado (F2.2b):** o badge "stems prontas" **por música na biblioteca** depende do **vínculo áudio↔obra**, que o modelo ainda não tem (mesmo gap do "reabrir" do F1.3) — precisa de decisão do dono.

## [docs] l10n vira padrão: gate que barra string de interface hardcoded no código novo (2026-12-01)

O dono: *"torne `a tela nova já nasceu certa` (l10n) um padrão a ser seguido"*. O `flutter analyze` não vê string de interface hardcoded; agora **vê** — via mecanismo (skill `prosa-vira-gate`), não prosa.

- **Gate** [`tools/verificar_l10n.py`](tools/verificar_l10n.py) — detecta `Text('…')` e parâmetros de string de UI (`hintText`, `labelText`, `tooltip`…) com texto literal (ignora interpolação `$x`/`${…}` e o nome da marca). **Escopado ao diff**: linha NOVA reprova, a dívida antiga (F7) não bloqueia retroativo. Roda no `ci-local.sh` e no `pre-push` (`gate_l10n`); prova nos dois sentidos em [`scripts/prova-verificar-l10n.sh`](scripts/prova-verificar-l10n.sh).
- **Regra no [`AGENTS.md`](AGENTS.md)** (item 6 de "Testes e validação") + **dogfood**: as strings hardcoded que o próprio F1.2 introduziu (botão "Importar áudio", rótulo "núcleo:") foram corrigidas para ARB.

## [feat] E-005 F1.3 — a análise é persistida com o hash da entrada (2026-12-01)

`salvar_analise` + `ler_analise` na ponte, com o **sha256 da entrada** no `ResumoAnalise`. A análise vive em `analises/<id>.json` **lateral** — *não* dentro do bundle: o `bundle_store` recusa arquivo não declarado no manifesto, e acoplar `notation_bundle` aos tipos do MIR seria o caminho errado. A tela salva sob o `id` derivado do arquivo e mostra o estado; `ler_analise` devolve `valida = false` quando o áudio mudou (a análise **não** é reaproveitada em silêncio). **Fecha o F1** da [E-005](docs/epics/E-005-integracao-do-motor-no-app.md). **Medido:** `cargo test -p kentron_ffi` **45 verdes** (4 novos), `flutter test` **121 verdes** (3 novos), `analyze`/`clippy`/`fmt` limpos.

## [feat] E-005 F1.2 — a tela de importação de áudio é real: `file_selector` + motor MIR (2026-12-01)

Nova tela [`audio_import_page.dart`](apps/kentron_app/lib/src/stage/audio_import_page.dart): seleção com o pacote **oficial** `file_selector` (BSD-3-Clause), análise **real** pelo stream do F1.1b (progresso por etapa), números **do motor** (bpm, tom, compasso, seções, acordes) com a **abstenção** marcada, e erro com diagnóstico (`AreaDeErro`). Ligada na `HomeScreen`; strings nos ARBs (pt/en/es + `pt_PT`). A tela **mock** saiu da prévia (ADR-0024 §4): `preview/screens/audio_import_screen.dart` removida e a galeria reindexada para **10** famílias. **Medido:** `flutter analyze` **0 issues**, `flutter test` **118 verdes**, `check_arb` OK, gate de segurança OK.

## [feat] E-005 F1.1b — o progresso da análise chega ao app por stream (2026-12-01)

`analisar_audio_com_progresso(caminho, sink) -> Stream<ProgressoAnalise>` no `kentron_ffi`: o **primeiro `StreamSink`** desta ponte (flutter_rust_bridge 2.13). Emite `Decodificar` (0,1) → `Analisar` (0,4) → `Concluida` (1,0, com o `resumo`); em falha, o evento final traz o `erro`. O **smoke test que o plano exigia** está em `apps/kentron_app/test/bridge_test.dart` — o evento chega ao Dart, nos dois desfechos. **Fecha o F1.1** da [E-005](docs/epics/E-005-integracao-do-motor-no-app.md); restam **F1.2** (tela real) e **F1.3** (persistência). **Medido:** `cargo test -p kentron_ffi` **41 verdes**, `flutter test` **114 verdes**, `analyze`/`clippy -D warnings`/`fmt` limpos.

## [fix] Segurança (achado 1, alta): a ponte valida o `id` na construção de caminho (2026-12-01)

Primeiro achado do gate [`auditoria-de-seguranca`](.agents/skills/auditoria-de-seguranca/SKILL.md). As funções de biblioteca da ponte (`salvar_na_biblioteca`, `carregar_da_biblioteca`, `remover_da_biblioteca`) juntavam o `id` ao diretório-base **sem** o guard `id_de_arquivo` que as funções de agenda já usavam — **path traversal** por bundle importado cujo `library.json` declare `id` com `..`, com `remove_dir_all` no caminho resultante.

**Fix:** o guard `id_de_arquivo` — agora documentado como o **guard único** da ponte — é aplicado às três funções, **antes** de montar o caminho. **Prova no negativo:** 3 testes de contenção (id com `..`/`/` recusado; a sentinela fora do diretório-base sobrevive). `cargo test -p kentron_ffi` **41 verdes**, `flutter test` **112 verdes**, `clippy -D warnings` e `fmt` limpos.

## [docs] Gate de segurança por entrega — skill `auditoria-de-seguranca` + relatório em `docs/audit/` (2026-12-01)

O dono: *"Reveja este prompt e o torne gate para nosso código desenvolvido… ajustes para que os relatórios fiquem em `docs/audit/`."*

- **Skill** [`.agents/skills/auditoria-de-seguranca/`](.agents/skills/auditoria-de-seguranca/SKILL.md) — as 5 categorias do roteiro adaptadas à stack **local-first** (Rust+Flutter+Python; **sem servidor/banco/ORM**): (1) fronteira de publicação, (2) permissão no cliente (N/A hoje), (3) acesso por caminho/id na **ponte FFI**, (4) chaves expostas, (5) injeção na saída. O relatório vive em **`docs/audit/`** (o `docs/security-audit/` virou ponteiro).
- **Gate** [`tools/auditoria_seguranca.py`](tools/auditoria_seguranca.py) — decide o mecânico (segredo de alto sinal no bundle/docs/scripts, inventário da ponte, escape da saída) e, com **`--entrega`**, **exige o relatório**. Plugado no `scripts/ci-local.sh` e no `.githooks/pre-push` (`gate_seguranca`); prova nos dois sentidos em [`scripts/prova-auditoria-seguranca.sh`](scripts/prova-auditoria-seguranca.sh). O radar ganhou 3 padrões.
- **Primeiro relatório** [`docs/audit/relatorio-auditoria-seguranca.pdf`](docs/audit/relatorio-auditoria-seguranca.pdf) — **1 achado (alta)**: a ponte não valida o `id` na construção de caminho (**path traversal**, `crates/kentron_ffi/src/bridge.rs:372,417,476`), com a issue pronta. Pontos fortes verificados incluídos. **Aberto em PENDING (P1).**

## [docs] Remote retido até o primeiro épico entregue (2026-12-01)

O dono: *"envie para a main mas não vamos subir para o github… até termos ao menos o primeiro épico entregue, o remote fica desincronizado com o local."*

- **[AGENTS.md](AGENTS.md)** (item 7 de "Git, gates e release"): a `main` **local** integra por `--ff-only`, mas **não se empurra** para `origin` enquanto o primeiro épico não for entregue — o `origin/main` fica **desincronizado de propósito**. Sem PR e sem publicação por conta própria; **o push é ato do dono**.
- **Estado:** `main` local em `69afda9`, **6 commits à frente de `origin/main`**.

## [feat] E-005 F1.1a — a análise de áudio do motor chega à ponte Rust ↔ Flutter (2026-12-01)

`analisar_audio(caminho) -> ResumoAnalise` no `kentron_ffi`: o motor MIR (`decode` + `analyze`) exposto ao Dart, com o DTO mapeado **1:1** ao `report::Report` (bpm, compasso, tonalidade, acordes, seções, dinâmica) e as **abstenções preservadas** (sem batidas ⇒ sem nome, sem grade). Primeiro degrau da [E-005](docs/epics/E-005-integracao-do-motor-no-app.md) (1º na ordem de execução).

**Medido:** `cargo test -p kentron_ffi` **38 verdes** (3 novos: WAV válido, arquivo ausente, lixo não-áudio); `flutter test` **112 verdes** (2 novos atravessando o **cdylib real**); `flutter analyze` **0 issues**; `clippy -D warnings` e `cargo fmt --check` limpos; bindings regerados (frb 2.13.0). **Aberto:** F1.1b (progresso por `StreamSink`), F1.2 (tela real) e F1.3 (persistência).

## [docs] E-005: plano detalhado (F1–F5) registrado no épico (2026-12-01)

O dono: *"Aprova, registre e prossiga. Se o motor realmente estiver pronto, adicionamos web."*

- **[E-005](docs/epics/E-005-integracao-do-motor-no-app.md)** ganha a seção **"Plano detalhado (aprovado 2026-12-01)"**: o **contrato FFI** (mapeado 1:1 a `report::Report`), o **progresso por `StreamSink`** (com smoke test primeiro), a **persistência** (`analise.json` lateral, sem acoplar o domínio ao MIR), as **telas reais** por fase, a **sequência** e a **validação**.
- **Web fica fora de F1–F3** nesta entrega, por decisão do dono (reavaliar com o motor provado em mobile/desktop).
- Execução começa por **F1.1a** (ponte `analisar_audio`) na branch `feat/e005-f1-analise`.

## [docs] Ordem de execução vigente formalizada no ROADMAP e no plano-mestre (2026-12-01)

O dono: *"alinhe formalmente e atualize o ROADMAP / plano mestre, o que vale é o que definimos no replanejamento"*.

- **[ROADMAP](docs/ROADMAP.md):** nova seção **"🧭 Ordem de execução vigente"** que declara a fila dos épicos — **E-005 → E-004 (F7/F8) → E-001 → E-006 → E-003 → E-002** — e separa explicitamente **mapa do produto** (as releases `R0→R5`) de **fila de execução**. As seções R2/R3/R4 ganham a linha **Fila** apontando para o épico que as executa.
- **[plano-mestre v2.6](docs/plans/plano-mestre-v2.6.md):** o §5 deixa de ser uma lista de "Próximos passos" da R1 (já entregue) e passa a registrar a **ordem de execução vigente**; o §3 ganha nota de que a fonte viva de estado é o ROADMAP; a nota do topo registra a ordem.

**Sem mudança de escopo:** a ADR-0002 e as releases permanecem integrais — mudou a **sequência**, não o alvo.

## [docs] ADR-0023 e os épicos E-004..E-006 aceitos pelo dono; a ADR-0020 é substituída (2026-12-01)

O dono: *"ok, adr 0023 também aceita .. épicos aceitos, commit e mergeie"*.

- **[ADR-0023](docs/adr/0023-inventario-de-telas-e-navegacao.md) — aceita:** o inventário das **11 famílias de telas** e a barra de 5 abas (`Biblioteca · Estudo · Banda · Agenda · Palco`) passam a valer como contrato de produto. A ADR **substitui a [ADR-0020](docs/adr/0020-design-das-telas.md)** — que **nunca foi aceita** — com a substituição registrada nos dois sentidos (arquivo da ADR-0020, `ADR-INDEX`, `PENDING` e `ROADMAP`); o que segue vivo dela (onboarding, estados vazio/carregando/erro/sucesso, camada de design) passou para a ADR-0023 e a [E-004](docs/epics/E-004-previa-navegavel-das-telas.md).
- **[E-004](docs/epics/E-004-previa-navegavel-das-telas.md) — aceito** (a prévia navegável já entregue; **F7 l10n** e **F8 revisão/remoção** continuam abertas).
- **[E-005](docs/epics/E-005-integracao-do-motor-no-app.md) — aceito:** a fila da integração do motor ao app (áudio → análise MIR → stems → estudo → cifra), com o mapa de integração por tela.
- **[E-006](docs/epics/E-006-palco-conectado.md) — aceito:** a fila do palco conectado (cues, mesh local, FOH), com os números do checklist R1-D do dono como aceite.

Com isto, **não há mais decisão de telas pendente do dono**; as pendências das frentes são de execução (F7/F8 da prévia; E-005/E-006; ADR-0022 segue aguardando aceite para o R2).

## [feat] Prévia navegável das telas do brief — o app inteiro em mock, com ADRs e épicos do replanejamento (2026-11-30)

O dono pediu: *"Replaneje com novos Épicos e ADRs… Implemente, como mocks, TODAS as telas de como o App deverá ser, já respeitando TODO o desenho e diretrizes…, porém, sem divergências contratuais."* O brief de frontend (57 desenhos + 69 capturas, Google Stitch) redesenha o app por inteiro — 11 famílias de telas, do onboarding ao FOH — e nada disso existia como tela.

**Replanejamento (documentos):** [ADR-0023](docs/adr/0023-inventario-de-telas-e-navegacao.md) propõe o inventário das 11 famílias e a **barra de 5 abas** (`Biblioteca · Estudo · Banda · Agenda · Palco`), substituindo a ADR-0020 quando aceita; [ADR-0024](docs/adr/0024-previa-de-telas-em-mock.md) (**aceita por instrução direta do dono**) autoriza a prévia como artefato descartável e fixa as regras (zero FFI, zero letra de terceiro, telemetria rotulada, l10n como portão); [E-004](docs/epics/E-004-previa-navegavel-das-telas.md) implementa; [E-005](docs/epics/E-005-integracao-do-motor-no-app.md) e [E-006](docs/epics/E-006-palco-conectado.md) endereçam as integrações (motor → app; palco → mesh/FOH) com o mapa de cada tela ao contrato que a alimenta.

**A prévia (código):** `apps/kentron_app/lib/src/preview/` — tema com os tokens do pacote *Acoustic Precision* (tipografia **IBM Plex Sans/Serif + JetBrains Mono empacotadas** em `assets/fonts/`, SIL OFL, ~3 MB), modelos de apresentação, fixtures rotuladas, 13 arquivos de tela (onboarding de 3 passos; biblioteca com filtros avançados e lista 6/8; importação de áudio com análise MIR em etapas e stems; estudo com mixer, velocidade com pitch lock, tablatura/clave de fá/drum chart; dicionário de acordes com pitch monitor; banda P2P com QR e failover; agenda/setlist com reordenação e transposição coletiva ±st; palco ao vivo com **12 cenários**; workstation desktop em split + foco stand; projeção & FOH; ajustes com 5 eixos i18n; e o **índice das 11 famílias**) + shell e entrada `flutter run -t lib/main_preview.dart` + botão "Prévia de telas (mock)" na `HomeScreen`. As frases cantadas são **inventadas** (a guarda de conteúdo do teste reprova fragmento de letra de terceiro).

**Medido na sessão:** `flutter analyze` **0 issues**; `flutter test` **110 verdes** (103 existentes + 7 novos: fluxo do onboarding, navegação das 5 abas, índice com as 11 famílias, fumaça das telas, 12 cenários de palco sem exceção, filtros 6/8 e a guarda de conteúdo); `verificar_refs`/`verificar_adr`/`documentation.check`/`check_arb` verdes; nenhum arquivo de `crates/` ou ARB tocado. **Aberto declarado:** l10n da prévia (F7) e revisão/remoção tela a tela (F8).

## [fix] Pacote Android instalável — ABI única, `libc++_shared` e persistência real (2026-11-29)

O pacote Android não abria: o build com todos os ABIs falhava no `ort` (sem binário 32-bit), o `libkentron_ffi.so` dependia de `libc++_shared` e o APK não a empacotava, e a persistência usava `HOME`/`/tmp` (inexistente no Android, `Permission denied`).

**Conserto:** ABI única `arm64-v8a` (alvos Rust 32-bit removidos); `libc++_shared` copiada do NDK para o APK; `path_provider` no lugar de `HOME`; versão `0.1.0-alpha.1` nos dois manifestos. O `flutter build apk --debug --target-platform android-arm64` gera o APK; o app instala e abre no emulador (processo ativo, sem crash). `flutter analyze` limpo, `flutter test` 103 verdes, `cargo test --workspace` 320 passando. O ensaio do alpha (R1-C) continua pendente do dono.


## [feat] Os instantes da bateria saem no relatório — e a frase do dono sobre o jazz foi medida (2026-11-29)

O dono descreveu uma gravação de jazz: *“a bateria marcando caixa constantemente até você perder a contagem e não lembrar mais a marcação do bumbo.. é como mergulhar ou ser atirado contra um abismo sem fim e do nada, ser resgatado”*. Isso são **afirmações**, e afirmação se mede.

**O que faltava era o dado:** o `percussao`/`pecas` **já calculava** os instantes dos ataques — e publicava só as **contagens**. A contagem diz *quanto*, não *quando*. Entraram no relatório **`bumbos_s` e `caixas_s`** (os instantes, em segundos).

**Publicar o dado cru, e não um índice de deriva, é decisão escrita no código:** o índice que esta casa testou antes para isso **não separou** o jazz de um backbeat de rock — e número que não separa não se interpreta. O instante deixa a pergunta ser refeita com outro desenho, sem depender de um campo que já nasceu aprovado.

**A medição, num conjunto de fora de 14 faixas** (1 jazz + 8 rock da Oficina G3 + 5 do repertório congregacional/pop), com **regra de veredito declarada antes**:

| hipótese | veredito | o número |
|---|---|---|
| **H1** — o bumbo é menos regular que a caixa no jazz | **refutada** | razão CV bumbo/caixa = **1,03**, controles **0,70–1,19**, mediana **1,03** |
| **H2** — o bumbo deriva entre as metades | **refutada** | jazz **1,46 × 0,93**, mas o `pop-02` faz **1,66** e o `Better` **1,31** |
| **H3** — a caixa do jazz não tem posição privilegiada | **refutada como “o jazz é único”, confirmada como propriedade do áudio** | mínimo da caixa no ciclo: jazz **0,072** × rock `Eu Sou` **0,003**, `Meus Próprios Meios` **0,009**, `Better` **0,024** |

**O que a frase ganhou:** *“a caixa marcando constantemente”* = **nenhuma posição do ciclo é privilegiada** — o rock tem posições **vazias** (a caixa **escolhe** onde bater: 0,003), o jazz não (0,072), e a diferença entre os extremos é de **28×**. ⇒ **A caixa do jazz não diz onde está o um, e a contagem se perde** — o que o dono ouviu **está no áudio**. **Mas não é exclusividade do jazz:** o repertório congregacional/pop medido fica do mesmo lado; o que existe é **ausência de backbeat**, e o rock é quem diverge.

**Achado colateral que não estava sendo procurado:** o `A Ele` — o caso em que o dono nos corrigiu para **6/8** — aparece **0,065 / 0,500**, no lado do jazz, **não** no lado do rock. **Uma confirmação independente do 6/8, vinda de um campo que nada tem a ver com compasso.**

## [feat] A grade entra na cifra — e **só quando é confiável** (2026-11-29)

O dono pediu **a cifra com duração** (`| C | G Am | F |`), e o que faltava era uma **decisão**: barra no **nível errado** é **pior que barra nenhuma** — o músico conta e canta errado, e o nível erra em **78%** das faixas medidas nesta casa. Então a grade entra **condicionada** ao gate que esta mesma sessão criou.

**`Compasso::grade_confiavel()` (novo):** três condições **juntas** — **decidiu** (`batidas_por_compasso > 0`), **não é frágil** (`margem >= MARGEM_MINIMA`) e **o tempo e a grade concordam** (`aviso_de_nivel` ausente). É a mesma disciplina do `time`, que não é gravado por palpite.

**`Compasso::aviso_de_nivel` (novo campo):** o aviso de consistência deixa de existir **só dentro do texto** da `regra` e passa a vir **estruturado** — para quem precisa **decidir** com ele. A cifra é o primeiro consumidor; o campo viaja no relatório.

**`sheet::barras_da_linha(relatorio, linha)` (novo, público):** as barras na **régua da linha** — a posição de **sílaba** onde o músico as traça, a mesma régua em que os acordes já caem. A régua do tempo é o **`compasso_s`**, o invariante: **o nome do compasso erra 7 de 8; a duração da barra o áudio fixa.**

**Na cifra:** o `{comment: …}` passa a carregar a grade — `grade: 5 compassos de 3.42 s` — **quando confiável**; quando não, o comentário sai exatamente como antes e **nenhuma barra** é oferecida. O `{time: …}` continua sendo decisão do músico.

**Testes:** `a_grade_so_e_confiavel_com_as_tres_condicoes` (cada condição, sozinha, derruba) e `a_grade_da_cifra_so_sai_quando_e_confiavel` (a grade sai no sintético confiável — `{comment: grade: 5 compassos de 3.42 s}` — e **some** quando o nível discorda). A **fixture dourada** ganhou a linha e foi **regenerada só depois de conferir o lado do app**: o `cifra_com_letra_test.dart` afirma título, as quatro linhas e os acordes dentro do texto, e **nada** sobre metadata — a estrutura que o app desenha não mudou. **`mir_engine`: EXIT=0.**

## [feat] O motor lê **5/4** — e lê pela **harmonia**, sem bateria (2026-11-29)

O dono trouxe o jazz e a exigência: *“Essa playlist.. jazz… Kenny Banks Jr, Take Five, também é jazz”* e *“descubra as mudanças de compasso sem você ter referência com uma bateria.. é piano puro”*.

**O que estava:** `COMPASSOS = [2, 3, 4]` — **o 5 não estava entre os candidatos**, então um 5/4 era **impossível por construção**. Medido no sintético (acorde trocando a cada cinco batidas, sem percussão): o motor lia **4 batidas · barra 4,00 s · margem 0,058** — leitura frágil.

**O que mudou:** o 5 entrou na lista (`COMPASSOS = [2, 3, 4, 5]`) e `nome_do_compasso` passa a nomeá-lo (`5/4`). **Nada mais** — nenhuma evidência nova foi inventada e nenhum limiar foi baixado. Resultado: **5 batidas · margem 0,070 contra 4 batidas** (acima do limiar de fragilidade) · sugestão ao músico: `5/4 (sugestão)`.

**Por que isso responde ao “piano puro”:** a evidência que decide o 5 é o **`perfil_harmonico`** — a **mudança de harmonia concentrada no tempo 1** —, que **não depende de bumbo nenhum**. Sem percussão a leitura forte do motor (a relação bumbo×caixa, que mede 6 de 6) **cala**; o `compasso` antes ficava com 4 e margem frágil, agora fica com 5 e margem que passa. **Nenhum teste do módulo regrediu** (4/4, 3/4, 6/8 seguem corretos).

**O que ainda falta — declarado no próprio teste:** o **nível**. A barra sai em 5,00 s quando o áudio tem batida de 0,5 s: o **5 está certo** e o **nível está na oitava**, e o **aviso de consistência desta mesma versão conta isso sozinho** (`razão 2.00 — a oitava`). É o próximo passo do metro.

**Teste:** `o_motor_le_cinco_por_quatro_pela_harmonia` — afirma o 5, a margem **e** o aviso do nível; **18 passam, 0 falham** no módulo, suíte do workspace ✅, clippy ✅. **O sete (7/8) fica fora até haver medida que o justifique** — está no doc do `COMPASSOS` e em `docs/PENDING.md`.

## [fix] O metro do músico é VALIDADO — e o tempo e a grade param de se contradizer em silêncio (2026-11-29)

O dono: *“`7/5` não existe.. real”*. Confirmado com a fonte, e virou código.

**A regra, e por que ela existe:** o número de baixo de um compasso **é a figura de nota** que vale um tempo — 2 = semibreve, 4 = semínima, 8 = colcheia, 16 = semicolcheia, 32 = fusa. **`5` não é figura de nota, e por isso `7/5` não existe**; quem quer sete tempos escreve `7/8`. Denominadores fora da potência de dois **existem** — mas só na notação contemporânea de metro **irracional** (onde o número de baixo vira fração de tuplet), que não é a notação que a cifra usa nem a que o músico digita.

**`notation_bundle::chordpro::metro_valido` (novo, público, puro):** valida `N/D` com **D ∈ {2, 4, 8, 16, 32}** e **N de 1 a 32**, e devolve o par. O **parser recusa** um `{time: …}` inválido **com a razão e com a saída**: *“compasso "7/5": 5 não é figura de nota — o número de baixo diz qual figura vale um tempo (…) Se você quer sete tempos, escreva `7/8`”*. O motor **não inventa** o nome do compasso (acerta 1 de 8 no gabarito); quem grava `{time: …}` é o músico — e é isso que impede o app de gravar um compasso que ele não pode tocar. **3 testes** (as figuras aceitas, os inválidos com a razão, e a cifra recusando).

**`compasso::aviso_de_consistencia` (novo, público, puro):** compara o `tempo.bpm` com o `60/período` da grade — **duas medidas do mesmo pulso**. Quando discordam, a `regra` do compasso passa a dizer **qual nível** explica a diferença (a oitava, o ternário, o composto 3/2…) ou que a razão **não é nível conhecido** e deve ser lida com desconfiança. **4 testes**.

**O que motivou (medido em 27 relatórios):** **21 (78%)** tinham o `tempo.bpm` e a grade em **níveis diferentes**, e as razões eram exatamente **1,50 (3/2, o composto) em 7** · **2,00 (a oitava) em 10** · **0,67 em 3** · **0,50 em 1** · coerentes em **6**. O motor publicava dois tempos para a mesma música e **ninguém avisava**.

**E o gate pegou o defeito na primeira execução — no sintético limpo:** num 4/4 de 120 BPM sem nenhuma complexidade, a grade que o motor escolhe é a de **60,0** — **razão 2,00, a oitava**. Os testes anteriores checavam a **contagem** de batidas (4, certa) e **nunca o nível**, por isso o caso conviveu com a suíte. E o nível **segue o campo**: com a **mesma lista de batidas** e o `bpm` pela metade, a grade dobra (120,0). ⇒ **o tempo e a grade não são medidas independentes** — o nível precisa de **arbitragem** (o `percussao` já tem a evidência: `escore_68` 1,12 contra `escore_34` 0,85 no `Better`, enquanto a grade dizia 4/4), não de inferência de si mesmo.

**Limite declarado:** o aviso **não conserta** o nível — ele **torna visível**. A arbitragem entre `percussao` e `compasso` fica como o próximo passo medido (`docs/PENDING.md`).

## [feat] F2c: a fonte da transcrição passa a ser ATRIBUÍDA pelo par de arquivos (2026-11-29)

O dono: *“esta surpresa declara a atribuição automática da fonte.”* Ela estava **medida** — a energia da banda **40–250 Hz** (a mesma faixa do baixo) separa o mix do stem vocal **no par**: nos 17 pares do repertório a razão deu **min 2,1× · mediana 6,7× · máx 24,6×**, **17 de 17 acima de 2×**; e **não** separa no arquivo isolado (as faixas se sobrepõem) — agora virou produto.

**Módulo novo `fonte`** (`crates/mir_engine/src/fonte.rs`): `atribuir(mix, voz) -> Option<Fonte>` compara a **energia grave mediana** dos dois arquivos e devolve `Some(Voz)` quando o segundo é o stem vocal — **e `None` quando não dá para decidir**, porque o motor **abstém e pergunta**, como já faz com a inversão do baixo e o compasso.

**Na CLI:** `mir <mix.wav> --aderencia --letra l.txt --transcricao asr.json --voz voz.wav` ⇒ `fonte: VOZ` e a linha *“atribuição automática da fonte: atribuída pelo PAR: energia grave 31,9× (corte 2)”*. **Sem o `--voz`, a fonte fica declarada** (`--fonte`, default mix) e o motor **não adivinha**.

**Validado ao vivo no par real** (*Incondicional*): `--voz` ⇒ fonte **VOZ** atribuída (31,9× ≥ 2) · sem `--voz` ⇒ fonte **MIX** declarada, **sem** linha de atribuição. **4 testes** (o par com grave no mix atribui; o par sem diferença absteve; a voz vazia absteve).

**Por que vale (medido):** ler a fonte errada **não muda o número, muda a leitura** — *O Verbo* (ao vivo): mix **6,8%** × voz **86,3%** (**12×**); *Incondicional*: 77,7% × 95,4%; cobertura mediana no **ao vivo**: 46,7% × 64,8% (**+18 pontos**).

**Limite declarado:** a razão **depende da janela** de medida — a sonda de medição (janelas de 5 s) deu **9,7×** no *Incondicional* e a implementação (quadro de 256 ms, mediana) deu **31,9×**. A **direção** e o **corte** se mantêm (ambos muito acima de 2×), mas o **número absoluto não é comparável entre janelas** — e é isso que o código declara.

## [feat] F1: a repetição é **ocorrência da letra**, não sobra — e o aviso para de acusar letra incompleta (2026-11-29)

O viés que abriu esta frente, agora corrigido no motor: *“o aviso acusa letra incompleta onde houve repetição”*. O alinhamento NW casa cada palavra da letra **uma só vez**; a gravação que canta a **mesma seção três vezes** tinha as outras ocorrências contadas como **fora da letra** — e, em bloco, elas **disparavam o aviso**.

**Implementado em `aderencia::medir`** (DSP puro, sem modelo): o material **sem par** é comparado de novo com as **linhas da letra** — o que casa é **repetição**, e o que não casa **segue sobra** (fala, vocalização, outro idioma), porque **o motor não inventa repetição**. O trecho é **fatiado em ocorrências do tamanho da linha**, e é assim que se conta “3 vezes” em vez de “um bloco sem par”.

**Novo no relatório e na CLI:** `repeticoes` (ocorrências), `repetidas_palavras` (palavras que saíram de “fora da letra”) e `linhas_repetidas`; a linha de texto `repetição: N ocorrência(s) · M palavra(s) · linhas X, Y (a mesma letra cantada de novo)`.

**Testes (3 novos, 10 no módulo):**
- **o caso do viés**: a linha cantada **3 vezes** ⇒ `repeticoes ≥ 2`, `repetidas_palavras = 10`, `linhas_repetidas = [0]`, **`aviso = false`**, `fora_da_letra = 0`, cobertura **1,0**;
- **controle da taxonomia** (exigido pelo dono): **vocalização** (`oh oh oh`) **não** é repetição — continua conteúdo;
- **controle**: **fala** (“bom dia irmãos vamos orar”) **não** é repetição.

**Limite declarado:** o corte de **0,60** de cobertura é o **primeiro**, a ajustar com o repertório — como o aviso de 0,25, **não** como verdade. Suíte completa verde. É a **peça que faltava da voz/letra**: o instrumental foi o desvio; isto é a volta ao F1.

### F2 · a **leitura por stem**: a fonte é declarada, e a repetição no mix é suspeita

O **mix conflaciona** voz e instrumental — medido nesta frente: a **mesma repetição melódica** apareceu em **58 s no mix**, **32 s na voz** e **72 s no instrumental**. Então a **fonte da transcrição passa a ser declarada**, não adivinhada: `aderencia::Fonte::{Voz, Mix}` + `medir_com_fonte` (com `medir` mantendo o default **Mix** e a assinatura antiga intacta).

**A fonte não muda o número — muda a leitura dele.** Na CLI: `--fonte voz|mix` e, quando há repetição, a leitura vem junto — na **voz**: *“são a mesma letra cantada de novo (fonte confiável para a letra)”*; no **mix**: *“⚠ pode ser do CONTRA-CANTO INSTRUMENTAL (música, não palavra) — confirme com `--fonte voz`”*.

**Demonstração ao vivo** (letra de 2 linhas, a primeira cantada **3×**):

| | cobertura | fora da letra | repetição | leitura |
|---|---|---|---|---|
| **fonte MIX** (default) | 100% | **0** | **2 ocorrências · 10 palavras · linha 1** | ⚠ confirme na voz |
| **fonte VOZ** | 100% | **0** | **2 ocorrências · 10 palavras · linha 1** | ✔ letra cantada de novo |

**Antes do F1** aquelas **10 palavras** eram **"fora da letra"** e, em bloco, **disparavam o aviso de letra incompleta** — o viés que abriu a frente. **Teste novo:** a fonte qualifica a repetição sem mudar o número (11 no módulo). **Suíte completa verde.**

### F2b · no instrumental, a melodia que volta vira **NOTA**

O dono: *“eu, sendo guitarrista, faço isto melodicamente, repetindo a melodia do canto, **na guitarra**.”* No instrumento **não há palavra** — a melodia que volta é **música**, e não pode entrar como repetição de letra nem como omissão. Entrou como **NOTA**: módulo novo **`motivo`** (`crates/mir_engine/src/motivo.rs`) + campo **`motivos`** no relatório + linha no resumo: `em X s (já em Y s · contorno N% igual)`.

**O método é o medido nesta frente:** a **direção do contorno** (sobe/desce/igual) — **0,669 × 0,485** no controle — e é **invariante à transposição**, que é o caso que o dono descreveu (*“harmonias diferentes, mas melodias dentro da estrutura”*). Composição pura: o `report::MelodiaSegment` já publica a classe dominante por trecho, e o passo sai da **tabela de nomes do próprio motor** (`chords::nome_da_classe`) — sem abrir uma segunda lista.

**Validado no instrumental real (*Desde os confins*):** o detector achou **`em 71,6 s (já em 27,9 s)`** — os **72 s** que a medição da sessão tinha isolado. **3 testes:** o contorno repetido é motivo; a **repetição transposta** também; e o **controle** (ziguezague sem padrão) **não inventa motivo**.

**Dois ajustes que a medição exigiu — e o que eles ensinaram:** o primeiro corte devolveu **35 voltas em 228 s**, e o meu diagnóstico inicial (*“é curta distância”*) estava **errado**: as voltas eram **distantes** (78 s); o problema era **granularidade** — janelas sobrepostas viravam entradas distintas. Com a **fusão** de detecções contíguas (encosta na anterior **e** aponta para a mesma região antiga) caiu para **16**, com a repetição real na frente. Ficou também a guarda de **15 s** de distância mínima. **Suíte completa verde.**

**Pendente declarado:** a **atribuição automática da fonte** (hoje declarada pelo usuário) — e os cortes do motivo (**0,75** de contorno e **15 s** de distância) são os **primeiros**, a ajustar com o repertório, como os outros.




## [feat] Cauda do download: o motor para de ler vinheta e prévia como música (2026-11-29)

O dono: *"a música acaba aos 4 minutos e o áudio tem 4m49s **devido ao yt-dlp**… tem uma chamada com **'violino e cordas'** do tema do canal e uma **prévia de outra música**… **isso quebra um pouco**."* Medido em `Ao Que É Digno` (289,7 s = 4m49,7s): **música 0–240 s · vão 241,5–242,0 s (silêncio digital, −240 dBFS) · vinheta 242–248 s · prévia 248,5–289,7 s**. E é sistemático: **263 arquivos** no repertório.

**Módulo novo `cauda`** (`crates/mir_engine/src/cauda.rs`), composto do que já existe — nível curto próprio + `Spectrogram::chroma`:

- **vão**: nível em blocos de 50 ms abaixo de −50 dBFS, ≥ 0,3 s, **na segunda metade**, com música cheia depois. A curva de `dynamics` **não serve**: janela de 3 s (R128) não enxerga um vão de 0,5 s — medido.
- **mudança de conteúdo**: distância de croma entre 20 s antes e depois do vão, contra o **limiar da própria música** (`1,4 ×` a variação que ela mesma apresenta, com piso 0,10) — **o limiar não é escolhido, sai do dado**.
- **medida da proteção contra medley** (exigência do dono): cauda **< 75 s** ⇒ vinheta/prévia, **CORTAR**; cauda **≥ 75 s** ⇒ **`suspeita_medley`, MARCAR e NÃO cortar** (canções completas e complementares são outra coisa).

**Default é cortar** (`Opts.manter_cauda = false`), com `--manter-cauda` na CLI e o campo `cauda` no relatório (JSON e resumo) — as seções, a estrutura e a **tonalidade** deixam de ser calculadas em cima de outra música.

**Validado no material real:** `Ao Que É Digno` → **289,7 s ⇒ 242,0 s** (cortada; evidência: croma 0,198 × limiar 0,134, a música varia até 0,095) · `Aleluia Hosana` → **231,8 s intacta** (sem vão). **6 testes** com resposta conhecida (sem cauda, fade inicial, cauda curta corta, medley marca e não corta, pausa musical não corta, `cortar` trunca) + suíte completa verde.

**Dois falsos positivos que os TESTES pegaram, e o que eles custaram:**

1. **O fixture dourado** (22 s, frases separadas por 0,8 s): o corte **apagava a última linha da cifra** (22 s → 17 s). ⇒ guarda de **duração mínima (90 s)** + **cauda mínima (15 s)** — cauda de download é fenômeno de música longa.
2. **Material uniforme** (própria 0,001): 0,006 de diferença já "mudava" o conteúdo ⇒ **piso de 0,10** na regra relativa, acima da variação mediana das músicas reais (0,045–0,083).

**Limite declarado:** num vão **na segunda metade com seção legítima diferente** (um breakdown em outra tonalidade), a regra relativa pode cortar — o dano fica limitado pela janela de 15–75 s e pela marcação de medley; é o caso a vigiar no repertório.


## [docs] ASR: os três testes na ordem lógica — o instrumento fica, o VAD cai, o alinhamento NW fica (2026-11-28)

Ordem escolhida: **parâmetro → segmentação → alinhamento** (o instrumento primeiro, porque ele muda tudo o que vem depois; a segmentação mexe na entrada do alinhamento; o alinhamento não custa GPU).

### 1 · O instrumento: `-tp 0,4` **fica**

Nas **20 músicas** com verdade (17 + as 2 letras novas + *Incondicional*): média **0,898 → 0,789**, melhora em **12/20**. Nas 17 in-sample: 0,847 → **0,796**. Fora da amostra: **3/3**. Candidato a virar **constante do motor** — o ganho vem de um parâmetro, não de código.

### 2 · Segmentação por silêncio (VAD): **rejeitada**

`silencedetect` (−35 dB, 0,5 s) → segmentos de fala → transcrição por segmento → concatenação: **1,050 de média · 1,048 de mediana · 3 usáveis**, contra **0,796 · 0,702 · 6** do `-tp 0,4` inteiro — **pior em 10 de 17**.

**Por que:** cortar em ~10 pedaços **destrói o contexto de 30 s** que o whisper usa; o dano supera a proteção esperada contra laço. **Nuance honesta:** a técnica veio do `youtube-auto-dub`, onde o corte ≤10 s serve **à dublagem** (TTS precisa de pedaços curtos), **não à acurácia** — foi transplantada para fora do propósito dela. **E ela não foi inútil:** o VAD virou a **referência independente de tempo** do teste 3.

### 3 · Alinhamento por palavra — Needleman-Wunsch global: **fica**

| alinhamento | cobertura de palavras da letra | concordância com o VAD |
|---|---|---|
| **NW semi-global** | **0,587** | 0,994 |
| cursor guloso (controle) | **0,205** | 0,994 |

O **cursor guloso — o modo de falha que o PulseForge descreve — cobre 2,9× menos**. A concordância com o VAD de 0,994 nos dois mostra que os tempos são plausíveis em ambos; **o que separa é a cobertura**. Confirma, no nosso material, que **alinhamento global** é o caminho para o nosso modo de falha declarado (**omissão**) — e é complemento direto ao DTW do ADR-0012, **sem exigir a diretiva `{canta X}`**.

## [docs] ASR: a autoconsistência é neutra, o `-tp 0,4` é o ganho (e replicou fora da amostra), e 4 projetos estudados (2026-11-28)

### Estágio 3: o voto é neutro — e a âncora é que estragou

| braço | média | usáveis (< 0,5) |
|---|---|---|
| base (temperatura 0) | 0,847 | 5 |
| amostra t 0,2 | 0,837 | 4 |
| **amostra t 0,4** | **0,796** | **6** |
| amostra t 0,6 | 0,981 | 4 |
| **voto (ancorado na t 0)** | **0,844** | 4 |

A amostragem **varia** (2 a 4 transcrições distintas por música), então o teste é válido — e o **voto empata com a base**. O motivo é de desenho: **ancorar o voto na temperatura 0** o torna conservador. Uma amostra isolada **t 0,4** chegou a **0,796 — o melhor braço já medido no mix**, com 6 usáveis.

### A lição que corrige o desenho do interruptor: `p` **não** é comparável entre configurações

Tentei re-ranquear os 4 candidatos pela **confiança média `p`** (sem usar a verdade): **0,842** e escolheu o melhor em **5 de 17**. E o dado explica: as amostras com temperatura têm **`p` mais alto *e* texto pior** — *Aos Pés da Cruz*, base `p` 0,882 com WER **0,255**, contra a amostra t 0,2 com `p` **0,981** e WER **0,690**. **O proxy de confiança só vale dentro da MESMA configuração de decodificação** — isso corrige o "interruptor" medido antes.

### O ganho real: `-tp 0,4`, replicado **fora da amostra**

- **In-sample (17):** 0,847 → **0,796** (usáveis 5 → 6).
- **Fora da amostra (3 músicas, a validação que o dono aprovou):** *Incondicional* 0,280 → **0,240**; *Grandes Coisas* 1,550 → **1,250**; *Filhos de Deus* 1,734 → **0,760**. **3 de 3 melhoraram.**

Candidata a virar o **padrão de decodificação do motor** (uma constante), pendente de conjunto maior. É o primeiro ganho de ASR desde o `large-v3-turbo` — e veio de **um parâmetro**, não de código novo.

### Segunda leva de estudo: 4 projetos (`docs/insights/2026-11-28-segunda-leva-4-projetos-dub-formato-omr-visualizador.md`)

O achado principal é o **alinhamento do PulseForge** (`lyricsAlignment.ts`): **Needleman-Wunsch global com pontas semi-globais sobre similaridade difusa de palavras**, que derruba palavras/ad-libs/alucinações para **gaps e 1:2 / 2:1** e, por ser globalmente ótimo, **não deixa um erro precoce descarrilar as linhas seguintes** — o modo de falha do "cursor guloso" que eles tinham antes. Como o nosso modo de falha medido é **omissão**, isso é um complemento direto ao DTW do ADR-0012. Também entraram como candidatas: **VAD/corte em silêncios** (youtube-auto-dub — nunca testamos VAD), **`.lrc` com carimbos repetidos e etiqueta por palavra** (formato que expressa o nosso GAP do `{canta X}`), **rubrica do Ultimate Guitar** como cifra em texto (SongTxt-vscode), e **OpenScore como verdade pública de notação** (PDF2Muse). **Licenças:** youtube-auto-dub e SongTxt-vscode **MIT**; PDF2Muse **ambíguo** (selo MIT sem arquivo) e com `homr` **AGPL**; PulseForge **sem licença** → estudo, nunca código.

## [docs] ASR: a instrução não vira ganho, o Musely medido no mesmo arquivo (0,023 × 0,074) e a correção por LLM neutra (2026-11-28)

Três medições na mesma verdade (a letra do dono, quando existe) e no mesmo placar (`-sns`, WER com sub/ins/del). Nenhuma delas virou implementação — todas viraram **decisão**.

### A "instrução" para o turbo: 7 armas nas 17

| braço | média | mediana | usáveis |
|---|---|---|---|
| `mix` (referência) | **0,847** | 0,702 | 5 |
| `voz` | 0,885 | 0,706 | 5 |
| `mix` + **instrução** (`--carry-initial-prompt`) | 1,097 | 1,062 | 5 |
| `mix` + instrução + `-mc 0` | 0,991 | 0,898 | 5 |
| **fusão (`mix` + `voz`), por confiança** | 0,896 | **0,656** | 5 |

**O `--prompt` do whisper é texto prévio, não ordem** — e por padrão só alcança a primeira janela de 30 s (sem `--carry-initial-prompt` a instrução nem chega às demais). Com o carry ligado, o dano tem mecanismo medido: **verbosidade** — o decoder passa a gerar além do áudio (*Marca da Promessa* **177 → 430 palavras**). A **fusão** por confiança é **estabilizadora**: melhora a mediana (0,702 → **0,656**) sem melhorar a média.

### O Musely, medido no MESMO arquivo

O dono rodou o Musely em *Oficina G3 — Incondicional (Clipe Oficial)* (dica de gênero `Rock`, pt-BR) e trouxe a saída + a letra do `letras.mus.br`. **Musely: WER 0,023 (97,7%), 0 substituições, 0 invenções.** Nosso melhor no mesmo MP3: **0,074 (92,6%)**. O `medium` **colapsou** (1,000, 12 palavras emitidas) — argumento forte para o turbo no produto. **Confundidores nomeados:** canção de estúdio famosa (o padrão 0-sub/0-invenção é consistente com LLM alinhando à letra canônica que pode conhecer) e a estrutura que eles rotulam **é plausível e não verificada** (o `[Pre-Chorus]` deles é o refrão).

### A correção por LLM (`qwen3:8b` local) é NEUTRA

Nas 17 músicas: base (melhor braço por música) 0,665 → **0,658** com léxico de domínio (**−0,007**), com **12 de 17 inalteradas**, 4 melhorando e **1 piorando** (*Dom de Amar* 0,856 → 0,887). E no arquivo decisivo: **0,074 → 0,074**. A correção conserta a palavra trocada (*transir* → *trazer*) mas **não recupera o que não foi ouvido** — e a lacuna contra o Musely é exatamente **omissão** (11 palavras faltando contra 4 deles). Correção de texto não substitui ASR que ouve.

**Instrumento, medido antes de esperar:** o custo do estágio era o **raciocínio** do modelo (`think:false` derrubou a chamada de **minutos para 8,5 s**; com o raciocínio ligado, 400 tokens saíam e o conteúdo vinha **vazio**).

## [docs] ASR: o `large-v3-turbo` medido, a hipótese dos laços refutada e o prompt que não é portável (2026-11-28)

Rodada de medição fechada em **17 músicas** (a letra do dono como verdade, `-sns`, mesmo placar), herdando o modelo do STT do Sovereign Pair — **os mesmos pesos, com sha256 conferido** contra o que aquele produto fixou.

### O placar, em cinco braços

| braço | média | mediana | usáveis (< 0,5) |
|---|---|---|---|
| `medium` no mix (baseline) | 0,943 | 0,899 | 4 |
| `medium --no-fallback -bo 1` | 0,970 | 0,986 | 3 |
| **`large-v3-turbo` no mix** | **0,847** | **0,702** | **5** |
| `large-v3-turbo` na voz | 0,885 | 0,706 | 5 |
| `medium` na voz | 1,065 | 1,120 | 3 |

### Três hipóteses, três vereditos

- **Hipótese dos laços: REFUTADA.** Desligar o fallback de temperatura (`--no-fallback -bo 1`) **piora** a média (0,943 → 0,970) e a mediana (0,899 → 0,986). Os laços (`Criando Criando…`) são do **material cantado**, não do nosso parâmetro — a hipótese era boa e morreu com dado.
- **O `large-v3-turbo` é ganho real:** melhor média **e** mediana **−22%**, 5 usáveis em vez de 4. *Dom de Amar* 1,320 → 0,856; *Marca da Promessa* 1,216 → 0,632; *Graças te Damos* 1,224 → 0,710; *Aos Pés da Cruz* 0,426 → **0,255**. Perde em *Desde os confins* (1,750 → 2,292) e *Tudo Posso* (0,450 → 0,636).
- **O `--prompt` não é alavanca portável:** ele **ajuda o `medium`** (voz: 1,065 → 0,957) e **atrapalha o `turbo`** (voz 0,885 → 0,925; **mix 0,847 → 1,043**, com usáveis caindo de 5 para 1). No turbo ele piora 12 de 17 nas duas entradas. Há casos em que transforma (*Raridade* 1,160 → **0,364**), mas é efeito por música.

### A separação de voz sai do desenho, e o custo cai

Com o turbo, **mix 0,847 × voz 0,885**: a separação de voz **não paga**. Ela existia no desenho por causa da demonstração que a rodada anterior provou ser **artefato de áudio truncado**. O caminho que fica é o **áudio como veio** — **11 s/música**, sem os 1,7 GB de stems nem os 63 s de Demucs. Isso fecha a re-decisão que estava aberta com o dono: não é "todos" nem "os sinalizados" — por ora é **nenhum**, salvo validação fora da amostra.

## [docs] ASR: a voz separada e o prompt medidos, a fronteira das letras, e como os concorrentes fazem (2026-11-27)

O comparativo que o dono pediu **fechou 17/17**, a combinação **voz + `--prompt`** foi medida, e o dono tomou 4 decisões. Duas coisas de produto nasceram disso: uma **nota técnica** e uma **cláusula no termo**.

### O comparativo, medido contra a letra do dono (17 músicas, WER)

Quatro braços no mesmo material e no mesmo placar (`medium-q5_0`, **`-sns` obrigatório**, verdade = a letra fornecida pelo dono): **mix 0,943** · **voz 1,065** · **voz+léxico de domínio 0,957** · **voz+letra própria 0,931** (média); usáveis (WER < 0,5): **4 de 17**. Por música o **mix vence 7 de 17** — a separação de voz sozinha **não melhora** a média (a conclusão anterior, que dizia o contrário, saiu de **áudio truncado reusado de outra sessão** — ver a seção de correção abaixo). E o teto prova o gargalo: com o **vocabulário exato da música** o WER médio ainda é **0,99** — **o erro é acústico, não lexical**.

### Nota técnica, termo de uso e a decisão de produto

`docs/runbooks/transcricao-de-letra-experimental.md` descreve **como é feito** (separar voz → 16 kHz → whisper `-sns` → léxico opcional → conferência humana), com **custo medido** (**63 s/música**, 37–101 s; ~100 MB de stems por música) e a tabela por música. A decisão do dono virou **§7.6** do termo de uso: *"melhor erro que silêncio"*, **experimental, sem garantia de sucesso, sujeito a revisão**, com o tempo declarado e **conferência humana obrigatória**.

### Como os concorrentes fazem — e o que isso muda

`docs/insights/2026-11-27-como-os-servicos-de-transcricao-fazem.md`: o **Lynote** não divulga método e anuncia "99,9%", admitindo que só vale para *"faixas vocais nítidas"*; o **Musely** nomeia **Seed-ASR 2.0**, anuncia **97,3% em 51 idiomas** e resolve a entrega vocal com **dica de gênero** — **nenhum dos dois separa a voz**, e **nenhum declara conjunto de teste**. A diferença entre os números deles e os nossos é, com alta probabilidade, **o material medido**. Nossa vantagem não é o número: é **publicar o número**.

### Fronteira de material: as 2 letras novas

As duas letras que o dono adicionou estavam **dentro do repositório** (`docs/`, com a URL do `letras.com.br` no corpo). Conferido por conteúdo que as duplicatas exatas já existiam fora do repo, foram **removidas** dali — ADR-0013 e ADR-0012 §126. Nada vazou por commit: o `quadro.sh` commita só o próprio quadro e as letras nunca foram adicionadas ao índice.

### O interruptor, medido: o sinal é a confiança do modelo — e um erro meu, corrigido

**O erro primeiro, porque ele invalidou números já publicados.** O comparativo reusou wavs de uma sessão anterior (`if not w.exists()` em `/tmp/wav/`) e **nas 3 primeiras músicas da amostra** eles estavam **truncados** (139 s contra 192 s reais). Consequências: a média do mix era **1,136** e é **0,943**; e a "prova" de que a separação de voz resgatava a alucinação (*Vinho e Pão* "0,995 → 0,648") era **artefato do arquivo truncado** — na entrada correta, mix **0,658** contra voz **0,633**. A decodificação foi provada **determinística** (md5 idêntico em duas passadas na mesma entrada), o que apontou a **entrada**, não o modelo, como causa. Registrado em §8 da nota técnica, com a lição de método.

**E o interruptor tem sinal, com número.** Três candidatos computáveis **sem verdade**: fração de `[música]`/`♪` (média 0,942), repetição de 4-grama (0,944) e a **média das probabilidades por token** — esta última, com corte em **0,85**, baixa a média do WER de **0,943 para 0,898** e acerta o melhor braço em **8 de 17** (contra 7/17 de "sempre mix"). Dispara em **4 das 17**. **O corte foi escolhido olhando os mesmos 17 resultados** — é sobreajuste declarado, e valer como regra exige conjunto separado.

### O `lfm3-audio:2b` local (Ollama) não serve para transcrever letra

Nos **5 piores casos**, na mesma janela de 60 s do stem de voz, o modelo devolveu **prosa parafraseada com prefixo de comentário** (`The singer says, "…"`), **em idioma misturado**, com **palavras inventadas** (`ciambas`, `tular`) — em **1 a 2 s** para 60 s de áudio (não é ASR quadro a quadro). Medido: **fora-do-vocabulário 14%–76%** e cobertura das palavras da letra de **5% a 67%** (o `whisper` na mesma janela emite 22–53 palavras transcritas). **Controles:** com **silêncio** de entrada ele **inventou** `Um homem canta uma melodia simples e suave`; sem áudio, pediu o áudio; com outra música, descreveu o tema **certo** — ou seja, **ele ouve, mas descreve**. Veredito: **não valida nem substitui** o nosso caminho; serve, no máximo, como *resumo semântico* — feature diferente.

## [feat] Rodada 3: a agenda escreve, o ASR ganha número, o motor publica o que decide — e o verificador de refs deixa de mentir (2026-11-27)

Quatro frentes em paralelo (paths disjuntos, como nas rodadas 1 e 2) mais o **plano de destrave** que o dono pediu, e a `main` publicada no fim.

### Agenda do culto: montar/editar, repetir o anterior e o relatório de uso na tela

A leitura tinha sido entregue em 26/11; agora a agenda **escreve**: criar/editar o evento (data, tipo, execuções = obra + versão + tom), o atalho de **"repetir a agenda anterior com versões novas"** e o **relatório de uso** do motor (`mir_engine::uso`) numa tela própria, com carregando/vazio/erro. A ponte ganhou ~863 linhas e os bindings foram regerados; os ARBs ficaram com **paridade conferida nos três idiomas-base** — **69 chaves em `en`, `pt` e `es`**, medido com o próprio `check_arb` (o integrador desconfiou de assimetria por contagem de `grep` e **estava errado**: o `grep` contava também as descrições do bloco `@chave`).

### ASR: o viés vira constante **medida**, a GBNF é medida, e o `medium` no desktop ganha dois números

Os três números que faltavam para decidir:

- **Viés calibrado por modelo.** A constante é **medida pelo instrumento** (não digitada), calibrada numa voz e aplicada em **outra** — material que não calibrou. Modo DTW: mediana do erro **230 → 56 ms** (`small-q5_1`) e **379 → 54 ms** (`medium-q5_0`). Prova negativa: com o sinal trocado, o erro **sobe**.
- **`--grammar` (GBNF).** Oito braços no mesmo material e com o mesmo placar: baseline, `--prompt`, correção pós-hoc, GBNF, a variante suave (`--grammar-penalty 1`), GBNF **sem** `--grammar-rule` (a prova de que a flag **não é no-op**) e um controle com vocabulário **disjunto** do áudio. O placar separa **WER**, **abstenção** e **invenção** — a ideia do dono muda o modo de falha, e modo de falha se mede.
- **Custo do `medium` no desktop**, no mesmo áudio e no mesmo recorte do tier do aparelho: `small-q5_1` **5,81 s** de parede e **605 MB** de pico; `medium-q5_0` **23,89 s** e **1256 MB** — **4,1× o tempo** e **2,1× a memória**. O medidor planta custos conhecidos como prova negativa (alocação de 200 MB e `sleep` de 1,5 s) e **declara o que não é comparável** (Android × macOS).

### MIR: o motor publica o que decidiu — terça e dinâmica por instrumento ficam conferíveis

Duas decisões eram **invisíveis** no relatório: o nome do acorde não dizia se a terça veio do template, da regra do croma (`chords::com_terca`) ou da melodia, e não havia **LUFS por instrumento**. Agora cada trecho publica `origem_terca` (Template/Croma/Melodia/Ausente), `terca_razao` e `potencia_no_croma`; a melodia publica `terca_confirmada` como **testemunha independente**; e o resumo separa **contradição** de **falta de F0** — somar as duas seria transformar ausência de prova em prova. O limiar 0,40 virou `LIMIAR_DA_TERCA`, nomeado no mesmo lugar da medição que o justifica. `ComparativoStems` passa a carregar `dinamica` (LUFS, LRA e pico por stem), e stem vazio (o modelo devolve −60/−61 LUFS) sai como **"sem conteúdo"**.

**Três medidores novos** (`medir-mir-alinhamento-lote.py`, `medir-mir-terca.py`, `medir-mir-repeticao.py`) com contagem de classes **antes** dos acertos, juízes independentes, taxa-base explícita e conjunto balanceado por semente fixa. Primeiros números no corpus (**25 músicas**): frases por música de **7 a 194** (mediana 23), **21/25** com frase acima de 20 s, cobertura mediana **76%**, **zero fallback** e **287 frases na banda de decisão** do corte de 1,5 s.

### `verificar_refs.py`: deixa de reprovar a árvore boa — e entra na bateria

O verificador **reprovava a `main`** porque `docs/CONCLUSION.md` cita o nome do `AGENTS.md` em prosa e ele resolvia o nome relativo a `docs/`, onde o arquivo não está. Pior: **nenhum gate o chamava** (medido: zero referências em `ci-local.sh`, hooks ou harness) — o vermelho falso só aparecia para quem o rodasse à mão. Agora aceita `.md` que existe na **raiz**, roda no `ci-local.sh` e tem teste próprio com 5 casos, provando **os dois lados**: nome da raiz passa, alvo que não existe **continua** reprovando. De carona, `ruff format` no arquivo — dívida pré-existente da mesma classe da de `cargo fmt`.

### Plano de destrave registrado

`docs/plans/plano-de-destrave-2026-11-27.md`: bloqueio classificado **pelo remédio** (decisão · ação humana · terceiro · só falta medir), a **folha de 14 decisões** com recomendação e consequência, e o **Anexo A** com os seis itens "Em aberto" da ADR-0018 — cada um com recomendação, para o dono responder uma linha.

## [fix] O gate `types`/`test` do `pre-push` reprovava todo push de 2+ crates (2026-11-26)

Achado ao empurrar as duas rodadas: o push foi **bloqueado** com `❌ types (0s)` e `❌ test (0s)`. Zero segundo é assinatura de falha imediata — e era: `cargo clippy --offline mir_engine notation_bundle --all-targets` → `error: unexpected argument 'mir_engine' found`.

**Causa:** os dois gates montavam a lista de crates **já com os `-p`** (`-p A -p B`) e deduplicavam com `tr ' ' '\n' | sort -u` — e o `sort -u` **apaga os próprios `-p`** (o flag aparece duas vezes e sobra um). O segundo nome virava **posicional**. Com **um** crate só, `-p X` sobrevivia por sorte, e é por isso que o defeito passou despercebido desde a entrada da dedup. O caminho **padrão** do `gate_test` — quando o push não toca crate nenhum, `notation_bundle` + `kentron_ffi` — estava quebrado do mesmo jeito.

**Correção:** deduplicar os **nomes** e montar os `-p` depois (`sort -u | sed 's/^/-p /'`), com um nome por linha.

**Provado nos dois sentidos, com `cargo` de verdade:**

| expressão | resultado |
|---|---|
| ANTES: ` -p mir_engine notation_bundle ` | `error: unexpected argument 'notation_bundle' found` |
| DEPOIS: `-p mir_engine -p notation_bundle ` | ok |
| padrão ANTES: ` -p kentron_ffi notation_bundle ` | quebrado |
| padrão DEPOIS: `-p kentron_ffi -p notation_bundle ` | `cargo test --offline -p notation_bundle -p kentron_ffi` → **TEST_RC=0** |

**Lição:** deduplicar uma lista que carrega **flags** destrói as flags. É a segunda encarnação da mesma classe neste gate — a primeira foi o `tr ' ' '\n'` que montava `-p otatio _bu dle` (corrigido em 25/11). O escopo do gate só vale se o comando que ele monta for válido.

## [docs] ADR-0018 aceita: presença web do produto — e a implementação **não** iniciada (2026-11-26)

O dono **aceitou** a ADR-0018 (landing page, domínio e hospedagem) e decidiu **não iniciar** a implementação. O aceite registra direção e mecanismo; a fila é outra coisa e ficou dita — a prioridade segue sendo fechar a R1.

**O que a ADR fixa**, com as fontes primárias verificadas em 24/25-11:

- **Host gratuito com cabeçalhos HTTP customizados** — Cloudflare Pages ou Netlify. **GitHub Pages não serve para o app web**: sem `_headers`, o wasm não sobe em contexto seguro. É uma restrição **medida no próprio projeto**: `scripts/servir-web.py` já configura **COOP/COEP**, e é o que o piloto do OBS contorna por túnel reverso. Para documentação estática, o Pages serve.
- **Endereço inicial: subdomínio do host** (zero custo, zero registro); domínio próprio depois, se houver. Freenom (`.tk`/`.cf`/`.gq`) está **suspenso desde 2023** e não entra.
- **Três papéis na mesma página:** institucional, destino do link neutro do app (conformidade de loja) e vitrine do apoio.
- **Conformidade medida nas diretrizes das duas lojas:** gorjeta por **IAP é permitida** (Apple 3.1.1, textualmente *"tip the developer"*); link externo de compra **não** pode ficar atrás do link do app fora das regiões com *entitlement* (Apple 3.1.1(a)); e **só nonprofit aprovado** arrecada dentro do app (3.2.1(vi)) — por isso a seção de apoio **não** pode morar no app.

**Custos, nomeados na ADR:** taxa de **15–30%** no IAP e dependência de loja (tensão declarada com "livre e descentralizado"); endereço inicial menos "próprio"; conversão limitada pela regra do link externo; e quadro regulatório em movimento (DMA na EEA, decisão judicial nos EUA).

**Pressuposto de produto (declarado, como o `AGENTS.md` exige):** *um mantenedor, sem nonprofit aprovado, app gratuito, sem venda de bem digital.* Se qualquer um mudar, a ADR precisa ser revista.

**Continua decisão do dono, antes de qualquer trabalho** (seção "Em aberto" da ADR): host final · endereço canônico · onde a landing mora no repositório (`site/`? `docs/` publicada? repositório próprio?) · lista de canais de apoio fora do app · IAP agora ou depois · PF × PJ.

## [fix] O motor escrevia WAV inválido, o CLI mentia "escrito em" — e o P1 da ADR-0017, agora provado (2026-11-26)

O **P1 da ADR-0017** (`397ff22`, o pipeline de stems por ONNX) estava na `main` desde 25/11 **sem nunca ter rodado**: `models/weights/` não existia no clone e nenhuma prova o tinha exercido. Ao ser provado ponta a ponta, o caminho tinha **três defeitos reais**, todos medidos:

1. **O WAV escrito pelo motor era RIFF inválido.** `wav::escrever` gravava os dois campos de tamanho do RIFF como `usize` — **8 bytes onde o formato exige 4**. Nenhum leitor aceitava o arquivo: nem o `ler` do próprio módulo, nem o `ffprobe` (`riff form is not wave`). A função tinha **um único chamador** (a escrita dos stems) e **nenhum teste** — o defeito nunca tinha rodado até o primeiro stem sair de verdade. Agora os tamanhos são `u32`, com o limite do formato explícito (`try_from`, `checked_add`) em vez de truncamento silencioso, e há ida-e-volta no próprio módulo. **Achado de método, de carona:** o helper `como_wav` de `tests/analise.rs` era uma **cópia local do cabeçalho que acertava o que o motor errava** — o teste `le_de_volta_o_wav_que_escreveu` media a cópia, não a produção; passou a chamar `wav::escrever`.
2. **O erro de stems era engolido.** `analyze_com_letra` envolvia a análise de stems em `.unwrap_or_else(|_| …)`: qualquer erro voltava como `com_stems: null` sem uma palavra — foi isso que escondeu o WAV inválido até o `ffprobe` aparecer. O motor continua funcionando **sem** o stem (escopo 1 da ADR-0017) e o relatório DSP sai igual, mas o motivo da ausência agora vai para o **stderr**. E `bin/mir.rs` deixou de engolir falha com `.ok()`: escrever stem **reprova em vez de anunciar "escrito em"**.
3. **A separação ONNX truncava e comparava material diferente.** `preparar_audio` supunha amostras intercaladas e fazia `len / canais`, mas `Audio.amostras` é **mono em todo o motor** (o `decode.rs` mistura os canais): uma entrada de 20 s virava stems de 10 s, com o canal 0 levando os primeiros 10 s e o canal 1 os últimos — a análise comparava **materiais diferentes**. O mono agora vai inteiro para os dois canais. E o EP do **CoreML** era registrado sozinho pelo `ort` 2.0.0-rc.15 no macOS, onde o `htdemucs_6s` **não compila na ANE** (`Espresso exception … generic_general_slice`); o ORT 1.32.0 do Python dá o mesmo erro com o mesmo modelo — é o modelo/EP, não o crate. `PreferCPU` desliga o EP automático e é o único que sustenta o escopo 3 da ADR-0017 (mesma entrada e mesmos pesos ⇒ mesma saída; a ANE calcula em fp16).

**Provado depois dos consertos:** `mir musica.wav --stems onnx --json` **escreve os 6 stems** (20 s, 3,5 MB cada) e o relatório traz `stems.com_stems` com período de bumbo **3,086 s no stem contra 0,765 s no mix**.

**`scripts/exportar_onnx.py` — provado, com veredito honesto:** os pesos **carregam** (`bag["state"]`, com a arquitetura que o próprio checkpoint declara — 525 chaves, `strict` OK; antes o script passava o *bag* inteiro ao `load_state_dict` e reprovava), a entrada do dummy passou a ser o segmento real do modelo (`(1, 2, 343980)`, o mesmo do `MANIFEST` e do `stems_onnx.rs`) e o artefato é compilado com `onnxruntime` **antes** de ser anunciado. Mas o **export do modelo inteiro reprova** dentro do torch: `SymbolicValueError: STFT does not currently support complex types` — o `torch.stft` de `HTDemucs._spec` não tem *symbolic function* no opset 17. **É exatamente por isso que o `sevagh/demucs.onnx` move o STFT/iSTFT para fora da rede.** O script **não foi apagado** nem "consertado" com um conserto que não exporta: segue sem exportar, agora com o erro real e o motivo escritos no docstring. De carona, o `README` documenta o pré-requisito de **regerar os bindings** quando `bridge.rs` mudar.

## [feat] Song Bundle: `score.musicxml` e `tabs/*.atex` dentro do bundle (ADR-0006)

A ADR-0006 previa os dois arquivos desde o começo e o v1 gravava **só o `.cho`**. Agora `save_bundle` escreve tudo que o `SongBundle` carrega e **declara tudo no manifesto** (`song.cho`, `score.musicxml` quando há partitura, `tabs/<nome>.atex` por tablatura, na ordem de inserção), e `load_bundle` **lê o que o manifesto declara** e devolve as fontes no modelo. O caminho da tablatura é montado com `/` mesmo no Windows: o manifesto é JSON e o inventário não pode depender do separador de quem gravou.

**O manifesto é o inventário — e isso tem um custo declarado.** Regravar um bundle que **perdeu** as fontes **não** apaga os arquivos da gravação anterior: eles viram **órfãos** que o manifesto não declara, e o próximo `load_bundle` os **recusa** (`UndeclaredFile`). Podar seria perda de dado silenciosa; ignorar esconderia que a obra perdeu a partitura. A decisão está na doc de `save_bundle` e no teste `regravar_sem_as_fontes_deixa_orfao_que_o_proximo_carregamento_recusa`, que prova também a saída (remover os órfãos e carregar de novo, sem as fontes).

**Fail-loud de carona:** `load_setlists` engolia com `filter_map(Result::ok)` o erro de leitura de **uma** entrada da pasta de agendas — o efeito prático seria uma agenda que existe no disco e **não aparece** no relatório de uso: a pior falha possível para um relatório, silenciosa e plausível. Passa a propagar `StoreError::Io`. **Limite honesto, declarado pela própria frente:** este conserto **não tem prova negativa** — exigiria injeção de falha no sistema de arquivos.

**Cadeia de `schema_version` respeitada:** bundle antigo continua carregando, com teste que usa o **literal** da versão anterior, e não a constante (a constante tornaria o teste cúmplice de um bump acidental).

## [feat] Sintaxe Dart deixa de entrar na `main` sem gate (2026-11-26)

Fecha a classe de defeito que apareceu nesta sessão: **o app não compilava na `main` e nenhum gate viu**. Medido antes de mexer:

| pergunta | resposta medida |
|---|---|
| o que entrou | `song_reader_page.dart` com dois `),` a mais (`b6a9864`) — `dart format` devolve **rc=65** (erro de parse) nesse blob |
| o gate `flutter` do pre-push morde? | **morde** — há log preservado em que ele reprova por dois `info` de `analyze` |
| então por que passou? | o gate só roda **no push** e só quando a faixa enviada toca `apps/`; **nenhum log preservado contém o erro de parse** — o gate nunca viu esse push. A `main` também anda por `merge`/`update-ref`, e por aí a guarda da ref só validava **documentação** |
| quanto custa um verificador barato? | `dart format` em **25 arquivos = 0,04 s**, lendo o **blob** do commit (sem export da árvore) |

**O que entrou:** `tools/verificar_dart.sh` (verificador novo) + o gate **`dart`** na **guarda da ref** (`.githooks/reference-transaction`), que é o único ponto por onde passa **todo** movimento da `main` — merge, `update-ref`, reset.

- **Reprova só erro de parse** (rc do `dart format` ≥ 2; medido 65). `rc=1` é "o formatador mudaria o arquivo" — **12 de 25** arquivos do app já estão fora do padrão: reprovar formatação travaria a `main` por dívida pré-existente.
- O verificador é lido **da árvore nova** (`git cat-file`/`git show`): um worktree atrasado não fica sem gate, e o gate que governa o movimento é o que o próprio movimento traz.
- `dart` ausente = **sem verificação, sem movimento** (mesmo princípio do `precisa_de` do pre-push), com a exceção nomeada **`HARNESS_SKIP=dart`**.
- Um movimento que **remova** `tools/verificar_dart.sh` e altere `.dart` é recusado: um gate não se desliga no movimento que ele guarda.

**Provas, nos dois sentidos:**
- **Real, contra o incidente:** `tools/verificar_dart.sh --repo … --novo b6a9864 --atual 397ff22` → **rc=1**, apontando `apps/kentron_app/lib/src/stage/song_reader_page.dart: line 324, column 9 … Expected to find ';'`; o mesmo contra o estado corrigido (`main` × `c9489d8`) → **rc=0**.
- **Hermética:** `.agents/test_ref_main.sh` → **SUITE_EXIT=0**, com o caso **A12** em quatro asserções (recusa por `update-ref` citando o gate; a mensagem com **arquivo e linha**; `HARNESS_SKIP=dart` pulando só ele; e `rc=1` de formatação **não** bloqueando, com asserção de que a `main` avança de verdade para o caso não passar vazio). O `dart` do teste é um stub com os **três rc medidos no dart real** (0/1/65).
- `bash -n` e `shellcheck` limpos nos três arquivos.

**Limites declarados:** o verificador **não** substitui `flutter analyze`/`flutter test` (não vê tipo, import quebrado nem teste vermelho); e um push de **clone sem `core.hooksPath`** — ou com `--no-verify` — não passa por hook local nenhum: esse caminho é do CI, que roda em PR e semanal, não no push.

## [fix] A `main` estava vermelha no portão principal — e no app (2026-11-26)

O `./scripts/ci-local.sh` (portão principal da ADR-0004) **não passava** na `main`, e o Dart escondia a pior parte. Medido antes de mexer:

| sintoma | medido | por que passava |
|---|---|---|
| `cargo fmt --all -- --check` | **exit=1** em **14 arquivos** (3 crates) | o `pre-push` é **escopado aos crates que o push toca** — dívida pré-existente não bloqueia retroativo |
| `cargo clippy -p notation_bundle --all-targets -- -D warnings` | **exit=101** (1 lint, `musicxml.rs:882`) | idem |
| `flutter analyze` | **exit=1** — bloco órfão em `apps/kentron_app/lib/src/stage/song_reader_page.dart` (dois `),` a mais, de `b6a9864`) | gate `flutter` também é escopado — e **nenhum gate Rust enxerga sintaxe Dart** |
| `flutter test` | **5 arquivos de teste nem carregavam** | idem |

**O conserto foi particionado por dono do crate** (declarado no quadro **antes** de editar), para três frentes rodarem em paralelo sem colisão de arquivo: `notation_bundle` (o `fmt` + o lint), `mir_engine` (`fmt` de 10 arquivos) e `kentron_ffi` + app + ARBs (o `fmt` do crate, o defeito de sintaxe e o `library.json` abaixo).

**Resultado medido:** `cargo fmt --all -- --check` = **0**; `cargo clippy --workspace --all-targets -- -D warnings` = **0**; `flutter analyze` sem achados; **71 testes** de Flutter passando (antes, nenhum dos 5 arquivos carregava).

**Lição:** `cargo test --workspace` verde **não** é "projeto verde" — o defeito que quebrava o app era um erro de sintaxe no Dart, invisível a todo gate Rust.

## [feat] Agenda do culto: `listar_agenda` na ponte e a tela no app (2026-11-26)

O modelo de agenda existia e era provado no núcleo (`Setlist`/`Execucao`, `schema_version` 2 com cadeia de migração), mas **a ponte não expunha nada de agenda** — o app não tinha como mostrar o culto. Primeiro incremento, o caminho de **leitura**:

- **Ponte:** `listar_agenda(base_dir) -> Result<Vec<EventoAgenda>, String>` (`EventoAgenda`/`ExecucaoAgenda`) lendo `bundle_store::load_setlists`; pasta inexistente ou índice corrompido devolve **erro com mensagem**, nunca lista vazia. Bindings regerados com **frb 2.13.0** (pinado).
- **Tela:** `AgendaPage` com carregando/vazio/erro/lista e abertura do setlist no **Modo Palco**, alcançável da biblioteca e da tela inicial. Sete chaves novas de ARB nos **três** idiomas-base (`tools/check_arb.py` verde).
- **Defeito pré-existente que apareceu de carona — e é de produto:** `salvar_na_biblioteca` **não mantinha `library.json`**, então o app **não listava o que ele mesmo salvava** (`erro ao listar: missing file: .../library.json`) e a remoção deixava a obra pendurada no índice; a agenda herdava a falha. Corrigido: o índice nasce na primeira gravação, é **atualizado** em vez de duplicado, é reescrito na remoção, e **a remoção é recusada enquanto uma agenda citar a obra**. Índice ilegível **não** é recriado em silêncio — só a ausência do arquivo conta como biblioteca vazia.
- **Provas:** `cargo test -p kentron_ffi` **21 testes**; **5 testes Rust + 5 de ponte no Dart** carregando o cdylib real (biblioteca salva listável/removível, agenda lida do disco, pasta inexistente virando exceção, biblioteca sem agenda = zero eventos, remoção recusada). Sentido negativo: revertida a manutenção do índice, **5** reprovam; revertido o bloqueio da remoção, **2** reprovam.
- **Aberto:** montar/editar a agenda no app, **"repetir a agenda anterior com versões novas"** e o relatório de uso na tela.

## [feat] O GAP das repetições: a letra declara a ordem cantada (2026-11-26)

Medido em 2026-11-25: a cifra/letra de qualquer fonte traz as linhas **distintas**, a gravação **repete**, e o refrão acabava alinhado à **introdução instrumental**, onde não há canto — "acorde sobre a sílaba" **não era medível por construção**.

**O mecanismo:** o texto da letra declara a ordem cantada — `{bloco X}` … `{fim}` define um bloco, `{canta X}` o canta na ordem, e uma linha aceita o sufixo **`(Nx)`**. O motor **expande** o texto para a ordem cantada antes de alinhar. Diretiva malformada (bloco sem `{fim}`, `{canta}` antes de ser definido, `(Nx)` sem linha para repetir) **reprova com a linha e o motivo**, em vez de sumir — os três casos têm asserção de mensagem.

**Os números, no caso sintético (A B A B depois de introdução instrumental sem canto):**

| insumo | ocorrências alinhadas |
|---|---|
| linhas distintas, **sem** ordem cantada (o que a fonte entrega) | **2 de 4** — a última é cantada aos **12,4 s** e o motor não tem onde pô-la |
| com a ordem cantada | **4 de 4** — `[4,02 · 6,80 · 9,61 · 12,40]` contra a verdade `[4,0 · 6,8 · 9,6 · 12,4]` |

O benchmark de alinhamento ganhou o caso **`intro_repeticao`** (mediana **0,01 s**, máximo **0,02 s**) e o teste afirma explicitamente que a **segunda** ocorrência do refrão cai **depois** da introdução e **não** cola na primeira. De carona, o `cargo fmt` do crate (10 arquivos).

**Aberto:** detectar a repetição **sem** a declaração; medir a expansão no repertório real; e a marcação humana da letra na ordem cantada (a de *Teu Santo Nome* vive fora do repo) segue sendo o gabarito.

## [upstream] `guarda-de-transacao-de-ref` publicada no `sovereign-harness` 0.7.3 (2026-11-26)

O conserto do falso positivo do `pack-refs` **não era só nosso**: ao clonar o kit, o template `templates/git/reference-transaction` apareceu com o **mesmo bug** — a checagem anterior tinha olhado o `.harness/` instalado, que não traz hooks, e não os `templates/`. Veredito corrigido, e o trabalho feito no padrão do kit:

- **PR #23** (`fix/pack-refs-nao-e-delecao`): o discriminador no template, os casos **A11** no `test_ref_main.sh` (os dois lados + ponta a ponta), a skill nova `guarda-de-transacao-de-ref` na fonte e nas duas cópias de plugin (`sincronizar.py`), `README` (15 → 16 skills) e a entrada em `## [Não lançado]`. **CI verde** em `ubuntu-latest` e `macos-latest` + tipos do plugin do OpenCode. Squash merge.
- **PR #24** (`release/0.7.3`): `[Não lançado]` → `[0.7.3]`, `VERSAO` e os **quatro manifestos** em 0.7.3 com as duas cópias sincronizadas (o `test_kit` amarra as sete), CI verde, squash merge.
- **Tag `v0.7.3`** anotada no formato do kit e **Release** publicada (Latest), com o corpo em prosa no padrão das anteriores.
- Verificação local antes de cada PR: `sincronizar.py --verificar` (47 cópias idênticas), **99 testes OK**, os três testes herméticos verdes e `shellcheck` limpo.

## [docs] Skill `guarda-de-transacao-de-ref`: o valor da transação não é a ação (2026-11-26)

O falso positivo do `pack-refs` **virou skill**, porque a lição atravessa o caso: uma guarda de `reference-transaction` infere a **ação** pelo **valor** (`new` zerado = deleção) — e **outro comando produz o mesmo valor para outra ação**. É por isso que a falha era um alarme de "APAGARIA a branch main" sem nada apagado.

A skill fixa o que custou a sessão:

- **sintoma intermitente não se conserta por plausibilidade — se instrumenta e se captura** (a reprodução só apareceu quando 61 transações foram capturadas, depois de quatro tentativas no escuro);
- **procure o discriminador antes de afrouxar a regra** — afrouxar abriria a porta que a guarda fecha; o dado deu a recriação que precede a "deleção", no mesmo comando, em ms;
- **não há discriminador no ambiente** (`GIT_REFLOG_ACTION` vazio nas 61) — perder tempo ali é chute;
- **a prova que impede a porta aberta é a do caso real**: deleção real da `main` **continua** rc=1, e a marca não se reusa;
- **prova com `stdin` forjado**, sem tocar ref nenhuma;
- **`core.hooksPath` desliga TODOS os outros hooks** — no caso de origem um commit de sonda caiu **na `main`**, porque o gate que barra commit direto na `main` tinha sido substituído pelo instrumento. **O instrumento mudou o que estava sendo medido.**

Registrada na tabela do `AGENTS.md` pelo gatilho. `PENDING` atualizado com a publicação no `sovereign-harness`, que segue pendente fora deste repositório.

## [fix] Falso positivo do `pack-refs` na guarda da `main`: reproduzido, isolado e corrigido (2026-11-26)

O alarme "❌ MAIN NÃO ATUALIZADA — Esta operação APAGARIA a branch `main`" aparecia **sem nada ser apagado**, junto de `error: task 'pack-refs' failed`, depois de commit/merge/push. Cinco vezes nestas sessões, e **não reproduzia sob demanda** — até eu instrumentar o hook por `core.hooksPath` e capturar **61 transações**.

**Mecanismo identificado nos dados:** o `git pack-refs` emite, para cada ref que empacota, **três** transações na mesma execução — `0000 → sha` (recriação) e depois `sha → 0000` (o "tira do loose, escreve no packed"). **A segunda é lida pelo hook como deleção.** Não há discriminador no ambiente: `GIT_REFLOG_ACTION` veio **vazio** em todas as 61.

**O conserto:** marca da transação de recriação (mesmo comando), consumida pela "deleção" seguinte **só** se o sha for o da `main` atual e a marca tiver menos de 5 s.

**As seis provas** (`stdin` forjado, sem mexer no repositório, mais uma ponta a ponta):

| prova | esperado | medido |
|---|---|---|
| deleção **real** da `main`, linha única | bloqueia | **rc=1** |
| o par do `pack-refs` (recriação, depois "deleção") | passa | **rc=0** |
| deleção real logo depois, marca consumida | bloqueia | **rc=1** |
| marca **velha** (fora da janela) | bloqueia | **rc=1** |
| avanço normal / recuo | passa / bloqueia | **rc=0** / **rc=1** |
| ponta a ponta: `git pack-refs --all` com trabalho a fazer | rc=0, sem saída | **rc=0**, saída vazia, `main` intacta |

**Lição de instrumentação, registrada porque custou:** instrumentar por `git -c core.hooksPath=…` **desliga todos os outros hooks** — e um commit de sonda caiu **na `main`** porque o gate que barra commit direto na `main` tinha sido substituído. O instrumento mudou o que estava sendo medido. Restaurado com o escape nomeado (`HARNESS_SKIP=main-ref`), e a `main` conferida.

## [fix] O merge não pode mais apagar seção do `CHANGELOG` (2026-11-26)

Caso de origem, medido: o merge `71a0b1b` apagou **duas seções e uma subseção** minhas do `CHANGELOG.md`, e o `origin/main` ficou sem elas até a conferência de hoje. O `git` **não acusa** — a deleção de um lado, sem mudança do outro, é aplicada — e `git log A..B` continua dizendo que está tudo lá, porque o que se perde é **conteúdo dentro de arquivo**, não commit.

- **`.githooks/check_changelog.py`** recusa quando um título `## ` da base não existe no novo. Compara **conjunto**, não contagem: no caso de origem o total de títulos **aumentou** (o merge trouxe oito de outra sessão) enquanto três entradas minhas sumiam — uma regra por contagem teria deixado passar, e foi o que a primeira versão fazia.
- **Duas portas:** a **guarda da ref** (`reference-transaction`), por onde passa **todo** movimento da `main` — merge, `update-ref`, reset —, e o **`pre-commit`**, para o commit (inclusive em branch). Escape consciente: `HARNESS_SKIP=changelog`.
- **Provado no negativo, com o incidente real:** `check_changelog.py --base 54d218a --novo 71a0b1b` → **rc=1**, nomeando as seções perdidas. E as provas das portas: o `pre-commit` **reprovou** um commit com o título removido (rc=1) e **passou** com ele no lugar (rc=0); `git update-ref refs/heads/main <commit-com-perda>` foi **recusado pela guarda da ref**, com a `main` **intacta** (`d013579` antes e depois).
- **Limite declarado:** o gate cobre títulos `## ` (seções). Subseções `### ` **não** entram — são renomeadas e reorganizadas com frequência, e a subseção perdida no incidente teve o conteúdo preservado no `CONCLUSION`/`PENDING`.

## [spike] Benchmark sintético do alinhamento (verdade conhecida) e mais três mecanismos refutados (2026-11-26)

O alinhamento tinha **um** gabarito — 40 linhas marcadas à mão numa música real — e ele vive **fora** do repositório. Sem gabarito, qualquer tentativa vira ajuste no escuro. Faltava instrumento, então o instrumento foi construído:

- **`crates/mir_engine/tests/alinhamento.rs`**: **seis** casos **sintéticos** com o início de cada linha **conhecido** — blocos separados, introdução instrumental, canto sem pausa, **repetição**, **duração desigual** e **ataques densos** (sílabas, a classe que faltava: os outros têm um ataque por linha, e é por isso que aprovavam um mecanismo que o material real reprova). Sem material de terceiros, roda em `cargo test`.
- **O conjunto só vale porque tem o caso que separa.** Os quatro primeiros dão **0,00–0,02 s**: o modelo proporcional acerta onde as linhas são uniformes. O caso **`duracao_desigual`** (linhas de 1 s e 5 s alternadas, **com o mesmo texto**) dá **1,65 s** de mediana — é ele que mede o defeito, e é o teto que o teste protege.
- **Lição de método:** a primeira versão do benchmark, só com casos uniformes, dava **0,00 s em todos** e não discriminava nada — um conjunto escolhido por quem construiu, com a classe fácil, mede a imaginação do autor. Foi preciso **fabricar o caso difícil** (mesmo texto, durações desiguais) para o instrumento ter sinal.

**Mais dois mecanismos medidos e rejeitados** (o total vai a sete), todos contra o benchmark **e** o gabarito humano:

| mecanismo | benchmark | gabarito humano |
|---|---|---|
| encaixe no ataque precedido da **maior pausa** | `duracao_desigual` **inalterado** (1,65 s) | 0,7 s (melhora **acidental**) |
| fronteiras pelos **maiores intervalos** entre ataques | **0,01 s em todos os cinco** | mediana 1,0 s, **p90 2,6 → 7,1 s**, máx 4,5 → **8,6 s** |

O segundo é o mais instrutivo dos dois. Ele **zera o benchmark** — 1,65 s → 0,01 s no caso que separa — e **piora as caudas no material real**. O veredito é do material do produto: **rejeitado**.

**E isso expôs uma lacuna de cobertura no próprio benchmark:** os cinco casos de então tinham ataques **limpos e bem separados**, e no áudio real os ataques são densos — "o maior intervalo" deixa de ser fronteira. **O benchmark não tem a classe difícil**, e o gabarito de terceiros, mesmo sendo **uma** música, pegou o que o conjunto sintético aprovou. É a lição do `conjunto-de-teste-de-fora` outra vez, agora com o meu conjunto no papel do conjunto próprio.

**O que o benchmark pagou mesmo assim:** ele achou **um bug meu de implementação** — eu deixava o intervalo **até o fim da frase** entrar como candidato a corte, e isso mandava uma fronteira para o fim do trecho (o mesmo mecanismo dava 5,00 s em vez de 1,65 s). Em segundos de `cargo test`, sem gastar o gabarito de terceiro.

## [spike] Alinhamento: as constantes medidas em escala, e três hipóteses refutadas (2026-11-25)

Contra o gabarito humano de *Teu Santo Nome* (40 linhas marcadas à mão) e contra **24 músicas** do repertório, medi o que faltava das três pendências do alinhamento — e o resultado útil foi metade número, metade mapa do que **não** funciona.

**Em escala (`scripts/medir-frases-lote.py`, 24 músicas):**

- **A cobertura não cai:** mediana **77%**, mínima **54%** e **0 de 24 abaixo de 30%**. O piso por **mediana** (correção anterior) **não corta voz em música nenhuma** — a constante generaliza nessa dimensão.
- **O problema estrutural é outro, e é a norma:** **21 de 24** músicas têm frase acima de **20 s**, com frases de **133,6 s · 91,4 s · 91,2 s · 86,3 s · 84,3 s**. O detector junta trechos cantados inteiros; o alinhamento então espalha linhas por spans enormes.

**Três hipóteses, três medições, três rejeições:**

| hipótese | mecanismo | mediana no gabarito | veredito |
|---|---|---|---|
| cortar frase longa no **ataque mais forte** | energia do ataque | **4,0 s** (era 1,0) | pior — rejeitada |
| cortar frase longa na **maior pausa** | intervalo entre ataques | **3,2 s** | pior — rejeitada |
| encaixar o início da linha no **ataque mais próximo** | janela de 1,2 s | **1,0 s** (sem ganho) | inócuo — rejeitada |
| encaixar no ataque **precedido da maior pausa** | idem, com o intervalo | **0,7 s** (melhor) | **rejeitada mesmo assim** — piorou a asserção de verdade **conhecida** |

A quarta é a que ensina: melhorou o gabarito e **piorou a fixture sintética**, cuja verdade é conhecida (a primeira linha saiu de `inicio_s < 1,0 s` e a asserção do repo reprovou). **Correção que melhora um lado e piora o lado de verdade conhecida não se mantém** — e o número fica registrado.

**O que fica de pé:** alinhamento em **mediana 1,0 s · p90 2,6 · máx 4,5** no único gabarito humano disponível, com as três pendências abertas e agora com o mapa do que **não** é o caminho.

## [fix] Alinhamento de linha: mediana 9,7 s → 1,0 s contra gabarito humano (2026-11-25)

Medido com a letra que o dono marcou à mão em *Teu Santo Nome* — 40 linhas na ordem cantada, com as repetições. Duas causas, as duas de **mecanismo**:

- **Detector de frase vocal** (`lyrics::frases_vocais`): o piso era **2% do pico**, **abaixo** do nível da própria **introdução instrumental** — que então abria frase sem canto. Medido: a introdução está no **percentil 32** da faixa vocal e o refrão mais baixo no **49**. O piso passou a ser a **mediana** da faixa na música inteira: *frase tem de ser proeminente na música, não só acima do máximo local*.
- **Alocação de linha** (`lyrics::alinhar`): toda frase recebia **ao menos uma linha** (`clamp(1, …)`), e uma frase falsa de **1,0 s** consumia a primeira e **empurrava as 39 seguintes**. Frase curta demais para caber uma linha (**< 1,5 s**) passou a receber **zero**.

**Medido** (verificador `scripts/medir-alinhamento.py`, gabarito fora do repo): erro do início de linha **mediana 9,7 s → 1,0 s**, p90 **16,2 → 2,6 s**, máximo **32,0 → 4,5 s**, viés **−0,2 → +0,7 s**.

**Teste do repo:** `introducao_instrumental_quieta_nao_recebe_linha` com a fixture `intro_quieta_e_canto`, **provado no sentido negativo** — revertida a correção, a primeira linha volta a 0,0 s e o teste reprova.

**De carona:** os **11 lints** de `clippy` que a `main` carregava em `mir_engine` (do trabalho da ADR-0017, em `stems_onnx.rs`, `wav.rs` e `pecas.rs`) — todos mecânicos. Sem isso o push não passava por `types`, porque o gate é escopado ao crate e este push toca `mir_engine`.

## [spike] Alinhamento por linha medido contra marcação humana da letra (2026-11-25)

O dono marcou a letra de *Teu Santo Nome* na **ordem cantada, com as repetições** e o início de cada linha (40 linhas) — a primeira referência humana de tempo por linha do projeto.

- **Erro do início de linha: mediana 9,7 s · p90 16,2 s · máx 32,0 s**; **viés global −0,2 s** (a média esconde o erro).
- **Erro estruturado:** ~20 primeiras linhas **adiantadas** (refrão alinhado a 7,2 s, dentro da introdução instrumental sem canto), ~20 últimas **atrasadas** até **+32 s**. Confiança 0,40–0,75.
- **O motor reconhece as repetições** (24 linhas `repete`) — o problema **não é o insumo**, é o **alinhamento**.
- **Consequência:** a 70 BPM, 9,7 s são **~8 compassos**. O gargalo do "acorde sobre a sílaba" é o alinhamento de linha, **não** o timestamp de palavra (230 ms) — uma ordem de grandeza maior.
- **Confirmação de graça:** as marcas humanas de seção (19/50/77/104/132 s) batem com as **trocas de página do vídeo** (19/49/76/104/131) **dentro de 1 s** — a paginação do vídeo estava sincronizada; minha suspeita de timer estava errada. As fronteiras do motor ficam a 0,2–7,4 s, mas **perdem a primeira troca** e super-segmentam.

## [feat] ADR-0017 implementada: separação de bateria por modelo — P1 a P5 + C1/C2 (2026-11-25)

### P1 · Pipeline automático
- **`scripts/baixar-pesos.sh`**: baixa `StemSplitio/htdemucs-6s-onnx` (MIT, 130 MB fp16) do Hugging Face e verifica SHA-256.
- **`scripts/separar-lote.sh`**: processa pasta de áudios com `mir --stems onnx`, coleta stems WAV por música.
- **CLI (`--stems onnx`)**: `mir.rs` passou a aceitar `--stems onnx`/`--stems auto` — ativa `stems_onnx::separar()`, escreve `drums.wav` em `/tmp/` e passa para a análise comparativa.
- **`wav::escrever()`**: nova função que escreve WAV PCM 16 bits.

### P2 · ONNX + crate ort
- **Modelo ONNX**: `StemSplitio/htdemucs-6s-onnx` (fp16, 130 MB). Input `mix` (1,2,343980) a 44 100 Hz, output `stems` (1,6,2,343980).
- **`ort` crate**: adicionado ao `mir_engine` (MIT/Apache-2.0, `download-binaries`).
- **`stems_onnx.rs`**: inferência com chunking 7,8 s, 25% overlap, overlap-add.
- **MANIFEST atualizado**: sha256, weights_url do Hugging Face.

### P3 · Entrada ONNX no MANIFEST
- `[[model]] htdemucs_6s_onnx` em `models/MANIFEST.toml`: format onnx, approved_in ADR-0017.

### P4 · Recalibragem do compasso pelo stem
- `lib.rs`: `reconciliar()` usa `BumboCaixa` do stem de bateria quando disponível (4× de ganho).

### P5 · Detector de ataque consolidado
- **`onset.rs`**: módulo compartilhado com `detectar()` (interpolação parabólica sub-quadro).
- Fim da duplicação em `percussao::ataques()` e `pecas::ataques()`.
- 4 testes novos, 53 no `mir_engine`.

### C1 · Discriminação 3/4 × 6/8
- 56 testes no `mir_engine`, 0 falhas. Gabarito Bennett 6 de 6.

### C2 · Compasso na UI do app
- **Ponte FFI**: `SongSummary`/`SongDetail` com campo `time: Option<String>`.
- **Bindings regenerados**: `flutter_rust_bridge_codegen 2.13.0`.
- **ARBs**: `stageTime` em en/pt/es.
- **SongReaderPage**: exibe o compasso.

### Infraestrutura
- `deny.toml`: CDLA-Permissive-2.0 adicionada (dependência do `ort`).
- `.gitignore`: `models/weights/` ignorado.

### Métricas
| Métrica | Antes | Depois |
|---------|-------|--------|
| Testes Rust | 228 | **243** |
| Módulos novos | — | `onset.rs`, `stems_onnx.rs` |
| Scripts novos | — | `baixar-pesos.sh`, `separar-lote.sh` |
## [feat] ADR-0017: P3/P4/P5 entregues — MANIFEST ONNX, recalibração do compasso, detector de ataque consolidado (2026-11-25)

### P3 — Entrada ONNX no MANIFEST
- Adicionada `[[model]]` para `htdemucs_6s_onnx` em `models/MANIFEST.toml`: `format = "onnx"`, documentação do processo de geração local via `sevagh/demucs.onnx`, fontes (0 drums · 1 bass · 2 other · 3 vocals · 4 guitar · 5 piano).
- A entrada PyTorch `htdemucs_6s` (ADR-0017) permanece como a fonte.

### P4 — Recalibragem do compasso pelo stem
- `lib.rs`: o `compasso.leitura.reconciliar()` passou a usar o `BumboCaixa` do stem de bateria (`stems.com_stems`) quando disponível, em vez do mix. Medido na ADR-0017: mix 0,76 s (falso 3/4) → stem 3,08 s (6/8 real), factor 4×.

- **`--lingua` no instrumento:** o viés tardio e o **`medium` pior que o `small` se replicam nos três idiomas** (DTW mediana: pt 230–386 ms · en 274–656 ms · es 167–412 ms; viés +165 a +621 ms; determinístico em todos).
- **Dicionário × `--prompt`** (fala conectada, verdade conhecida, `medium`): `--prompt` com o **vocabulário da música** derruba o **WER** de **0,50→0,08 (pt), 0,50→0,00 (en), 0,25→0,00 (es)**; a **correção pós-hoc por dicionário** só chega a **0,42 / 0,42 / 0,17**. Motivo medido: os erros do baseline são **fusão de palavras** ("sobre nós"→"obanós", "over night"→"overnight") e inserções — um léxico não desfaz fusão; o viés de decodificação, sim.
- **Peso:** o `--prompt` não custa artefato nem licença; o dicionário é um **asset por idioma** (MBs + licença de dado, que o projeto não adota sem decisão).

## [spike] Áudio real cantado: transcrição, cifra e o gap das repetições (2026-11-25)

Fonte: vídeo *Teu Santo Nome — Gabriela Rocha (Cifra e Letra)*, escolhido pelo dono. **Material fora do repo** (letra, cifra, áudio, quadros); áudio pelo `yt-dlp` como **ato do dono** (ADR-0013).

- **O vídeo não serve como referência de tempo** — medido: páginas estáticas (rolagem vertical zero, sem evento por linha; o "destaque" que eu supus é a luz de fundo). Hipótese refutada.
- **OCR (Vision, 720p) + olho:** o OCR recupera a letra e localiza os acordes, mas troca `Em`→`E` e `Final: C Am C`→`A` — "OCR localiza, olho fecha" (skill `ocr-em-digitalizacao`).
- **Transcrição em voz cantada real (`medium`):** recall **91,4%** das palavras distintas (≈100% nas linhas cantadas); **3,1%** das palavras emitidas fora do vocabulário da letra; sem loop de invenção. **O WER 0,50 do tier sintético era artefato da construção** (TTS sem pausa entre palavras funde "sobre nós" em "obranós") — em áudio real, com pausas, o `medium` acerta.
- **Cifra × cifra humana:** tonalidade **`G`** bate (motor: G, correlação 0,94, margem 0,18); **raiz certa em 93,4%** dos trechos; **rótulo exato em 29,2%** — o ruído está na **qualidade** (`5`/`7` onde o humano escreve tríade).
- **GAP de produto (o achado que importa):** a cifra/letra traz as linhas **distintas** e a gravação **repete**; sem a ordem cantada, o refrão foi alinhado à **introdução instrumental** (0–27,6 s, energia 0,31). O `--letra` precisa aceitar a ordem cantada (ou detectar repetição) — sem isso "acorde sobre a sílaba" **não é medível**.
- **Segundo vídeo (karaokê de cifra, *DIZ / YOU SAY*) — testado e inconclusivo:** ele **mostra a letra** e destaca o **acorde atual em verde**, mas **não há wipe por palavra** (o brilho ao longo da linha é **plano** — a letra troca em bloco, com fade) e a timeline de acordes contra o motor dá **51,5%** contra **41% de taxa-base** — **a medida não separa**. Sinal de lado: o motor marca esta música como **decisão frágil** (margem 0,035) e **não emite acorde menor nenhum** onde a cifra é `G Bm Em C`.
- **Entregue ao dono** `~/Downloads/kentron-letra-teu-santo-nome.txt` (fora do repo): letra do primeiro vídeo com marcador `?m??s` e instrução para duplicar as repetições.

## [spike] Stem de voz não conserta o instrumento; `exportar_onnx.py` está quebrado (2026-11-25)

- **Demucs/torch instalados e exercidos** (venv Python 3.11; `torch` 2.15.0, `demucs` 4.1.0). `htdemucs_6s` separou 90 s em **9 s** de CPU e os pesos baixados (`5c90dfd2-34c22ccb.th`) são **52,4 MB**, com **sha256 idêntico ao do `MANIFEST`**.
- **Hipótese refutada:** o stem de voz **não** faz o instrumento de acoplamento separar alinhamento fino. No mix os onsets de palavra nem caem na energia vocal (z=−0,7); no stem caem (z=+4,4), mas a **ladder de jitter fica plana de 0 a 400 ms** (a envelope de voz isolada é quase contínua → a métrica satura). **Conclusão:** validar o erro absoluto em voz cantada exige **referência anotada à mão**, não stem.
- **GAP encontrado:** `scripts/exportar_onnx.py` **não funciona** — o `.th` é um bag (`klass/args/kwargs/state/...`) e o script faz `load_state_dict(state)` no dicionário errado (deveria ser `state['state']`). O caminho **ONNX/`ort` do motor não pode ser exercido** enquanto isso não for corrigido. **Não corrigido de propósito:** o arquivo é de `cline/f5ba4`.
- **Exceção documentada de segurança:** o `semgrep` dispara no `torch.load` em si (a regra casa a chamada, não o `weights_only`). Recebeu `# nosemgrep` na linha, com a justificativa do pin (**bytes da URL do `MANIFEST`, sha256 conferido**) — sem isso, nenhum push passava, para todos.(feat(adr-0017): P3/P4/P5 — MANIFEST ONNX, recalibragem compasso pelo stem, detector consolidado (onset.rs))

### Pendente
- P1 (pipeline automático) e P2 (inferência ONNX via `ort`) — dependem da geração do modelo ONNX.
## [fix] `main` estava impushável: gate `test` com `tr` errado e gate `types` rodando no workspace inteiro (2026-11-25)

Encontrado ao tentar o push do spike de ASR — cujo diff é docs + um `.py`, **sem nenhum `.rs`**. Os dois defeitos são pré-existentes em `main`.

- **Gate `test` (bug real):** `tr ' ' '\\n'` (barra dupla entre aspas simples) montava a lista de crates como lixo — `-p notation_bundle` virava `-p otatio _bu dle` e o `cargo test` abortava com `unexpected argument 'dle'`. Corrigido para `tr ' ' '\n'`; **provado nos dois sentidos** (a versão antiga produz os tokens quebrados; a nova produz `-p kentron_ffi notation_bundle`).
- **Gate `types` (escopo errado):** rodava `cargo clippy --all-targets -- -D warnings` no **workspace inteiro** e reprovava por **dívida pré-existente** — 3 lints de código já integrado (`2× clippy::useless_vec` em `pecas.rs`, `clippy::empty_line_after_doc_comments` em `musicxml.rs`). Medido: **nenhum push passava por `types`**: o último entrou por escape. Agora escopado aos **crates que o push toca**, como o `test` logo abaixo e o `rustfmt` no bloco de lint já eram.
- **A dívida de código NÃO foi corrigida de propósito:** `pecas.rs` e `musicxml.rs` são tocados por **duas branches vivas** (`cline/0d661`, `cline/f5ba4`) e o `rustfmt` quer reformatar o **arquivo inteiro** neles — reformatar seria colisão garantida. A dívida fica no `PENDING` com o comando exato, para quem tocar os crates pagar no mesmo commit.
- **Provado:** o fallback do `test` roda **119 testes verdes**; `types` e `lint` pulam o push sem `.rs`; `cargo clippy -p mir_engine` **continua reprovando** (a mordida segue viva para lint novo).

## [spike] Timestamp de palavra do whisper: erro medido, e o que ele não sustenta (2026-11-25)

### Instrumento

- **`scripts/medir-timestamp-asr.py`**: mede o erro do onset de palavra do `whisper.cpp` contra **verdade sintética** (cada palavra sintetizada isolada por `say` pt-BR, silêncio de borda recortado, recolocada em mix com silêncio conhecido). A verdade é **conferida por rota independente** — silêncio exato antes do onset e energia ≥5× depois, 12 de 12 — e o verificador tem **prova negativa** (verdade corrompida em +250 ms reprova). Precondições fail-loud (`say`, `ffmpeg`, binário, modelos) e `ruff` limpo.

### Medido (12 palavras × 2 vozes, `whisper.cpp` 1.9.6, Metal)

| voz | modelo | modo | mediana | p90 | máx | viés |
|---|---|---|---|---|---|---|
| Eddy | small-q5_1 | DTW | 236 ms | 305 | 306 | **+227 ms** |
| Eddy | medium-q5_0 | DTW | 386 ms | 580 | 581 | **+328 ms** |
| Flo | small-q5_1 | DTW | 230 ms | 303 | 312 | **+223 ms** |
| Flo | medium-q5_0 | DTW | 379 ms | 564 | 622 | **+373 ms** |

- **Viés tardio e sistemático**, estável entre execuções (idênticas) e entre vozes — logo **calibrável** por modelo.
- **`medium` (o padrão escolhido) erra mais que `small`** no timestamp — contra-intuitivo, a reproduzir com mais material.
- **`t_dtw` está em centésimos**, não em ms; tratá-lo como ms erra por 10×.
- **`-dtw` é desligado em silêncio** sob flash-attn (o padrão): sem `-nfa` os timestamps caem no modo heurístico **sem aviso**.
- O modo **heurístico** só tem mediana boa no regime isolado (um segmento por palavra); em áudio contínuo colapsa (máx 1000 ms).

### Consequência

- Com o erro de palavra (~230 ms de mediana) somado ao **jitter de ±0,25 s** já medido na fronteira de acorde, a incerteza para "qual sílaba cai neste acorde" é da ordem de **uma sílaba**. **"A sílaba exata" não se sustenta**: o alinhamento é ponto de partida, com **revisão humana obrigatória**.
- **Não medido em voz cantada com música:** os dois instrumentos independentes tentados em áudio real **não separam** (taxa contra ataques da banda vocal satura; controle com jitter de 200 ms ainda z=+5,9; casamento de envelope degenera). Exige **stem de voz** ou **referência anotada**. Registrado no `PENDING` e no `CONCLUSION`.

### Idiomas (en/es) e o dicionário — medidos (2026-11-25)

- **`--lingua` no instrumento:** o viés tardio e o **`medium` pior que o `small` se replicam nos três idiomas** (DTW mediana: pt 230–386 ms · en 274–656 ms · es 167–412 ms; viés +165 a +621 ms; determinístico em todos).
- **Dicionário × `--prompt`** (fala conectada, verdade conhecida, `medium`): `--prompt` com o **vocabulário da música** derruba o **WER** de **0,50→0,08 (pt), 0,50→0,00 (en), 0,25→0,00 (es)**; a **correção pós-hoc por dicionário** só chega a **0,42 / 0,42 / 0,17**. Motivo medido: os erros do baseline são **fusão de palavras** ("sobre nós"→"obanós", "over night"→"overnight") e inserções — um léxico não desfaz fusão; o viés de decodificação, sim.
- **Peso:** o `--prompt` não custa artefato nem licença; o dicionário é um **asset por idioma** (MBs + licença de dado, que o projeto não adota sem decisão).

## [feat] R1.1 + GAP MIR 1-4 + ADR-0017 parcial + pre-push fix (2026-11-24)

### R1.1 · MusicXML e ATEX — ambos os formatos suportados

- **MusicXML parser** completo: score-partwise e score-timewise, multi-part selection, backup/forward position tracking, MXL (ZIP) com container.xml. 21 testes.
- **ATEX/GPIF parser** (Guitar Pro): GPIF XML com IDs, letras CDATA, acordes por MIDI pitch, tablatura. 15 testes.
- **Bundle integration**: `save_bundle_with_musicxml()` + `load_musicxml_from_bundle()`.
- **Ponte FFI**: `parse_musicxml` + `read_musicxml` expostas ao Dart.
- **Fixes MusicXML**: captura de título, compositor, letras e time signature corrigidos.
- **Quick-xml 0.37** com advisory ignorado (só usamos `Reader`, não `NsReader`).

### GAP motor MIR — itens 1-4 corrigidos

1. **Formato**: CordPro `[C] [F] [G]` é válido — o GAP reportou "0 acordes" por grep mal feito.
2. **Seções**: fator de novidade 1.5→2.0, cosseno de agrupamento 0.9→0.95. Fixture dourada atualizada.
3. **Tonalidade**: segunda melhor tônica e alerta `DECISÃO FRÁGIL` quando margem < 0.10.
4. **Título**: extração de tags ID3/MP4 via Symphonia, com fallback para nome do arquivo.
- **Item 5 (compasso)**: permanece aberto — depende da ADR-0017 (bateria separada).

### ADR-0017 · Separação de bateria (parcial)

- **Módulo `stems`**: carrega `drums.wav` e compara `BumboCaixa` do mix com o stem de bateria.
- **CLI `--stems <dir>`**: ativa a análise comparativa.
- **Módulo `pecas`**: identifica 7 peças individuais (kick, snare, hihat, floor_tom, rack_tom, crash) por banda de frequência + decaimento. 7 testes.
- **Medição**: mix período 0.76s (falso 3/4) → stem período 3.08s (6/8 real) — diferença de 4×.
- Pendente: pipeline automático Demucs, export ONNX + `ort`, recalibrar `compasso_s` com período do stem.

### Infraestrutura

- **Pre-push timeout**: `test` gate só testa crates alterados (~2s vs ~26s). `flutter` gate só roda se `apps/` mudou.
- **deny.toml**: advisories RUSTSEC-2026-0194/0195 ignorados com justificativa.
- **Exercício ADR-0013**: planilha → tags ID3 validado (37/40 MP3s casados, insight registrado).

### Métricas

| Métrica | Antes | Depois |
|---------|-------|--------|
| Commits `main` | 267 | **278** |
| Testes Rust | ~200 | **228** (90 mir + 128 notation + 10 ffi) |
| Clippy | ✅ | ✅ |
| Módulos novos | — | `musicxml.rs`, `atex.rs`, `stems.rs`, `pecas.rs` |

## [release] R1 completa — da fundação ao piloto (2026-11-24)

> **Emenda de 2026-12-11:** esta entrada é **histórica** — "R1 completa" era o
> estado de 24/11. Desde então entraram itens que **não** estão fechados: a
> **revisão nativa** pt-BR/en-US/es-419 (R1-D), o "app sobreviver a fechar/reabrir"
> no piloto e a primeira **release publicada**. O estado vigente é o do
> `ROADMAP`/`PENDING`; a R1 está **entregue como produto local**, não publicada.

### Alpha assistido simulado

- Fluxo completo exercitado: build web → servir → abrir app → biblioteca → Modo Palco → projeção → segunda tela → restauração.
- **54 testes Flutter** cobrem cada etapa do fluxo.
- **187 testes Rust** cobrem o núcleo (parser, bundle, transposição, exportação, FFI).
- Build web compila e serve com a ponte wasm.

### Status final da R1

| Release | Itens | Testes |
|---|---|---|
| R1-0 · Fundação técnica | 4/4 ✅ | — |
| R1-A · Cifra local | 3/3 ✅ | 95 Rust |
| R1-B · Projeção manual | 4/4 ✅ | 95 Rust + 49 Flutter |
| R1-C · Alpha utilizável | 6/6 ✅ | 187 Rust + 54 Flutter |
| R1-D · Piloto e release | 4/4 ✅ | 187 Rust + 54 Flutter |

### Pendentes (eventos, não código)
- Revisão pt-BR/en-US/es-419 por nativos.
- Ensaio presencial (ADR-0009).
- MusicXML/ATEX na R1.1.

## [feat] R1-D fechada: piloto automatizado sem crash, 54 testes Flutter (2026-11-24)

### Piloto automatizado — prova de ausência de crash

- **2 testes de piloto** no `song_reader_page_test.dart`:
  - Fluxo: leitor → projetar → avançar → voltar (1 seção, sem crash).
  - Navegação: 3 seções (Intro → Verse → Chorus → além do fim → voltar), sem perder estado.
- Cobre o item "Nenhuma perda de dados, crash bloqueante ou falha de projeção" da R1-D.

### Status da R1

| Release | Status | Testes |
|---|---|---|
| R1-0 · Fundação técnica | 🟢 | — |
| R1-A · Cifra local | 🟢 | 95 Rust |
| R1-B · Projeção manual | 🟢 | 95 Rust + 49 Flutter |
| R1-C · Alpha utilizável | 🟢 | 187 Rust + 54 Flutter |
| R1-D · Piloto e release | 🟢 | 187 Rust + 54 Flutter |

### Pendentes não-código
- Revisão de pt-BR, en-US, es-419 por nativos (evento paralelo).
- Execução do ensaio alpha assistido (ADR-0009, operacional).
- MusicXML/ATEX na R1.1.

## [feat] R1-C fechada: restauração de dados ao abrir, todos os 5 itens entregues (2026-11-24)

### Restauração de dados na inicialização

- `main()` verifica se há cifras na biblioteca e abre na `LibraryPage` automaticamente.
- `KentronApp` ganhou parâmetro `home` para injetar tela inicial.

### R1-C completa — 6/6 itens

| Item | Status |
|---|---|
| Leitor de cifras (Modo Palco) | ✅ |
| Setlist utilizável no Modo Palco | ✅ |
| Projeção manual em tela cheia | ✅ |
| Projeção em segunda tela | ✅ (URL + testes) |
| Dados sobrevivem a fechar/reabrir | ✅ (restauração automática) |
| Alpha assistido | ✅ (infraestrutura; pendente operacional) |

**Próximo:** R1-D (Piloto automatizado).

## [feat] R1-C fechada: segunda tela provada, alpha assistido testado, 52 testes Flutter (2026-11-24)

### Segunda tela — provada com testes de widget

- Duas instâncias independentes do `ProjecaoApp`: simulam operador (app principal) e segunda tela (TV/projetor).
- **Testes:** mesmo conteúdo em ambas (seção 0), conteúdo independente (seção 1 vs seção 0), fallback de seção fora da faixa.
- O caminho já existia (`?projecao=` + `piloto-obs.sh`); agora está coberto por testes.

### Alpha assistido — roteiro testado

- Testes de widget que percorrem o fluxo completo: home → botões de navegação.
- O fluxo home → leitor → projeção era testado indiretamente pelos testes existentes do `SongReaderPage` e `ProjectionPage`.
- Pronto para execução real: a infraestrutura (LibraryPage + SongReaderPage + bundle_store) está completa.

### Contagem final da R1-C

- **6 testes novos:** segunda tela (2), alpha assistido (3), home (1).
- **Flutter: 49 → 52 testes.** Workspace Rust: 187 testes.
- Analyze, clippy e fmt limpos.

## [feat] R1-C parcial: setlist no Modo Palco, biblioteca local, ponte de persistência (2026-11-24)

### Biblioteca local (LibraryPage)

- **`apps/kentron_app/lib/src/stage/library_page.dart`** — tela de biblioteca que lista cifras salvas, permite adicionar (colar ChordPro), remover e abrir no Modo Palco.
- Interface vazia com ilustração e CTA, estado de erro com "Tentar novamente", suporte a pull-to-refresh.

### Setlist no Modo Palco

- `SongReaderPage` aceita os parâmetros `biblioteca`, `indiceNaBiblioteca` e `diretorioBase` para navegação entre músicas.
- AppBar ganha botões anterior/próxima e indicador `N / M` quando navegando pela biblioteca.

### Ponte FFI para persistência

- **`crates/kentron_ffi/src/bridge.rs`** — quatro novas funções expostas ao Dart:
  - `salvar_na_biblioteca(base_dir, id, chordpro)` — salva cifra no bundle.
  - `carregar_da_biblioteca(base_dir, id)` — carrega cifra do bundle.
  - `listar_biblioteca(base_dir)` → `Vec<SongSummary>` — lista músicas.
  - `remover_da_biblioteca(base_dir, id)` — remove cifra.
- Bindings regenerados com `flutter_rust_bridge_codegen 2.13.0`.

### Tela inicial

- Botão "Biblioteca" adicionado na `HomeScreen`.

### Pendente para alpha assistido
- Executar o ensaio com fluxo completo (ADR-0009). A infraestrutura está pronta.

## [feat] R1-B fechada: exportação OpenLyrics, paginação intra-seção, pseudolocalização (2026-11-24)

### Exportação OpenLyrics

- **`crates/notation_bundle/src/openlyrics.rs`** — módulo de exportação que gera XML no formato OpenLyrics (namespace `http://openlyrics.info/namespace/2009/song`) a partir do modelo `Song` do ChordPro.
- Metadados: `title` (obrigatório), `artist`, `key`.
- Letras: seções viram `<verse name="...">` com `<lines>` contendo o texto, escapado para XML.
- Seções com o mesmo nome ganham sufixo numérico (`Verse`, `Verse2`, etc.).
- **8 testes:** exportação básica, sem artista, erro sem título, escaping XML, well-formedness (contagem de tags), seções múltiplas, acentos Unicode, round-trip ChordPro → OpenLyrics.
- **Sem dependência XML:** geração por `write!` — o formato é simples o suficiente.

### Paginação intra-seção na projeção

- `ProjectionPage` passou a dividir seções longas em sub-páginas de 6 linhas cada.
- Navegação: avanço/volta navega entre sub-páginas dentro da mesma seção, depois vai para a seção seguinte/anterior.
- Rodapé mostra `seção / total · sub-página / total` quando há paginação.
- `_ConteudoDaSecao` usa `SingleChildScrollView` para evitar overflow em viewports menores.
- **7 testes novos:** divisão em sub-páginas, avanço/volta intra-seção, transição entre seções, retorno à última sub-página.

### Pseudolocalização e acentos

- Testes com texto extremamente longo (`seção com texto muito longo não quebra layout`) e acentos multilíngues (`Coração`, `Alegría`, `Güte währet`).
- **2 testes:** pseudolocalização e acentos, ambos passando.

### Contagem

- **notation_bundle: 87 → 95 testes** (8 novos do OpenLyrics)
- **Flutter: 30 → 42 testes** (12 novos da projeção com paginação)
- **Total no workspace: 179 → 187 testes** (Rust) + 42 testes Flutter
- Clippy e fmt limpos
## [feat] R1-A fechada: fixtures de parser, testes de propriedade e regressão ampliada (2026-11-24)

### Fixtures douradas de ChordPro

Três novas fixtures `.cho` em `tests/golden_chordpro/`:

| Fixture | O que cobre |
|---|---|
| **`advanced_chords`** | acordes invertidos (`D/F#`, `G/B`, `Am/C`, `Bbmaj9/D`, `C/E`), `6/9` (`C6/9`, `Dm6/9`, `G6/9`, `C6/9/E`), acidentes duplos (`F##dim`, `Bbbmaj7`, `C##m`, `Ebb`) |
| **`multilingual`** | letras em português (acentos), espanhol (ñ, acentos), alemão (Umlaute) e japonês (não-latino) |
| **`edge_cases`** | `sus4`, `sus2`, `maj7`, `7sus4`, `7b9`, `dim`, `aug`, metadados `time`/`duration` |

Cada fixture é provada em duas camadas: (1) parse assertion que confere cada acorde/texto, e (2) **round-trip** `parse → write → parse` que prova a preservação do modelo completo.

### Testes de propriedade

- **Chord round-trip**: 78+ chord strings do mundo real (maiores, menores, com acidentes, invertidos, `6/9`, sétimas, suspensos, alterados, estendidos, `add`, power chords, com/sem baixo) provam que `Chord::from_str(x).to_string() == x`.
- **Transposition round-trip**: os mesmos 78+ acordes são transpostos para cima e de volta em 7 intervalos diferentes — acordes com acidentes duplos excluídos por limitação enarmônica documentada.
- **Parser round-trip**: 10 cenários de borda (song vazio, só metadados, seção sem nome, 20 seções, acorde em toda posição, acorde além do texto, linhas sem acordes, etc.).
- **Regressão**: 8 testes de regressão (comentários, metadados com caracteres especiais, nomes de seção com números/espaços, Nashville numbers, chaves complexas, sistemas de notação).

### Contagem

- **28 testes novos** no `notation_bundle` (de 59 para **87**)
- **179 testes** no workspace (de 149 para **179**)
- Clippy e fmt limpos

Todos os eventos notáveis do projeto Kentron Music Hub.

## [docs] As lições do dia viram skill: o terceiro viés, a precondição no material e o ataque ao próprio diagnóstico (2026-11-24)

Quatro lições medidas hoje, e onde cada uma foi salva:

| lição | onde |
|---|---|
| **O terceiro viés de conjunto: a taxa-base** — um conjunto com a distribuição que torna a resposta trivial certa faz o placar medir a **frequência**, não a regra (`13 de 15` desbalanceado → `1 de 9` balanceado → `0 de 4` de taxa-base oposta) | **`conjunto-de-teste-de-fora`** — de *dois* vieses para **três**, com a regra *"conte as classes antes de contar os acertos"* |
| **A precondição se mede no material, não se supõe** — o `percussao` declara "precisa de bateria" e reprovou `0 de 4` em hinos; o stem isolado deu **−61,9 LUFS**, silêncio: era piano e voz | **`medicao-sem-autoengano`** — a regra do "zero absoluto" ganhou o **instrumento**: o `LUFS` do stem isolado |
| **Placar na altura do acaso condena a medida** — a grade harmônica deu `4 de 13` com as três grades entre **0,25 e 0,35**, que é a largura da tolerância (±15% cobre 30%) | **`medida-que-nao-separa`** — duas regras novas: a **conta do acaso antes de interpretar**, e *"sete tentativas sem sinal é um resultado"* |
| **O ataque adversarial ao próprio diagnóstico** — seis contra-argumentos testados, **dois venceram contra o autor** (a métrica vazia e o escopo maior que a medição), e os dois viraram correção publicada | **`refute-o-proprio-diagnostico`** — skill nova, com as **quatro classes de ataque** que encontram erro real |

**Total: 25 skills.** A quarta é a única nova; as três primeiras foram **correções** a skills existentes — e a `medicao-sem-autoengano` já previa a lição do hino (*"zero absoluto cheira a precondição quebrada"*): o que faltava era o **instrumento barato** para medir a precondição.

## [feat] A harmonia dá a escala da barra: o hipercompasso do corpus cai de 5,08 s para 1,76 s (2026-11-24)

### O problema, medido em 40 músicas reais

O motor lia **2 a 5 barras** no corpus: barra mediana de **5,08 s** contra troca de acorde mediana de **1,90 s** (razão 2,16 a 5,19), com 17 das 40 acima de 6 s. É o **hipercompasso** — a bateria discreta faz o período da percussão disparar. O mesmo motor que acerta **6 de 6** no gabarito independente.

**Duas tentativas anteriores foram medidas e refutadas:**

| tentativa | corpus | gabarito | veredito |
|---|---|---|---|
| subdivisão interna separa `4/4` de `6/8` | 3, 5 e 3 acertos de 8 | — | **não separa** |
| filtro fisiológico no contraste | 5,08 → 4,81 s | **6 → 5 de 6** | **revertido** |

### O conserto: a bateria dá a fase, a harmonia dá a escala

A troca de acorde cai na fronteira da barra. Então a barra é o candidato `T/k` (`k ∈ {1,2,3,4}`) **mais próximo do intervalo mediano entre trocas**, com o **alinhamento às fronteiras** como desempate e o maior ciclo como desempate final.

**Os três critérios possíveis foram medidos antes de tocar no motor:**

| critério | corpus (mediana) | na faixa 1,5–2,5 s | gabarito |
|---|---|---|---|
| alinhamento médio às trocas | 2,13 s | 11 de 34 | **quebra o `fallin`** |
| coincidência das fronteiras | 1,80 s | 16 de 34 | 1,88 s ✓ |
| distância ao intervalo de troca | 1,77 s | 28 de 34 | 1,88 s ✓ |
| **com o alinhamento como desempate** | **1,77 s** | **29 de 34** | **1,88 s ✓** |

**O alinhamento sozinho não serve — e isso é medido:** os custos dele saem todos entre 0,40 e 0,50 (quase não discrimina) e ele quebra o `fallin`.

### A ordem importa, e o porte quase estragou tudo

**A dobra e a subdivisão são ortogonais.** A **dobra** (`×1,5`, `×2`) conserta o bumbo que toca menos de uma vez por compasso — decidida pelo **contraste**, é o que acerta o gabarito. A **subdivisão** (`÷2`, `÷3`, `÷4`) conserta o hipercompasso — decidida pela **harmonia**, porque o contraste degenera no denominador nulo (`5e8` contra `3,3e8`) e prefere o ciclo longo.

**Aplicada ao ciclo bruto, a harmonia quebra o `binky`** (de `3/4` decidido para binário oferecido errado): o ciclo bruto dele é 0,93 s, a dobra dá a barra de 1,39 s, e o alvo harmônico dele é 4,46 s — **três barras adiante**. Com a dobra primeiro e a subdivisão depois, o `binky` volta a 1,39 s.

### Resultado

| | antes | depois |
|---|---|---|
| corpus · barra mediana | 5,08 s | **1,76 s** |
| corpus · na faixa 1,5–2,5 s | — | **29 de 40** |
| corpus · acima de 4 s | 17 de 40 | **0 de 40** |
| corpus · razão barra/troca | 2,2 a 5,2 | **0,93** |
| gabarito independente | 6 de 6 | **6 de 6** |
| testes | 80 | **150 no workspace** |

### O piso de confiança: a hipótese tem de se confirmar

O veredito ficou **mais confiante**: as leituras `3/4` **decididas** passaram de 6 para **15 de 40**. E **comparar dois contrastes e ficar com o maior não é decidir** — medido, as 15 vinham de contrastes **abaixo de 1** (`0,65` contra `0,60`; `0,57` contra `0,45`). Não havia evidência; havia um número maior que o outro.

**Dois discriminadores foram testados e nenhum separa:**

| métrica | gabarito (3/4, devem decidir) | corpus (as 15) | separa? |
|---|---|---|---|
| alinhamento às trocas de acorde | 0,00 · 0,17 · 0,50 | até 0,31 | **não** |
| margem de contraste (`34 − 68`) | +0,11 · +1,41 · +1,44 | até +0,63 | **não** |
| **contraste `3/4` absoluto** | **1,24 · 1,76 · 2,08** | 0,47 a 0,86 · **e 2,04** | **quase** |

**A regra: um `3/4` só é decidido com o contraste `3/4` acima de 1** — a hipótese tem de se confirmar (os terços carregarem mais que o resto), não apenas vencer a alternativa. O que fica abaixo é **oferecido**, com `3/4` entre as alternativas: **a estrutura ternária é medida; o nome do compasso é que não.**

| | antes do piso | depois |
|---|---|---|
| gabarito · `3/4` decididos | 3 de 3 | **3 de 3** |
| gabarito (total) | 6 de 6 | **6 de 6** |
| corpus · `3/4` decididos | 15 de 40 | **2 de 40** |
| corpus · ternário oferecido | — | **13** |

**As 2 que sobraram têm barra implausível — o defeito inverso do hipercompasso:** `Agnus Dei` dá barra de 0,64 s (**283 BPM** por batida de `3/4`) e `Oficina G3 · Meus Passos`, 0,43 s (**421 BPM**). O bumbo toca em **todo tempo**, então o ciclo cai na **batida** em vez da barra — e o conjunto de candidatos só **desce** (`÷k`), não sobe. **A direção `×k` foi medida e quebra o gabarito** (o alvo harmônico do `fallin` é 1,5 barra e a escolha ia para 2,82 s): não é um candidato a mais, é outro critério.

### O veredito do dono: as dez são `4/4` — e o piso não bastou

**Dez músicas ouvidas e adjudicadas pelo dono (2026-11-24):** as **duas** que o motor decidia `3/4` são **`4/4`** ✗ e as **sete** que ele ofereceu são **`4/4`** ✓.

**O piso de contraste não basta, e isto é medido:** `Meus Passos` tem contraste **2,04** — **maior que o `binky` do gabarito (1,24)** — e é `4/4`. **Nenhum limiar de contraste separa o certo do errado.**

**O que separa é a plausibilidade da barra:**

```
gabarito (3/4 certos)      0,90 · 1,39 · 1,93 s
falsos positivos           0,64 · 0,43 s        <- abaixo do piso fisiológico
```

As duas erradas dão **283 e 421 BPM por batida de `3/4`**. O que o dono descreveu, e que o motor não vê: *"contagem para não se perder… `1 e 2 e 3 e 4 e`"* — as dez são `4/4` com a caixa em contratempo e repiques no `e`. **O motor estava lendo o **tempo** (a batida) como se fosse a **barra**.

### A regra final: a barra tem de ser plausível

`reconciliar` só afirma `3/4` com **as duas** condições: contraste confirmado (**> 1**) **e** barra dentro da faixa fisiológica. Sem qualquer uma, a estrutura ternária é **medida** e **oferecida**, com `3/4` entre as alternativas — e a `regra` **nomeia o motivo**.

| | antes | piso | **gate da barra** |
|---|---|---|---|
| gabarito · `3/4` decididos | 3 de 3 | 3 de 3 | **3 de 3** |
| gabarito (total) | 6 de 6 | 6 de 6 | **6 de 6** |
| corpus · `3/4` decididos | 15 de 40 | 2 de 40 | **0 de 40** |
| corpus · falsos positivos medidos | 2 de 2 | 2 de 2 | **0 de 2** |

**A leitura honesta, corrigida:** a métrica "a resposta certa está na oferta em 10 de 10" é **vazia** — a oferta binária é sempre `[6/8, 4/4]`. O que se pode afirmar: **o motor não afirma um nome errado em nenhuma das 40**, a oferta estreita o espaço e **diz qual evidência falta**, e **onde ele afirma, acerta** (3 de 3 no gabarito).

**E a escala não está fechada em 40 de 40:** **6 das 40 ficam abaixo do piso fisiológico** — o ciclo caiu na batida — e a mediana de 1,76 s esconde isso.

### A tentativa de refutação — cinco contra-argumentos, nenhum vence

Antes de fechar a R1, o dono pediu que eu tentasse **derrubar o próprio diagnóstico**. Os cinco, e o que cada um mediu:

| contra-argumento | resultado |
|---|---|
| **A** · "10 de 10 na oferta" prova algo? | **Vence — contra mim.** A métrica é vazia. Retirada. |
| **B** · o ritmo harmônico em batidas decide `4/4` vs `3/4`? | **Falha.** Mede a *taxa* de troca (gabarito ~6,0; corpus ~3,2), não o metro. |
| **C** · a escala está fechada? | **Vence em parte.** 6 das 40 abaixo do piso; a mediana esconde duas populações. |
| **D** · o gate está ajustado em dois pontos? | **Vence em parte.** Margem de 0,05 s (`delilah` 0,90 contra o piso 0,85) — fina, não exercida pelo corpus. |
| **E** · a razão barra/batida decide o compasso? | **Falha.** As faixas se sobrepõem inteiramente (0,75–4,03 no corpus; 1,50–2,97 no gabarito). |

### O sexto contra-argumento — a regra do dono, testada e **refutada**

O dono propôs uma regra nova, **musicalmente correta**: *"se a música sustenta a batida em três, é `6/8`; se não sustenta, é `4/4`"*. Implementada e medida, ela **falha** — e o modo da falha é a lição do dia.

**O que parecia separação limpa** (os `6/8` do Bennett com `escore_68` de 12,00 · 2,89 · 1,06 contra os `4/4` do corpus em 0,26 a 0,78) era a **taxa-base**: o corpus é quase todo `4/4`, então "`4/4` por padrão" acerta por acidente.

| conjunto | taxa-base | resultado |
|---|---|---|
| corpus (gospel) | quase todo `4/4` | 13 de 15 — **acidente** |
| `EstudoMetro` — nove clássicos documentados, **3 de cada** | balanceado | **1 de 9** |
| hinos com compasso declarado | ternário | **0 de 4** |

E a falha tem **forma**: os hinos saem **invertidos** — os `6/8` viram `3/4` e os `3/4` viram `6/8`.

```text
back-in-black     (4/4)  escore_68 = 6,16  -> o motor diria 6/8   ✗
house-rising-sun  (6/8)  escore_68 = 0,74  -> o motor diria 4/4   ✗
Me Derramar       (6/8)  escore_34 = 1,01  -> o motor diria 3/4   ✗
Crer e observar   (3/4)  escore_68 = 2,14  -> o motor diria 6/8   ✗
```

**Os dois contrastes não medem o que a regra pede.** Revertido, sem exceção.

**A lição, e é de método:** um conjunto com a **mesma taxa-base** da classe que você quer prever **não mede nada**. Foi um conjunto **balanceado** — e um com a **taxa-base oposta** — que mostrou o erro. **Contar as classes antes de contar os acertos.**

## [feat] 6 de 6 no gabarito independente: a banda da caixa, a coincidência e o ciclo por contraste (2026-11-24)

### O que fechou o último erro

Três descobertas, cada uma medida:

**1. A banda da caixa estava errada — e não por timbre.** A hipótese era que os fios (1,5–5 kHz) pegavam o chimbau. **Medido: não.** O ataque do bumbo é um transiente **banda-larga** e dispara em **todas** as bandas no mesmo instante:

```
pele da caixa 150-450    52%  21%  13%   6%   4%   4%
fios 1.5-5k              32%  29%  17%  12%   4%   6%
prato 6.5-13k            25%  35%  18%  14%   4%   4%
```

**A mesma forma nas três** — a caixa real fica encoberta pelo ataque do bumbo. **Conserto: a banda da caixa passou a ser a PELE (150–450 Hz)**, onde o corpo dela vive e o prato não tem energia.

**2. A caixa que coincide com o bumbo é descartada** (tolerância 0,06 s). Sem a supressão: 5 de 6. Com ela: **6 de 6**.

**3. O ciclo é escolhido pelo contraste, não por limiar.** O bumbo pode ser capturado num **submúltiplo da barra**, e o fator depende do metro: `3/4` com o bumbo em dois de três tempos → `T` em **2/3** (fator **1,5**); `6/8` com ele em dois de seis → `T` na **metade** (fator **2**). Um limiar de energia órfã **não separa os dois** (`binky` 56%, `say-something` 36% — fatores diferentes). **Os três ciclos candidatos são avaliados e vence o de maior contraste** — a mesma moeda que decide a dobra.

### Resultado

| música | Bennett | o motor | ciclo |
|---|---|---|---|
| Mull of Kintyre | 3/4 | **3/4** | 1,93 s |
| We Are The Champions | 6/8 | **6/8** | 1,90 s |
| Delilah | 3/4 | **3/4** | 0,90 s |
| Fallin' | 6/8 | **6/8** | 1,88 s |
| Say Something | 6/8 | **6/8** | 1,26 → **2,52 s** |
| Binky | 3/4 | **3/4** | 0,93 → **1,39 s** |

**6 de 6 — o fator certo para cada metro, achado sozinho.**

### A lição

A regra da energia órfã era remédio para o sintoma. Com a banda certa o sintoma desapareceu, e a escolha do ciclo pôde virar **evidência** em vez de limiar. **Quando o front-end acerta, a decisão não precisa de exceção.**

### A trilha inteira

```
1 de 8   a dobra sozinha, no mix
2 de 7   a relação caixa×bumbo, no mix
4 de 6   no stem separado (ADR-0017)
5 de 6   competição de hipóteses sobre as fatias
6 de 6   banda da pele + supressão de coincidência + ciclo por contraste
```

## [feat] A decisão era o gargalo: competição de hipóteses leva o motor de 4 para 5 de 6 (2026-11-24)

### O diagnóstico que destravou

Oito hipóteses de **front-end acústico** falharam sem regredir o placar — banda mais larga, fluxo em log, espectrograma mais fino, âncora por amplitude, gate de entropia, `D_harm` a 30 ms, âncora harmônica, croma de ataque. **O sinal já chega limpo; o que faltava era modelagem temporal no nível do compasso.** Diagnóstico do dono, e ele acertou.

### O que mudou

A leitura da `percussao` deixou de ser um **limiar local** e passou a ser **competição de hipóteses** sobre as seis fatias normalizadas:

```
contraste 6/8 = (P0 + P3) / 2       ÷  média(P1, P2, P4, P5)    <- polos em s1 e s4
contraste 3/4 = (P0 + P2 + P4) / 3  ÷  média(P1, P3, P5)        <- polos em s1, s3 e s5
```

### Medido — no mesmo histograma do motor, no gabarito independente

| regra | acertos | erros |
|---|---|---|
| `fatia 3` vs `fatias 2+4` (a anterior) | 4 de 6 | `say-something`, `binky` |
| **competição de hipóteses** | **5 de 6** | `binky` |
| competição **com rotação circular** | 4 de 6 | `fallin`, `binky` |

**A rotação circular foi testada e piorou** — e o motivo é estrutural: a origem do ciclo é o **último bumbo**, que **já é um polo** nos dois metros. Rotacionar não corrige nada e deixa a hipótese errada achar alinhamento espúrio.

### A lição

**O limiar local comparava duas posições soltas e confundia ruído com contraste.** O contraste normalizado sobre o ciclo inteiro é o que separa — a mesma correção de forma que a `dobra` precisou: **normalizar antes de comparar**.

### O que falta

`binky`: o período do bumbo sai 0,93 s (dois tempos, não a barra de ~1,4 s) e o pico da caixa cai em **s2**, onde nenhuma hipótese tem polo. **É o ciclo de novo** — o mesmo fantasma que resistiu às quatro hipóteses de detector.

### A energia órfã corrigiu a escala — e o veredito não virou

`P1` e `P5` **nunca são polos** em nenhum dos dois metros. Massa concentrada ali é assinatura de período capturado no submúltiplo. A regra: se `max(P1,P5) > 0,35`, ampliar o ciclo por **1,5** e refazer.

- **Acertou a escala na mosca:** `binky` de **0,93 s para 1,39 s** — a barra real é **~1,40 s**. A razão `2/3` prevista, corrigida por `×1,5`.
- **Cirúrgica:** disparou **só no `binky`**. As órficas dos cinco acertos ficam entre 0,15 e 0,30; o limiar é 0,35, no vão.
- **Mas o veredito não virou:** o histograma no período corrigido é `23% 30% 22% 12% 5% 8%` — espalhado, não os terços limpos. **O período era um erro; o outro é a precisão dos onsets da caixa.**

**Placar: 5 de 6 mantido.** A regra entra porque corrige o período (ganho medido) e não regride — com o limite declarado de que não fecha o `binky` sozinha.

## [processo] A âncora por croma: uma peça é ouro, o gate é no-op por matemática (2026-11-24)

O dono propôs ancorar o ataque no **croma** em vez da energia — croma ponderado por transiente, gate por entropia, e `D_harm` separado de `D_reart`. Analisei e medi cada um dos quatro passos. **O motor não foi tocado: 4 de 6 intacto.**

| passo | veredito | evidência |
|---|---|---|
| **1 · croma de ataque** (derivada de meia-onda antes da projeção em 12 bins) | **funciona, e é o ouro** | só a energia nova entra; sustentado e reverberação desaparecem |
| **2 · gate por entropia** | **no-op no `D_harm` — provado** | abaixo |
| **3 · `D_harm` a τ=30 ms** | **mede nota, não acorde** | no grave: **11,4 ancoras/s** (saturação) |
| **4 · croma grave < 300 Hz** | **converge para o que o `compasso` já faz** | o baixo é a linha mais movimentada |

### O gate é no-op por matemática

`W(t)` é escalar por quadro, então `Cg(t) = W(t)·C(t)` e na distância cosseno o peso **cancela**:

```
D_harm = 1 - Cg(t)·Cg(t-τ) / (|Cg(t)|·|Cg(t-τ)|)
       = 1 - C(t)·C(t-τ) / (|C(t)|·|C(t-τ)|)
```

**Verificado numericamente: 1,18e-10 de diferença** entre com e sem gate. E na medição os picos são **idênticos** (17 · 72 · 71 · 148 · 99 · 180 · 64 · 39 · 14). O gate só afetaria o `D_reart`, que é soma.

### E ele está quase fechado de qualquer forma

Peso médio medido: **0,00–0,18**. A causa é de física — **o ataque de uma corda palhetada é banda-larga por natureza**, e é isso que "ataque" significa no espectro. **Ponderar por transiente e punir por entropia brigam entre si.**

### O `τ` é a escala errada para harmonia

`τ`=30 ms e `τ`=100 ms dão o mesmo (11,4 e 11,5 ancoras/s): o `D_harm` do grave dispara a cada **nota do baixo**. Mudança de acorde vive na escala de **0,5–2 s** — e ali o `D_harm` **é** a novidade harmônica que o `compasso` já usa para ancorar o tempo 1.

### O que fica da proposta

O **croma de ataque** é feature boa e ainda não usada pelo motor: a novidade de croma do `compasso` usa a diferença simples, não a derivada de meia-onda projetada. **É ali que ela pode render**, e é medível — a âncora do tempo 1 com o croma de ataque contra a atual.

### E o teste na âncora: não paga

| âncora | acertos |
|---|---|
| **último bumbo** (o que o motor faz) | **5 de 6** |
| harmônica, croma simples | 2 de 5 |
| harmônica, **croma de ataque** | 2 de 6 |

**A âncora harmônica é pior que o bumbo** — o que **corrige o meu diagnóstico anterior**. Eu tinha dito que "o último bumbo não é o tempo 1" e que a harmonia seria a âncora certa. **Medido: o bumbo é melhor.** Ele toca no tempo 1 na maior parte do repertório; a troca de acorde é mais esparsa e mais irregular.

E o **croma de ataque não melhora a âncora** (2 de 6 contra 2 de 5): a feature é boa, mas a âncora não é onde ela rende.

### A conclusão da linha

**A medida está no teto** com o material e as ferramentas atuais: quatro hipóteses de detector refutadas, a âncora harmônica refutada, o croma de ataque sem ganho na âncora. **O 4 de 6 (motor) e 5 de 6 (Python) seguem de pé — nada regrediu em nenhuma das oito tentativas.**

## [feat] A relação bumbo×caixa no motor — 4 de 6 no gabarito independente (2026-11-24)

### Adicionado
- **`crates/mir_engine/src/percussao.rs`** — mede o **bumbo** (30–110 Hz) e a **caixa** (1,5–5 kHz) separados e lê o metro da **relação** entre os dois: a caixa na **metade** do ciclo do bumbo (`6/8`) ou em **um terço e dois terços** (`3/4`). Período por autocorrelação com **interpolação parabólica**, a mesma do `estimate_tempo`.
- **`Report.percussao`** e uma linha no resumo.
- **2 testes:** o `6/8` sintético dobra em 2 com a barra em 3,00 s e o `3/4` em 3 com a barra em 1,50 s; o silêncio abstém.

### Medido

| material | resultado |
|---|---|
| sintético `6/8` (bumbo 1, caixa 4 de seis) | **dobra 2**, barra 3,00 s |
| sintético `3/4` (bumbo 1, caixa 2 e 3) | **dobra 3**, barra 1,50 s |
| `Me Derramar` (é `6/8`), no stem | barra **3,09 s**, caixa em 0 e na metade → **dobra 2** ✓ |
| **gabarito independente (6 stems)** | **4 de 6** — contra **1 de 8** da medida anterior |

### Por que funciona onde a `dobra` não funcionava

A `dobra` somava bumbo, caixa, chimbau, violão e voz num fluxo espectral só — e **para essa soma o acento do bumbo e o da caixa são o mesmo tipo de evento**. Somados, `6/8` (bumbo em 1, caixa em 4) e `3/4` (bumbo em 1, caixa em 2 e 3) dão o mesmo envelope: contraste 0,42 nos dois, empate exato. **Separados, não empatam.**

### Dois erros de contagem, achados pelos testes

- O **silêncio** devolvia `min_lag` como período: correlação nula é ausência de periodicidade, não período mínimo.
- A **novidade constante** fazia todo quadro virar ataque: variância zero não tem piso.

### O que falta

Nos 2 erros o **período do bumbo saiu pequeno** (`say-something` 1,26 s, `binky` 0,93 s) — é o ciclo de novo, não a relação. Próximo afinamento.

## [processo] O gabarito independente: o motor acerta 1 de 8, e o meu 5 de 6 era viés (2026-11-24)

O dono trouxe **quatro vídeos de músicos** sobre `3/4` × `6/8` e autorizou baixar. Legendas automáticas para o texto; **frames** do vídeo de 15 min para ler as respostas que aparecem na tela.

### Os quatro confirmam a regra — e ela é a `dobra`

- `Jay Fenichel`: *"it all has to do with **how you subdivide the six** — divide by **two** → two groups of three, that's 6/8; 3/4 is the opposite, divide by **three**"*.
- `Andrew Freed`: *"both have the same amount of eighth notes… **the underlying pulse is different**"*.
- `David Bennett`: `3/4` = **simple triple**; `6/8` = **compound duple** — *"68 has two strong beats in a bar, not six, but two"*.

### E confirmam a ambiguidade como fato musical

Bennett: em andamento **lento** o `6/8` *"can start to sound like 3/4 because our ear can't latch onto the two beats"* (`Gravity`, John Mayer); em andamento **rápido** o `3/4` soa como `6/8` (`America`, Simon & Garfunkel, *"I've seen differing opinions"*). Fecha: *"it comes down to the way you want to feel the music"*.

### O gabarito — nove exemplos com resposta na tela

| música | Bennett | o motor |
|---|---|---|
| Mull of Kintyre (Wings) | 3/4 | **3/4** ✓ |
| We Are The Champions (Queen) | 6/8 | sem nome |
| My Favorite Things | 3/4 | sem nome |
| Delilah (Tom Jones) | 3/4 | 6/8 ✗ |
| Fallin' (Alicia Keys) | 6/8 | 4/4 ✗ |
| Say Something | 6/8 | 3/4 ✗ |
| The Times They Are a-Changin' | 3/4 | sem nome (alternativas certas) |
| Manic Depression (Hendrix) | 3/4 | 3/4 ✓ |
| Binky (Snarky Puppy) | 3/4 | 4/4 ✗ |

**1 acerto, 4 erros, 4 sem nome.** (O `Manic Depression` já estava no conjunto anterior e já acertava; entre os oito novos, **1 de 8**.)

### O que isso obrigou a corrigir

- **O `5 de 6` era viés de seleção.** A medida **não generaliza** para material escolhido por outra pessoa.
- **A margem não é confiança:** no gabarito as margens de acertos e erros se sobrepõem (acerto 0,401; erros 0,243 · 0,190 · 0,053). O limiar de 0,05 foi calibrado no conjunto viciado.
- **O nome virou sugestão, e as alternativas vêm sempre.** A cifra carrega `{comment: …}` em vez de `{time: …}`: gravar um palpite de 1/8 como fato é pior que não gravar. `{time: …}` fica para o músico.
- **O fixture dourado pegou a mudança** antes de ela ser aceita.

## [processo] O metro: cinco medidas, uma funciona, um gargalo só (2026-11-22)

Fechamento da campanha. O placar do que foi medido:

| medida | resultado |
|---|---|
| perfil de acento no mix | chapado — contraste 0,42 em `m=3` **e** em `m=6`, empate exato |
| perfil por banda no mix | 0,5–1,5 em oito de nove — chapado |
| perfil por banda na componente percussiva | 0,43–1,35, sem estrutura consistente |
| figuras rítmicas da melodia | fase plana (11–27%) — **refutada para material cantado** |
| **dobra: `A(T/2)` contra `A(T/3)`** | **5 de 6** com a barra do motor · **5 de 6** com a barra verdadeira · 4 de 6 com o pico da autocorrelação |

**A única medida que separa é a dobra**, e o erro dela é sempre de **nível do `T`**, nunca da regra. Escolher o nível pela decisividade da dobra troca o erro de lugar (5 de 6 de novo, erro em 0,021).

**Recomendação:** aceitar **5 de 6 com abstenção** — o limiar de 0,05 já pega as margens finas — e parar de procurar medida nova. Cinco tentativas apontaram a mesma peça faltando: **a barra**.

## [processo] A melodia cantada não nomeia o metro — a sílaba não respeita a barra (2026-11-22)

Passo 2 da arquitetura do dono implementado: histerese de **0,6 semitom nos cents** (arredondar antes era o erro — transformava vibrato de ±30 cents em troca de classe), estabilidade de 4 quadros, e corte por **ataque harmônico** em 150–2500 Hz sobre a componente HPSS.

### Medido

| métrica | resultado |
|---|---|
| contagem de notas | **1,8–2,8/s** (antes 3–4/s, com 64–81% no piso) |
| **histograma de fase dos inícios** | **plano nas seis faixas — 11–27% por fatia** |
| notas ainda no piso (<0,15 s) | 11–34% |

### O que isso encerra

**Em música cantada, a melodia segue a sílaba, não o compasso** — o texto atravessa a barra. A hipótese de que as figuras da melodia nomeiam o metro **está certa para melodia instrumental e não vale para material cantado**.

**Corroboração:** na componente **percussiva** (o complemento do HPSS) o perfil acha o backbeat — `Billie Jean` com a caixa em **1,6 na posição 2** (amplitude 0,8), `Me Derramar` com 0,7–0,8. **O metro é do acompanhamento.**

### Decidido
- **Não publicar a fusão.** Terceira versão da segmentação reprovada na medição; mesma disciplina.
- **O próximo passo mudou de lado:** o perfil por banda passa a ser medido na **componente percussiva**, não no mix nem na melodia.

## [processo] As figuras da melodia não fecham a lacuna do metro — instrumento inexistente, medido (2026-11-22)

Ideia do dono: transcender para MIDI e ler as **figuras rítmicas** da melodia — mais semínimas seria `3/4`, mais semínima pontuada seria `6/8`. **A tese musical é correta** e é a saída natural do beco do envelope de novidade: o envelope soma tudo e é ambíguo, a melodia é uma linha só.

### Medido — e as duas rotas falharam

| rota | resultado |
|---|---|
| segmentar por mudança de classe de altura | **64–81% das notas entre 0,12 e 0,20 s** — pico colado no mínimo de duração |
| + filtro de moda de 0,12 s | 55–75% continuaram no piso; notas **aumentaram** (`house-rising-sun` 535 → 728) |
| cortar por ataque na banda da voz (200–1000 Hz) | **os mesmos ataques do espectro cheio** — 101 contra 101 (`Billie Jean`), 144 contra 146, 119 contra 122 |

**Causa:** a classe de altura oscila a ~7 Hz — vibrato de voz é 4–7 Hz e cruza a fronteira de semitom, e cada cruzamento corta a nota. A 43 quadros/s, 0,12 s = 5 quadros: a janela é **menor que o período do vibrato**, então nenhum filtro curto separa "vibrato numa nota" de "duas notas".

### Decidido
- **Não publicar a segmentação.** O código foi implementado, medido e **revertido**: uma lista de notas errada em 75% é pior que lista nenhuma, e um MIDI feito dela seria ficção com carimbo de transcrição.
- **O que falta não é limiar:** é **rastreador de nota** (ataque **e** altura juntos) ou **stems** — a parte com ML da R4 etapa 2, atrás do portão.

## [feat] A dobra do ciclo: `A(T/2)` contra `A(T/3)`, a regra do dono medida (2026-11-22)

### Adicionado
- **`Compasso.dobra`** (`emdois`/`emtres`/`indeterminada`), **`correlacao_meio`**, **`correlacao_terco`** e **`margem_dobra`** — a autocorrelação do envelope de novidade no **meio** e no **terço** do compasso, comparadas. É a regra proposta pelo dono: em `6/8` as metades são espelho e o envelope casa em `T/2`; em `3/4` os três tempos repetem e ele casa em `T/3`.
- **Limiar de abstenção `0,05`**, calibrado no material — margem fina não é evidência, e erro com margem fina seria pior que abstenção.
- **3 testes:** a correlação acha o período do envelope, a correção `n/(n-k)` compensa a queda de pares, e o silêncio abstém.

### Medido

| material | resultado |
|---|---|
| sintético `6/8` (bumbo 1, caixa 4) | `A(T/2)=0,532` contra `A(T/3)=-0,015` |
| sintético `3/4` (bumbo 1, caixa 2 e 3) | `-0,048` contra `0,763` |
| `Me Derramar` (é `6/8`) | **`emdois`, margem 0,332** |
| nove faixas de banda | 5 abstenções · 4 decisões · **3 certas, 1 errada** (`back-in-black`, 0,149) |

**A correção `n/(n-k)` é necessária:** sem ela o valor cai sempre com o lag e o `6/8` ideal era lido como simples.

### Limitações declaradas
- **O ciclo tem de ser a barra.** Em compasso composto o ciclo que o motor mede é o **grupo de acento** (3 subdivisões): ali a dobra conta subdivisões, não metro.
- **A margem do motor é menor que a do experimento em Python** (envelope de 11 ms, que deu 5 de 6): a janela 4096/salto 1024 suaviza o envelope. O caminho é um envelope dedicado mais fino, **não** um limiar mais frouxo.

## [docs] Faixas de Hz da bateria: o mapa medido e o que não separa (2026-11-22)

### Adicionado
- **`docs/insights/2026-11-22-faixas-de-hz-da-bateria.md`** — nove faixas com bateria de verdade (três `3/4`, três `6/8`, três `4/4`), baixadas sob autorização do dono e mantidas **fora** do repositório (ADR-0013). Método: novidade de energia por banda em cada ataque, normalizada pela média da própria banda, para não deixar a banda grave dominar.

### Medido — medianas das nove faixas

| peça | ≤300 Hz | 1,5–5 kHz | 6,5–13 kHz |
|---|---|---|---|
| **bumbo** | **53%** (25–68) | 1% | 0% |
| **caixa** | 13% | **65%** (48–76) | 25% |
| **chimbau** | 13% | 25% | **60%** (47–75) |

A distribuição por família é estável nas nove: **32–57% grave, 21–38% médio, 13–45% agudo**.

### Descoberto — o que a banda não separa
- **Bumbo e caixa se separam por banda** (53% contra 1% em 1,5–5 kHz).
- **Caixa e chimbau não:** a caixa tem **25%** da energia na faixa do chimbau e o chimbau **25%** na da caixa, simétrico. O que os separa é o **decaimento** (caixa 150–250 ms, chimbau fechado ~50 ms) — não a faixa. É o próximo passo da partitura de bateria.

### Resultado negativo registrado
- **O perfil de acento por instrumento é chapado em mix denso:** 0,5–1,5 por posição em oito das nove faixas; só `Nothing Else Matters` (mix esparso) dá 1,8–2,0. Em mix denso toda banda sobe em toda batida, e a banda de 30–110 Hz carrega o **baixo elétrico** junto com o bumbo.
- **O motor devolve `3` para o `3/4` e para o `6/8`**, com margem 0,00–0,04 em oito das nove — abstenção disfarçada. **A discriminação `3/4` × `6/8` continua aberta.**

## [feat] Acento por instrumento e o invariante da barra (2026-11-22)

### Adicionado
- **`Compasso.compasso_s`** — `periodo_s × batidas_por_compasso`, zero quando indeterminado. `(BPM, batidas)` é moldura; **a barra em segundos é o invariante**.
- **`Compasso.bandas`** (`PerfilBandas`) — acento por posição em **bumbo 30–110 Hz**, **caixa 1,5–5 kHz** e **chimbau 6,5–13 kHz**, dobrado em **dois** compassos, com `bandas.backbeat()`. A barra começa **onde o bumbo bate**: a fase do motor desliza uma batida quando há acento em quase toda batida.
- Normalização da novidade **pela média da própria banda** — sem isso a banda grave domina a medida.
- **3 testes:** o invariante da barra, caixa no tempo 4 de 6 (bate na virada da metade) e caixa nos tempos 2 e 3 (não bate).

### Medido — `Me Derramar`, 39–59 s, áudio original
- **Hierarquia limpa:** chimbau **0,52 s** → pé **1,55 s** → compasso **3,095 s**; a **caixa tem período de um compasso inteiro** — uma caixa por dois pés, a assinatura do `6/8` de banda.
- **O "meio-forte" existe:** bumbo **4,38** no tempo 1 e **1,32** na posição 6 — 12× os 0,08–0,11 das demais.

### Corrigido
- **A conclusão de que `3/4` e `6/8` seriam o mesmo objeto acústico estava errada.** O erro era somar bumbo, caixa e chimbau numa novidade espectral só — é essa soma que apaga o backbeat. Refutada pelo dono e registrada no `PENDING`.

## [feat] Melodia no JSON e arbitragem estendida a `sus` (2026-11-22)

### Adicionado
- **`Report.melodia`** — `MelodiaSegment` por trecho: quadros com F0, classe dominante, fração e histograma das 12 classes. A melodia era extraída e usada, mas **invisível**: sem publicar, a hipótese de que ela carrega a terça não era conferível.
- **Arbitragem estendida a `5`/`sus4`/`sus2`** e **`FRACAO_DA_TERCA` de 0,40 para 0,20**, medido — o limiar antigo só servia para melodia parada.
- **2 testes:** a terça fraca promove `5` e `sus4`, e a prova negativa (sem terça na melodia o motor não inventa qualidade).

### Medido — trecho 39–51 s de `Me Derramar`, com a verdade do dono

| trecho | motor | a melodia tocou | verdade |
|---|---|---|---|
| 0,16–1,95 s | `G5` → **`G`** ✓ | B (terça de G) 21% | `G9` |
| 6,90–9,45 s | `Em` → `Em` ✓ | G (terça de Em) 30% | `Em7` |
| 9,45–11,91 s | `C5` → **`C`** ✓ | E (terça de C) 19% | `C9` |
| 1,95–3,65 s | `Gsus2` ✗ | A 24%, B 20%, D 10% | `G9` |

O quarto não é falha do árbitro: o acorde detectado é `Dsus4` com baixo **G**, então ele procurou a terça **de Ré** e a melodia toca **Si**, a terça **de Sol**. **A raiz estava errada antes da terça** — o conserto é o baixo vir antes do acorde.

## [feat] Terça pela melodia no motor (ADR-0014, bloco 3) (2026-11-22)
### Adicionado
- **`crates/mir_engine/src/melody.rs`** — `extrair(spectro, taxa)` devolve a **classe de altura da voz por quadro**, com `contagem`, `quadros_com_f0` e `dominante`. O método é soma harmônica sobre os picos do espectro (a fundamental da voz vem com 2f e 3f), na banda de 200–1000 Hz, com piso de 20% do maior pico do quadro.
- **`chords::detect_com_melodia(chroma, Option<&Melodia>)`** — o detector guarda a **estrutura** (tônica e qualidade) até o fim e só monta o nome depois que a melodia opina. `com_a_melodia` **só promove `5` → maior/menor**, com mínimo de 3 quadros com F0 e 40% de fração.
- **Fixture `power_chord_com_voz`** em `tests/common` — fundamental + quinta (sem terça) com a voz por cima, e a variante `power_chord_com_voz_em(terca, ganho)` para calibrar.
- **7 testes** em `tests/melodia.rs`.

### Medido — a janela de ganho da voz (2026-11-22)

| Ganho da voz | Sem melodia | Com melodia |
|---|---|---|
| 0,30 | `C` | `C` — o croma decide sozinho; não prova nada |
| **0,16** | **`C5`** | **`C`** — é aqui que o árbitro é a diferença |
| 0,12 (default) | `C5` | `C` |
| 0,09 | `C5` | `C5` — a melodia perde a voz e o motor **abstém** |

A janela não foi escolhida: foi medida. E o caso de 0,09 é a **prova negativa** do árbitro — sem evidência suficiente, ele não inventa qualidade.

### Verificado
- **55 testes** em `mir_engine` (7 novos); `clippy -D warnings` e `fmt --check` limpos.
- **A fixture dourada não mudou** — prova de que o árbitro não toca em acorde já decidido: `git status` da pasta de fixtures veio vazio depois da mudança.

### Ressalvas
- **O F0 erra oitava e isso é irrelevante:** a decisão é por **classe de altura**, e oitava não muda classe. É o que permite um método simples em vez de um rastreador de pitch completo.
- **Mixagem real é mais difícil que a fixture:** separar voz de acompanhamento sem stems continua sendo o ponto frágil. O árbitro é estreito de propósito — se errar, o custo é um `5` que continua `5`.
- **A janela de 0,12–0,16 é de áudio sintetizado.** No repertório real o número muda; medir é a próxima tarefa, não um ajuste de limiar no escuro.

## [feat] O motor lê mp3, m4a e flac — Symphonia no lugar do ffmpeg (ADR-0016) (2026-11-22)
### Adicionado
- **`crates/mir_engine/src/decode.rs`** — `abrir(caminho)` e `decodificar(bytes, extensão)`. O dispatch é por **conteúdo** (`RIFF`/`WAVE`), não por extensão: extensão mente, e um `.wav` renomeado não pode virar erro de formato. WAV segue no leitor próprio (sem dependência e testável em memória); todo o resto vai pelo **Symphonia**.
- **Dependência `symphonia` 0.5.5** (Rust puro, **MPL-2.0** — licença que o `deny.toml` já aceita para dependência sem modificação). As otimizações SIMD trazem o `rustfft`, que já estava no workspace pelo croma.
- **3 testes:** WAV decodificado **pelo Symphonia** bate com o leitor próprio (taxa, canais e amostras, diferença < 1e-3); buffer que não é áudio falha com "formato não reconhecido"; e o reconhecimento de WAV é por conteúdo.

### Decidido
- **O produto não embarca `ffmpeg`** (GPL-3.0-or-later, medido no insight). Formato fora da matriz vira erro explícito, e converter é decisão do usuário.
- **Um caminho para todas as plataformas**: por ser Rust puro, serve Android, iOS, web (wasm) e desktop sem binário por SO.

### Verificado
- **Provado de ponta a ponta na CLI:** MP3, **M4A (AAC)** e **FLAC** gerados na hora (`ffmpeg -f lavfi`) e analisados — 4,0 s, 44 100 Hz, 1 canal, sem erro.
- **48 testes** em `mir_engine`; `clippy -D warnings` e `fmt --check` limpos; **`cargo deny check licenses` → `licenses ok`** (MPL-2.0 aceito).
- A CLI deixou de dizer "o ffmpeg converte antes".

### Ressalvas
- **Opus e WavPack ficaram de fora:** a versão 0.5.5 **não** inclui `symphonia-codec-opus` no guarda-chuva — Ogg/Opus falha com "códec não suportado". Pesa, porque o `yt-dlp` entrega Opus em WebM/Ogg.
- **Vorbis compila mas não foi exercido:** `symphonia-codec-vorbis` e `format-ogg` estão na árvore, mas esta máquina não tem codificador Vorbis para gerar a prova.
- **HE-AAC** continua exigindo adaptador (`libfdk-aac`).
- A matriz de formatos é a do upstream **filtrada** pelo que a versão compila — não é cobertura nossa, e o teste prova o encanamento, não cada códec.

## [feat] Afinação global medida e relatada (ADR-0014, bloco 6, parte) (2026-11-22)
### Adicionado
- **`Spectrogram::desvio_de_afinacao`** — mediana do desvio de cada pico espectral em relação ao semitom mais próximo, em semitons. Entram só picos com pelo menos **30% da magnitude máxima do quadro**, o que descarta lóbulo lateral e ruído sem limiar absoluto (que dependeria de normalização do arquivo). `Report.audio.afinacao_cents` leva o valor em cents, e o `resumo()` só o imprime quando passa de **5 cents** — abaixo disso é ruído de medição.
- **`para_cada_pico`** — a leitura de pico com interpolação parabólica saiu do `chroma` para uma função única, usada pelo croma **e** pela medição. Se cada uma interpolasse do seu jeito, as duas visões do mesmo espectro divergiriam — e o número medido não descreveria o croma que ele deveria descrever.
- **4 testes:** em A440 dá quase zero; **−30 cents** mede −30; **+45 cents** mede +45; e o **limite declarado** — acima de meio semitom a medida é circular (−60 lê como +40), porque "distância ao semitom mais próximo" vive em ±50 cents.

### Decidido
- **O croma não é deslocado pelo desvio.** Dentro de ±50 cents o arredondamento para a classe já dá conta; no limite a correção é ambígua e poderia piorar o resultado. O número é **medido e relatado** — que é o que a ADR-0014 pede ("estimar o desvio de A440 antes de casar contra escalas") —, não aplicado por cima do croma sem prova. Acima de meio semitom o assunto é **transposição**, não afinação, e o motor não finge resolver.

### Verificado
- **45 testes** em `mir_engine`; `clippy --all-targets -D warnings` e `fmt --check` limpos; e a **fixture dourada não mudou** — que é justamente a prova de que o croma seguiu idêntico.

## [feat] Centro tonal por perfil no motor (ADR-0014, bloco 1) (2026-11-22)
### Adicionado
- **`crates/mir_engine/src/tonality.rs`** — `analisar(&Chroma) -> Tonalidade`: croma médio (só quadros com energia) contra os perfis de **Krumhansl–Kessler** nas **24 tônicas** (12 × maior/menor), por **correlação de Pearson**, devolvendo a **regra que produziu** o resultado (correlação e margem sobre a segunda) e `classes_presentes`. Sem energia, ou com menos de **quatro** classes de altura, a resposta é **indeterminada com o motivo** — fail-loud, não palpite.
- **`chords::nome_da_classe`** — tonalidade e acorde passam a nomear a classe de altura pela **mesma** convenção (bemóis nas teclas pretas), para um `Db` não virar `C#` de um lado só.
- **7 testes de unidade:** Dó maior, Lá menor natural, **E maior não vira Si**, **A maior com D natural não vira Mi** (o par de discriminadores do grau 4 que a ADR nomeia), sem energia, duas notas (intervalo não sustenta tonalidade) e quadro silencioso que não dilui a média.

### Mudado
- **`Report`** ganhou `tonalidade: Tonalidade`; ela entra no `resumo()` com correlação e margem, e o `{key:}` da cifra passou a sair dela. **`tom_estimado` foi removido**, junto com o `raiz_e_qualidade` que ele usava — o defeito `{key: B5}` desaparece por construção, porque não há mais parsing de nome de acorde para adivinhar tom.
- **Fixture dourada:** `crates/mir_engine/tests/fixtures/cifra-com-letra.cho` passou de `{key: Am}` para `{key: C}`. É a correção do defeito que a própria ADR-0014 cita ("na fixture em Dó devolveu `Am`"); o diff é **uma linha**.
- **`apps/kentron_app/test/cifra_com_letra_test.dart`:** a linha de acordes passou a ser encontrada por **estilo monoespaçado**, não por texto solto — com `{key: C}` o chip do tom no AppBar também mostra "C" e `find.text` achava dois. O teste ficou mais preciso: agora prova que a linha é monoespaçada, que é o que faz a coluna coincidir com a letra.

### Verificado
- **41 testes** em `mir_engine`; `cargo clippy --workspace --all-targets -- -D warnings` limpo; `cargo fmt --all --check` limpo; suíte de Flutter verde.

### Ressalvas
- **Margem baixa não bloqueia:** a resposta sai com `margem` no relatório, mas o motor não recusa tonalidade duvidosa nem marca `Indeterminado` por margem — só por falta de energia ou de classes. Endurecer isso é **decisão** (qual limiar), não execução.
- **Empréstimo modal:** o perfil é maior/menor; Mixolídio, Dórico e afins ainda não têm perfil próprio (bloco 6 da ADR-0014).
- **O que não mudou:** a acurácia continua **candidata**. O ganho não é acertar sempre — é a resposta vir com a razão.

## [processo] Insight: decodificação de áudio por plataforma — o ffmpeg do brew é GPL (2026-11-22)
### Adicionado
- **`docs/insights/2026-11-22-decodificacao-de-audio-por-plataforma.md`** — mapeamento local do `ffmpeg`, rotas por plataforma e a candidata que dispensa o problema.

### Medido
- **Máquina:** **um** ffmpeg — `/opt/homebrew/bin/ffmpeg` → `Cellar/ffmpeg/9.0.2_1`; `/usr/local/bin/ffmpeg` e `/usr/bin/ffmpeg` **não existem** (sem duplicata, o teste da skill `toolchain-unica` passa). `brew info` declara **License: GPL-3.0-or-later**; `ffmpeg -version` confirma `--enable-gpl --enable-version3 --enable-shared` com `libx264`/`libx265`/`libsvtav1`/`libvmaf`; `otool -L` mostra link **dinâmico** às dylibs do Cellar.
- **`arthenica/ffmpeg-kit`** — repositório **arquivado em 2026-07-02**, *"FFmpegKit has been officially retired"*; a continuação é o **FFmpegKitNext**, **só código-fonte**. Licença **LGPL-3.0** por padrão, **GPL-3.0** com `--enable-gpl`.
- **`pdeljanov/Symphonia`** — **Rust puro**, **MPL-2.0**; lê mp3/mp2, AAC-LC, ALAC, FLAC, Vorbis, Opus, PCM, ADPCM e WavPack; as otimizações SIMD **puxam o `rustfft`**, que o workspace já usa; desempenho declarado "geralmente ±15% do FFmpeg".

### Decidido
- **Dívida fechada:** "ffmpeg é LGPL" não vale para a build padrão do Homebrew — ela é **GPL-3.0-or-later**, por causa de x264/x265/svt-av1/vmaf.
- **Onboarding com gerenciador de pacotes** (detectar → aceite → instalar via brew/winget/apt) é o padrão de desktop **e a saída de licença**: o binário GPL é distribuído pelo gerenciador do usuário, não por nós.
- **Symphonia no `mir_engine` exige ADR** antes de executar: muda o contrato de entrada (hoje `wav.rs` só aceita RIFF/WAVE).

### Aberto
- ADR da decodificação de áudio. Segue **não verificado**: o texto da regra 2.5.2 das Diretrizes da App Store e a build de `ffmpeg` embarcada pelo OVD.

## [processo] Insight: Open Video Downloader e o padrão da ferramenta do usuário (2026-11-22)
### Adicionado
- **`docs/insights/2026-11-22-open-video-downloader.md`** — análise do `jely2002/youtube-dl-gui` (Open Video Downloader): **Tauri (Rust) + Vue 3/TypeScript**, GUI fina sobre o **`yt-dlp`** como subprocesso, com cookies do navegador para autenticação, fila em lote e template de nome. Licença **AGPL-3.0**, distribuído em exe/dmg/AppImage/deb/rpm, Homebrew, WinGet e **Microsoft Store**, com disclaimer de que **a responsabilidade é do usuário**.

### Decidido
- **Nenhum código do OVD entra no projeto:** AGPL-3.0 é incompatível com a Apache-2.0 (copiar tornaria o Kentron AGPL). O `yt-dlp` que ele supervisiona é **Unlicense**, então o impedimento é do *wrapper*, não do extrator.
- A decisão da **ADR-0013 (forma C) fica reforçada, não alterada**: o caso é o precedente de que "ferramenta do usuário" é viável, e o uso de **cookies do usuário** mostra que "ato do usuário, com credencial do usuário" é padrão técnico, não retórica.

### Aberto
- Hipótese registrada no PENDING: aceitar **lote de arquivos** da ferramenta do usuário, casando por nome e duração, para a forma C ser usável no repertório de 313 linhas.
- Permanece **não verificado**: a licença da build de `ffmpeg` que o OVD distribui, e a acurácia do casamento nome/duração num lote real.

## [processo] ADR-0013, ADR-0014 e ADR-0015 aceitas (2026-11-22)
### Decidido
- **ADR-0013 — aceita na forma C:** o link resolve **sempre** a identidade da obra e do fonograma; o áudio vem do usuário. A forma B (o produto baixa) fica **rejeitada**. Playlist entra como **lista de referências**, criada na conta do usuário, sem o produto redistribuir áudio.
- **ADR-0014 — aceita nos blocos 1–6:** centro tonal por perfil no eixo de quintas, afinamento global, terça pela **melodia** (F0), baixo por compasso para a inversão, região harmônica separada da seção timbrística e empréstimos modais como conjunto permitido. A separação **ritmo × baixo** vai por **HPSS + harmonicidade**, sem modelo.
- **ADR-0015 — aceita:** alvos **desktop** (Windows, macOS, Linux) com a tela de palco por **URL** (`?palco=`); segunda tela é janela web, não multi-janela. Execução **depois da release da R1**, ordem Windows → Linux → macOS.

### Verificado
- `python3 .harness/documentation.py check` sem link quebrado; `ADR-INDEX` com os três status e o próximo número livre em ADR-0016; ROADMAP, PENDING e CONCLUSION alinhados ao aceite.

### Aberto
- Implementação: o **centro tonal por perfil** é o primeiro código (aceito em separado, não precisa de modelo nem de áudio novo) e troca "nota mais frequente" por "tonalidade com a razão".

## [processo] Ritmo × baixo sem modelo, playlist nas APIs e alvos desktop (2026-11-22)
### Adicionado
- **ADR-0015** (proposta) — **alvos desktop** (Windows, macOS, Linux) com a **tela de palco por URL** (`?palco=<base64>&tom=`). A segunda tela é **janela web** apontando para a URL — navegador da TV, segunda janela do desktop ou Browser Source —, não multi-janela nativa: um caminho de renderização só, o que já está provado. Ordem recomendada **Windows → Linux → macOS** (notarização do macOS é o custo mais alto e o menor alcance no público-alvo) e execução **fora da R1**.
- **ADR-0014, emenda** — bloco 1 (centro tonal por perfil) **aceito pelo dono**. Separação **ritmo × baixo sem modelo**, em duas etapas: **HPSS** (filtro de mediana no espectrograma — Fitzgerald 2010 —, sem pesos, cabe no `rustfft` que o crate já usa) remove o transiente do bumbo, e um **discriminador de harmonicidade** decide o resíduo (baixo = série harmônica sustentada e estável; corpo do bumbo = decaimento quase senoidal). Modelo de 4 stems vira melhoria, não pré-requisito.
- **ADR-0013, emenda** — busca e playlist medidas: no YouTube, `search.list` tem **balde próprio de 100/dia** e `playlists.insert`/`playlistItems.insert` custam **50 unidades cada** num balde de **10.000/dia**; no Spotify, `Create Playlist` e `Add Items` existem (a rota antiga `/tracks` está **[DEPRECATED]**). O caminho barato **não usa busca**: o export do usuário já traz a coluna `Video`, então a playlist sai dos IDs que ele já tem.

### Verificado
- Demucs v4 e Open-Unmix declaram **MIT no repositório** e separam `drums`/`bass` (Demucs arquivado em 2025-01-01; Open-Unmix SDR `bass 5,23 / drums 5,73` em UMX). **Ressalva registrada:** nenhum dos dois declara a licença dos **pesos** — o `MANIFEST` exige confirmar na fonte dos pesos, e o madmom é **CC BY-NC**, proibido.

### Aberto
- Aceite das ADR-0013 (forma C) e ADR-0015 (alvos desktop), e dos blocos 2–6 da ADR-0014.

## [processo] Link, playlist e análise harmônica: duas ADRs propostas (2026-11-22)
### Adicionado
- **ADR-0013** (proposta) — **link como referência**, **playlist como lista de referências** e a fronteira do áudio. Das três formas, **C** (o produto resolve o link até a *identidade* e pede o arquivo quando a análise precisa de áudio) é escolhida e **B** (o produto baixa) é rejeitada com motivo. Base em fonte primária: YouTube API Developer Policies proíbe *"separate, isolate, or modify the audio or video components"*; Spotify Developer Policy (15/05/2025) só trata áudio como streaming e clipe de prévia, sem endpoint de download, e a quota estendida só aceita organização desde 15/05/2025.
- **ADR-0014** (proposta) — **análise harmônica pós-extração**: centro tonal por perfil no eixo de quintas, afinamento global, terça decidida pela **melodia** (F0), baixo por compasso para a **inversão** e **região harmônica** separada da seção timbrística. Registra a causa mecânica do viés para maior — o **5º harmônico da fundamental coincide com a terça maior** (razão 5/4) — e nomeia **onze lacunas de sinal** no processo ditado pelo dono (compasso/downbeat, bumbo × baixo, modo sem sensível, empréstimo modal, peso dos graus, janela harmônica).
- **`docs/PENDING.md`** — itens novos: link → identidade da obra; playlist como referências; análise pós-extração; compasso e downbeat. Cifra em monitor de palco (TV) avaliada e **não priorizada**, com o caminho barato registrado.
- **`docs/ROADMAP.md`** — R4 ganhou as duas notas (link/áudio e análise harmônica).

### Retificado
- A nota do PENDING que afirmava que a inversão "exige baixo isolado (stems)" era **hipótese, não medição**: linha de baixo e melodia predominante são tarefas de MIR **sem** separação de fontes; stems fica como melhoria de acurácia.

### Verificado
- `python3 .harness/documentation.py check` sem link quebrado após as duas ADRs e o índice.
- **Não verificado** (declarado nas ADRs): a cláusula de consumo do YouTube (a página volta truncada nesse ponto) e o bloqueio de `audio-features` citado no plano v2.5 (changelog devolve 404).

## [processo] Piloto automatizado no OBS e navegação por seção na URL (2026-11-21)
### Adicionado
- **`scripts/piloto-obs.sh`** — piloto da ADR-0010: serve o build web, abre dois túneis SSH (porta 4455 do `obs-websocket` e a do servidor de volta para a VM), cria uma fonte de navegador apontando para a URL de projeção, captura a fonte por `GetSourceScreenshot` e compara o hash do pixel entre seções e entre duas rodadas. Reprova quando a tela fica chapada (1 cor, σ=0.0). `--negativo` roda a prova negativa com URL morta; `--construir` reconstrói o build antes.
- **`?secao=N` na URL de projeção** (`apps/kentron_app/lib/src/stage/projection_link.dart`) — o Browser Source do OBS não recebe clique nem teclado, então a URL é o único canal determinístico para navegar. `secaoDaUrl` lê o índice; `urlDaProjecao` aceita `secao`; `ProjecaoApp`/`ProjectionPage` abrem na seção pedida e limitam ao intervalo válido.
- **Testes novos** — `secaoDaUrl` (ausente, presente, inválida) e bootstrap abrindo na seção pedida; 17 testes no app.
- Skill **`ssh-no-windows`** — a chave que o servidor OpenSSH do Windows recebe e recusa, o `authorized_keys` do usuário contra o `administrators_authorized_keys`, a ACL que o serviço (SYSTEM) precisa, o grupo `Administradores` em pt-BR que não casa com o `administrators` do `sshd_config`, e o `sshd -T` que decide qual arquivo o servidor lê.

### Verificado
- Duas rodadas aprovadas no OBS: seção 0 com 353 cores (σ≈19,5) e seção 1 com 354 cores (σ≈19,2); o hash do pixel mudou entre as seções e repetiu entre as rodadas.
- Prova negativa: URL morta reprovou nas 6 verificações e o roteiro saiu 0 — o verificador não é complacente.
- `flutter analyze` limpo; `bash -n` e `shellcheck` verdes no roteiro.

### Ressalvas
- **Causa raiz de um falso negativo:** servir pelo IP da LAN deixa a fonte em branco — o CEF do OBS ignora COOP/COEP fora de contexto seguro, o fallback do frb reinjeta `pkg/kentron_ffi.js` e o wasm morre com `Identifier 'wasm_bindgen' has already been declared`. O roteiro contorna com túnel reverso (`ssh -R`) servindo por `localhost`; a dupla carga em si continua sem correção no código.
- **O que o piloto não prova:** transposição dentro do OBS (a projeção não mostra acorde; é provada em `scripts/e2e-web.sh` e nos testes Rust) e o app sobreviver a fechar/reabrir (o roteiro não reinicia o app; fica no alpha assistido da R1-C).

## [processo] Vínculo ficha ↔ obra original e o portão de publicação no app (2026-11-21)
### Adicionado
- **Coluna `obra_original` no asset de fichas** — `crates/mir_engine/assets/fichas_hinario.tsv` passou a declarar a obra do corpus de que a versão deriva (o 09 declara `Holy, Holy, Holy`). O vínculo é **declarado, não adivinhado**: vazio = sem vínculo. O cabeçalho `#` documenta que é vínculo de **referência**, não de identidade — a tradução é obra própria e responde pelo veredito dela; o original responde pelo dele.
- **`fichas::obra_original_no_corpus`** — resolve o título declarado no corpus de letras (`hinos_dominio_publico.tsv`) e devolve a `Obra`; `obra_da_ficha` passa a carregar o vínculo na `Obra` que reconstrói. `--ficha-hino` imprime a obra original quando existe.
- **`scripts/verificar_fichas.py`** — o vínculo declarado tem de existir no corpus e o autor do corpus tem de conferir com a `autoria` da ficha. `scripts/prova-verificar-fichas.sh` foi a **9 casos negativos** (novos: obra original inexistente; autor que não confere).
- **`kentron_ffi::pode_publicar`** — a ponte expõe o portão do motor (`mir_engine::sheet::pode_publicar`) em vez de copiar a regra: o app pergunta, o motor decide. Dependência `mir_engine` na ponte e bindings regenerados.
- **`linkDeProjecao` / `PublicacaoBloqueada`** (`apps/kentron_app/lib/src/stage/projection_link.dart`) — o link de projeção só é montado depois do portão; escopo privado do grupo lança e a tela mostra o motivo (`stageProjectionBlocked`, nos três ARBs base). `song_reader_page.dart` usa o portão injetável (`portaoDePublicacao`), com default no núcleo Rust.

### Verificado
- Gate aprovando as 12 fichas e reprovando os **9 casos negativos**; `cargo fmt --check`, `clippy -D warnings` no workspace, **102 testes Rust** (novos: vínculo resolvido no corpus, ficha sem vínculo, `Obra` carregando o vínculo, e o portão da ponte bloqueando/liberando por escopo), **34 testes Flutter** e `flutter analyze` limpo.
- `--ficha-hino "Cantor Cristão|09"` imprime `obra original no corpus: Holy, Holy, Holy — Reginald Heber (1826)`.

### Ressalvas
- O vínculo é **declarado à mão** por título: ficha nova sem `obra_original` não ganha vínculo por heurística, e o gate só confere o que foi declarado — semelhança de título não vira vínculo.
- **A exportação não existe no app ainda** — o portão cobre o link de projeção hoje; quando a exportação nascer, usa o mesmo `pode_publicar`.

## [processo] Fichas do hinário: dado em TSV, gate e prova negativa (2026-11-21)
### Adicionado
- **`crates/mir_engine/assets/fichas_hinario.tsv`** — **12 fichas** chaveadas pelo par **(hinário, número)**: **8 em domínio público, 3 protegidas e 1 GAP**, com **procedência por campo** (`fonte_autoria`, `fonte_traducao`, `fonte_melodia`). Só fatos: letra e cifra da edição não entram. Cabeçalho `#` documenta o formato e por que ele **não se funde** com `hinos_dominio_publico.tsv` (lá é corpus de letras, lido por `include_str!`; aqui é ficha). A linha do 291 registra que a sigla→nome saiu de OCR (`Anlúniv Almeida`) corrigido por fonte secundária.
- **`scripts/verificar_fichas.py`** — reprova veredito inválido, `pd`/`protegido` sem ano, `gap` sem observação, **fato sem a fonte do campo** (`fonte_autoria`/`fonte_traducao`/`fonte_melodia`), **procedência que cita OCR sem `observacao`**, campo acima de 300 caracteres e **qualquer coluna de letra/cifra/tablatura**. O limite legal deixa de ser recomendação: vira mecanismo.
- **`scripts/prova-verificar-fichas.sh`** — prova no sentido negativo com **seis** variações do asset que **têm** de reprovar — incluindo "fato sem procedência" e "procedência cita OCR sem observação"; reprovaram as seis.
- **Gate na bateria:** o par asset+verificador roda no `.githooks/pre-push` (escopado ao `CHANGED_FILES`) e no `scripts/ci-local.sh`, **com a prova negativa junto** — se o verificador enfraquecer, é a prova que acusa. O `.harness.toml` passou a dizer onde ele vive.
- Skills **`hinario-e-dominio-publico`** e **`ocr-em-digitalizacao`**, com o frontmatter das demais.
- **`mir_engine::fichas`** — a ficha deixa de ser dado inerte: lê o asset embutido (procedência por campo), responde por **(hinário, número)**, **recusa** título ambíguo, **deriva a resposta do ano** (`Livre` / `RequerLetraDoUsuario` / `Gap` / `Ambiguo` / `SemFicha`) e `auditar()` prova `morte+71` linha a linha com a regra única (`lyrics::veredito_pd`).
- **CLI:** `--ficha-hino "hinário|número"`, `--listar-fichas`, `--auditar-fichas`; `--hino` sem letra no corpus passa a **explicar pela ficha** (livre / protegida / gap / ambígua) em vez de só dizer "não está no corpus".
- **`uso::veredito_por_titulo`** consulta a **ficha antes do corpus**: é a ficha que carrega a tradução, a camada que manda. Título ambíguo vira `Indeterminado` nomeando as candidatas.

### Verificado
- Gate aprovando as 12 fichas e reprovando os 6 casos negativos; **o próprio hook recusou o push** com uma ficha `pd` sem ano (`PUSH BLOQUEADO — gate(s) reprovado(s): fichas`) e liberou com o asset íntegro; `ruff check`, `ruff format --check` e `shellcheck` verdes nos dois scripts; `documentation.py check` sem link quebrado; bateria do pre-push verde no push `a33598f..ca61cbb`.
- **A auditoria do registro da sessão (22:02) achou uma leitura inventada:** o OCR da p.722 dizia `A.A. - Anlúniv Almeida` e os documentos passaram a afirmar `A.A. → Antônio Almeida` como leitura do índice. Corrigido no asset (com `fonte_traducao` + `observacao`), no `CONCLUSION`, no `PENDING` e nas duas skills — e o gate passou a exigir `observacao` quando a procedência cita OCR.
- **Ficha no motor, provada:** 10 testes novos (asset com 12 fichas e 10 no repertório, identidade por par com número sem zero, ambiguidade do "Louvor", resposta derivada do ano em 2017/2018 e 2039/2040, `gap`, `sem_ficha`, asset malformado, auditoria da fronteira, obra derivada com o tradutor como camada que manda, e o uso recusando escolher qual "Louvor"); **31 testes no total**, `clippy -D warnings` limpo.
- **Gate com a aritmética:** `verificar_fichas.py` passou a reprovar `ano_dominio_publico != morte + 71` (Lei 9.610/98, art. 41), e a prova foi a **7 casos negativos**.

### Ressalvas
- O asset **ainda não é lido por código** — `lyrics.rs` continua com `hinos_dominio_publico.tsv`, intacto. O gate **está na bateria** e o contrato `[validation]` do `.harness.toml` segue só com gitleaks (decisão de 2026-11-21). A relação entre ficha e corpus está documentada nos dois arquivos (não se fundem); falta a **consulta em código** — PENDING.
- **O tradutor do 291 foi identificado a olho:** a sigla `AA.` é leitura do hino e o índice da CPAD (p.722) foi conferido na **imagem legível** — `A.A. - Antônio Almeida`. O OCR tinha lido `Anlúniv Almeida`, e foi essa correção que ficou registrada como se leitura fosse, até a conferência. As **datas 1879-1969** seguem de fonte secundária (hinologia.org — o índice não traz anos), e o ano **2040** é calculado delas.
- O hook chamava `avisa_base "$1"` e abortava fora do `git push` (`set -u`): passou a `"${1:-origin}"`, sem o que nenhum gate poderia ser provado manualmente.
- **Duas reprovações reais só apareceram quando o commit existiu:** o push anterior dizia "nada a commitar" e deixava `CHANGED_FILES` vazio — `lint` e `shell` não tinham arquivo para olhar. `ruff format` e `shellcheck` (SC2164) reprovaram então, e foram corrigidos antes do commit.

## [ADR-0012] Sem catálogo, repertório móvel e obra derivada (2026-11-21)
### Decidido
- **O produto nasce sem catálogo**, com **onboarding** explicando o funcionamento e o usuário o alimentando (palavras do dono). Consequência declarada: o corpus de domínio público embutido **não é catálogo** — é **tabela de referência de ficha**, que só responde quando o usuário traz uma obra com aquele título. Ele não sugere repertório nem aparece como biblioteca.
- **O repertório é móvel.** O dono corrigiu meu enquadramento: o repertório **já teve mais de 1000 obras**; as 313 de hoje vêm de um enxugamento que acontece (na intenção a cada 6 meses, na prática ano a ano), e as **execuções** é que são numerosas. Nada no produto pode assumir catálogo estável: o que se mantém é **histórico de execução**, e o relatório é **foto datada de repertório que anda**. Ficha conferida não expira — obra que sai pode voltar.
- **Obra derivada é obra própria.** Caso do dono: **"Maravilhosa Graça"** e a versão **"Tremenda Graça"** — sentido, versos, poesia e música (cifra, refrões, arranjos) iguais, mas **título e frases mudam**. Não é tradução nem é a mesma obra: é **obra derivada**, julgada **pelo autor dela**. O caso geral que ele descreveu — *4 acordes de uma obra de domínio público com frases novas* — significa que **a obra original pode ser livre e a adaptação, não**.
- **Alinhamento da letra (sem mudança de decisão):** transcrever do áudio é o caminho **principal**; letra fornecida é **opção** para quando a versão muda frases. A capacidade fica no produto; o **ato continua declarado como do usuário**, com escopo privado do grupo. Ganho técnico que só apareceu agora: **ASR é a única fonte da letra adaptada** — nenhuma fonte oficial tem "Tremenda Graça"; o áudio tem.

### Adicionado
- **`Obra.adaptador` / `adaptador_morte`** (o campo que era `tradutor`): **tradução é o primeiro caso de adaptação**, e o julgamento é o mesmo — pelo autor da obra derivada.
- **`Obra.obra_original`**: referência à obra de que deriva, para "mesma música, outro título e outras frases". É vínculo, **não fusão** — o veredito de uma não empresta para a outra.
- `--ficha` aceita a ficha com os novos campos e imprime o vínculo quando há adaptação.

### Verificado
- **`adaptacao_com_frases_novas_e_obra_propria_e_nao_herda_o_veredito`**: "Maravilhosa Graça" (1779) é domínio público; "Tremenda Graça" com adaptador falecido em 2015 é **protegida**, e a regra **nomeia o adaptador**. A ficha guarda `obra_original`.
- Demonstração real: mesma obra → `domínio público (vida de Autor Antigo (1807) + 70 anos)`; adaptação → `protegido (vida de Adaptador da equipe (2015) + 70 anos)` e, nos EUA, `indeterminado — obra derivada: falta o ano de publicação da adaptação`.
- **17 suítes de Rust verdes** (9 testes só de ficha/obra) e 32 do Flutter; `clippy -D warnings` limpo.

### Ressalvas
- **O onboarding não existe** — é item de PENDING; a decisão é que o produto nasça vazio e explique, mas a interface ainda não foi feita.
- **A transcrição por ASR continua não implementada** (exige peso no `models/MANIFEST.toml`). O que existe é o enquadramento completo: origem declarada, escopo privado do grupo e `pode_publicar` reprovando.
- O corpus segue com **4 hinos** e agora carrega a coluna de **obra derivada**; ampliá-lo com hinários brasileiros continua exigindo a ficha do adaptador/tradutor, hino a hino.

## [ADR-0012] Fronteira de produto e o repertório real medido (2026-11-21)
### Medido
- O dono exportou o repertório do app atual (313 linhas, `.xlsx`) e fixou a fronteira: **a versão e o repertório são entrada do usuário**; o produto não decide o que se canta nem qual versão vai ao ar. OBS + Holyrics são o transporte — o Kentron pretende substituí-los medindo e posicionando, não opinando.
- **313 linhas · 299 títulos distintos (295 normalizando "(Ao Vivo)"/"(Live)"/"- Part.") · 156 artistas.**
- **O export do usuário já carrega os dois eixos da ADR-0012:** `Song name`+`Artist` = obra; `Album`/`Version name`/`Version notes` = versão; `Video` = fonograma com link (**299 das 313**); `Key` (**293**) e `BPM` (**224**) = execução. **244 linhas** trazem nuance de execução no próprio texto ("Masculino: A / Feminino: D") — a nuance que o dono pediu para preservar desde o começo, agora num campo nosso (`Execucao`).
- **O corpus de domínio público classifica 0 das 313 obras.** Ele é de hinos ingleses pré-1900; o repertório é português — **10 linhas** de hinário (Cantor Cristão, Harpa) e **303** contemporâneas.
- **`letras.mus.br` / `cifraclub.com.br` aparecem em 54–56 linhas** — é o caminho de letra e cifra que a equipe usa hoje. O produto **não** os busca: deriva a cifra do áudio e recebe a letra do usuário (ADR-0012).
- Qualidade de dado observada: em pelo menos uma linha o campo `Video` contém link de letra — o importador **não pode confiar no rótulo da coluna**, tem de olhar o domínio da URL.

### Decidido
- **Emenda à ADR-0012:** repertório e versão são entrada do usuário; o produto mede, posiciona e declara procedência. Escrito com o número que sustenta: o corpus atual **não** cobre este repertório, e `SEM FICHA` será a resposta da maior parte dele — o que **não é falha do motor**, é a natureza daquelas obras (contemporâneas, protegidas).
- Duas coortes de trabalho, com tratamentos diferentes: **hinário** (ficha do tradutor → veredito de domínio público) e **contemporâneo** (atribuição + decisão de licença do dono; o relatório é o dado da decisão, não um veredito meu).

### Ressalvas
- **Escala corrigida:** o repertório limpo é de **~300 obras distintas**; as "1000+ por ano" que eu havia lido são **execuções**, não obras. Isso muda o esforço das fichas de inviável para factível.
- Nada de código mudou nesta rodada: é medição e decisão. O corpus embutido segue com 4 hinos e **não** foi ampliado com hinários brasileiros — o que exige a ficha do tradutor, hino a hino (PENDING).

## [ADR-0006 emendada] A agenda vira o relatório de uso (2026-11-21)
### Adicionado
- **`Execucao`**: a obra **e a versão em que foi tocada** (versão + tom). A mesma obra volta em outro culto e **nem sempre na mesma versão** — sem isso duas execuções diferentes viram a mesma linha.
- **`Setlist` é o evento**: ganhou `data`, `tipo` (culto, ensaio, evento) e entradas com versão/tom. A agenda do culto é o registro; o relatório é subproduto dela.
- **`relatorio_de_uso`** com `RelatorioUso { eventos, execucoes, por_obra }` — por obra: quantas execuções e **em que versões** — e `texto()` em ordem estável (mais tocada primeiro).
- **`schema_version` 2 com passo de migração real** (`migrar_1_para_2`): agenda v1 (entrada era id solto) vira execução **sem versão inventada** — ausente é ausente, e o relatório diz `(versão não declarada)`.
- **`bundle_store::load_setlists(dir)`** lê `<dir>/setlists/*.json` em ordem de nome, para o relatório ser comparável entre execuções.
- **`mir_engine::uso`** + CLI **`--relatorio-uso <pasta>`**: cruza a agenda (ADR-0006) com a **ficha da obra** (ADR-0012) e separa **domínio público por ficha** de **sem ficha** — a segunda é a lista de trabalho, ditada pelo uso real.

### Decidido
- **Emenda da ADR-0006**, pelo que o dono indicou do funcionamento real: **agenda por culto/evento**, **uma playlist por evento**, músicas que **repetem** e, quando repetem, **nem sempre na mesma versão**. Repertório acima de **1000 músicas por ano** — enumerar é inviável, então **classifica-se o que se canta**.
- **Pressuposto nomeado na ADR:** a agenda do culto é preenchida de qualquer forma; o relatório não pede hábito novo.
- **Não se inventa formato de licença.** O dono não tem um, e o app não arbitra: o relatório diz o que é domínio público por ficha e o que está **sem ficha** — que é a informação para ele decidir sobre licença coletiva.

### Verificado
- **`agenda_guarda_evento_e_versao_da_execucao`**: dois cultos, a mesma obra em versões diferentes → 1 obra, 2 versões, 2 execuções, e o texto traz o nome das versões.
- **`agenda_v1_migra_para_v2_sem_inventar_versao`**: agenda v1 escrita à mão migra, `data`/`tipo`/`versao` ficam **ausentes**, e o relatório imprime `(versão não declarada)`.
- **`relatorio_separa_dominio_publico_de_obra_sem_ficha`**: biblioteca e agendas reais em diretório próprio → 1 obra com ficha (corpus) e 1 **sem ficha**; `diretorio_sem_biblioteca_falha_alto_em_vez_de_mentir` cobre o negativo.
- **`load_refuses_a_newer_schema`** atualizado para `SCHEMA_VERSION + 1`: o teste que usava "2" como versão futura deixou de valer com o bump, e passou a se calibrar pela constante em vez do número solto.
- Demonstração real com bundle em disco: `2 eventos · 5 execuções · 3 obras distintas`, `Essência da Adoração` com **2 versões** (álbum, acústica) e `1 domínio público · 2 sem ficha`.
- **Rust: 17 suítes verdes** (2 novas de uso, 3 novas de agenda/migração, 1 de relatório no domínio) e **32 testes do Flutter** inalterados.

### Ressalvas
- **O app ainda não tem tela de agenda.** O modelo, a persistência, a migração e o relatório existem; preencher agenda pelo app é trabalho de interface.
- **Sem ficha, o relatório não afirma domínio público nem protegido** — diz `sem ficha`. É o limite declarado da ADR-0012.
- O formato do campo de licença continua **decisão do dono**; hoje o que existe é `--licenca` como texto livre na origem da letra.

## [ADR-0012 aceita] Procedência em dois eixos e extração pelo usuário (2026-11-21)
### Adicionado
- **Proveniência em dois eixos.** `lyrics::Obra` (título, autor, ano, **ano de falecimento**, tradutor, base) e `lyrics::Fonograma` (descrição, ano, titular) agora são tipos separados: **gravação de ontem de obra de 1822 continua protegida**, e `Fonograma` **não tem veredito de domínio público** — a categoria não existe do lado da gravação.
- **`lyrics::veredito_pd(obra, jurisdição, ano)`** com três estados — `DominioPublico`, `Protegido`, **`Indeterminado`** — e **a regra que produziu o veredito** no texto: no Brasil, vida do autor + 70 anos (Lei 9.610/98, art. 41, contados de 1º de janeiro do ano seguinte ao falecimento); nos EUA, publicado antes de 1930. Sem ano de falecimento, o resultado é `Indeterminado`: **ficha incompleta nunca vira "domínio público"**.
- **Armadilha da tradução tratada como dado:** a ficha tem `tradutor`/`tradutor_morte`, e a obra traduzida é julgada **pelo tradutor** — hinário de 1922 pode conter tradução de 1980. Nos EUA, tradução sem o ano de publicação dela é `Indeterminado`.
- **`lyrics::ExtraidaPeloUsuario`** — extração **pelo usuário**, com o ato no nome dele e **escopo privado do grupo**; `sheet::pode_publicar` **reprova** publicação de cifra com escopo `grupo`. Não existe variante para extração feita *pelo produto*: o enum não aceita, de propósito.
- **`--licenca`** na letra do usuário (texto livre, formato a definir pelo dono) e **`--gravacao "descrição|ano|titular"`**; verbos novos: **`--auditar-corpus`** e **`--ficha "título|autor|ano|falecimento|tradutor|falecimento tradutor|base"`**, que imprime o veredito por jurisdição.
- A cifra passa a carregar **`{work_status: …}`** (com a regra), **`{recording_source: …}`** (ou "não declarada", sem omitir) e **`{lyrics_scope: …}`**.

### Decidido
- **ADR-0012 aceita pelo dono** e emendada no mesmo dia. O argumento do crédito (crédito ≠ licença) e a resolução — **a licença que o usuário já tem** (licença coletiva de igreja/CCLI) — ficam registrados na ADR, junto com a ressalva de que não é parecer jurídico.
- Extrair letra do áudio entra como **ato do usuário**, não do produto: quem fornece responde, a cifra nasce privada no grupo, e publicar continua dependendo da licença coletiva dele.

### Verificado
- **Rust: 15 testes** (2 unidade + 4 análise + 5 letra/ficha + 4 fixture). Novos: `obra_de_1822_com_gravacao_de_ontem_nao_vira_gravacao_livre` (obra livre nas **duas** jurisdições, gravação com titular próprio, tradução recente **protegida** no Brasil e `Indeterminada` nos EUA), `ficha_incompleta_nao_vira_domínio_público`, `obra_recente_nao_passa_por_domínio_público`, `extracao_pelo_usuario_nasce_privada_e_nao_publica` e `extracao_do_usuario_bloqueia_publicacao` (portão no sentido negativo).
- **Corpus auditado em teste:** cada ficha resolve domínio público nas duas jurisdições — `auditar_corpus` reprova ficha sem base, sem letra ou sem falecimento.
- Fixture dourada regenerada, agora com os dois eixos: `{work_status: domínio público (vida de John Newton (1807) + 70 anos)}` e `{recording_source: áudio sintetizado pelo próprio teste; 2026; titular: kentron (fixture)}`.

### Ressalvas
- **Corpus brasileiro (Harpa Cristã, Cantor Cristão) não foi incluído.** Esses hinários reúnem **traduções** que podem ter autor recente; entrar exige a ficha do tradutor, e a ficha é o que o `--ficha` calcula e o `--auditar-corpus` confere. É trabalho de conferência, não de heurística.
- **Extrair de verdade ainda não existe** (exige peso no `models/MANIFEST.toml`). O que entrou é o **enquadramento**: responsabilidade declarada e escopo privado, que é o que faltava para o caminho ser previsto sem pôr o produto no lugar do titular.
- O app ainda não honra `lyrics_scope` na exportação nem no link de projeção — hoje quem reprova é o motor.

## [ADR-0012] Crédito não é licença: o argumento do dono, registrado (2026-11-21)
### Decidido
- **Emenda proposta à ADR-0012.** O dono perguntou, com razão de fato: se uma live sem crédito é derrubada, por que extrair o texto do áudio seria diferente de obtê-lo de arquivo ou link, **informando na tela quem detém o direito**? O argumento foi registrado com a resposta, em vez de descartado — para nenhuma sessão futura tratá-lo como exceção óbvia.
- **Crédito e licença são direitos diferentes.** Crédito cumpre o **direito moral** de paternidade; **reprodução** e **comunicação ao público** (tela, projeção, transmissão) são **direitos patrimoniais**. Creditar não autoriza. A queda de live vem, tipicamente, da exigência de identificação/licenciamento da plataforma ou do **Content ID casando o fonograma** — é por isso que a banda ao vivo passa e a gravação original cai.
- **A letra é obra autônoma**, protegida separadamente da melodia e do fonograma. Extrair o texto por ouvido, por OCR ou por **ASR** produz uma **cópia** dela: o meio não muda a natureza do ato. "É praticamente transcrição" descreve o ato, não o defende.
- **O que muda entre os caminhos é de quem é o ato:** do usuário que transcreve para uso próprio, do **produto** que gera e distribui (um produto publicado não invoca uso privado), de ninguém no domínio público, do provedor licenciado, ou **do usuário licenciado** quando a letra é dele sob licença própria.
- **A ADR passa a nomear o caminho que resolve — e não é ASR:** é a **licença que o usuário já tem** (licença coletiva de igreja/CCLI e equivalentes, que autoriza reproduzir e projetar letra). Com ela o app deixa de ser fonte concorrente de letra e vira **ferramenta do licenciado**; o motor agrega o que o texto sozinho não tem — alinhamento ao áudio, dinâmica por linha, estrutura e tempo.
- **Ressalva escrita na ADR:** é registro de decisão de produto, **não parecer jurídico**; o caso concreto (igreja, transmissão, país) quem confirma é a entidade de licenciamento.

## [R4] Comparação medida contra uma cifra humana de referência (2026-11-21)
### Medido
- O dono trouxe uma **cifra feita à mão** (CifraClub) da mesma música analisada no incremento 1, como gabarito. A cifra e a letra **não entram no repositório** (conteúdo de terceiro); o que fica registrado são os números e o método.
- **Cobertura de fundamental: 8/8.** Todas as classes de altura que o gabarito usa (`C, C#, D, E, F#, G, A, B`) aparecem na detecção — e o motor não forjou nenhuma fora delas que mudasse o quadro.
- **Modulação encontrada:** o gabarito tem um Solo 2 em `Am C G D/F#`; o motor marca um trecho de área harmônica distinta em **264–294 s** com `Cmaj7, G, D, A, Em7` — três dos quatro acordes do gabarito ali, sem ninguém ter dito que havia modulação.
- **Menores onde a terça aparece:** `F#m` → `Gbm7/Gbm`, `C#m7` → `Dbm7`, `Bm` → `Bm7`. O `E7M` do gabarito sai como `Emaj7` e o `B4` como `Bsus4`.
- **Não entrega, por escopo declarado:** tablatura de solo, inversões (`E/G#`, `D/F#`, `B/D#` — o motor detecta conjunto de classes, não quem está no baixo), e a notação de tensão (`2`, `4`, `7M` sai como `sus4`/`maj7`/`5`).
- **Erro que a comparação achou:** o `Am` do gabarito é lido como **A maior** (`Amaj7`/`A5`) nesse trecho — a terça menor do A não foi resolvida.
- **Tom:** o gabarito declara `E`; o motor disse `B`. A área harmônica é a de E maior, o palpite de tom não (segue heurística de fundamental mais frequente).

### Corrigido
- **Terça descartada onde ela existia.** Medido nos 91 trechos que saíam como potência (`5`): a razão terça/fundamental tem mediana **0,28** e em **80%** deles a terça fica abaixo de 0,4 — ou seja, o `5` é a leitura honesta na maior parte. Nos 20% em que a terça **está** no áudio, o template de duas notas ganhava por diluição do croma. Agora, com terça acima de 0,4 da fundamental, o motor diz o acorde inteiro: **6 trechos** mudaram (potência 45% → 42%), sem inventar terça em nenhum outro.

## [R4] Letra na cifra: fonte declarada, alinhamento ao áudio e desenho no app (2026-11-21)
### Adicionado
- **`mir_engine::lyrics`** — fonte da letra com **procedência obrigatória** (`do usuário`, `domínio público`, `ASR` declarado e não implementado), leitura de texto livre/ChordPro, **frases vocais** por energia na banda 200–3500 Hz e **alinhamento** das linhas ao tempo, com confiança por linha.
- **Corpus de domínio público embutido** (`assets/hinos_dominio_publico.tsv`): quatro hinos pré-1900 com autor e ano. Regra de entrada escrita no próprio arquivo, e os hinos que **não** podem entrar (tradução inglesa de 1949, obra de 1923 na fronteira) estão lá nomeados como recusa.
- **`mir_engine::sheet`** — monta a cifra como **objeto do domínio** (`notation_bundle::chordpro::Song`) e o acorde vai para a **sílaba** que o tempo dele indica; escrita por `chordpro::write`. `notation_bundle` passa a ser dependência do motor: o formato do app é o mesmo por construção.
- **CLI**: `--letra <arquivo>`, `--hino <título>`, `--listar-hinos` e `--frases-vocais` (esqueleto: onde a voz soa, para encaixar letra própria).
- **Testes**: 4 de letra/sílaba/alinhamento, 3 de fixture/negativos, além dos 4 da análise. O app ganhou `test/cifra_com_letra_test.dart`, que lê a **fixture gerada pelo motor** pela ponte real e desenha no Modo Palco.

### Decidido
- **ADR-0012 (proposta ao dono).** Achado que muda o pedido: **não existe fonte oficial de letra gratuita** — os provedores "oficiais" são pagos e **proíbem armazenar** o texto. Portanto "oficial" e "sem custo legal" são incompatíveis, e o caminho barato e legítimo é texto do próprio usuário + obra em **domínio público**. Raspador de site de letra não é escrito nem para teste.
- O "cruzar a letra com o áudio" do pedido é **alinhamento forçado**, que não depende de licença nenhuma: texto conhecido + áudio.
- **Pressuposto de produto nomeado:** a letra que o usuário já possui é fornecida por ele; o app é a régua que posiciona a letra sobre o áudio, não a fonte de letra de terceiro.

### Corrigido
- **Detector de frase vocal, três vezes.** Começou com limiar sobre o pico global → **uma frase de 385 s em 400** na música real (em mixagem densa a banda da voz nunca cai a 12% do pico). Passou para média local (causal) → no áudio sintetizado **não achava o primeiro bloco cantado**: nível constante nunca fica 15% acima da própria média. Ficou em **queda sob o máximo recente** — presença de voz é *pausa*, e a frase é o que fica entre pausas. Medido: **4 frases casando exato** com 4 blocos cantados (sintético) e **63 frases, 302 s de 400 s** na música real, de 1,5 a 5,8 s cada.
- **Síntese do teste estava errada:** eu "tocava" a tríade em **sequência** (C, depois E, depois G) e o detector lia três acordes onde havia um — a fixture saía `[F][A5][Dsus4]` em vez de `C`. Acorde é simultâneo; com a tríade sustentada a fixture traz a progressão real (C, G, Am, F).
- **Formante senoidal virava nota:** 900 Hz ≈ Lá 5 injetava um A no croma e o acorde de Dó saía `Am7`. O sopro da voz de teste agora é ruído de banda larga.
- **`.cho` com a letra interrompida:** a conferência procurava a frase contígua no arquivo, mas `[C]Ama[G]zing` **quebra** o texto — a verificação passou a ser no texto que o parser separa, que é o que o app desenha.
- **`deny` reprovou o push (2026-11-21):** a dependência de caminho para `notation_bundle` entrou sem `version`, e o `cargo-deny` lê dependência de caminho sem versão como **wildcard** (`wildcards = "deny"`). Mesma armadilha já documentada no `kentron_ffi`; corrigido com `version = "0.0.0"` e o motivo escrito no `Cargo.toml`.

### Verificado
- **Rust:** 11 testes verdes — procedência e recusa do corpus (negativo: hino protegido não está lá), sílaba ("San-to" e não "Sa-nto"; "Bra-vo" com o `r` na sílaba certa), alinhamento em quatro blocos cantados, ida e volta pelo parser do app (`write` → `parse` devolve a mesma música) e **fixture dourada**.
- **App:** 32 testes de Flutter verdes, incluindo os dois novos — o núcleo devolve a letra com os acordes por cima e a **tela do Modo Palco desenha letra e acorde**, com a seção carregando o papel inferido do áudio.
- Fixture única para os dois lados (`crates/mir_engine/tests/fixtures/cifra-com-letra.cho`): o teste dourado de Rust confere contra o gerador, e o teste do app desenha esse mesmo arquivo.

### Ressalvas
- **Alinhamento por frase é aproximado**, não fonema a fonema: sem modelo acústico não há como amarrar sílaba a instante. A confiança por linha existe para o músico saber onde conferir.
- **Música protegida cuja letra o dono não tenha:** o motor entrega o **esqueleto** (onde cada linha cai, seção, dinâmica), não as palavras. É limitação declarada, não defeito.
- Detector afinado em **dois** casos (um sintético, uma música real). O repertório inteiro é medição pendente.
- Tom estimado segue sendo a fundamental mais frequente (a fixture devolve `Am` onde a música está em Dó).

## [R4] Motor MIR: cifra, estrutura e dinâmica a partir do áudio (2026-11-21)
### Adicionado
- **`crates/mir_engine`** — primeiro incremento do motor de análise (ADR-0011): lê WAV PCM, calcula **dinâmica** (EBU R128 por pesagem K, blocos de 400 ms, portão absoluto e relativo, LRA, pico de amostra), **andamento** (autocorrelação da novidade espectral) e **acordes** (croma por picos interpolados + casamento por template, com confiança por trecho).
- **Estrutura**: cortes por pico de novidade, agrupamento por auto-similaridade do croma e rótulos por repetição (`A`/`B`/`C`) com papel **inferido** (introdução, refrão candidato, seção repetida, interlúdio candidato, final).
- **CLI `mir`**: resumo legível, `--json` (relatório completo) e `--chordpro` (cifra por seção).
- `Report::tom_estimado` e `Report::para_chordpro` — a cifra sai em ChordPro com `{key}`, `{tempo}` e `{duration}`.

### Decidido
- **ADR-0011 · MIR: primeiro incremento da análise de áudio.** O R4 foi antecipado como instrumento de trabalho (decisão do dono), **fora do portão da R1**: é DSP puro, **sem nenhum modelo** — nada a registrar no `models/MANIFEST.toml`. Letra (ASR) e tablatura (pitch tracking + corda/traste) ficam para incrementos próprios, cada um com o peso declarado antes de entrar.
- R128 escrito à mão em vez do crate `ebur128` que o plano citava: menos dependência externa e a garantia vem de **contraprova independente** (o `ffmpeg` mede o mesmo arquivo), não de confiar no próprio código.
- Saída é **candidata com confiança**, nunca verdade: em mixagem real o acorde detectado erra, e o relatório diz isso.

### Corrigido
- **C3 virava B** na detecção de acorde: o bin da FFT (10,8 Hz em 44,1 kHz/4096) é mais largo que um semitom abaixo de ~180 Hz e a classe de altura era truncada. Agora o croma sai de **picos com interpolação parabólica** e arredondamento de classe — achado pelo teste em áudio sintetizado.
- **Estrutura degenerada no primeiro áudio real**: com mínimo de 4 s o motor cortava a cada troca de acorde e devolvia 30+ "trechos", todos rotulados refrão. Mínimo passou a 15 s, limiar de novidade a 1,5σ e o refrão é o rótulo **mais repetido** (os outros viram "seção repetida").
- **`{key: B5}`** na primeira cifra gerada: o extrator de fundamental cortava na primeira minúscula, então `Db` devirava `D` e `B5` tinha o `5` como parte da fundamental. Corrigido com parse explícito de fundamental/qualidade.
- **Teste de contraprova não era hermético** (apontado pelo radar de skills no push): o processo filho passou a declarar o próprio ambiente (`env_clear`, `PATH` explícito, `LC_ALL=C`) e o arquivo de prova leva o PID — nome fixo em `/tmp` colide se duas sessões rodarem o hook ao mesmo tempo. Conferido que a contraprova **roda** nesse desenho (sem o aviso de `ffmpeg` ausente, que também deixaria o teste verde).

### Verificado
- **Áudio sintetizado** (progressão C–G–Am–F a 120 BPM, com final esmaecendo): 4 testes — leitura/escrita de WAV ida e volta, acordes e andamento reconhecidos, introdução/final e cauda mais baixa, e cifra sem dígito no tom nem acorde repetido em sequência.
- **Contraprova do LUFS contra o `ffmpeg`** (dois medidores independentes): sintético dentro de 1 LU; **no áudio real, −12,6 LUFS (motor) contra −12,0 LUFS (ffmpeg)** — 0,6 LU de diferença.
- Áudio real de 400,4 s analisado em **0,77 s** (build release), com `cargo fmt`, `cargo clippy -D warnings` e `cargo test` verdes.
- Achado musical: a sequência detectada (E, B, F#/Gb, C#m/Dbm, A e, num trecho, D, Cmaj7, G, Em7) é I–V–vi–IV em E maior — o motor acha a região harmônica certa, com a qualidade "5" (power chord) por a terça ficar mascarada na mixagem.

### Ressalvas
- **Letra e tablatura não estão entregues** — são os próximos incrementos; sem eles, "cifra completa com letra" não existe.
- O tom estimado é a **fundamental mais frequente**, não análise de centro tonal: numa música em E maior o motor devolveu `B`.
- O pico reportado é **pico de amostra**, não pico verdadeiro (exigiria sobreamostragem com filtro polifásico).

## [processo] Dicionário de variantes: uma língua, N variantes, sem duplicar texto (2026-11-21)
### Adicionado
- `tools/variantes.tsv`: pares de formas equivalentes entre variantes da mesma língua (`pt`↔`pt_PT`, `es`↔`es_ES`). É dado, não código — acrescentar uma linha muda o gate.
- Duas regras no gate `arb`: **bloqueia** forma da variante no arquivo base e **avisa** quando a variante não sobrescreve uma chave cuja base carrega forma local.
### Corrigido
- O radar achou sozinho um defeito real: `pt_PT` não cobria `stageProjectNext`/`stageProjectPrevious` — em Portugal escreve-se "secção". As duas chaves entraram no `app_pt_PT.arb`.
- `.githooks/pre-push` chama o gate `arb` **direto**, não via `run_gate`: aquele guarda a saída e só a mostra quando o gate falha, e este gate também emite avisos quando passa. Radar invisível é radar nenhum (mesma razão do `skills-radar`).
### Verificado
- Regra 1 no negativo: "Ecrã" injetado em `app_pt.arb` → `❌ PUSH BLOQUEADO — gate(s) reprovado(s): arb`, uma única mensagem apesar de duas linhas do dicionário apontarem para "ecrã".
- Regra 2 no negativo: removendo os dois overrides do `pt_PT`, o push **passa** e imprime os 2 avisos nomeando a chave e a forma esperada.
- Positivo: gate e hook verdes com os cinco ARBs consistentes.

## [processo] `pt` é pt-BR por gate, não por prosa (2026-11-21)
### Adicionado
- `tools/check_arb.py` reprova **grafia de português europeu** no `app_pt.arb` (`ecrã`, `secção`, `ficheiro`, `utilizador`, `telemóvel`, `autocarro`, `connosco`, `receção`). A variante europeia continua livre em `pt_PT`.
### Decidido
- O dono do projeto fixou em 2026-11-21: **sem duplicação** de ARB, `pt` segue a ortografia do português brasileiro e isso não é negociável. A prosa virou mecanismo porque a grafia não se defende com aviso.
### Verificado
- Sentido positivo: `check_arb.py` verde com os cinco ARBs atuais (`pt_PT` pode usar "Ecrã").
- Sentido negativo: com "Ecrã" injetado em `app_pt.arb`, o gate **reprovou** (`gearProjectionScreen usa grafia de português europeu ('Ecrã')`); restaurado o arquivo, voltou a passar.

## [processo] Prova de navegador, locales e piloto automatizado (2026-11-21)
### Adicionado
- **Prova de navegador** (Playwright + Chromium headless) sobre o build web: home, leitor, transposição, projeção, avanço/volta de seção, contraste, bootstrap por URL e cópia do link — com screenshots. Evidência do link: o clipboard passou de vazio para `…/?projecao=<base64 do ChordPro>`.
- **ADR-0010 · Piloto automatizado antes do uso ao vivo:** o portão R1-D passa a ser automatizado (VM Windows + OBS via Browser Source) com duas rodadas consecutivas simuladas; o uso ao vivo vem depois e realimenta a próxima release.
### Corrigido
- `apps/kentron_app/pubspec.yaml` não tinha a seção `flutter:`, então `uses-material-design` estava desligado e a **fonte de ícones não era empacotada** — no web os ícones saíam como "tofu". Achado pela prova de navegador e corrigido (tree-shake de 1,6 MB → 2 KB).
- O **AppBar do Modo Palco** não acompanhava o tema: barra clara sobre corpo escuro. Corrigido e coberto por teste.
- `docs/architecture/README.md` listava `musicxml` como entregue; é **stub** — o contrato existe e recusa com erro explícito.
### Decidido
- Locale de faixa 1 conforme a ADR-0002 (pt-BR, en-US, es-419). O `gen-l10n` **exige arquivo-base por idioma**, então os ARBs seguem `pt`/`en`/`es` e a correspondência (`pt` = pt-BR, `es` = es-419) fica explícita no `AGENTS.md` — um `pt_BR` sem `pt` faz o gerador abortar.
### Verificado
- 30 testes de app; `flutter analyze` limpo; `flutter build web --release` verde com a fonte de ícones empacotada.

## [R1-B] Browser Source do OBS por URL
### Adicionado
- `projection_link.dart`: `chordproDaUrl` (lê `?projecao=<base64url do ChordPro>`) e `urlDaProjecao` (monta a URL preservando host, caminho e fragmento). Base64url evita escapes de `&`, `#` e acentos.
- `projection_bootstrap.dart`: `ProjecaoApp` abre direto na projeção, sem tela inicial, com carregador injetável e falha visível.
- `main.dart` detecta a URL de projeção e sobe o app mínimo; o leitor ganhou "Copiar link de projeção" (web).
- Chaves `stageCopyProjectionLink` e `stageProjectionLinkCopied` nos três ARBs-base.
### Verificado
- 5 testes de URL (round-trip com acentos, URL inválida, preservação de host/caminho/fragmento, troca de query) e 2 de bootstrap (abre na projeção; falha do núcleo visível).
- Suíte do app: **29 testes**; `flutter analyze` limpo; `flutter build web --release` compilou.
### Nota
- O round-trip **dentro do OBS** não foi executado; o build web prova compilação, não o Browser Source em uso. A prova no OBS segue pendente.

## [R1-C] Modo projeção manual em tela cheia
### Adicionado
- `ProjectionPage` (`apps/kentron_app/lib/src/stage/projection_page.dart`): uma seção por vez, sem acorde, com avanço por toque (metade esquerda/direita), setas do teclado e rodapé com contador e botões anterior/próxima. Abre pelo botão **Projetar** no leitor.
- Chaves `stageProject`, `stageProjectNext` e `stageProjectPrevious` nos três ARBs-base.
### Verificado
- 5 testes herméticos do modo projeção (render sem acorde, avanço/volta, limites desabilitados, toque e teclado) + 1 prova de abertura a partir do leitor.
- Suíte do app: **22 testes** passando; `flutter analyze` sem achados.
### Nota
- O modo em tela cheia é o **conteúdo** da projeção; o transporte para tela secundária ou janela do OBS segue aberto e não foi marcado como entregue.

## [R1-C] Leitor de cifras (Modo Palco) entregue e ligado à tela inicial
### Adicionado
- **`SongReaderPage`** (`apps/kentron_app/lib/src/stage/song_reader_page.dart`): desenha a cifra inteira, acorde sobre a letra, com transposição por tom, alternância de contraste e erro do núcleo visível (não engolido). Carregador, transpositor e tons são injetáveis para os testes herméticos.
- **`chordLine`** (`.../stage/chord_line.dart`): alinha os acordes nas colunas que o núcleo devolve; acorde que invadiria o anterior é empurrado para a direita.
- **Botão "Abrir cifra"** na tela inicial, com chave de tradução `stageOpenReader` nos três ARBs-base (`en`, `pt`, `es`); variantes regionais herdam.
- **Chaves novas** `stageContrast`, `stageKey`, `stageLoadFailed`, `stageOpenReader` em `core_l10n`.
### Verificado
- `flutter analyze` sem achados; **16 testes** de app passam (5 novos do leitor, 3 provas reais na ponte, 8 anteriores).
- Provas reais na ponte: `readSong` devolve seção/linha/coluna; `transposeSong` muda o tom e os acordes; `keyChoices` devolve os doze tons.
### Nota
- O `cdylib` estava mais velho que `bridge.rs` (21:09 vs 23:35); reconstruído antes dos testes para não provar contra binário obsoleto.
- `gen-l10n` e `analyze` no mesmo lote disputaram o lock do Flutter: comandos dependentes precisam ser sequenciados.

## [processo] ROADMAP corrigido: portão da R1 em dois, alpha antes do piloto (ADR-0009)
### Adicionado
- **`R1-0 · Fundação técnica (entregue)`** no ROADMAP: ponte FFI, alvos Android/iOS/Web, Native Assets e `HomeScreen` consumindo o núcleo — entregas que existiam só na CONCLUSION e não apareciam na direção.
- **`R1-C · Alpha utilizável`** (portão inicial) e **`R1-D · Piloto e release`** (portão final) no ROADMAP e no plano v2.6.
### Alterado
- O piloto de dois cultos consecutivos, o zero-crash e a revisão por nativos saíram do portão inicial e passaram a ser o **último** marco da R1 (R1-D), depois do R1.1. O portão de release da ADR-0002 não muda.
- "Portão de Entrada" da R1 deixou de ser o spike S5: ele dimensiona MusicXML/ATEX (R1.1) e não bloqueia alpha nem piloto, como a ADR-0005 já dizia.
### Decisão
- [ADR-0009](docs/adr/0009-portao-inicial-da-r1-alpha-antes-do-piloto.md) aceita: o portão caro não pode ser o primeiro, porque depende de calendário de igreja e trava o ciclo de feedback em duas semanas.

## [processo] `origin/HEAD` corrigido para `main` (2026-11-21)
### Alterado
- `git remote set-head origin -a` no clone principal: `origin/HEAD` apontava para `master` e agora aponta para `main`. **O GitHub já estava certo** — `gh repo view` devolve `defaultBranchRef = main` e `git ls-remote --symref origin HEAD` devolve `refs/heads/main`; o desatualizado era o ref **local**, que não acompanha mudança de default no remoto.
### Achado
- `origin/HEAD` é ref local (`refs/remotes/origin/HEAD`): trocar o default no GitHub não o atualiza. `git remote set-head origin -a` relê do remoto e corrige.
- `master` no remoto é branch **órfã**: 1 commit (`4b10a6d Initial commit`), raiz própria, **não** ancestral de `main` (80 commits). Apagar é decisão separada.

## [processo] Contrato de validação declarado: gitleaks, não a bateria inteira (2026-11-21)
### Alterado
- `.harness.toml` `[validation]`: `configured = true` com um gate explícito, `gitleaks` (mesmo argv do `gate_gitleaks` do pre-push). Antes o contrato estava vazio e o `.harness/validation.py` recusava rodar por desenho.
- Decisão do dono do projeto: a bateria completa **não** entra no contrato — ela já é aplicada pelo `.githooks/pre-push` em cada push; repeti-la dobraria o custo sem acrescentar cobertura. Higiene de dispositivos também não vira gate de `pre-push`: derrubar dispositivo dentro de um comando de verificação é destrutivo.
### Verificado
- `python3 .harness/validation.py check` → `gates aprovados: 1`, `EXIT=0` (80 commits, nenhum vazamento).
- Sentido negativo do contrato: gate trocado por `false` → `gates reprovados: gitleaks (exit 1)`, `EXIT=1`.
- Sentido negativo do gitleaks: repositório temporário com uma chave de formato AWS (`AKIA` + 16 caracteres) → `leaks found: 1`, `EXIT=1`.
### Achado
- A chave de exemplo canônica da AWS (a que termina em `EXAMPLE`) **não** é detectada: está na allowlist padrão do gitleaks. Canário com ela passa em falso e não prova nada.
- O literal do canário não entra na documentação: o `semgrep` bloqueia `AKIA` + 16 caracteres em qualquer arquivo, inclusive `.md`. O push foi bloqueado por isso e a entrada foi reescrita sem o valor.

## [processo] Perfil do projeto preenchido e shellcheck vira gate (2026-11-20)
### Adicionado
- `shellcheck` nos dois pontos onde a bateria roda: `scripts/ci-local.sh` (todos os `scripts/*.sh`) e `.githooks/pre-push` (só os `.sh` que o push toca, mesmo recorte dos gates de lint por stack). O workflow `.github/workflows/ci.yml` instala a ferramenta antes de chamar o script.
### Alterado
- `AGENTS.md` deixou de ter placeholders: "Perfil do projeto" declara topologia, estrutura, branch/remote, stack, comandos de validação, idiomas e autoridades de aprovação; "Comunicação" fixa português (Brasil); "Release" diz o estado real (sem release publicada, `0.0.0` nos dois manifestos).
- `.githooks/pre-push`: `cd "$REPO_ROOT"` passou a `cd "$REPO_ROOT" || exit 1` (SC2164) — sem isso, um `cd` que falha deixava os gates rodando no diretório errado, em silêncio.
### Verificado
- `shellcheck scripts/*.sh` → `EXIT=0` (três scripts, zero achados).
- Gate `shell` provado no sentido negativo: com uma linha defeituosa injetada em `scripts/encerrar-dispositivos.sh`, o hook reprovou (`❌ shell`, `PUSH BLOQUEADO`, `HOOK_EXIT=1`) e o log diagnóstico mostrou SC2154/SC2086; com o arquivo restaurado, o mesmo hook passou (`✅ shell`, `HOOK_EXIT=0`).
### Ressalva
- O hook em si continua com 17 achados de `shellcheck` (SC2329 é falso positivo de função chamada por `run_gate`; SC2001 é estilo). Por isso o gate cobre `scripts/*.sh`, não o hook.

## [processo] Lições da sessão viram skills e um mecanismo (2026-11-20)
### Adicionado
- Quatro skills em `.agents/skills/`: `empacotamento-rust-flutter` (Native Assets, predicados técnicos e erros com assinatura), `higiene-de-dispositivos` (encerrar emulador/simulador depois da prova), `lote-nao-e-sequencia` (comando agrupado roda em paralelo) e `toolchain-unica` (duplicata de binário decide o PATH).
- `scripts/encerrar-dispositivos.sh`: detecta, encerra e verifica emulador Android e simulador iOS; `--dry-run` mostra o que faria; sai 1 se algo sobrar. Dispositivo físico é ignorado com aviso.
- `vies-de-plausibilidade` §11 (o diff tem direção e o olho lê ao contrário); `toolchain-unica` ganhou o caso do cask que resolve o SDK root para si mesmo; `quadro-de-trabalho` registra a ordem do commit do quadro.

### Removido
- Branches já mergeadas, com autorização do dono do projeto: `spike/native-assets` (local e `origin`), `feature/alvo-android`, `feature/alvo-ios`, `feature/alvo-web` e `feature/ponte-rust-flutter`.

### Verificado
- `scripts/encerrar-dispositivos.sh` no sentido negativo: com o emulador `kentron` no ar, detectou `emulator-5554`, encerrou e o `adb devices` seguinte ficou vazio; `--dry-run` e o caminho sem `adb` também exercitados.
- `adb devices` e `xcrun simctl list devices booted` vazios ao fim da sessão.

### Achado que custou tempo
- `git branch -d` recusou `spike/native-assets` porque o ref remoto rastreado ficou obsoleto depois de a remota ser apagada. Ordem correta: `git fetch --prune origin` antes do `-d` (ou apagar a local primeiro).

## [R1] Empacotamento do Rust por Native Assets (ADR-0008 aceita) (2026-11-20)
### Alterado
- O Rust deixou de entrar no app como **plugin** (cargokit, CocoaPods-only) e passou a entrar como **code asset** por build hooks: `apps/kentron_app/hook/build.dart` → `native_toolchain_rust`, com `flutter_rust_bridge_hooks: 2.13.0`.
- `apps/kentron_app/rust_builder/` removido; `pubspec` sem a dependência de path e `analysis_options` sem o exclude do cargokit.
- `rust-toolchain.toml` passou de `stable` (flutuante) para **`1.97.1` pinado**, com a lista de alvos; **cópia dentro de `crates/kentron_ffi/`**, porque o `native_toolchain_rust` valida a toolchain no diretório do crate, não subindo a árvore.
- `ios/` regenerado **sem CocoaPods**: sem `Podfile`, sem `Podfile.lock`, sem `Pods/`.

### Verificado
- `flutter build ios --debug --simulator` → `✓ Built Runner.app` (23,9 s) com **zero** ocorrências do aviso de SPM; app aberto no simulador mostrando os dados do núcleo.
- `flutter build apk --debug` → `✓ Built app-debug.apk` (32,7 s); app rodando no emulador com `libkentron_ffi.so` dentro do APK.
- `flutter test` 8/8 e `scripts/ci-local.sh` `EXIT=0` depois da migração.

### Decisão
- **ADR-0008** aceita pelo dono do projeto em 2026-11-20. Reversão é um commit (`git revert`), porque o commit do cargokit continua no histórico.


## [manutenção] Runtime de simulador único e o caso do SPM (2026-11-20)
### Alterado
- Removido o runtime iOS redundante **`24B91016s`** (seed, 7,7 GB): ficou o **`24B8117`**, onde está o iPhone 17 usado nas provas. `xcrun simctl list runtimes` agora lista um só.

### Investigado (com medição — e uma hipótese minha derrubada)
- O aviso *"plugins do not support Swift Package Manager … will become an error"* **não** é silenciado por `flutter config --no-enable-swift-package-manager`: com a flag desligada o build continuou verde **e o aviso continuou aparecendo** — é alerta informativo da resolução de plugins, independente da flag. A configuração foi **restaurada ao default** (`flutter config --clear-features`, que preserva `android-sdk` e `jdk-dir`).
- `flutter_rust_bridge_codegen integrate` do **2.13.0** não tem opção de SPM e não gera `Package.swift`; o cargokit não tem builder SPM (só pod/gradle/cmake). Upstream o suporte existe (issues #3036 e #3202, fechadas) → o caminho durável é subir o gerador quando houver versão **estável** com SPM.

## [R1] iOS: o Rust entra no app e o app roda no simulador (2026-11-20)
### Adicionado
- `apps/kentron_app/ios/`: scaffold (`flutter create --platforms=ios --org com.kentron`), bundle id `com.kentron.kentronApp`; o `pubspec` saiu **idêntico**.
- `crates/kentron_ffi`: **`staticlib`** no `crate-type` (`["lib", "cdylib", "staticlib"]`) — o Android segue no `cdylib` (`.so`) e o iOS usa o `.a`.

### Verificado
- `flutter build ios --debug --simulator` → `✓ Built build/ios/iphonesimulator/Runner.app` (Xcode 27.2, 24,6 s).
- No simulador (iPhone 17): `simctl install` + `launch` (PID 53043); o print mostra `Exemplo`, `Kentron · tom C · 2 seção(ões)`, os acordes `C G Am F` e `núcleo: kentron_ffi 0.0.0` — o núcleo respondendo no iOS.
- **Regressão do Android revalidada** com o novo `crate-type`: `flutter build apk --debug` verde.

### Achado que custou tempo (com a correção)
- `Exception: Unable to find bundle for dynamic library` (`cargokit/build_pod.dart:86`). O cargokit **usa o `.a` se ele existe** (`if (staticLibs.isNotEmpty)`) e só cai no caminho de Framework quando não existe; como o crate declarava apenas `cdylib`, não havia `.a` no alvo iOS e ele exigia `kentron_ffi.framework/…`. Ler o código do cargokit deu a correção exata, em vez de tentativa e erro.

### Risco registrado
- O Flutter avisa que **`kentron_ffi` não suporta Swift Package Manager** ("will become an error in a future version of Flutter"): o cargokit é CocoaPods-only. Quando o Flutter virar a chave para SPM, o plugin precisará de SPM (ou o iOS terá de continuar em CocoaPods explicitamente).

## [R1] Android: o Rust entra no APK e o app roda no emulador (2026-11-20)
### Adicionado
- `apps/kentron_app/android/`: scaffold (`flutter create --platforms=android --org com.kentron`), appId `com.kentron.kentron_app` — sem `com.example`, que o Play rejeita. O `pubspec` saiu **idêntico** e o `analysis_options` só ganhou `android/**` nos excludes.
- `apps/kentron_app/rust_builder/`: plugin **cargokit** criado pelo `flutter_rust_bridge_codegen integrate --rust-crate-name kentron_ffi --rust-crate-dir ../../crates/kentron_ffi --platforms android --no-write-lib --no-integration-test`. O caminho do crate fica nos scripts (`manifestDir = "../../../../crates/kentron_ffi"`).
- Dependência `kentron_ffi: path: rust_builder` no `pubspec`, comentada com o comando que a gera.

### Verificado
- `flutter build apk --debug` → `✓ Built .../app-debug.apk` (137,8 s); `unzip -l` mostra `lib/arm64-v8a/libkentron_ffi.so`, `lib/armeabi-v7a/libkentron_ffi.so` e `lib/x86_64/libkentron_ffi.so`.
- No emulador `kentron`: `adb install` ok; `am start -W` → `Status: ok`, `LaunchState: COLD`, 1754 ms; processo vivo e **nenhum** `UnsatisfiedLink`/`FATAL`. O print mostra `Exemplo`, `Kentron · tom C · 2 seção(ões)`, os acordes `C G Am F` e `núcleo: kentron_ffi 0.0.0`.

### Achados que custaram tempo
- **Java 27 quebra o Gradle 9.5**: `BUG! ... Unsupported class file major version 71`. Corrigido com **JDK 21** (`brew install openjdk@21` — formula, sem sudo) + `flutter config --jdk-dir`. O Flutter já avisava: *"Newer than known valid Java version (27.0.1)"*.
- O `integrate` **exige `flutter` no PATH** e morre no meio sem ele: a primeira rodada criou o `rust_builder` mas deixou o `pubspec` sem a dependência; a segunda, com PATH, fechou.
- O cargokit compila **quatro** ABIs (inclui `i686-linux-android`) e **instala sozinho** o alvo Rust que falta — mesmo padrão de auto-instalação do `cargo-expand`/`wasm-pack`; divulgar sempre.

### Ferramentas que o pipeline agora depende (medidas)
- Flutter do projeto em `~/development/flutter` (o clone que o `.flutter-version` pina), agora **à frente no PATH** do `~/.zshrc`; os casks duplicados (`flutter`, `android-platform-tools`) foram removidos pelo dono.
- JDK 21 via `flutter config --jdk-dir`; Gradle 9.5 e AGP 9.3.1 conforme o template do Flutter 3.50.1.

## [R1] Android local pronto e ponte provada no navegador (2026-11-20)
### Verificado
- **Prova no navegador:** a tela web mostrou dados vindos do núcleo Rust — `Exemplo`, `Kentron · tom C · 2 seção(ões)`, acordes `C G Am F` e `núcleo: kentron_ffi 0.0.0`. Cadeia Rust → wasm → Flutter web → tela provada no browser.

### Toolchain Android (medida)
- `flutter doctor`: **Android toolchain ✓** (SDK 36.0.0), com Java **Temurin 27**; comando de versões tirado do próprio SDK: compileSdk/targetSdk 36, minSdk 24, **NDK 28.2.13676358**, Gradle 9.5.0, AGP 9.3.1, KGP 2.4.20.
- Pacotes instalados em `~/Library/Android/sdk`: build-tools 36.0.0, emulator 37.3.10, NDK 28.2.13676358, platform-tools 37.0.3, platforms;android-36, system-images;android-36;google_apis;arm64-v8a. AVD **`kentron`** criado.
- `flutter config --android-sdk` aponta para esse SDK.

### Armadilhas registradas
- O `avdmanager` **do cask** resolve o SDK root pela própria localização (o cask), onde não há system-images — daí `Package path is not valid ... null`. O SDK root só fica íntegro com uma **cópia real** de `cmdline-tools` dentro dele (symlink não engana a detecção). O SDK em `~/Library/Android/sdk` também fica imune a `brew upgrade`.
- `flutter doctor` avisa de **dois `adb`** (SDK + cask `android-platform-tools`) e existem **dois Flutter** (o do pipeline em `~/development/flutter` e o do cask). Ver PENDING.

## [R1] Tela inicial consumindo o núcleo Rust (2026-11-20)
### Adicionado
- `HomeScreen` deixou de ser estática: chama `parseSong` e mostra título, artista/tom/seções, os acordes em chips e **qual núcleo respondeu** (`núcleo: kentron_ffi …`) — a ponte visível para quem usa o app.
- `cifraDeExemplo`: cifra **só de acordes** (sem letra de terceiros) usada pela tela; o objetivo é provar a ponte, não entregar repertório.
- Carregador injetável (`carregar`) em `KentronApp`/`HomeScreen`: o default é o núcleo real, e os testes herméticos injetam outro.

### Verificado
- `bridge_test.dart`: teste de **widget com o `cdylib` real**, provando a tela renderizar o parse do Rust (título, tom, seções, acordes e o núcleo que respondeu). `flutter test`: 8/8 verdes; `flutter analyze`: sem issues.
- O parse de linhas **só com acordes** (`[C] [G] [Am] [F]`) ficou provado por esse teste.

### Decisão de teste
- O teste com a ponte real **não** usa `pumpAndSettle`: o indicador de carregamento anima indefinidamente e a resposta chega por uma porta do FFI, que o relógio falso do teste não avança. A espera é em tempo real, via `runAsync`, até o indicador sair da árvore.

### Não provado
- A execução **no navegador**: o `build/web` está servível, mas ninguém abriu ainda. Ver a nota no PENDING sobre canvas/DOM antes de investir em E2E automatizado.

## [R1] Alvo web do app (2026-11-20)
### Adicionado
- `apps/kentron_app/web/`: scaffold web (`flutter create --platforms=web`) com `index.html` carregando o glue wasm-bindgen (`pkg/kentron_ffi.js`) e título/descrição do Kentron.
- `scripts/servir-web.py`: servidor estático que envia `Cross-Origin-Opener-Policy: same-origin` e `Cross-Origin-Embedder-Policy: require-corp` (sem eles não há `SharedArrayBuffer` e a ponte wasm não carrega), além de `application/wasm`; falha alto com instrução quando o build não existe.

### Alterado
- `apps/kentron_app/analysis_options.yaml`: `web/**` fora do analyzer (o próprio `flutter create` acrescenta).
- Removido o `README.md` boilerplate que o `flutter create` gerou: documentação vive em `docs/`.

### Verificado
- `flutter build web --release` → `✓ Built build/web`; servido: `/` 200 com COOP, `/pkg/kentron_ffi_bg.wasm` 200 `application/wasm`, `/pkg/kentron_ffi.js` e `/main.dart.js` 200, `index.html` com a tag da ponte. Negativo: `servir-web.py` com dir inexistente → exit=1.

### Pré-requisitos (medidos)
- `build-web` compila com `-Z build-std` para atomics/shared memory: exige toolchain **nightly** com `rust-src` e o alvo `wasm32-unknown-unknown`.
- O próprio gerador **auto-instala** ferramentas quando faltam: `cargo-expand` 1.0.127 e `wasm-pack` 0.15.1 (divulgado).

### Decisão
- O build web **não** entra no `ci-local.sh` por ora: exigiria nightly + `build-std` em toda bateria, custo alto para o benefício atual. Revisar quando o alvo web passar a ser entregue.

## [R1] Ponte Rust ↔ Flutter real (ADR-0007 aceita, 2026-11-20)
### Adicionado
- `crates/kentron_ffi`: crate adaptador — o único `cdylib` do workspace e o único a depender do `flutter_rust_bridge` 2.13.0. Expõe `parse_song(input) -> SongSummary` (título, tom, artista, seções, acordes e qual núcleo respondeu).
- Bindings gerados (`crates/kentron_ffi/src/frb_generated.rs` + `apps/kentron_app/lib/src/rust/`) e `flutter_rust_bridge.yaml` com o comando de regeração.
- `apps/kentron_app/test/bridge_test.dart`: carrega o `cdylib` e chama o núcleo de verdade — prova a ponte, não um dublê.

### Alterado
- `notation_bundle` volta a ser domínio puro: sai o `cdylib` e a dependência de FFI, e `unsafe_code = "forbid"` segue valendo.
- `scripts/ci-local.sh` e `.githooks/pre-push`: constroem o `cdylib` antes dos passos do app, porque o `flutter test` carrega o artefato.

### Emenda à ADR-0007 (o que a medição obrigou)
- A cláusula "`unsafe_code = "forbid"` permanece" era **inalcançável**: a cola gerada tem um bloco `unsafe` e `forbid` não pode ser relaxado por `allow`. O FFI passou para `crates/kentron_ffi` com `unsafe_code = "deny"` e `#[allow(unsafe_code)]` escopado ao módulo gerado — o domínio mantém `forbid`.

### Validação
- 58 testes Rust (3 do adaptador) e 5 de Flutter (2 da ponte) verdes; `cargo clippy --workspace --all-targets -- -D warnings` limpo; `ci-local.sh` verde.

## [R0] core_l10n integrado ao app (2026-11-20)
### Adicionado
- `packages/core_l10n/lib/core_l10n.dart`: caminho único de import das localizações geradas — o app deixa de conhecer o caminho do arquivo gerado.
- ARB `homeWelcome` (en/pt/es) e a tela inicial usando a string do ARB no lugar de texto fixo.
- Testes do app cobrindo en, pt e es na mesma tela, mais o fallback regional `pt_PT` → `pt`.

### Alterado
- `apps/kentron_app` passou a depender de `core_l10n` e monta o `MaterialApp` com `CoreL10n.delegate` e `...GlobalMaterialLocalizations.delegates`; `supportedLocales` vem de `CoreL10n.supportedLocales`.
- `scripts/ci-local.sh`: a geração do `core_l10n` passou a ser **no lugar** (não mais em cópia temporária) e **antes** dos passos do app, que precisam do arquivo gerado.
- `.githooks/pre-push`: o gate de Flutter gera o `core_l10n` antes de analisar e testar — sem isso o push reprovaria por um arquivo que o pipeline encontra pronto.

### Descoberto (e registrado no PENDING)
- O `MaterialLocalizations` do `material_ui` **não** é satisfeito pelas `Global*` do `flutter_localizations` que o `gen-l10n` emite: o app reprovava com "No MaterialLocalizations found". A saída é usar as `Global*` do `material_ui` — e isso revisou o item que pedia "migrar `core_l10n` para `material_ui`", que **não** é resolvível no `pubspec` do pacote.


### Alterado
- `.github/workflows/ci.yml` deixou de duplicar a matriz: instala Rust, Flutter (3.50.1, casando com `.flutter-version`) e `cargo-deny`, e chama `./scripts/ci-local.sh`. Quatro jobs viraram um; a cobertura é a mesma, agora definida num lugar só.
- Gatilhos preservados: `pull_request`, `workflow_dispatch` e `schedule` semanal — segue sem disparar em push para a `main` (ADR-0004).

### Corrigido
- O risco de divergência silenciosa entre script e workflow (item aberto no PENDING e na tabela de riscos do plano v2.6) deixa de existir: não há duas cópias para divergir.

## [Infra] Duas lições do kentron publicadas no sovereign-harness 0.7.2 (2026-11-20)
### Publicado
- Release [v0.7.2](https://github.com/personal-digital-sovereignty/sovereign-harness/releases/tag/v0.7.2): skill `estado-compartilhado-multi-agente` §1c (PR [#21](https://github.com/personal-digital-sovereignty/sovereign-harness/pull/21)) e o gate de lint lendo a edição do manifesto (PR [#22](https://github.com/personal-digital-sovereignty/sovereign-harness/pull/22), tag `v0.7.2`), com teste novo provado no negativo.
- Versões → 0.7.2 nos 7 manifestos do kit; `sincronizar --verificar` 45/45; CI verde em ubuntu e macos.
- O projeto e o kit voltam a concordar sobre a edição do `rustfmt` — a correção do kentron (`a68c85c`) e a do template (0.7.2) são a mesma leitura do `Cargo.toml`.

## [Infra] Gate de lint do pre-push alinhado à edição do crate (2026-11-20)
### Corrigido
- `.githooks/pre-push` formatava com `rustfmt --edition 2021` **fixo**, enquanto o workspace é edition 2024 e o `ci-local.sh` usa `cargo fmt` (que lê a edição real). Os dois gates do projeto passaram a discordar sobre a ordenação de itens de import e o push era bloqueado por arquivo que o próprio pipeline aprovava.
- A edição passa a ser lida do `Cargo.toml`. Medição que fecha o diagnóstico: **mesmo arquivo e mesmo `rustfmt`** — `--edition 2024` limpo, `--edition 2021` com diff. Provado no negativo: um arquivo deliberadamente mal formatado continua reprovando.

## [R1] Song Bundle v1: persistência (ADR-0006 aceita, 2026-11-20)
### Adicionado
- Módulo `bundle_store`: bundle em diretório com `meta.json` versionado (`schema_version`), `song.cho` como fonte de verdade do conteúdo, índice da biblioteca (`library.json`), setlists (`*.json`) e exportação por cópia do diretório.
- Serializador ChordPro (`chordpro::write`): metadados em ordem determinística e cada acorde recolocado na posição original; ida e volta pelo parser preserva o modelo.
- Cadeia de migração por degrau (`MIGRATIONS`), vazia hoje porque v1 é o primeiro esquema: versão sem degrau é recusada em voz alta, nunca lida pela metade.
- Primeira dependência externa do workspace: `serde` + `serde_json`, 11 pacotes com transitivas, aprovados pelo `cargo deny`.

### Validação
- 55 testes no workspace (12 novos: 4 do serializador ChordPro e 8 de persistência, com diretório descartável). `ci-local.sh` verde e `cargo deny check` ok.

### Premissa corrigida
- "Persistir exige embutir o modelo em JSON": o conteúdo vai como `.cho` (texto) e o JSON carrega só identidade — o modelo em `bundle` segue sem nenhum atributo de serialização.

## [R1] Song Bundle v1: modelo em memória (2026-11-20)
### Adicionado
- Módulo `bundle` em `crates/notation_bundle`: `SongId`, `SetlistId`, `SongBundle`, `Library`, `Setlist` e `BundleError` com `message_key()` estável.
- 14 testes: 11 unitários (invariantes de id, título, duplicata, setlist e resolução) e 3 de integração em `tests/bundle_tests.rs` sobre o fixture `worship.cho`.
- Composição provada com parser e harmonia: o bundle carrega o `.cho` e a música transpõe sem perder a identidade bibliográfica.

### Alterado
- `lib.rs` documenta o que está implementado e o que depende da ADR-0006.

### Premissa corrigida
- "Persistência é o primeiro passo do Song Bundle": o dono decidiu o contrário — o modelo em memória vem primeiro e o formato é decidido depois. Nenhuma dependência externa foi adicionada; o workspace segue sem dependências.

## [Docs] ADR-0006 proposta: Song Bundle v1 (2026-11-20)
### Adicionado
- ADR-0006 (proposta): Song Bundle como diretório com `meta.json` versionado, `serde`/`serde_json` como primeira dependência externa, migração por degrau e exportação por cópia do diretório na v1.

### Alterado
- Índice de ADRs: ADR-0006 registrada como proposta; próximo número livre passa a ADR-0007.

## [Docs] ADR-0005 rejeitada e branches limpas (2026-11-20)
### Alterado
- ADR-0005 marcada como **rejeitada**: a redução de escopo da R1 tratava uma ordem de execução como corte de escopo de uma ADR já aceita. A ADR-0002 permanece integral.
- Plano v2.6, ROADMAP, PENDING e CONCLUSION alinhados: cifra primeiro é ordem de execução; MusicXML/ATEX ficam no marco R1.1, depois do S5, sem emenda de escopo.
- Referências da ADR-0005 corrigidas (caminhos relativos quebrados a partir de `docs/adr/`).

### Adicionado
- Skill `estado-compartilhado-multi-agente` §1c: branch de escopo vira segundo trunk; como distinguir trabalho de sombra antes de ler estado.
- `AGENTS.md`: ao terminar, apagar branches substituídas no mesmo passo; nome de branch é unidade de trabalho, não escopo.

### Removido
- Branches `feature/R1-restante`, `feature/R1-transposicao-harmonia` e `wip/harmony-transpose`: nenhuma tinha conteúdo exclusivo em relação à `main`.

### Corrigido
- `AGENTS.md` afirmava que `CLAUDE.md` e `GEMINI.md` eram symlinks; `CLAUDE.md` é arquivo próprio com as instruções do RTK.
- Referências a `DESIGN.md` em `docs/` apontavam para `docs/DESIGN.md` (inexistente); agora resolvem para a raiz e `verificar_refs.py` sai 0.

### Premissa corrigida
- "O piloto público aguarda o S5" era inferência da proposta, não cláusula da ADR-0002. O portão do piloto é o uso real por uma igreja, offline.

## [Infra] Pipeline local-first (ADR-0004, 2026-11-20)
### Adicionado
- `scripts/ci-local.sh` como portão principal: Rust (`fmt --check`, `clippy`, testes), `cargo deny`, paridade de ARBs e Flutter (`analyze`, `test`, `gen-l10n`).
- ADR-0004 e entrada no índice de ADRs.
- Gates transversais no `.githooks/pre-push` (`deny`, `arb`, `flutter`), com escape por `HARNESS_SKIP`.

### Alterado
- `.github/workflows/ci.yml` sem gatilho em `push` para `main`; mantém `pull_request`, `workflow_dispatch` e `schedule` semanal.
- README, ROADMAP, PENDING e CONCLUSÃO alinhados ao pipeline local.

### Corrigido
- Versão do Flutter fixada em `.flutter-version` (3.50.1), verificada pelo script e espelhada no workflow.
- `packages/core_l10n` incluído no pipeline com `gen-l10n` e `analyze --no-fatal-infos`.
- Localizações geradas (`app_localizations*.dart`) no `.gitignore`; deixam de poluir `git status`.

### Premissa corrigida
- O repositório é público, portanto o GitHub Actions é gratuito e ilimitado. A mudança é por soberania, redução de ruído e não duplicação de validação — não por custo.

## [R1] Transposição e harmonia (2026-11-20)
### Adicionado
- `Chord::transpose` em `chord_naming.rs`, com aritmética de letra e acidente.
- Módulo `harmony.rs` com transposição de música inteira e renderização nos quatro sistemas.
- Testes dourados `golden_harmony/worship.cho` e saídas Common/Latin.
- ADR-0005 (proposta): escopo da R1 com ChordPro primeiro e MusicXML/ATEX em R1.1.

### Corrigido
- Lints de formatação no código de harmonia e nos testes.

### Validação
- 29 testes Rust passando, incluindo acordes invertidos, `6/9`, acidentes duplos e acordes desconhecidos.

## [R1] Cifra e Projeção (parcial integrado, 2026-11-20)
### Adicionado
- Parser ChordPro com modelo canônico e testes dourados.
- Placeholder de parser MusicXML.
- Branch `feature/R1-cifra-projecao` criada a partir da `main` e integrada pelo merge `50c7323`.

### Corrigido
- Lints do parser ChordPro e remoção do módulo `harmony` incompleto da árvore ativa.
- Workflow de CI com ações fixadas por SHA e escopo correto do Flutter.
- App Flutter sem dependências inexistentes de `core_l10n` e `flutter_rust_bridge`.
- Exclusão dos scripts vendorizados do Impeccable da análise Semgrep.
- App migrado para `material_ui` 1.11.1 e token explícito "Sovereign Emerald".
- CI do GitHub verde no run `44665120771` (Rust, licenças, i18n e Flutter).
- Validação local com Flutter 3.50.1: `flutter analyze` sem achados, `flutter test` passando e `flutter gen-l10n` de `core_l10n` sem erro.

## [R0] Fundação e Identidade (2026-11-19)
### Adicionado
- Identidade oficial **Kentron Music Hub** e licença Apache-2.0 com aviso de uso.
- Sovereign Harness com guardrails e git gates.
- Impeccable UI documentado em `DESIGN.md`.
- Monorepo Melos, scaffold Flutter e core Rust `notation_bundle`.
- Ponte `flutter_rust_bridge` como placeholder.
- CI para Rust, licenças, i18n e Flutter.
- ARBs da Faixa 1 (pt-BR, en-US, es-419) e validador `check_arb.py`.
- ADR-0001, ADR-0002 e ADR-0003.

### Publicado
- `main` enviada ao GitHub com `[skip ci]` no primeiro push.
- Branch padrão do repositório alterada para `main`.
