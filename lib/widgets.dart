import 'package:flutter/material.dart';

import 'bible.dart';
import 'l10n.dart';
import 'theme.dart';

String openLabel(String app) => tr('$app öffnen', 'Open $app');

/// Text mit <i> und <b>. Mit [star] haben die Sternchen der Fussnoten diese Farbe.
List<TextSpan> markedSpans(String s, {Color? star}) {
  final spans = <TextSpan>[];
  var italic = false, bold = false, from = 0;
  void add(String text, [Color? color]) {
    if (text.isEmpty) return;
    spans.add(TextSpan(
      text: text,
      style: italic || bold || color != null
          ? TextStyle(
              color: color,
              fontStyle: italic ? FontStyle.italic : null,
              fontVariations: bold ? const [FontVariation('wght', 700)] : null,
            )
          : null,
    ));
  }

  for (final m in RegExp(star == null ? '</?[ib]>' : r'</?[ib]>|\*').allMatches(s)) {
    add(s.substring(from, m.start));
    from = m.end;
    switch (m[0]) {
      case '<i>' || '</i>':
        italic = m[0] == '<i>';
      case '<b>' || '</b>':
        bold = m[0] == '<b>';
      default:
        add('*', star);
    }
  }
  add(s.substring(from));
  return spans;
}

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
class TranslationRow extends StatefulWidget {
  const TranslationRow({super.key, required this.chosen, required this.onChoose, this.withNewOnly = true});
  final Translation chosen;
  final ValueChanged<Translation> onChoose;

  /// Auch Übersetzungen, die nur das Neue Testament haben.
  final bool withNewOnly;

  @override
  State<TranslationRow> createState() => _TranslationRowState();
}

class _TranslationRowState extends State<TranslationRow> {
  final _chosen = GlobalKey();

  @override
  void initState() {
    super.initState();
    // Die gewählte soll gleich zu sehen sein.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final box = _chosen.currentContext?.findRenderObject();
      if (box != null) Scrollable.of(_chosen.currentContext!).position.ensureVisible(box, alignment: .5);
    });
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        child: Row(
          spacing: 8,
          children: [
            for (final t in Translation.offered)
              if (widget.withNewOnly || !t.onlyNew)
                Choice(
                  key: t == widget.chosen ? _chosen : null,
                  label: t.label,
                  on: t == widget.chosen,
                  onTap: () => widget.onChoose(t),
                ),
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
