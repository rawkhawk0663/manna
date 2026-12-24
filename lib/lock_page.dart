import 'package:flutter/material.dart';

import 'apps_page.dart';
import 'l10n.dart';
import 'lock.dart';
import 'theme.dart';
import 'widgets.dart';

const version = String.fromEnvironment('MANNA_VERSION', defaultValue: 'Entwicklung');

String freeLabel(int minutes) {
  if (minutes == 0) return tr('Ganzer Tag', 'All day');
  if (minutes < 60) return '$minutes ${tr('Min', 'min')}';
  final rest = minutes % 60;
  return '${minutes ~/ 60} ${tr('Std', 'h')}${rest == 0 ? '' : ' $rest ${tr('Min', 'min')}'}';
}

const _aboutGerman = 'Deutsche Bibeltexte\n\n'
    'Die Schlachter-Bibel 1951, © 1951 Genfer Bibelgesellschaft, unter der Lizenz '
    'Creative Commons Namensnennung 4.0, bezogen über eBible.org. Vermerke zur Verszählung sind weggelassen, in Hesekiel 21 und Matthäus 21 fehlende Wörter ergänzt.\n\n'
    'Lutherbibel 1912, gemeinfrei, bezogen über eBible.org.\n\n'
    'Menge-Bibel 1939, gemeinfrei, nach der Markdown-Fassung von Rene Hamburger. Fussnoten und Zwischentitel sind weggelassen, die Verszählung ist angeglichen.\n\n'
    'NeÜ bibel.heute, Neue evangelistische Übersetzung, Textstand 2026, © Karl-Heinz Vanheiden (neue.derbibelvertrauen.de), mit freundlicher Genehmigung des Übersetzers. Der Text ist unverändert, mit Vorwort, Einleitungen und allen Fussnoten. Er darf nicht in kostenpflichtige Programme und nicht in andere Veröffentlichungen übernommen werden.\n\n'
    'Volxbibel 3.0, Neues Testament, von Martin Dreyer und den Mitwirkenden des Volxbibel-Wikis, unter der Lizenz '
    'Creative Commons Namensnennung, nicht kommerziell, Weitergabe unter gleichen Bedingungen 2.0 Deutschland '
    '(creativecommons.org/licenses/by-nc-sa/2.0/de). Fussnoten und zweite Fassungen einzelner Verse sind weggelassen.\n\n'
    'Englische Bibeltexte\n\n'
    'Berean Standard Bible, World English Bible und King James Version, alle gemeinfrei, bezogen über eBible.org. '
    'In Grossbritannien liegt das Druckrecht der King James Version bei der Krone.\n\n'
    'Manna sammelt keine Daten. Alles bleibt auf deinem Handy.';

const _aboutEnglish = 'English Bible texts\n\n'
    'Berean Standard Bible, World English Bible and King James Version, all in the public domain, from eBible.org. '
    'In the United Kingdom, the right to print the King James Version belongs to the Crown.\n\n'
    'German Bible texts\n\n'
    'Schlachter Bible 1951, © 1951 Geneva Bible Society, licensed under Creative Commons Attribution 4.0, from eBible.org. '
    'Notes on verse numbering are left out, missing words in Ezekiel 21 and Matthew 21 are added.\n\n'
    'Luther Bible 1912, public domain, from eBible.org.\n\n'
    'Menge Bible 1939, public domain, based on the Markdown edition by Rene Hamburger. Footnotes and headings are left out, verse numbers are adjusted.\n\n'
    'NeÜ bibel.heute, 2026 text, © Karl-Heinz Vanheiden (neue.derbibelvertrauen.de), by kind permission of the translator. The text is unchanged and includes the preface, introductions and all footnotes. It may not be used in paid programs or in other publications.\n\n'
    'Volxbibel 3.0, New Testament, by Martin Dreyer and the contributors to the Volxbibel wiki, licensed under '
    'Creative Commons Attribution-NonCommercial-ShareAlike 2.0 Germany '
    '(creativecommons.org/licenses/by-nc-sa/2.0/de). Footnotes and second versions of some verses are left out.\n\n'
    'Manna does not collect any data. Everything stays on your phone.';

/// Einstellungen der Sperre. Solange gesperrt ist, lässt sich nichts ändern,
/// sonst wäre die Sperre mit einem Antippen weg.
class LockPage extends StatelessWidget {
  const LockPage({super.key, required this.lock, required this.info, required this.onLanguage});
  final Lock lock;
  final LockInfo info;

  /// 0 wie das Handy, 1 Deutsch, 2 Englisch.
  final ValueChanged<int> onLanguage;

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
          Text(tr('Einstellungen', 'Settings'), style: serif(34, color: context.ink)),
          const SizedBox(height: 16),
          if (!info.ready || !info.battery || !info.notify) _Setup(lock: lock, info: info),
          if (fixed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(tr('Gerade ist gesperrt. Ändern kannst du hier, sobald du gelesen hast.', 'Your apps are locked right now. You can change this once you have read.'), style: sans(16, color: context.muted)),
            ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(tr('Sperre einschalten', 'Turn on the lock'), style: sans(18, strong: true)),
            subtitle: info.blocked.isEmpty ? Text(tr('Wähle unten zuerst Apps aus', 'Choose apps below first'), style: sans(15, color: context.muted)) : null,
            value: info.enabled,
            onChanged: fixed || (!info.enabled && (!info.ready || info.blocked.isEmpty)) ? null : (v) => lock.save(enabled: v),
          ),
          const Divider(),
          ListTile(
            contentPadding: EdgeInsets.zero,
            minTileHeight: 64,
            title: Text(tr('Gesperrte Apps', 'Locked apps'), style: sans(18)),
            trailing: Text(info.blocked.isEmpty ? tr('Auswählen', 'Choose') : '${info.blocked.length}', style: sans(17, strong: true)),
            enabled: !fixed,
            onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => AppsPage(lock: lock))),
          ),
          const Divider(),
          ListTile(
            contentPadding: EdgeInsets.zero,
            minTileHeight: 64,
            title: Text(tr('Andere Bibel-Apps', 'Other Bible apps'), style: sans(18)),
            subtitle: Text(
              info.readers.isEmpty ? tr('Lesen in diesen Apps zählt auch', 'Reading in these apps counts too') : info.readers.map((r) => r.name).join(', '),
              style: sans(15, color: context.muted),
            ),
            trailing: Text(info.readers.isEmpty ? tr('Auswählen', 'Choose') : '${info.readers.length}', style: sans(17, strong: true)),
            enabled: !fixed,
            onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => AppsPage(lock: lock, readers: true))),
          ),
          const Divider(),
          _Choice(
            title: tr('Zuerst lesen', 'Read first'),
            value: '${info.goalSec ~/ 60} ${tr('Min', 'min')}',
            children: [
              for (final m in _goals)
                Choice(label: '$m ${tr('Min', 'min')}', on: info.goalSec == m * 60, onTap: fixed ? null : () => lock.save(goalSec: m * 60)),
            ],
          ),
          const Divider(),
          _Choice(
            title: tr('Danach frei', 'Free time after'),
            value: freeLabel(info.freeMinutes),
            note: info.freeMinutes == 0 ? tr('Bis 4 Uhr früh', 'Until 4 in the morning') : tr('Eine Minute vorher kommt ein Hinweis', 'You get a reminder one minute before'),
            children: [
              for (final m in _frees)
                Choice(label: freeLabel(m), on: info.freeMinutes == m, onTap: fixed ? null : () => lock.save(freeMinutes: m)),
              Choice(label: tr('Eigene Zeit', 'Your own time'), on: !_frees.contains(info.freeMinutes), onTap: fixed ? null : () => _own(context)),
            ],
          ),
          const Divider(),
          ListTile(
            contentPadding: EdgeInsets.zero,
            minTileHeight: 64,
            title: Text(tr('Notausgang', 'Emergency exit'), style: sans(18)),
            subtitle: Text(tr('Einmal pro Tag 5 Minuten', '5 minutes, once a day'), style: sans(15, color: context.muted)),
            trailing: Text(info.emergencyLeft ? tr('Bereit', 'Ready') : tr('Benutzt', 'Used'), style: sans(17, strong: true)),
          ),
          const Divider(),
          _Choice(
            title: 'Sprache · Language',
            children: [
              for (final (i, name) in [tr('Wie das Handy', 'Same as phone'), 'Deutsch', 'English'].indexed)
                Choice(label: name, on: info.language == i, onTap: () => onLanguage(i)),
            ],
          ),
          const Divider(),
          ListTile(
            contentPadding: EdgeInsets.zero,
            minTileHeight: 64,
            title: Text(tr('Über Manna', 'About Manna'), style: sans(18)),
            onTap: () => showAboutDialog(
              context: context,
              applicationName: 'Manna',
              applicationVersion: version,
              children: [
                Text(tr(_aboutGerman, _aboutEnglish), style: sans(15)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({required this.title, this.value = '', required this.children, this.note});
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
            if (note != null) Text(note!, style: sans(15, color: context.muted)),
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
      ('usage', info.usage, tr('Nutzungsdaten', 'Usage access'), tr('Damit Manna merkt, welche App du öffnest', 'So Manna notices which app you open')),
      ('overlay', info.overlay, tr('Über anderen Apps einblenden', 'Appear on top'), tr('Damit Manna nach vorne kommen kann', 'So Manna can come to the front')),
      ('battery', info.battery, tr('Akku nicht einschränken', 'Unrestricted battery'), tr('Sonst beendet das Handy die Sperre', 'Otherwise the phone stops the lock')),
      ('notify', info.notify, tr('Benachrichtigungen', 'Notifications'), tr('Für den Hinweis eine Minute vorher', 'For the reminder one minute before')),
    ];
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      color: context.mist,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr('Das braucht die Sperre', 'What the lock needs'), style: serif(21, color: context.ink)),
          for (final (kind, done, title, why) in steps)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(done ? Icons.check_circle : Icons.circle_outlined, color: context.petrol),
              title: Text(title, style: sans(17)),
              subtitle: Text(why, style: sans(15, color: context.muted)),
              onTap: done ? null : () => lock.ask(kind),
            ),
          if (!info.ready) ...[
            Text(
              tr(
                'Ist ein Schalter grau? Öffne die App-Info, tippe oben rechts auf die drei Punkte und wähle '
                    '«Eingeschränkte Einstellungen zulassen».',
                'Is a switch greyed out? Open the app info, tap the three dots at the top right and choose '
                    '‘Allow restricted settings’.',
              ),
              style: sans(15, color: context.muted),
            ),
            TextButton(onPressed: () => lock.ask('app'), child: Text(tr('App-Info öffnen', 'Open app info'))),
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
        title: Text(tr('Eigene Zeit', 'Your own time'), style: serif(22)),
        content: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(onPressed: () => _add(-5), icon: const Icon(Icons.remove), tooltip: tr('5 Minuten weniger', '5 minutes less')),
            Text(freeLabel(_minutes), style: sans(20, strong: true)),
            IconButton(onPressed: () => _add(5), icon: const Icon(Icons.add), tooltip: tr('5 Minuten mehr', '5 minutes more')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Abbrechen', 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(context, _minutes), child: Text(tr('Übernehmen', 'Apply'))),
        ],
      );
}
