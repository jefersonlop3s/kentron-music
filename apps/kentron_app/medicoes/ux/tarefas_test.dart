//! Quantas ações custa cada tarefa, num celular de 393×851. Uma ação é um toque,
//! uma rolagem de 70% da janela ou uma palavra digitada. O último passo é
//! contado sem ser dado quando gravaria algo ou pediria rede.
//!
//! “Áudio até a cifra” foi contado à mão em 2026-12-24 (13 toques e 3 rolagens);
//! da Fase 4 em diante, conta-se aqui. Como rodar: `medidor.dart`.
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/agenda_page.dart';
import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:kentron_app/src/stage/home_page.dart';
import 'package:kentron_app/src/stage/library_page.dart';
import 'package:kentron_app/src/stage/ordem_da_biblioteca.dart';
import 'package:kentron_app/src/stage/sessao_mesh.dart';
import 'package:material_ui/material_ui.dart';

import '../../test/suporte/banda_falsa.dart';
import 'exemplos.dart';
import 'medidor.dart';
import 'telas_de_musica_e_banda_test.dart' show importarDeMentira;

/// A mão de quem usa: age e conta.
class _Mao {
  _Mao(this.t);
  final WidgetTester t;
  int toques = 0;
  int rolagens = 0;
  int digitacoes = 0;

  Future<void> toca(Finder alvo) async {
    await tocar(t, alvo.hitTestable().first);
    toques++;
  }

  /// Rola a lista principal até [alvo] poder ser tocado. Para no fim dela.
  Future<bool> rolaAte(Finder alvo, {bool paraCima = false}) async {
    bool chegou() => alvo.hitTestable().evaluate().isNotEmpty;
    while (!chegou()) {
      final p = _lista();
      final fim = paraCima
          ? p.pixels <= 0.5
          : p.pixels >= p.maxScrollExtent - 0.5;
      if (fim) break;
      final passo = p.viewportDimension * (paraCima ? -.7 : .7);
      p.jumpTo((p.pixels + passo).clamp(0, p.maxScrollExtent));
      await t.pump(const Duration(milliseconds: 60));
      rolagens++;
    }
    return chegou();
  }

  ScrollPosition _lista() => find
      .byType(Scrollable)
      .evaluate()
      .map((e) => ((e as StatefulElement).state as ScrollableState).position)
      .where((p) => p.axis == Axis.vertical && p.hasContentDimensions)
      .reduce((a, b) => b.maxScrollExtent > a.maxScrollExtent ? b : a);
}

void _tarefa(
  String nome,
  Future<void> Function(_Mao mao) corpo, {
  Widget Function() comeco = LibraryPage.new,
  BandaFalsa Function() banda = bandaDeExemplo,
}) => cena(nome, (tester) async {
  final mao = _Mao(tester);
  await montar(tester, comeco(), tamanho: redmi, banda: banda());
  await corpo(mao);
  registrar(nome, <Object>[mao.toques, mao.rolagens, mao.digitacoes]);
});

void main() {
  preparar(
    'tarefas',
    colunas: const <String>['tarefa', 'toques', 'rolagens', 'digitacoes'],
  );

  Future<void> abrirPeloMenu(_Mao mao, String area) async {
    await mao.toca(find.byType(DrawerButton));
    await mao.toca(find.text(area));
  }

  _tarefa('achar a música do meio da lista (157 de 313)', (mao) async {
    late SongSummary obra;
    await mao.t.runAsync(() async {
      obra = ordenarObras(
        await listarBiblioteca(baseDir: acervo),
        OrdemDaBiblioteca.artista,
      )[156];
    });
    await mao.toca(find.byKey(const Key('biblioteca-busca')));
    await mao.t.enterText(
      find.byKey(const Key('biblioteca-busca')),
      obra.titulo,
    );
    await assentar(mao.t);
    mao.digitacoes++;
    expect(find.text(obra.titulo).hitTestable(), findsWidgets);
    mao.toques++; // a música
  });

  // Quem segue a banda que outra pessoa conduz, a partir do Início. Até a Fase 0
  // o caminho era menu, Agenda, dia, Abrir no palco, Rede e Seguir: 6 toques.
  final (daBanda, meu) = TransporteEmMemoria.par();
  _tarefa(
    'abrir o próximo evento seguindo a banda',
    comeco: () => HomePage(diretorioBase: acervo, relogio: relogio),
    banda: () => bandaDeExemplo()
      ..papel = PapelNaBanda.membro
      ..possoPublicar = false
      ..minhaChave = 'bb22'
      ..transporte = meu,
    (mao) async {
      final abrir = find.byKey(const Key('agenda-proximo-palco'));
      await mao.rolaAte(abrir);
      await mao.toca(abrir);
      daBanda.enviar(
        MensagemDeSessao.estado(
          sessao: 's1',
          lider: 'aa11',
          seq: 1,
          indice: 0,
          musica: 'x',
        ).codificar(),
      );
      await assentar(mao.t);
      await mao.toca(find.byKey(const Key('palco-seguir')));
      expect(find.byKey(const Key('palco-seguir')), findsNothing);
    },
  );

  // O pedido aparece no Início; antes era menu, Banda e Aprovar.
  _tarefa(
    'aprovar um músico',
    comeco: () => HomePage(diretorioBase: acervo, relogio: relogio),
    (mao) async {
      final pedido = find.byKey(const Key('home-pedido-p1'));
      await mao.rolaAte(pedido);
      await mao.toca(pedido);
      final aprovar = find.byKey(const Key('banda-aprovar-p1'));
      await mao.rolaAte(aprovar);
      await mao.toca(aprovar);
    },
  );

  _tarefa('fazer um backup', (mao) async {
    await abrirPeloMenu(mao, 'Ajustes');
    await mao.rolaAte(find.text('Backup'));
    await mao.toca(find.text('Backup'));
    expect(await mao.rolaAte(find.byKey(const Key('backup-fazer'))), isTrue);
    mao.toques++; // criar o backup
  });

  _tarefa('ensaio avulso com 5 músicas', (mao) async {
    await abrirPeloMenu(mao, 'Agenda');
    await mao.toca(find.byKey(const Key('agenda-proximo-ensaiar')));
    for (var i = 0; i < 5; i++) {
      await mao.t.tap(find.byType(CheckboxListTile).hitTestable().at(i));
      await mao.t.pump(const Duration(milliseconds: 100));
      mao.toques++;
    }
    expect(await mao.rolaAte(find.byType(FilledButton)), isTrue);
    mao.toques++; // iniciar
  });

  // Da Biblioteca, com a letra para depois. O motor é de mentira: responde na hora.
  cena('áudio até a cifra salva', (tester) async {
    final mao = _Mao(tester);
    await montar(tester, const LibraryPage(), tamanho: redmi);
    await mao.toca(find.byKey(const Key('biblioteca-adicionar')));
    expect(find.text('Um áudio').hitTestable(), findsOneWidget);
    mao.toques++; // um áudio
    late SongDetail cifra;
    await tester.runAsync(() async {
      cifra = await readSong(
        input: await carregarDaBiblioteca(baseDir: acervo, id: rua),
      );
    });
    await montar(
      tester,
      importarDeMentira(cifra, desktop: false),
      tamanho: redmi,
    );
    await mao.toca(find.text('Escolher arquivo de áudio'));
    mao.toques++; // o arquivo, no seletor do aparelho
    final avancar = find.byKey(const Key('fluxo-avancar'));
    await mao.toca(avancar); // conferir
    await mao.toca(avancar); // a letra
    await mao.toca(avancar); // “Deixar para depois” já vem escolhido
    expect(find.text('Salvar cifra').hitTestable(), findsOneWidget);
    await mao.toca(avancar);
    expect(find.textContaining('Parabéns'), findsOneWidget);
    registrar('áudio até a cifra salva', <Object>[
      mao.toques,
      mao.rolagens,
      mao.digitacoes,
    ]);
  });

  cena('montar um evento com 6 músicas', (tester) async {
    final mao = _Mao(tester);
    await montar(tester, AgendaPage(diretorioBase: acervo), tamanho: redmi);
    await mao.toca(find.byType(FloatingActionButton));
    mao.digitacoes++; // o nome: o campo já abre com o teclado
    await mao.toca(find.byKey(const Key('agenda-domingo-0')));
    await mao.rolaAte(find.text('Adicionar músicas'));
    await mao.toca(find.text('Adicionar músicas'));
    // Uma busca por música: o texto anterior já está selecionado.
    for (final musica in <String>[
      'Rua da Estação', 'Rio de Quinta', 'Vento da Estação', 'Maré de Terra', //
      'Serra de Terra', 'Ponte de Dezembro',
    ]) {
      await tester.enterText(find.byType(TextField), musica);
      mao.digitacoes++;
      await assentar(tester);
      await mao.toca(find.byType(CheckboxListTile));
    }
    await mao.toca(find.text('Adicionar 6 músicas'));
    expect(find.text('Salvar').hitTestable(), findsOneWidget);
    mao.toques++; // salvar
    registrar('montar um evento com 6 músicas', <Object>[
      mao.toques,
      mao.rolagens,
      mao.digitacoes,
    ]);
  });
}
