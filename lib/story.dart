import 'dart:convert';

import 'package:flutter/services.dart';

class Verse {
  const Verse(this.part, this.chapter, this.number, this.text, this.first);

  /// Abschnitt der Geschichte, ab 0.
  final int part;
  final int chapter;

  /// «16», bei zusammengefassten Versen «46–47».
  final String number;
  final String text;

  /// Erster Vers seines Abschnitts.
  final bool first;
}

class Story {
  const Story(this.id, this.title, this.book, this.parts, this.verses, {this.chapters = false});

  /// Dateiname unter assets/bibel, ohne Endung.
  final String id;
  final String title;
  final String book;
  final List<String> parts;
  final List<Verse> verses;

  /// Ganzes Buch: gezählt wird in Kapiteln statt in Teilen.
  final bool chapters;

  String reference(Verse v) => '$book ${v.chapter},${v.number}';

  /// Überschrift am Anfang eines Abschnitts.
  String heading(Verse v) {
    if (!chapters) return 'Teil ${v.part + 1}: ${parts[v.part]}';
    return parts[v.part].isEmpty && v.number == '1' ? '$_unit ${v.chapter}' : parts[v.part];
  }

  String get _unit => book == 'Psalm' ? 'Psalm' : 'Kapitel';

  /// Was die Ansicht «Ganzes Kapitel» am Stück zeigt.
  int group(Verse v) => chapters ? v.chapter : v.part;
  String groupTitle(Verse v) => chapters ? '$book ${v.chapter}' : parts[v.part];

  /// Wo man gerade ist, für die Startseite.
  String place(Verse v) {
    if (!chapters) return 'Teil ${v.part + 1} von ${parts.length}: ${parts[v.part]}';
    return '$_unit ${v.chapter}${parts[v.part].isEmpty ? '' : ': ${parts[v.part]}'}';
  }

  int startOf(int chapter) => verses.indexWhere((v) => v.chapter == chapter);

  /// Dieselbe Stelle wie [v] aus einer anderen Übersetzung.
  int find(Verse v) {
    int number(Verse x) => int.parse(x.number.split('–').first);
    final i = verses.lastIndexWhere((x) => x.chapter == v.chapter && number(x) <= number(v));
    return i < 0 ? 0 : i;
  }

  static Story parse(String id, String source) {
    final m = jsonDecode(source) as Map<String, Object?>;
    final parts = <String>[];
    final verses = <Verse>[];
    for (final p in (m['parts']! as List<Object?>).cast<Map<String, Object?>>()) {
      parts.add(p['title']! as String);
      var first = true;
      for (final v in (p['verses']! as List<Object?>).cast<List<Object?>>()) {
        verses.add(Verse(parts.length - 1, v[0]! as int, '${v[1]}', v[2]! as String, first));
        first = false;
      }
    }
    return Story(id, m['title']! as String, m['book']! as String, parts, verses, chapters: m['chapters'] == true);
  }

  static Future<Story> load(String id) async => parse(id, await rootBundle.loadString('assets/bibel/$id.json'));
}

int words(String text) => text.split(' ').length;

/// Zählt die Lesezeit. Bleibt ein Vers viel länger stehen, als man zum Lesen
/// braucht, wartet die Uhr, bis man weiterwischt.
class ReadingClock {
  int _onVerse = 0;
  int _allowed = 0;

  void show(String text) => showWords(words(text));

  void showWords(int count) {
    _onVerse = 0;
    _allowed = allowance(count);
  }

  /// Grosszügig: etwa dreimal so lang wie gemütliches Lesen, mindestens 20 Sekunden.
  static int allowance(int words) => words < 20 ? 20 : words;

  bool get waiting => _onVerse >= _allowed;

  /// Jede Sekunde aufrufen; sagt, ob diese Sekunde zählt.
  bool tick() {
    if (waiting) return false;
    _onVerse++;
    return true;
  }
}
