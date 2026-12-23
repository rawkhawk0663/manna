import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'theme.dart';

/// Eine Wahl unter mehreren. Ohne [onTap] gerade nicht änderbar.
class Choice extends StatelessWidget {
  const Choice({super.key, required this.label, required this.on, required this.onTap});
  final String label;
  final bool on;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ChoiceChip(
        label: Text(label),
        selected: on,
        showCheckmark: false,
        labelStyle: sans(15, color: on ? context.onPetrol : (onTap == null ? context.muted : context.ink)),
        selectedColor: context.petrol,
        disabledColor: on ? context.petrol : Colors.transparent,
        backgroundColor: Colors.transparent,
        side: BorderSide(color: on ? context.petrol : context.ink.withValues(alpha: .25)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        onSelected: onTap == null ? null : (_) => onTap!(),
      );
}

/// Das rote Lesebändchen. Es hängt oben am Bildschirm und wächst beim Lesen.
class Ribbon extends StatelessWidget {
  const Ribbon({super.key, required this.progress});
  final double progress;

  @override
  Widget build(BuildContext context) => Positioned(
        top: 0,
        bottom: 0,
        right: 24,
        width: 16,
        child: IgnorePointer(
          child: Semantics(
            label: 'Lesezeit: ${(progress * 100).round()} Prozent',
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: progress),
              duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              builder: (context, p, _) =>
                  CustomPaint(painter: _RibbonPainter(p, MediaQuery.viewPaddingOf(context).top + 44)),
            ),
          ),
        ),
      );
}

class _RibbonPainter extends CustomPainter {
  _RibbonPainter(this.progress, this.start);
  final double progress;
  final double start;

  @override
  void paint(Canvas canvas, Size size) {
    final h = start + (size.height - 20 - start) * progress;
    canvas.drawPath(
      Path()
        ..lineTo(size.width, 0)
        ..lineTo(size.width, h)
        ..lineTo(size.width / 2, h - 9)
        ..lineTo(0, h)
        ..close(),
      Paint()..color = MannaColors.ribbon,
    );
  }

  @override
  bool shouldRepaint(_RibbonPainter old) => old.progress != progress || old.start != start;
}

/// Josefs Nacht: Dünen, ein Zelt und Sterne, die sehr langsam funkeln.
/// Bewusst nur wenige Bilder pro Sekunde, das schont den Akku.
class NightScene extends StatefulWidget {
  const NightScene({super.key, this.still = false});
  final bool still;

  @override
  State<NightScene> createState() => _NightSceneState();
}

class _NightSceneState extends State<NightScene> {
  final _time = ValueNotifier<double>(0);
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _update();
  }

  @override
  void didUpdateWidget(NightScene old) {
    super.didUpdateWidget(old);
    _update();
  }

  void _update() {
    final move = !widget.still && !MediaQuery.disableAnimationsOf(context) && TickerMode.valuesOf(context).enabled;
    if (!move) {
      _timer?.cancel();
      _timer = null;
    } else {
      _timer ??= Timer.periodic(const Duration(milliseconds: 66), (_) => _time.value += 0.066);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: CustomPaint(painter: _NightPainter(_time), size: Size.infinite),
      );
}

class _NightPainter extends CustomPainter {
  _NightPainter(this.time) : super(repaint: time);
  final ValueNotifier<double> time;

  // Lage in Anteilen der Breite und Höhe
  static const _stars = [
    (.08, .16, 2.2), (.21, .34, 1.4), (.34, .1, 1.5), (.45, .27, 2.4), (.55, .12, 1.3),
    (.66, .3, 1.5), (.78, .08, 2.2), (.9, .24, 1.4), (.14, .5, 1.3), (.72, .44, 1.2),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, Paint()..color = MannaColors.night);
    for (final (i, (x, y, r)) in _stars.indexed) {
      final glow = .72 + .28 * math.cos(time.value * 2 * math.pi / (11 + i * .9) + i * 1.7);
      canvas.drawCircle(Offset(x * w, y * h), r, Paint()..color = Colors.white.withValues(alpha: glow));
    }
    void dune(double left, double up, double right, Color color) => canvas.drawPath(
          Path()
            ..moveTo(0, left * h)
            ..cubicTo(w * .22, (left - up) * h, w * .4, (left - up) * h, w * .58, (left - up * .1) * h)
            ..quadraticBezierTo(w * .82, (left + up * .7) * h, w, right * h)
            ..lineTo(w, h)
            ..lineTo(0, h)
            ..close(),
          Paint()..color = color,
        );
    dune(.68, .15, .56, const Color(0xFF5B55A3));
    dune(.84, .12, .8, const Color(0xFFE0A43A));

    final s = h / 170;
    canvas.save();
    canvas.translate(w * .64, h * .86);
    canvas.scale(s);
    Path tri(double ax, double ay, double bx, double cx) => Path()
      ..moveTo(ax, ay)
      ..lineTo(bx, 0)
      ..lineTo(cx, 0)
      ..close();
    canvas.drawPath(tri(0, -52, -34, 34), Paint()..color = const Color(0xFFF6D58B));
    canvas.drawPath(tri(0, -52, 10, 34), Paint()..color = const Color(0xFFC98527));
    canvas.drawPath(tri(0, -31, -10, 10), Paint()..color = MannaColors.night);
    // Licht im Zelt
    final light = .55 + .12 * math.sin(time.value * 2 * math.pi / 13);
    canvas.drawPath(tri(0, -24, -7, 7), Paint()..color = const Color(0xFFFFDF7A).withValues(alpha: light));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_NightPainter old) => old.time != time;
}
