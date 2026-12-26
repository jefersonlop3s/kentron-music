//! E-016, Fase 3 no aparelho, com o núcleo, a rede (só `127.0.0.1`) e o disco de
//! verdade: colar a mensagem do convite, dizer o nome, ser aprovado, seguir quem
//! conduz pela tela Banda e cadastrar uma pessoa. Cofre em memória; pasta própria,
//! apagada no fim.
//!
//!   flutter test integration_test/entrar_fase3_plataforma_test.dart -d <device>
//!
//! No Android, conceda a câmera antes: o teste a abre, e o pedido de permissão que
//! sobra na tela impede o próximo teste de abrir o app.
//!
//!   adb -s <device> shell pm grant com.kentron.kentron_app android.permission.CAMERA
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/frb_generated.dart';
import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:kentron_app/src/stage/banda_no_palco.dart';
import 'package:kentron_app/src/stage/banda_page.dart';
import 'package:kentron_app/src/stage/banda_scope.dart';
import 'package:kentron_app/src/stage/bandas_no_app.dart';
import 'package:kentron_app/src/stage/cofre_da_banda.dart';
import 'package:kentron_app/src/stage/comunidade_page.dart';
import 'package:kentron_app/src/stage/sessao_de_palco.dart';
import 'package:kentron_app/src/stage/sessao_mesh.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

BandasNoApp _aparelho(String base) => BandasNoApp(
  cofre: CofreEmMemoria(),
  enderecosLocais: () async => <InternetAddress>[
    InternetAddress.loopbackIPv4,
  ],
  portaDaAncora: 0,
  portaDoFarol: null,
  intervaloDoPainel: const Duration(milliseconds: 80),
  intervaloDaCopia: const Duration(milliseconds: 400),
  intervaloDeOla: const Duration(milliseconds: 200),
  esperaDaAprovacao: const Duration(minutes: 2),
  intervaloDasCifras: const Duration(hours: 1),
  aceitarAtualizacaoDaBanda: () async => false,
  diretorioDaBiblioteca: () => base,
);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(RustLib.init);

  late Directory raiz;

  setUp(() async {
    final docs = await getApplicationDocumentsDirectory();
    raiz = Directory(
      '${docs.path}/prova-fase3-${DateTime.now().microsecondsSinceEpoch}',
    )..createSync(recursive: true);
    addTearDown(() => raiz.deleteSync(recursive: true));
  });

  /// A rede e o núcleo respondem fora do relógio do teste.
  Future<void> esperar(
    WidgetTester tester,
    bool Function() pronto,
    String oQue,
  ) async {
    final fim = DateTime.now().add(const Duration(seconds: 30));
    while (!pronto()) {
      if (DateTime.now().isAfter(fim)) {
        final naTela = find
            .byType(Text)
            .evaluate()
            .map((e) => (e.widget as Text).data);
        fail('não aconteceu: $oQue\nna tela: ${naTela.join(' | ')}');
      }
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> tocar(WidgetTester tester, Finder alvo) async {
    await esperar(tester, () => alvo.evaluate().isNotEmpty, '$alvo');
    await tester.ensureVisible(alvo.first);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(alvo.first);
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('do convite por mensagem a seguir quem conduz', (tester) async {
    for (final (id, titulo) in <(String, String)>[
      ('rio', 'Rio de Quinta'),
      ('rua', 'Rua da Estação'),
    ]) {
      await salvarNaBiblioteca(
        baseDir: raiz.path,
        id: id,
        chordpro: '{title: $titulo}\n{key: G}\n[G]la [D]la\n',
      );
    }
    final ana = _aparelho('${raiz.path}/ana');
    final bruno = _aparelho(raiz.path);
    addTearDown(ana.fechar);
    addTearDown(bruno.fechar);
    await ana.restaurar();
    await bruno.restaurar();
    await ana.criarGrupo(
      nome: 'Banda Quintal',
      nomeDoAparelho: 'Ana',
      tipo: TipoDeGrupo.banda,
    );
    final convite = await ana.convidar();

    final nomes = <String>[];
    await tester.pumpWidget(
      BandaScope(
        banda: bruno,
        child: KentronApp(
          key: UniqueKey(),
          locale: const Locale('pt'),
          home: BandaPage(
            nomeDoAparelhoPadrao: '',
            lembrarNome: nomes.add,
            carregarBiblioteca: ({required baseDir}) =>
                listarBiblioteca(baseDir: raiz.path),
            palco: (banda, biblioteca) => BandaNoPalco(
              banda: banda,
              carregarBiblioteca: biblioteca,
              diretorio: raiz.path,
            ),
          ),
        ),
      ),
    );
    // A câmera abre direto; quem não consegue ler cola dali mesmo.
    await tocar(tester, find.byKey(const Key('banda-ler-qr')));
    await tocar(tester, find.byKey(const Key('camera-colar-convite')));
    await tester.enterText(
      find.byKey(const Key('banda-campo-convite')),
      'Convite para a Banda Quintal.\n\n${convite.texto}\n',
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tocar(tester, find.byKey(const Key('banda-colar-continuar')));

    // O nome da banda vem do convite, lido pelo núcleo.
    final daBanda = find.byKey(const Key('banda-do-convite'));
    await esperar(tester, () => daBanda.evaluate().isNotEmpty, 'o convite');
    expect(tester.widget<Text>(daBanda).data, 'Banda Quintal');
    await tester.enterText(
      find.byKey(const Key('banda-campo-nome-do-aparelho')),
      'Bruno',
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tocar(tester, find.byKey(const Key('banda-entrar-confirmar')));

    await esperar(tester, () => ana.pedidos.isNotEmpty, 'o pedido chegar');
    final codigo = find.byKey(const Key('banda-codigo'));
    await esperar(tester, () => codigo.evaluate().isNotEmpty, 'o número');
    expect(ana.pedidos.single.nome, 'Bruno');
    expect(
      tester.widget<Text>(codigo).data,
      ana.pedidos.single.codigo,
      reason: 'o mesmo número nos dois aparelhos',
    );
    await ana.aprovar(ana.pedidos.single.id);
    await esperar(
      tester,
      () => bruno.papel == PapelNaBanda.membro && daBanda.evaluate().isEmpty,
      'voltar para a Banda já dentro',
    );
    expect(nomes, <String>['Bruno']);

    // Ana conduz a segunda música; Bruno segue com um toque.
    final sessao = SessaoDePalco(musicas: <String>['rio', 'rua'], atual: 1);
    final publicador = PublicadorDeSessao(
      transporte: TransporteEmprestado(ana.transporte!),
      sessao: sessao,
      device: 'ana',
      intervalo: const Duration(milliseconds: 500),
    );
    addTearDown(publicador.dispose);
    await esperar(
      tester,
      () => find.text('Ana está no palco agora').evaluate().isNotEmpty,
      'o aviso de quem está no palco',
    );
    await esperar(
      tester,
      () => find.text('Rua da Estação').evaluate().isNotEmpty,
      'o nome da música',
    );
    await tocar(tester, find.byKey(const Key('banda-seguir')));
    await esperar(
      tester,
      () => find.textContaining('Seguindo Ana').evaluate().isNotEmpty,
      'seguir sem outro toque',
    );
    sessao.anterior();
    await esperar(
      tester,
      () => find.textContaining('Rio de Quinta').evaluate().isNotEmpty,
      'a página virar com a banda',
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('cadastrar alguém só com o nome', (tester) async {
    await tester.pumpWidget(
      KentronApp(
        key: UniqueKey(),
        locale: const Locale('pt'),
        home: ComunidadePage(diretorioBase: raiz.path),
      ),
    );
    await tocar(tester, find.byType(FloatingActionButton));
    final nome = find.byKey(const Key('pessoa-nome'));
    await esperar(tester, () => nome.evaluate().isNotEmpty, 'a pessoa nova');
    await tester.enterText(nome, 'Carla');
    await tester.pump(const Duration(milliseconds: 300));
    await tocar(tester, find.byKey(const Key('pessoa-salvar')));
    await esperar(
      tester,
      () =>
          nome.evaluate().isEmpty && find.text('Carla').evaluate().isNotEmpty,
      'Carla na lista',
    );
    expect(tester.takeException(), isNull);
  });
}
