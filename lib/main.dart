import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'home_page.dart';
import 'library_page.dart';
import 'lock.dart';
import 'lock_page.dart';
import 'reading_page.dart';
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
  final story = await Story.load(lock.value.story);
  runApp(MannaApp(lock: lock, story: story));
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

  @override
  void initState() {
    super.initState();
    widget.lock.addListener(_changed);
  }

  void _changed() {
    if (widget.lock.value.theme != _theme) setState(() => _theme = widget.lock.value.theme);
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
  int _tab = 0;
  String? _lastBlocked;
  late Story _story = widget.story;
  // Freigaben und Zeiten können sich ändern, während Manna im Hintergrund ist.
  late final _life = AppLifecycleListener(onResume: widget.lock.refresh);

  @override
  void initState() {
    super.initState();
    _life;
    _lastBlocked = widget.lock.value.blockedApp;
    widget.lock.addListener(_blockedChanged);
  }

  /// Wollte man gerade eine gesperrte App öffnen, gehört der Sperrbildschirm nach vorne.
  void _blockedChanged() {
    final app = widget.lock.value.blockedApp;
    if (app != null && app != _lastBlocked && _tab != 0) setState(() => _tab = 0);
    _lastBlocked = app;
  }

  @override
  void dispose() {
    widget.lock.removeListener(_blockedChanged);
    _life.dispose();
    super.dispose();
  }

  void _read() {
    final i = bookOf(_story.id);
    final next = i >= 0 && i + 1 < books.length ? i + 1 : null;
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ReadingPage(
          lock: widget.lock,
          story: _story,
          next: next == null ? null : books[next].name,
          onNext: next == null ? null : () => _open(bookId(Translation.of(_story.id), next), chapter: 1),
        ),
      ),
    );
  }

  Future<void> _open(String id, {int? chapter}) async {
    final story = await Story.load(id);
    int? verse;
    if (chapter != null) {
      verse = story.startOf(chapter);
    } else if (id != _story.id && bookOf(id) >= 0 && bookOf(id) == bookOf(_story.id)) {
      // Andere Übersetzung desselben Buchs: an derselben Stelle weiter
      verse = story.find(_story.verses[widget.lock.value.position.clamp(0, _story.verses.length - 1)]);
    }
    await widget.lock.openStory(id, verse: verse);
    if (!mounted) return;
    setState(() => _story = story);
    Navigator.popUntil(context, (r) => r.isFirst);
    _read();
  }

  void _choose() {
    final at = widget.lock.value.position.clamp(0, _story.verses.length - 1);
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => LibraryPage(current: _story, verse: _story.verses[at], onOpen: _open),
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
              body: _tab == 0
                  ? HomePage(
                      lock: widget.lock,
                      info: info,
                      story: _story,
                      onRead: _read,
                      onChoose: _choose,
                      onSetup: () => setState(() => _tab = 1),
                    )
                  : LockPage(lock: widget.lock, info: info),
              bottomNavigationBar: NavigationBar(
                selectedIndex: _tab,
                onDestinationSelected: (i) => setState(() => _tab = i),
                destinations: const [
                  NavigationDestination(icon: Icon(Icons.auto_stories_outlined), label: 'Lesen'),
                  NavigationDestination(icon: Icon(Icons.lock_outline), label: 'Sperre'),
                ],
              ),
            ),
          ),
        ),
      );
}
