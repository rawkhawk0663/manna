import 'package:flutter/material.dart';

import 'apps_page.dart';
import 'lock.dart';
import 'theme.dart';

const version = String.fromEnvironment('MANNA_VERSION', defaultValue: 'Entwicklung');

String freeLabel(int minutes) {
  if (minutes == 0) return 'Ganzer Tag';
  if (minutes < 60) return '$minutes Min';
  final rest = minutes % 60;
  return '${minutes ~/ 60} Std${rest == 0 ? '' : ' $rest Min'}';
}

/// Einstellungen der Sperre. Solange gesperrt ist, lässt sich nichts ändern,
/// sonst wäre die Sperre mit einem Antippen weg.
class LockPage extends StatelessWidget {
  const LockPage({super.key, required this.lock, required this.info});
  final Lock lock;
  final LockInfo info;

  static const _goals = [3, 5, 10, 15];
  static const _frees = [15, 30, 60, 120, 0];

  Future<void> _own(BuildContext context) async {
    final minutes = await showDialog<int>(context: context, builder: (_) => _OwnTime(info.freeMinutes));
    if (minutes != null) await lock.save(freeMinutes: minutes);
  }

  @override
  Widget build(BuildContext context) {
    final fixed = info.locked;
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
        children: [
          Text('Sperre', style: serif(34, color: MannaColors.ink)),
          const SizedBox(height: 16),
          if (!info.ready || !info.battery || !info.notify) _Setup(lock: lock, info: info),
          if (fixed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text('Gerade ist gesperrt. Ändern kannst du hier, sobald du gelesen hast.', style: sans(16, color: MannaColors.muted)),
            ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Sperre einschalten', style: sans(18, strong: true)),
            subtitle: info.blocked.isEmpty ? Text('Wähle unten zuerst Apps aus', style: sans(15, color: MannaColors.muted)) : null,
            value: info.enabled,
            onChanged: fixed || (!info.enabled && (!info.ready || info.blocked.isEmpty)) ? null : (v) => lock.save(enabled: v),
          ),
          const Divider(),
          ListTile(
            contentPadding: EdgeInsets.zero,
            minTileHeight: 64,
            title: Text('Gesperrte Apps', style: sans(18)),
            trailing: Text(info.blocked.isEmpty ? 'Auswählen' : '${info.blocked.length}', style: sans(17, strong: true)),
            enabled: !fixed,
            onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => AppsPage(lock: lock))),
          ),
          const Divider(),
          _Choice(
            title: 'Zuerst lesen',
            value: '${info.goalSec ~/ 60} Min',
            children: [
              for (final m in _goals)
                _chip('$m Min', info.goalSec == m * 60, fixed ? null : () => lock.save(goalSec: m * 60)),
            ],
          ),
          const Divider(),
          _Choice(
            title: 'Danach frei',
            value: freeLabel(info.freeMinutes),
            note: info.freeMinutes == 0 ? 'Bis 4 Uhr früh' : 'Eine Minute vorher kommt ein Hinweis',
            children: [
              for (final m in _frees)
                _chip(freeLabel(m), info.freeMinutes == m, fixed ? null : () => lock.save(freeMinutes: m)),
              _chip('Eigene Zeit', !_frees.contains(info.freeMinutes), fixed ? null : () => _own(context)),
            ],
          ),
          const Divider(),
          ListTile(
            contentPadding: EdgeInsets.zero,
            minTileHeight: 64,
            title: Text('Notausgang', style: sans(18)),
            subtitle: Text('Einmal pro Tag 5 Minuten', style: sans(15, color: MannaColors.muted)),
            trailing: Text(info.emergencyLeft ? 'Bereit' : 'Benutzt', style: sans(17, strong: true)),
          ),
          const Divider(),
          ListTile(
            contentPadding: EdgeInsets.zero,
            minTileHeight: 64,
            title: Text('Über Manna', style: sans(18)),
            onTap: () => showAboutDialog(
              context: context,
              applicationName: 'Manna',
              applicationVersion: version,
              children: [
                Text(
                  'Bibeltext: Die Schlachter-Bibel 1951, © 1951 Genfer Bibelgesellschaft, unter der Lizenz '
                  'Creative Commons Namensnennung 4.0, bezogen über eBible.org. Der Text ist unverändert.\n\n'
                  'Manna sammelt keine Daten. Alles bleibt auf deinem Handy.',
                  style: sans(15),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, bool on, VoidCallback? tap) => ChoiceChip(
        label: Text(label),
        selected: on,
        showCheckmark: false,
        labelStyle: sans(15, color: on ? Colors.white : (tap == null ? MannaColors.muted : MannaColors.ink)),
        selectedColor: MannaColors.petrol,
        disabledColor: on ? MannaColors.petrol : Colors.white,
        backgroundColor: Colors.white,
        side: BorderSide(color: on ? MannaColors.petrol : const Color(0x4010272D)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        onSelected: tap == null ? null : (_) => tap(),
      );
}

class _Choice extends StatelessWidget {
  const _Choice({required this.title, required this.value, required this.children, this.note});
  final String title;
  final String value;
  final String? note;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(title, style: sans(18))),
                Text(value, style: sans(17, strong: true)),
              ],
            ),
            if (note != null) Text(note!, style: sans(15, color: MannaColors.muted)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 4, children: children),
          ],
        ),
      );
}

/// Die Freigaben zum Abhaken. Fertige verschwinden nicht, sondern bekommen einen Haken.
class _Setup extends StatelessWidget {
  const _Setup({required this.lock, required this.info});
  final Lock lock;
  final LockInfo info;

  @override
  Widget build(BuildContext context) {
    final steps = [
      ('usage', info.usage, 'Nutzungsdaten', 'Damit Manna merkt, welche App du öffnest'),
      ('overlay', info.overlay, 'Über anderen Apps einblenden', 'Damit Manna nach vorne kommen kann'),
      ('battery', info.battery, 'Akku nicht einschränken', 'Sonst beendet das Handy die Sperre'),
      ('notify', info.notify, 'Benachrichtigungen', 'Für den Hinweis eine Minute vorher'),
    ];
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      color: MannaColors.mist,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Das braucht die Sperre', style: serif(21, color: MannaColors.ink)),
          for (final (kind, done, title, why) in steps)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(done ? Icons.check_circle : Icons.circle_outlined, color: MannaColors.petrol),
              title: Text(title, style: sans(17)),
              subtitle: Text(why, style: sans(15, color: MannaColors.muted)),
              onTap: done ? null : () => lock.ask(kind),
            ),
          if (!info.ready) ...[
            Text(
              'Ist ein Schalter grau? Öffne die App-Info, tippe oben rechts auf die drei Punkte und wähle '
              '«Eingeschränkte Einstellungen zulassen».',
              style: sans(15, color: MannaColors.muted),
            ),
            TextButton(onPressed: () => lock.ask('app'), child: const Text('App-Info öffnen')),
          ],
        ],
        ),
      ),
    );
  }
}

class _OwnTime extends StatefulWidget {
  const _OwnTime(this.minutes);
  final int minutes;

  @override
  State<_OwnTime> createState() => _OwnTimeState();
}

class _OwnTimeState extends State<_OwnTime> {
  late int _minutes = widget.minutes == 0 ? 45 : widget.minutes;

  void _add(int by) => setState(() => _minutes = (_minutes + by).clamp(5, 720));

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text('Eigene Zeit', style: serif(22)),
        content: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(onPressed: () => _add(-5), icon: const Icon(Icons.remove), tooltip: '5 Minuten weniger'),
            Text(freeLabel(_minutes), style: sans(20, strong: true)),
            IconButton(onPressed: () => _add(5), icon: const Icon(Icons.add), tooltip: '5 Minuten mehr'),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(context, _minutes), child: const Text('Übernehmen')),
        ],
      );
}
