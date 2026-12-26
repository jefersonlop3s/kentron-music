//! E-016, F1.4: do Início ao Palco, seguindo quem conduz, em dois toques.
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:kentron_app/src/stage/home_page.dart';
import 'package:kentron_app/src/stage/sessao_de_palco.dart';
import 'package:kentron_app/src/stage/sessao_mesh.dart';
import 'package:material_ui/material_ui.dart';

import 'suporte/banda_falsa.dart';
import 'suporte/palco_de_teste.dart';

/// O aparelho do Bruno, na banda que Ana conduz.
BandaFalsa _bandaDoBruno(TransporteDeSessao rede) => bandaDaAna(rede)
  ..papel = PapelNaBanda.membro
  ..possoPublicar = false
  ..minhaChave = 'chave-Bruno';

final _seguir = find.byKey(const Key('palco-seguir'));

void main() {
  setUpAll(carregarFontesDoPalco);

  /// Ana conduz do outro lado da rede; [passar] publica uma posição.
  (TransporteEmMemoria, void Function(String musica), List<MensagemDeSessao>)
  ana() {
    final (dela, dele) = TransporteEmMemoria.par();
    final respostas = <MensagemDeSessao>[];
    dela.recebidas.listen(
      (t) => respostas.add(MensagemDeSessao.decodificar(t)!),
    );
    var seq = 0;
    return (
      dele,
      (musica) => dela.enviar(
        MensagemDeSessao.estado(
          sessao: 's1',
          lider: 'chave-Ana',
          seq: ++seq,
          musica: musica,
          indice: idsDoPalco.indexOf(musica),
        ).codificar(),
      ),
      respostas,
    );
  }

  testWidgets('do Início, seguindo quem conduz, em dois toques', (
    tester,
  ) async {
    final (rede, passar, respostas) = ana();
    final sessao = SessaoDePalco(musicas: idsDoPalco);
    await montarPalco(
      tester,
      HomePage(
        diretorioBase: '/tmp/biblioteca',
        relogio: () => DateTime(2026, 12, 26, 9),
        carregarBiblioteca: ({required baseDir}) async => const <SongSummary>[],
        carregarAgenda: ({required baseDir}) async => <EventoAgenda>[
          EventoAgenda(
            id: 'e1',
            nome: 'Culto da manhã',
            data: '2026-12-27',
            execucoes: <ExecucaoAgenda>[
              for (final id in idsDoPalco)
                ExecucaoAgenda(
                  songId: id,
                  titulo: 'Música $id',
                  atribuicoes: const <AtribuicaoAgenda>[],
                ),
            ],
            participantes: const <ParticipanteAgenda>[],
            core: 'kentron_ffi',
          ),
        ],
        abrirSetlist: (ids, diretorio, tons, {capos, bpms, compassos}) =>
            palcoDeTeste(sessao: sessao),
      ),
      banda: _bandaDoBruno(rede),
    );
    // Toque 1.
    await tester.tap(find.byKey(const Key('agenda-proximo-palco')));
    await tester.pumpAndSettle();
    expect(_seguir, findsNothing, reason: 'ninguém conduz ainda');

    passar('c');
    await tester.pumpAndSettle();
    expect(find.text('Ana está no palco'), findsOneWidget);
    expect(respostas, isEmpty, reason: 'olhar não conta como acompanhar');
    expect(sessao.local, 0, reason: 'a página não anda sem a pessoa pedir');

    // Toque 2.
    await tester.tap(_seguir);
    await tester.pump();
    passar('c');
    await tester.pumpAndSettle();
    expect(sessao.local, 2);
    expect(_seguir, findsNothing);
    expect(respostas.last.tipo, 'ack');
    expect(find.textContaining('Seguindo Ana'), findsOneWidget);
  });

  testWidgets(
    'a faixa some quando quem conduz para, e “Agora não” vale até lá',
    (tester) async {
      final (rede, passar, _) = ana();
      await montarPalco(
        tester,
        palcoDeTeste(
          sessao: SessaoDePalco(musicas: idsDoPalco),
          tempoSemSync: const Duration(seconds: 3),
        ),
        banda: _bandaDoBruno(rede),
      );
      passar('a');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('palco-seguir-dispensar')));
      await tester.pumpAndSettle();
      passar('b');
      await tester.pumpAndSettle();
      expect(_seguir, findsNothing, reason: 'a pessoa disse agora não');

      await tester.pump(const Duration(seconds: 4));
      passar('b');
      await tester.pumpAndSettle();
      expect(_seguir, findsOneWidget, reason: 'é outra entrada no palco');

      await tester.pump(const Duration(seconds: 4));
      expect(_seguir, findsNothing, reason: 'ninguém conduz mais');
    },
  );

  testWidgets('quem conduz não recebe convite para seguir', (tester) async {
    final (rede, passar, _) = ana();
    await montarPalco(
      tester,
      palcoDeTeste(sessao: SessaoDePalco(musicas: idsDoPalco)),
      banda: bandaDaAna(rede),
    );
    passar('b');
    await tester.pumpAndSettle();
    expect(_seguir, findsNothing);
  });

  testWidgets('a faixa cabe com nome comprido e letra do aparelho em 200%', (
    tester,
  ) async {
    for (final tela in <Size>[const Size(320, 640), iphone8, tablet]) {
      final (rede, passar, _) = ana();
      final banda = _bandaDoBruno(rede)
        ..membros = [
          membroDeTeste('Maria Aparecida dos Santos Oliveira', host: true),
        ];
      await montarPalco(
        tester,
        palcoDeTeste(sessao: SessaoDePalco(musicas: idsDoPalco)),
        tamanho: tela,
        texto: 2,
        banda: banda,
      );
      passar('a');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '$tela');
      expect(tester.getSize(_seguir).height, greaterThanOrEqualTo(48));
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });
}
