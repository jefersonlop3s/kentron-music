import 'package:flutter_test/flutter_test.dart';
import 'package:kentron_app/src/design/kentron_theme.dart';
import 'package:material_ui/material_ui.dart';

/// A identidade visual do produto é a da prévia (ADR-0024): tokens do brief e a
/// tipografia empacotada. Este teste impede a regressão silenciosa para o
/// `ThemeData` padrão — que foi o estado do app até 2026-12-01.
void main() {
  testWidgets('o app usa os tokens e a tipografia do design', (tester) async {
    late ThemeData tema;
    await tester.pumpWidget(
      MaterialApp(
        theme: KentronTheme.dark(),
        home: Builder(
          builder: (context) {
            tema = Theme.of(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    // Cor de fundo e primária são os tokens, não os padrões do Material.
    expect(tema.scaffoldBackgroundColor, KentronColors.surface);
    expect(tema.colorScheme.primary, KentronColors.primary);
    expect(tema.colorScheme.surface, KentronColors.surface);
    expect(tema.colorScheme.error, KentronColors.error);
    expect(tema.colorScheme.onSurfaceVariant, KentronColors.onSurfaceVariant);

    // Dourado é acorde, valor musical e aviso; escolha e ação são verdes
    // (E-016 F5.6). O Material pinta com este par a opção escolhida, o botão
    // tonal e a área em uso no menu.
    expect(tema.colorScheme.secondary, KentronColors.secondary);
    expect(tema.colorScheme.secondaryContainer, KentronColors.primaryContainer);
    expect(
      tema.colorScheme.onSecondaryContainer,
      KentronColors.onPrimaryContainer,
    );
    // Nenhuma etiqueta do Material abaixo de 12 px.
    expect(tema.textTheme.labelSmall?.fontSize, 12);

    // A tipografia empacotada é a do brief — IBM Plex Sans como família base.
    expect(KentronType.sans, 'IBMPlexSans');
    expect(tema.textTheme.bodyMedium?.fontFamily, 'IBMPlexSans');

    // Os estilos do design existem e usam a serifada/mono do pacote.
    expect(KentronType.displayLg.fontFamily, 'IBMPlexSerif');
    expect(KentronType.mono, 'JetBrainsMono');
  });
}
