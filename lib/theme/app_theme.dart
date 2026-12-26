import 'package:flutter/material.dart';

enum AppThemeType {
  light,
  dark,
  pinkPlum;

  String get dbValue => name;

  String get label {
    switch (this) {
      case AppThemeType.light:
        return 'Terang';
      case AppThemeType.dark:
        return 'Gelap';
      case AppThemeType.pinkPlum:
        return 'Pink Plum';
    }
  }

  String get subtitle {
    switch (this) {
      case AppThemeType.light:
        return 'Teal bersih & segar';
      case AppThemeType.dark:
        return 'Midnight elegan di mata';
      case AppThemeType.pinkPlum:
        return 'Rose & plum estetik';
    }
  }

  static AppThemeType fromDb(String? value) {
    switch (value) {
      case 'dark':
        return AppThemeType.dark;
      case 'pinkPlum':
        return AppThemeType.pinkPlum;
      default:
        return AppThemeType.light;
    }
  }
}

@immutable
class KaskuPalette extends ThemeExtension<KaskuPalette> {
  final LinearGradient cardGradient;
  final LinearGradient micGradient;
  final Color micGlow;
  final Color cardBorder;
  final Color incomeColor;
  final Color incomeBg;
  final Color expenseColor;
  final Color expenseBg;
  final Color navBarBackground;
  final Color navBarBorder;
  final Color infoBoxBg;
  final Color infoBoxBorder;
  final Color infoBoxText;

  const KaskuPalette({
    required this.cardGradient,
    required this.micGradient,
    required this.micGlow,
    required this.cardBorder,
    required this.incomeColor,
    required this.incomeBg,
    required this.expenseColor,
    required this.expenseBg,
    required this.navBarBackground,
    required this.navBarBorder,
    required this.infoBoxBg,
    required this.infoBoxBorder,
    required this.infoBoxText,
  });

  @override
  KaskuPalette copyWith({
    LinearGradient? cardGradient,
    LinearGradient? micGradient,
    Color? micGlow,
    Color? cardBorder,
    Color? incomeColor,
    Color? incomeBg,
    Color? expenseColor,
    Color? expenseBg,
    Color? navBarBackground,
    Color? navBarBorder,
    Color? infoBoxBg,
    Color? infoBoxBorder,
    Color? infoBoxText,
  }) {
    return KaskuPalette(
      cardGradient: cardGradient ?? this.cardGradient,
      micGradient: micGradient ?? this.micGradient,
      micGlow: micGlow ?? this.micGlow,
      cardBorder: cardBorder ?? this.cardBorder,
      incomeColor: incomeColor ?? this.incomeColor,
      incomeBg: incomeBg ?? this.incomeBg,
      expenseColor: expenseColor ?? this.expenseColor,
      expenseBg: expenseBg ?? this.expenseBg,
      navBarBackground: navBarBackground ?? this.navBarBackground,
      navBarBorder: navBarBorder ?? this.navBarBorder,
      infoBoxBg: infoBoxBg ?? this.infoBoxBg,
      infoBoxBorder: infoBoxBorder ?? this.infoBoxBorder,
      infoBoxText: infoBoxText ?? this.infoBoxText,
    );
  }

  @override
  KaskuPalette lerp(ThemeExtension<KaskuPalette>? other, double t) {
    if (other is! KaskuPalette) return this;
    return KaskuPalette(
      cardGradient: LinearGradient.lerp(cardGradient, other.cardGradient, t)!,
      micGradient: LinearGradient.lerp(micGradient, other.micGradient, t)!,
      micGlow: Color.lerp(micGlow, other.micGlow, t)!,
      cardBorder: Color.lerp(cardBorder, other.cardBorder, t)!,
      incomeColor: Color.lerp(incomeColor, other.incomeColor, t)!,
      incomeBg: Color.lerp(incomeBg, other.incomeBg, t)!,
      expenseColor: Color.lerp(expenseColor, other.expenseColor, t)!,
      expenseBg: Color.lerp(expenseBg, other.expenseBg, t)!,
      navBarBackground:
          Color.lerp(navBarBackground, other.navBarBackground, t)!,
      navBarBorder: Color.lerp(navBarBorder, other.navBarBorder, t)!,
      infoBoxBg: Color.lerp(infoBoxBg, other.infoBoxBg, t)!,
      infoBoxBorder: Color.lerp(infoBoxBorder, other.infoBoxBorder, t)!,
      infoBoxText: Color.lerp(infoBoxText, other.infoBoxText, t)!,
    );
  }
}

class AppThemes {
  static KaskuPalette paletteOf(BuildContext context) {
    return Theme.of(context).extension<KaskuPalette>() ?? lightPalette;
  }

  static const lightPalette = KaskuPalette(
    cardGradient: LinearGradient(
      colors: [Color(0xFF0F766E), Color(0xFF0D9488), Color(0xFF115E59)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    micGradient: LinearGradient(
      colors: [Color(0xFF14B8A6), Color(0xFF0F766E)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    micGlow: Color(0xFF0D9488),
    cardBorder: Color(0xFFE5E7EB),
    incomeColor: Color(0xFF15803D),
    incomeBg: Color(0xFFDCFCE7),
    expenseColor: Color(0xFFB91C1C),
    expenseBg: Color(0xFFFEE2E2),
    navBarBackground: Colors.white,
    navBarBorder: Color(0xFFE5E7EB),
    infoBoxBg: Color(0xFFF0FDFA),
    infoBoxBorder: Color(0xFF99F6E4),
    infoBoxText: Color(0xFF134E4A),
  );

  static const darkPalette = KaskuPalette(
    cardGradient: LinearGradient(
      colors: [Color(0xFF134E4A), Color(0xFF0F3E4A), Color(0xFF1E293B)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    micGradient: LinearGradient(
      colors: [Color(0xFF2DD4BF), Color(0xFF0F766E)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    micGlow: Color(0xFF2DD4BF),
    cardBorder: Color(0xFF263348),
    incomeColor: Color(0xFF4ADE80),
    incomeBg: Color(0xFF14352A),
    expenseColor: Color(0xFFF87171),
    expenseBg: Color(0xFF3A1D24),
    navBarBackground: Color(0xFF111827),
    navBarBorder: Color(0xFF263348),
    infoBoxBg: Color(0xFF132A2E),
    infoBoxBorder: Color(0xFF1F4D52),
    infoBoxText: Color(0xFF99F6E4),
  );

  static const pinkPlumPalette = KaskuPalette(
    cardGradient: LinearGradient(
      colors: [Color(0xFF5B214A), Color(0xFF8B2E67), Color(0xFFC4558E)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    micGradient: LinearGradient(
      colors: [Color(0xFFEC4899), Color(0xFF9D174D), Color(0xFF6B2158)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    micGlow: Color(0xFFDB2777),
    cardBorder: Color(0xFFF3D2E2),
    incomeColor: Color(0xFF0F766E),
    incomeBg: Color(0xFFDDF7F3),
    expenseColor: Color(0xFFBE123C),
    expenseBg: Color(0xFFFFE4EC),
    navBarBackground: Color(0xFFFFF8FB),
    navBarBorder: Color(0xFFF2D0E0),
    infoBoxBg: Color(0xFFFDF2F8),
    infoBoxBorder: Color(0xFFF5BBD8),
    infoBoxText: Color(0xFF701A4B),
  );

  static ThemeData build(AppThemeType type) {
    switch (type) {
      case AppThemeType.dark:
        final scheme = ColorScheme.fromSeed(
          seedColor: const Color(0xFF2DD4BF),
          brightness: Brightness.dark,
        ).copyWith(
          surface: const Color(0xFF111827),
          primary: const Color(0xFF2DD4BF),
          onPrimary: const Color(0xFF062825),
        );
        return ThemeData(
          useMaterial3: true,
          colorScheme: scheme,
          scaffoldBackgroundColor: const Color(0xFF0B1220),
          appBarTheme: const AppBarTheme(
            backgroundColor: Color(0xFF0B1220),
            foregroundColor: Colors.white,
            elevation: 0,
            scrolledUnderElevation: 0,
          ),
          cardTheme: CardTheme(
            color: const Color(0xFF131D31),
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          dialogTheme: DialogTheme(
            backgroundColor: const Color(0xFF152036),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
          ),
          bottomSheetTheme: const BottomSheetThemeData(
            backgroundColor: Color(0xFF131D31),
          ),
          extensions: const [darkPalette],
        );

      case AppThemeType.pinkPlum:
        final scheme = ColorScheme.fromSeed(
          seedColor: const Color(0xFF9D2E6B),
          brightness: Brightness.light,
        ).copyWith(
          primary: const Color(0xFF8B2E67),
          onPrimary: Colors.white,
          secondary: const Color(0xFFDB2777),
          surface: const Color(0xFFFFF8FB),
          onSurface: const Color(0xFF3A162D),
        );
        return ThemeData(
          useMaterial3: true,
          colorScheme: scheme,
          scaffoldBackgroundColor: const Color(0xFFFDF2F6),
          appBarTheme: const AppBarTheme(
            backgroundColor: Color(0xFFFDF2F6),
            foregroundColor: Color(0xFF4A1836),
            elevation: 0,
            scrolledUnderElevation: 0,
          ),
          cardTheme: CardTheme(
            color: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          dialogTheme: DialogTheme(
            backgroundColor: const Color(0xFFFFFAFC),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
          ),
          bottomSheetTheme: const BottomSheetThemeData(
            backgroundColor: Color(0xFFFFF9FC),
          ),
          extensions: const [pinkPlumPalette],
        );

      case AppThemeType.light:
        final scheme = ColorScheme.fromSeed(
          seedColor: const Color(0xFF0F766E),
          brightness: Brightness.light,
        );
        return ThemeData(
          useMaterial3: true,
          colorScheme: scheme,
          scaffoldBackgroundColor: const Color(0xFFF6FAF9),
          appBarTheme: const AppBarTheme(
            backgroundColor: Color(0xFFF6FAF9),
            foregroundColor: Color(0xFF0F172A),
            elevation: 0,
            scrolledUnderElevation: 0,
          ),
          cardTheme: CardTheme(
            color: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          extensions: const [lightPalette],
        );
    }
  }
}
