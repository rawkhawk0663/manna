import 'package:flutter/material.dart';

import 'bible.dart';
import 'l10n.dart';
import 'theme.dart';

String openLabel(String app) => tr('$app öffnen', 'Open $app');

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

/// Die Übersetzungen in der Sprache der Oberfläche, in einer Zeile zum Wischen.
class TranslationRow extends StatelessWidget {
  const TranslationRow({super.key, required this.chosen, required this.onChoose, this.withNewOnly = true});
  final Translation chosen;
  final ValueChanged<Translation> onChoose;

  /// Auch Übersetzungen, die nur das Neue Testament haben.
  final bool withNewOnly;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        child: Row(
          spacing: 8,
          children: [
            for (final t in Translation.offered)
              if (withNewOnly || !t.onlyNew) Choice(label: t.label, on: t == chosen, onTap: () => onChoose(t)),
          ],
        ),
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
            label: tr('Lesezeit: ${(progress * 100).round()} Prozent', 'Reading time: ${(progress * 100).round()} percent'),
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

/// Der Haken bei gelesenen Teilen, sonst ein leerer Kreis.
class ReadCheck extends StatelessWidget {
  const ReadCheck(this.read, {super.key});
  final bool read;

  @override
  Widget build(BuildContext context) => Icon(
        read ? Icons.check_circle : Icons.circle_outlined,
        size: 28,
        color: read ? context.petrol : context.ink.withValues(alpha: .3),
        semanticLabel: read ? tr('gelesen', 'read') : tr('noch nicht gelesen', 'not read yet'),
      );
}
