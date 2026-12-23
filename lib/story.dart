import 'dart:convert';

import 'package:flutter/services.dart';

class Verse {
  const Verse(this.part, this.chapter, this.number, this.text, this.first);

  /// Abschnitt der Geschichte, ab 0.
  final int part;
  final int chapter;
  final int number;
  final String text;

  /// Erster Vers seines Abschnitts.
  final bool first;
}

class Story {
  const Story(this.title, this.book, this.parts, this.verses);
  final String title;
  final String book;
  final List<String> parts;
  final List<Verse> verses;

  String reference(Verse v) => '$book ${v.chapter},${v.number}';

  static Story parse(String source) {
    final m = jsonDecode(source) as Map<String, Object?>;
    final parts = <String>[];
    final verses = <Verse>[];
    for (final p in (m['parts']! as List<Object?>).cast<Map<String, Object?>>()) {
      parts.add(p['title']! as String);
      var first = true;
      for (final v in (p['verses']! as List<Object?>).cast<List<Object?>>()) {
        verses.add(Verse(parts.length - 1, v[0]! as int, v[1]! as int, v[2]! as String, first));
        first = false;
      }
    }
    return Story(m['title']! as String, m['book']! as String, parts, verses);
  }

  static Future<Story> load() async => parse(await rootBundle.loadString('assets/bibel/josef.json'));
}

/// Zählt die Lesezeit. Bleibt ein Vers viel länger stehen, als man zum Lesen
/// braucht, wartet die Uhr, bis man weiterwischt.
class ReadingClock {
  int _onVerse = 0;
  int _allowed = 0;

  void show(String text) {
    _onVerse = 0;
    _allowed = allowance(text);
  }

  /// Grosszügig: etwa dreimal so lang wie gemütliches Lesen, mindestens 20 Sekunden.
  static int allowance(String text) => text.split(' ').length < 20 ? 20 : text.split(' ').length;

  bool get waiting => _onVerse >= _allowed;

  /// Jede Sekunde aufrufen; sagt, ob diese Sekunde zählt.
  bool tick() {
    if (waiting) return false;
    _onVerse++;
    return true;
  }
}
