import 'package:flutter/material.dart';

import 'l10n.dart';
import 'lock.dart';
import 'scenes.dart';
import 'story.dart';
import 'theme.dart';
import 'widgets.dart';

String clockTime(DateTime t) => '${t.hour}:${t.minute.toString().padLeft(2, '0')}';

/// Startseite und Sperrbildschirm in einem.
class HomePage extends StatelessWidget {
  const HomePage({super.key, required this.lock, required this.info, required this.story, required this.onRead, required this.onBible, required this.onSetup});
  final Lock lock;
  final LockInfo info;
  final Story story;
  final VoidCallback onRead;
  final VoidCallback onBible;
  final VoidCallback onSetup;

  (String, String) get _words {
    if (!info.enabled) return (tr('Zuerst lesen, dann scrollen', 'Read first, then scroll'), tr('Die Sperre ist noch aus. Lesen kannst du trotzdem.', 'The lock is still off. You can read anyway.'));
    final until = info.openUntil;
    if (info.free && until != null) {
      return info.freeMinutes == 0
          ? (tr('Heute frei', 'Free today'), tr('Du hast gelesen. Deine Apps sind bis morgen früh offen.', 'You have read. Your apps are open until early tomorrow.'))
          : ('${tr('Frei bis', 'Free until')} ${clockTime(until)}', tr('Du hast gelesen. Deine Apps sind offen.', 'You have read. Your apps are open.'));
    }
    if (until != null) return ('${tr('Notausgang bis', 'Emergency exit until')} ${clockTime(until)}', tr('Danach heisst es wieder: zuerst lesen.', 'After that, it’s reading first again.'));
    final min = ((info.goalSec - info.readSec) / 60).ceil();
    final more = info.readSec > 0;
    final time = tr(
      '${more ? 'noch ' : ''}$min ${min == 1 ? 'Minute' : 'Minuten'}',
      '$min ${more ? 'more ' : ''}${min == 1 ? 'minute' : 'minutes'}',
    );
    final app = info.blockedApp;
    return (
      tr('Zuerst lesen', 'Read first'),
      app == null
          ? tr('Lies $time, dann sind deine Apps offen.', 'Read for $time to open your apps.')
          : tr('Lies $time, dann öffnet sich $app.', 'Read for $time to open $app.'),
    );
  }

  Future<void> _emergency(BuildContext context) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('Notausgang benutzen?', 'Use the emergency exit?'), style: serif(22)),
        content: Text(tr('Deine Apps sind 5 Minuten offen. Das geht einmal pro Tag.', 'Your apps will open for 5 minutes. This works once a day.'), style: sans(16)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr('Abbrechen', 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(tr('5 Minuten öffnen', 'Open for 5 minutes'))),
        ],
      ),
    );
    if (yes != true) return;
    final app = info.blockedApp;
    await lock.emergency();
    if (app != null) await lock.openBlocked();
  }

  @override
  Widget build(BuildContext context) {
    final (title, text) = _words;
    final verse = story.verses[info.position.clamp(0, story.verses.length - 1)];
    final open = info.enabled && !info.locked;
    return Stack(
      children: [
        SafeArea(
          child: LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 72, 64, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: serif(34, color: context.ink)),
                          const SizedBox(height: 12),
                          Text(text, style: sans(18, color: context.ink)),
                          const SizedBox(height: 32),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _StoryCard(story: story, verse: verse, still: isStill(context, info), onTap: onRead),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton(
                              style: TextButton.styleFrom(padding: EdgeInsets.zero),
                              onPressed: onBible,
                              child: Text(tr('Bibel aufschlagen', 'Open the Bible')),
                            ),
                          ),
                          for (final r in info.readers)
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton(
                                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                                onPressed: () => lock.openReader(r.id),
                                child: Text(tr('In «${r.name}» lesen', 'Read in ‘${r.name}’')),
                              ),
                            ),
                          const SizedBox(height: 8),
                          if (open && info.blockedApp != null) ...[
                            FilledButton(onPressed: lock.openBlocked, child: Text(openLabel(info.blockedApp!))),
                            TextButton(onPressed: onRead, child: Text(tr('Weiterlesen', 'Continue'))),
                          ] else ...[
                            FilledButton(onPressed: onRead, child: Text(info.position == 0 ? tr('Lesen', 'Read') : tr('Weiterlesen', 'Continue'))),
                            if (!info.enabled) TextButton(onPressed: onSetup, child: Text(tr('Sperre einrichten', 'Set up the lock'))),
                            if (info.locked && info.emergencyLeft)
                              TextButton(onPressed: () => _emergency(context), child: Text(tr('Notausgang: 5 Minuten', 'Emergency exit: 5 minutes'))),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        Ribbon(progress: info.progress),
      ],
    );
  }
}

class _StoryCard extends StatelessWidget {
  const _StoryCard({required this.story, required this.verse, required this.still, required this.onTap});
  final Story story;
  final Verse verse;
  final bool still;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: GestureDetector(
          onTap: onTap,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: ColoredBox(
              color: context.mist,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(height: 132, child: SceneView(sceneOf(story), still: still)),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(story.title, style: serif(21, color: context.ink)),
                        const SizedBox(height: 2),
                        Text(
                          story.where(verse),
                          style: sans(15, color: context.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}
