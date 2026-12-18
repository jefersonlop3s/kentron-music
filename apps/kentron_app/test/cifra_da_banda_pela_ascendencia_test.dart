//! A cifra que a banda manda, decidida **pela ascendência** (ADR-0040, fatia 4),
//! sobre a ponte e a biblioteca de verdade: o que ela é para a obra do músico
//! (atualização da que ele usa, ou outro caminho), que entra no histórico sem
//! trocar a em uso, e que o remetente manda a identidade e o pai da que está em uso.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/revisoes.dart';
import 'package:kentron_app/src/stage/cifras_da_banda.dart';
import 'package:kentron_app/src/stage/cifras_recebidas.dart';
import 'package:kentron_app/src/stage/cifras_sincronizadas.dart';

import 'suporte/ponte_real.dart';

const _um = '{title: Santo}\n{key: C}\n\n[C]Santo um\n';
const _dois = '{title: Santo}\n{key: D}\n\n[D]Santo dois\n';
const _tres = '{title: Santo}\n{key: E}\n\n[E]Santo tres\n';

/// Um destino que só anota o que foi enviado.
class _Destino implements DestinoDeCifras {
  final List<({String id, String? hash, String? pai})> enviados =
      <({String id, String? hash, String? pai})>[];

  @override
  Future<RespostaDoEnvio> enviar({
    required TipoDeEnvio tipo,
    required String id,
    required String conteudo,
    String? hash,
    String? pai,
  }) async {
    enviados.add((id: id, hash: hash, pai: pai));
    return const RespostaDoEnvio.guardado(1);
  }
}

class _FonteVazia implements FonteDeCifras {
  @override
  Future<RespostaDaLista> listar({required int desde}) async =>
      throw UnimplementedError();

  @override
  Future<EnvioDeCifra?> pedir(int n) async => throw UnimplementedError();
}

void main() {
  setUpAll(abrirPonteReal);

  late Directory raiz;
  late String remetente;
  late String receptor;

  setUp(() async {
    raiz = await Directory.systemTemp.createTemp('cifra-ascendencia-');
    remetente = (await Directory('${raiz.path}/remetente').create()).path;
    receptor = (await Directory('${raiz.path}/receptor').create()).path;
  });

  tearDown(() async {
    await raiz.delete(recursive: true);
  });

  Future<void> gravar(String base, String cho) =>
      salvarNaBiblioteca(baseDir: base, id: 'santo', chordpro: cho);

  Future<String> texto(String base) =>
      carregarDaBiblioteca(baseDir: base, id: 'santo');

  Future<HistoricoDaCifra> historico(String base) =>
      listarRevisoesDaCifra(baseDir: base, id: 'santo');

  /// O envio como o app do remetente o faria: o texto da obra dele, a identidade
  /// da revisão em uso e o pai dela.
  Future<EnvioDeCifra> envioDoRemetente({
    String autor = 'k-ana',
    bool comAscendencia = true,
  }) async {
    final cho = await texto(remetente);
    final h = await historico(remetente);
    final emUso = h.emUso;
    final pai = h.revisoes.firstWhere((RevisaoDaCifra r) => r.emUso).pai;
    return EnvioDeCifra(
      n: 1,
      tipo: TipoDeEnvio.obra,
      id: 'santo',
      conteudo: cho,
      autor: autor,
      emMs: 0,
      bytes: cho.length,
      hash: comAscendencia ? emUso : null,
      pai: comAscendencia ? pai : null,
    );
  }

  AplicadorDeCifras aplicador({bool sozinha = false}) => AplicadorDeCifras(
    diretorioBase: receptor,
    aceitarAtualizacao: () async => sozinha,
  );

  /// O músico e o remetente partem da mesma cifra (`_um`); o remetente evolui
  /// para `_dois`.
  Future<void> partirDaMesma() async {
    await gravar(receptor, _um);
    await gravar(remetente, _um);
    await gravar(remetente, _dois);
  }

  group('o que a cifra da banda é para a obra do músico', () {
    test('parte da que ele usa: é uma atualização, fica retida e a dele '
        'continua em uso', () async {
      await partirDaMesma();
      final dele = await texto(receptor);

      final r = await aplicador().aplicar(await envioDoRemetente());

      expect(r.destino, DestinoDoRecebido.retida);
      expect(r.classe, ClasseDaRecebida.atualizacao);
      expect(await texto(receptor), dele, reason: 'a em uso não muda');
      final h = await historico(receptor);
      expect(h.revisoes, hasLength(2));
      final daBanda = h.revisoes.firstWhere(
        (RevisaoDaCifra x) => x.rev == r.rev,
      );
      expect(daBanda.origem, OrigemDaCifra.banda);
      expect(daBanda.autor, 'k-ana', reason: 'a chave do par que mandou');
      expect(daBanda.pendente, isTrue);
      expect(daBanda.emUso, isFalse);
    });

    test(
      'não parte da que ele usa: é outro caminho, e também fica retida',
      () async {
        await gravar(receptor, _tres);
        await gravar(remetente, _um);
        await gravar(remetente, _dois);

        final r = await aplicador().aplicar(await envioDoRemetente());

        expect(r.destino, DestinoDoRecebido.retida);
        expect(r.classe, ClasseDaRecebida.outroCaminho);
        expect(await texto(receptor), contains('tres'));
      },
    );

    test('um aparelho antigo, que manda sem hash nem pai, cai em outro '
        'caminho', () async {
      await partirDaMesma();

      final r = await aplicador().aplicar(
        await envioDoRemetente(comAscendencia: false),
      );

      expect(r.classe, ClasseDaRecebida.outroCaminho);
    });

    test('um hash que não bate com o texto não deixa o pai valer', () async {
      await partirDaMesma();
      final honesto = await envioDoRemetente();
      final mentiroso = EnvioDeCifra(
        n: honesto.n,
        tipo: honesto.tipo,
        id: honesto.id,
        conteudo: honesto.conteudo,
        autor: honesto.autor,
        emMs: honesto.emMs,
        bytes: honesto.bytes,
        hash: 'ab' * 32,
        pai: honesto.pai,
      );

      final r = await aplicador().aplicar(mentiroso);

      expect(r.classe, ClasseDaRecebida.outroCaminho);
      expect(
        r.rev,
        honesto.hash,
        reason: 'a identidade é a que o núcleo calculou, não a declarada',
      );
    });

    test('a mesma cifra de novo é a mesma pergunta: não duplica no '
        'histórico', () async {
      await partirDaMesma();
      final envio = await envioDoRemetente();
      await aplicador().aplicar(envio);

      final r = await aplicador().aplicar(envio);

      expect(r.destino, DestinoDoRecebido.retida);
      expect((await historico(receptor)).revisoes, hasLength(2));
    });

    test('a opção de aceitar sozinha liga a atualização, e só ela', () async {
      await partirDaMesma();
      final r = await aplicador(
        sozinha: true,
      ).aplicar(await envioDoRemetente());
      expect(r.destino, DestinoDoRecebido.nova, reason: 'já está em uso');
      expect(r.classe, ClasseDaRecebida.atualizadaSozinha);
      expect(await texto(receptor), contains('dois'));
      expect(
        (await historico(receptor)).revisoes,
        hasLength(2),
        reason: 'a antiga segue no histórico',
      );

      // Outro caminho nunca entra em uso sozinho, mesmo com a opção ligada.
      const outro = EnvioDeCifra(
        n: 2,
        tipo: TipoDeEnvio.obra,
        id: 'santo',
        conteudo: _tres,
        autor: 'k-beto',
        emMs: 0,
        bytes: _tres.length,
      );
      final o = await aplicador(sozinha: true).aplicar(outro);
      expect(o.classe, ClasseDaRecebida.outroCaminho);
      expect(await texto(receptor), contains('dois'));
    });

    test('a obra que o aparelho não tem entra como nova, com a origem e o '
        'autor da banda', () async {
      await gravar(remetente, _um);
      final r = await aplicador().aplicar(await envioDoRemetente());
      expect(r.destino, DestinoDoRecebido.nova);
      final h = await historico(receptor);
      expect(h.revisoes.single.origem, OrigemDaCifra.banda);
      expect(h.revisoes.single.autor, 'k-ana');
      expect(h.revisoes.single.emUso, isTrue);
    });

    test(
      'um autor que não é uma chave válida é recusado, e nada é gravado',
      () async {
        await gravar(remetente, _um);
        final envio = await envioDoRemetente(autor: 'a' * 200);
        final r = await aplicador().aplicar(envio);
        expect(r.destino, DestinoDoRecebido.recusada);
        expect(Directory('$receptor/santo').existsSync(), isFalse);
      },
    );
  });

  group('decidir', () {
    test('usar a da banda move a em uso, a dele fica no histórico, e a '
        'pergunta some', () async {
      await partirDaMesma();
      final envio = await envioDoRemetente();
      final a = aplicador();
      await a.aplicar(envio);

      final d = await a.usarDaBanda(envio, sufixoDaCopia: '(a minha)');

      expect(d.resultado, ResultadoDaTroca.trocada);
      expect(await texto(receptor), contains('dois'));
      final h = await historico(receptor);
      expect(h.revisoes, hasLength(2));
      expect(h.revisoes.where((RevisaoDaCifra r) => r.pendente), isEmpty);
      final de = await a.aplicar(envio);
      expect(de.destino, DestinoDoRecebido.igual);
    });

    test('manter a minha grava a decisão: a em uso não muda e a pergunta não '
        'volta, nem num aplicador novo', () async {
      await partirDaMesma();
      final envio = await envioDoRemetente();
      final a = aplicador();
      await a.aplicar(envio);
      final dele = await texto(receptor);

      await a.manterDaBanda(envio);

      expect(await texto(receptor), dele);
      final h = await historico(receptor);
      expect(h.revisoes, hasLength(2), reason: 'a da banda segue lá');
      expect(h.revisoes.where((RevisaoDaCifra r) => r.pendente), isEmpty);
      final depois = await aplicador().aplicar(envio);
      expect(depois.destino, DestinoDoRecebido.igual);
    });

    test('depois de manter a minha, uma cifra **diferente** da banda volta a '
        'perguntar', () async {
      await partirDaMesma();
      final a = aplicador();
      final primeira = await envioDoRemetente();
      await a.aplicar(primeira);
      await a.manterDaBanda(primeira);

      await gravar(remetente, _tres);
      final r = await a.aplicar(await envioDoRemetente());

      expect(r.destino, DestinoDoRecebido.retida);
    });

    test('manter a minha numa obra que o músico apagou não grava nada que '
        'ele não tinha', () async {
      await gravar(remetente, _um);
      final envio = await envioDoRemetente();
      await aplicador().manterDaBanda(envio);
      // Sem obra, "manter" a recebe como nova (é o que a banda mandou) e não
      // inventa uma pergunta.
      expect((await historico(receptor)).revisoes, hasLength(1));
    });
  });

  group('as bordas da recepção, da decisão e do canal', () {
    EnvioDeCifra envioDe(TipoDeEnvio tipo, String id, String conteudo) =>
        EnvioDeCifra(
          n: 1,
          tipo: tipo,
          id: id,
          conteudo: conteudo,
          autor: 'k-ana',
          emMs: 0,
          bytes: conteudo.length,
        );

    const soTitulo = '{title: Vazio}\n';

    test('o canal da caixa leva o hash e o pai no pedido', () async {
      String? pedido;
      final canal = CanalDaCaixa((String p) async {
        pedido = p;
        return '{}';
      });
      final hash = 'a' * 64;
      final pai = 'b' * 64;

      await expectLater(
        canal.enviar(
          tipo: TipoDeEnvio.obra,
          id: 'santo',
          conteudo: _um,
          hash: hash,
          pai: pai,
        ),
        throwsA(anything),
        reason: 'a resposta vazia não é de caixa nenhuma',
      );

      final json = jsonDecode(pedido!) as Map<String, dynamic>;
      expect(json['hash'], hash);
      expect(json['pai'], pai);
    });

    test('se a opção de aceitar sozinha não se lê, a banda pergunta', () async {
      await partirDaMesma();
      final dele = await texto(receptor);
      final a = AplicadorDeCifras(
        diretorioBase: receptor,
        aceitarAtualizacao: () async => throw StateError('ajustes ilegíveis'),
      );

      final r = await a.aplicar(await envioDoRemetente());

      expect(r.destino, DestinoDoRecebido.retida);
      expect(r.classe, ClasseDaRecebida.atualizacao);
      expect(await texto(receptor), dele, reason: 'na dúvida, não troca');
    });

    test('um texto sem cifra numa obra que o aparelho não tem é recusado e '
        'nada é criado', () async {
      final envio = envioDe(TipoDeEnvio.obra, 'vazio', soTitulo);
      final a = aplicador();

      final r = await a.aplicar(envio);
      final d = await a.usarDaBanda(envio, sufixoDaCopia: '(a minha)');
      await a.manterDaBanda(envio);

      expect(r.destino, DestinoDoRecebido.recusada);
      expect(d.resultado, ResultadoDaTroca.falhou);
      expect(
        Directory('$receptor/vazio').existsSync(),
        isFalse,
        reason: 'nem o aplicar, nem o usar, nem o manter criam a obra',
      );
    });

    test('manter com um envio que o aparelho não aceita sobe como erro do '
        'aplicador, antes de tocar na ponte', () async {
      final a = aplicador();

      await expectLater(
        a.manterDaBanda(envioDe(TipoDeEnvio.obra, '../fora', _um)),
        throwsStateError,
      );
    });

    test('manter, para um evento, não grava nada na biblioteca', () async {
      final a = aplicador();
      const evento =
          '{"id":"domingo","nome":"Culto","data":null,"tipo":null,'
          '"execucoes":[],"participantes":[]}';

      await a.manterDaBanda(envioDe(TipoDeEnvio.evento, 'domingo', evento));

      expect(Directory('$receptor/domingo').existsSync(), isFalse);
      expect(Directory('$receptor/santo').existsSync(), isFalse);
    });

    test('usar uma pendente que o músico já tinha decidido por outro lado '
        'ainda a põe em uso, e não diz que já é igual', () async {
      await partirDaMesma();
      final envio = await envioDoRemetente();
      final a = aplicador();
      final r = await a.aplicar(envio);
      // A pergunta foi decidida por outro caminho (outra tela, outro aparelho):
      // a revisão segue no histórico, decidida, e não está em uso.
      await manterRevisaoDaCifra(baseDir: receptor, id: 'santo', rev: r.rev!);
      expect(await texto(receptor), isNot(contains('dois')));

      final d = await a.usarDaBanda(envio, sufixoDaCopia: '(a minha)');

      expect(d.resultado, ResultadoDaTroca.trocada);
      expect(await texto(receptor), contains('dois'));
    });
  });

  group('o que o aparelho manda', () {
    CifrasDaBandaNoApp enviador(_Destino destino) => CifrasDaBandaNoApp(
      fonte: _FonteVazia(),
      destino: destino,
      minhaChave: 'k-eu',
      diretorioBase: remetente,
    );

    test(
      'manda a identidade da em uso e a revisão de que ela partiu',
      () async {
        await gravar(remetente, _um);
        await gravar(remetente, _dois);
        final h = await historico(remetente);
        final destino = _Destino();
        final c = enviador(destino);
        addTearDown(c.dispose);

        await c.enviarObra('santo');

        final emUso = h.revisoes.firstWhere((RevisaoDaCifra r) => r.emUso);
        final primeira = h.revisoes.firstWhere((RevisaoDaCifra r) => !r.emUso);
        expect(destino.enviados.single.hash, emUso.rev);
        expect(destino.enviados.single.pai, primeira.rev);
      },
    );

    test('a primeira revisão de uma obra não tem pai: manda o hash e nenhum '
        'pai', () async {
      await gravar(remetente, _um);
      final h = await historico(remetente);
      final destino = _Destino();
      final c = enviador(destino);
      addTearDown(c.dispose);

      await c.enviarObra('santo');

      expect(destino.enviados.single.hash, h.emUso);
      expect(destino.enviados.single.pai, isNull);
    });

    test(
      'depois de voltar a uma revisão antiga, manda a que está em uso',
      () async {
        await gravar(remetente, _um);
        await gravar(remetente, _dois);
        final h = await historico(remetente);
        final primeira = h.revisoes.firstWhere((RevisaoDaCifra r) => !r.emUso);
        await usarRevisaoDaCifra(
          baseDir: remetente,
          id: 'santo',
          rev: primeira.rev,
        );
        final destino = _Destino();
        final c = enviador(destino);
        addTearDown(c.dispose);

        await c.enviarObra('santo');

        expect(destino.enviados.single.hash, primeira.rev);
        expect(destino.enviados.single.pai, isNull);
      },
    );

    test(
      'se o histórico não lê, manda como antes (sem hash nem pai)',
      () async {
        await gravar(remetente, _um);
        final destino = _Destino();
        final c = CifrasDaBandaNoApp(
          fonte: _FonteVazia(),
          destino: destino,
          minhaChave: 'k-eu',
          diretorioBase: remetente,
          historico: ({required baseDir, required id}) =>
              throw StateError('ilegível'),
        );
        addTearDown(c.dispose);

        await c.enviarObra('santo');

        expect(destino.enviados.single.hash, isNull);
        expect(destino.enviados.single.pai, isNull);
      },
    );
  });
}
