// 자동 변환: design/design-system/tokens.json -> Flutter. 값을 직접 고치지 말고 tokens.json 기준으로 다시 만든다.
// 사용: Theme.of(context).extension<AppColors>()! 또는 context.colors
import 'package:flutter/material.dart';

class AppColors extends ThemeExtension<AppColors> {
  final Color bg;
  final Color card;
  final Color sheet;
  final Color g900;
  final Color g800;
  final Color g700;
  final Color g600;
  final Color g500;
  final Color g400;
  final Color g300;
  final Color g200;
  final Color g100;
  final Color g50;
  final Color blue;
  final Color bluePress;
  final Color blue50;
  final Color blueInk;
  final Color onBlue;
  final Color red;
  final Color down;
  final Color gold;
  final Color gold50;
  final Color inkNavy;
  final Color scrim;
  final Color toast;

  const AppColors({required this.bg, required this.card, required this.sheet, required this.g900, required this.g800, required this.g700, required this.g600, required this.g500, required this.g400, required this.g300, required this.g200, required this.g100, required this.g50, required this.blue, required this.bluePress, required this.blue50, required this.blueInk, required this.onBlue, required this.red, required this.down, required this.gold, required this.gold50, required this.inkNavy, required this.scrim, required this.toast});

  static const light = AppColors(
    bg: Color(0xFFF2F4F6),
    card: Color(0xFFFFFFFF),
    sheet: Color(0xFFFFFFFF),
    g900: Color(0xFF191F28),
    g800: Color(0xFF333D4B),
    g700: Color(0xFF4E5968),
    g600: Color(0xFF5B6573),
    g500: Color(0xFF5F6977),
    g400: Color(0xFF9AA3AE),
    g300: Color(0xFFD1D6DB),
    g200: Color(0xFFE5E8EB),
    g100: Color(0xFFF2F4F6),
    g50: Color(0xFFF9FAFB),
    blue: Color(0xFF1B64DA),
    bluePress: Color(0xFF1550B8),
    blue50: Color(0xFFE8F3FF),
    blueInk: Color(0xFF1B64DA),
    onBlue: Color(0xFFFFFFFF),
    red: Color(0xFFF04452),
    down: Color(0xFF3182F6),
    gold: Color(0xFFFFB331),
    gold50: Color(0xFFFFF5E0),
    inkNavy: Color(0xFF10142B),
    scrim: Color(0x70000000),
    toast: Color(0xFF333D4B),
  );

  static const dark = AppColors(
    bg: Color(0xFF101013),
    card: Color(0xFF1C1C21),
    sheet: Color(0xFF232329),
    g900: Color(0xFFF2F2F4),
    g800: Color(0xFFDDDDE2),
    g700: Color(0xFFB4B4BC),
    g600: Color(0xFF9D9DA7),
    g500: Color(0xFF8C8C96),
    g400: Color(0xFF5E5E68),
    g300: Color(0xFF45454E),
    g200: Color(0xFF34343B),
    g100: Color(0xFF2A2A31),
    g50: Color(0xFF222228),
    blue: Color(0xFF1F6BDF),
    bluePress: Color(0xFF1A5CC4),
    blue50: Color(0xFF1B2A43),
    blueInk: Color(0xFF6AA6FF),
    onBlue: Color(0xFFFFFFFF),
    red: Color(0xFFF25E6B),
    down: Color(0xFF6AA6FF),
    gold: Color(0xFFFFB331),
    gold50: Color(0xFF3A2F17),
    inkNavy: Color(0xFF10142B),
    scrim: Color(0x99000000),
    toast: Color(0xFF3A3A42),
  );

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) => t < 0.5 ? this : (other as AppColors? ?? this);
}

extension AppColorsX on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
}

class AppSpace {
  static const double space1 = 4;
  static const double space2 = 8;
  static const double space3 = 12;
  static const double space4 = 16;
  static const double space5 = 20;
  static const double spaceCardX = 22;
  static const double space6 = 24;
  static const double spaceSheetTop = 28;
}

class AppRadius {
  static const double radiusXs = 8;
  static const double radiusSm = 12;
  static const double radiusLg = 16;
  static const double radiusChip = 17;
  static const double radiusTab = 20;
  static const double radiusCard = 22;
  static const double radiusSheet = 28;
}

class AppText {
  static const TextStyle hero = TextStyle(fontFamily: 'Pretendard', fontSize: 30.0, height: 1.267, fontWeight: FontWeight.w800, letterSpacing: -0.60);
  static const TextStyle title = TextStyle(fontFamily: 'Pretendard', fontSize: 22.0, height: 1.318, fontWeight: FontWeight.w700, letterSpacing: -0.44);
  static const TextStyle numberXl = TextStyle(fontFamily: 'Pretendard', fontSize: 24.0, height: 1.250, fontWeight: FontWeight.w800, letterSpacing: -0.48);
  static const TextStyle subtitle = TextStyle(fontFamily: 'Pretendard', fontSize: 18.0, height: 1.333, fontWeight: FontWeight.w700, letterSpacing: -0.36);
  static const TextStyle button = TextStyle(fontFamily: 'Pretendard', fontSize: 17.0, height: 1.294, fontWeight: FontWeight.w600, letterSpacing: -0.34);
  static const TextStyle body = TextStyle(fontFamily: 'Pretendard', fontSize: 15.0, height: 1.467, fontWeight: FontWeight.w500, letterSpacing: -0.15);
  static const TextStyle bodySm = TextStyle(fontFamily: 'Pretendard', fontSize: 14.0, height: 1.429, fontWeight: FontWeight.w500, letterSpacing: -0.14);
  static const TextStyle caption = TextStyle(fontFamily: 'Pretendard', fontSize: 13.0, height: 1.385, fontWeight: FontWeight.w500, letterSpacing: 0.00);
  static const TextStyle label = TextStyle(fontFamily: 'Pretendard', fontSize: 11.0, height: 1.273, fontWeight: FontWeight.w600, letterSpacing: 0.00);
}

ThemeData buildTheme(Brightness b) {
  final c = b == Brightness.light ? AppColors.light : AppColors.dark;
  return ThemeData(
    brightness: b,
    fontFamily: 'Pretendard',
    scaffoldBackgroundColor: c.bg,
    colorScheme: ColorScheme.fromSeed(seedColor: c.blue, brightness: b).copyWith(primary: c.blue, onPrimary: c.onBlue, surface: c.card),
    // 파란 글자 버튼은 blue-ink를 쓴다(다크에서 blue 글자는 4.5:1 미달, 2026-11-11 대비 결정)
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: c.blueInk)),
    extensions: [c],
  );
}
