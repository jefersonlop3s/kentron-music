import 'package:material_ui/material_ui.dart';

/// Tokens visuais da prévia (ADR-0024), copiados do pacote *Acoustic
/// Precision* do brief de frontend (2026-11-30).
///
/// Regra da prévia: **nenhuma cor/estilo solto nas telas** — se um valor não
/// existe aqui, ele não deve existir na tela.
abstract final class KentronColors {
  // Superfícies (Slate Ink).
  static const surface = Color(0xFF101419);
  static const surfaceContainerLowest = Color(0xFF0A0F13);
  static const surfaceContainerLow = Color(0xFF181C21);
  static const surfaceContainer = Color(0xFF1C2025);
  static const surfaceContainerHigh = Color(0xFF262A30);
  static const surfaceContainerHighest = Color(0xFF31353B);
  static const surfaceBright = Color(0xFF36393F);
  static const surfaceAlt = Color(0xFF1A2027);
  static const borderSubtle = Color(0xFF26303B);

  // Texto.
  static const onSurface = Color(0xFFE0E2EA);
  static const onSurfaceVariant = Color(0xFFBEC9C2);
  static const textPrimary = Color(0xFFF0F3F6);
  static const outline = Color(0xFF89938D);
  static const outlineVariant = Color(0xFF3F4944);

  // Primária (Sovereign Emerald) e acento (Vibrant Gold).
  static const primary = Color(0xFF87D6B5);
  static const onPrimary = Color(0xFF003828);
  static const primaryContainer = Color(0xFF10694E);
  static const onPrimaryContainer = Color(0xFF96E5C3);
  static const secondary = Color(0xFFFABC4C);
  static const onSecondary = Color(0xFF432C00);
  static const secondaryContainer = Color(0xFFBD8717);
  static const onSecondaryContainer = Color(0xFF3A2600);

  // Erro.
  static const error = Color(0xFFFFB4AB);
  static const onError = Color(0xFF690005);
  static const errorContainer = Color(0xFF93000A);
  static const onErrorContainer = Color(0xFFFFDAD6);
}

/// Escala tipográfica do design (IBM Plex Sans/Serif + JetBrains Mono).
abstract final class KentronType {
  static const serif = 'IBMPlexSerif';
  static const sans = 'IBMPlexSans';
  static const mono = 'JetBrainsMono';

  static const displayLg = TextStyle(
    fontFamily: serif,
    fontSize: 48,
    fontWeight: FontWeight.w700,
    height: 56 / 48,
    color: KentronColors.textPrimary,
  );
  static const displayLgMobile = TextStyle(
    fontFamily: serif,
    fontSize: 32,
    fontWeight: FontWeight.w700,
    height: 40 / 32,
    color: KentronColors.textPrimary,
  );
  static const headlineLg = TextStyle(
    fontFamily: serif,
    fontSize: 32,
    fontWeight: FontWeight.w700,
    height: 40 / 32,
    color: KentronColors.textPrimary,
  );
  static const headlineMd = TextStyle(
    fontFamily: serif,
    fontSize: 24,
    fontWeight: FontWeight.w600,
    height: 32 / 24,
    color: KentronColors.textPrimary,
  );
  static const headlineSm = TextStyle(
    fontFamily: serif,
    fontSize: 20,
    fontWeight: FontWeight.w600,
    height: 28 / 20,
    color: KentronColors.textPrimary,
  );
  static const titleLg = TextStyle(
    fontFamily: sans,
    fontSize: 18,
    fontWeight: FontWeight.w600,
    height: 24 / 18,
    color: KentronColors.textPrimary,
  );
  static const titleMd = TextStyle(
    fontFamily: sans,
    fontSize: 16,
    fontWeight: FontWeight.w500,
    height: 22 / 16,
    color: KentronColors.textPrimary,
  );
  static const bodyLg = TextStyle(
    fontFamily: sans,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    height: 24 / 16,
    color: KentronColors.textPrimary,
  );
  static const bodyMd = TextStyle(
    fontFamily: sans,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 20 / 14,
    color: KentronColors.textPrimary,
  );
  static const labelLg = TextStyle(
    fontFamily: mono,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    height: 22 / 16,
    color: KentronColors.textPrimary,
  );
  static const labelMd = TextStyle(
    fontFamily: mono,
    fontSize: 14,
    fontWeight: FontWeight.w500,
    height: 18 / 14,
    color: KentronColors.textPrimary,
  );
  static const labelSm = TextStyle(
    fontFamily: mono,
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 16 / 12,
    color: KentronColors.onSurfaceVariant,
  );
  static const notationDisplay = TextStyle(
    fontFamily: mono,
    fontSize: 36,
    fontWeight: FontWeight.w700,
    height: 44 / 36,
    color: KentronColors.secondary,
  );
  static const notationMd = TextStyle(
    fontFamily: mono,
    fontSize: 20,
    fontWeight: FontWeight.w600,
    height: 28 / 20,
    color: KentronColors.primary,
  );
}

/// Tema global da prévia (modo escuro; estúdio e palco usam as mesmas bases
/// com variação de superfície).
abstract final class KentronTheme {
  static ThemeData dark() {
    // Os papéis usados pelas telas reais (E-005) entram com o token do design:
    // sem isso o `ColorScheme.dark` preenche com cinzas neutros e a tela "quase"
    // combina — que é pior que não combinar.
    const scheme = ColorScheme.dark(
      surface: KentronColors.surface,
      surfaceContainerHighest: KentronColors.surfaceContainerHighest,
      surfaceContainerHigh: KentronColors.surfaceContainerHigh,
      surfaceContainer: KentronColors.surfaceContainer,
      surfaceContainerLow: KentronColors.surfaceContainerLow,
      primary: KentronColors.primary,
      onPrimary: KentronColors.onPrimary,
      primaryContainer: KentronColors.primaryContainer,
      onPrimaryContainer: KentronColors.onPrimaryContainer,
      secondary: KentronColors.secondary,
      onSecondary: KentronColors.onSecondary,
      // O Material pinta com este par a opção escolhida, o botão tonal e a área
      // em uso no menu. Escolha e ação são verdes; dourado é acorde, valor
      // musical e aviso (E-016 F5.6).
      secondaryContainer: KentronColors.primaryContainer,
      onSecondaryContainer: KentronColors.onPrimaryContainer,
      tertiary: KentronColors.primary,
      error: KentronColors.error,
      onError: KentronColors.onError,
      errorContainer: KentronColors.errorContainer,
      onErrorContainer: KentronColors.onErrorContainer,
      onSurface: KentronColors.onSurface,
      onSurfaceVariant: KentronColors.onSurfaceVariant,
      outline: KentronColors.outline,
      outlineVariant: KentronColors.outlineVariant,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: KentronColors.surface,
      fontFamily: KentronType.sans,
      // O Material usa 11 px em etiqueta; aqui o mínimo é 12.
      textTheme: const TextTheme(labelSmall: TextStyle(fontSize: 12)),
      dividerColor: KentronColors.borderSubtle,
      // O trilho do Material vem dourado, e dourado é acorde e valor musical.
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        linearTrackColor: KentronColors.surfaceContainerHighest,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: KentronColors.surfaceAlt,
        foregroundColor: KentronColors.textPrimary,
        elevation: 0,
        // O mesmo nome, do mesmo tamanho e no mesmo lugar, em todas as telas.
        titleTextStyle: KentronType.titleLg,
        titleSpacing: 0,
        centerTitle: false,
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: KentronColors.surfaceContainerHigh,
        contentTextStyle: KentronType.bodyMd,
        // Sem isto, a ação sai em `onPrimary`: contraste de 1,1 sobre o aviso.
        actionTextColor: KentronColors.primary,
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: KentronColors.surfaceContainerLow,
        titleTextStyle: KentronType.titleLg,
        contentTextStyle: KentronType.bodyMd,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: KentronColors.surfaceContainerLow,
        modalBackgroundColor: KentronColors.surfaceContainerLow,
      ),
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: KentronColors.primary,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: KentronColors.surfaceContainer,
        hintStyle: KentronType.bodyMd.copyWith(
          color: KentronColors.onSurfaceVariant.withValues(alpha: 0.75),
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: KentronColors.borderSubtle),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: KentronColors.borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: KentronColors.primary),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? KentronColors.onPrimary
              : KentronColors.onSurfaceVariant,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? KentronColors.primary
              : KentronColors.surfaceContainerHighest,
        ),
      ),
    );
  }
}
