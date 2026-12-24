import 'dart:convert';

import 'package:flutter/services.dart';

import 'bible.dart';
import 'l10n.dart';
import 'stories.dart';

class Verse {
  Verse(this.part, this.book, this.chapter, this.number, this.marked, this.first, {int? from, int? to, int? page, this.notes = const []})
      : text = unmarked(marked),
        page = page ?? chapter,
        from = from ?? chapter * 1000 + int.parse(number.split('–').first),
        to = to ?? chapter * 1000 + int.parse(number.split('–').last);

  /// [row] ist [Kapitel, Vers, Text] oder dazu {s, p, n}, siehe tool/make_neue.py.
  factory Verse.row(int part, int book, List<Object?> row, bool first) {
    final more = row.length > 3 ? row[3]! as Map<String, Object?> : const <String, Object?>{};
    final s = (more['s'] as List<Object?>?)?.cast<List<Object?>>();
    int at(List<Object?> x) => (x[0]! as int) * 1000 + (x[1]! as int);
    return Verse(part, book, row[0]! as int, '${row[1]}', row[2]! as String, first,
        from: s == null ? null : at(s.first),
        to: s == null ? null : at(s.last),
        page: more['p'] as int?,
        notes: (more['n'] as List<Object?>? ?? const []).cast<String>());
  }

  Verse inPart(int part, bool first) => Verse(part, book, chapter, number, marked, first, from: from, to: to, page: page, notes: notes);

  /// Abschnitt der Geschichte, ab 0.
  final int part;

  /// Stelle in [books].
  final int book;
  final int chapter;

  /// «16», bei zusammengefassten Versen «46–47».
  final String number;

  /// Kapitel, unter dem der Vers steht. Fast immer [chapter].
  final int page;

  /// Die Stelle in der gemeinsamen Zählung, als Kapitel × 1000 + Vers. Darüber
  /// finden sich Übersetzungen, die selbst anders zählen. [chapter] und
  /// [number] sind die Zählung der Übersetzung.
  final int from;
  final int to;

  final String text;

  /// Der Text mit <i> und <b>.
  final String marked;
  final List<String> notes;

  /// Erster Vers seines Abschnitts.
  final bool first;
}

class Story {
  const Story(this.id, this.verses, [this._parts = const [], this.over = const [], this.intro = const []]);

  /// Buch: Dateiname unter assets/bibel ohne Endung. Geschichte: siehe [storyId].
  final String id;
  final List<Verse> verses;

  /// Zwischentitel aus der Übersetzung, nur bei Büchern.
  final List<String> _parts;

  /// Grössere Überschriften über einem Zwischentitel, gleich viele wie [parts].
  final List<List<String>> over;

  /// Einleitung zum Buch, siehe [Lines].
  final Lines intro;

  /// Ganzes Buch: gezählt wird in Kapiteln statt in Teilen.
  bool get chapters => bookOf(id) >= 0;

  String get title => chapters ? books[bookOf(id)].name : storyDef(slugOf(id)).title;
  List<String> get parts => chapters ? _parts : [for (final (title, _) in storyDef(slugOf(id)).parts) title];

  String reference(Verse v) => place(v.book, v.chapter, v.number);

  /// Überschrift am Anfang eines Abschnitts.
  String heading(Verse v) {
    if (!chapters) return parts.length == 1 ? parts.single : '${tr('Teil', 'Part')} ${v.part + 1}: ${parts[v.part]}';
    if (parts[v.part].isEmpty) return v.number == '1' ? _chapter(v) : '';
    return [...overOf(v), parts[v.part]].join('\n');
  }

  List<String> overOf(Verse v) => v.part < over.length ? over[v.part] : const [];

  String _chapter(Verse v) => books[v.book].chapters == 150 ? place(v.book, v.page) : '${tr('Kapitel', 'Chapter')} ${v.page}';

  /// Was die Ansicht «Ganzes Kapitel» am Stück zeigt.
  int group(Verse v) => chapters ? v.page : v.part;
  String groupTitle(Verse v) => chapters ? place(v.book, v.page) : parts[v.part];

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

  int startOf(int chapter) => verses.indexWhere((v) => v.page == chapter);

  /// Der Vers in der Zählung dieser Übersetzung, sonst der Anfang des Kapitels.
  int at(int chapter, int verse) {
    final i = verses.lastIndexWhere((v) => v.chapter == chapter && int.parse(v.number.split('–').first) <= verse);
    return i < 0 ? startOf(chapter) : i;
  }

  /// Dieselbe Stelle wie [v] aus einer anderen Übersetzung.
  int find(Verse v) {
    final i = verses.lastIndexWhere((x) => x.book == v.book && x.from ~/ 1000 == v.from ~/ 1000 && x.from <= v.from);
    return i < 0 ? 0 : i;
  }

  static Story parse(String id, String source) {
    final m = jsonDecode(source) as Map<String, Object?>;
    final parts = <String>[];
    final verses = <Verse>[];
    final over = <List<String>>[];
    for (final p in (m['parts']! as List<Object?>).cast<Map<String, Object?>>()) {
      parts.add(p['title']! as String);
      over.add((p['over'] as List<Object?>? ?? const []).cast<String>());
      var first = true;
      for (final v in (p['verses']! as List<Object?>).cast<List<Object?>>()) {
        verses.add(Verse.row(parts.length - 1, bookOf(id), v, first));
        first = false;
      }
    }
    return Story(id, verses, parts, over, parseLines(m['intro'] as List<Object?>? ?? const []));
  }

  /// Setzt eine Geschichte aus den Büchern [from] zusammen.
  static Story compose(String id, Map<int, Story> from) {
    final def = storyDef(slugOf(id));
    final verses = <Verse>[];
    for (final (part, (_, passages)) in def.parts.indexed) {
      var first = true;
      for (final p in Passage.parse(passages)) {
        for (final v in from[p.book]!.verses) {
          if (!p.contains(v.from ~/ 1000, v.from % 1000)) continue;
          verses.add(v.inPart(part, first));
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

/// Vorwort oder Einleitung: Überschriften und Absätze.
typedef Lines = List<({bool heading, String text})>;

Lines parseLines(List<Object?> items) =>
    [for (final x in items.cast<List<Object?>>()) (heading: x[0] == 'h', text: x[1]! as String)];

String unmarked(String s) => s.contains('<') ? s.replaceAll(RegExp('</?[ib]>'), '') : s;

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
