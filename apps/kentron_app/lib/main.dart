import 'dart:async';

import 'package:core_l10n/core_l10n.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:kentron_app/src/rust/bridge.dart' show guardarGravacoes;
import 'package:kentron_app/src/rust/frb_generated.dart';
import 'package:kentron_app/src/stage/agenda_page.dart';
import 'package:kentron_app/src/stage/banda_no_app.dart';
import 'package:kentron_app/src/stage/bandas_no_app.dart';
import 'package:kentron_app/src/stage/banda_scope.dart';
import 'package:kentron_app/src/stage/biblioteca_dir.dart';
import 'package:kentron_app/src/stage/cofre_da_banda.dart';
import 'package:kentron_app/src/stage/home_page.dart';
import 'package:kentron_app/src/stage/integracao_do_aparelho.dart';
import 'package:kentron_app/src/stage/licencas.dart';
import 'package:kentron_app/src/stage/idioma.dart';
import 'package:kentron_app/src/stage/onboarding_page.dart';
import 'package:kentron_app/src/stage/projection_bootstrap.dart';
import 'package:kentron_app/src/stage/projection_link.dart';
import 'package:kentron_app/src/stage/rastreador_de_batidas.dart';
import 'package:kentron_app/src/stage/song_reader_page.dart';
import 'package:kentron_app/src/stage/tela_inicial.dart';
import 'package:kentron_app/src/stage/troca_de_area.dart';
import 'package:kentron_app/src/stage/ultimas_abertas.dart';
import 'package:kentron_app/src/stage/uso_dos_stems.dart';
export 'package:kentron_app/src/stage/tela_inicial.dart'
    show telaInicialComRestauracao;
import 'package:kentron_app/src/stage/votacao_de_emergencia.dart';
import 'package:material_ui/material_ui.dart';

/// Navegador raiz: o `.ics` recebido com o app já aberto empurra a agenda que
/// importa e mostra o resultado (a tela vive em qualquer aba).
final GlobalKey<NavigatorState> kentronNavegadorKey =
    GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // A licença OFL das fontes empacotadas acompanha o bundle (THIRD_PARTY_NOTICES
  // §3) e aparece na página de licenças aberta por Ajustes > Sobre.
  registrarLicencasDoApp();
  // A ponte primeiro: `inicializarBibliotecaDir` garante a biblioteca (cria o
  // índice vazio) e isso passa pela FFI.
  await RustLib.init();
  await inicializarBibliotecaDir();
  // As gravações que ficaram no cache do celular passam para a biblioteca, sem
  // segurar a abertura; se falhar, a próxima abertura tenta de novo.
  if (!kIsWeb) {
    unawaited(
      guardarGravacoes(
        baseDir: bibliotecaDir(),
      ).then((_) {}, onError: (Object _) {}),
    );
  }
  // O peso do rastreador de batidas vai para o motor sem segurar a abertura.
  unawaited(carregarRastreadorDoApp());
  ultimasAbertas = UltimasAbertas(raiz: raizDoApp());
  usoDosStems = UsoDosStems(raiz: raizDoApp());
  // `.ics` aberto/compartilhado com o app (ACTION_VIEW/ACTION_SEND no Android)
  // entra direto na agenda, em vez de ficar pendente até alguém abrir a aba.
  final String? icsInicial = await consumirIcsRecebidoDoAparelho();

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

  // Leitor por URL (alvo web sem FS, ADR-0055): `?cifra=<base64url>` abre a
  // cifra direto no leitor, sem Biblioteca nem disco; o copiar link de
  // projeção da própria tela passa a ter um caminho web para existir.
  final cifraParaLer = cifraDaUrl(Uri.base);
  if (cifraParaLer != null) {
    final idiomasLeitura = ControleDeIdioma(await carregarIdioma());
    runApp(
      KentronApp(
        home: SongReaderPage(input: cifraParaLer),
        idiomas: idiomasLeitura,
      ),
    );
    return;
  }

  // Primeiro uso: sem onboarding concluído e com a biblioteca vazia, abre a
  // pergunta do primeiro uso (ADR-0070). Com acervo restaurado, entra direto no app;
  // com música na biblioteca, abre nela — o acervo é o que o usuário quer ver.
  final Widget telaInicial;
  if (icsInicial != null) {
    telaInicial = AgendaPage(icsInicial: icsInicial);
  } else {
    final mostrarOnboarding = await deveMostrarOnboarding();
    telaInicial = mostrarOnboarding
        ? const OnboardingPage()
        : await telaInicialComRestauracao();
  }
  // Com o app já aberto, o `onNewIntent` do Android avisa pelo canal; a agenda
  // nova consome o pendente, importa e mostra o resultado.
  ouvirIcsRecebidoDoAparelho(() {
    kentronNavegadorKey.currentState?.push(
      MaterialPageRoute<void>(builder: (_) => const AgendaPage()),
    );
  });
  // O idioma escolhido em Ajustes é lido **antes** do primeiro quadro, senão a
  // tela nasceria no idioma do sistema e trocaria na frente do usuário.
  final idiomas = ControleDeIdioma(await carregarIdioma());
  final trocaDeArea = ControleDaTrocaDeArea(carregarTrocaDeArea());
  // As bandas e corais do aparelho (ADR-0037 e ADR-0063): vários vínculos, cada
  // um com o seu transporte, e o grupo ativo. As chaves ficam no cofre do
  // sistema; o que o aparelho tinha reabre sem bloquear o primeiro quadro (a tela
  // Banda espera o `restaurada`).
  final banda = BandasNoApp(
    cofre: CofreDoSistema(),
    diretorioDaBiblioteca: bibliotecaDir,
    portaDaVotacao: portaPadraoDaVotacao,
  );
  unawaited(banda.restaurar());
  runApp(
    KentronApp(
      home: telaInicial,
      idiomas: idiomas,
      banda: banda,
      trocaDeArea: trocaDeArea,
    ),
  );
}

class KentronApp extends StatelessWidget {
  const KentronApp({
    super.key,
    this.locale,
    this.home,
    this.idiomas,
    this.banda,
    this.trocaDeArea,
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

  /// Menu ou barra no celular (`null` = menu).
  final ControleDaTrocaDeArea? trocaDeArea;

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
    final areas = trocaDeArea;
    final comAreas = areas == null
        ? app
        : TrocaDeAreaScope(controle: areas, child: app);
    final aBanda = banda;
    return aBanda == null
        ? comAreas
        : BandaScope(banda: aBanda, child: comAreas);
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
      navigatorKey: kentronNavegadorKey,
      home: home ?? const HomePage(),
    );
  }
}

/// Tela inicial: a saudação vem do `core_l10n` e o conteúdo vem do núcleo Rust.
