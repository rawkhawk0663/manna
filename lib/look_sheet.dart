import 'package:flutter/material.dart';

import 'bible.dart';
import 'l10n.dart';
import 'lock.dart';
import 'scenes.dart';
import 'theme.dart';
import 'widgets.dart';

/// Darstellung beim Lesen: Übersetzung, Ansicht, Schriftgrösse, hell oder dunkel.
Future<void> showLookSheet(BuildContext context, Lock lock, {required bool withNewOnly, required ValueChanged<Translation> onTranslation}) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => ValueListenableBuilder(
        valueListenable: lock,
        builder: (context, info, _) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _title(context, tr('Übersetzung', 'Translation')),
                TranslationRow(chosen: Translation.of(info.story), withNewOnly: withNewOnly, onChoose: onTranslation),
                const SizedBox(height: 20),
                _row(context, tr('Ansicht', 'View'), [
                  Choice(label: tr('Vers für Vers', 'Verse by verse'), on: !info.wholeChapter, onTap: () => lock.look(wholeChapter: false)),
                  Choice(label: tr('Ganzes Kapitel', 'Whole chapter'), on: info.wholeChapter, onTap: () => lock.look(wholeChapter: true)),
                ]),
                _row(context, tr('Schriftgrösse', 'Text size'), [
                  for (final (i, name) in [tr('Klein', 'Small'), tr('Normal', 'Normal'), tr('Gross', 'Large'), tr('Sehr gross', 'Very large')].indexed)
                    Choice(label: name, on: info.textSize == i, onTap: () => lock.look(textSize: i)),
                ]),
                _row(context, tr('Hell oder dunkel', 'Light or dark'), [
                  for (final (i, name) in [tr('Wie das Handy', 'Same as phone'), tr('Hell', 'Light'), tr('Dunkel', 'Dark')].indexed)
                    Choice(label: name, on: info.theme == i, onTap: () => lock.look(theme: i)),
                ]),
                _row(context, tr('Bewegte Landschaften', 'Moving landscapes'), [
                  for (final (i, name) in [tr('Wie das Handy', 'Same as phone'), tr('Immer', 'Always'), tr('Nie', 'Never')].indexed)
                    Choice(label: name, on: info.motion == i, onTap: () => lock.look(motion: i)),
                ]),
                if (info.motion == 0 && isStill(context, info))
                  Text(
                    info.powerSave
                        ? tr('Gerade stehen sie still, weil dein Handy Strom spart.', 'They are still right now because your phone is saving power.')
                        : tr('Gerade stehen sie still, weil dein Handy Animationen reduziert.', 'They are still right now because your phone reduces animations.'),
                    style: sans(15, color: context.muted),
                  ),
              ],
            ),
          ),
        ),
      ),
    );

Widget _title(BuildContext context, String title) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(title, style: sans(17, strong: true, color: context.ink)),
    );

Widget _row(BuildContext context, String title, List<Widget> choices) => Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _title(context, title),
          Wrap(spacing: 8, runSpacing: 4, children: choices),
        ],
      ),
    );
