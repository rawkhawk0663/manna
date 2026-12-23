import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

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
  int get position => _get('position', 0);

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

  static const _channel = MethodChannel('manna/lock');

  Future<void> _call(String method, [Object? arguments]) async {
    final result = await _channel.invokeMethod<Map<Object?, Object?>>(method, arguments);
    if (result != null) value = LockInfo(result);
  }

  Future<void> refresh() => _call('state');
  Future<void> read(int seconds) => _call('read', seconds);
  Future<void> emergency() => _call('emergency');
  Future<void> save({bool? enabled, Set<String>? blocked, int? goalSec, int? freeMinutes}) => _call('save', {
        'enabled': ?enabled,
        'blocked': ?blocked?.toList(),
        'goalSec': ?goalSec,
        'freeMinutes': ?freeMinutes,
      });

  Future<void> ask(String permission) => _channel.invokeMethod('ask', permission);
  Future<void> savePosition(int verse) => _channel.invokeMethod('position', verse);
  Future<void> openBlocked() => _channel.invokeMethod('openBlocked');
  Future<void> goHome() => _channel.invokeMethod('goHome');

  Future<List<InstalledApp>> apps() async {
    final list = await _channel.invokeListMethod<Map<Object?, Object?>>('apps') ?? const [];
    return [for (final m in list) InstalledApp(m['id'] as String, m['name'] as String, m['icon'] as Uint8List?)]
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }
}
