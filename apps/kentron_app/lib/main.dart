import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/rust/bridge.dart';
import 'package:kentron_app/src/rust/frb_generated.dart';
import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:kentron_app/src/stage/banda_scope.dart';
import 'package:kentron_app/src/stage/cofre_da_banda.dart';
import 'package:kentron_app/src/stage/home_page.dart';
import 'package:kentron_app/src/stage/idioma.dart';
import 'package:kentron_app/src/stage/library_page.dart';
import 'package:kentron_app/src/stage/projection_bootstrap.dart';
import 'package:kentron_app/src/stage/projection_link.dart';
import 'package:material_ui/material_ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // A ponte primeiro: `inicializarBibliotecaDir` garante a biblioteca (cria o
  // índice vazio) e isso passa pela FFI.
  await RustLib.init();
  await inicializarBibliotecaDir();

  // Browser Source do OBS: URL com a cifra abre direto na projeção.
  final chordpro = chordproDaUrl(Uri.base);
  if (chordpro != null) {
    runApp(
      ProjecaoApp(
        chordpro: chordpro,
        initialSection: secaoDaUrl(Uri.base) ?? 0,
      ),
    );
    return;
  }

  // Restauração: com música na biblioteca, o app abre nela — é o acervo que o
  // usuário quer ver. Sem nada, a tela inicial explica o primeiro passo.
  final Widget telaInicial = await telaInicialComRestauracao();
  // O idioma escolhido em Ajustes é lido **antes** do primeiro quadro, senão a
  // tela nasceria no idioma do sistema e trocaria na frente do usuário.
  final idiomas = ControleDeIdioma(await carregarIdioma());
  // A banda do aparelho (ADR-0037): uma só, que vive com o app. As chaves ficam no
  // cofre do sistema; a banda que o aparelho tinha reabre sem bloquear o primeiro
  // quadro (a tela Banda espera o `restaurada`).
  final banda = BandaNoApp(cofre: CofreDoSistema());
  unawaited(banda.restaurar());
  runApp(KentronApp(home: telaInicial, idiomas: idiomas, banda: banda));
}

/// Decide a tela inicial: LibraryPage (se há dados) ou HomePage (vazio).
Future<Widget> telaInicialComRestauracao() async {
  try {
    final musicas = await listarBiblioteca(baseDir: bibliotecaDir());
    if (musicas.isNotEmpty) {
      return const LibraryPage();
    }
  } on Object {
    // Falha ao listar: mostra a HomePage mesmo.
  }
  return const HomePage();
}

class KentronApp extends StatelessWidget {
  const KentronApp({
    super.key,
    this.locale,
    this.home,
    this.idiomas,
    this.banda,
  });

  /// Quando informado, força o locale. Os testes usam isso para provar a
  /// tradução sem depender do idioma do aparelho; o app em produção deixa
  /// nulo e o sistema decide.
  final Locale? locale;

  /// Tela inicial personalizada. Quando nula, usa [HomePage].
  final Widget? home;

  /// O idioma escolhido em Ajustes (`null` = seguir o sistema). Quando o app
  /// recebe um controlador, trocar o idioma reconstrói o `MaterialApp` na hora;
  /// nos testes, `locale` fixa o idioma e ignora o controlador.
  final ControleDeIdioma? idiomas;

  /// A banda do aparelho (`null` nos testes que não a usam).
  final BandaDaTela? banda;

  @override
  Widget build(BuildContext context) {
    final controle = idiomas;
    final Widget app = controle == null
        ? _montar(context, null)
        : ValueListenableBuilder<Locale?>(
            valueListenable: controle,
            builder: (context, escolhido, _) => IdiomaScope(
              controle: controle,
              child: _montar(context, escolhido),
            ),
          );
    final aBanda = banda;
    return aBanda == null ? app : BandaScope(banda: aBanda, child: app);
  }

  Widget _montar(BuildContext context, Locale? escolhido) {
    return MaterialApp(
      title: 'Kentron Music Hub',
      // A identidade visual é a mesma da prévia (ADR-0024): tokens do brief —
      // Slate Ink, Sovereign Emerald, Vibrant Gold — e IBM Plex/JetBrains Mono.
      // O tema vive em `src/design/` porque é do **produto**, não do mock.
      theme: KentronTheme.dark(),
      locale: locale ?? escolhido,
      // `GlobalMaterialLocalizations.delegates` (plural) já traz Cupertino +
      // Material + Widgets, e é o que o próprio material_ui recomenda. O
      // gerador emite as Global* do flutter_localizations no arquivo de
      // localizações, mas essas são OUTRO tipo — o MaterialApp do material_ui
      // as recusa ("No MaterialLocalizations found"). Medido em 2026-11-20.
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        CoreL10n.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: CoreL10n.supportedLocales,
      home: home ?? const HomePage(),
    );
  }
}

/// Tela inicial: a saudação vem do `core_l10n` e o conteúdo vem do núcleo Rust.
