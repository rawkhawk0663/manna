import 'package:flutter/material.dart';

import 'bible.dart';
import 'l10n.dart';
import 'lock.dart';
import 'story.dart';
import 'theme.dart';

/// Ein Lesezeichen. Es gilt für die Stelle, egal in welcher Übersetzung;
/// [translation] sagt nur, worin man sie gelesen hat. Kapitel und Vers sind
/// die gemeinsame Zählung (`Verse.from`).
class Mark {
  const Mark(this.translation, this.book, this.chapter, this.verse);
  final Translation translation;
  final int book;
  final int chapter;
  final int verse;

  factory Mark.of(Story story, Verse v) =>
      Mark(Translation.of(story.id), v.book, v.from ~/ 1000, v.from % 1000);

  /// Gespeichert als «l12/43:3:16».
  static Mark? parse(String s) {
    final m = RegExp(r'^(\w+)/(\d+):(\d+):(\d+)$').firstMatch(s);
    if (m == null) return null;
    return Mark(Translation.of(s), int.parse(m[2]!) - 1, int.parse(m[3]!), int.parse(m[4]!));
  }

  @override
  String toString() => '${bookId(translation, book)}:$chapter:$verse';

  bool marks(Verse v) {
    final at = chapter * 1000 + verse;
    return v.book == book && at >= v.from && at <= v.to;
  }
}

extension Marks on LockInfo {
  List<Mark> get bookmarks => [for (final m in marks) ?Mark.parse(m)];
  bool isMarked(Verse v) => bookmarks.any((m) => m.marks(v));
}

extension MarkActions on Lock {
  /// Setzt ein Lesezeichen oder nimmt es wieder weg.
  Future<void> toggleMark(Story story, Verse v) {
    final others = value.bookmarks.where((m) => !m.marks(v)).toList();
    return saveMarks([if (!value.isMarked(v)) Mark.of(story, v), ...others].map((m) => '$m').toList());
  }
}

/// Alle Lesezeichen, neueste zuerst.
class MarksPage extends StatefulWidget {
  const MarksPage({super.key, required this.lock, required this.onOpen});
  final Lock lock;
  final void Function(String id, {int? chapter, int? verse}) onOpen;

  @override
  State<MarksPage> createState() => _MarksPageState();
}

class _MarksPageState extends State<MarksPage> {
  final _books = <String, Future<Story>>{};

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(tr('Lesezeichen', 'Bookmarks'))),
        body: ValueListenableBuilder(
          valueListenable: widget.lock,
          builder: (context, info, _) {
            final marks = info.bookmarks;
            if (marks.isEmpty) {
              return Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  tr(
                    'Noch keine Lesezeichen. Tippe beim Lesen oben auf das Bändchen. Im ganzen Kapitel tippst du auf den Vers.',
                    'No bookmarks yet. Tap the ribbon at the top while reading. In the whole-chapter view, tap the verse.',
                  ),
                  style: sans(18, color: context.muted),
                ),
              );
            }
            return ListView.separated(
              padding: EdgeInsets.only(bottom: 24 + MediaQuery.viewPaddingOf(context).bottom),
              itemCount: marks.length,
              separatorBuilder: (_, _) => const Divider(indent: 24, endIndent: 24),
              itemBuilder: (context, i) => _tile(context, marks[i]),
            );
          },
        ),
      );

  Widget _tile(BuildContext context, Mark m) {
    // Lesezeichen aus der anderen Sprache erscheinen in der üblichen Übersetzung.
    final t = m.translation.matching;
    final id = bookId(t, m.book);
    return FutureBuilder(
      key: ValueKey('$m'),
      future: _books[id] ??= Story.load(id),
      builder: (context, snap) {
        final story = snap.data;
        final verse = story?.verses.where(m.marks).lastOrNull; // Psalmen: nach der Überschrift
        final where = verse == null ? place(m.book, m.chapter, m.verse) : story!.reference(verse);
        return ListTile(
          contentPadding: const EdgeInsets.fromLTRB(24, 8, 12, 8),
          title: Text(verse?.text ?? (story == null ? '' : tr('Diesen Vers gibt es hier nicht.', 'This translation does not have this verse.')), maxLines: 3, overflow: TextOverflow.ellipsis, style: serif(18, color: context.ink, height: 1.4)),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '$where, ${t.label}',
              style: sans(15, color: context.muted),
            ),
          ),
          trailing: IconButton(
            tooltip: tr('Lesezeichen entfernen', 'Remove bookmark'),
            icon: const Icon(Icons.bookmark, color: MannaColors.ribbon),
            onPressed: () => _remove(context, m, where),
          ),
          onTap: () => widget.onOpen(id, chapter: verse?.chapter ?? m.chapter, verse: verse == null ? m.verse : int.parse(verse.number.split('–').first)),
        );
      },
    );
  }

  void _remove(BuildContext context, Mark m, String where) {
    final before = widget.lock.value.marks;
    widget.lock.saveMarks([for (final x in before) if (x != '$m') x]);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('$where ${tr('entfernt', 'removed')}'),
        action: SnackBarAction(label: tr('Rückgängig', 'Undo'), onPressed: () => widget.lock.saveMarks(before)),
      ));
  }
}
