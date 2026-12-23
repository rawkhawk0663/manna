import 'dart:convert';

import 'package:flutter/services.dart';

import 'bible.dart';
import 'l10n.dart';
import 'stories.dart';

class Verse {
  const Verse(this.part, this.book, this.chapter, this.number, this.text, this.first);

  /// Abschnitt der Geschichte, ab 0.
  final int part;

  /// Stelle in [books].
  final int book;
  final int chapter;

  /// «16», bei zusammengefassten Versen «46–47».
  final String number;
  final String text;

  /// Erster Vers seines Abschnitts.
  final bool first;
}

class Story {
  const Story(this.id, this.verses, [this._parts = const []]);

  /// Buch: Dateiname unter assets/bibel ohne Endung. Geschichte: siehe [storyId].
  final String id;
  final List<Verse> verses;

  /// Zwischentitel aus der Übersetzung, nur bei Büchern.
  final List<String> _parts;

  /// Ganzes Buch: gezählt wird in Kapiteln statt in Teilen.
  bool get chapters => bookOf(id) >= 0;

  String get title => chapters ? books[bookOf(id)].name : storyDef(slugOf(id)).title;
  List<String> get parts => chapters ? _parts : [for (final (title, _) in storyDef(slugOf(id)).parts) title];

  String reference(Verse v) => place(v.book, v.chapter, v.number);

  /// Überschrift am Anfang eines Abschnitts.
  String heading(Verse v) {
    if (!chapters) return parts.length == 1 ? parts.single : '${tr('Teil', 'Part')} ${v.part + 1}: ${parts[v.part]}';
    return parts[v.part].isEmpty && v.number == '1' ? _chapter(v) : parts[v.part];
  }

  String _chapter(Verse v) => books[v.book].chapters == 150 ? place(v.book, v.chapter) : '${tr('Kapitel', 'Chapter')} ${v.chapter}';

  /// Was die Ansicht «Ganzes Kapitel» am Stück zeigt.
  int group(Verse v) => chapters ? v.chapter : v.part;
  String groupTitle(Verse v) => chapters ? place(v.book, v.chapter) : parts[v.part];

  /// Wo man gerade ist, für die Startseite.
  String where(Verse v) {
    if (!chapters && parts.length == 1) return parts.single;
    if (!chapters) return '${tr('Teil', 'Part')} ${v.part + 1} ${tr('von', 'of')} ${parts.length}: ${parts[v.part]}';
    return '${_chapter(v)}${parts[v.part].isEmpty ? '' : ': ${parts[v.part]}'}';
  }

  int partStart(int part) => verses.indexWhere((v) => v.part == part);

  /// Lesezeit eines Teils bei gemütlichen 180 Wörtern pro Minute.
  int minutes(int part) => minutesFor(verses.where((v) => v.part == part));
  int get allMinutes => minutesFor(verses);
  static int minutesFor(Iterable<Verse> v) => (v.fold(0, (n, x) => n + words(x.text)) / 180).round().clamp(1, 999);

  int startOf(int chapter) => verses.indexWhere((v) => v.chapter == chapter);

  /// Dieselbe Stelle wie [v] aus einer anderen Übersetzung.
  int find(Verse v) {
    int number(Verse x) => int.parse(x.number.split('–').first);
    final i = verses.lastIndexWhere((x) => x.book == v.book && x.chapter == v.chapter && number(x) <= number(v));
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
        verses.add(Verse(parts.length - 1, bookOf(id), v[0]! as int, '${v[1]}', v[2]! as String, first));
        first = false;
      }
    }
    return Story(id, verses, parts);
  }

  /// Setzt eine Geschichte aus den Büchern [from] zusammen.
  static Story compose(String id, Map<int, Story> from) {
    final def = storyDef(slugOf(id));
    final verses = <Verse>[];
    for (final (part, (_, passages)) in def.parts.indexed) {
      var first = true;
      for (final p in Passage.parse(passages)) {
        for (final v in from[p.book]!.verses) {
          if (!p.contains(v.chapter, int.parse(v.number.split('–').first))) continue;
          verses.add(Verse(part, v.book, v.chapter, v.number, v.text, first));
          first = false;
        }
      }
    }
    return Story(id, verses);
  }

  static Future<Story> load(String id) async {
    Future<Story> book(String id) async => parse(id, await rootBundle.loadString('assets/bibel/$id.json'));
    if (bookOf(id) >= 0) return book(id);
    final t = Translation.of(id);
    return compose(id, {
      for (final b in storyDef(slugOf(id)).passages.map((p) => p.book).toSet()) b: await book(bookId(t, b)),
    });
  }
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
