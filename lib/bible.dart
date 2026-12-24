import 'l10n.dart';

/// Eine Übersetzung. [folder] ist der Ordner unter assets/bibel.
enum Translation {
  schlachter('s51', 'Schlachter 1951', 'Nah am Urtext, gut verständlich'),
  luther('l12', 'Luther 1912', 'Der klassische Wortlaut'),
  menge('mng', 'Menge 1939', 'Sehr genau, mit Ergänzungen in Klammern'),
  neue('neu', 'NeÜ bibel.heute', 'Heutiges Deutsch, mit Fussnoten und Einleitungen'),
  volx('volx', 'Volxbibel', 'Heutige Umgangssprache, nur Neues Testament'),
  bsb('bsb', 'Berean Standard', 'Modern English, easy to follow'),
  web('web', 'World English', 'Modern English, fairly literal'),
  kjv('kjv', 'King James', 'The classic wording');

  const Translation(this.folder, this.label, this.note);
  final String folder;
  final String label;
  final String note;

  bool get onlyNew => this == volx;

  /// Vorwort und Einleitungen gehören dazu.
  bool get hasIntros => this == neue;

  /// Joel und Maleachi teilt die NeÜ anders ein.
  int chapters(int book) => this == neue ? const {28: 4, 38: 3}[book] ?? books[book].chapters : books[book].chapters;
  bool get inEnglish => index >= bsb.index;

  /// Womit man in der Sprache der Oberfläche anfängt.
  static Translation get standard => english ? bsb : schlachter;

  /// Zur Wahl stehen nur die in der Sprache der Oberfläche.
  static Iterable<Translation> get offered => values.where((t) => t.inEnglish == english);

  /// Diese Übersetzung, oder die übliche, wenn die Oberfläche eine andere Sprache hat.
  Translation get matching => inEnglish == english ? this : standard;

  /// Bücher heissen «l12/43», Geschichten «jona@l12». Ohne Angabe ist es Schlachter.
  static Translation of(String id) =>
      values.firstWhere((t) => id.startsWith('${t.folder}/') || id.endsWith('@${t.folder}'), orElse: () => schlachter);
}

/// Ein Buch der Bibel mit der Zahl seiner Kapitel.
class Book {
  const Book(this.german, this.inEnglish, this.chapters);
  final String german;
  final String inEnglish;
  final int chapters;

  String get name => tr(german, inEnglish);

  /// Name in Stellenangaben: «Psalm 23», nicht «Psalmen 23».
  String get single => chapters == 150 ? 'Psalm' : name;
}

/// «Johannes 3,16», englisch «John 3:16». Ohne [verse] das ganze Kapitel.
String place(int book, int chapter, [Object? verse]) =>
    '${books[book].single} $chapter${verse == null ? '' : '${tr(',', ':')}$verse'}';

const josef = 'josef';
const firstNew = 39;

/// Dateiname eines Buchs, z. B. «s51/43».
String bookId(Translation t, int book) => '${t.folder}/${'${book + 1}'.padLeft(2, '0')}';

/// Kennung einer Geschichte, z. B. «jona» oder «jona@l12».
String storyId(Translation t, String slug) => t == Translation.schlachter ? slug : '$slug@${t.folder}';
String slugOf(String id) => id.split('@').first;

/// Stelle in [books], oder -1 bei einer Geschichte.
int bookOf(String id) => id.contains('/') ? int.parse(id.split('/').last) - 1 : -1;

const books = [
  Book('1. Mose', 'Genesis', 50),
  Book('2. Mose', 'Exodus', 40),
  Book('3. Mose', 'Leviticus', 27),
  Book('4. Mose', 'Numbers', 36),
  Book('5. Mose', 'Deuteronomy', 34),
  Book('Josua', 'Joshua', 24),
  Book('Richter', 'Judges', 21),
  Book('Rut', 'Ruth', 4),
  Book('1. Samuel', '1 Samuel', 31),
  Book('2. Samuel', '2 Samuel', 24),
  Book('1. Könige', '1 Kings', 22),
  Book('2. Könige', '2 Kings', 25),
  Book('1. Chronik', '1 Chronicles', 29),
  Book('2. Chronik', '2 Chronicles', 36),
  Book('Esra', 'Ezra', 10),
  Book('Nehemia', 'Nehemiah', 13),
  Book('Ester', 'Esther', 10),
  Book('Hiob', 'Job', 42),
  Book('Psalmen', 'Psalms', 150),
  Book('Sprüche', 'Proverbs', 31),
  Book('Prediger', 'Ecclesiastes', 12),
  Book('Hoheslied', 'Song of Songs', 8),
  Book('Jesaja', 'Isaiah', 66),
  Book('Jeremia', 'Jeremiah', 52),
  Book('Klagelieder', 'Lamentations', 5),
  Book('Hesekiel', 'Ezekiel', 48),
  Book('Daniel', 'Daniel', 12),
  Book('Hosea', 'Hosea', 14),
  Book('Joel', 'Joel', 3),
  Book('Amos', 'Amos', 9),
  Book('Obadja', 'Obadiah', 1),
  Book('Jona', 'Jonah', 4),
  Book('Micha', 'Micah', 7),
  Book('Nahum', 'Nahum', 3),
  Book('Habakuk', 'Habakkuk', 3),
  Book('Zefanja', 'Zephaniah', 3),
  Book('Haggai', 'Haggai', 2),
  Book('Sacharja', 'Zechariah', 14),
  Book('Maleachi', 'Malachi', 4),
  Book('Matthäus', 'Matthew', 28),
  Book('Markus', 'Mark', 16),
  Book('Lukas', 'Luke', 24),
  Book('Johannes', 'John', 21),
  Book('Apostelgeschichte', 'Acts', 28),
  Book('Römer', 'Romans', 16),
  Book('1. Korinther', '1 Corinthians', 16),
  Book('2. Korinther', '2 Corinthians', 13),
  Book('Galater', 'Galatians', 6),
  Book('Epheser', 'Ephesians', 6),
  Book('Philipper', 'Philippians', 4),
  Book('Kolosser', 'Colossians', 4),
  Book('1. Thessalonicher', '1 Thessalonians', 5),
  Book('2. Thessalonicher', '2 Thessalonians', 3),
  Book('1. Timotheus', '1 Timothy', 6),
  Book('2. Timotheus', '2 Timothy', 4),
  Book('Titus', 'Titus', 3),
  Book('Philemon', 'Philemon', 1),
  Book('Hebräer', 'Hebrews', 13),
  Book('Jakobus', 'James', 5),
  Book('1. Petrus', '1 Peter', 5),
  Book('2. Petrus', '2 Peter', 3),
  Book('1. Johannes', '1 John', 5),
  Book('2. Johannes', '2 John', 1),
  Book('3. Johannes', '3 John', 1),
  Book('Judas', 'Jude', 1),
  Book('Offenbarung', 'Revelation', 22),
];

/// Eine Bibelstelle vom ersten bis zum letzten Vers. [book] zählt ab 0.
class Passage {
  const Passage(this.book, this.from, this.to);
  final int book;
  final (int, int) from;
  final (int, int) to;

  bool contains(int chapter, int verse) {
    final x = chapter * 1000 + verse;
    return x >= from.$1 * 1000 + from.$2 && x <= to.$1 * 1000 + to.$2;
  }

  static final _form = RegExp(r'^(?:(.+) )?(\d+):(\d+)-(\d+):(\d+)$');

  /// «1. Mose 18:1-18:15; 21:1-21:7», immer deutsch. Ohne Namen gilt das Buch davor.
  static List<Passage> parse(String text) {
    var book = -1;
    return [
      for (final part in text.split('; '))
        () {
          final m = _form.firstMatch(part)!;
          if (m[1] != null) book = books.indexWhere((b) => b.german == m[1]);
          int n(int i) => int.parse(m[i]!);
          return Passage(book, (n(2), n(3)), (n(4), n(5)));
        }(),
    ];
  }
}
