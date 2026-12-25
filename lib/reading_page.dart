import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'bible.dart';
import 'intro_page.dart';
import 'l10n.dart';
import 'lock.dart';
import 'look_sheet.dart';
import 'marks.dart';
import 'scenes.dart';
import 'stories.dart';
import 'story.dart';
import 'theme.dart';
import 'widgets.dart';

/// Lesen: ein Vers pro Bildschirm oder ein ganzes Kapitel. Misst die Lesezeit.
class ReadingPage extends StatefulWidget {
  const ReadingPage({super.key, required this.lock, required this.story, required this.next, required this.onStory});
  final Lock lock;
  final Story story;

  /// Das Buch oder die Geschichte nach dieser, falls es das gibt.
  final (String, VoidCallback)? Function(Story story) next;

  /// Man liest in einer anderen Übersetzung weiter.
  final ValueChanged<Story> onStory;

  @override
  State<ReadingPage> createState() => _ReadingPageState();
}

class _ReadingPageState extends State<ReadingPage> {
  late Story _story = widget.story;
  late int _at = widget.lock.value.position.clamp(0, _story.verses.length - 1);
  late final AppLifecycleListener _life;
  late final Timer _timer;
  final _clock = ReadingClock();
  final _waiting = ValueNotifier(false);
  bool _visible = true;
  Translation? _wanted;

  @override
  void initState() {
    super.initState();
    _clock.show(_story.verses[_at].text);
    _life = AppLifecycleListener(onStateChange: (s) => _visible = s == AppLifecycleState.resumed);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _second());
  }

  void _second() {
    if (!_visible || !mounted || ModalRoute.of(context)?.isCurrent == false) return;
    if (_clock.tick()) widget.lock.read(1);
    _waiting.value = _clock.waiting;
  }

  /// Neuer Text ist zu sehen, die Uhr läuft weiter.
  void _shown(int words) {
    _clock.showWords(words);
    _waiting.value = false;
  }

  void _reached(int verse) {
    if (verse == _at) return;
    setState(() => _at = verse);
    widget.lock.savePosition(verse);
  }

  /// Dieselbe Stelle in einer anderen Übersetzung.
  Future<void> _translate(Translation t) async {
    _wanted = t;
    final book = bookOf(_story.id);
    final story = await Story.load(book >= 0 ? bookId(t, book) : storyId(t, slugOf(_story.id)));
    // Inzwischen eine andere gewählt oder geschlossen
    if (!mounted || _wanted != t || story.id == _story.id) return;
    final at = _at == 0 ? 0 : story.find(_story.verses[_at]);
    await widget.lock.openStory(story.id, verse: at);
    if (!mounted || _wanted != t) return;
    setState(() {
      _story = story;
      _at = at;
    });
    _shown(words(story.verses[at].text));
    widget.onStory(story);
  }

  bool get _inNew {
    final book = bookOf(_story.id);
    return book >= 0 ? book >= firstNew : storyDef(slugOf(_story.id)).inNew;
  }

  void _partRead(int part) {
    final slug = slugOf(_story.id);
    if (!_story.chapters && !widget.lock.value.hasRead(slug, part)) widget.lock.partRead(slug, part);
  }

  @override
  void dispose() {
    _timer.cancel();
    _life.dispose();
    _waiting.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: widget.lock,
        builder: (context, info, _) {
          final color = info.wholeChapter ? context.ink : Colors.white;
          final light = !info.wholeChapter || Theme.of(context).brightness == Brightness.dark;
          final top = MediaQuery.viewPaddingOf(context).top + 4;
          final next = widget.next(_story);
          final footer = info.free && info.enabled ? _done(info) : _hint();
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: light ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
            child: Scaffold(
              backgroundColor: info.wholeChapter ? null : Color(sceneOf(_story).sky),
              body: Stack(
                children: [
                  Positioned.fill(
                    child: info.wholeChapter
                        ? ChapterView(
                            key: ValueKey(_story.id),
                            story: _story,
                            start: _at,
                            size: info.textSize,
                            isMarked: info.isMarked,
                            onVerse: _verseMenu,
                            next: next?.$1,
                            onNext: next?.$2,
                            onReached: _reached,
                            onShown: _shown,
                            onPart: _partRead,
                            footer: footer,
                          )
                        : VerseView(
                            key: ValueKey(_story.id),
                            onNotes: (v) => _verseMenu(v, mark: false),
                            story: _story,
                            start: _at,
                            size: info.textSize,
                            still: isStill(context, info),
                            next: next?.$1,
                            onNext: next?.$2,
                            onReached: _reached,
                            onShown: _shown,
                            onPart: _partRead,
                            footer: footer,
                          ),
                  ),
                  Ribbon(progress: info.progress),
                  Positioned(
                    left: 4,
                    top: top,
                    child: IconButton(
                      icon: Icon(Icons.close, color: color),
                      tooltip: tr('Schliessen', 'Close'),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                  if (!info.wholeChapter)
                    Positioned(
                      right: 100,
                      top: top,
                      child: _markButton(info, _story.verses[_at], color),
                    ),
                  Positioned(
                    right: 52,
                    top: top,
                    child: IconButton(
                      icon: Icon(Icons.text_fields, color: color),
                      tooltip: tr('Darstellung', 'Display'),
                      onPressed: () => showLookSheet(context, widget.lock, withNewOnly: _inNew, onTranslation: _translate),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );

  Widget _markButton(LockInfo info, Verse v, Color color) {
    final on = info.isMarked(v);
    return IconButton(
      icon: Icon(on ? Icons.bookmark : Icons.bookmark_border, color: color),
      tooltip: on ? tr('Lesezeichen entfernen', 'Remove bookmark') : tr('Lesezeichen setzen', 'Add bookmark'),
      onPressed: () => widget.lock.toggleMark(_story, v),
    );
  }

  /// Im ganzen Kapitel: Vers angetippt. Sonst über den Knopf «Fussnoten».
  void _verseMenu(Verse v, {bool mark = true}) => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .8),
        builder: (sheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(_story.reference(v), style: serif(22, color: context.ink)),
                const SizedBox(height: 12),
                if (v.notes.isNotEmpty)
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final n in v.notes)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 14),
                              child: Text.rich(TextSpan(children: markedSpans(n)), style: serif(18, color: context.ink, height: 1.5)),
                            ),
                        ],
                      ),
                    ),
                  ),
                if (mark) FilledButton.icon(
                  icon: const Icon(Icons.bookmark),
                  label: Text(widget.lock.value.isMarked(v) ? tr('Lesezeichen entfernen', 'Remove bookmark') : tr('Lesezeichen setzen', 'Add bookmark')),
                  onPressed: () {
                    widget.lock.toggleMark(_story, v);
                    Navigator.pop(sheet);
                  },
                ),
              ],
            ),
          ),
        ),
      );

  Widget _done(LockInfo info) => FilledButton(
        style: info.wholeChapter ? null : onNight,
        onPressed: () {
          final app = info.blockedApp;
          Navigator.pop(context);
          if (app != null) widget.lock.openBlocked();
        },
        child: Text(info.blockedApp == null ? tr('Fertig für jetzt', 'Done for now') : openLabel(info.blockedApp!)),
      );

  Widget _hint() => ValueListenableBuilder(
        valueListenable: _waiting,
        builder: (context, waiting, _) => waiting
            ? DecoratedBox(
                decoration: BoxDecoration(color: MannaColors.ink, borderRadius: BorderRadius.circular(10)),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Text(tr('Die Zeit läuft weiter, sobald du wischst', 'Swipe to keep the time running'), style: sans(15, color: Colors.white)),
                ),
              )
            : const SizedBox.shrink(),
      );
}

void openIntro(BuildContext context, Story story) =>
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => IntroPage.book(story.id)));

/// Weisser Knopf auf dem Himmel.
final onNight = FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: MannaColors.ink);

/// Ein Vers pro Bildschirm, nach oben wischen für den nächsten.
class VerseView extends StatefulWidget {
  const VerseView({
    super.key,
    required this.onNotes,
    required this.story,
    required this.start,
    required this.size,
    required this.still,
    required this.next,
    required this.onNext,
    required this.onReached,
    required this.onShown,
    required this.onPart,
    required this.footer,
  });
  final ValueChanged<Verse> onNotes;
  final Story story;
  final int start;
  final int size;
  final bool still;
  final String? next;
  final VoidCallback? onNext;
  final ValueChanged<int> onReached;
  final ValueChanged<int> onShown;

  /// Ein Teil ist zu Ende gelesen.
  final ValueChanged<int> onPart;
  final Widget footer;

  @override
  State<VerseView> createState() => _VerseViewState();
}

class _VerseViewState extends State<VerseView> {
  late final _pages = PageController(initialPage: widget.start);

  List<Verse> get _verses => widget.story.verses;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  late int _page = widget.start;

  void _turned(int page) {
    final before = _page;
    _page = page;
    if (page == before + 1 && (page == _verses.length || _verses[page].first)) widget.onPart(_verses[before].part);
    if (page < _verses.length) widget.onReached(page);
    widget.onShown(page < _verses.length ? words(_verses[page].text) : 0);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) {
          final scene = (box.maxHeight * .24).clamp(120.0, 220.0);
          return Stack(
            children: [
              Positioned(left: 0, right: 0, bottom: 0, height: scene, child: SceneView(sceneOf(widget.story), still: widget.still)),
              Positioned.fill(
                bottom: scene,
                child: PageView.builder(
                  controller: _pages,
                  scrollDirection: Axis.vertical,
                  itemCount: _verses.length + 1,
                  onPageChanged: _turned,
                  itemBuilder: (context, i) => i < _verses.length ? _verse(_verses[i]) : _end(),
                ),
              ),
              Positioned(left: 24, right: 60, bottom: MediaQuery.viewPaddingOf(context).bottom + 20, child: widget.footer),
            ],
          );
        },
      );

  Widget _verse(Verse v) {
    const soft = Color(0xE6FFFFFF);
    final heading = v.first ? widget.story.heading(v) : '';
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 56, 64, 16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (heading.isNotEmpty) ...[
              Text(heading, style: sans(16, color: soft)),
              const SizedBox(height: 16),
            ],
            Flexible(child: FittedVerse(v.marked, largest: const [25.0, 30.0, 36.0, 43.0][widget.size])),
            const SizedBox(height: 16),
            Text(widget.story.reference(v), style: sans(15, color: soft)),
            if (v.notes.isNotEmpty)
              _link(v.notes.length == 1 ? tr('Fussnote', 'Footnote') : '${v.notes.length} ${tr('Fussnoten', 'footnotes')}', () => widget.onNotes(v)),
            if (v == _verses.first && widget.story.intro.isNotEmpty) _link(tr('Einleitung', 'Introduction'), () => openIntro(context, widget.story)),
          ],
        ),
      ),
    );
  }

  Widget _link(String label, VoidCallback onTap) => TextButton(
        style: TextButton.styleFrom(padding: EdgeInsets.zero, foregroundColor: Colors.white),
        onPressed: onTap,
        child: Text(label, style: sans(15).copyWith(decoration: TextDecoration.underline, decorationColor: Colors.white)),
      );

  Widget _end() => Padding(
        padding: const EdgeInsets.fromLTRB(24, 56, 64, 16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${tr('Ganz gelesen', 'All read')}: ${widget.story.title}', style: serif(28, color: Colors.white)),
            const SizedBox(height: 20),
            if (widget.next != null) ...[
              FilledButton(style: onNight, onPressed: widget.onNext, child: Text('${tr('Weiter mit', 'Continue with')} ${widget.next}')),
              const SizedBox(height: 8),
              TextButton(
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                onPressed: () => _pages.jumpToPage(0),
                child: Text(tr('Von vorne lesen', 'Start again')),
              ),
            ] else
              FilledButton(style: onNight, onPressed: () => _pages.jumpToPage(0), child: Text(tr('Von vorne lesen', 'Start again'))),
          ],
        ),
      );
}

/// Ein ganzes Kapitel (bei Geschichten ein Teil) am Stück.
class ChapterView extends StatefulWidget {
  const ChapterView({
    super.key,
    required this.story,
    required this.start,
    required this.size,
    required this.isMarked,
    required this.onVerse,
    required this.next,
    required this.onNext,
    required this.onReached,
    required this.onShown,
    required this.onPart,
    required this.footer,
  });
  final Story story;
  final int start;
  final int size;
  final bool Function(Verse) isMarked;
  final ValueChanged<Verse> onVerse;
  final String? next;
  final VoidCallback? onNext;
  final ValueChanged<int> onReached;
  final ValueChanged<int> onShown;

  /// Ein Teil ist zu Ende gelesen.
  final ValueChanged<int> onPart;
  final Widget footer;

  @override
  State<ChapterView> createState() => _ChapterViewState();
}

class _ChapterViewState extends State<ChapterView> {
  final _scroll = ScrollController();
  final _box = GlobalKey();
  late int _first;
  late List<Verse> _chapter;
  late List<GlobalKey> _keys;
  late int _words;
  double _countedAt = 0;
  Timer? _atEnd;

  @override
  void initState() {
    super.initState();
    _load(widget.start);
  }

  void _load(int verse) {
    final all = widget.story.verses;
    final group = widget.story.group(all[verse]);
    _first = all.indexWhere((v) => widget.story.group(v) == group);
    _chapter = all.skip(_first).takeWhile((v) => widget.story.group(v) == group).toList();
    _keys = [for (final _ in _chapter) GlobalKey()];
    _words = _chapter.fold(0, (n, v) => n + words(v.text));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final at = _keys[verse - _first].currentContext;
      if (verse > _first && at != null) {
        Scrollable.ensureVisible(at);
      } else {
        _scroll.jumpTo(0);
      }
      _count();
    });
  }

  void _open(int verse) {
    setState(() => _load(verse));
    widget.onReached(verse);
  }

  /// Die Uhr bekommt so viel Zeit, wie Text auf dem Bildschirm steht.
  void _count() {
    final p = _scroll.position;
    _countedAt = p.pixels;
    // Unten angekommen und kurz geblieben: Der Teil gilt als gelesen.
    _atEnd?.cancel();
    if (p.pixels >= p.maxScrollExtent - 8) _atEnd = Timer(const Duration(seconds: 8), () => widget.onPart(_chapter.last.part));
    final share = p.viewportDimension / (p.maxScrollExtent + p.viewportDimension);
    widget.onShown((_words * share).ceil());
  }

  bool _scrolled(ScrollNotification n) {
    if (n is ScrollUpdateNotification && (_scroll.offset - _countedAt).abs() > 120) _count();
    if (n is ScrollEndNotification) {
      _count();
      _savePlace();
    }
    return false;
  }

  /// Merkt sich den obersten Vers, der noch ganz zu sehen ist.
  void _savePlace() {
    final view = _box.currentContext?.findRenderObject() as RenderBox?;
    if (view == null) return;
    for (final (i, k) in _keys.indexed) {
      final r = k.currentContext?.findRenderObject() as RenderBox?;
      if (r != null && r.localToGlobal(Offset.zero, ancestor: view).dy >= -4) return widget.onReached(_first + i);
    }
    widget.onReached(_first + _keys.length - 1);
  }

  @override
  void dispose() {
    _atEnd?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  /// Geht ein Vers nach einem Zwischentitel weiter, steht die Nummer nur einmal.
  String _number(int i) {
    final v = _chapter[i];
    if (v.page != v.chapter && widget.story.chapters) return '(${v.chapter},${v.number})  ';
    final same = i > 0 && _chapter[i - 1].number == v.number && _chapter[i - 1].chapter == v.chapter && _chapter[i - 1].book == v.book;
    return same ? '' : '${v.number}  ';
  }

  @override
  Widget build(BuildContext context) {
    final story = widget.story;
    final size = const [17.0, 20.0, 24.0, 29.0][widget.size];
    final after = _first + _chapter.length;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(top: 56),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: NotificationListener<ScrollNotification>(
                key: _box,
                onNotification: _scrolled,
                child: SingleChildScrollView(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(24, 8, 60, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(story.groupTitle(_chapter.first), style: serif(30, color: context.ink)),
                      if (_first == 0 && story.intro.isNotEmpty)
                        TextButton(
                          style: TextButton.styleFrom(padding: EdgeInsets.zero),
                          onPressed: () => openIntro(context, story),
                          child: Text(tr('Einleitung', 'Introduction')),
                        ),
                      const SizedBox(height: 16),
                      for (final (i, v) in _chapter.indexed) ...[
                        if (story.chapters && v.first && story.parts[v.part].isNotEmpty) ...[
                          for (final (n, o) in story.overOf(v).indexed)
                            Padding(
                              padding: EdgeInsets.only(top: i == 0 && n == 0 ? 0 : 20),
                              child: Text(o, style: serif(size * 1.15, color: context.ink)),
                            ),
                          Padding(
                            padding: EdgeInsets.only(top: story.overOf(v).isNotEmpty ? 6 : i == 0 ? 0 : 20, bottom: 8),
                            child: Text(story.parts[v.part], style: sans(size * .9, strong: true, color: context.muted)),
                          ),
                        ],
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => widget.onVerse(v),
                          child: Text.rich(
                          key: _keys[i],
                          TextSpan(
                            children: [
                              if (widget.isMarked(v))
                                WidgetSpan(
                                  alignment: PlaceholderAlignment.middle,
                                  child: Icon(Icons.bookmark, size: size, color: MannaColors.ribbon, semanticLabel: tr('Lesezeichen', 'Bookmark')),
                                ),
                              TextSpan(text: _number(i), style: sans(size * .68, strong: true, color: context.muted)),
                              ...markedSpans(v.marked, star: context.petrol),
                            ],
                          ),
                          style: serif(size, color: context.ink, height: 1.55),
                          ),
                        ),
                        SizedBox(height: size * .3),
                      ],
                      const SizedBox(height: 24),
                      if (after < story.verses.length)
                        FilledButton(
                          onPressed: () {
                            widget.onPart(_chapter.last.part);
                            _open(after);
                          },
                          child: Text('${tr('Weiter', 'Next')}: ${story.groupTitle(story.verses[after])}'),
                        )
                      else if (widget.next != null)
                        FilledButton(
                          onPressed: () {
                            widget.onPart(_chapter.last.part);
                            widget.onNext!();
                          },
                          child: Text('${tr('Weiter mit', 'Continue with')} ${widget.next}'),
                        )
                      else
                        Text('${tr('Ganz gelesen', 'All read')}: ${story.title}', style: serif(22, color: context.ink)),
                      if (_first > 0)
                        TextButton(
                          onPressed: () {
                            final before = story.group(story.verses[_first - 1]);
                            _open(story.verses.indexWhere((v) => story.group(v) == before));
                          },
                          child: Text('${tr('Zurück', 'Back')}: ${story.groupTitle(story.verses[_first - 1])}'),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(padding: const EdgeInsets.fromLTRB(24, 8, 60, 12), child: widget.footer),
          ],
        ),
      ),
    );
  }
}

/// Schreibt den Vers so gross, wie er in den Platz passt, höchstens [largest].
class FittedVerse extends StatelessWidget {
  const FittedVerse(this.marked, {super.key, required this.largest});
  final String marked;
  final double largest;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) {
          final scaler = MediaQuery.textScalerOf(context);
          // Genau so messen, wie Text unten zeichnet (samt geerbtem Stil).
          final base = DefaultTextStyle.of(context).style;
          final spans = markedSpans(marked);
          var size = largest;
          while (scaler.scale(size) > 13) {
            final p = TextPainter(
              text: TextSpan(children: spans, style: base.merge(serif(size, height: 1.42))),
              textDirection: TextDirection.ltr,
              textScaler: scaler,
            )..layout(maxWidth: box.maxWidth);
            final fits = p.height <= box.maxHeight;
            p.dispose();
            if (fits) break;
            size -= 1;
          }
          return SingleChildScrollView(
            physics: const NeverScrollableScrollPhysics(),
            child: Text.rich(TextSpan(children: spans), style: serif(size, color: Colors.white, height: 1.42)),
          );
        },
      );
}
