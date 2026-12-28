//! Palco, palco de quem lidera, projeção e monitor. Como rodar: `medidor.dart`.
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/anotacao.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/agenda_page.dart';
import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:kentron_app/src/stage/funcao_no_palco.dart';
import 'package:kentron_app/src/stage/monitor_de_projecao_page.dart';
import 'package:kentron_app/src/stage/preferencias_do_palco.dart';
import 'package:kentron_app/src/stage/projection_page.dart';
import 'package:kentron_app/src/stage/sessao_de_palco.dart';
import 'package:kentron_app/src/stage/sessao_mesh.dart';
import 'package:kentron_app/src/stage/song_reader_page.dart';
import 'package:material_ui/material_ui.dart';

import 'exemplos.dart';
import 'medidor.dart';

/// O palco aberto pelo culto de exemplo: seis músicas, a primeira com letra.
Future<void> _abrirPalco(
  WidgetTester tester,
  Size tamanho, {
  double texto = 1,
  TransporteDeSessao? transporte,
  BandaDaTela? banda,
  String? anotacao,
  bool soCanto = false,
}) async {
  late EventoAgenda e;
  await tester.runAsync(() async {
    e = (await listarAgenda(baseDir: acervo)).firstWhere((x) => x.id == culto);
  });
  final ids = <String>[for (final x in e.execucoes) x.songId];
  await montar(
    tester,
    SongReaderPage(
      input: '',
      idsBiblioteca: ids,
      tonsDoEvento: tonsDasExecucoes(e.execucoes),
      caposDoEvento: caposDasExecucoes(e.execucoes),
      bpmsDoEvento: bpmsDasExecucoes(e.execucoes),
      compassosDoEvento: compassosDasExecucoes(e.execucoes),
      diretorioBase: acervo,
      sessao: SessaoDePalco(musicas: ids),
      abrirTransporte: transporte == null ? null : () async => transporte,
      intervaloRede: const Duration(hours: 1),
      tempoSemSync: const Duration(hours: 2),
      lerContagemDeCue: () async => false,
      fundoPreto: true,
      carregarPreferencias: () async =>
          PreferenciasDoPalco(anotacao: anotacao != null),
      lerOndeSoCanto: (_, _, _) async => OndeSoCanto(noPerfil: soCanto),
      lerAnotacao: ({required baseDir, required id}) async =>
          AnotacaoDaObra(texto: anotacao ?? '', arquivoIlegivel: false),
    ),
    tamanho: tamanho,
    texto: texto,
    banda: banda,
  );
}

void main() {
  preparar('telas_do_palco');

  for (final (nome, tamanho, texto) in <(String, Size, double)>[
    ('cel', redmi, 1),
    ('i8', iphone8, 1),
    ('tab', tablet, 1),
    ('tabpe', tabletEmPe, 1),
    ('mac', macbook, 1),
    ('cel-t13', redmi, 1.3),
    ('cel-t20', redmi, 2),
    ('deitado', const Size(851, 393), 1),
  ]) {
    cena('palco-evento-$nome', (tester) async {
      await _abrirPalco(tester, tamanho, texto: texto);
      await foto(tester, 'palco-evento-$nome');
    });
  }
  for (final (nome, tamanho) in <(String, Size)>[
    ('cel', redmi),
    ('mac', macbook),
  ]) {
    cena('palco-seguir-$nome', (tester) async {
      final (quemConduz, meu) = TransporteEmMemoria.par();
      await _abrirPalco(
        tester,
        tamanho,
        banda: bandaDeExemplo()
          ..papel = PapelNaBanda.membro
          ..possoPublicar = false
          ..minhaChave = 'bb22'
          ..transporte = meu,
      );
      quemConduz.enviar(
        MensagemDeSessao.estado(
          sessao: 's1',
          lider: 'aa11',
          seq: 1,
          indice: 0,
          musica: rua,
        ).codificar(),
      );
      await assentar(tester);
      await foto(tester, 'palco-seguir-$nome');
    });
  }
  for (final (nome, tamanho) in <(String, Size)>[
    ('cel', redmi),
    ('i8', iphone8),
  ]) {
    cena('palco-anotacao-$nome', (tester) async {
      await _abrirPalco(
        tester,
        tamanho,
        anotacao: 'Entrar só no refrão, com o pedal ligado\nVoltar no 2º verso',
      );
      await foto(tester, 'palco-anotacao-$nome');
    });
  }
  // Quem só canta abre na letra (E-012 B1).
  for (final (nome, tamanho, texto) in <(String, Size, double)>[
    ('cel', redmi, 1),
    ('i8', iphone8, 1),
    ('mac', macbook, 1),
    ('cel-t20', redmi, 2),
  ]) {
    cena('palco-letra-$nome', (tester) async {
      await _abrirPalco(tester, tamanho, texto: texto, soCanto: true);
      await foto(tester, 'palco-letra-$nome');
    });
  }
  cena('palco-inteira-cel', (tester) async {
    await _abrirPalco(tester, const Size(393, 2600));
    await foto(tester, 'palco-inteira-cel');
  });
  cena('palco-menu-cel', (tester) async {
    await _abrirPalco(tester, redmi);
    await tocar(tester, find.byKey(const Key('leitura-mais')));
    await foto(tester, 'palco-menu-cel');
  });
  cena('palco-tom-cel', (tester) async {
    await _abrirPalco(tester, redmi);
    await tocar(tester, find.byType(DropdownButton<String>).first);
    await foto(tester, 'palco-tom-cel');
  });
  cena('palco-avulsa-cel', (tester) async {
    late List<SongSummary> musicas;
    await tester.runAsync(
      () async => musicas = await listarBiblioteca(baseDir: acervo),
    );
    await montar(
      tester,
      SongReaderPage(
        input: '',
        biblioteca: musicas,
        indiceNaBiblioteca: musicas.indexWhere((m) => m.id == rua),
        diretorioBase: acervo,
      ),
      tamanho: redmi,
    );
    await foto(tester, 'palco-avulsa-cel');
  });
  cena('palco-erro-cel', (tester) async {
    await montar(
      tester,
      SongReaderPage(
        input: '',
        idsBiblioteca: const <String>['nao-existe'],
        diretorioBase: acervo,
      ),
      tamanho: redmi,
    );
    await foto(tester, 'palco-erro-cel');
  });

  for (final (nome, tamanho) in <(String, Size)>[
    ('cel', redmi),
    ('i8', iphone8),
    ('mac', macbook),
  ]) {
    cena('palco-lider-$nome', (tester) async {
      final (lider, seguidor) = TransporteEmMemoria.par();
      seguidor.recebidas.listen((_) {});
      await _abrirPalco(tester, tamanho, transporte: lider);
      await tocar(tester, find.byKey(const Key('sessao-rede')).first);
      await foto(tester, 'palco-lider-$nome-rede');
      await tocar(tester, find.textContaining('Publicar esta').first);
      await foto(tester, 'palco-lider-$nome');
      // Na tela dividida os avisos já estão à vista; não há janela para abrir.
      final avisos = find.byKey(const Key('sessao-cues'));
      if (avisos.evaluate().isEmpty) return;
      await tester.ensureVisible(avisos);
      await tocar(tester, avisos);
      await foto(tester, 'palco-lider-$nome-cues');
      await tocar(tester, find.byKey(const Key('cue-banda_completa')));
      await foto(tester, 'palco-lider-$nome-cue-no-ar');
    });
  }

  for (final (nome, tamanho) in <(String, Size)>[
    ('mac', macbook),
    ('cel-deitado', const Size(851, 393)),
    ('cel', redmi),
    ('i8', iphone8),
    ('telao', const Size(1920, 1080)),
  ]) {
    for (final (tela, abrir) in <(String, Widget Function(SongDetail))>[
      ('projecao', (d) => ProjectionPage(song: d)),
      ('monitor', (d) => MonitorDeProjecaoPage(song: d)),
    ]) {
      cena('$tela-$nome', (tester) async {
        late SongDetail d;
        await tester.runAsync(() async {
          d = await readSong(
            input: await carregarDaBiblioteca(baseDir: acervo, id: rua),
          );
        });
        await montar(tester, abrir(d), tamanho: tamanho);
        await foto(tester, '$tela-$nome');
      });
    }
  }
}
