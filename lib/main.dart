import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'bible.dart';
import 'home_page.dart';
import 'l10n.dart';
import 'library_page.dart';
import 'lock.dart';
import 'lock_page.dart';
import 'reading_page.dart';
import 'stories.dart';
import 'stories_page.dart';
import 'story.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    for (final f in ['Literata', 'HankenGrotesk']) {
      yield LicenseEntryWithLineBreaks([f], await rootBundle.loadString('assets/fonts/$f-OFL.txt'));
    }
    yield LicenseEntryWithLineBreaks(['Volxbibel'], await rootBundle.loadString('assets/bibel/volx/LIZENZ.txt'));
  });
  final lock = Lock();
  await lock.refresh();
  final story = await inLanguage(lock, await Story.load(lock.value.story));
  runApp(MannaApp(lock: lock, story: story));
}

/// Derselbe Text an derselben Stelle, wenn nötig in der Sprache der Oberfläche.
Future<Story> inLanguage(Lock lock, Story story) async {
  final now = Translation.of(story.id), t = now.matching;
  if (t == now) return story;
  final at = lock.value.position;
  final book = bookOf(story.id);
  final other = await Story.load(book >= 0 ? bookId(t, book) : storyId(t, slugOf(story.id)));
  // Am Anfang bleibt es beim Anfang, auch wenn einmal ein Vers fehlt.
  await lock.openStory(other.id, verse: at == 0 ? 0 : other.find(story.verses[at.clamp(0, story.verses.length - 1)]));
  return other;
}

class MannaApp extends StatefulWidget {
  const MannaApp({super.key, required this.lock, required this.story});
  final Lock lock;
  final Story story;

  @override
  State<MannaApp> createState() => _MannaAppState();
}

class _MannaAppState extends State<MannaApp> {
  late int _theme = widget.lock.value.theme;
  bool _english = english;

  @override
  void initState() {
    super.initState();
    widget.lock.addListener(_changed);
  }

  void _changed() {
    if (widget.lock.value.theme == _theme && english == _english) return;
    setState(() {
      _theme = widget.lock.value.theme;
      _english = english;
    });
  }

  @override
  void dispose() {
    widget.lock.removeListener(_changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Manna',
        debugShowCheckedModeBanner: false,
        locale: _english ? const Locale('en', 'GB') : const Locale('de', 'CH'),
        supportedLocales: const [Locale('de', 'CH'), Locale('en', 'GB')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: mannaTheme(),
        darkTheme: mannaTheme(dark: true),
        themeMode: switch (_theme) { 1 => ThemeMode.light, 2 => ThemeMode.dark, _ => ThemeMode.system },
        home: Shell(lock: widget.lock, story: widget.story),
      );
}

class Shell extends StatefulWidget {
  const Shell({super.key, required this.lock, required this.story});
  final Lock lock;
  final Story story;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  static const _reading = 'lesen';
  int _tab = 0;
  String? _lastBlocked;
  late Story _story = widget.story;
  // Freigaben und Zeiten können sich ändern, während Manna im Hintergrund ist.
  late final _life = AppLifecycleListener(onResume: _resumed);

  @override
  void initState() {
    super.initState();
    _life;
    _lastBlocked = widget.lock.value.blockedApp;
    widget.lock.addListener(_blockedChanged);
  }

  Future<void> _resumed() async {
    await widget.lock.refresh();
    // Vielleicht hat das Handy jetzt eine andere Sprache. Wer gerade liest, bleibt beim Text.
    if (mounted && ModalRoute.of(context)?.isCurrent == true) await _matchLanguage();
  }

  Future<void> _matchLanguage() async {
    final story = await inLanguage(widget.lock, _story);
    if (mounted && story != _story) setState(() => _story = story);
  }

  /// Wollte man gerade eine gesperrte App öffnen, gehört der Sperrbildschirm nach vorne.
  void _blockedChanged() {
    final app = widget.lock.value.blockedApp;
    if (app != null && app != _lastBlocked) {
      Navigator.popUntil(context, (r) => r.isFirst || r.settings.name == _reading);
      if (_tab != 0) setState(() => _tab = 0);
    }
    _lastBlocked = app;
  }

  @override
  void dispose() {
    widget.lock.removeListener(_blockedChanged);
    _life.dispose();
    super.dispose();
  }

  void _read() {
    final t = Translation.of(_story.id);
    final book = bookOf(_story.id);
    final (String, VoidCallback)? next;
    if (book >= 0) {
      next = book + 1 < books.length ? (books[book + 1].name, () => _openBook(bookId(t, book + 1), chapter: 1)) : null;
    } else {
      final after = storyAfter(slugOf(_story.id), t);
      next = after == null ? null : (tr('«${after.title}»', '‘${after.title}’'), () => _openNext(storyId(t, after.slug)));
    }
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: _reading),
        builder: (_) => ReadingPage(lock: widget.lock, story: _story, next: next?.$1, onNext: next?.$2),
      ),
    );
  }

  Future<void> _openBook(String id, {int? chapter}) async {
    final story = await Story.load(id);
    int? verse;
    if (chapter != null) {
      verse = story.startOf(chapter);
    } else if (id != _story.id && bookOf(id) == bookOf(_story.id)) {
      // Andere Übersetzung desselben Buchs: an derselben Stelle weiter
      verse = story.find(_story.verses[widget.lock.value.position.clamp(0, _story.verses.length - 1)]);
    }
    await _open(story, verse);
  }

  /// Mit der Sprache wechselt auch der Text, die Stelle bleibt.
  Future<void> _language(int language) async {
    await widget.lock.look(language: language);
    await _matchLanguage();
  }

  /// Öffnet einen Vers aus Suche oder Lesezeichen. Schliessen führt dorthin zurück.
  Future<void> _look(String id, {int? chapter, int? verse}) async {
    final story = await Story.load(id);
    var at = story.startOf(chapter ?? 1);
    if (verse != null) {
      final i = story.verses.lastIndexWhere((v) => v.chapter == chapter && int.parse(v.number.split('–').first) <= verse);
      if (i >= 0) at = i;
    }
    await _open(story, at, stay: true);
  }

  Future<void> _openNext(String id) async {
    final story = await Story.load(id);
    await _open(story, await resume(widget.lock.value, story));
  }

  /// Ohne [verse] geht es dort weiter, wo man aufgehört hat.
  Future<void> _open(Story story, int? verse, {bool stay = false}) async {
    await widget.lock.openStory(story.id, verse: verse);
    if (!mounted) return;
    setState(() {
      _story = story;
      _tab = 0;
    });
    if (!stay) Navigator.popUntil(context, (r) => r.isFirst);
    _read();
  }

  void _details(StoryDef def) => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => StoryPage(lock: widget.lock, def: def, current: _story.id, onOpen: _open),
        ),
      );

  void _bible() {
    final at = widget.lock.value.position.clamp(0, _story.verses.length - 1);
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => LibraryPage(lock: widget.lock, current: _story, verse: _story.verses[at], onOpen: _openBook, onLook: _look),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: widget.lock,
        builder: (context, info, _) => PopScope(
          // Zurück führt zum Startbildschirm, nie zurück in die gesperrte App.
          canPop: false,
          onPopInvokedWithResult: (done, _) {
            if (done) return;
            if (_tab != 0) {
              setState(() => _tab = 0);
            } else {
              widget.lock.goHome();
            }
          },
          child: AnnotatedRegion<SystemUiOverlayStyle>(
            value: Theme.of(context).brightness == Brightness.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
            child: Scaffold(
              body: switch (_tab) {
                0 => HomePage(
                      lock: widget.lock,
                      info: info,
                      story: _story,
                      onRead: _read,
                      onBible: _bible,
                      onSetup: () => setState(() => _tab = 2),
                    ),
                1 => StoriesPage(info: info, current: _story.id, onOpen: _details),
                _ => LockPage(lock: widget.lock, info: info, onLanguage: _language),
              },
              bottomNavigationBar: NavigationBar(
                selectedIndex: _tab,
                onDestinationSelected: (i) => setState(() => _tab = i),
                destinations: [
                  NavigationDestination(icon: const Icon(Icons.auto_stories_outlined), label: tr('Lesen', 'Read')),
                  NavigationDestination(icon: const Icon(Icons.landscape_outlined), label: tr('Geschichten', 'Stories')),
                  NavigationDestination(icon: const Icon(Icons.settings_outlined), label: tr('Einstellungen', 'Settings')),
                ],
              ),
            ),
          ),
        ),
      );
}
