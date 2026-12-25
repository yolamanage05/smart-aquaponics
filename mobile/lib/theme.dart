import 'package:flutter/material.dart';

// Warna sama persis dengan variabel CSS di public/index.html
const navy = Color(0xFF0B2A5B);
const navy2 = Color(0xFF123F95);
const blue = Color(0xFF1D4ED8);
const blue2 = Color(0xFF2F7BFF);
const sky = Color(0xFFE8F1FF);
const bg = Color(0xFFF3F8FF);
const line = Color(0xFFDBE7FB);
const ink = Color(0xFF122646);
const mute = Color(0xFF62789C);
const ok = Color(0xFF16A34A);
const bad = Color(0xFFDC2626);
const warn = Color(0xFFD97706);

final appTheme = ThemeData(
  useMaterial3: true,
  fontFamily: 'PlusJakartaSans',
  colorScheme: ColorScheme.fromSeed(seedColor: blue, primary: blue, surface: Colors.white),
  scaffoldBackgroundColor: bg,
  appBarTheme: const AppBarTheme(backgroundColor: Colors.white, foregroundColor: navy, surfaceTintColor: Colors.white),
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: bg,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: line, width: 1.5)),
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(backgroundColor: blue, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11))),
  ),
);
