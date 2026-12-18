//! A decisão do músico sobre uma cifra (ou evento) **retida** (ADR-0039 §5):
//! usar a da banda guarda a dele **antes** numa cópia e só então troca, mantendo
//! a gravação vinculada; manter a dele não grava nada e a mesma versão da banda
//! não volta a perguntar. Sobre a ponte e a biblioteca de verdade, num diretório
//! temporário; a caixa é a própria `CaixaDeCifras`, sem rede.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/revisoes.dart';
import 'package:kentron_app/src/stage/cifras_da_banda.dart';
import 'package:kentron_app/src/stage/cifras_recebidas.dart';
import 'package:kentron_app/src/stage/cifras_sincronizadas.dart';
import 'package:kentron_app/src/stage/revisoes_do_evento.dart';

import 'suporte/ponte_real.dart';

const _santo =
    '{title: Santo}\n{artist: Autor}\n{lyrics_source: hinário do grupo}\n'
    '{lyrics_scope: grupo}\n{key: C}\n\n[C]Santo, santo, [G]santo\n';
const _outro = '{title: Santo}\n{key: D}\n\n[D]Santo, santo\n';
const _terceiro = '{title: Santo}\n{key: E}\n\n[E]Santo, santo, santo\n';
const _quao = '{title: Quão Grande}\n{key: D}\n\n[D]Quão grande\n';
const _sufixo = '(a minha)';

EnvioDeCifra _envio(
  TipoDeEnvio tipo,
  String id,
  String conteudo, {
  int n = 1,
  String autor = 'k-ana',
}) => EnvioDeCifra(
  n: n,
  tipo: tipo,
  id: id,
  conteudo: conteudo,
  autor: autor,
  emMs: 0,
  bytes: conteudo.length,
);

/// Uma caixa que o teste conversa **como um membro**.
class _Conversa implements FonteDeCifras {
  _Conversa(this.caixa);

  CaixaDeCifras caixa;
  final String autor = 'k-eu';

  @override
  Future<RespostaDaLista> listar({required int desde}) async =>
      RespostaDaLista.ler(
        caixa.responder(
          autor: autor,
          pedido: PedidoDaCaixa.listar(desde: desde),
        ),
      )!;

  @override
  Future<EnvioDeCifra?> pedir(int n) async => RespostaDoItem.ler(
    caixa.responder(
      autor: autor,
      pedido: PedidoDaCaixa.pedir(n: n),
    ),
  )!.item;
}

void main() {
  setUpAll(abrirPonteReal);

  late Directory raiz;
  late String remetente;
  late String receptor;
  late AplicadorDeCifras aplicador;

  setUp(() async {
    raiz = await Directory.systemTemp.createTemp('cifra-retida-');
    remetente = (await Directory('${raiz.path}/remetente').create()).path;
    receptor = (await Directory('${raiz.path}/receptor').create()).path;
    aplicador = AplicadorDeCifras(diretorioBase: receptor);
  });

  tearDown(() async {
    await raiz.delete(recursive: true);
  });

  /// O texto que o remetente mandaria: o que a biblioteca dele devolve.
  Future<String> textoDoRemetente(String id, String cho) async {
    await salvarNaBiblioteca(baseDir: remetente, id: id, chordpro: cho);
    return carregarDaBiblioteca(baseDir: remetente, id: id);
  }

  Future<String> meu(String id) =>
      carregarDaBiblioteca(baseDir: receptor, id: id);

  Future<List<String>> idsDoReceptor() async => (await listarBiblioteca(
    baseDir: receptor,
  )).map((SongSummary o) => o.id).toList()..sort();

  group('a obra: usar a da banda', () {
    test('põe a da banda em uso e a do músico continua no histórico, sem '
        'cópia', () async {
      await salvarNaBiblioteca(
        baseDir: receptor,
        id: 'santo',
        chordpro: _outro,
      );
      final dele = await meu('santo');
      final texto = await textoDoRemetente('santo', _santo);
      expect(texto, isNot(dele), reason: 'a pré-condição do teste');

      final d = await aplicador.usarDaBanda(
        _envio(TipoDeEnvio.obra, 'santo', texto),
        sufixoDaCopia: _sufixo,
      );

      expect(d.resultado, ResultadoDaTroca.trocada);
      expect(d.copia, isNull, reason: 'a obra não tem mais cópia "-minha"');
      expect(
        await meu('santo'),
        texto,
        reason: 'byte a byte: o que a banda mandou é o que ficou',
      );
      expect(await idsDoReceptor(), <String>['santo']);
      final h = await listarRevisoesDaCifra(baseDir: receptor, id: 'santo');
      expect(h.revisoes, hasLength(2), reason: 'a dele e a da banda');
      final daBanda = h.revisoes.firstWhere((RevisaoDaCifra r) => r.emUso);
      expect(daBanda.origem, OrigemDaCifra.banda);
      expect(daBanda.autor, 'k-ana', reason: 'a chave do par que mandou');
      expect(daBanda.pendente, isFalse, reason: 'o músico decidiu');
      final dela = h.revisoes.firstWhere((RevisaoDaCifra r) => !r.emUso);
      expect(
        (await lerRevisaoDaCifra(
          baseDir: receptor,
          id: 'santo',
          rev: dela.rev,
        )),
        contains('{key: D}'),
        reason: 'a cifra dele está lá, a um toque de distância',
      );
    });

    test('depois da troca o aparelho tem exatamente a da banda: a próxima '
        'rodada a vê como igual, não como retida', () async {
      await salvarNaBiblioteca(
        baseDir: receptor,
        id: 'santo',
        chordpro: _outro,
      );
      final envio = _envio(
        TipoDeEnvio.obra,
        'santo',
        await textoDoRemetente('santo', _santo),
      );
      await aplicador.usarDaBanda(envio, sufixoDaCopia: _sufixo);
      final r = await aplicador.aplicar(envio);
      expect(r.destino, DestinoDoRecebido.igual);
    });

    test('a origem e o escopo da letra da banda chegam, e a gravação que o '
        'músico tinha na obra continua vinculada', () async {
      final audio = File('${raiz.path}/espelhos.wav')
        ..writeAsBytesSync(List<int>.generate(1024, (int i) => i % 256));
      final dele = await salvarGravacaoNaBiblioteca(
        baseDir: receptor,
        caminhoAudio: audio.path,
        titulo: 'Espelhos',
        tom: 'D',
        rotulo: null,
      );
      expect(dele.temGravacao, isTrue, reason: 'a pré-condição do teste');
      final texto = await textoDoRemetente(
        dele.id,
        '{title: Espelhos}\n{lyrics_scope: grupo}\n{key: E}\n\n[E]Espelhos\n',
      );
      expect(texto, isNot(await meu(dele.id)));

      final d = await aplicador.usarDaBanda(
        _envio(TipoDeEnvio.obra, dele.id, texto),
        sufixoDaCopia: _sufixo,
      );

      expect(d.resultado, ResultadoDaTroca.trocada);
      final depois = await meu(dele.id);
      expect(depois, texto);
      expect(depois, contains('lyrics_scope'));
      final gravacao = await gravacaoDaVersao(
        baseDir: receptor,
        versaoId: dele.id,
      );
      expect(gravacao, isNotNull, reason: 'a troca não pode soltar o áudio');
      expect(gravacao!.caminho, audio.path);
      final lista = await listarBiblioteca(baseDir: receptor);
      expect(
        lista.firstWhere((SongSummary o) => o.id == dele.id).temGravacao,
        isTrue,
      );
    });

    test('uma obra importada de MusicXML segue abrindo depois da troca; o '
        'que acontece com o arquivo da partitura fica medido aqui', () async {
      const partitura = '''<?xml version="1.0" encoding="UTF-8"?>
<score-partwise version="4.0">
  <work><work-title>Santo</work-title></work>
  <part-list><score-part id="P1"><part-name>Melodia</part-name></score-part></part-list>
  <part id="P1"><measure number="1">
    <attributes><divisions>1</divisions><key><fifths>0</fifths></key>
      <time><beats>4</beats><beat-type>4</beat-type></time></attributes>
    <harmony><root><root-step>C</root-step></root><kind>major</kind></harmony>
    <note><pitch><step>C</step><octave>4</octave></pitch><duration>4</duration></note>
  </measure></part>
</score-partwise>''';
      await salvarMusicxmlNaBiblioteca(
        baseDir: receptor,
        id: 'santo',
        fonte: partitura,
      );
      final arquivo = File('$receptor/santo/score.musicxml');
      expect(arquivo.existsSync(), isTrue, reason: 'a pré-condição do teste');
      final texto = await textoDoRemetente('santo', _santo);
      expect(texto, isNot(await meu('santo')));

      final d = await aplicador.usarDaBanda(
        _envio(TipoDeEnvio.obra, 'santo', texto),
        sufixoDaCopia: _sufixo,
      );

      expect(d.resultado, ResultadoDaTroca.trocada, reason: 'erro=${d.erro}');
      expect(await meu('santo'), texto, reason: 'a obra segue abrindo');
      // A troca só move a cifra em uso: a partitura segue onde estava, e não há
      // cópia da obra para ela ficar para trás.
      expect(arquivo.existsSync(), isTrue);
      expect(await idsDoReceptor(), <String>['santo']);
    });

    test('quando o aparelho já tem exatamente a da banda, nada é trocado nem '
        'copiado', () async {
      final texto = await textoDoRemetente('santo', _santo);
      await aplicador.aplicar(_envio(TipoDeEnvio.obra, 'santo', texto));
      final d = await aplicador.usarDaBanda(
        _envio(TipoDeEnvio.obra, 'santo', texto),
        sufixoDaCopia: _sufixo,
      );
      expect(d.resultado, ResultadoDaTroca.jaIgual);
      expect(d.copia, isNull);
      expect(await idsDoReceptor(), <String>['santo']);
    });

    test('se o músico já não tem a obra, a da banda entra como nova e não '
        'há o que guardar', () async {
      final texto = await textoDoRemetente('santo', _santo);
      final d = await aplicador.usarDaBanda(
        _envio(TipoDeEnvio.obra, 'santo', texto),
        sufixoDaCopia: _sufixo,
      );
      expect(d.resultado, ResultadoDaTroca.trocada);
      expect(d.copia, isNull);
      expect(await idsDoReceptor(), <String>['santo']);
      expect(await meu('santo'), texto);
    });

    test('uma obra "-minha" que o músico já tem não é tocada: não há cópia '
        'para pisar', () async {
      await salvarNaBiblioteca(
        baseDir: receptor,
        id: 'santo',
        chordpro: _outro,
      );
      await salvarNaBiblioteca(
        baseDir: receptor,
        id: 'santo-minha',
        chordpro: _quao,
      );
      final quao = await meu('santo-minha');
      final d = await aplicador.usarDaBanda(
        _envio(
          TipoDeEnvio.obra,
          'santo',
          await textoDoRemetente('santo', _santo),
        ),
        sufixoDaCopia: _sufixo,
      );
      expect(d.resultado, ResultadoDaTroca.trocada);
      expect(d.copia, isNull);
      expect(await meu('santo-minha'), quao, reason: 'a outra obra não mudou');
      expect(await idsDoReceptor(), <String>['santo', 'santo-minha']);
    });

    test('um id no limite de tamanho troca do mesmo jeito', () async {
      final longo = 'a' * 96;
      await salvarNaBiblioteca(baseDir: receptor, id: longo, chordpro: _outro);
      final texto = await textoDoRemetente(longo, _santo);
      final d = await aplicador.usarDaBanda(
        _envio(TipoDeEnvio.obra, longo, texto),
        sufixoDaCopia: _sufixo,
      );
      expect(d.resultado, ResultadoDaTroca.trocada);
      expect(await meu(longo), texto);
      expect(await idsDoReceptor(), <String>[longo]);
    });

    test('se a troca falha, a cifra do músico segue em uso e a da banda '
        'fica no histórico, esperando', () async {
      await salvarNaBiblioteca(
        baseDir: receptor,
        id: 'santo',
        chordpro: _outro,
      );
      final dele = await meu('santo');
      final falho = AplicadorDeCifras(
        diretorioBase: receptor,
        usarRevisao: ({required baseDir, required id, required rev}) =>
            throw StateError('disco cheio'),
      );
      final d = await falho.usarDaBanda(
        _envio(
          TipoDeEnvio.obra,
          'santo',
          await textoDoRemetente('santo', _santo),
        ),
        sufixoDaCopia: _sufixo,
      );
      expect(d.resultado, ResultadoDaTroca.falhou);
      expect(d.erro, contains('disco cheio'));
      expect(await meu('santo'), dele);
      final h = await listarRevisoesDaCifra(baseDir: receptor, id: 'santo');
      expect(h.revisoes, hasLength(2));
      expect(
        h.revisoes.where((RevisaoDaCifra r) => r.pendente),
        hasLength(1),
        reason: 'a da banda segue esperando a decisão',
      );
    });

    test('se a cifra da banda não se grava, nada é trocado', () async {
      await salvarNaBiblioteca(
        baseDir: receptor,
        id: 'santo',
        chordpro: _outro,
      );
      final dele = await meu('santo');
      final falho = AplicadorDeCifras(
        diretorioBase: receptor,
        receber:
            ({
              required baseDir,
              required id,
              required chordpro,
              required autor,
              hash,
              pai,
              required aceitarAtualizacao,
            }) => throw StateError('sem espaço'),
      );
      final d = await falho.usarDaBanda(
        _envio(
          TipoDeEnvio.obra,
          'santo',
          await textoDoRemetente('santo', _santo),
        ),
        sufixoDaCopia: _sufixo,
      );
      expect(d.resultado, ResultadoDaTroca.falhou);
      expect(d.copia, isNull);
      expect(await meu('santo'), dele);
      expect(await idsDoReceptor(), <String>['santo']);
    });

    test('usar a mesma cifra da banda duas vezes não duplica nada no '
        'histórico', () async {
      await salvarNaBiblioteca(
        baseDir: receptor,
        id: 'santo',
        chordpro: _outro,
      );
      final envio = _envio(
        TipoDeEnvio.obra,
        'santo',
        await textoDoRemetente('santo', _santo),
      );
      await aplicador.usarDaBanda(envio, sufixoDaCopia: _sufixo);
      final segunda = await aplicador.usarDaBanda(
        envio,
        sufixoDaCopia: _sufixo,
      );
      expect(segunda.resultado, ResultadoDaTroca.jaIgual);
      final h = await listarRevisoesDaCifra(baseDir: receptor, id: 'santo');
      expect(h.revisoes, hasLength(2));
    });

    test(
      'um id que escaparia da pasta é recusado antes de tocar o disco',
      () async {
        final d = await aplicador.usarDaBanda(
          _envio(TipoDeEnvio.obra, '../fora', _santo),
          sufixoDaCopia: _sufixo,
        );
        expect(d.resultado, ResultadoDaTroca.falhou);
        expect(await idsDoReceptor().catchError((_) => <String>[]), isEmpty);
        expect(Directory('${raiz.path}/fora').existsSync(), isFalse);
      },
    );

    test(
      'um texto que não é cifra é recusado, e a do músico não muda',
      () async {
        await salvarNaBiblioteca(
          baseDir: receptor,
          id: 'santo',
          chordpro: _outro,
        );
        final dele = await meu('santo');
        final d = await aplicador.usarDaBanda(
          _envio(TipoDeEnvio.obra, 'santo', '   '),
          sufixoDaCopia: _sufixo,
        );
        expect(d.resultado, ResultadoDaTroca.falhou);
        expect(await meu('santo'), dele);
        expect(await idsDoReceptor(), <String>['santo']);
      },
    );
  });

  group('o que o músico tem hoje (para comparar)', () {
    test('a obra: o texto que está na biblioteca; sem a obra, nada', () async {
      final envio = _envio(TipoDeEnvio.obra, 'santo', _santo);
      expect(await aplicador.minhaVersao(envio), isNull);
      await salvarNaBiblioteca(
        baseDir: receptor,
        id: 'santo',
        chordpro: _outro,
      );
      expect(await aplicador.minhaVersao(envio), await meu('santo'));
    });

    test('o evento: o texto que a agenda tem; sem o evento, nada', () async {
      final envio = _envio(TipoDeEnvio.evento, 'domingo', '{}');
      expect(await aplicador.minhaVersao(envio), isNull);
      await salvarNaBiblioteca(
        baseDir: receptor,
        id: 'santo',
        chordpro: _santo,
      );
      final salvo = await salvarEventoAgenda(
        baseDir: receptor,
        id: 'domingo',
        nome: 'Culto de domingo',
        execucoes: <EntradaAgenda>[
          const EntradaAgenda(
            songId: 'santo',
            atribuicoes: <AtribuicaoAgenda>[],
          ),
        ],
        participantes: const <ParticipanteAgenda>[],
      );
      expect(await aplicador.minhaVersao(envio), eventoParaTexto(salvo));
    });
  });

  group('o evento: usar a da banda', () {
    /// O evento `domingo` do músico: só `santo`, no tom C.
    Future<EventoAgenda> eventoDele() async {
      await salvarNaBiblioteca(
        baseDir: receptor,
        id: 'santo',
        chordpro: _santo,
      );
      return salvarEventoAgenda(
        baseDir: receptor,
        id: 'domingo',
        nome: 'Culto de domingo',
        data: '2026-12-20',
        execucoes: <EntradaAgenda>[
          const EntradaAgenda(
            songId: 'santo',
            tom: 'C',
            atribuicoes: <AtribuicaoAgenda>[],
          ),
        ],
        participantes: const <ParticipanteAgenda>[],
      );
    }

    /// O evento `domingo` da banda: `santo` e `quao-grande`, no tom D.
    Future<String> eventoDaBanda() async {
      await salvarNaBiblioteca(
        baseDir: remetente,
        id: 'santo',
        chordpro: _santo,
      );
      await salvarNaBiblioteca(
        baseDir: remetente,
        id: 'quao-grande',
        chordpro: _quao,
      );
      final salvo = await salvarEventoAgenda(
        baseDir: remetente,
        id: 'domingo',
        nome: 'Culto de domingo',
        data: '2026-12-20',
        execucoes: <EntradaAgenda>[
          const EntradaAgenda(
            songId: 'santo',
            tom: 'D',
            atribuicoes: <AtribuicaoAgenda>[],
          ),
          const EntradaAgenda(
            songId: 'quao-grande',
            tom: 'D',
            atribuicoes: <AtribuicaoAgenda>[],
          ),
        ],
        participantes: const <ParticipanteAgenda>[],
      );
      return eventoParaTexto(salvo);
    }

    Future<EventoAgenda?> doReceptor(String id) async {
      final todos = await listarAgenda(baseDir: receptor);
      for (final EventoAgenda e in todos) {
        if (e.id == id) return e;
      }
      return null;
    }

    test(
      'põe o da banda no lugar sem cópia, e o do músico fica no histórico',
      () async {
        final dele = await eventoDele();
        await salvarNaBiblioteca(
          baseDir: receptor,
          id: 'quao-grande',
          chordpro: _quao,
        );
        final texto = await eventoDaBanda();
        final textoDele = eventoParaTexto(dele);

        final d = await aplicador.usarDaBanda(
          _envio(TipoDeEnvio.evento, 'domingo', texto),
          sufixoDaCopia: _sufixo,
        );

        expect(d.resultado, ResultadoDaTroca.trocada, reason: 'erro=${d.erro}');
        expect(d.copia, isNull, reason: 'o evento não tem mais cópia "-minha"');
        expect(eventoParaTexto((await doReceptor('domingo'))!), texto);
        expect(await doReceptor('domingo-minha'), isNull);
        final h = await RepositorioDeRevisoesDoEvento(
          diretorioBase: receptor,
        ).ler('domingo');
        expect(h, isNotNull);
        expect(h!.revisoes, hasLength(2));
        expect(h.atualRevisao!.rev, revDoConteudoDoEvento(texto));
        expect(h.atualRevisao!.origem, OrigemDaRevisaoDeEvento.banda);
        expect(h.atualRevisao!.autor, 'k-ana');
        final antiga = h.revisoes.firstWhere((r) => r.rev != h.atual);
        expect(
          antiga.texto,
          textoDele,
          reason: 'o do músico está no histórico',
        );
        expect(antiga.origem, OrigemDaRevisaoDeEvento.anterior);
        expect(dele.execucoes.length, 1);
      },
    );

    test('o histórico do evento fica ao lado, em setlists/domingo.revs, e '
        'o leitor de agendas o ignora', () async {
      await eventoDele();
      await salvarNaBiblioteca(
        baseDir: receptor,
        id: 'quao-grande',
        chordpro: _quao,
      );
      await aplicador.usarDaBanda(
        _envio(TipoDeEnvio.evento, 'domingo', await eventoDaBanda()),
        sufixoDaCopia: _sufixo,
      );
      expect(
        File('$receptor/setlists/domingo.revs').existsSync(),
        isTrue,
        reason: 'o histórico não é um evento .json da agenda',
      );
      expect((await listarAgenda(baseDir: receptor)).map((e) => e.id), <String>[
        'domingo',
      ]);
    });

    test('depois da troca o aparelho tem exatamente o da banda: a próxima '
        'rodada o vê como igual', () async {
      await eventoDele();
      await salvarNaBiblioteca(
        baseDir: receptor,
        id: 'quao-grande',
        chordpro: _quao,
      );
      final envio = _envio(
        TipoDeEnvio.evento,
        'domingo',
        await eventoDaBanda(),
      );
      await aplicador.usarDaBanda(envio, sufixoDaCopia: _sufixo);
      expect((await aplicador.aplicar(envio)).destino, DestinoDoRecebido.igual);
    });

    test('faltando uma cifra do evento da banda, nada muda e a tela sabe '
        'quais faltam', () async {
      final dele = await eventoDele();
      final texto = await eventoDaBanda();

      final d = await aplicador.usarDaBanda(
        _envio(TipoDeEnvio.evento, 'domingo', texto),
        sufixoDaCopia: _sufixo,
      );

      expect(d.resultado, ResultadoDaTroca.faltamObras);
      expect(d.faltam, <String>['quao-grande']);
      expect(d.copia, isNull);
      expect(
        eventoParaTexto((await doReceptor('domingo'))!),
        eventoParaTexto(dele),
      );
      expect(await doReceptor('domingo-minha'), isNull, reason: 'sem cópia');
    });

    test('quando o aparelho já tem exatamente o da banda, nada é trocado '
        'nem copiado', () async {
      await eventoDele();
      await salvarNaBiblioteca(
        baseDir: receptor,
        id: 'quao-grande',
        chordpro: _quao,
      );
      final texto = await eventoDaBanda();
      await aplicador.usarDaBanda(
        _envio(TipoDeEnvio.evento, 'domingo', texto),
        sufixoDaCopia: _sufixo,
      );
      final d = await aplicador.usarDaBanda(
        _envio(TipoDeEnvio.evento, 'domingo', texto),
        sufixoDaCopia: _sufixo,
      );
      expect(d.resultado, ResultadoDaTroca.jaIgual);
      expect(
        (await listarAgenda(baseDir: receptor)).map((EventoAgenda e) => e.id),
        <String>['domingo'],
      );
    });

    test(
      'se o músico já não tem o evento, o da banda entra como novo',
      () async {
        await salvarNaBiblioteca(
          baseDir: receptor,
          id: 'santo',
          chordpro: _santo,
        );
        await salvarNaBiblioteca(
          baseDir: receptor,
          id: 'quao-grande',
          chordpro: _quao,
        );
        final texto = await eventoDaBanda();
        final d = await aplicador.usarDaBanda(
          _envio(TipoDeEnvio.evento, 'domingo', texto),
          sufixoDaCopia: _sufixo,
        );
        expect(d.resultado, ResultadoDaTroca.trocada);
        expect(d.copia, isNull);
        expect(eventoParaTexto((await doReceptor('domingo'))!), texto);
      },
    );

    test('um texto que não é evento não troca nada', () async {
      final dele = await eventoDele();
      final d = await aplicador.usarDaBanda(
        _envio(TipoDeEnvio.evento, 'domingo', '[C]isto é uma cifra'),
        sufixoDaCopia: _sufixo,
      );
      expect(d.resultado, ResultadoDaTroca.falhou);
      expect(
        eventoParaTexto((await doReceptor('domingo'))!),
        eventoParaTexto(dele),
      );
    });
  });

  group('no sincronizador', () {
    late CaixaDeCifras caixa;
    late _Conversa conversa;
    late SincronizadorDeCifras sync;
    var avisos = 0;

    SincronizadorDeCifras novo({AplicadorDeCifras? com}) {
      final s = SincronizadorDeCifras(
        fonte: conversa,
        aplicador: com ?? aplicador,
        minhaChave: 'k-eu',
      );
      avisos = 0;
      s.addListener(() => avisos += 1);
      return s;
    }

    setUp(() {
      caixa = CaixaDeCifras();
      conversa = _Conversa(caixa);
      sync = novo();
    });

    tearDown(() => sync.dispose());

    /// Um outro membro manda para a caixa a obra como a biblioteca dele a vê.
    Future<String> mandarObra(String id, String cho) async {
      final texto = await textoDoRemetente(id, cho);
      final r = caixa.responder(
        autor: 'k-ana',
        pedido: PedidoDaCaixa.enviar(
          tipo: TipoDeEnvio.obra,
          id: id,
          conteudo: texto,
        ),
      );
      expect(RespostaDoEnvio.ler(r)!.ok, isTrue, reason: r);
      return texto;
    }

    /// O aparelho tem `santo` na versão dele e a banda manda outra: retida.
    Future<({String dele, String texto})> santoRetido() async {
      await salvarNaBiblioteca(
        baseDir: receptor,
        id: 'santo',
        chordpro: _outro,
      );
      final dele = await meu('santo');
      final texto = await mandarObra('santo', _santo);
      await sync.sincronizar();
      expect(sync.retidas, hasLength(1), reason: 'a pré-condição do teste');
      return (dele: dele, texto: texto);
    }

    test('usar a da banda tira a cifra da lista, e a rodada seguinte não a '
        'traz de volta', () async {
      final v = await santoRetido();
      final antes = avisos;

      final d = await sync.usarDaBanda(
        sync.retidas.single,
        sufixoDaCopia: _sufixo,
      );

      expect(d.resultado, ResultadoDaTroca.trocada);
      expect(sync.retidas, isEmpty);
      expect(avisos, greaterThan(antes), reason: 'a tela precisa saber');
      expect(await meu('santo'), v.texto);
      await sync.sincronizar();
      expect(sync.retidas, isEmpty);
      expect(await idsDoReceptor(), <String>['santo']);
    });

    test('manter a minha tira a cifra da lista e não troca a em uso; a da '
        'banda fica no histórico, decidida', () async {
      final v = await santoRetido();
      final antes = avisos;

      await sync.manterMinha(sync.retidas.single);

      expect(sync.retidas, isEmpty);
      expect(avisos, greaterThan(antes));
      expect(await meu('santo'), v.dele, reason: 'a dele não foi tocada');
      expect(await idsDoReceptor(), <String>['santo']);
      final h = await listarRevisoesDaCifra(baseDir: receptor, id: 'santo');
      expect(h.revisoes, hasLength(2), reason: 'a da banda segue lá');
      expect(
        h.revisoes.where((RevisaoDaCifra r) => r.pendente),
        isEmpty,
        reason: 'a decisão foi gravada',
      );
    });

    test(
      'a decisão de manter a minha sobrevive a fechar o app: um '
      'sincronizador novo, sobre o mesmo disco, não pergunta de novo',
      () async {
        await santoRetido();
        await sync.manterMinha(sync.retidas.single);
        sync.dispose();

        sync = novo(com: AplicadorDeCifras(diretorioBase: receptor));
        await sync.sincronizar();

        expect(sync.retidas, isEmpty);
      },
    );

    test('se a decisão de manter não se grava, a cifra segue na lista e o '
        'erro sobe', () async {
      await salvarNaBiblioteca(
        baseDir: receptor,
        id: 'santo',
        chordpro: _outro,
      );
      sync.dispose();
      sync = novo(
        com: AplicadorDeCifras(
          diretorioBase: receptor,
          manterRevisao: ({required baseDir, required id, required rev}) =>
              throw StateError('disco cheio'),
        ),
      );
      await mandarObra('santo', _santo);
      await sync.sincronizar();
      expect(sync.retidas, hasLength(1));

      await expectLater(
        sync.manterMinha(sync.retidas.single),
        throwsA(isA<StateError>()),
      );
      expect(sync.retidas, hasLength(1));
    });

    test('a mesma versão da banda não volta a perguntar depois de "manter a '
        'minha", mas uma versão diferente volta', () async {
      await santoRetido();
      await sync.manterMinha(sync.retidas.single);

      // A âncora muda (outra caixa, numeração nova): a lista recomeça e a mesma
      // versão chega de novo.
      caixa = CaixaDeCifras();
      conversa.caixa = caixa;
      await mandarObra('santo', _santo);
      await sync.sincronizar();
      expect(
        sync.retidas,
        isEmpty,
        reason: 'ele já viu esta versão e escolheu a dele',
      );

      // A banda manda **outra** versão: é outra pergunta.
      await mandarObra('santo', _terceiro);
      await sync.sincronizar();
      expect(sync.retidas, hasLength(1));
    });

    test('se o músico já deixou a dele igual à da banda, "usar a da banda" '
        'só limpa a lista, sem mexer em nada', () async {
      await santoRetido();
      await salvarNaBiblioteca(
        baseDir: receptor,
        id: 'santo',
        chordpro: _santo,
      );

      final d = await sync.usarDaBanda(
        sync.retidas.single,
        sufixoDaCopia: _sufixo,
      );

      expect(d.resultado, ResultadoDaTroca.jaIgual);
      expect(sync.retidas, isEmpty);
      expect(await idsDoReceptor(), <String>['santo']);
    });

    test(
      'uma troca que falha deixa a cifra na lista para tentar de novo',
      () async {
        await salvarNaBiblioteca(
          baseDir: receptor,
          id: 'santo',
          chordpro: _outro,
        );
        sync.dispose();
        sync = novo(
          com: AplicadorDeCifras(
            diretorioBase: receptor,
            usarRevisao: ({required baseDir, required id, required rev}) =>
                throw StateError('disco cheio'),
          ),
        );
        await mandarObra('santo', _santo);
        await sync.sincronizar();
        expect(sync.retidas, hasLength(1));

        final d = await sync.usarDaBanda(
          sync.retidas.single,
          sufixoDaCopia: _sufixo,
        );

        expect(d.resultado, ResultadoDaTroca.falhou);
        expect(sync.retidas, hasLength(1), reason: 'não foi resolvida');
      },
    );

    test(
      'um evento que espera cifras fica na lista até elas chegarem',
      () async {
        await salvarNaBiblioteca(
          baseDir: receptor,
          id: 'santo',
          chordpro: _santo,
        );
        await salvarEventoAgenda(
          baseDir: receptor,
          id: 'domingo',
          nome: 'Culto de domingo',
          execucoes: <EntradaAgenda>[
            const EntradaAgenda(
              songId: 'santo',
              atribuicoes: <AtribuicaoAgenda>[],
            ),
          ],
          participantes: const <ParticipanteAgenda>[],
        );
        await salvarNaBiblioteca(
          baseDir: remetente,
          id: 'santo',
          chordpro: _santo,
        );
        await salvarNaBiblioteca(
          baseDir: remetente,
          id: 'quao-grande',
          chordpro: _quao,
        );
        final deles = await salvarEventoAgenda(
          baseDir: remetente,
          id: 'domingo',
          nome: 'Culto de domingo',
          execucoes: <EntradaAgenda>[
            const EntradaAgenda(
              songId: 'santo',
              atribuicoes: <AtribuicaoAgenda>[],
            ),
            const EntradaAgenda(
              songId: 'quao-grande',
              atribuicoes: <AtribuicaoAgenda>[],
            ),
          ],
          participantes: const <ParticipanteAgenda>[],
        );
        // Só o evento vai para a caixa: a cifra `quao-grande` ainda não chegou.
        final r = caixa.responder(
          autor: 'k-ana',
          pedido: PedidoDaCaixa.enviar(
            tipo: TipoDeEnvio.evento,
            id: 'domingo',
            conteudo: eventoParaTexto(deles),
          ),
        );
        expect(RespostaDoEnvio.ler(r)!.ok, isTrue, reason: r);
        await sync.sincronizar();
        expect(sync.retidas, hasLength(1));

        final espera = await sync.usarDaBanda(
          sync.retidas.single,
          sufixoDaCopia: _sufixo,
        );
        expect(espera.resultado, ResultadoDaTroca.faltamObras);
        expect(sync.retidas, hasLength(1));

        // A cifra chega; agora dá.
        await mandarObra('quao-grande', _quao);
        await sync.sincronizar();
        final feito = await sync.usarDaBanda(
          sync.retidas.single,
          sufixoDaCopia: _sufixo,
        );
        expect(feito.resultado, ResultadoDaTroca.trocada);
        expect(sync.retidas, isEmpty);
      },
    );

    test('manter a minha, para um evento, fica gravado no histórico e '
        'sobrevive a fechar o app', () async {
      await salvarNaBiblioteca(
        baseDir: receptor,
        id: 'santo',
        chordpro: _santo,
      );
      await salvarEventoAgenda(
        baseDir: receptor,
        id: 'domingo',
        nome: 'Culto de domingo',
        execucoes: <EntradaAgenda>[
          const EntradaAgenda(
            songId: 'santo',
            atribuicoes: <AtribuicaoAgenda>[],
          ),
        ],
        participantes: const <ParticipanteAgenda>[],
      );
      await salvarNaBiblioteca(
        baseDir: remetente,
        id: 'santo',
        chordpro: _santo,
      );
      await salvarNaBiblioteca(
        baseDir: remetente,
        id: 'quao-grande',
        chordpro: _quao,
      );
      final deles = await salvarEventoAgenda(
        baseDir: remetente,
        id: 'domingo',
        nome: 'Culto de domingo',
        execucoes: <EntradaAgenda>[
          const EntradaAgenda(
            songId: 'santo',
            atribuicoes: <AtribuicaoAgenda>[],
          ),
          const EntradaAgenda(
            songId: 'quao-grande',
            atribuicoes: <AtribuicaoAgenda>[],
          ),
        ],
        participantes: const <ParticipanteAgenda>[],
      );
      void mandarEvento() {
        final r = caixa.responder(
          autor: 'k-ana',
          pedido: PedidoDaCaixa.enviar(
            tipo: TipoDeEnvio.evento,
            id: 'domingo',
            conteudo: eventoParaTexto(deles),
          ),
        );
        expect(RespostaDoEnvio.ler(r)!.ok, isTrue, reason: r);
      }

      mandarEvento();
      await sync.sincronizar();
      expect(sync.retidas, hasLength(1), reason: 'a pré-condição do teste');

      await sync.manterMinha(sync.retidas.single);
      expect(sync.retidas, isEmpty);
      final h = await RepositorioDeRevisoesDoEvento(
        diretorioBase: receptor,
      ).ler('domingo');
      expect(
        h!.revisoes
            .singleWhere((r) => r.origem == OrigemDaRevisaoDeEvento.banda)
            .pendente,
        isFalse,
        reason: 'a decisão ficou no arquivo do histórico do evento',
      );

      // Fecha o app: um aplicador/sincronizador novos, sobre o mesmo disco.
      sync.dispose();
      sync = novo(com: AplicadorDeCifras(diretorioBase: receptor));
      caixa = CaixaDeCifras();
      conversa.caixa = caixa;
      mandarEvento();
      await sync.sincronizar();

      expect(sync.retidas, isEmpty, reason: 'o músico já decidiu esta versão');
    });
  });
}
