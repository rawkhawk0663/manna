import 'dart:convert';
import 'dart:isolate';

import 'package:flutter/services.dart';

import 'bible.dart';
import 'l10n.dart';
import 'story.dart';

/// Ein Vers für die Suche. [plain] ist der vereinfachte Text.
class Entry {
  const Entry(this.book, this.chapter, this.number, this.text, this.plain);
  final int book;
  final int chapter;
  final String number;
  final String text;
  final String plain;

  String get reference => place(book, chapter, number);
  int get verse => int.parse(number.split('–').first);
}

/// Damit «Josef» auch «Joseph» findet und «dass» auch «daß»:
/// klein, ß als ss, ph als f, th als t, ohne Satzzeichen.
/// Die zweite Liste sagt zu jedem Zeichen, wo es im Original steht.
(String, List<int>) simplify(String s) {
  final out = StringBuffer();
  final at = <int>[];
  final low = s.toLowerCase();
  var space = true;
  for (var i = 0; i < low.length; i++) {
    final c = low[i];
    if (!_letter.hasMatch(c)) {
      if (!space) {
        out.write(' ');
        at.add(i);
      }
      space = true;
      continue;
    }
    space = false;
    final next = i + 1 < low.length ? low[i + 1] : '';
    final to = switch (c) { 'ß' => 'ss', 'p' when next == 'h' => 'f', 't' when next == 'h' => 't', _ => c };
    for (final _ in to.split('')) {
      at.add(i);
    }
    out.write(to);
    if (next == 'h' && (c == 'p' || c == 't')) i++;
  }
  return (out.toString(), at);
}

final _letter = RegExp(r'[a-z0-9äöüßéèëï]');

String plain(String s) => simplify(s).$1.trim();

/// Alle Verse einer Übersetzung.
class Index {
  const Index(this.entries);
  final List<Entry> entries;

  static Index build(Map<int, String> files) => Index([
        for (final MapEntry(key: book, value: source) in files.entries)
          for (final p in ((jsonDecode(source) as Map)['parts'] as List).cast<Map<String, Object?>>())
            for (final v in (p['verses']! as List).cast<List<Object?>>())
              Entry(book, v[0]! as int, '${v[1]}', unmarked(v[2]! as String), simplify(unmarked(v[2]! as String)).$1),
      ]);

  static final _loaded = <Translation, Future<Index>>{};

  /// Lädt im Hintergrund, damit die Oberfläche nicht stockt.
  static Future<Index> load(Translation t) => _loaded[t] ??= _load(t);

  static Future<Index> _load(Translation t) async {
    final numbers = [for (var i = t.onlyNew ? firstNew : 0; i < books.length; i++) i];
    // Der Umweg über async ist nötig: rootBundle.load antwortet manchmal sofort,
    // und damit liefert Future.wait eine leere Liste.
    Future<ByteData> book(int i) async => await rootBundle.load('assets/bibel/${bookId(t, i)}.json');
    final data = await Future.wait(numbers.map(book));
    final files = {for (final (i, d) in data.indexed) numbers[i]: utf8.decode(Uint8List.sublistView(d))};
    return Isolate.run(() => build(files));
  }

  /// Verse mit allen Wörtern (auch Wortanfänge). Steht die Eingabe genau so
  /// im Vers, kommt er zuerst; sonst gilt die Reihenfolge der Bibel.
  List<Entry> find(String query) {
    final q = plain(query);
    if (q.length < 2) return const [];
    final words = q.split(' ');
    final exact = <Entry>[], rest = <Entry>[];
    for (final e in entries) {
      final text = ' ${e.plain}';
      if (!words.every((w) => text.contains(' $w'))) continue;
      (words.length == 1 || text.contains(' $q') ? exact : rest).add(e);
    }
    return [...exact, ...rest];
  }
}

/// Kürzt lange Wörter hinten, damit «Hirte» auch «Hirt» findet.
String loosen(String query) => plain(query).split(' ').map((w) => w.length < 4 ? w : w.replaceFirst(RegExp(r'(ing|ed|en|er|es|em|e|s|n|t)$'), '')).join(' ');

/// Welche Stellen in [text] zur Suche passen, als Anfang und Ende.
List<(int, int)> hits(String text, String query) {
  final (p, at) = simplify(text);
  final found = <(int, int)>[];
  for (final w in plain(query).split(' ')) {
    if (w.isEmpty) continue;
    for (final m in RegExp('(?<![^ ])${RegExp.escape(w)}').allMatches(p)) {
      found.add((at[m.start], m.end < at.length ? at[m.end] : text.length));
    }
  }
  found.sort((a, b) => a.$1.compareTo(b.$1));
  final merged = <(int, int)>[];
  for (final (a, b) in found) {
    if (merged.isNotEmpty && a < merged.last.$2) {
      if (b > merged.last.$2) merged.last = (merged.last.$1, b);
    } else {
      merged.add((a, b));
    }
  }
  return merged;
}

const _short = {
  'mt': 39, 'mk': 40, 'lk': 41, 'jh': 42, 'apg': 43, 'ps': 18, 'spr': 19, 'pred': 20, 'koh': 20, 'hld': 21,
  'hl': 21, 'offb': 65, 'off': 65, 'joh': 42, 'phil': 49, 'phlm': 56, 'jud': 64, 'hes': 25, 'ez': 25, 'jn': 42, 'php': 49, 'jas': 58, 'sos': 21, 'songofsolomon': 21,
};

/// Versteht «Johannes 3,16», «joh 3 16», «1.Mose 1», «Psalm 23» und «John 3:16»,
/// die Namen immer in beiden Sprachen. Kurzformen gelten zuerst in der Sprache der Oberfläche.
({int book, int chapter, int? verse})? parseReference(String s, [Translation translation = Translation.schlachter]) {
  final m = RegExp(r'^\s*((?:[1-5]\s*\.?\s*)?[a-zäöü]+(?:\s+of\s+[a-z]+)?)\.?\s*(\d{1,3})(?:\s*[,:. ]\s*(\d{1,3}))?\s*$', caseSensitive: false).firstMatch(s);
  if (m == null) return null;
  String tight(String s) => plain(s).replaceAll(' ', '');
  final name = tight(m[1]!);
  String other(Book b) => tr(b.inEnglish, b.german);
  var book = _short[name] ?? books.indexWhere((b) => tight(b.name) == name || tight(other(b)) == name);
  if (book < 0) book = books.indexWhere((b) => tight(b.name).startsWith(name));
  if (book < 0) book = books.indexWhere((b) => tight(other(b)).startsWith(name));
  final chapter = int.parse(m[2]!);
  if (book < 0 || chapter < 1 || chapter > translation.chapters(book)) return null;
  return (book: book, chapter: chapter, verse: m[3] == null ? null : int.parse(m[3]!));
}
