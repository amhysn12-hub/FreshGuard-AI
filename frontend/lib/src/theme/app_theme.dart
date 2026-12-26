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
