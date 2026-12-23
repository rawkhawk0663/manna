import 'package:flutter/material.dart';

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
    if (!info.enabled) return ('Zuerst lesen, dann scrollen', 'Die Sperre ist noch aus. Lesen kannst du trotzdem.');
    final until = info.openUntil;
    if (info.free && until != null) {
      return info.freeMinutes == 0
          ? ('Heute frei', 'Du hast gelesen. Deine Apps sind bis morgen früh offen.')
          : ('Frei bis ${clockTime(until)}', 'Du hast gelesen. Deine Apps sind offen.');
    }
    if (until != null) return ('Notausgang bis ${clockTime(until)}', 'Danach heisst es wieder: zuerst lesen.');
    final min = ((info.goalSec - info.readSec) / 60).ceil();
    final time = '${info.readSec > 0 ? 'noch ' : ''}$min ${min == 1 ? 'Minute' : 'Minuten'}';
    final app = info.blockedApp;
    return ('Zuerst lesen', app == null ? 'Lies $time, dann sind deine Apps offen.' : 'Lies $time, dann öffnet sich $app.');
  }

  Future<void> _emergency(BuildContext context) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Notausgang benutzen?', style: serif(22)),
        content: Text('Deine Apps sind 5 Minuten offen. Das geht einmal pro Tag.', style: sans(16)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('5 Minuten öffnen')),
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
                              child: const Text('Bibel aufschlagen'),
                            ),
                          ),
                          for (final r in info.readers)
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton(
                                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                                onPressed: () => lock.openReader(r.id),
                                child: Text('In «${r.name}» lesen'),
                              ),
                            ),
                          const SizedBox(height: 8),
                          if (open && info.blockedApp != null) ...[
                            FilledButton(onPressed: lock.openBlocked, child: Text('${info.blockedApp} öffnen')),
                            TextButton(onPressed: onRead, child: const Text('Weiterlesen')),
                          ] else ...[
                            FilledButton(onPressed: onRead, child: Text(info.position == 0 ? 'Lesen' : 'Weiterlesen')),
                            if (!info.enabled) TextButton(onPressed: onSetup, child: const Text('Sperre einrichten')),
                            if (info.locked && info.emergencyLeft)
                              TextButton(onPressed: () => _emergency(context), child: const Text('Notausgang: 5 Minuten')),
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
                          story.place(verse),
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
