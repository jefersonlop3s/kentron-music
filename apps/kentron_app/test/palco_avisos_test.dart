//! E-016, F1.5: avisar a banda sem perder a cifra de vista, e saber quem recebeu.
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/banda.dart';
import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:kentron_app/src/stage/cues_de_palco.dart';
import 'package:kentron_app/src/stage/sessao_de_palco.dart';
import 'package:kentron_app/src/stage/sessao_mesh.dart';
import 'package:material_ui/material_ui.dart';

import 'suporte/banda_falsa.dart';
import 'suporte/palco_de_teste.dart';

MembroVisto membro(String nome, {bool host = false}) => MembroVisto(
  chave: 'chave-$nome',
  id: nome,
  nome: nome,
  ehHost: host,
  desde: 0,
  capacidades: 0,
);

/// A banda de quem conduz: Ana é quem está com o aparelho.
BandaFalsa bandaDaAna(TransporteDeSessao rede) => BandaFalsa()
  ..papel = PapelNaBanda.ancora
  ..possoPublicar = true
  ..minhaChave = 'chave-Ana'
  ..transporte = rede
  ..membros = <MembroVisto>[
    membro('Ana', host: true),
    membro('Bruno'),
    membro('Carla'),
    membro('Davi'),
    membro('Edu'),
  ];

void main() {
  setUpAll(carregarFontesDoPalco);

  for (final (nome, tela) in <(String, Size)>[
    ('celular', celular),
    ('iPhone 8', iphone8),
  ]) {
    testWidgets(
      '$nome: a folha cobre no máximo 40% da tela, com os oito botões '
      'inteiros e uma estrofe toda à vista',
      (tester) async {
        final (lider, _) = TransporteEmMemoria.par();
        await montarPalco(
          tester,
          palcoDeTeste(
            sessao: SessaoDePalco(musicas: idsDoPalco),
            rede: lider,
            // Como a música da foto: cada linha quebra em duas.
            cifra: cifraDeTeste(resto: ', que segue até quebrar em duas'),
          ),
          tamanho: tela,
        );
        await entrarNaRede(tester, conduz: true);
        await tester.tap(find.byTooltip('Avisar'));
        await tester.pumpAndSettle();

        final folha = tester.getRect(find.byType(BottomSheet));
        expect(folha.height, lessThanOrEqualTo(tela.height * .4 + .5));
        final botoes = <Rect>[
          for (final tipo in TipoDeCue.values)
            tester.getRect(find.byKey(Key('cue-${tipo.codigo}'))),
          tester.getRect(find.byKey(const Key('sessao-talkback-enviar'))),
        ];
        for (final b in botoes) {
          expect(b.height, greaterThanOrEqualTo(48));
          expect(b.width, greaterThanOrEqualTo(88));
          expect(b.top, greaterThanOrEqualTo(folha.top));
          expect(
            b.bottom,
            lessThanOrEqualTo(folha.bottom - 8),
            reason: 'borda',
          );
        }
        expect(find.text('Ninguém acompanha ainda'), findsOneWidget);

        // A primeira parte da música, do nome à última linha, fica descoberta.
        final alto = tester.getRect(find.text('Parte 1'));
        final baixo = tester
            .renderObjectList<RenderParagraph>(find.byType(RichText))
            .firstWhere(
              (p) => p.text.toPlainText().contains('linha 4 da letra'),
            );
        expect(alto.top, greaterThan(0));
        expect(
          baixo.localToGlobal(Offset(0, baixo.size.height)).dy,
          lessThanOrEqualTo(folha.top),
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('com a letra do aparelho em 200%, os oito botões continuam ao '
      'alcance dentro da folha', (tester) async {
    for (final tela in <Size>[celular, iphone8]) {
      for (final idioma in <String>['pt', 'en', 'es']) {
        final (lider, _) = TransporteEmMemoria.par();
        await montarPalco(
          tester,
          palcoDeTeste(
            sessao: SessaoDePalco(musicas: idsDoPalco),
            rede: lider,
          ),
          tamanho: tela,
          idioma: idioma,
        );
        await tester.tap(find.byKey(const Key('sessao-rede')));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(TextButton).first);
        await tester.pumpAndSettle();
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('sessao-cues')));
        await tester.pumpAndSettle();
        final escrever = find.byKey(const Key('sessao-talkback-enviar'));
        await tester.ensureVisible(escrever);
        await tester.pumpAndSettle();
        expect(tester.getRect(escrever).bottom, lessThanOrEqualTo(tela.height));
        expect(tester.takeException(), isNull, reason: '$tela $idioma');
        await tester.pumpWidget(const SizedBox.shrink());
      }
    }
  });

  testWidgets('a folha diz quantos acompanham, e um toque mostra quem falta', (
    tester,
  ) async {
    final (lider, banda) = TransporteEmMemoria.par();
    final recebidas = <MensagemDeSessao>[];
    banda.recebidas.listen(
      (t) => recebidas.add(MensagemDeSessao.decodificar(t)!),
    );
    await montarPalco(
      tester,
      palcoDeTeste(
        sessao: SessaoDePalco(musicas: idsDoPalco),
        rede: lider,
      ),
      banda: bandaDaAna(lider),
    );
    await entrarNaRede(tester, conduz: true);
    final estado = recebidas.lastWhere((m) => m.ehEstado);
    void responder(String nome, {bool livre = false}) => banda.enviar(
      MensagemDeSessao.ack(
        sessao: estado.sessao,
        device: 'chave-$nome',
        seq: estado.seq,
        livre: livre,
      ).codificar(),
    );
    responder('Bruno');
    responder('Carla', livre: true);
    banda.enviar(
      MensagemDeSessao.falta(
        sessao: estado.sessao,
        device: 'chave-Davi',
        seq: estado.seq,
        musica: estado.musica!,
      ).codificar(),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Avisar'));
    await tester.pumpAndSettle();
    expect(find.text('1 de 4 acompanha'), findsOneWidget);
    // Chega mais um com a folha aberta.
    responder('Edu');
    await tester.pumpAndSettle();
    expect(find.text('2 de 4 acompanham'), findsOneWidget);

    await tester.tap(find.byKey(const Key('avisos-quem')));
    await tester.pumpAndSettle();
    for (final (nome, como) in <(String, String)>[
      ('Bruno', 'Na página'),
      ('Carla', 'Por conta própria'),
      ('Davi', 'Sem a música'),
      ('Edu', 'Na página'),
    ]) {
      final linha = find.ancestor(
        of: find.text(nome),
        matching: find.byType(Row),
      );
      expect(
        find.descendant(of: linha.first, matching: find.text(como)),
        findsOneWidget,
        reason: nome,
      );
    }
    expect(find.text('Ana'), findsNothing, reason: 'quem conduz não se segue');
    await tester.tapAt(const Offset(200, 200));
    await tester.pumpAndSettle();

    // O aviso sai num toque, a folha fecha e a tela diz quantos receberam.
    await tester.tap(find.byTooltip('Avisar'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('cue-repetir_refrao')));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    final cue = recebidas.singleWhere((m) => m.ehCue);
    expect(cue.cue, 'repetir_refrao');
    expect(
      find.text('Aviso: Repetir refrão · recebido por 0 de 4'),
      findsOneWidget,
    );
    banda.enviar(
      MensagemDeSessao.ackCue(
        sessao: cue.sessao,
        device: 'chave-Bruno',
        seq: cue.seq,
      ).codificar(),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Aviso: Repetir refrão · recebido por 1 de 4'),
      findsOneWidget,
    );
  });

  testWidgets('quem segue por conta própria diz isso a quem conduz', (
    tester,
  ) async {
    final (daqui, lider) = TransporteEmMemoria.par();
    final respostas = <MensagemDeSessao>[];
    lider.recebidas.listen(
      (t) => respostas.add(MensagemDeSessao.decodificar(t)!),
    );
    final sessao = SessaoDePalco(musicas: idsDoPalco);
    await montarPalco(tester, palcoDeTeste(sessao: sessao, rede: daqui));
    await entrarNaRede(tester, conduz: false);
    void estado(int seq) => lider.enviar(
      MensagemDeSessao.estado(
        sessao: 's',
        lider: 'ana',
        seq: seq,
        musica: 'b',
        indice: 1,
      ).codificar(),
    );
    estado(1);
    await tester.pumpAndSettle();
    expect(respostas.last.livre, isFalse);
    sessao.desligarSync();
    estado(2);
    await tester.pumpAndSettle();
    expect(respostas.last.livre, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
