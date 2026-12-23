import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'home_page.dart';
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
  });
  final lock = Lock();
  final story = await Story.load();
  await lock.refresh();
  runApp(MannaApp(lock: lock, story: story));
}

class MannaApp extends StatelessWidget {
  const MannaApp({super.key, required this.lock, required this.story});
  final Lock lock;
  final Story story;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Manna',
        debugShowCheckedModeBanner: false,
        theme: mannaTheme(),
        home: Shell(lock: lock, story: story),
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

  void _read() => Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => ReadingPage(lock: widget.lock, story: widget.story)),
      );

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
            value: SystemUiOverlayStyle.dark,
            child: Scaffold(
              body: _tab == 0
                  ? HomePage(
                      lock: widget.lock,
                      info: info,
                      story: widget.story,
                      onRead: _read,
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
