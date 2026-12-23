import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:manna/lock.dart';
import 'package:manna/main.dart';
import 'package:manna/story.dart';

/// Spielt den Android-Teil: merkt sich die Aufrufe und antwortet mit [state].
class FakeAndroid {
  final Map<String, Object?> state = {
    'enabled': true, 'blocked': ['insta'], 'goalSec': 300, 'freeMinutes': 0, 'readSec': 0,
    'locked': true, 'free': false, 'openUntil': 0, 'emergencyLeft': true, 'blockedApp': 'Instagram',
    'position': 0, 'usage': true, 'overlay': true, 'notify': true, 'battery': true, 'powerSave': false,
  };
  final calls = <String>[];

  void free() => state.addAll({
        'locked': false, 'free': true, 'readSec': 0,
        'openUntil': DateTime.now().add(const Duration(hours: 5)).millisecondsSinceEpoch,
      });

  Future<Object?> answer(MethodCall call) async {
    calls.add(call.method);
    switch (call.method) {
      case 'apps':
        return [
          {'id': 'tube', 'name': 'YouTube', 'icon': null},
          {'id': 'insta', 'name': 'Instagram', 'icon': null},
          {'id': 'kamera', 'name': 'Kamera', 'icon': null},
        ];
      case 'read':
        state['readSec'] = (state['readSec']! as int) + (call.arguments as int);
        return state;
      case 'save':
        state.addAll((call.arguments as Map).cast<String, Object?>());
        return state;
      case 'state' || 'emergency':
        return state;
    }
    return null;
  }
}

void main() {
  late FakeAndroid android;
  late Story story;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    story = Story.parse(File('assets/bibel/josef.json').readAsStringSync());
    for (final (family, file) in [('Literata', 'Literata'), ('HankenGrotesk', 'HankenGrotesk')]) {
      final bytes = File('assets/fonts/$file.ttf').readAsBytesSync();
      await (FontLoader(family)..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    }
    final icons = File('${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    if (icons.existsSync()) {
      await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())))).load();
    }
  });

  final shot = GlobalKey();

  Future<void> start(WidgetTester t, {double text = 1, Size size = const Size(360, 780)}) async {
    t.view.physicalSize = size * 2;
    t.view.devicePixelRatio = 2;
    t.view.viewPadding = const FakeViewPadding(top: 64, bottom: 32);
    t.view.padding = const FakeViewPadding(top: 64, bottom: 32);
    t.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearAllTestValues);
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('manna/lock'), android.answer);
    final lock = Lock();
    await lock.refresh();
    await t.pumpWidget(RepaintBoundary(key: shot, child: MannaApp(lock: lock, story: story)));
    await t.pump(const Duration(seconds: 2));
  }

  // Bildschirmfotos nur auf Wunsch: MANNA_SHOTS=<Ordner> flutter test
  Future<void> save(WidgetTester t, String name) async {
    final dir = Platform.environment['MANNA_SHOTS'];
    if (dir == null) return;
    await t.runAsync(() async {
      final image = await (shot.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$dir/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  Future<void> close(WidgetTester t) => t.pumpWidget(const SizedBox());

  setUp(() => android = FakeAndroid());

  test('Josef ist vollständig und richtig geteilt', () {
    expect(story.parts, hasLength(7));
    expect(story.verses, hasLength(273));
    expect(story.verses.where((v) => v.first), hasLength(7));
    expect(story.reference(story.verses.first), '1. Mose 37,1');
    expect(story.reference(story.verses.last), '1. Mose 45,28');
  });

  test('Die Uhr wartet, wenn ein Vers zu lange stehen bleibt', () {
    final clock = ReadingClock()..show('kurzer Vers');
    var counted = 0;
    for (var i = 0; i < 100; i++) {
      if (clock.tick()) counted++;
    }
    expect(counted, 20);
    clock.show('nächster Vers');
    expect(clock.tick(), isTrue);
  });

  testWidgets('Sperrbildschirm nennt die App und die Lesezeit', (t) async {
    await start(t);
    expect(find.text('Zuerst lesen'), findsOneWidget);
    expect(find.text('Lies 5 Minuten, dann öffnet sich Instagram.'), findsOneWidget);
    await save(t, 'sperre');
    await close(t);
  });

  testWidgets('Lesen zählt Sekunden und wartet auf das Wischen', (t) async {
    await start(t);
    await t.tap(find.text('Lesen').first);
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    for (var i = 0; i < 40; i++) {
      await t.pump(const Duration(seconds: 1));
    }
    final before = android.calls.where((c) => c == 'read').length;
    expect(before, 20);
    expect(find.text('Die Zeit läuft weiter, sobald du wischst'), findsOneWidget);
    await t.fling(find.byType(PageView), const Offset(0, -400), 1500);
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 500));
    }
    expect(android.calls, contains('position'));
    expect(android.calls.where((c) => c == 'read').length, greaterThan(before));
    await save(t, 'lesen');
    await close(t);
  });

  testWidgets('Frei: die App lässt sich öffnen', (t) async {
    android.free();
    await start(t);
    expect(find.text('Heute frei'), findsOneWidget);
    await save(t, 'frei');
    await t.tap(find.text('Instagram öffnen'));
    await t.pump();
    expect(android.calls, contains('openBlocked'));
    await close(t);
  });

  testWidgets('Notausgang fragt nach und öffnet dann', (t) async {
    await start(t);
    await t.tap(find.text('Notausgang: 5 Minuten'));
    await t.pump(const Duration(seconds: 1));
    expect(android.calls, isNot(contains('emergency')));
    await t.tap(find.text('5 Minuten öffnen'));
    await t.pump(const Duration(seconds: 1));
    expect(android.calls, containsAllInOrder(['emergency', 'openBlocked']));
    await close(t);
  });

  testWidgets('Zurück führt zum Startbildschirm, nicht in die gesperrte App', (t) async {
    await start(t);
    await t.binding.handlePopRoute();
    await t.pump();
    expect(android.calls, contains('goHome'));
    await close(t);
  });

  testWidgets('Solange gesperrt ist, lässt sich nichts lockern', (t) async {
    await start(t);
    await t.tap(find.text('Sperre'));
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.byType(Switch));
    await t.tap(find.text('3 Min'));
    await t.pump();
    expect(android.calls, isNot(contains('save')));
    await close(t);
  });

  testWidgets('Dauer der Freigabe ist einstellbar, auch eine eigene', (t) async {
    android.free();
    await start(t);
    await t.tap(find.text('Sperre'));
    await t.pump(const Duration(seconds: 1));
    await save(t, 'einstellungen');
    await t.tap(find.text('30 Min'));
    await t.pump();
    expect(android.state['freeMinutes'], 30);
    await t.tap(find.text('Eigene Zeit'));
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.byIcon(Icons.add));
    await t.pump();
    await t.tap(find.text('Übernehmen'));
    await t.pump(const Duration(seconds: 1));
    expect(android.state['freeMinutes'], 35);
    await close(t);
  });

  testWidgets('Apps frei wählen', (t) async {
    android.free();
    await start(t);
    await t.tap(find.text('Sperre'));
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('Gesperrte Apps'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('YouTube'));
    await t.pump(const Duration(seconds: 1));
    expect(android.state['blocked'], unorderedEquals(['insta', 'tube']));
    await save(t, 'apps');
    await close(t);
  });

  testWidgets('Einrichtung zeigt fehlende Freigaben', (t) async {
    android.state.addAll({'enabled': false, 'locked': false, 'blocked': <String>[], 'blockedApp': null, 'usage': false, 'overlay': false, 'battery': false, 'notify': false});
    await start(t);
    await save(t, 'anfang');
    await t.tap(find.text('Sperre einrichten'));
    await t.pump(const Duration(seconds: 1));
    await save(t, 'einrichten');
    await t.tap(find.text('Nutzungsdaten'));
    await t.pump();
    expect(android.calls, contains('ask'));
    await close(t);
  });

  testWidgets('Der längste Vers passt, auch auf kleinem Bildschirm mit grosser Schrift', (t) async {
    var longest = 0;
    for (var i = 0; i < story.verses.length; i++) {
      if (story.verses[i].text.length > story.verses[longest].text.length) longest = i;
    }
    android.state['position'] = longest;
    await start(t, text: 1.5, size: const Size(320, 600));
    await t.ensureVisible(find.text('Weiterlesen'));
    await t.tap(find.text('Weiterlesen'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(t.takeException(), isNull);
    final text = find.text(story.verses[longest].text);
    final box = find.ancestor(of: text, matching: find.byType(SingleChildScrollView)).first;
    expect(t.getSize(text).height, lessThanOrEqualTo(t.getSize(box).height + .5));
    await save(t, 'lang');
    await close(t);
  });
}
