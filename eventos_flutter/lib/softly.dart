import 'dart:math';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

const paper = Color(0xfffdfcf8),
    ink = Color(0xff292524),
    muted = Color(0xff78716c),
    sage = Color(0xffe8efe8),
    lavender = Color(0xffefedf4),
    peach = Color(0xffffb7b2),
    green = Color(0xff375a46),
    coral = Color(0xff923828),
    mint = Color(0xff514e48);
const title = TextStyle(
  fontSize: 30,
  fontWeight: FontWeight.w700,
  letterSpacing: -1,
  height: 1.12,
);
const gap = SizedBox(height: 14);

ThemeData softly() {
  const shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(26)),
  );
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: const BorderSide(color: Color(0xffdedbd5)),
  );
  return ThemeData(
    fontFamily: 'Outfit',
    colorScheme: ColorScheme.fromSeed(
      seedColor: ink,
      primary: ink,
      onPrimary: Colors.white,
      onSurface: ink,
      surface: paper,
      secondaryContainer: sage,
      primaryContainer: lavender,
      error: coral,
    ),
    scaffoldBackgroundColor: paper,
    appBarTheme: const AppBarTheme(
      backgroundColor: paper,
      foregroundColor: ink,
      scrolledUnderElevation: 0,
    ),
    dialogTheme: const DialogThemeData(backgroundColor: paper, shape: shape),
    inputDecorationTheme: InputDecorationTheme(
      enabledBorder: border,
      border: border,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.all(17),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(82, 48),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        textStyle: const TextStyle(
          fontFamily: 'Outfit',
          fontWeight: FontWeight.w600,
          fontSize: 15,
        ),
      ),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: green,
      linearTrackColor: Colors.white,
    ),
  );
}

class PaperGrain extends CustomPainter {
  const PaperGrain();
  @override
  void paint(Canvas canvas, Size size) {
    final random = Random(42);
    final paint = Paint()..color = const Color(0x0e292524);
    for (var i = 0; i < min(4500, size.width * size.height / 100); i++) {
      canvas.drawRect(
        Rect.fromLTWH(
          random.nextDouble() * size.width,
          random.nextDouble() * size.height,
          1,
          1,
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(PaperGrain oldDelegate) => false;
}

class Brand extends StatelessWidget {
  const Brand({super.key});
  @override
  Widget build(BuildContext context) => const Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      CircleAvatar(
        radius: 17,
        backgroundColor: peach,
        child: Icon(Icons.filter_vintage_outlined, size: 21, color: ink),
      ),
      SizedBox(width: 10),
      Text(
        'eventos',
        style: TextStyle(
          fontWeight: FontWeight.w800,
          letterSpacing: -1.2,
          fontSize: 25,
        ),
      ),
    ],
  );
}
