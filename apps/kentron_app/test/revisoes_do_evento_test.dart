//! O histórico de revisões do evento da agenda (ADR-0043): o arquivo ao lado
//! (`setlists/<id>.revs`), a integridade que ele confere, os limites e o
//! caminho da banda com a ponte de verdade num diretório temporário.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/revisoes.dart' show ClasseDaRecebida;
import 'package:kentron_app/src/stage/cifras_da_banda.dart';
import 'package:kentron_app/src/stage/cifras_recebidas.dart';
import 'package:kentron_app/src/stage/revisoes_do_evento.dart';

import 'suporte/ponte_real.dart';

const _santo = '{title: Santo}\n{key: C}\n\n[C]Santo, santo\n';
const _quao = '{title: Quão Grande}\n{key: D}\n\n[D]Quão grande\n';

void main() {
  setUpAll(abrirPonteReal);

  late Directory temp;
  late String base;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('kentron-evento-revs-');
    base = temp.path;
  });

  tearDown(() async {
    if (temp.existsSync()) await temp.delete(recursive: true);
  });

  Future<EventoAgenda> criarEvento({
    String dir = '',
    String id = 'domingo',
    String nome = 'Culto de domingo',
    List<String> obras = const <String>['santo'],
  }) async {
    final raiz = dir.isEmpty ? base : dir;
    for (final o in <String>{'santo', ...obras}) {
      if (o == 'santo') {
        final ja = await listarBiblioteca(
          baseDir: raiz,
        ).catchError((Object _) => const <SongSummary>[]);
        if (!ja.any((SongSummary s) => s.id == 'santo')) {
          await salvarNaBiblioteca(
            baseDir: raiz,
            id: 'santo',
            chordpro: _santo,
          );
        }
      } else {
        await salvarNaBiblioteca(baseDir: raiz, id: o, chordpro: _quao);
      }
    }
    return salvarEventoAgenda(
      baseDir: raiz,
      id: id,
      nome: nome,
      data: '2026-12-20',
      tipo: 'culto',
      execucoes: <EntradaAgenda>[
        for (final o in obras)
          EntradaAgenda(songId: o, tom: 'D', atribuicoes: const []),
      ],
      participantes: const <ParticipanteAgenda>[],
    );
  }

  EnvioDeCifra envioDe(
    String texto, {
    String id = 'domingo',
    String autor = 'k-ana',
    String? hash,
    String? pai,
    int n = 1,
  }) => EnvioDeCifra(
    n: n,
    tipo: TipoDeEnvio.evento,
    id: id,
    conteudo: texto,
    autor: autor,
    emMs: 0,
    bytes: texto.length,
    hash: hash,
    pai: pai,
  );

  group('o arquivo do histórico', () {
    test('rev é o sha256 do texto canônico', () {
      expect(
        revDoConteudoDoEvento('abc'),
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      );
    });

    test('grava, lê e recusa id inválido', () async {
      final repo = RepositorioDeRevisoesDoEvento(diretorioBase: base);
      expect(repo.caminho('domingo'), '$base/setlists/domingo.revs');
      expect(() => repo.caminho('../fora'), throwsArgumentError);
      final texto = eventoParaTexto(await criarEvento());
      final rev = revDoConteudoDoEvento(texto);
      final h = HistoricoDoEvento(
        id: 'domingo',
        atual: rev,
        revisoes: <RevisaoDeEvento>[
          RevisaoDeEvento(
            rev: rev,
            texto: texto,
            origem: OrigemDaRevisaoDeEvento.anterior,
          ),
        ],
      );
      await repo.salvar(h);
      expect(File('$base/setlists/domingo.revs').existsSync(), isTrue);
      final lido = await repo.ler('domingo');
      expect(lido!.atual, rev);
      expect(lido.revisoes.single.texto, texto);
      // O leitor de agendas ignora .revs: só o evento aparece.
      expect((await listarAgenda(baseDir: base)).map((e) => e.id), ['domingo']);
    });

    test(
      'texto adulterado, esquema, id, duplicata ou atual ausente não abrem',
      () async {
        final texto = eventoParaTexto(await criarEvento());
        final rev = revDoConteudoDoEvento(texto);
        final bom = HistoricoDoEvento(
          id: 'domingo',
          atual: rev,
          revisoes: <RevisaoDeEvento>[
            RevisaoDeEvento(
              rev: rev,
              texto: texto,
              origem: OrigemDaRevisaoDeEvento.anterior,
            ),
          ],
        );
        Future<void> tentar(Map<String, Object?> json) async {
          final arquivo = File('$base/setlists/domingo.revs');
          arquivo.parent.createSync(recursive: true);
          arquivo.writeAsStringSync(jsonEncode(json));
          await expectLater(
            RepositorioDeRevisoesDoEvento(diretorioBase: base).ler('domingo'),
            throwsA(isA<FormatException>()),
          );
        }

        final adulterado = bom.paraJson();
        (adulterado['revisoes'] as List<dynamic>)[0] = <String, Object?>{
          ...(adulterado['revisoes'] as List<dynamic>)[0]
              as Map<String, Object?>,
          'texto': texto.replaceFirst('Culto', 'Outro'),
        };
        await tentar(adulterado);
        await tentar(<String, Object?>{...bom.paraJson(), 'schema_version': 2});
        await tentar(<String, Object?>{...bom.paraJson(), 'id': 'outro'});
        await tentar(<String, Object?>{...bom.paraJson(), 'atual': '0' * 64});
        final revs = bom.paraJson()['revisoes'] as List<Map<String, Object?>>;
        await tentar(<String, Object?>{
          ...bom.paraJson(),
          'revisoes': <Object?>[revs[0], revs[0]],
        });
      },
    );

    test(
      'os limites poupam a revisão em uso e a cota por autor não expulsa os outros',
      () {
        String rev(String s) => revDoConteudoDoEvento(s);
        const baseTexto = 'base';
        final h = HistoricoDoEvento(
          id: 'domingo',
          atual: rev(baseTexto),
          revisoes: <RevisaoDeEvento>[
            RevisaoDeEvento(
              rev: rev(baseTexto),
              texto: baseTexto,
              origem: OrigemDaRevisaoDeEvento.anterior,
            ),
          ],
        );
        h.registrar(
          RevisaoDeEvento(
            rev: rev('banda-do-beto'),
            texto: 'banda-do-beto',
            origem: OrigemDaRevisaoDeEvento.banda,
            autor: 'beto',
            pendente: true,
          ),
          moveAtual: false,
        );
        for (var i = 0; i < limiteDePendentesPorAutorDoEvento + 3; i++) {
          final texto = 'banda-da-ana-$i';
          h.registrar(
            RevisaoDeEvento(
              rev: rev(texto),
              texto: texto,
              origem: OrigemDaRevisaoDeEvento.banda,
              autor: 'ana',
              pendente: true,
            ),
            moveAtual: false,
          );
        }
        expect(
          h.revisoes.where((r) => r.pendente && r.autor == 'ana').length,
          limiteDePendentesPorAutorDoEvento,
        );
        expect(
          h.revisoes.any((r) => r.autor == 'beto' && r.pendente),
          isTrue,
          reason: 'a cota da Ana não expulsou a pendente do Beto',
        );
        expect(h.buscar(rev(baseTexto)), isNotNull, reason: 'a em uso fica');
        // Muitas revisões locais não passam do teto total; a em uso fica.
        for (var i = 0; i < 30; i++) {
          final texto = 'local-$i';
          h.registrar(
            RevisaoDeEvento(
              rev: rev(texto),
              texto: texto,
              origem: OrigemDaRevisaoDeEvento.local,
            ),
            moveAtual: true,
          );
        }
        expect(h.revisoes.length, lessThanOrEqualTo(limiteDeRevisoesDoEvento));
        expect(h.atualRevisao, isNotNull);
      },
    );
  });

  group('o caminho da banda no evento', () {
    test(
      'o evento recebido fica pendente no histórico e o atual não muda',
      () async {
        final evento = await criarEvento();
        await criarEvento(
          dir: '$base/remetente',
          obras: const <String>['santo', 'quao-grande'],
        );
        final daBanda = await criarEvento(
          dir: '$base/remetente',
          obras: const <String>['santo', 'quao-grande'],
        );
        await salvarNaBiblioteca(
          baseDir: base,
          id: 'quao-grande',
          chordpro: _quao,
        );
        final aplicador = AplicadorDeCifras(diretorioBase: base);
        final r = await aplicador.aplicar(envioDe(eventoParaTexto(daBanda)));
        expect(r.destino, DestinoDoRecebido.retida);
        final h = await RepositorioDeRevisoesDoEvento(
          diretorioBase: base,
        ).ler('domingo');
        expect(h!.revisoes, hasLength(2));
        expect(h.atualRevisao!.texto, eventoParaTexto(evento));
        expect(
          h.revisoes.singleWhere((r) => r.pendente).texto,
          eventoParaTexto(daBanda),
        );
      },
    );

    test('com a opção ligada, a atualização que declara o pai na em uso entra '
        'sozinha; com a opção desligada, fica retida', () async {
      final atual = await criarEvento();
      final textoAtual = eventoParaTexto(atual);
      final revAtual = revDoConteudoDoEvento(textoAtual);
      await salvarNaBiblioteca(
        baseDir: base,
        id: 'quao-grande',
        chordpro: _quao,
      );
      final daBanda = await criarEvento(
        dir: '$base/remetente',
        obras: const <String>['santo', 'quao-grande'],
      );
      final textoBanda = eventoParaTexto(daBanda);
      final envio = envioDe(
        textoBanda,
        hash: revDoConteudoDoEvento(textoBanda),
        pai: revAtual,
      );

      final desligado = AplicadorDeCifras(diretorioBase: base);
      expect(
        (await desligado.aplicar(envio)).destino,
        DestinoDoRecebido.retida,
      );
      // Tira a pendente que a rodada desligada deixou para a ligada receber a
      // mesma atualização do zero.
      await RepositorioDeRevisoesDoEvento(
        diretorioBase: base,
      ).remover('domingo');

      final ligado = AplicadorDeCifras(
        diretorioBase: base,
        aceitarAtualizacao: () async => true,
      );
      final r = await ligado.aplicar(
        envioDe(
          textoBanda,
          hash: revDoConteudoDoEvento(textoBanda),
          pai: revAtual,
          n: 2,
        ),
      );
      expect(r.destino, DestinoDoRecebido.nova);
      expect(r.classe, ClasseDaRecebida.atualizadaSozinha);
      final h = await RepositorioDeRevisoesDoEvento(
        diretorioBase: base,
      ).ler('domingo');
      expect(h!.atualRevisao!.texto, textoBanda);
      expect(h.atualRevisao!.origem, OrigemDaRevisaoDeEvento.banda);
    });

    test('uma edição local do evento entra no histórico como local e a '
        'pendente antiga segue pendente', () async {
      await criarEvento();
      final aplicador = AplicadorDeCifras(diretorioBase: base);
      await salvarNaBiblioteca(
        baseDir: base,
        id: 'quao-grande',
        chordpro: _quao,
      );
      final daBanda = await criarEvento(
        dir: '$base/remetente',
        obras: const <String>['santo', 'quao-grande'],
      );
      final textoBanda = eventoParaTexto(daBanda);
      expect(
        (await aplicador.aplicar(envioDe(textoBanda))).destino,
        DestinoDoRecebido.retida,
      );
      final editado = await criarEvento(nome: 'Culto da noite');
      final r = await aplicador.aplicar(
        envioDe(eventoParaTexto(editado), n: 2),
      );
      expect(r.destino, DestinoDoRecebido.igual);
      final h = await RepositorioDeRevisoesDoEvento(
        diretorioBase: base,
      ).ler('domingo');
      expect(
        h!.revisoes.map((x) => x.origem).toList(),
        containsAll(<OrigemDaRevisaoDeEvento>[
          OrigemDaRevisaoDeEvento.anterior,
          OrigemDaRevisaoDeEvento.local,
          OrigemDaRevisaoDeEvento.banda,
        ]),
      );
      expect(h.atualRevisao!.texto, eventoParaTexto(editado));
      expect(h.revisoes.where((x) => x.pendente), hasLength(1));
    });
  });

  group('fixar, soltar e apagar (ADR-0043)', () {
    test('fixa, solta e apaga sem tocar na em uso nem na fixa', () async {
      final atual = await criarEvento();
      final repo = RepositorioDeRevisoesDoEvento(diretorioBase: base);
      final h = await repo.garantirComEvento(atual, em: '2026-12-18T10:00:00Z');
      final textoLocal = eventoParaTexto(
        await criarEvento(dir: '$base/outro', nome: 'Culto da noite'),
      );
      final revLocal = revDoConteudoDoEvento(textoLocal);
      h.registrar(
        RevisaoDeEvento(
          rev: revLocal,
          texto: textoLocal,
          origem: OrigemDaRevisaoDeEvento.local,
          pai: h.atual,
        ),
        moveAtual: false,
      );
      final textoBanda = eventoParaTexto(
        await criarEvento(dir: '$base/remetente', nome: 'Culto da banda'),
      );
      final revBanda = revDoConteudoDoEvento(textoBanda);
      h.registrar(
        RevisaoDeEvento(
          rev: revBanda,
          texto: textoBanda,
          origem: OrigemDaRevisaoDeEvento.banda,
          autor: 'k-ana',
          pendente: true,
        ),
        moveAtual: false,
      );
      await repo.salvar(h);

      final fixada = await fixarRevisaoDoEvento(
        baseDir: base,
        id: 'domingo',
        rev: revLocal,
        fixa: true,
      );
      expect(fixada.buscar(revLocal)!.fixa, isTrue);
      expect((await repo.ler('domingo'))!.buscar(revLocal)!.fixa, isTrue);

      // A em uso e a fixa não se apagam.
      await expectLater(
        apagarRevisaoDoEvento(baseDir: base, id: 'domingo', rev: h.atual),
        throwsStateError,
      );
      await expectLater(
        apagarRevisaoDoEvento(baseDir: base, id: 'domingo', rev: revLocal),
        throwsStateError,
      );

      final solta = await fixarRevisaoDoEvento(
        baseDir: base,
        id: 'domingo',
        rev: revLocal,
        fixa: false,
      );
      expect(solta.buscar(revLocal)!.fixa, isFalse);
      final apagada = await apagarRevisaoDoEvento(
        baseDir: base,
        id: 'domingo',
        rev: revLocal,
      );
      expect(apagada.buscar(revLocal), isNull);
      expect(apagada.buscar(h.atual), isNotNull);
      expect(apagada.buscar(revBanda), isNotNull);
      // O evento em uso na agenda não mudou.
      expect(
        eventoParaTexto((await listarAgenda(baseDir: base)).single),
        eventoParaTexto(atual),
      );
    });

    test('a fixa não sai pela poda; a em uso também não', () {
      String rev(String s) => revDoConteudoDoEvento(s);
      final h = HistoricoDoEvento(
        id: 'domingo',
        atual: rev('atual'),
        revisoes: <RevisaoDeEvento>[
          RevisaoDeEvento(
            rev: rev('atual'),
            texto: 'atual',
            origem: OrigemDaRevisaoDeEvento.anterior,
          ),
          RevisaoDeEvento(
            rev: rev('fixa'),
            texto: 'fixa',
            origem: OrigemDaRevisaoDeEvento.local,
            fixa: true,
          ),
        ],
      );
      for (var i = 0; i < 30; i++) {
        final texto = 'local-$i';
        h.registrar(
          RevisaoDeEvento(
            rev: rev(texto),
            texto: texto,
            origem: OrigemDaRevisaoDeEvento.local,
          ),
          moveAtual: true,
        );
      }
      expect(h.buscar(rev('fixa')), isNotNull, reason: 'a fixa fica');
      expect(h.atualRevisao, isNotNull);
    });
  });
}
