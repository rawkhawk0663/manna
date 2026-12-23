import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'l10n.dart';

/// Stand der Sperre, wie ihn der Android-Teil meldet. Die Regeln selbst
/// stehen nur dort (LockRules.kt).
class LockInfo {
  const LockInfo(this._m);
  final Map<Object?, Object?> _m;

  T _get<T>(String key, T fallback) => _m[key] is T ? _m[key] as T : fallback;

  bool get enabled => _get('enabled', false);
  Set<String> get blocked => _get<List<Object?>>('blocked', const []).cast<String>().toSet();
  int get goalSec => _get('goalSec', 300);

  /// 0 = der ganze Tag.
  int get freeMinutes => _get('freeMinutes', 0);
  int get readSec => _get('readSec', 0);
  bool get locked => _get('locked', false);

  /// Durch Lesen freigeschaltet (nicht über den Notausgang).
  bool get free => _get('free', false);
  DateTime? get openUntil {
    final ms = _get('openUntil', 0);
    return ms == 0 ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  bool get emergencyLeft => _get('emergencyLeft', false);

  /// Name der App, die gerade geöffnet werden sollte.
  String? get blockedApp => _get<String?>('blockedApp', null);

  /// Was gerade gelesen wird, und der wievielte Vers davon.
  String get story => _get('story', 'josef');
  int get position => _get('position', 0);

  /// Wo man in jeder Geschichte zuletzt war: Kennung mit Übersetzung und Vers.
  ({String id, int verse})? placeIn(String slug) => switch (_get<Map<Object?, Object?>>('places', const {})[slug]) {
        {'id': final String id, 'verse': final int verse} => (id: id, verse: verse),
        _ => null,
      };

  /// Lesezeichen als Text, siehe marks.dart.
  List<String> get marks => _get<List<Object?>>('marks', const []).cast<String>();

  /// Andere Bibel-Apps auf diesem Handy, deren Zeit mitzählt.
  List<({String id, String name})> get readers => [
        for (final m in _get<List<Object?>>('readers', const []).cast<Map<Object?, Object?>>())
          (id: m['id']! as String, name: m['name']! as String),
      ];

  /// Gelesene Teile, z. B. «josef/0».
  bool hasRead(String slug, int part) => _get<List<Object?>>('done', const []).contains('$slug/$part');

  /// Darstellung: ganzes Kapitel statt einzelner Verse, Schriftgrösse 0 bis 3,
  /// 0 wie das Handy, 1 hell, 2 dunkel.
  bool get wholeChapter => _get('wholeChapter', false);
  int get textSize => _get('textSize', 1).clamp(0, 3);
  int get theme => _get('theme', 0);

  /// Bewegte Landschaften: 0 wie das Handy (steht beim Stromsparen still), 1 immer, 2 nie.
  int get motion => _get('motion', 0);

  /// 0 wie das Handy, 1 Deutsch, 2 Englisch.
  int get language => _get('language', 0);

  bool get usage => _get('usage', false);
  bool get overlay => _get('overlay', false);
  bool get notify => _get('notify', false);
  bool get battery => _get('battery', false);
  bool get ready => usage && overlay;
  bool get powerSave => _get('powerSave', false);

  /// Wie weit das Lesebändchen hängt, 0 bis 1.
  double get progress => free ? 1 : (readSec / goalSec).clamp(0, 1).toDouble();
}

class InstalledApp {
  const InstalledApp(this.id, this.name, this.icon);
  final String id;
  final String name;
  final Uint8List? icon;
}

class Lock extends ValueNotifier<LockInfo> {
  Lock() : super(const LockInfo({})) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'changed') value = LockInfo(call.arguments as Map<Object?, Object?>);
    });
  }

  @override
  set value(LockInfo info) {
    english = isEnglish(info.language);
    super.value = info;
  }

  static const _channel = MethodChannel('manna/lock');

  Future<void> _call(String method, [Object? arguments]) async {
    final result = await _channel.invokeMethod<Map<Object?, Object?>>(method, arguments);
    if (result != null) value = LockInfo(result);
  }

  Future<void> refresh() => _call('state');
  Future<void> read(int seconds) => _call('read', seconds);
  Future<void> emergency() => _call('emergency');
  Future<void> save({bool? enabled, Set<String>? blocked, Set<String>? readers, int? goalSec, int? freeMinutes}) => _call('save', {
        'enabled': ?enabled,
        'blocked': ?blocked?.toList(),
        'readers': ?readers?.toList(),
        'goalSec': ?goalSec,
        'freeMinutes': ?freeMinutes,
      });

  Future<void> look({bool? wholeChapter, int? textSize, int? theme, int? motion, int? language}) =>
      _call('look', {'wholeChapter': ?wholeChapter, 'textSize': ?textSize, 'theme': ?theme, 'motion': ?motion, 'language': ?language});

  Future<void> ask(String permission) => _channel.invokeMethod('ask', permission);

  /// Wechselt den Text. Ohne [verse] geht es am gemerkten Ort weiter.
  Future<void> openStory(String id, {int? verse}) => _call('story', {'story': id, 'verse': ?verse});
  Future<void> savePosition(int verse) => _call('position', verse);
  Future<void> partRead(String slug, int part) => _call('part', '$slug/$part');
  Future<void> saveMarks(List<String> marks) => _call('marks', marks);
  Future<void> openReader(String id) => _channel.invokeMethod('openReader', id);
  Future<void> openBlocked() => _channel.invokeMethod('openBlocked');
  Future<void> goHome() => _channel.invokeMethod('goHome');

  Future<List<InstalledApp>> apps() async {
    final list = await _channel.invokeListMethod<Map<Object?, Object?>>('apps') ?? const [];
    return [for (final m in list) InstalledApp(m['id'] as String, m['name'] as String, m['icon'] as Uint8List?)]
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }
}
