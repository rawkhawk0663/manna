import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:manna/bible.dart';
import 'package:manna/l10n.dart';
import 'package:manna/lock.dart';
import 'package:manna/main.dart';
import 'package:manna/marks.dart';
import 'package:manna/scenes.dart';
import 'package:manna/search.dart';
import 'package:manna/stories.dart';
import 'package:manna/stories_english.dart';
import 'package:manna/story.dart';

/// Spielt den Android-Teil: merkt sich die Aufrufe und antwortet mit [state].
class FakeAndroid {
  final Map<String, Object?> state = {
    'enabled': true, 'blocked': ['insta'], 'goalSec': 300, 'freeMinutes': 0, 'readSec': 0,
    'locked': true, 'free': false, 'openUntil': 0, 'emergencyLeft': true, 'blockedApp': 'Instagram',
    'story': 'josef', 'position': 0, 'usage': true, 'overlay': true, 'notify': true, 'battery': true, 'powerSave': false,
    'places': <Object?, Object?>{}, 'done': <Object?>[], 'marks': <Object?>[], 'readers': <Object?>[], 'motion': 0, 'language': 1,
  };
  final calls = <String>[];

  void free() => state.addAll({
        'locked': false, 'free': true, 'readSec': 0,
        'openUntil': DateTime.now().add(const Duration(hours: 5)).millisecondsSinceEpoch,
      });

  void _place() {
    final id = state['story']! as String;
    if (!id.contains('/')) (state['places']! as Map)[slugOf(id)] = {'id': id, 'verse': state['position']};
  }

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
      case 'position':
        state['position'] = call.arguments;
        _place();
        return state;
      case 'marks':
        state['marks'] = call.arguments;
        return state;
      case 'part':
        (state['done']! as List).add(call.arguments);
        return state;
      case 'look':
        state.addAll((call.arguments as Map).cast<String, Object?>());
        return state;
      case 'save':
        final change = (call.arguments as Map).cast<String, Object?>();
        if (change['readers'] case final List<Object?> ids) {
          change['readers'] = [for (final id in ids) {'id': id, 'name': id}];
        }
        state.addAll(change);
        return state;
      case 'story':
        final a = call.arguments as Map;
        state.addAll({'story': a['story'], 'position': a['verse'] ?? 0});
        _place();
        return state;
      case 'state' || 'emergency':
        return state;
    }
    return null;
  }
}

final _books = <String, Story>{};
Story read(String id) {
  if (bookOf(id) >= 0) return _books[id] ??= Story.parse(id, File('assets/bibel/$id.json').readAsStringSync());
  return Story.compose(id, {
    for (final p in storyDef(slugOf(id)).passages) p.book: read(bookId(Translation.of(id), p.book)),
  });
}

void main() {
  late FakeAndroid android;
  late Story story;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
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

  setUp(() {
    story = read('josef');
    android = FakeAndroid();
    english = false;
    // Gemerkte Dateien aus einem früheren Test kommen sonst nie an.
    rootBundle.clear();
  });

  test('Josef ist vollständig und richtig geteilt', () {
    expect(story.parts, hasLength(7));
    expect(story.verses, hasLength(273));
    expect(story.verses.where((v) => v.first), hasLength(7));
    expect(story.reference(story.verses.first), '1. Mose 37,1');
    expect(story.reference(story.verses.last), '1. Mose 45,28');
  });

  test('Alle Geschichten sind vollständig, in jeder Übersetzung', () {
    expect(stories.map((s) => s.slug).toSet(), hasLength(stories.length));
    for (final s in stories) {
      for (final t in Translation.values.where((t) => s.inNew || !t.onlyNew)) {
        final x = read(storyId(t, s.slug));
        for (final (i, (_, text)) in s.parts.indexed) {
          final verses = x.verses.where((v) => v.part == i).toList();
          final passages = Passage.parse(text);
          expect(verses.where((v) => v.first), hasLength(1), reason: '${s.title} $i');
          // Die Volxbibel fasst Verse zusammen, und in den neueren englischen fehlen
          // einzelne Verse, die nur in späten Handschriften stehen.
          if (!t.onlyNew) {
            final (first, last) = (passages.first.from, passages.last.to);
            expect(verses.first.from, first.$1 * 1000 + first.$2, reason: '${s.title} $i');
            expect(last.$1 * 1000 + last.$2, inInclusiveRange(verses.last.from, verses.last.to), reason: '${s.title} $i $t');
          }
          expect(x.minutes(i), lessThanOrEqualTo(10));
        }
        if (t == Translation.schlachter) expect(x.allMinutes, s.minutes, reason: s.title);
      }
    }
    expect(storyDef('josef').source, '1. Mose 37 und 39–45');
    expect(storyDef('sturm').source, 'Markus 4; Matthäus 14');
    expect(storyDef('trost').source, 'Psalm 23 und 121; Jesaja 43; Matthäus 11; Johannes 14; Römer 8; Offenbarung 21');
  });

  test('Jede Geschichte hat ihre Landschaft, und der Text darauf ist gut lesbar', () {
    double contrast(Color c) => 1.05 / (c.computeLuminance() + .05);
    expect(scenes.keys, containsAll(stories.map((s) => s.slug)));
    for (final MapEntry(:key, :value) in scenes.entries) {
      expect(contrast(Color(value.sky)), greaterThan(5.5), reason: key);
      for (final s in [...value.motif, ...value.behind]) {
        expect(s.outline.getBounds().isEmpty, isFalse, reason: '$key ${s.path}');
      }
    }
    for (var i = 0; i < books.length; i++) {
      sceneOf(read(bookId(i < firstNew ? Translation.schlachter : Translation.volx, i)));
    }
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
    await t.tap(find.text('Einstellungen'));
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
    await t.tap(find.text('Einstellungen'));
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
    await t.tap(find.text('Einstellungen'));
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

  test('Alle Übersetzungen sind vollständig und sauber', () {
    expect(books, hasLength(66));
    final counts = <Translation, int>{};
    for (final t in Translation.values) {
      for (var i = t.onlyNew ? firstNew : 0; i < books.length; i++) {
        final s = read(bookId(t, i));
        expect(s.title, books[i].name);
        for (var c = 1; c <= books[i].chapters; c++) {
          // In der NeÜ beginnen vier Kapitel mit dem Ende des Verses davor.
          if (t != Translation.neue) expect(s.verses[s.startOf(c)].number, startsWith('1'), reason: '${t.label} ${s.title} $c');
        }
        expect(s.verses.last.chapter, t.chapters(i));
        for (final v in s.verses) {
          expect(v.text, isNotEmpty);
          // Reste von Fussnoten und fremder Verszählung
          final text = t == Translation.neue ? v.text.replaceAll('*', '') : v.text;
          expect(text, isNot(contains(RegExp(r"''|\*|[<>{}]|\(\d+-|\[\d"))), reason: '${t.label} ${s.reference(v)}');
        }
        // In der NeÜ steht manchmal ein Zwischentitel mitten im Vers.
        final split = t == Translation.neue ? 4 : 0;
        expect(s.verses.map((v) => '${v.chapter},${v.number}').toSet().length, greaterThanOrEqualTo(s.verses.length - split));
        counts[t] = (counts[t] ?? 0) + s.verses.length;
      }
    }
    // In der Vorlage waren hier die Versanfänge abgeschnitten.
    final eze = read('s51/26');
    expect(eze.verses.firstWhere((v) => eze.reference(v) == 'Hesekiel 21,4').text, startsWith('Weil ich nun Gerechte'));
    expect(counts[Translation.schlachter], 31102);
    expect(counts[Translation.luther], 31102);
    expect(counts[Translation.menge], 31096);
    expect(counts[Translation.volx], greaterThan(7850));
    expect(counts[Translation.bsb], 31086);
    expect(counts[Translation.web], 31098);
    expect(counts[Translation.kjv], 31102);
  });

  test('NeÜ: eigene Zählung, Fussnoten, Einleitungen, Vorwort', () {
    Verse at(int book, String place) {
      final s = read(bookId(Translation.neue, book));
      return s.verses.lastWhere((v) => s.reference(v) == place);
    }

    var notes = 0;
    for (var i = 0; i < books.length; i++) {
      final s = read(bookId(Translation.neue, i));
      expect(s.intro.length, greaterThanOrEqualTo(4), reason: s.title);
      expect(s.verses.last.page, Translation.neue.chapters(i), reason: s.title);
      final (from, old) = (s.verses.map((v) => v.from), read(bookId(Translation.schlachter, i)).verses);
      expect([...from]..sort(), from, reason: s.title);
      expect({for (final v in s.verses) ...[v.from, v.to]}, containsAll([old.first.from, old.last.from]));
      for (final v in s.verses) {
        notes += v.notes.length;
        expect(v.text, isNot(contains('<')));
        expect('<i>'.allMatches(v.marked).length, '</i>'.allMatches(v.marked).length);
      }
    }
    expect(notes, 4099);
    expect(at(18, 'Psalm 51,3').from, 51001);
    expect(at(28, 'Joel 4,1').from, 3001);
    expect(at(38, 'Maleachi 3,19').from, 4001);
    expect(at(22, 'Jesaja 63,19').from, 64001);
    expect(at(15, 'Nehemia 7,72').page, 8);
    expect(at(40, 'Markus 1,3').notes.single, startsWith('1,3: Maleachi 3,1 und Jesaja 40,3.'));
    // Lesezeichen und Wechsel gehen über die gemeinsame Zählung.
    final s = read('s51/29'), n = read('neu/29');
    final joel = n.verses[n.at(4, 1)];
    expect(s.reference(s.verses[s.find(joel)]), 'Joel 3,1');
    expect(n.reference(n.verses[n.find(s.verses[s.at(3, 1)])]), 'Joel 4,1');
    expect(Mark.of(n, joel).marks(s.verses[s.at(3, 1)]), isTrue);
    expect(parseReference('Joel 4,1', Translation.neue)?.chapter, 4);
    expect(parseReference('Joel 4,1'), isNull);
    final preface = parseLines(jsonDecode(File('assets/bibel/neu/vorwort.json').readAsStringSync()) as List<Object?>);
    expect(preface.first.text, 'Vorwort des Übersetzers');
    expect(preface.last.text, 'Karl-Heinz Vanheiden');
  });

  test('Beim Wechsel der Übersetzung bleibt die Stelle', () {
    final luther = read('l12/43'), volx = read('volx/43');
    final v = luther.verses.firstWhere((v) => luther.reference(v) == 'Johannes 3,16');
    expect(volx.reference(volx.verses[volx.find(v)]), 'Johannes 3,16');
    // Vers 8 steckt in der Volxbibel in Vers 7
    final gap = luther.verses.firstWhere((v) => luther.reference(v) == 'Johannes 2,8');
    expect(volx.reference(volx.verses[volx.find(gap)]), 'Johannes 2,7');
    // Menge zählt in der Vorlage anders und ist angeglichen.
    String menge(int book, String place) {
      final s = read(bookId(Translation.menge, book));
      return s.verses.firstWhere((v) => s.reference(v) == place).text;
    }

    expect(menge(18, 'Psalm 51,1'), allOf(startsWith('Dem Musikmeister'), contains('Sei mir gnädig')));
    expect(menge(18, 'Psalm 13,6'), startsWith('Singen will ich'));
    expect(menge(38, 'Maleachi 4,1'), startsWith('Denn wisset wohl'));
    expect(menge(0, '1. Mose 32,1'), contains('Engel Gottes'));
    expect(menge(22, 'Jesaja 64,1'), startsWith('O daß du doch den Himmel'));
    expect(menge(10, '1. Könige 7,18'), startsWith('Dann fertigte er die Granatäpfel an'));
  });

  testWidgets('Ganzes Kapitel: Ansicht wechseln, scrollen, nächstes Kapitel', (t) async {
    story = read('s51/19');
    addTearDown(() => story = read('josef'));
    android.state.addAll({'story': 's51/19', 'position': story.startOf(23)});
    await start(t);
    await t.tap(find.text('Weiterlesen'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Psalm 23'), findsOneWidget);
    await t.tap(find.byTooltip('Darstellung'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    final before = android.calls.where((c) => c == 'read').length;
    await t.tap(find.text('Ganzes Kapitel'));
    await t.tap(find.text('Dunkel'));
    await t.pump(const Duration(seconds: 2));
    expect(android.calls.where((c) => c == 'read').length, before, reason: 'Einstellen zählt nicht als Lesen');
    await save(t, 'darstellung');
    await t.tapAt(const Offset(100, 80));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await save(t, 'kapitel_dunkel');
    await t.ensureVisible(find.text('Weiter: Psalm 24'));
    await t.tap(find.text('Weiter: Psalm 24'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(android.state['position'], story.startOf(24));
    await t.drag(find.byType(SingleChildScrollView), const Offset(0, -300));
    await t.pump(const Duration(seconds: 1));
    expect(android.state['position'], greaterThan(story.startOf(24)));
    android.state['theme'] = 1;
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(seconds: 1));
    }
    await save(t, 'kapitel_hell');
    await t.tap(find.byTooltip('Schliessen'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.textContaining('Psalm 24'), findsOneWidget);
    await close(t);
  });

  testWidgets('Dunkel: Startseite und Sperre', (t) async {
    android.state['theme'] = 2;
    android.free();
    await start(t);
    await save(t, 'start_dunkel');
    await t.tap(find.text('Einstellungen'));
    await t.pump(const Duration(seconds: 1));
    await save(t, 'sperre_dunkel');
    await close(t);
  });

  testWidgets('Volxbibel wählen: Buch, Kapitel, lesen, nächstes Buch', (t) async {
    await start(t);
    await save(t, 'start_neu');
    await t.tap(find.text('Bibel aufschlagen'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.ensureVisible(find.text('Volxbibel'));
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('Volxbibel'));
    await t.pump();
    expect(find.text('Altes Testament'), findsNothing);
    await t.scrollUntilVisible(find.text('Johannes'), 100, scrollable: find.byType(Scrollable).first);
    await t.tap(find.text('Johannes'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.ensureVisible(find.text('3'));
    await t.pump();
    await save(t, 'auswahl');
    await t.runAsync(() async {
      await t.tap(find.text('3'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Johannes 3,1'), findsOneWidget);
    expect(android.state['story'], 'volx/43');
    await save(t, 'volx');
    await t.tap(find.byTooltip('Schliessen'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.textContaining('Kapitel 3'), findsOneWidget);
    await save(t, 'start_volx');
    await close(t);
  });

  Future<void> settle(WidgetTester t) async {
    // Bücher werden in echter Zeit geladen, eines nach dem anderen.
    for (var i = 0; i < 6; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await t.pump();
    }
    await t.pump(const Duration(seconds: 1));
  }

  test('Jede Geschichte hat englische Titel für alle Teile', () {
    expect(storiesEnglish.keys.toSet(), stories.map((s) => s.slug).toSet());
    for (final s in stories) {
      expect(storiesEnglish[s.slug]!.$2, hasLength(s.parts.length), reason: s.slug);
    }
    english = true;
    expect(storyDef('josef').source, 'Genesis 37 and 39–45');
    expect(storyDef('trost').source, 'Psalm 23 and 121; Isaiah 43; Matthew 11; John 14; Romans 8; Revelation 21');
    final x = read('sturm@bsb');
    expect(x.title, 'The Storm');
    expect(x.where(x.verses.last), 'Part 2 of 2: Walking on water');
    final psalms = read('bsb/19');
    expect(psalms.groupTitle(psalms.verses[psalms.startOf(23)]), 'Psalm 23');
  });

  // Alles, was gerade auf Deutsch zu lesen wäre
  final german = RegExp('[äöüßÄÖÜ«»]|\\b(und|der|die|das|nicht|lesen|Lesen|Lies|Min|Teil|Kapitel|Sperre|Weiter|dein|Deine|zuerst|Zuerst|Apps offen|Verse?n)\\b');
  void onlyEnglish(WidgetTester t, String where, {List<String> except = const []}) {
    for (final w in t.widgetList<RichText>(find.byType(RichText))) {
      final text = w.text.toPlainText().replaceAll('NeÜ', '');
      if (!except.contains(text)) expect(text, isNot(contains(german)), reason: where);
    }
    for (final w in t.widgetList<Tooltip>(find.byType(Tooltip))) {
      expect(w.message ?? '', isNot(contains(german)), reason: where);
    }
  }

  testWidgets('Auf Englisch umstellen: Oberfläche und Text wechseln, die Stelle bleibt', (t) async {
    android.free();
    android.state['position'] = 40;
    await start(t);
    await t.tap(find.text('Einstellungen'));
    await t.pump(const Duration(seconds: 1));
    await t.scrollUntilVisible(find.text('English'), 200, scrollable: find.byType(Scrollable).first);
    await save(t, 'sprache');
    await t.tap(find.text('English'));
    await settle(t);
    expect(android.state['language'], 2);
    expect(android.state['story'], 'josef@bsb');
    final verse = read('josef@bsb').verses[android.state['position']! as int];
    expect((verse.chapter, verse.number), (story.verses[40].chapter, story.verses[40].number));
    await t.scrollUntilVisible(find.text('About Manna'), 200, scrollable: find.byType(Scrollable).first);
    onlyEnglish(t, 'Sperre', except: ['Deutsch']);
    await t.tap(find.text('About Manna'));
    await t.pump(const Duration(seconds: 1));
    onlyEnglish(t, 'Über Manna', except: ['Deutsch']);
    await save(t, 'en_ueber');
    await t.tap(find.text('Close'));
    await t.pump(const Duration(seconds: 1));
    await t.drag(find.byType(ListView), const Offset(0, 2000));
    await t.pump(const Duration(seconds: 1));
    onlyEnglish(t, 'Sperre oben', except: ['Deutsch']);
    await save(t, 'en_sperre');
    await t.scrollUntilVisible(find.text('Deutsch'), 200, scrollable: find.byType(Scrollable).first);
    await t.tap(find.text('Deutsch'));
    await settle(t);
    expect(android.state['story'], 'josef');
    expect(android.state['position'], 40);
    expect(find.text('Geschichten'), findsOneWidget);
    await close(t);
  });

  Future<void> wait(WidgetTester t) async {
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
  }

  testWidgets('Englisch: alle Seiten ohne deutsche Reste', (t) async {
    android.state['language'] = 2;
    android.state['done'] = <Object?>['josef/0', 'schoepfung/0', 'schoepfung/1'];
    android.state['marks'] = <Object?>['l12/43:3:16', 's51/44:8:37'];
    story = read('josef@bsb');
    addTearDown(() => story = read('josef'));
    await start(t);
    expect(find.text('Read for 5 minutes to open Instagram.'), findsOneWidget);
    onlyEnglish(t, 'Start');
    await save(t, 'en_start');
    await t.tap(find.text('Emergency exit: 5 minutes'));
    await wait(t);
    onlyEnglish(t, 'Notausgang');
    await t.tap(find.text('Cancel'));
    await wait(t);

    await t.tap(find.text('Stories'));
    await wait(t);
    for (final g in StoryGroup.values) {
      await t.ensureVisible(find.text(g.label));
      await wait(t);
      await t.tap(find.text(g.label));
      await wait(t);
      onlyEnglish(t, g.label);
    }
    await t.ensureVisible(find.text('Old Testament'));
    await wait(t);
    await t.tap(find.text('Old Testament'));
    await wait(t);
    await save(t, 'en_geschichten');
    await t.tap(find.text('Creation'));
    await settle(t);
    await settle(t);
    onlyEnglish(t, 'Geschichte');
    await save(t, 'en_geschichte');
    await t.tap(find.text('Read again'));
    await wait(t);
    expect(android.state['story'], 'schoepfung@bsb');
    expect(find.text('Genesis 1:1'), findsOneWidget);
    for (var i = 0; i < 40; i++) {
      await t.pump(const Duration(seconds: 1));
    }
    expect(find.text('Swipe to keep the time running'), findsOneWidget);
    onlyEnglish(t, 'Lesen');
    await save(t, 'en_lesen');
    await t.tap(find.byTooltip('Display'));
    await wait(t);
    onlyEnglish(t, 'Darstellung');
    await t.tap(find.text('Whole chapter'));
    await t.tapAt(const Offset(100, 80));
    await wait(t);
    onlyEnglish(t, 'Kapitel');
    await t.tap(find.byTooltip('Close'));
    await wait(t);

    await t.tap(find.text('Open the Bible'));
    await wait(t);
    onlyEnglish(t, 'Bibel');
    expect(find.text('King James'), findsOneWidget);
    expect(find.text('Schlachter 1951'), findsNothing);
    await save(t, 'en_bibel');
    await t.tap(find.text('Bookmarks'));
    await wait(t);
    await settle(t);
    onlyEnglish(t, 'Lesezeichen');
    expect(find.text('John 3:16, Berean Standard'), findsOneWidget);
    expect(find.text('Acts 8:37, Berean Standard'), findsOneWidget);
    await t.tap(find.byTooltip('Remove bookmark').last);
    await wait(t);
    expect(android.state['marks'], ['l12/43:3:16']);
    await t.pageBack();
    await wait(t);
    await t.tap(find.text('Search for a word or passage'));
    await wait(t);
    for (var i = 0; i < 40; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await t.pump();
    }
    await t.enterText(find.byType(TextField), 'good shepherd');
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('John 10:11'), findsOneWidget);
    onlyEnglish(t, 'Suche');
    await save(t, 'en_suche');
    await t.enterText(find.byType(TextField), 'John 3:16');
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Open John 3:16'), findsOneWidget);
    await close(t);
  });

  testWidgets('Englisch: Einrichtung und Apps', (t) async {
    android.state.addAll({'language': 2, 'enabled': false, 'locked': false, 'blocked': <String>[], 'blockedApp': null, 'usage': false, 'overlay': false, 'battery': false, 'notify': false});
    await start(t);
    onlyEnglish(t, 'Start');
    await t.tap(find.text('Set up the lock'));
    await wait(t);
    onlyEnglish(t, 'Einrichten', except: ['Deutsch']);
    await save(t, 'en_einrichten');
    await t.scrollUntilVisible(find.text('Other Bible apps'), 200, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(find.text('Other Bible apps'));
    await wait(t);
    await t.tap(find.text('Other Bible apps'));
    await wait(t);
    onlyEnglish(t, 'Apps', except: ['Kamera']);
    await close(t);
  });

  testWidgets('NeÜ: Einleitung, Fussnoten, ganzes Kapitel', (t) async {
    story = read('neu/41');
    android.state.addAll({'story': 'neu/41', 'position': 0});
    await start(t);
    await t.tap(find.widgetWithText(FilledButton, 'Lesen'));
    await settle(t);
    await save(t, 'neue_vers');
    await t.tap(find.text('Einleitung'));
    await wait(t);
    await settle(t);
    expect(find.text('Das Markus-Evangelium'), findsOneWidget);
    await save(t, 'neue_einleitung');
    await t.tap(find.byType(BackButton));
    await settle(t);
    for (var i = 0; i < 2; i++) {
      await t.fling(find.byType(PageView), const Offset(0, -400), 2000);
      await settle(t);
    }
    await t.tap(find.text('Fussnote'));
    await settle(t);
    expect(find.textContaining('1,3: Maleachi 3,1'), findsOneWidget);
    await save(t, 'neue_fussnote');
    await t.tapAt(const Offset(20, 100));
    await settle(t);
    await t.tap(find.byTooltip('Schliessen'));
    await settle(t);
    await t.tap(find.text('Bibel aufschlagen'));
    await settle(t);
    await save(t, 'neue_bibel');
    await t.tap(find.text('Vorwort des Übersetzers'));
    await wait(t);
    await settle(t);
    expect(find.textContaining('ist eine Übertragung der Bibel ins heutige Deutsch', findRichText: true), findsOneWidget);
    await save(t, 'neue_vorwort');
    await close(t);
  });

  testWidgets('NeÜ: ganzes Kapitel mit Überschriften', (t) async {
    story = read('neu/16');
    android.state.addAll({'story': 'neu/16', 'position': story.startOf(8), 'wholeChapter': true});
    await start(t);
    await t.tap(find.text('Weiterlesen'));
    await settle(t);
    expect(find.text('Nehemia 8'), findsOneWidget);
    expect(find.text('Die Feste werden gefeiert'), findsOneWidget);
    await save(t, 'neue_kapitel');
    await t.tap(find.textContaining('(7,72)', findRichText: true));
    await settle(t);
    expect(find.textContaining('Wörtlich: der 7. Monat', findRichText: true), findsOneWidget);
    await save(t, 'neue_vers_menu');
    await close(t);
  });

  testWidgets('Beim Lesen die Übersetzung wechseln, die Stelle bleibt', (t) async {
    story = read('sturm');
    android.state.addAll({'story': 'sturm', 'position': 8});
    await start(t);
    await t.tap(find.text('Weiterlesen'));
    await settle(t);
    final place = story.reference(story.verses[8]);
    expect(find.text(place), findsOneWidget);
    await t.tap(find.byTooltip('Darstellung'));
    await settle(t);
    await save(t, 'darstellung_uebersetzung');
    await t.ensureVisible(find.text('NeÜ bibel.heute'));
    await t.pump();
    await t.tap(find.text('NeÜ bibel.heute'));
    await wait(t);
    await settle(t);
    expect(android.state['story'], 'sturm@neu');
    final neue = read('sturm@neu');
    expect(neue.reference(neue.verses[android.state['position']! as int]), place);
    // Auch im ganzen Kapitel
    await t.tap(find.text('Ganzes Kapitel'));
    await t.ensureVisible(find.text('Luther 1912'));
    await t.pump();
    await t.tap(find.text('Luther 1912'));
    await wait(t);
    await t.tapAt(const Offset(100, 80));
    await settle(t);
    expect(android.state['story'], 'sturm@l12');
    await save(t, 'uebersetzung_kapitel');
    await t.tap(find.byTooltip('Schliessen'));
    await settle(t);
    // Weiterlesen bleibt in der neuen Übersetzung.
    await t.tap(find.text('Weiterlesen'));
    await settle(t);
    expect(android.state['story'], 'sturm@l12');
    await close(t);
  });

  testWidgets('Volxbibel beim Lesen nur im Neuen Testament', (t) async {
    await start(t);
    await t.tap(find.widgetWithText(FilledButton, 'Lesen'));
    await settle(t);
    await t.tap(find.byTooltip('Darstellung'));
    await settle(t);
    expect(find.text('Menge 1939'), findsOneWidget);
    expect(find.text('Volxbibel'), findsNothing);
    await close(t);
  });

  testWidgets('Der laufende Text folgt der Sprache', (t) async {
    await start(t);
    final lock = Lock();
    android.state.addAll({'language': 2, 'story': 'volx/43', 'position': 30});
    await lock.refresh();
    final before = read('volx/43');
    final after = (await t.runAsync(() => inLanguage(lock, before)))!;
    expect(after.id, 'bsb/43');
    expect(android.state['story'], 'bsb/43');
    expect(after.verses[android.state['position']! as int].chapter, before.verses[30].chapter);
    expect(Translation.offered, [Translation.bsb, Translation.web, Translation.kjv]);
    english = false;
    expect(Translation.offered, [Translation.schlachter, Translation.luther, Translation.menge, Translation.neue, Translation.volx]);
    await close(t);
  });

  test('Sprache wie das Handy', () {
    expect(isEnglish(1), isFalse);
    expect(isEnglish(2), isTrue);
    // Testgeräte sind englisch eingestellt.
    expect(isEnglish(0), isTrue);
  });

  testWidgets('Geschichte wählen, lesen, Fortschritt sehen, Übersetzung wechseln', (t) async {
    android.state['done'] = <Object?>['josef/0', 'josef/1', 'schoepfung/0', 'schoepfung/1'];
    await start(t);
    await t.tap(find.text('Geschichten'));
    await t.pump(const Duration(seconds: 1));
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    await save(t, 'geschichten');
    await t.tap(find.text('Jesus'));
    await t.pump();
    await save(t, 'geschichten_jesus');
    await t.scrollUntilVisible(find.text('Der Sturm'), 200, scrollable: find.byType(Scrollable).last);
    await t.ensureVisible(find.text('Der Sturm'));
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('Der Sturm'));
    await settle(t);
    await settle(t);
    expect(find.text('Volxbibel'), findsOneWidget);
    await save(t, 'geschichte');
    await t.tap(find.text('Der Wind legt sich'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(android.state['story'], 'sturm');
    expect(find.text('Markus 4,35'), findsOneWidget);
    await save(t, 'sturm');
    for (var i = 0; i < 7; i++) {
      await t.fling(find.byType(PageView), const Offset(0, -300), 1500);
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      await t.pump(const Duration(seconds: 1));
    }
    expect(find.text('Matthäus 14,22'), findsOneWidget);
    expect(android.state['done'], contains('sturm/0'));
    expect(android.state['done'], isNot(contains('sturm/1')));
    await t.tap(find.byTooltip('Schliessen'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Teil 2 von 2: Auf dem Wasser'), findsOneWidget);
    await t.tap(find.text('Geschichten'));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('1 von 2 gelesen'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Der Sturm'), 200, scrollable: find.byType(Scrollable).last);
    await t.ensureVisible(find.text('Der Sturm'));
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('Der Sturm'));
    await settle(t);
    await t.ensureVisible(find.text('Volxbibel'));
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('Volxbibel'));
    await settle(t);
    await settle(t);
    await t.tap(find.text('Weiterlesen'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(android.state['story'], 'sturm@volx');
    expect(find.text('Matthäus 14,22'), findsOneWidget);
    await close(t);
  });

  testWidgets('Am Ende geht es mit der nächsten Geschichte weiter', (t) async {
    story = read('kana@volx');
    addTearDown(() => story = read('josef'));
    android.state.addAll({'story': 'kana@volx', 'position': story.verses.length - 1});
    await start(t);
    await t.tap(find.text('Weiterlesen'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.fling(find.byType(PageView), const Offset(0, -300), 1500);
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Ganz gelesen: Die Hochzeit in Kana'), findsOneWidget);
    expect(android.state['done'], ['kana/0']);
    await save(t, 'ende');
    await t.tap(find.text('Weiter mit «Der Sturm»'));
    await settle(t);
    await settle(t);
    expect(android.state['story'], 'sturm@volx');
    await close(t);
  });

  testWidgets('Lange Geschichte im Dunkeln, mit grosser Schrift', (t) async {
    android.state['theme'] = 2;
    android.state['done'] = <Object?>['josef/0', 'josef/1'];
    (android.state['places']! as Map)['josef'] = {'id': 'josef', 'verse': 65};
    await start(t, text: 1.3, size: const Size(360, 780));
    await t.tap(find.text('Geschichten'));
    await t.pump(const Duration(seconds: 1));
    await t.scrollUntilVisible(find.text('Josef'), 200, scrollable: find.byType(Scrollable).last);
    await t.ensureVisible(find.text('Josef'));
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('Josef'));
    await settle(t);
    await settle(t);
    expect(t.takeException(), isNull);
    expect(find.byIcon(Icons.check_circle), findsNWidgets(2));
    expect(find.byIcon(Icons.circle_outlined), findsWidgets);
    await save(t, 'josef_dunkel');
    await t.tap(find.text('Weiterlesen'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(android.state['position'], 65);
    await close(t);
  });

  testWidgets('Jede Landschaft bewegt sich sichtbar', (t) async {
    Future<ByteData> draw(Scene s, double at) async {
      final r = ui.PictureRecorder();
      ScenePainter(s, ValueNotifier(at)).paint(Canvas(r), const Size(360, 170));
      final image = await r.endRecording().toImage(360, 170);
      return (await image.toByteData())!;
    }

    await t.runAsync(() async {
      for (final MapEntry(:key, :value) in scenes.entries) {
        final a = await draw(value, 1), b = await draw(value, 4);
        var changed = 0;
        for (var i = 0; i < a.lengthInBytes; i += 4) {
          final d = (a.getUint8(i) - b.getUint8(i)).abs() + (a.getUint8(i + 1) - b.getUint8(i + 1)).abs() + (a.getUint8(i + 2) - b.getUint8(i + 2)).abs();
          if (d > 18) changed++;
        }
        expect(changed, greaterThan(150), reason: key);
      }
    });
  });

  testWidgets('Landschaft steht beim Stromsparen still, ausser man will es anders', (t) async {
    double time() => t
        .widgetList<CustomPaint>(find.descendant(of: find.byType(SceneView), matching: find.byType(CustomPaint)))
        .map((c) => (c.painter! as ScenePainter).time.value)
        .first;
    android.state['powerSave'] = true;
    await start(t);
    expect(time(), 0);
    await close(t);
    android.state['motion'] = 1;
    await start(t);
    expect(time(), greaterThan(1));
    await close(t);
  });

  test('Suche versteht Schreibweisen und Stellen', () {
    final index = Index.build({
      for (final b in [0, 42]) b: File('assets/bibel/${bookId(Translation.schlachter, b)}.json').readAsStringSync(),
    });
    expect(index.find('josef').length, greaterThan(100));
    expect(index.find('Joseph').length, index.find('josef').length);
    expect(index.find('gott hat die welt so geliebt').first.reference, 'Johannes 3,16');
    expect(index.find('welt geliebt gott').map((e) => e.reference), contains('Johannes 3,16'));
    expect(index.find('gute hirte'), isEmpty);
    expect(index.find(loosen('gute Hirte')).map((e) => e.reference), contains('Johannes 10,11'));
    expect(index.find('x'), isEmpty);
    const text = 'Joseph aber sprach: daß';
    expect([for (final (a, b) in hits(text, 'josef dass')) text.substring(a, b)], ['Joseph', 'daß']);

    expect(parseReference('Johannes 3,16'), (book: 42, chapter: 3, verse: 16));
    expect(parseReference('joh 3 16'), (book: 42, chapter: 3, verse: 16));
    expect(parseReference('1.Mose 1'), (book: 0, chapter: 1, verse: null));
    expect(parseReference('1 Mo 50:2'), (book: 0, chapter: 50, verse: 2));
    expect(parseReference('Psalm 23'), (book: 18, chapter: 23, verse: null));
    expect(parseReference('Röm 8'), (book: 44, chapter: 8, verse: null));
    expect(parseReference('2. Könige 5'), (book: 11, chapter: 5, verse: null));
    expect(parseReference('Johannes 99'), null);
    expect(parseReference('Liebe'), null);
    expect(parseReference('Genesis 1:2'), (book: 0, chapter: 1, verse: 2));
    for (final language in [false, true]) {
      english = language;
      for (final (i, b) in books.indexed) {
        expect(parseReference('${b.german} 1')?.book, i, reason: b.german);
        expect(parseReference('${b.inEnglish} 1')?.book, i, reason: b.inEnglish);
      }
    }
    expect(parseReference('John 3:16'), (book: 42, chapter: 3, verse: 16));
    expect(parseReference('Song of Solomon 2'), (book: 21, chapter: 2, verse: null));
    expect(parseReference('1 Cor 13'), (book: 45, chapter: 13, verse: null));
    expect(parseReference('Ps 23'), (book: 18, chapter: 23, verse: null));
    expect(parseReference('Ezra 1'), (book: 14, chapter: 1, verse: null));
    expect(place(42, 3, 16), 'John 3:16');
    final kjv = Index.build({42: File('assets/bibel/kjv/43.json').readAsStringSync()});
    expect(kjv.find('God so loved the world').first.reference, 'John 3:16');
  });

  test('Lesezeichen gelten in jeder Übersetzung', () {
    for (var i = 0; i < books.length; i++) {
      expect(read(bookId(i < firstNew ? Translation.luther : Translation.volx, i)).verses.first.book, i);
    }
    final luther = read('l12/40'), volx = read('volx/40');
    final v = luther.verses.firstWhere((v) => luther.reference(v) == 'Matthäus 5,47');
    final m = Mark.parse('${Mark.of(luther, v)}')!;
    expect('$m', 'l12/40:5:47');
    expect(volx.verses.where(m.marks).single.number, '46–47');
    expect(Mark.parse('Unsinn'), null);
  });

  testWidgets('Lesezeichen setzen, finden, öffnen, entfernen', (t) async {
    await start(t);
    await t.tap(find.text('Lesen').first);
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.byTooltip('Lesezeichen setzen'));
    await t.pump();
    expect(android.state['marks'], ['s51/01:37:1']);
    expect(find.byTooltip('Lesezeichen entfernen'), findsOneWidget);
    await save(t, 'lesezeichen_vers');
    android.state['wholeChapter'] = true;
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.textContaining(story.verses[1].text, findRichText: true));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('Lesezeichen setzen'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(android.state['marks'], ['s51/01:37:2', 's51/01:37:1']);
    await save(t, 'lesezeichen_kapitel');
    await t.tap(find.byTooltip('Schliessen'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('Bibel aufschlagen'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await save(t, 'bibel');
    await t.tap(find.text('Lesezeichen'));
    await settle(t);
    await save(t, 'lesezeichen');
    await t.tap(find.byTooltip('Lesezeichen entfernen').first);
    await t.pump(const Duration(seconds: 1));
    expect(android.state['marks'], ['s51/01:37:1']);
    await t.pump();
    await t.tap(find.textContaining('1. Mose 37,1,'));
    await settle(t);
    expect(android.state['story'], 's51/01');
    await t.tap(find.byTooltip('Schliessen'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.textContaining('1. Mose 37,1,'), findsOneWidget, reason: 'zurück bei den Lesezeichen');
    await close(t);
  });

  testWidgets('Suchen und den Vers öffnen', (t) async {
    await start(t);
    await t.tap(find.text('Bibel aufschlagen'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('Wort oder Stelle suchen'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    for (var i = 0; i < 40; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await t.pump();
    }
    await t.enterText(find.byType(TextField), 'gute Hirte');
    await t.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Verse'), findsOneWidget);
    await save(t, 'suche');
    await t.tap(find.text('Johannes 10,11'));
    await settle(t);
    expect(android.state['story'], 's51/43');
    expect(find.text('Johannes 10,11'), findsOneWidget);
    await t.tap(find.byTooltip('Schliessen'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.enterText(find.byType(TextField), 'Psalm 23');
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Psalm 23 öffnen'), findsOneWidget);
    await close(t);
  });

  testWidgets('Andere Bibel-Apps: öffnen und auswählen, gesperrte fehlen', (t) async {
    android.free();
    android.state['readers'] = [{'id': 'youversion', 'name': 'Bibel'}];
    await start(t);
    await save(t, 'start_bruecke');
    await t.ensureVisible(find.text('In «Bibel» lesen'));
    await t.tap(find.text('In «Bibel» lesen'));
    await t.pump();
    expect(android.calls, contains('openReader'));
    await t.tap(find.text('Einstellungen'));
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('Andere Bibel-Apps'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Instagram'), findsNothing);
    await t.tap(find.text('Kamera'));
    await t.pump(const Duration(seconds: 1));
    expect([for (final r in android.state['readers']! as List) (r as Map)['id']], unorderedEquals(['youversion', 'kamera']));
    await close(t);
  });

  testWidgets('Der längste Vers passt, auch auf kleinem Bildschirm mit grosser Schrift', (t) async {
    final before = story;
    addTearDown(() => story = before);
    var longest = 0;
    final ids = [for (final t in Translation.values) for (var i = t.onlyNew ? firstNew : 0; i < books.length; i++) bookId(t, i)];
    for (final s in ids.map(read)) {
      for (var i = 0; i < s.verses.length; i++) {
        if (s.verses[i].text.length > story.verses[longest].text.length) (story, longest) = (s, i);
      }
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
