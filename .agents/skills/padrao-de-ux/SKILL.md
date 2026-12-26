---
name: padrao-de-ux
description: O padrão de experiência de uso das telas do app — a cifra é o principal, nada mente nem se perde, o dedo acerta, o olho lê de longe e as palavras são do músico —, com o número que cada regra cobra, onde o dono decidiu e como medir antes e depois. Carregar SEMPRE antes de criar ou mexer em tela, componente, texto, aviso, navegação ou mock do app, em toda entrega do E-016 e ao revisar uma tela pronta.
---

# Padrão de UX: a tela serve a quem está com o instrumento na mão

Origem: a [auditoria de 2026-12-24](../../../docs/audits/2026-12-24-auditoria-de-ux.md) passou por 36 telas e
256 funções e achou 144 problemas, cinco deles capazes de estragar uma apresentação ou apagar trabalho. Em
2026-12-25 o dono respondeu às dez perguntas que sobraram e pediu: *"Esse novo padrão de UX deverá ter uma
skill para o projeto"*. O [E-016](../../../docs/epics/E-016-experiencia-de-uso.md) corrige o que existe; esta
skill impede que volte.

**A pessoa do outro lado:** mãos ocupadas, aparelho a um metro, pouca luz e uma música que não para. Tela boa
é a que se usa sem mirar e sem ler duas vezes.

**Quando dois documentos divergirem:** vale a ADR com suas emendas, depois o E-016, depois o mock. O mock dá a
direção, não o pixel. Cores e fontes estão no [DESIGN.md](../../../DESIGN.md).

## 1. A cifra é o principal

O medo do dono, ao tirar coisas da tela, era *"não enchergar a cifra que é o principal"*. Tudo o mais disputa
espaço com ela e perde.

- **Palco:** a cifra ocupa 70% da altura ou mais em 393×851, e 65% ou mais em 375×667. **Estudo:** 65% e 55%.
- **Folha por cima** cobre no máximo 40% da tela, e a estrofe em uso continua à vista. Menu e janela no meio da
  tela não servem durante a música.
- **O acorde começa onde começa a sílaba dele**, em qualquer largura e com a letra do aparelho de 100% a 200%.
  Nunca em dois textos separados: cada um quebra num ponto e o acorde anda. Toda tela que mostra cifra usa
  `LinhasDaCifra`, que já resolve isso (skill `cifra-acorde-por-silaba`).
- **A cifra em uso manda em tudo o que mostra acorde:** texto, faixa agora e depois, diagramas. A análise do
  áudio dá o tempo, não o nome ([ADR-0044](../../../docs/adr/0044-estudo-guiado-acorde-diagramas-rolagem-contagem.md), emenda 1).
  Acorde que só a gravação tem aparece entre parênteses.
- **Letra em IBM Plex Sans, acorde em JetBrains Mono.** As duas vão no app. Pedir a fonte do sistema
  (`fontFamily: 'monospace'`) faz a cifra mudar de aparelho para aparelho. Texto desenhado à mão
  (`TextPainter`) também diz a fonte, porque o tema não chega lá. `fontes_do_app_test.dart` reprova os dois.

## 2. Nada mente, apaga ou some

- O que o app não sabe, ele não afirma. Sem sessão, nenhum texto diz “Sincronizado”.
- Controle sem efeito não aparece. Botão que não faz nada é pior que botão ausente.
- Sair com mudança **pergunta**: pela seta, pelo gesto e pelo Voltar do Android. Os três, sempre.
- Remover oferece **Desfazer**, e o arquivo só some quando o aviso fecha. Pergunta antes, só para o que não
  tem volta.
- O que a pessoa já informou chega preenchido na tela seguinte (capo e BPM do evento, no ensaio).
- Mostrar antes de gravar: prévia primeiro, botão que salva depois.
- Falha diz **o que houve e o que fazer**. O texto técnico fica recolhido em “Detalhes técnicos”
  (`AreaDeErro`); nome de classe, função ou caminho nunca vai para a frase.

## 3. O dedo acerta

- Alvo de toque de **48×48 px** ou mais, também em ícone de linha de lista e em controle de partitura.
- Uma vibração leve responde a três toques: avisar a banda, virar de música e aprovar alguém. O que chega
  pela rede não vibra.
- O que se repete fica onde o polegar alcança: embaixo, no celular.
- **Um botão cheio por etapa**, com verbo no nome: “Salvar cifra”, não “OK” nem “Continuar”.
- O que apaga fica longe do que se usa toda hora, e nunca é o maior botão da tela.
- A ação da tela fica à vista sem rolar, inclusive em 375×667 e com o teclado aberto.

## 4. O olho lê de longe

- Texto de **12 px** ou mais em etiqueta e 14 ou mais em leitura. Contraste de **4,5:1**.
- O nome da tela aparece sempre, em 360 px também. O nome da música aparece inteiro.
- Nada cortado e nada rolando de lado em 360 px. Se não coube, a frase está longa ou sobra coisa na tela.
- **Dourado** é acorde, valor musical (tom, BPM, compasso) e aviso. **Verde** é ação e escolha. Dourado nunca é
  botão, e cor nunca é o único sinal. `fontes_do_app_test.dart` reprova texto menor que 12 px e botão dourado.

## 5. As palavras são do músico

- **“Música”** é a peça, **“cifra”** é o texto com acordes. “Obra” só em direito autoral.
  “Palco”, nunca “Modo Palco”; “banda”, nunca “grupo”. `palavras_do_musico_test.dart` reprova as antigas.
- **“Aparelho principal”** e **“Reserva”** são papéis do aparelho. **“Líder”** é função da pessoa. Âncora,
  sucessor, ponte, núcleo e nome de modelo ficam no código e nas ADRs.
- Data por extenso no idioma da pessoa (“domingo, 27 de dezembro”), nunca 2026-12-27.
- Ícone sozinho só quando todo mundo conhece (voltar, fechar, tocar). Os outros têm palavra, e todos têm
  `tooltip`.
- Frase nova entra em português, inglês e espanhol no mesmo commit, só nos ARB, com `pt_PT` e `es_ES` onde a
  forma mudar.

## 6. A navegação não surpreende

- O toque abre **o que foi tocado**: aquela música, aquele evento, e não a lista onde eles estão.
- O primeiro da lista é o que a pessoa quer agora: o próximo evento, a última música aberta.
- Voltar volta um passo. Na raiz, passa pelo Início antes de sair do app.
- **Gosto vira opção em Ajustes**, com o valor atual escrito na linha. *"O usuário decide"*. O padrão tem de
  servir a quem nunca abriu Ajustes.
- **Esconder atrás de um toque, sim; tirar, não.** Ao compactar, o dono quer continuar achando as opções
  (*"só não podemos perder as opções de ouvir as stems"*): o que está em uso fica escrito, e um toque abre as
  outras.

## Peças prontas

Use estas antes de desenhar outra; cada uma já cumpre a regra e tem teste.

| Precisa de | Peça |
|---|---|
| Nome da tela | `NomeDaTela`, dentro de `KentronAppBar(titulo:)` ou de `AppBar(title:)`. Tela de uma música leva o nome dela, com `detalhe` dizendo o que se faz ali |
| Ações na barra | `acoesDaBarra`: ícones na tela larga; no celular, “Mais opções” com o nome escrito |
| Tela de área | `AreaPrincipal`: menu ou barra inferior, e o Voltar que passa pelo Início |
| Sair com mudança | `perguntarAntesDeSair`, chamado de um `PopScope` |
| Cifra | `LinhasDaCifra`: acorde preso à sílaba |
| Cifra que se vira tocando | `CifraDoPalco`: tocar embaixo avança meia página, em cima volta; tecla e pedal também. Na tela larga ela se divide em colunas |
| Botões embaixo da cifra | `RodapeDoPalco`: uma linha; no celular os comandos da banda vão a uma folha |
| Folha durante a música | `abrirFolhaDoPalco`: até 40% da tela, sem escurecer a cifra |
| Preferência de quem toca | `PreferenciasDoPalco`, com o controle em Ajustes, “No palco” |
| Tela que se lê sem tocar no aparelho | `MantemTelaAcesa`, no `State`: a tela não apaga enquanto está aberta |
| Falha que ocupa a tela | `AreaDeErro`: a frase à vista e o texto técnico recolhido |
| Falha no meio da tela ou no rodapé | `FraseDeErro` e `avisarErro`: a frase, e o texto técnico em “Ver detalhe”. Com um diálogo aberto, a falha vai **dentro** dele: o rodapé fica atrás |
| Recusa que a pessoa resolve | `fraseDoNucleo`: diz o que fazer; recusa nova entra ali e em `bridge_test.dart` |
| Arquivo que a pessoa escolheu | `nomeDoArquivo`: só o nome, nunca o caminho |
| Data para ler | `dataPorExtenso`, `diaEMes` e `diaDaSemana` (`core_l10n`); a de um evento, `dataDoEventoPorExtenso` |
| Evento numa lista | `EventoNaLista`; o próximo, em destaque, `CartaoDoProximoEvento` |
| Achar música | `CampoDeBusca` com `buscarMusicas` (sem acento, por nome e artista); o nome vem de `nomeDaMusica` |
| Marcar várias músicas | `ListaParaMarcar`, ou a tela pronta `EscolherMusicasPage`: a ordem do toque é a ordem do evento |
| Trazer uma música | `perguntarOrigemDaMusica`: “O que você tem em mãos?” |
| Texto de cifra que vem de fora | `LeitorDeCifra` (`reconhecerCifra`): acorde em cima da letra ou ChordPro, nunca `parseSong` direto |
| Botão principal embaixo | `KentronRodape` |
| Escolher entre duas ou três opções | `EscolhaEmLinha`: 48 px, a escolhida em verde, e o nome que não cabe diminui em vez de cortar |
| Tocar a gravação numa tela de leitura | `TocadorDaGravacao` com `PlayerEmbaixo`; no teste, `MotorDuble` |
| O som de um acorde | `SomDoAcorde` |
| Há quanto tempo um stem não é ouvido | `UsoDosStems`: só diz “parado” do que o app acompanhou |
| Música ao lado da lista, na tela grande | `MusicaAoLado`, a partir de 1000 px |
| Escolha que fica no aparelho | `lerAjuste` e `gravarAjuste` (`ajuste_local.dart`); no teste, sempre com `raiz` própria |
| Menu ou barra embaixo | `TrocaDeAreaScope`: a pessoa escolhe em Ajustes; a tela não decide |
| Data do último backup | `lerUltimoBackup` com `fraseDoUltimoBackup`: a mesma frase em Backup, Ajustes e Início |
| O que a pessoa abriu por último | `ultimasAbertas` |
| Escolher ou cadastrar gente | `ComunidadePage` e `PessoaPage`: só o nome é obrigatório |
| Convite da banda | `ConvitePage` (QR e mensagem) e `conviteNoTexto`, que acha o convite no meio do texto colado |
| Quem está no palco, com “Seguir” | `BandaNoPalco` na tela; `FaixaDeSeguir` sobre a cifra |
| Fluxo em etapas | `PassosDeFluxo` com `BotoesDoFluxo`: um botão cheio por etapa, embaixo |
| Player do Estudo | `PlayerDoEstudo` embaixo; o que se ajusta de vez em quando, em `PainelDoEstudo` |
| O que mudou entre duas cifras | `mudancasDaCifra` com `frasesDasMudancas`: frase, nunca ChordPro |
| Há quanto tempo | `diaQuePassou`: “Hoje”, “Ontem”, o dia da semana ou a data |
| Resultado de importação | `CartaoDaOrigem` e `LinhaDoResultado`: uma linha por resultado, “Ver” no que falhou; andamento sempre com “Parar” |
| Entregar um arquivo | `entregarArquivo`: a folha do aparelho no celular, “Salvar em…” no computador |
| Escolher uma música só | `EscolherMusicasPage(uma: true)` |
| Texto que se lê de longe | `ajustarEstrofe`: a maior letra em que a estrofe inteira cabe. Quem mede com `TextPainter` usa o mesmo `TextStyle`, com `inherit: false` |
| Papel de alguém na banda | “Aparelho principal”, “Conduz” ou “Reserva”, com a linha que explica; nunca âncora, sucessor ou condutor |

## Como conferir

```bash
cd apps/kentron_app
flutter test medicoes/ux        # cerca de um minuto; telas e ponte reais, acervo inventado
```

Imprime só o que mudou desde 2026-12-24: alvos, textos pequenos, contraste, cortes, altura da cifra, ações por
tarefa e defeitos provados. As fotos ficam em `build/ux/fotos/`. **Abra as fotos:** número não vê desalinho nem
hierarquia ruim. Tela nova ganha uma cena no arquivo da área dela, em `medicoes/ux/`.

| Tamanho | Por quê |
|---|---|
| 375×667 | iPhone 8, o menor aparelho da banda. É onde a tela quebra primeiro |
| 393×851 | o celular de referência da auditoria |
| 360 de largura | o mais estreito que os aceites do E-016 cobram. A cifra vai a 320 |
| 1280×800 e 1440×900 | tablet e notebook, no pedestal ou na mesa |

Confira também com a letra do aparelho em 200%. O instrumento mede e compara, não reprova: o que uma entrega
corrige ganha teste em `test/`, que falha sem a mudança.

## Antes de entregar uma tela

1. Qual achado ou pedido ela atende? Função que não responde a nenhum não entra.
2. Contradiz uma ADR? Emenda do dono antes do código.
3. A cifra perdeu altura? Então a mudança custa mais do que parece.
4. Rodou `medicoes/ux`, olhou as fotos nos dois celulares e anotou o antes e o depois?
5. Nada do que a auditoria listou como bom piorou? São os sete pontos de “O que já está
   bom e deve ficar”, no relatório.
6. O teste falha sem a mudança? Provado, não suposto.
7. Marcou a linha no E-016 e fechou PENDING, CONCLUSION e CHANGELOG?

**Regra nova ou mudança de regra** é do dono: entra aqui com a data e as palavras dele, e emenda a ADR que
contrariar. As dez respostas de 2026-12-25 estão na tabela do E-016.
