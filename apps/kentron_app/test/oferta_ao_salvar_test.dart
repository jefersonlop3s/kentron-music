//! A oferta de "Enviar à banda" ao **salvar** uma cifra nova (ADR-0039, regra 3):
//! a biblioteca importa ou cola, diz que entrou e, numa banda, deixa o botão na
//! mesma barra. **Nunca envia sozinha**: o envio é o toque do músico. A função de
//! verdade (caixa, rede, aplicador) é provada em `cifras_na_banda_test.dart`;
//! aqui se prova o que a **tela** oferece e o que ela pede.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/main.dart';
import 'package:kentron_app/src/design/kentron_widgets.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/revisoes.dart';
import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:kentron_app/src/stage/cifras_da_banda.dart';
import 'package:kentron_app/src/stage/library_page.dart';
import 'package:material_ui/material_ui.dart';

import 'apoio_de_erro.dart';
import 'suporte/banda_falsa.dart';
import 'suporte/cifras_falsas.dart';
import 'suporte/leitor_de_cifra_falso.dart';
import 'suporte/resultado_da_cifra.dart';

SongSummary _obra(String id, String titulo) => SongSummary(
  id: id,
  title: titulo,
  titulo: titulo,
  core: 'falso',
  sections: 0,
  chords: const <String>[],
  temGravacao: false,
);

BandaFalsa _numaBanda(CifrasFalsas cifras) => BandaFalsa()
  ..papel = PapelNaBanda.membro
  ..nomeDaBanda = 'Louvor'
  ..minhaChave = 'aa11'
  ..cifras = cifras;

const _botao = Key('oferta-enviar-a-banda');

void main() {
  late Directory temp;
  late List<String> salvos;
  late List<OrigemDaCifra?> origens;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('kentron-oferta');
    definirBibliotecaDirParaTeste(temp.path);
    salvos = <String>[];
    origens = <OrigemDaCifra?>[];
  });

  tearDown(() async {
    definirBibliotecaDirParaTeste(null);
    if (temp.existsSync()) await temp.delete(recursive: true);
  });

  LibraryPage biblioteca({
    ArquivoDeCifraEscolhido? arquivo,
    String texto = '{title: Santo}\n[C]Santo\n',
    List<SongSummary> atuais = const <SongSummary>[],
    String titulo = 'Santo',
    bool falhaAoSalvar = false,
  }) => LibraryPage(
    listar: ({required String baseDir}) async => atuais,
    escolherArquivo: () async => arquivo,
    lerArquivo: (_) async => texto,
    salvarCifra:
        ({
          required String baseDir,
          required String id,
          required String chordpro,
          OrigemDaCifra? origem,
        }) async {
          if (falhaAoSalvar) throw StateError('disco cheio');
          salvos.add(id);
          origens.add(origem);
          return resultadoDaPrimeira(id);
        },
    salvarMusicXml:
        ({
          required String baseDir,
          required String id,
          required String fonte,
        }) async {
          salvos.add(id);
          return resultadoDaPrimeira(id);
        },
    leitor: leitorFalso(),
    tituloDe: (String _, {required bool musicXml}) async => titulo,
  );

  Future<void> montar(
    WidgetTester tester,
    Widget tela, {
    BandaDaTela? banda,
  }) async {
    await tester.pumpWidget(
      KentronApp(locale: const Locale('pt'), banda: banda, home: tela),
    );
    await tester.pumpAndSettle();
  }

  Future<void> abrirMais(WidgetTester tester, String item) async {
    await tester.tap(
      find.descendant(
        of: find.byType(KentronAppBar),
        matching: find.byIcon(Icons.add),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(item).last);
    await tester.pumpAndSettle();
  }

  const arquivo = (caminho: '/tmp/santo.cho', nome: 'santo.cho');

  group('importar do arquivo', () {
    testWidgets('numa banda, a barra traz o botão e nada foi enviado ainda', (
      tester,
    ) async {
      final cifras = CifrasFalsas();
      await montar(
        tester,
        biblioteca(arquivo: arquivo),
        banda: _numaBanda(cifras),
      );
      await abrirMais(tester, 'Um arquivo de cifra');

      expect(salvos, <String>['santo']);
      expect(find.textContaining('Santo importada'), findsOneWidget);
      expect(find.byKey(_botao), findsOneWidget);
      expect(find.text('Enviar à banda'), findsOneWidget);
      expect(
        cifras.chamadas,
        isEmpty,
        reason: 'oferecer não é enviar: o envio é o toque do músico',
      );
    });

    testWidgets('o toque manda exatamente a obra que entrou e diz que foi', (
      tester,
    ) async {
      final cifras = CifrasFalsas();
      await montar(
        tester,
        biblioteca(
          arquivo: arquivo,
          atuais: <SongSummary>[_obra('santo', 'Santo')],
        ),
        banda: _numaBanda(cifras),
      );
      await abrirMais(tester, 'Um arquivo de cifra');
      await tester.tap(find.byKey(_botao));
      await tester.pumpAndSettle();

      expect(salvos, <String>['santo-2']);
      expect(cifras.chamadas, <String>['obra:santo-2']);
      expect(find.text('Enviada à banda.'), findsOneWidget);
    });

    testWidgets('quem não toca não envia: a barra some e nada sai', (
      tester,
    ) async {
      final cifras = CifrasFalsas();
      await montar(
        tester,
        biblioteca(arquivo: arquivo),
        banda: _numaBanda(cifras),
      );
      await abrirMais(tester, 'Um arquivo de cifra');
      expect(find.byKey(_botao), findsOneWidget);

      await tester.pump(const Duration(seconds: 12));
      await tester.pumpAndSettle();

      expect(find.byKey(_botao), findsNothing);
      expect(cifras.chamadas, isEmpty);
    });

    testWidgets('fora de uma banda a frase sai como sempre, sem botão', (
      tester,
    ) async {
      await montar(tester, biblioteca(arquivo: arquivo));
      await abrirMais(tester, 'Um arquivo de cifra');
      expect(find.textContaining('Santo importada'), findsOneWidget);
      expect(find.byKey(_botao), findsNothing);

      await montar(tester, biblioteca(arquivo: arquivo), banda: BandaFalsa());
      await abrirMais(tester, 'Um arquivo de cifra');
      expect(find.byKey(_botao), findsNothing, reason: 'banda sem a função');
    });

    testWidgets('uma partitura MusicXML também se oferece, pelo id dela', (
      tester,
    ) async {
      final cifras = CifrasFalsas();
      await montar(
        tester,
        biblioteca(
          arquivo: (caminho: '/tmp/santo.musicxml', nome: 'santo.musicxml'),
          texto: '<score-partwise/>',
        ),
        banda: _numaBanda(cifras),
      );
      await abrirMais(tester, 'Um arquivo de cifra');
      await tester.tap(find.byKey(_botao));
      await tester.pumpAndSettle();

      expect(cifras.chamadas, <String>['obra:santo']);
    });

    testWidgets('se a gravação falhou, não há o que oferecer', (tester) async {
      final cifras = CifrasFalsas();
      await montar(
        tester,
        biblioteca(arquivo: arquivo, falhaAoSalvar: true),
        banda: _numaBanda(cifras),
      );
      await abrirMais(tester, 'Um arquivo de cifra');

      expect(find.byKey(_botao), findsNothing);
      await esperarDetalheDoErro(tester, 'disco cheio');
      expect(cifras.chamadas, isEmpty);
    });

    testWidgets('a banda recusa por tamanho: a tela diz o limite', (
      tester,
    ) async {
      final cifras = CifrasFalsas()
        ..respostaDaObra = const RespostaDoEnvio.recusado(
          MotivoDaRecusa.grandeDemais,
        );
      await montar(
        tester,
        biblioteca(arquivo: arquivo),
        banda: _numaBanda(cifras),
      );
      await abrirMais(tester, 'Um arquivo de cifra');
      await tester.tap(find.byKey(_botao));
      await tester.pumpAndSettle();

      expect(find.textContaining('12 KiB'), findsOneWidget);
    });

    testWidgets('sem contato com a âncora, o toque só avisa', (tester) async {
      final cifras = CifrasFalsas()..falharCom = StateError('sem rede');
      await montar(
        tester,
        biblioteca(arquivo: arquivo),
        banda: _numaBanda(cifras),
      );
      await abrirMais(tester, 'Um arquivo de cifra');
      await tester.tap(find.byKey(_botao));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(cifras.chamadas, <String>['obra:santo']);
    });

    testWidgets('o toque chega depois de a biblioteca fechar: ainda envia', (
      tester,
    ) async {
      final cifras = CifrasFalsas();
      await montar(
        tester,
        Builder(
          builder: (BuildContext context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => biblioteca(arquivo: arquivo),
                ),
              ),
              child: const Text('abrir biblioteca'),
            ),
          ),
        ),
        banda: _numaBanda(cifras),
      );
      await tester.tap(find.text('abrir biblioteca'));
      await tester.pumpAndSettle();
      await abrirMais(tester, 'Um arquivo de cifra');
      expect(find.byKey(_botao), findsOneWidget);

      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();
      expect(find.byType(LibraryPage), findsNothing);

      await tester.tap(find.byKey(_botao));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(cifras.chamadas, <String>['obra:santo']);
      expect(find.text('Enviada à banda.'), findsOneWidget);
    });
  });

  group('colar a cifra', () {
    Future<void> colar(WidgetTester tester, String texto) async {
      await abrirMais(tester, 'Uma cifra copiada');
      await tester.enterText(find.byKey(const Key('colar-texto')), texto);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      final mesma = find.byKey(const Key('colar-mesma'));
      if (mesma.evaluate().isNotEmpty) await tester.tap(mesma);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('colar-salvar')));
      await tester.pumpAndSettle();
    }

    testWidgets('a obra nova se oferece, e o toque manda o id dela', (
      tester,
    ) async {
      final cifras = CifrasFalsas();
      await montar(tester, biblioteca(), banda: _numaBanda(cifras));
      await colar(tester, '{title: Santo}\n[C]Santo\n');

      expect(salvos, <String>['santo']);
      expect(
        origens,
        <OrigemDaCifra?>[OrigemDaCifra.colada],
        reason: 'o texto foi colado, e o histórico diz isso',
      );
      expect(find.byKey(_botao), findsOneWidget);
      expect(cifras.chamadas, isEmpty);

      await tester.tap(find.byKey(_botao));
      await tester.pumpAndSettle();
      expect(cifras.chamadas, <String>['obra:santo']);
    });

    testWidgets('colar o mesmo título numa obra que só tinha a gravação: a '
        'cifra passou a ser a em uso, e a oferta a segue', (tester) async {
      final cifras = CifrasFalsas();
      await montar(
        tester,
        biblioteca(atuais: <SongSummary>[_obra('santo', 'Santo')]),
        banda: _numaBanda(cifras),
      );
      await colar(tester, '{title: Santo}\n[C]Santo de novo\n');

      expect(salvos, <String>['santo']);
      expect(find.byKey(_botao), findsOneWidget);
      expect(cifras.chamadas, isEmpty, reason: 'oferecer não é enviar');
    });

    testWidgets('fora de uma banda, colar não ganha botão', (tester) async {
      await montar(tester, biblioteca());
      await colar(tester, '{title: Santo}\n[C]Santo\n');

      expect(salvos, <String>['santo']);
      expect(find.byKey(_botao), findsNothing);
    });

    testWidgets('colar outra em seguida: o aviso da primeira não cobre o '
        'Salvar', (tester) async {
      await montar(tester, biblioteca());
      await colar(tester, '{title: Santo}\n[C]Santo\n');
      expect(find.byType(SnackBar), findsOneWidget);

      await colar(tester, '{title: Outra}\n[C]Outra\n');
      expect(salvos, <String>['santo', 'outra']);
    });

    testWidgets('voltar sem colar não salva nem oferece', (tester) async {
      final cifras = CifrasFalsas();
      await montar(tester, biblioteca(), banda: _numaBanda(cifras));
      await abrirMais(tester, 'Uma cifra copiada');
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      expect(salvos, isEmpty);
      expect(find.byKey(_botao), findsNothing);
    });
  });
}
