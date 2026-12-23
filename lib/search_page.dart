import 'dart:async';

import 'package:flutter/material.dart';

import 'bible.dart';
import 'search.dart';
import 'theme.dart';
import 'widgets.dart';

/// Suche nach Wörtern oder Stellen in einer Übersetzung.
class SearchPage extends StatefulWidget {
  const SearchPage({super.key, required this.translation, required this.onOpen});
  final Translation translation;
  final void Function(String id, {int? chapter, int? verse}) onOpen;

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  late Translation _translation = widget.translation;
  final _text = TextEditingController();
  Timer? _wait;
  Index? _index;
  String _query = '';

  /// Wonach wirklich gesucht wurde, bei ähnlichen Wörtern gekürzt.
  String _used = '';
  List<Entry> _found = const [];
  ({int book, int chapter, int? verse})? _place;

  @override
  void initState() {
    super.initState();
    _choose(_translation);
  }

  Future<void> _choose(Translation t) async {
    _translation = t;
    _index = null;
    final index = await Index.load(t);
    if (!mounted || _translation != t) return;
    _index = index;
    _search();
  }

  void _typed(String _) {
    _wait?.cancel();
    _wait = Timer(const Duration(milliseconds: 250), _search);
  }

  void _search() => setState(() {
        _query = _text.text.trim();
        final p = parseReference(_query);
        _place = p != null && _translation.onlyNew && p.book < firstNew ? null : p;
        _used = _query;
        _found = _index?.find(_query) ?? const [];
        if (_found.isEmpty && _index != null) {
          _used = loosen(_query);
          _found = _index!.find(_used);
        }
      });

  @override
  void dispose() {
    _wait?.cancel();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Suche')),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 12),
              child: TextField(
                controller: _text,
                autofocus: true,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Wort oder Stelle, z. B. Johannes 3,16',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: IconButton(
                    tooltip: 'Leeren',
                    icon: const Icon(Icons.close),
                    onPressed: () {
                      _text.clear();
                      _search();
                    },
                  ),
                ),
                onChanged: _typed,
                onSubmitted: (_) => _search(),
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                spacing: 8,
                children: [
                  for (final t in Translation.values)
                    Choice(
                      label: t.label,
                      on: t == _translation,
                      onTap: () => setState(() {
                        _choose(t);
                      }),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Expanded(child: _results(context)),
          ],
        ),
      );

  Widget _results(BuildContext context) {
    final place = _place;
    final String? message = _query.length < 2
        ? ''
        : _index == null
            ? 'Der Text wird geladen …'
            : place != null
                ? null
                : _found.isEmpty
                    ? 'Nichts gefunden. Versuche ein anderes Wort oder eine andere Übersetzung.'
                    : _found.length == 1
                        ? '1 Vers'
                        : '${_found.length} Verse';
    return ListView.builder(
      padding: EdgeInsets.only(bottom: 24 + MediaQuery.viewPaddingOf(context).bottom),
      itemCount: _found.length + 1,
      itemBuilder: (context, i) {
        if (i > 0) return _result(context, _found[i - 1]);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (place != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
                child: FilledButton(
                  onPressed: () => widget.onOpen(bookId(_translation, place.book), chapter: place.chapter, verse: place.verse),
                  child: Text(
                    '${books[place.book].name == 'Psalmen' ? 'Psalm' : books[place.book].name} '
                    '${place.chapter}${place.verse == null ? '' : ',${place.verse}'} öffnen',
                  ),
                ),
              ),
            if (message != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 4),
                child: Text(message, style: sans(15, color: context.muted)),
              ),
          ],
        );
      },
    );
  }

  Widget _result(BuildContext context, Entry e) {
    final spans = <TextSpan>[];
    var from = 0;
    for (final (a, b) in hits(e.text, _used)) {
      spans
        ..add(TextSpan(text: e.text.substring(from, a)))
        ..add(TextSpan(text: e.text.substring(a, b), style: TextStyle(backgroundColor: context.petrol.withValues(alpha: .18))));
      from = b;
    }
    spans.add(TextSpan(text: e.text.substring(from)));
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
      title: Text.rich(TextSpan(children: spans), style: serif(18, color: context.ink, height: 1.4)),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(e.reference, style: sans(15, color: context.muted)),
      ),
      onTap: () => widget.onOpen(bookId(_translation, e.book), chapter: e.chapter, verse: e.verse),
    );
  }
}
