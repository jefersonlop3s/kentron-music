//! Início, Biblioteca, Agenda, Ajustes e as telas que abrem a partir delas.
//! Como rodar: `medidor.dart`.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/acervo.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/ficha_direitos.dart';
import 'package:kentron_app/src/stage/ficha_de_direitos_page.dart';
import 'package:kentron_app/src/stage/agenda_editor_page.dart';
import 'package:kentron_app/src/stage/agenda_page.dart';
import 'package:kentron_app/src/stage/ajustes_page.dart';
import 'package:kentron_app/src/stage/backup_arquivo.dart';
import 'package:kentron_app/src/stage/backup_page.dart';
import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:kentron_app/src/stage/casar_lote_page.dart';
import 'package:kentron_app/src/stage/comunidade_page.dart';
import 'package:kentron_app/src/stage/ensaio_page.dart';
import 'package:kentron_app/src/stage/evento_da_agenda_page.dart';
import 'package:kentron_app/src/stage/glossario_page.dart';
import 'package:kentron_app/src/stage/home_page.dart';
import 'package:kentron_app/src/stage/importar_agenda_page.dart';
import 'package:kentron_app/src/stage/importar_export_page.dart';
import 'package:kentron_app/src/stage/importar_pasta_page.dart';
import 'package:kentron_app/src/stage/library_page.dart';
import 'package:kentron_app/src/stage/onboarding_page.dart';
import 'package:kentron_app/src/stage/identidade_do_link.dart'
    show ProvedorDeLink;
import 'package:kentron_app/src/stage/referencias_de_musica.dart';
import 'package:kentron_app/src/stage/referencias_por_link_page.dart';
import 'package:kentron_app/src/stage/revisoes_do_evento_page.dart';
import 'package:kentron_app/src/stage/sistemas_de_notacao.dart';
import 'package:kentron_app/src/stage/stems_page.dart';
import 'package:kentron_app/src/stage/ultimas_abertas.dart';
import 'package:kentron_app/src/stage/uso_dos_stems.dart';
import 'package:kentron_app/src/stage/uso_page.dart';
import 'package:material_ui/material_ui.dart';

import '../../test/suporte/xlsx_sintetico.dart';
import 'exemplos.dart';
import 'medidor.dart';

late List<EventoAgenda> _eventos;

Future<void> _lerAgenda(WidgetTester tester) =>
    tester.runAsync(() async => _eventos = await listarAgenda(baseDir: acervo));

EventoAgenda _culto() => _eventos.firstWhere((e) => e.id == culto);

List<ReferenciaDeMusica> _referenciasDeAmostra() => <ReferenciaDeMusica>[
  ReferenciaDeMusica(
    provedor: ProvedorDeLink.youtube,
    id: 'dQw4w9WgXcQ',
    urlCanonica: Uri.parse('https://www.youtube.com/watch?v=dQw4w9WgXcQ'),
    titulo: 'Santo (Ao Vivo)',
    artista: 'Banda X',
    duracaoSegundos: 253,
    fonte: 'YouTube Data API v3',
    versao: 'Ao Vivo',
  ),
  ReferenciaDeMusica(
    provedor: ProvedorDeLink.youtube,
    id: 'abcdefghijk',
    urlCanonica: Uri.parse('https://www.youtube.com/watch?v=abcdefghijk'),
    titulo: 'Outra canção da playlist',
    artista: 'Banda Y',
    duracaoSegundos: 612,
    fonte: 'YouTube Data API v3',
  ),
];

/// Uma cena simples: monta, faz [antes] e fotografa.
void _tela(
  String nome,
  Widget Function() tela,
  Size tamanho, {
  double teclado = 0,
  double texto = 1,
  BandaDaTela? banda,
  Future<void> Function(WidgetTester tester)? antes,
}) => cena(nome, (tester) async {
  await _lerAgenda(tester);
  await montar(
    tester,
    tela(),
    tamanho: tamanho,
    teclado: teclado,
    texto: texto,
    banda: banda,
  );
  await antes?.call(tester);
  await foto(tester, nome);
});

/// Letra inventada, no formato em que os sites a mostram.
const _copiada = '''
Rua da Estação
Banda Inventada

[Verso 1]
G                D/F#
Eu deixei a janela aberta pra ouvir
Em7              C9
Cada vagão leva um pedaço do que fui
''';

/// Três músicas em uso e três paradas há mais de dois meses.
UsoDosStems _usoDosStems() {
  var quando = relogio();
  final uso = UsoDosStems(agora: () => quando);
  for (final (i, dias) in const <int>[0, 12, 30, 74, 81, 90].indexed) {
    quando = relogio().subtract(Duration(days: dias));
    uso.usou('h$i');
  }
  quando = relogio();
  return uso;
}

void main() {
  preparar('telas_da_casa');

  final telas = <String, Widget Function()>{
    'inicio-cheio': () => HomePage(diretorioBase: acervo, relogio: relogio),
    'biblioteca': () => const LibraryPage(),
    'referencias': () => ReferenciasPorLinkPage(
      raiz: raiz,
      carregar: ({raiz}) async => _referenciasDeAmostra(),
      salvar: (lista, {raiz}) async {},
    ),
    'agenda': () => AgendaPage(diretorioBase: acervo, relogio: relogio),
    'evento': () => EventoDaAgendaPage(
      evento: _culto(),
      todosOsEventos: _eventos,
      raiz: raiz,
      diretorioBase: acervo,
      relogio: relogio,
    ),
    'ajustes': () => AjustesPage(raiz: raiz),
    'editor-cheio': () => AgendaEditorPage(
      evento: _culto(),
      diretorioBase: acervo,
      relogio: relogio,
    ),
    'editor-novo': () =>
        AgendaEditorPage(diretorioBase: acervo, relogio: relogio),
    'historico-evento': () => RevisoesDoEventoPage(evento: _culto()),
    'ensaio': () => EnsaioPage(diretorioBase: acervo, relogio: relogio),
    'comunidade': () =>
        ComunidadePage(diretorioBase: acervo, contatos: true, raiz: raiz),
    'backup': () =>
        BackupPage(dirDaBiblioteca: acervo, pastaDeBackups: '$raiz/backups'),
    'stems': () => StemsPage(dirDaBiblioteca: acervo),
    'stems-cheio': () => StemsPage(
      dirDaBiblioteca: acervo,
      relogio: relogio,
      uso: _usoDosStems(),
      selecionar: ({required baseDir}) async => <ItemDeBackupVisto>[
        for (final (i, (nome, mb)) in const <(String, int)>[
          ('Rua da Estação', 212),
          ('Vigília', 198),
          ('Noite de Papel', 190),
          ('Maré de Terra', 184),
          ('Céu do Sul', 176),
          ('Porto do Sul', 171),
        ].indexed)
          ItemDeBackupVisto(
            categoria: 'stem',
            nome: nome,
            caminho: 'stems/h$i',
            bytes: BigInt.from(mb * 1024 * 1024),
          ),
      ],
    ),
    'uso': () => UsoPage(diretorioBase: acervo, relogio: relogio),
    'glossario': () => const GlossarioPage(),
    'importar-pasta': () => ImportarPastaPage(diretorioBase: acervo),
    'importar-export': () => ImportarExportPage(diretorioBase: acervo),
    'casar-lote': () => CasarLotePage(diretorioBase: acervo),
  };
  const tamanhos = <String, Size>{
    'cel': redmi,
    'i8': iphone8,
    'tab': tablet,
    'mac': macbook,
  };
  const emQuatro = <String>{
    'inicio-cheio',
    'biblioteca',
    'referencias',
    'agenda',
    'evento',
    'ajustes', //
  };
  const soNoCelular = <String>{'editor-novo', 'historico-evento'};
  for (final tela in telas.entries) {
    for (final t in tamanhos.entries) {
      final mede =
          t.key == 'cel' ||
          emQuatro.contains(tela.key) ||
          (t.key == 'mac' && !soNoCelular.contains(tela.key));
      if (mede) _tela('${tela.key}-${t.key}', tela.value, t.value);
    }
  }
  // O Início de quem conduz, com um pedido e duas músicas abertas antes.
  for (final t in tamanhos.entries) {
    _tela(
      'inicio-esperando-${t.key}',
      () => HomePage(
        diretorioBase: acervo,
        relogio: relogio,
        abertas: UltimasAbertas()
          ..abriu(
            _eventos.first.execucoes.last.songId,
            quando: relogio().subtract(const Duration(days: 1)),
          )
          ..abriu(
            rua,
            quando: relogio(),
            estudoEm: const Duration(seconds: 72),
          ),
      ),
      t.value,
      banda: bandaDeExemplo(),
    );
  }

  // A tela inteira, sem rolar.
  for (final (nome, altura) in <(String, double)>[
    ('evento', 1500),
    ('editor-cheio', 6200),
    ('ajustes', 3600),
    ('backup', 1800),
  ]) {
    _tela('$nome-longa-cel', telas[nome]!, Size(393, altura));
  }

  // ── Backup ───────────────────────────────────────────────────────────────
  // O fim do backup: cancelou “Salvar em…”, ou a cópia foi para outro app.
  for (final (nome, destino) in <(String, DestinoDaCopia?)>[
    ('so-aqui', null),
    ('com-copia', (caminho: null)),
  ]) {
    for (final t in tamanhos.entries) {
      _tela(
        'backup-$nome-${t.key}',
        () => BackupPage(
          dirDaBiblioteca: acervo,
          pastaDeBackups: '$raiz/backups-da-cena',
          selecionar: ({required String baseDir}) async => <ItemDeBackupVisto>[
            for (final (categoria, caminho, nome) in const [
              ('texto', 'rua', 'Rua da Estação'),
              ('agenda', 'setlists/domingo.json', 'Domingo de manhã'),
              ('pessoas', 'comunidade.json', 'Ana, Beto, Caio'),
            ])
              ItemDeBackupVisto(
                categoria: categoria,
                nome: nome,
                caminho: caminho,
                bytes: BigInt.from(2048),
              ),
          ],
          criar:
              ({
                required String baseDir,
                required String destino,
                required List<String> marcados,
              }) async => ResumoDoBackupVisto(
                arquivos: 3,
                bytes: BigInt.from(6144),
                criadoEm: '2026-12-24T00:00:00Z',
              ),
          salvarCopia:
              ({required String arquivo, required String nome}) async =>
                  destino,
        ),
        t.value,
        antes: (tester) async {
          await tocar(tester, find.byKey(const Key('backup-fazer')));
        },
      );
    }
  }

  // ── Início ───────────────────────────────────────────────────────────────
  _tela('inicio-vazio-cel', () => HomePage(diretorioBase: vazio), redmi);
  Widget comFalha() => HomePage(
    diretorioBase: acervo,
    carregarBiblioteca: ({required String baseDir}) async =>
        throw StateError('índice ilegível: library.json linha 1'),
    carregarAgenda: ({required String baseDir}) async =>
        throw StateError('agenda ilegível'),
  );
  // A falha na tela e no rodapé (F0.12): a frase, e o texto técnico no toque.
  final repetir = <String, Widget Function()>{
    'inicio-erro': comFalha,
    'aviso-erro': () => AjustesPage(
      raiz: raiz,
      salvarAceitaAtualizacaoDaBanda: (_) async =>
          throw StateError('disco cheio: ajustes.json'),
    ),
  };
  for (final MapEntry(key: nome, value: tela) in repetir.entries) {
    Future<void> falhar(WidgetTester t) async {
      if (nome != 'aviso-erro') return;
      final chip = find.byKey(const Key('ajustes-banda-aceita-atualizacao'));
      await t.scrollUntilVisible(
        chip,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      // Longe da barra de baixo, para o toque cair no interruptor.
      await Scrollable.ensureVisible(t.element(chip), alignment: 0.4);
      await assentar(t);
      await tocar(t, chip);
    }

    for (final t in tamanhos.entries) {
      _tela('$nome-${t.key}', tela, t.value, antes: falhar);
    }
    _tela(
      '$nome-letra-200',
      tela,
      const Size(360, 640),
      texto: 2,
      antes: falhar,
    );
  }
  _tela(
    'erro-detalhe-cel',
    comFalha,
    redmi,
    antes: (t) => tocar(t, find.byKey(const Key('erro-ver-detalhe')).first),
  );
  _tela(
    'menu-cel',
    telas['inicio-cheio']!,
    redmi,
    antes: (t) => tocar(t, find.byType(DrawerButton)),
  );

  // ── Ficha de direitos (E-016 GAPs) ───────────────────────────────────────
  Widget fichaDeDireitos() => FichaDeDireitosPage(
    titulo: 'Rua da Estação',
    id: rua,
    diretorioBase: acervo,
    carregar: ({required baseDir, required id, required anoCorrente}) async =>
        const FichaDeDireitos(
          autor: 'John Newton',
          anoObra: 1779,
          autorMorte: 1807,
          base: 'hinário',
          veredito: 'domínio público (vida de John Newton (1807) + 70 anos)',
          publica: true,
        ),
    salvar:
        ({
          required baseDir,
          required id,
          required dados,
          required anoCorrente,
        }) async => const FichaDeDireitos(publica: false),
  );
  for (final (nome, tamanho, texto) in <(String, Size, double)>[
    ('cel', redmi, 1),
    ('i8', iphone8, 1),
    ('360', const Size(360, 640), 1),
    ('cel-t20', redmi, 2),
  ]) {
    _tela('ficha-direitos-$nome', fichaDeDireitos, tamanho, texto: texto);
  }

  // ── Biblioteca ───────────────────────────────────────────────────────────
  Future<void> ateOFim(WidgetTester t) async {
    await t.drag(find.byType(ListView).first, const Offset(0, -6000));
    await assentar(t);
  }

  Future<void> menuDaObra(WidgetTester t) =>
      tocar(t, find.byIcon(Icons.more_vert).at(1));

  _tela(
    'biblioteca-vazia-cel',
    () => LibraryPage(
      raiz: '$raiz/vazia',
      listar: ({required String baseDir}) async => const [],
    ),
    redmi,
  );
  for (final (nome, antes) in <(String, Future<void> Function(WidgetTester))>[
    ('fim', ateOFim),
    ('mais', (t) => tocar(t, find.byIcon(Icons.add).first)),
    ('menu-da-obra', menuDaObra),
    ('filtro', (t) => tocar(t, find.byKey(const Key('biblioteca-filtrar')))),
    ('ordenar', (t) => tocar(t, find.byKey(const Key('biblioteca-ordenar')))),
    (
      'colar',
      (t) async {
        await tocar(t, find.byIcon(Icons.add).first);
        await tocar(t, find.text('Uma cifra copiada').last);
      },
    ),
    (
      'colar-cheia',
      (t) async {
        await tocar(t, find.byIcon(Icons.add).first);
        await tocar(t, find.text('Uma cifra copiada').last);
        await t.enterText(find.byKey(const Key('colar-texto')), _copiada);
        await t.pump(const Duration(milliseconds: 400));
        await assentar(t);
      },
    ),
    (
      'virou-pagina',
      (t) async {
        await ateOFim(t);
        await tocar(
          t,
          find
              .byWidgetPredicate(
                (w) => w is IconButton && '${w.key}'.contains('-proxima'),
              )
              .first,
        );
      },
    ),
  ]) {
    _tela(
      'biblioteca-$nome-cel',
      () => const LibraryPage(),
      redmi,
      antes: antes,
    );
  }
  for (final (nome, tamanho, teclado) in <(String, Size, double)>[
    ('cel', redmi, 0),
    ('cel-teclado', redmi, 300),
    ('i8', iphone8, 0),
  ]) {
    _tela(
      'biblioteca-editar-dados-$nome',
      () => const LibraryPage(),
      tamanho,
      teclado: teclado,
      antes: (t) async {
        await menuDaObra(t);
        await tocar(t, find.textContaining('ditar dados').first);
      },
    );
  }
  // Remove de verdade, e devolve: o acervo é o mesmo nas outras cenas.
  cena('biblioteca-remover-cel', (tester) async {
    await montar(
      tester,
      LibraryPage(
        carregarAgenda: ({required String baseDir}) async => const [],
      ),
      tamanho: redmi,
    );
    await menuDaObra(tester);
    await tocar(tester, find.text('Remover'));
    await foto(tester, 'biblioteca-remover-cel');
    await tocar(tester, find.text('Desfazer'));
  });
  cena('biblioteca-em-evento-cel', (tester) async {
    await _lerAgenda(tester);
    final execucao = _culto().execucoes.first;
    await montar(
      tester,
      LibraryPage(
        listar: ({required String baseDir}) async => <SongSummary>[
          ...(await listarBiblioteca(
            baseDir: baseDir,
          )).where((obra) => obra.id == execucao.songId),
        ],
      ),
      tamanho: redmi,
    );
    await tocar(tester, find.byIcon(Icons.more_vert).first);
    await tocar(tester, find.text('Remover'));
    await foto(tester, 'biblioteca-em-evento-cel');
  });

  // ── Agenda, evento e pessoas ─────────────────────────────────────────────
  _tela(
    'agenda-vazia-cel',
    () => AgendaPage(
      diretorioBase: acervo,
      carregarAgenda: (_) async => const <EventoAgenda>[],
      relogio: relogio,
    ),
    redmi,
  );
  _tela(
    'agenda-repetir-cel',
    telas['agenda']!,
    redmi,
    antes: (t) async {
      await tocar(t, find.byKey(const Key('agenda-mais')));
      await tocar(t, find.text('Repetir um evento'));
    },
  );
  _tela(
    'editor-adicionar-cel',
    telas['editor-novo']!,
    redmi,
    antes: (t) async {
      final adicionar = find.text('Adicionar músicas');
      await t.scrollUntilVisible(
        adicionar,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tocar(t, adicionar);
    },
  );
  _tela(
    'editor-musica-aberta-cel',
    telas['editor-cheio']!,
    redmi,
    antes: (t) => tocar(t, find.text('Rua da Estação')),
  );
  _tela(
    'editor-quem-toca-cel',
    telas['editor-cheio']!,
    redmi,
    antes: (t) => tocar(t, find.byKey(const Key('agenda-quem-toca'))),
  );
  _tela(
    'editor-funcoes-cel',
    telas['editor-cheio']!,
    redmi,
    antes: (t) async {
      await tocar(t, find.byKey(const Key('agenda-quem-toca')));
      await tocar(t, find.byKey(const Key('agenda-funcoes-1')));
    },
  );
  // A tabela de funções e o perfil de cada um (E-012 B1).
  for (final (nome, tamanho, texto) in <(String, Size, double)>[
    ('cel', redmi, 1),
    ('i8', iphone8, 1),
    ('360', const Size(360, 740), 1),
    ('mac', macbook, 1),
    ('cel-t20', redmi, 2),
  ]) {
    _tela(
      'funcoes-$nome',
      telas['comunidade']!,
      tamanho,
      texto: texto,
      antes: (t) async {
        await t.ensureVisible(find.text('Funções'));
        await tocar(t, find.text('Funções'));
      },
    );
    _tela(
      'pessoa-$nome',
      telas['comunidade']!,
      tamanho,
      texto: texto,
      antes: (t) => tocar(t, find.text('Bruno')),
    );
  }
  for (final (nome, chave) in <(String, String)>[
    ('nova', 'comunidade-adicionar-funcao'),
    ('em-uso', 'funcao-voz'),
  ]) {
    _tela(
      'funcao-$nome-i8',
      telas['comunidade']!,
      iphone8,
      antes: (t) async {
        await tocar(t, find.text('Funções'));
        await tocar(t, find.byKey(Key(chave)));
      },
    );
  }
  _tela(
    'ajustes-ver-no-palco-cel',
    telas['ajustes']!,
    redmi,
    antes: (t) async {
      final linha = find.byKey(const Key('ajustes-ver-no-palco'));
      await t.scrollUntilVisible(
        linha,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tocar(t, linha);
    },
  );
  cena('importar-agenda-cel', (tester) async {
    await tester.runAsync(
      () => gerarPacoteDaAgendaNoNucleo(
        baseDir: acervo,
        eventoId: culto,
        destino: '$raiz/culto.zip',
      ),
    );
    await montar(
      tester,
      ImportarAgendaPage(arquivo: '$raiz/culto.zip', diretorioBase: vazio),
      tamanho: redmi,
    );
    await foto(tester, 'importar-agenda-cel');
  });
  _tela(
    'comunidade-pessoa-cel',
    telas['comunidade']!,
    redmi,
    antes: (t) =>
        tocar(t, find.byKey(const Key('comunidade-adicionar-pessoa'))),
  );
  _tela(
    'comunidade-pessoa-mais-i8',
    telas['comunidade']!,
    iphone8,
    antes: (t) async {
      await tocar(t, find.text('Bruno'));
      final mais = find.byKey(const Key('pessoa-mais'));
      await t.scrollUntilVisible(
        mais,
        100,
        scrollable: find.byType(Scrollable).first,
      );
      await tocar(t, mais);
    },
  );
  _tela(
    'comunidade-formacao-cel',
    telas['comunidade']!,
    redmi,
    antes: (t) async {
      await tocar(t, find.textContaining('Formações ·'));
      await tocar(t, find.text('Domingo'));
    },
  );

  // ── Resultados das importações em lote ───────────────────────────────────
  _tela(
    'casar-lote-resultado-cel',
    () => CasarLotePage(
      diretorioBase: acervo,
      escolherPasta: () async => '/Musicas/Baixadas',
      casar: ({required String baseDir, required String pasta}) async =>
          const <CasamentoDeAudio>[
            CasamentoDeAudio(
              arquivo: '/Musicas/Baixadas/Rua da Estacao.m4a',
              obraId: rua,
              obraTitulo: 'Rua da Estação',
              situacao: 'nome_e_duracao',
              duracaoArquivoS: 214,
              duracaoObraS: 214,
              motivo: 'nome e duração batem',
            ),
            CasamentoDeAudio(
              arquivo: '/Musicas/Baixadas/Mare de Terra (ao vivo).m4a',
              obraId: 'obra-133',
              obraTitulo: 'Maré de Terra',
              situacao: 'so_nome',
              duracaoArquivoS: 301,
              motivo: 'só o nome bate',
            ),
            CasamentoDeAudio(
              arquivo: '/Musicas/Baixadas/Faixa 07.m4a',
              situacao: 'sem_obra',
              duracaoArquivoS: 190,
              motivo: 'nenhuma obra com esse nome',
            ),
          ],
    ),
    redmi,
    antes: (t) => tocar(t, find.byType(FilledButton).first),
  );
  _tela(
    'importar-pasta-resultado-cel',
    () => ImportarPastaPage(
      diretorioBase: acervo,
      escolherPasta: () async => '/Musicas/Ensaios 2026',
      contar: ({required String origem}) async => 49,
      importar:
          ({
            required String baseDir,
            required String origem,
            required ModoDeImportacao modo,
            required String pedido,
          }) => Stream<ProgressoDaImportacao>.value(
            const ProgressoDaImportacao(
              atual: 0,
              total: 49,
              nome: '',
              resumo: ResumoDaImportacao(
                pastaPadrao: '/Musicas/Kentron',
                importadas: 42,
                repetidas: 6,
                copiadas: 0,
                movidas: 0,
                falhas: 1,
                total: 49,
                parada: false,
                erros: <ArquivoComFalha>[
                  ArquivoComFalha(
                    nome: 'Faixa 07.opus',
                    formatoRecusado: true,
                    motivo: 'formato não reconhecido',
                  ),
                ],
              ),
            ),
          ),
    ),
    redmi,
    antes: (t) async {
      await tocar(t, find.byType(FilledButton));
      await tocar(t, find.byType(FilledButton));
    },
  );
  _tela(
    'importar-pasta-andamento-cel',
    () => ImportarPastaPage(
      diretorioBase: acervo,
      escolherPasta: () async => '/Musicas/Ensaios 2026',
      contar: ({required String origem}) async => 42,
      importar:
          ({
            required String baseDir,
            required String origem,
            required ModoDeImportacao modo,
            required String pedido,
          }) =>
              (StreamController<ProgressoDaImportacao>()..add(
                    const ProgressoDaImportacao(
                      atual: 18,
                      total: 42,
                      nome: 'Rio de Quinta',
                    ),
                  ))
                  .stream,
    ),
    redmi,
    antes: (t) async {
      await tocar(t, find.byType(FilledButton));
      await tocar(t, find.byType(FilledButton));
    },
  );
  _tela(
    'importar-export-previa-cel',
    () => ImportarExportPage(
      diretorioBase: acervo,
      escolherArquivo: () async =>
          (caminho: '/Musicas/repertorio.xlsx', nome: 'repertorio.xlsx'),
      lerArquivo: (_) async => xlsxSintetico(
        cabecalhos: const <String>[
          'Música',
          'Cantor',
          'Tom',
          'Andamento',
          'Ouvir',
          'Cor',
        ],
        linhas: const <List<String>>[
          <String>['Janela Azul', 'Ana', 'G', '96', 'https://youtu.be/x', ''],
          <String>['Fim de Tarde', 'Bia', 'H7x', '72', '', 'verde'],
          <String>['Vento Leste', 'Bia', 'Dm', 'lento', '', ''],
        ],
      ),
      listar: ({required String baseDir}) async => const <SongSummary>[],
    ),
    redmi,
    antes: (t) => tocar(t, find.byType(FilledButton)),
  );

  // ── Primeiro uso, três passos ────────────────────────────────────────────
  for (final t in tamanhos.entries.where((t) => t.key != 'tab')) {
    cena('primeiro-uso-${t.key}', (tester) async {
      await montar(
        tester,
        OnboardingPage(
          raiz: (Directory('$raiz/primeiro-uso')..createSync()).path,
          diretorioBase: vazio,
          carregarSistemaInicial: () async => SistemaDeNotacao.common,
          salvarSistemaEscolhido: (_) async {},
          salvarConcluido: () async {},
        ),
        tamanho: t.value,
      );
      await foto(tester, 'primeiro-uso-${t.key}-1');
      await tocar(tester, find.byKey(const Key('onboarding-montarRepertorio')));
      await foto(tester, 'primeiro-uso-${t.key}-2');
    });
  }
}
