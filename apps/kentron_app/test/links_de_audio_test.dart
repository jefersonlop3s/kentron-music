//! Resolução dos links de áudio (2026-12-10): o link exato da obra ganha; a busca
//! por título+artista é o plano B e nunca falha.
import 'package:core_l10n/core_l10n.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/stage/links_de_audio.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('sem link: as três plataformas caem na busca', () {
    final l = resolverLinks(titulo: 'Eu Sou Livre', artista: 'David Quinlan');
    expect(l.exato, isFalse);
    expect(l.youtube, contains('youtube.com/results?search_query='));
    expect(l.deezer, contains('deezer.com/search/'));
    expect(l.spotify, contains('open.spotify.com/search/'));
    // `Uri.encodeQueryComponent` usa `+` para espaço (válido em query).
    expect(l.youtube, contains('Eu+Sou+Livre+David+Quinlan'));
  });

  test('com link exato: usa o link, não a busca', () {
    final l = resolverLinks(
      titulo: 'Santo',
      artista: 'X',
      metadados: const <String, String>{
        chaveSpotify: 'https://open.spotify.com/track/abc',
      },
    );
    expect(l.spotify, 'https://open.spotify.com/track/abc');
    expect(l.exato, isTrue);
    // As outras continuam na busca — cada plataforma decide sozinha.
    expect(l.youtube, contains('search_query='));
  });

  test('link vazio conta como ausência', () {
    final l = resolverLinks(
      titulo: 'Santo',
      metadados: const <String, String>{chaveYoutube: '   '},
    );
    expect(l.exato, isFalse);
    expect(l.youtube, contains('search_query='));
  });

  test('acento e espaço são codificados', () {
    final l = resolverLinks(titulo: 'Coração', artista: 'Oficina G3');
    expect(l.youtube, contains('Cora%C3%A7%C3%A3o'));
  });

  test('os audio_* do núcleo viram metadado só quando existem', () {
    final meta = metadadosDosLinks(
      const LinksDaObra(youtube: ' https://youtu.be/x ', gravacao: ''),
    );
    expect(meta, <String, String>{chaveYoutube: 'https://youtu.be/x'});
  });

  testWidgets('a folha mostra o link exato e cai na busca no que falta', (
    tester,
  ) async {
    final abertos = <Uri>[];
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('pt'),
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          CoreL10n.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: CoreL10n.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => escolherOndeOuvir(
              context,
              titulo: 'Santo',
              artista: 'Autor',
              links: const LinksDaObra(
                spotify: 'https://open.spotify.com/track/abc',
              ),
              abrir: (uri) async {
                abertos.add(uri);
                return true;
              },
            ),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();

    expect(
      find.text('link da música'),
      findsOneWidget,
      reason: 'Spotify veio da obra',
    );
    expect(
      find.text('busca por título e artista'),
      findsNWidgets(2),
      reason: 'YouTube e Deezer não têm link: busca',
    );

    await tester.tap(find.text('Spotify'));
    await tester.pumpAndSettle();
    expect(abertos.single.toString(), 'https://open.spotify.com/track/abc');
  });

  test('título vazio ainda gera busca válida', () {
    final l = resolverLinks(titulo: '');
    expect(l.youtube, 'https://www.youtube.com/results?search_query=');
  });
}
