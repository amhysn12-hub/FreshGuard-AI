import 'package:flutter/material.dart';

const navy = Color(0xFF0B395B);
const green = Color(0xFF087D65);
const muted = Color(0xFF536C7B);
const mist = Color(0xFFF3F8F7);

OutlineInputBorder _border(Color color, [double width = 1]) =>
    OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: color, width: width),
    );

final appTheme = ThemeData(
  fontFamily: 'Cairo',
  scaffoldBackgroundColor: mist,
  colorScheme: ColorScheme.fromSeed(seedColor: green, primary: green),
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: Colors.white,
    prefixIconColor: green,
    suffixIconColor: muted,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    hintStyle: const TextStyle(color: Color(0xFF647987), fontSize: 14),
    enabledBorder: _border(const Color(0xFFD1E2DF)),
    focusedBorder: _border(green, 1.6),
    errorBorder: _border(const Color(0xFFBE3535)),
    focusedErrorBorder: _border(const Color(0xFFBE3535), 1.6),
    errorMaxLines: 2,
  ),
  textButtonTheme: TextButtonThemeData(
    style: TextButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      textStyle: const TextStyle(
        fontFamily: 'Cairo',
        fontWeight: FontWeight.w700,
        fontSize: 14,
      ),
    ),
  ),
);

extension AppPalette on BuildContext {
  bool get dark => Theme.of(this).brightness == Brightness.dark;
  Color get ink => dark ? const Color(0xffe1f2fc) : navy;
  Color get subtle => dark ? const Color(0xffafc6ce) : muted;
  Color get accent => dark ? const Color(0xff66e1be) : green;
  Color get panel => dark ? const Color(0xff142e39) : Colors.white;
  Color get tint => dark ? const Color(0xff1f4648) : const Color(0xffe1f5ef);
  Color get line => dark ? const Color(0xff34535c) : const Color(0xffd9e6e3);
}

final darkTheme = ThemeData(
  fontFamily: 'Cairo',
  brightness: Brightness.dark,
  colorScheme: ColorScheme.fromSeed(
    seedColor: green,
    brightness: Brightness.dark,
    primary: const Color(0xff66e1be),
    surface: const Color(0xff142e39),
  ),
  scaffoldBackgroundColor: const Color(0xff091d26),
  textButtonTheme: appTheme.textButtonTheme,
  snackBarTheme: const SnackBarThemeData(
    contentTextStyle: TextStyle(color: Colors.white, fontFamily: 'Cairo'),
  ),
  inputDecorationTheme: appTheme.inputDecorationTheme.copyWith(
    fillColor: const Color(0xff142e39),
    prefixIconColor: const Color(0xff66e1be),
    suffixIconColor: Colors.white70,
    hintStyle: const TextStyle(color: Colors.white60, fontSize: 14),
    enabledBorder: _border(const Color(0xff34535c)),
    focusedBorder: _border(const Color(0xff66e1be), 1.6),
  ),
);
