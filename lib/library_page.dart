import 'package:flutter/material.dart';

import 'story.dart';
import 'theme.dart';
import 'widgets.dart';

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

  static Translation of(String id) => values.firstWhere((t) => id.startsWith('${t.folder}/'), orElse: () => schlachter);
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

/// Was man lesen kann. Ein Buch klappt seine Kapitel auf.
class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key, required this.current, required this.verse, required this.onOpen});
  final Story current;
  final Verse verse;

  /// Ohne Kapitel geht es dort weiter, wo man aufgehört hat.
  final void Function(String id, {int? chapter}) onOpen;

  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  late Translation _translation = Translation.of(widget.current.id);
  late final int _here = bookOf(widget.current.id);
  late bool _new = _here < 0 || _here >= firstNew;

  @override
  Widget build(BuildContext context) {
    final showNew = _new || _translation.onlyNew;
    return Scaffold(
      appBar: AppBar(title: const Text('Text wählen')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(24, 8, 24, 24 + MediaQuery.viewPaddingOf(context).bottom),
        children: [
          Text('Geschichten', style: serif(24, color: context.ink)),
          ListTile(
            contentPadding: EdgeInsets.zero,
            minTileHeight: 60,
            title: Text('Josef', style: sans(18, strong: widget.current.id == josef)),
            onTap: () => widget.onOpen(josef),
          ),
          const SizedBox(height: 24),
          Text('Bibel', style: serif(24, color: context.ink)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final t in Translation.values)
                Choice(label: t.label, on: t == _translation, onTap: () => setState(() => _translation = t)),
            ],
          ),
          const SizedBox(height: 4),
          Text(_translation.note, style: sans(15, color: context.muted)),
          if (!_translation.onlyNew) ...[
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                Choice(label: 'Altes Testament', on: !showNew, onTap: () => setState(() => _new = false)),
                Choice(label: 'Neues Testament', on: showNew, onTap: () => setState(() => _new = true)),
              ],
            ),
          ],
          const SizedBox(height: 8),
          for (var i = showNew ? firstNew : 0; i < (showNew ? books.length : firstNew); i++) ...[
            _book(context, i),
            const Divider(),
          ],
        ],
      ),
    );
  }

  Widget _book(BuildContext context, int i) {
    final b = books[i];
    final id = bookId(_translation, i);
    return ExpansionTile(
      key: PageStorageKey(b.name),
      tilePadding: EdgeInsets.zero,
      minTileHeight: 60,
      shape: const Border(),
      collapsedShape: const Border(),
      initiallyExpanded: i == _here,
      title: Text(b.name, style: sans(18, strong: i == _here)),
      childrenPadding: const EdgeInsets.only(bottom: 16),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      expandedAlignment: Alignment.centerLeft,
      children: [
        TextButton(
          style: TextButton.styleFrom(padding: EdgeInsets.zero),
          onPressed: () => widget.onOpen(id),
          child: const Text('Beim letzten Vers weiterlesen'),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var c = 1; c <= b.chapters; c++)
              _chapter(context, b, c, i == _here && widget.verse.chapter == c, () => widget.onOpen(id, chapter: c)),
          ],
        ),
      ],
    );
  }

  Widget _chapter(BuildContext context, Book b, int c, bool here, VoidCallback open) => Semantics(
        label: '${b.name}, Kapitel $c',
        button: true,
        excludeSemantics: true,
        onTap: open,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: open,
          child: Ink(
            width: 48,
            height: 48,
            decoration: BoxDecoration(color: here ? context.petrol : context.mist, borderRadius: BorderRadius.circular(10)),
            child: Center(child: Text('$c', style: sans(17, color: here ? context.onPetrol : context.ink))),
          ),
        ),
      );
}
