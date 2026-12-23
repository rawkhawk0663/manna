import 'package:flutter/material.dart';

import 'bible.dart';
import 'lock.dart';
import 'marks.dart';
import 'search_page.dart';
import 'story.dart';
import 'theme.dart';
import 'widgets.dart';

/// Die ganze Bibel. Ein Buch klappt seine Kapitel auf.
class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key, required this.lock, required this.current, required this.verse, required this.onOpen, required this.onLook});
  final Lock lock;
  final Story current;
  final Verse verse;

  /// Ohne Kapitel geht es dort weiter, wo man aufgehört hat.
  final void Function(String id, {int? chapter}) onOpen;

  /// Aus Suche und Lesezeichen: Nach dem Lesen kommt man dorthin zurück.
  final void Function(String id, {int? chapter, int? verse}) onLook;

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
      appBar: AppBar(title: const Text('Bibel')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(24, 8, 24, 24 + MediaQuery.viewPaddingOf(context).bottom),
        children: [
          Material(
            color: context.mist,
            borderRadius: BorderRadius.circular(12),
            child: ListTile(
              leading: Icon(Icons.search, color: context.ink),
              title: Text('Wort oder Stelle suchen', style: sans(17, color: context.ink)),
              onTap: () => _push(SearchPage(translation: _translation, onOpen: widget.onLook)),
            ),
          ),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            minTileHeight: 60,
            leading: const Icon(Icons.bookmark, color: MannaColors.ribbon),
            title: Text('Lesezeichen', style: sans(17, color: context.ink)),
            trailing: ValueListenableBuilder(
              valueListenable: widget.lock,
              builder: (context, info, _) => Text('${info.bookmarks.length}', style: sans(17, strong: true, color: context.ink)),
            ),
            onTap: () => _push(MarksPage(lock: widget.lock, onOpen: widget.onLook)),
          ),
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

  void _push(Widget page) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));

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
