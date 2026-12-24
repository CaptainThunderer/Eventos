import 'dart:math';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

const paper = Color(0xfff0ead6),
    ink = Color(0xff1a1a1a),
    crimson = Color(0xffdc143c),
    gold = Color(0xffc5a945),
    alert = Color(0xff961031),
    muted = Color(0xff514d43),
    stock = Color(0xfffffbef),
    wash = Color(0xffe1d9be),
    caution = Color(0xfff1dfa7);
const title = TextStyle(
  fontFamily: 'Anton',
  fontWeight: FontWeight.w400,
  fontSize: 32,
  height: 1.18,
);
const mono = TextStyle(
  fontFamily: 'Courier New',
  fontFamilyFallback: ['monospace'],
  fontWeight: FontWeight.bold,
  letterSpacing: 0.6,
);
const gap = SizedBox(height: 14);

ThemeData printTheme() {
  const shape = RoundedRectangleBorder();
  const border = OutlineInputBorder(
    borderRadius: BorderRadius.zero,
    borderSide: BorderSide(color: ink, width: 1.5),
  );
  return ThemeData(
    fontFamily: 'Outfit',
    colorScheme: const ColorScheme.light(
      primary: ink,
      onPrimary: paper,
      secondary: alert,
      surface: paper,
      onSurface: ink,
      error: alert,
      primaryContainer: wash,
      secondaryContainer: caution,
      surfaceContainerHighest: wash,
      outline: muted,
    ),
    scaffoldBackgroundColor: paper,
    dialogTheme: const DialogThemeData(backgroundColor: paper, shape: shape),
    inputDecorationTheme: const InputDecorationTheme(
      enabledBorder: border,
      border: border,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.zero,
        borderSide: BorderSide(color: crimson, width: 2),
      ),
      filled: true,
      fillColor: stock,
      contentPadding: EdgeInsets.all(16),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: shape,
        minimumSize: const Size(48, 48),
        side: const BorderSide(width: 1.5, color: ink),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: shape,
        minimumSize: const Size(48, 50),
        backgroundColor: crimson,
        foregroundColor: Colors.white,
        textStyle: const TextStyle(
          fontFamily: 'Outfit',
          fontSize: 16,
          fontWeight: FontWeight.bold,
        ),
      ),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: crimson,
      linearTrackColor: wash,
    ),
    dividerColor: ink,
  );
}

class Poster extends StatelessWidget {
  final bool compact;
  const Poster({super.key, this.compact = false});
  @override
  Widget build(BuildContext context) => ColoredBox(
    color: ink,
    child: Stack(
      fit: StackFit.expand,
      children: [
        const RepaintBoundary(child: CustomPaint(painter: _Press())),
        Align(
          alignment: compact ? Alignment.center : const Alignment(0, -0.56),
          child: FractionallySizedBox(
            widthFactor: .86,
            child: TweenAnimationBuilder<double>(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 260),
              tween: Tween(begin: 0, end: 1),
              builder: (_, v, child) => Transform.translate(
                offset: Offset((1 - (v * 4).floor() / 4) * -18, 0),
                child: child,
              ),
              child: FittedBox(
                fit: BoxFit.contain,
                child: Transform.rotate(
                  angle: -.046,
                  child: const Text(
                    'EVENTOS',
                    style: TextStyle(
                      fontSize: 128,
                      fontFamily: 'Anton',
                      color: paper,
                      height: 1.18,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (!compact)
          const Align(
            alignment: Alignment(0, .78),
            child: Padding(
              padding: EdgeInsets.all(24),
              child: ColoredBox(
                color: ink,
                child: Padding(
                  padding: EdgeInsets.all(14),
                  child: Text(
                    'LIVE EVENT OPERATIONS  /  RECOVERY',
                    style: TextStyle(
                      color: paper,
                      fontFamily: 'Courier New',
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.5,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// Static screen print of a disrupted timeline and a replacement path.
class _Press extends CustomPainter {
  const _Press();
  @override
  void paint(Canvas c, Size size) {
    final w = size.width, h = size.height, r = Random(71), p = Paint();
    c.clipRect(Offset.zero & size);
    for (var y = 0.0; y < h; y += 10) {
      for (var x = 0.0; x < w; x += 10) {
        final distance = (x / w - y / h).abs();
        if (distance < .5) {
          c.drawCircle(
            Offset(x, y),
            3 * (.5 - distance),
            p..color = const Color(0x88f0ead6),
          );
        }
      }
    }
    final strip = Path();
    for (var i = 0; i <= 90; i++) {
      strip.lineTo(w * i / 90, h * (.56 - .21 * i / 90) + r.nextDouble() * 10);
    }
    for (var i = 90; i >= 0; i--) {
      strip.lineTo(w * i / 90, h * (.86 - .21 * i / 90) + r.nextDouble() * 9);
    }
    c.drawPath(strip..close(), p..color = crimson);
    c.save();
    c.translate(w * .07, h * .58);
    c.rotate(-.22);
    for (var i = 0; i < 5; i++) {
      final y = i * h * .036;
      c.drawLine(
        Offset(0, y),
        Offset(.85 * w, y),
        p
          ..color = ink
          ..strokeWidth = 1,
      );
      c.drawRect(
        Rect.fromLTWH(w * (.04 + .14 * i), y - h * .012, w * .19, h * .025),
        p..color = i == 2 ? gold : ink,
      );
      c.drawCircle(Offset(w * (.07 + .14 * i), y), 3, p..color = paper);
    }
    c.restore();
    for (var i = 0; i < 2500; i++) {
      c.drawRect(
        Rect.fromLTWH(
          w * r.nextDouble(),
          h * r.nextDouble(),
          r.nextDouble() * 5,
          1,
        ),
        p..color = i.isEven ? const Color(0x44f0ead6) : const Color(0x661a1a1a),
      );
    }
  }

  @override
  bool shouldRepaint(_Press oldDelegate) => false;
}

/// Section mastheads keep the ink texture outside the text column.
class Masthead extends StatelessWidget {
  const Masthead(this.text, {super.key, this.urgent = false});
  final String text;
  final bool urgent;
  @override
  Widget build(BuildContext context) => ColoredBox(
    color: urgent ? alert : ink,
    child: Row(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Text(
              text.toUpperCase(),
              style: title.copyWith(color: paper, fontSize: 30),
            ),
          ),
        ),
        const SizedBox(
          width: 78,
          height: 64,
          child: RepaintBoundary(child: CustomPaint(painter: _Press())),
        ),
      ],
    ),
  );
}
