/// Eine Übersetzung. [folder] ist der Ordner unter assets/bibel.
enum Translation {
  schlachter('s51', 'Schlachter 1951', 'Nah am Urtext, gut verständlich'),
  luther('l12', 'Luther 1912', 'Der klassische Wortlaut'),
  volx('volx', 'Volxbibel', 'Heutige Umgangssprache, nur Neues Testament');

  const Translation(this.folder, this.label, this.note);
  final String folder;
  final String label;
  final String note;

  bool get onlyNew => this == volx;

  /// Bücher heissen «l12/43», Geschichten «jona@l12». Ohne Angabe ist es Schlachter.
  static Translation of(String id) =>
      values.firstWhere((t) => id.startsWith('${t.folder}/') || id.endsWith('@${t.folder}'), orElse: () => schlachter);
}

/// Ein Buch der Bibel mit der Zahl seiner Kapitel.
class Book {
  const Book(this.name, this.chapters);
  final String name;
  final int chapters;
}

const josef = 'josef';
const firstNew = 39;

/// Dateiname eines Buchs, z. B. «s51/43».
String bookId(Translation t, int book) => '${t.folder}/${'${book + 1}'.padLeft(2, '0')}';

/// Nummer eines Buchs nach seinem Namen in Stellenangaben («Psalm 23»).
int bookNamed(String name) => books.indexWhere((b) => b.name == (name == 'Psalm' ? 'Psalmen' : name));

/// Kennung einer Geschichte, z. B. «jona» oder «jona@l12».
String storyId(Translation t, String slug) => t == Translation.schlachter ? slug : '$slug@${t.folder}';
String slugOf(String id) => id.split('@').first;

/// Stelle in [books], oder -1 bei einer Geschichte.
int bookOf(String id) => id.contains('/') ? int.parse(id.split('/').last) - 1 : -1;

const books = [
  Book('1. Mose', 50),
  Book('2. Mose', 40),
  Book('3. Mose', 27),
  Book('4. Mose', 36),
  Book('5. Mose', 34),
  Book('Josua', 24),
  Book('Richter', 21),
  Book('Rut', 4),
  Book('1. Samuel', 31),
  Book('2. Samuel', 24),
  Book('1. Könige', 22),
  Book('2. Könige', 25),
  Book('1. Chronik', 29),
  Book('2. Chronik', 36),
  Book('Esra', 10),
  Book('Nehemia', 13),
  Book('Ester', 10),
  Book('Hiob', 42),
  Book('Psalmen', 150),
  Book('Sprüche', 31),
  Book('Prediger', 12),
  Book('Hoheslied', 8),
  Book('Jesaja', 66),
  Book('Jeremia', 52),
  Book('Klagelieder', 5),
  Book('Hesekiel', 48),
  Book('Daniel', 12),
  Book('Hosea', 14),
  Book('Joel', 3),
  Book('Amos', 9),
  Book('Obadja', 1),
  Book('Jona', 4),
  Book('Micha', 7),
  Book('Nahum', 3),
  Book('Habakuk', 3),
  Book('Zefanja', 3),
  Book('Haggai', 2),
  Book('Sacharja', 14),
  Book('Maleachi', 4),
  Book('Matthäus', 28),
  Book('Markus', 16),
  Book('Lukas', 24),
  Book('Johannes', 21),
  Book('Apostelgeschichte', 28),
  Book('Römer', 16),
  Book('1. Korinther', 16),
  Book('2. Korinther', 13),
  Book('Galater', 6),
  Book('Epheser', 6),
  Book('Philipper', 4),
  Book('Kolosser', 4),
  Book('1. Thessalonicher', 5),
  Book('2. Thessalonicher', 3),
  Book('1. Timotheus', 6),
  Book('2. Timotheus', 4),
  Book('Titus', 3),
  Book('Philemon', 1),
  Book('Hebräer', 13),
  Book('Jakobus', 5),
  Book('1. Petrus', 5),
  Book('2. Petrus', 3),
  Book('1. Johannes', 5),
  Book('2. Johannes', 1),
  Book('3. Johannes', 1),
  Book('Judas', 1),
  Book('Offenbarung', 22),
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

  /// «1. Mose 18:1-18:15; 21:1-21:7». Ohne Namen gilt das Buch davor.
  static List<Passage> parse(String text) {
    var book = -1;
    return [
      for (final part in text.split('; '))
        () {
          final m = _form.firstMatch(part)!;
          if (m[1] != null) book = books.indexWhere((b) => b.name == m[1]);
          int n(int i) => int.parse(m[i]!);
          return Passage(book, (n(2), n(3)), (n(4), n(5)));
        }(),
    ];
  }
}
