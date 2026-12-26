//! Várias bandas e corais por aparelho (ADR-0063): índice no cofre, migração do
//! estado legado, âncora de um e membro de outro, caixa e cifras por grupo.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:kentron_app/src/stage/bandas_no_app.dart';
import 'package:kentron_app/src/stage/cofre_da_banda.dart';
import 'package:kentron_app/src/stage/pareamento_da_banda.dart';

import 'suporte/banda_de_teste.dart';
import 'suporte/ponte_real.dart';

const _santo = '{title: Santo}\n{key: C}\n\n[C]Santo, santo, [G]santo\n';

/// Avisa cada gravação, para o teste agir naquele instante.
class _CofreQueAvisa extends CofreEmMemoria {
  void Function(String chave)? aoGravar;

  @override
  Future<void> gravar(String chave, Uint8List valor) async {
    await super.gravar(chave, valor);
    aoGravar?.call(chave);
  }
}

class _Dispositivo {
  _Dispositivo(this.bandas, this.cofre, this.dir);

  BandasNoApp bandas;
  final CofreEmMemoria cofre;
  final String dir;

  static Future<_Dispositivo> novo(String dir, {CofreEmMemoria? cofre}) async {
    final c = cofre ?? CofreEmMemoria();
    final b = _criar(c, dir);
    await b.restaurar();
    return _Dispositivo(b, c, dir);
  }

  static BandasNoApp _criar(CofreEmMemoria cofre, String dir) => BandasNoApp(
    cofre: cofre,
    enderecosLocais: () async => <InternetAddress>[
      InternetAddress.loopbackIPv4,
    ],
    portaDaAncora: 0,
    enderecoDoPareamento: InternetAddress.loopbackIPv4,
    portaDoFarol: null,
    intervaloDoPainel: const Duration(milliseconds: 40),
    intervaloDaCopia: const Duration(milliseconds: 200),
    intervaloDeOla: const Duration(milliseconds: 100),
    esperaDaAprovacao: const Duration(seconds: 8),
    intervaloDasCifras: const Duration(hours: 1),
    aceitarAtualizacaoDaBanda: () async => false,
    diretorioDaBiblioteca: () => dir,
  );

  Future<void> reabrir() async {
    await bandas.fechar();
    bandas = _criar(cofre, dir);
    await bandas.restaurar();
  }

  Future<void> fechar() => bandas.fechar();
}

Future<_Dispositivo> _entrar(
  _Dispositivo lider,
  _Dispositivo musico,
  String nome,
) async {
  final convite = await lider.bandas.convidar();
  final novo = lider.bandas.pedidos.length;
  final entrada = musico.bandas.entrarEmGrupo(
    convite: convite.texto,
    nomeDoAparelho: nome,
  );
  expect(
    await esperar(
      () => lider.bandas.pedidos.length > novo,
      limite: limiteDaRedeDeTeste,
    ),
    isTrue,
    reason: 'o pedido chega ao líder',
  );
  // Quem entra ainda não está nesta banda, e é agora que precisa do número.
  final pedido = lider.bandas.pedidos.last;
  expect(
    await esperar(
      () => musico.bandas.entrada?.codigo == pedido.codigo,
      limite: limiteDaRedeDeTeste,
    ),
    isTrue,
    reason: 'o mesmo número nos dois aparelhos',
  );
  await lider.bandas.aprovar(pedido.id);
  await entrada;
  expect(musico.bandas.entrada, isNull);
  return musico;
}

void main() {
  setUpAll(abrirPonteReal);

  late Directory raiz;
  final abertos = <_Dispositivo>[];

  setUp(() async {
    raiz = await Directory.systemTemp.createTemp('bandas-multiplas-');
  });

  tearDown(() async {
    for (final a in abertos) {
      await a.fechar();
    }
    abertos.clear();
    await raiz.delete(recursive: true);
  });

  Future<_Dispositivo> aparelho(String nome, {CofreEmMemoria? cofre}) async {
    final dir = await Directory('${raiz.path}/$nome').create();
    final d = await _Dispositivo.novo(dir.path, cofre: cofre);
    abertos.add(d);
    return d;
  }

  test(
    'dois grupos no mesmo aparelho, com o mesmo nome, têm ids distintos e o '
    'ativo volta do cofre',
    () async {
      final a = await aparelho('a');
      await a.bandas.criarGrupo(
        nome: 'Louvor',
        nomeDoAparelho: 'iPhone',
        tipo: TipoDeGrupo.banda,
      );
      final idBanda = a.bandas.grupoAtivoId!;
      await a.bandas.criarGrupo(
        nome: 'Louvor',
        nomeDoAparelho: 'iPhone',
        tipo: TipoDeGrupo.coral,
      );
      final idCoral = a.bandas.grupoAtivoId!;

      expect(idBanda, isNot(idCoral));
      expect(VinculoDaBanda.idValido(idBanda), isTrue);
      expect(VinculoDaBanda.idValido(idCoral), isTrue);
      expect(a.bandas.grupos, hasLength(2));
      expect(a.bandas.grupos.map((g) => g.nome), <String>['Louvor', 'Louvor']);
      expect(a.bandas.grupoAtivo!.tipo, TipoDeGrupo.coral);
      expect(a.bandas.grupoAtivo!.ehAncora, isTrue);
      expect(
        a.cofre.chaves,
        containsAll(<String>[
          'aparelho',
          'indice',
          'estado.$idBanda',
          'estado.$idCoral',
        ]),
      );
      expect(a.cofre.chaves, isNot(contains('estado')));
      final cifrasA = a.bandas.cifrasDoGrupo(idBanda);
      final cifrasB = a.bandas.cifrasDoGrupo(idCoral);
      expect(cifrasA, isNotNull);
      expect(cifrasB, isNotNull);
      expect(identical(cifrasA, cifrasB), isFalse);

      await a.bandas.selecionarGrupo(idBanda);
      expect(a.bandas.grupoAtivoId, idBanda);
      expect(a.bandas.grupoAtivo!.tipo, TipoDeGrupo.banda);
      expect(a.bandas.nomeDaBanda, 'Louvor');

      await a.reabrir();
      expect(a.bandas.grupos, hasLength(2));
      expect(a.bandas.grupoAtivoId, idBanda);
      expect(a.bandas.grupoAtivo!.tipo, TipoDeGrupo.banda);
      await a.bandas.selecionarGrupo(idCoral);
      expect(a.bandas.grupoAtivo!.tipo, TipoDeGrupo.coral);
    },
  );

  test(
    'o mesmo aparelho é âncora de A e membro de B; sair de B não toca em A',
    () async {
      final a = await aparelho('a');
      final b = await aparelho('b');
      await a.bandas.criarGrupo(
        nome: 'Banda A',
        nomeDoAparelho: 'iPhone',
        tipo: TipoDeGrupo.banda,
      );
      final idA = a.bandas.grupoAtivoId!;
      await b.bandas.criarGrupo(
        nome: 'Coral B',
        nomeDoAparelho: 'Android',
        tipo: TipoDeGrupo.coral,
      );
      final idB = b.bandas.grupoAtivoId!;

      await _entrar(b, a, 'Músico de A no coral');
      expect(a.bandas.grupos, hasLength(2));
      expect(a.bandas.grupoAtivoId, idB);
      expect(
        a.bandas.grupos.firstWhere((g) => g.bandaId == idA).ehAncora,
        isTrue,
      );
      expect(
        a.bandas.grupos.firstWhere((g) => g.bandaId == idB).ehAncora,
        isFalse,
      );
      await a.bandas.selecionarGrupo(idA);
      expect(a.bandas.papel, PapelNaBanda.ancora);
      expect(a.bandas.nomeDaBanda, 'Banda A');
      await a.bandas.selecionarGrupo(idB);
      expect(a.bandas.papel, PapelNaBanda.membro);
      expect(a.bandas.nomeDaBanda, 'Coral B');

      await a.bandas.sair();
      expect(a.bandas.grupos, hasLength(1));
      expect(a.bandas.grupoAtivoId, idA);
      expect(a.bandas.papel, PapelNaBanda.ancora);
      expect(a.cofre.chaves, contains('estado.$idA'));
      expect(a.cofre.chaves, isNot(contains('estado.$idB')));
      expect(
        await esperar(
          () => b.bandas.membros.length == 1,
          limite: limiteDaRedeDeTeste,
        ),
        isTrue,
        reason: 'a âncora de B percebe a saída',
      );

      await a.reabrir();
      expect(a.bandas.grupos.single.bandaId, idA);
      expect(a.bandas.papel, PapelNaBanda.ancora);
    },
  );

  test('recusado: a espera some da tela e dá para tentar de novo', () async {
    final lider = await aparelho('lider');
    final musico = await aparelho('musico');
    await lider.bandas.criarGrupo(
      nome: 'Louvor',
      nomeDoAparelho: 'Android',
      tipo: TipoDeGrupo.banda,
    );
    final convite = await lider.bandas.convidar();
    var avisos = 0;
    musico.bandas.addListener(() => avisos++);
    final entrada = expectLater(
      musico.bandas.entrarEmGrupo(
        convite: convite.texto,
        nomeDoAparelho: 'Teclado',
      ),
      throwsA(isA<ErroDePareamento>()),
    );
    expect(
      await esperar(
        () =>
            lider.bandas.pedidos.isNotEmpty &&
            musico.bandas.entrada?.codigo != null,
        limite: limiteDaRedeDeTeste,
      ),
      isTrue,
    );
    expect(avisos, greaterThan(0), reason: 'a tela redesenha com o número');
    await lider.bandas.recusar(lider.bandas.pedidos.single.id);
    await entrada;
    expect(musico.bandas.entrada, isNull);
    await _entrar(lider, musico, 'Teclado');
    expect(musico.bandas.papel, PapelNaBanda.membro);
  });

  group('cancelar o pedido de entrada', () {
    final cancelado = throwsA(
      isA<ErroDePareamento>().having(
        (e) => e.falha,
        'falha',
        FalhaDaBanda.desistiu,
      ),
    );

    Future<(_Dispositivo, _Dispositivo)> dois() async {
      final lider = await aparelho('lider');
      final musico = await aparelho('musico');
      await lider.bandas.criarGrupo(nome: 'Louvor', nomeDoAparelho: 'Android');
      return (lider, musico);
    }

    /// Pede e espera o número nos dois lados.
    Future<(Future<void>,)> pedir(_Dispositivo lider, _Dispositivo musico) async {
      final convite = await lider.bandas.convidar();
      final entrada = musico.bandas.entrarEmGrupo(
        convite: convite.texto,
        nomeDoAparelho: 'Teclado',
      );
      expect(
        await esperar(
          () =>
              lider.bandas.pedidos.isNotEmpty &&
              musico.bandas.entrada?.codigo != null,
          limite: limiteDaRedeDeTeste,
        ),
        isTrue,
      );
      return (entrada,);
    }

    test('enquanto espera, dá para criar e trocar de banda; aprovado, entra', () async {
      final (lider, musico) = await dois();
      await musico.bandas.criarGrupo(nome: 'Coral', nomeDoAparelho: 'Teclado');
      final coral = musico.bandas.grupoAtivoId!;
      final (entrada,) = await pedir(lider, musico);
      await musico.bandas
          .criarGrupo(nome: 'Trio', nomeDoAparelho: 'Teclado')
          .timeout(const Duration(seconds: 3));
      await musico.bandas
          .selecionarGrupo(coral)
          .timeout(const Duration(seconds: 3));
      expect(musico.bandas.grupoAtivoId, coral);
      expect(musico.bandas.entrada?.codigo, isNotNull, reason: 'segue pedindo');
      await lider.bandas.aprovar(lider.bandas.pedidos.single.id);
      await entrada;
      expect(musico.bandas.grupos.map((g) => g.nome), <String>[
        'Coral',
        'Trio',
        'Louvor',
      ]);
      expect(musico.bandas.nomeDaBanda, 'Louvor');
    });

    test('cancelar limpa os dois lados e o pedido seguinte funciona', () async {
      final (lider, musico) = await dois();
      final (pedido,) = await pedir(lider, musico);
      final entrada = expectLater(pedido, cancelado);
      musico.bandas.desistirDaEntrada();
      await entrada.timeout(const Duration(seconds: 2));
      expect(musico.bandas.entrada, isNull);
      expect(musico.bandas.grupos, isEmpty);
      expect(musico.bandas.erro, isNull);
      expect(await esperar(() => lider.bandas.pedidos.isEmpty), isTrue);
      expect(lider.bandas.membros, hasLength(1));
      await _entrar(lider, musico, 'Teclado');
      expect(musico.bandas.papel, PapelNaBanda.membro);
    });

    test('cancelar antes de o pedido sair não o deixa sair', () async {
      final (lider, musico) = await dois();
      final convite = await lider.bandas.convidar();
      final entrada = expectLater(
        musico.bandas.entrarEmGrupo(
          convite: convite.texto,
          nomeDoAparelho: 'Teclado',
        ),
        cancelado,
      );
      musico.bandas.desistirDaEntrada();
      await entrada.timeout(const Duration(seconds: 2));
      expect(lider.bandas.pedidos, isEmpty);
      expect(musico.bandas.entrada, isNull);
    });

    test('cancelar enquanto a aprovação é guardada tira dos dois lados', () async {
      final lider = await aparelho('lider');
      await lider.bandas.criarGrupo(nome: 'Louvor', nomeDoAparelho: 'Android');
      final cofre = _CofreQueAvisa();
      final musico = await aparelho('musico', cofre: cofre);
      final (pedido,) = await pedir(lider, musico);
      final entrada = expectLater(pedido, cancelado);
      final estado = chaveDoEstadoDaBanda(lider.bandas.grupoAtivoId!);
      var guardou = false;
      cofre.aoGravar = (chave) {
        if (chave != estado) return;
        guardou = true;
        musico.bandas.desistirDaEntrada();
      };
      await lider.bandas.aprovar(lider.bandas.pedidos.single.id);
      await entrada;
      expect(guardou, isTrue, reason: 'o teste chegou ao ponto que queria');
      expect(musico.bandas.grupos, isEmpty);
      expect(cofre.chaves, isNot(contains(estado)));
      expect(await esperar(() => lider.bandas.membros.length == 1), isTrue);
    });

    test('o limite de bandas vale também para o que foi criado na espera', () async {
      final (lider, musico) = await dois();
      for (var i = 1; i < IndiceDeBandas.maxVinculos; i++) {
        await musico.bandas.criarGrupo(nome: 'B$i', nomeDoAparelho: 'Teclado');
      }
      final (pedido,) = await pedir(lider, musico);
      final entrada = expectLater(
        pedido,
        throwsA(
          isA<ErroDePareamento>().having(
            (e) => e.falha,
            'falha',
            FalhaDaBanda.limiteDeGrupos,
          ),
        ),
      );
      await musico.bandas.criarGrupo(nome: 'Última', nomeDoAparelho: 'Teclado');
      await lider.bandas.aprovar(lider.bandas.pedidos.single.id);
      await entrada;
      expect(musico.bandas.grupos, hasLength(IndiceDeBandas.maxVinculos));
      expect(await esperar(() => lider.bandas.membros.length == 1), isTrue);
    });

    test('um pedido de cada vez', () async {
      final (lider, musico) = await dois();
      final (pedido,) = await pedir(lider, musico);
      final entrada = expectLater(pedido, cancelado);
      final outro = await aparelho('outro');
      await outro.bandas.criarGrupo(nome: 'Trio', nomeDoAparelho: 'Tablet');
      final convite = await outro.bandas.convidar();
      await expectLater(
        musico.bandas.entrarEmGrupo(
          convite: convite.texto,
          nomeDoAparelho: 'Teclado',
        ),
        throwsA(isA<ErroDePareamento>()),
      );
      expect(musico.bandas.entrada?.codigo, isNotNull, reason: 'o 1º segue');
      musico.bandas.desistirDaEntrada();
      await entrada;
    });

    test('fechar o app não espera a aprovação', () async {
      final (lider, musico) = await dois();
      final (pedido,) = await pedir(lider, musico);
      final entrada = expectLater(pedido, cancelado);
      await musico.fechar().timeout(const Duration(seconds: 3));
      await entrada;
    });

    test('cancelar junto com a aprovação nunca deixa um lado dentro e o outro '
        'fora', () async {
      final (lider, musico) = await dois();
      for (final ms in <int>[0, 1, 2, 4, 8, 16, 32]) {
        final (pedido,) = await pedir(lider, musico);
        final entrada = pedido.then<void>((_) {}, onError: (Object _) {});
        final decisao = lider.bandas
            .aprovar(lider.bandas.pedidos.single.id)
            .then<void>((_) {}, onError: (Object _) {});
        if (ms > 0) await Future<void>.delayed(Duration(milliseconds: ms));
        musico.bandas.desistirDaEntrada();
        await entrada;
        await decisao;
        final dentro = musico.bandas.grupos.isNotEmpty;
        expect(
          await esperar(
            () => lider.bandas.membros.length == (dentro ? 2 : 1),
            limite: limiteDaRedeDeTeste,
          ),
          isTrue,
          reason: 'cancelou $ms ms depois; dentro=$dentro',
        );
        if (dentro) {
          await musico.bandas.sair();
          expect(
            await esperar(() => lider.bandas.membros.length == 1),
            isTrue,
          );
        }
      }
    }, timeout: const Timeout(Duration(minutes: 2)));
  });

  test('entrar de novo na mesma banda é recusado e não sobrescreve o estado', () async {
    final lider = await aparelho('lider');
    final musico = await aparelho('musico');
    await lider.bandas.criarGrupo(
      nome: 'Louvor',
      nomeDoAparelho: 'Android',
      tipo: TipoDeGrupo.banda,
    );
    final idBanda = lider.bandas.grupoAtivoId!;
    await _entrar(lider, musico, 'Teclado');
    final antes = await musico.cofre.ler(chaveDoEstadoDaBanda(idBanda));
    expect(antes, isNotNull);
    final convite = await lider.bandas.convidar();

    await expectLater(
      musico.bandas.entrarEmGrupo(
        convite: convite.texto,
        nomeDoAparelho: 'Teclado de novo',
      ),
      throwsA(
        isA<ErroDePareamento>().having(
          (e) => e.falha,
          'falha',
          FalhaDaBanda.jaNoGrupo,
        ),
      ),
    );
    expect(musico.bandas.grupos, hasLength(1));
    expect(
      await musico.cofre.ler(chaveDoEstadoDaBanda(idBanda)),
      antes,
      reason: 'o estado do vínculo existente não foi sobrescrito',
    );
    expect(lider.bandas.pedidos, isEmpty);
  });

  test('migra o estado legado (banda + caixa antiga) para índice e caixa por banda', () async {
    final cofre = CofreEmMemoria();
    final dir = (await Directory('${raiz.path}/legado').create()).path;
    final legado = BandaNoApp(
      cofre: cofre,
      enderecosLocais: () async => <InternetAddress>[
        InternetAddress.loopbackIPv4,
      ],
      portaDaAncora: 0,
      enderecoDoPareamento: InternetAddress.loopbackIPv4,
      portaDoFarol: null,
      intervaloDoPainel: const Duration(milliseconds: 40),
      intervaloDaCopia: const Duration(milliseconds: 200),
      intervaloDeOla: const Duration(milliseconds: 100),
      esperaDaAprovacao: const Duration(seconds: 8),
      intervaloDasCifras: const Duration(hours: 1),
      diretorioDaBiblioteca: () => dir,
    );
    await legado.restaurar();
    await legado.criar(nomeDaBanda: 'teste', nomeDoAparelho: 'Motorola');
    final id = legado.bandaId!;
    await salvarNaBiblioteca(baseDir: dir, id: 'santo', chordpro: _santo);
    expect((await legado.cifras!.enviarObra('santo')).ok, isTrue);
    expect(File('$dir/.banda_caixa.json').existsSync(), isTrue);
    expect(cofre.chaves, containsAll(<String>['aparelho', 'estado']));
    await legado.fechar();

    final manager = BandasNoApp(
      cofre: cofre,
      enderecosLocais: () async => <InternetAddress>[
        InternetAddress.loopbackIPv4,
      ],
      portaDaAncora: 0,
      enderecoDoPareamento: InternetAddress.loopbackIPv4,
      portaDoFarol: null,
      intervaloDoPainel: const Duration(milliseconds: 40),
      intervaloDaCopia: const Duration(milliseconds: 200),
      intervaloDeOla: const Duration(milliseconds: 100),
      esperaDaAprovacao: const Duration(seconds: 8),
      intervaloDasCifras: const Duration(hours: 1),
      diretorioDaBiblioteca: () => dir,
    );
    await manager.restaurar();
    expect(manager.grupos.single.bandaId, id);
    expect(manager.grupos.single.nome, 'teste');
    expect(manager.grupoAtivo!.ehAncora, isTrue);
    expect(cofre.chaves, containsAll(<String>['indice', 'estado.$id']));
    expect(cofre.chaves, isNot(contains('estado')));
    final novaCaixa = File('$dir/.bandas/$id/caixa.json');
    expect(novaCaixa.existsSync(), isTrue);
    expect(File('$dir/.banda_caixa.json').existsSync(), isFalse);
    final gravado = jsonDecode(novaCaixa.readAsStringSync()) as Map;
    expect((gravado['itens'] as List).single['cho'], isNotNull);
    await manager.fechar();
  });

  test('índice corrompido é recusado e não derruba o app', () async {
    final cofre = CofreEmMemoria();
    await cofre.gravar(
      chaveDoIndiceDeBandas,
      Uint8List.fromList(<int>[1, 2, 3]),
    );
    final a = await aparelho('a', cofre: cofre);
    expect(a.bandas.erro, isNotNull);
    expect(a.bandas.erroDoCofre, isTrue);
    expect(a.bandas.grupos, isEmpty);
    expect(a.bandas.restaurada, isTrue);
    await expectLater(
      a.bandas.criarGrupo(
        nome: 'Não',
        nomeDoAparelho: 'iPhone',
        tipo: TipoDeGrupo.banda,
      ),
      throwsA(isA<ErroDeCofre>()),
      reason: 'índice ilegível não é sobrescrito em silêncio',
    );
    await a.bandas.esquecer();
    expect(a.bandas.erro, isNull);
    expect(a.cofre.chaves, isNot(contains('indice')));
    await a.bandas.criarGrupo(
      nome: 'Agora',
      nomeDoAparelho: 'iPhone',
      tipo: TipoDeGrupo.banda,
    );
    expect(a.bandas.grupos.single.nome, 'Agora');
  });

  test('a caixa de cifras é uma por grupo', () async {
    final a = await aparelho('a');
    await a.bandas.criarGrupo(
      nome: 'Banda',
      nomeDoAparelho: 'iPhone',
      tipo: TipoDeGrupo.banda,
    );
    final idA = a.bandas.grupoAtivoId!;
    await a.bandas.criarGrupo(
      nome: 'Coral',
      nomeDoAparelho: 'iPhone',
      tipo: TipoDeGrupo.coral,
    );
    final idB = a.bandas.grupoAtivoId!;
    await salvarNaBiblioteca(baseDir: a.dir, id: 'santo', chordpro: _santo);

    final caixaA = File('${a.dir}/.bandas/$idA/caixa.json');
    final caixaB = File('${a.dir}/.bandas/$idB/caixa.json');
    expect((await a.bandas.cifrasDoGrupo(idA)!.enviarObra('santo')).ok, isTrue);
    expect(caixaA.existsSync(), isTrue);
    expect(caixaB.existsSync(), isFalse);
    expect((await a.bandas.cifrasDoGrupo(idB)!.enviarObra('santo')).ok, isTrue);
    expect(caixaB.existsSync(), isTrue);
    final emA = jsonDecode(caixaA.readAsStringSync()) as Map;
    final emB = jsonDecode(caixaB.readAsStringSync()) as Map;
    expect((emA['itens'] as List).single['id'], 'santo');
    expect((emB['itens'] as List).single['id'], 'santo');
    expect(emA['id'], isNot(emB['id']), reason: 'caixas independentes');
  });

  test('a cifra recebida de A pode ser enviada a B pelo músico', () async {
    final hostA = await aparelho('host-a');
    final musico = await aparelho('musico');
    await hostA.bandas.criarGrupo(
      nome: 'Banda A',
      nomeDoAparelho: 'Android',
      tipo: TipoDeGrupo.banda,
    );
    final idA = hostA.bandas.grupoAtivoId!;
    await musico.bandas.criarGrupo(
      nome: 'Coral B',
      nomeDoAparelho: 'iPhone',
      tipo: TipoDeGrupo.coral,
    );
    final idB = musico.bandas.grupoAtivoId!;
    await _entrar(hostA, musico, 'Teclado');
    expect(musico.bandas.grupoAtivoId, idA);
    expect(musico.bandas.grupos, hasLength(2));

    await salvarNaBiblioteca(baseDir: hostA.dir, id: 'santo', chordpro: _santo);
    expect((await hostA.bandas.cifras!.enviarObra('santo')).ok, isTrue);

    final cifrasA = musico.bandas.cifrasDoGrupo(idA)!;
    var recebeu = false;
    for (var i = 0; i < 60 && !recebeu; i++) {
      await cifrasA.buscarAgora();
      final obras = await listarBiblioteca(
        baseDir: musico.dir,
      ).catchError((Object _) => const <SongSummary>[]);
      recebeu = obras.any((o) => o.id == 'santo');
      if (!recebeu) await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    expect(recebeu, isTrue, reason: 'a cifra de A chegou ao acervo do músico');

    final cifrasB = musico.bandas.cifrasDoGrupo(idB)!;
    expect((await cifrasB.enviarObra('santo')).ok, isTrue);
    final caixaB = File('${musico.dir}/.bandas/$idB/caixa.json');
    expect(caixaB.existsSync(), isTrue);
    final gravado = jsonDecode(caixaB.readAsStringSync()) as Map;
    expect((gravado['itens'] as List).single['id'], 'santo');
  });

  test('ser removido de A apaga só A; B continua e vira o ativo', () async {
    final hostA = await aparelho('host-a');
    final musico = await aparelho('musico');
    await hostA.bandas.criarGrupo(
      nome: 'Banda A',
      nomeDoAparelho: 'Android',
      tipo: TipoDeGrupo.banda,
    );
    final idA = hostA.bandas.grupoAtivoId!;
    await musico.bandas.criarGrupo(
      nome: 'Coral B',
      nomeDoAparelho: 'iPhone',
      tipo: TipoDeGrupo.coral,
    );
    final idB = musico.bandas.grupoAtivoId!;
    await _entrar(hostA, musico, 'Teclado');
    expect(musico.bandas.grupoAtivoId, idA);

    await hostA.bandas.remover(hostA.bandas.membros.last.chave);
    expect(
      await esperar(
        () => musico.bandas.grupos.length == 1,
        limite: limiteDaRedeDeTeste,
      ),
      isTrue,
      reason: 'o músico removido perde só o vínculo com A',
    );
    expect(musico.bandas.grupos.single.bandaId, idB);
    expect(musico.bandas.grupoAtivoId, idB);
    expect(musico.bandas.papel, PapelNaBanda.ancora);
    expect(musico.bandas.saida, MotivoDaSaida.removido);
    expect(musico.cofre.chaves, isNot(contains('estado.$idA')));
    expect(musico.cofre.chaves, contains('estado.$idB'));
  });

  test('o sucessor que assume em A vira âncora de A e continua âncora de B', () async {
    final hostA = await aparelho('host-a');
    final musico = await aparelho('musico');
    await hostA.bandas.criarGrupo(
      nome: 'Banda A',
      nomeDoAparelho: 'Android',
      tipo: TipoDeGrupo.banda,
    );
    final idA = hostA.bandas.grupoAtivoId!;
    await musico.bandas.criarGrupo(
      nome: 'Coral B',
      nomeDoAparelho: 'iPhone',
      tipo: TipoDeGrupo.coral,
    );
    final idB = musico.bandas.grupoAtivoId!;
    await _entrar(hostA, musico, 'Teclado');
    await hostA.bandas.designarSucessor(hostA.bandas.membros.last.chave);
    expect(
      await esperar(
        () => musico.bandas.souSucessor,
        limite: limiteDaRedeDeTeste,
      ),
      isTrue,
    );
    await musico.bandas.assumir();
    expect(musico.bandas.grupoAtivoId, idA);
    expect(musico.bandas.papel, PapelNaBanda.ancora);
    expect(
      musico.bandas.grupos.firstWhere((g) => g.bandaId == idA).ehAncora,
      isTrue,
    );
    expect(
      musico.bandas.grupos.firstWhere((g) => g.bandaId == idB).ehAncora,
      isTrue,
    );
    await musico.bandas.selecionarGrupo(idB);
    expect(musico.bandas.papel, PapelNaBanda.ancora);
    expect(musico.bandas.nomeDaBanda, 'Coral B');
  });

  test('o teto de 32 grupos recusa criar outro sem tocar no índice', () async {
    final cofre = CofreEmMemoria();
    final vinculos = <VinculoDaBanda>[
      for (var i = 0; i < IndiceDeBandas.maxVinculos; i++)
        VinculoDaBanda(
          bandaId: i.toRadixString(16).padLeft(32, '0'),
          nome: 'Grupo $i',
          tipo: TipoDeGrupo.banda,
          papel: PapelGuardado.ancora,
          vistoEm: 1,
        ),
    ];
    final indice = IndiceDeBandas(
      vinculos: vinculos,
      ativa: vinculos.first.bandaId,
    );
    await cofre.gravar(chaveDoIndiceDeBandas, indice.codificar());
    final a = await aparelho('a', cofre: cofre);
    await expectLater(
      a.bandas.criarGrupo(
        nome: 'Extra',
        nomeDoAparelho: 'iPhone',
        tipo: TipoDeGrupo.banda,
      ),
      throwsA(
        isA<ErroDePareamento>().having(
          (e) => e.falha,
          'falha',
          FalhaDaBanda.limiteDeGrupos,
        ),
      ),
    );
    expect(
      IndiceDeBandas.decodificar(
        (await cofre.ler(chaveDoIndiceDeBandas))!,
      ).vinculos,
      hasLength(IndiceDeBandas.maxVinculos),
    );
  });

  test('um vínculo corrompido não impede os outros de abrir', () async {
    final a = await aparelho('a');
    await a.bandas.criarGrupo(
      nome: 'Bom',
      nomeDoAparelho: 'iPhone',
      tipo: TipoDeGrupo.banda,
    );
    final idBom = a.bandas.grupoAtivoId!;
    await a.bandas.criarGrupo(
      nome: 'Ruim',
      nomeDoAparelho: 'iPhone',
      tipo: TipoDeGrupo.banda,
    );
    final idRuim = a.bandas.grupoAtivoId!;
    await a.fechar();
    await a.cofre.gravar(
      chaveDoEstadoDaBanda(idRuim),
      Uint8List.fromList(<int>[1, 2, 3]),
    );
    final b = await _Dispositivo.novo(a.dir, cofre: a.cofre);
    abertos.add(b);
    expect(b.bandas.grupos, hasLength(2));
    expect(b.bandas.grupos.firstWhere((g) => g.bandaId == idBom).erro, isNull);
    expect(b.bandas.grupos.firstWhere((g) => g.bandaId == idRuim).erro, isNotNull);
    await b.bandas.selecionarGrupo(idBom);
    expect(b.bandas.papel, PapelNaBanda.ancora);
    expect(b.bandas.nomeDaBanda, 'Bom');
  });

}
