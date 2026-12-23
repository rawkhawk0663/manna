import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'bible.dart';
import 'l10n.dart';
import 'lock.dart';
import 'scenes.dart';
import 'stories.dart';
import 'story.dart';
import 'theme.dart';
import 'widgets.dart';

/// Wo es in [story] weitergeht, auch wenn man sie zuletzt in einer anderen
/// Übersetzung gelesen hat. Fertige Geschichten beginnen von vorne.
Future<int> resume(LockInfo info, Story story) async {
  final place = info.placeIn(slugOf(story.id));
  if (place == null) return 0;
  final old = place.id == story.id ? story : await Story.load(place.id);
  if (place.verse >= old.verses.length - 1) return 0;
  return old == story ? place.verse : story.find(old.verses[place.verse]);
}

/// Alle Geschichten, nach Gruppen.
class StoriesPage extends StatefulWidget {
  const StoriesPage({super.key, required this.info, required this.current, required this.onOpen});
  final LockInfo info;
  final String current;
  final ValueChanged<StoryDef> onOpen;

  @override
  State<StoriesPage> createState() => _StoriesPageState();
}

class _StoriesPageState extends State<StoriesPage> {
  late StoryGroup _group = bookOf(widget.current) < 0 ? storyDef(slugOf(widget.current)).group : StoryGroup.old;

  @override
  Widget build(BuildContext context) => SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
              child: Text(tr('Geschichten', 'Stories'), style: serif(34, color: context.ink)),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                spacing: 8,
                children: [
                  for (final g in StoryGroup.values)
                    Choice(label: g.label, on: g == _group, onTap: () => setState(() => _group = g)),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView(
                key: ValueKey(_group),
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                children: [
                  for (final s in stories.where((s) => s.group == _group))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _StoryTile(def: s, info: widget.info, onTap: () => widget.onOpen(s)),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
}

class _StoryTile extends StatelessWidget {
  const _StoryTile({required this.def, required this.info, required this.onTap});
  final StoryDef def;
  final LockInfo info;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final read = [for (var i = 0; i < def.parts.length; i++) info.hasRead(def.slug, i)].where((r) => r).length;
    return Semantics(
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: ColoredBox(
            color: context.mist,
            child: Column(
              children: [
                // In der Liste stehen die Bilder still, das hält das Scrollen flüssig.
                SizedBox(height: 104, child: SceneView(scenes[def.slug]!, still: true)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                  child: Row(
                    children: [
                      Expanded(child: Text(def.title, style: sans(18, strong: true, color: context.ink))),
                      const SizedBox(width: 12),
                      Text(
                        read > 0 && read < def.parts.length ? tr('$read von ${def.parts.length} gelesen', '$read of ${def.parts.length} read') : '${def.minutes} ${tr('Min', 'min')}',
                        style: sans(15, color: context.muted),
                      ),
                      if (read == def.parts.length) ...[const SizedBox(width: 10), const ReadCheck(true)],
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
}

/// Eine Geschichte mit ihren Teilen.
class StoryPage extends StatefulWidget {
  const StoryPage({super.key, required this.lock, required this.def, required this.current, required this.onOpen});
  final Lock lock;
  final StoryDef def;

  /// Was gerade gelesen wird. Neue Geschichten beginnen in dieser Übersetzung.
  final String current;
  final void Function(Story story, int verse) onOpen;

  @override
  State<StoryPage> createState() => _StoryPageState();
}

class _StoryPageState extends State<StoryPage> {
  late Translation _translation;
  Story? _story;
  int _at = 0;

  @override
  void initState() {
    super.initState();
    final last = Translation.of(widget.lock.value.placeIn(widget.def.slug)?.id ?? widget.current);
    final t = last.inEnglish == english ? last : Translation.of(widget.current).matching;
    _choose(t.onlyNew && !widget.def.inNew ? Translation.schlachter : t);
  }

  Future<void> _choose(Translation t) async {
    _translation = t;
    final story = await Story.load(storyId(t, widget.def.slug));
    final at = await resume(widget.lock.value, story);
    if (!mounted || _translation != t) return;
    setState(() {
      _story = story;
      _at = at;
    });
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: widget.lock,
        builder: (context, info, _) {
          final def = widget.def, story = _story;
          final top = MediaQuery.viewPaddingOf(context).top;
          final done = [for (var i = 0; i < def.parts.length; i++) info.hasRead(def.slug, i)];
          final here = story?.verses[_at].part ?? 0;
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle.light,
            child: Scaffold(
              body: Stack(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ColoredBox(
                        color: Color(scenes[def.slug]!.sky),
                        child: Padding(
                          padding: EdgeInsets.only(top: top),
                          child: SizedBox(height: 170, child: SceneView(scenes[def.slug]!, still: isStill(context, info))),
                        ),
                      ),
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(right: 40),
                              child: Text(def.title, style: serif(30, color: context.ink)),
                            ),
                            const SizedBox(height: 4),
                            Padding(
                              padding: const EdgeInsets.only(right: 40),
                              child: Text(def.source, style: sans(15, color: context.muted)),
                            ),
                            const SizedBox(height: 12),
                            TranslationRow(
                              chosen: _translation,
                              withNewOnly: def.inNew,
                              onChoose: (t) => setState(() {
                                _choose(t);
                              }),
                            ),
                            const SizedBox(height: 8),
                            for (final (i, (title, _)) in def.parts.indexed) ...[
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                horizontalTitleGap: 12,
                                leading: ReadCheck(done[i]),
                                minTileHeight: 56,
                                title: Text(title, style: sans(18, strong: i == here && !done[i], color: context.ink)),
                                trailing: Text(
                                  story == null ? '' : '${story.minutes(i)} ${tr('Min', 'min')}',
                                  style: sans(15, color: context.muted),
                                ),
                                onTap: story == null
                                    ? null
                                    : () => widget.onOpen(story, i == here && !done[i] ? _at : story.partStart(i)),
                              ),
                              const Divider(),
                            ],
                          ],
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.fromLTRB(24, 8, 24, 16 + MediaQuery.viewPaddingOf(context).bottom),
                        child: FilledButton(
                          onPressed: story == null ? null : () => widget.onOpen(story, _at),
                          child: Text(_at > 0 ? tr('Weiterlesen', 'Continue') : (done.contains(false) ? tr('Lesen', 'Read') : tr('Nochmals lesen', 'Read again'))),
                        ),
                      ),
                    ],
                  ),
                  Ribbon(progress: info.progress),
                  Positioned(
                    left: 4,
                    top: top + 4,
                    child: IconButton(
                      icon: const Icon(Icons.arrow_back, color: Colors.white),
                      tooltip: tr('Zurück', 'Back'),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
}
