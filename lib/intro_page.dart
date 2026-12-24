import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'bible.dart';
import 'l10n.dart';
import 'story.dart';
import 'theme.dart';
import 'widgets.dart';

/// Vorwort einer Übersetzung oder Einleitung zu einem Buch.
class IntroPage extends StatelessWidget {
  IntroPage.preface(Translation t, {super.key})
      : title = tr('Vorwort', 'Preface'),
        _lines = rootBundle.loadString('assets/bibel/${t.folder}/vorwort.json').then((s) => parseLines(jsonDecode(s) as List<Object?>));

  IntroPage.book(String id, {super.key})
      : title = tr('Einleitung', 'Introduction'),
        _lines = Story.load(id).then((s) => s.intro);

  final String title;
  final Future<Lines> _lines;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: FutureBuilder(
          future: _lines,
          builder: (context, snap) => ListView(
            padding: EdgeInsets.fromLTRB(24, 8, 24, 32 + MediaQuery.viewPaddingOf(context).bottom),
            children: [
              for (final (i, line) in (snap.data ?? const <({bool heading, String text})>[]).indexed)
                Padding(
                  padding: EdgeInsets.only(top: line.heading && i > 0 ? 20 : 0, bottom: 12),
                  child: Text.rich(
                    TextSpan(children: markedSpans(line.text)),
                    style: line.heading ? serif(24, color: context.ink) : serif(18, color: context.ink, height: 1.5),
                  ),
                ),
            ],
          ),
        ),
      );
}
