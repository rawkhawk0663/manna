import 'package:flutter/material.dart';

import 'lock.dart';
import 'scenes.dart';
import 'theme.dart';
import 'widgets.dart';

/// Darstellung beim Lesen: Ansicht, Schriftgrösse, hell oder dunkel.
Future<void> showLookSheet(BuildContext context, Lock lock) => showModalBottomSheet<void>(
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
                _row(context, 'Ansicht', [
                  Choice(label: 'Vers für Vers', on: !info.wholeChapter, onTap: () => lock.look(wholeChapter: false)),
                  Choice(label: 'Ganzes Kapitel', on: info.wholeChapter, onTap: () => lock.look(wholeChapter: true)),
                ]),
                _row(context, 'Schriftgrösse', [
                  for (final (i, name) in const ['Klein', 'Normal', 'Gross', 'Sehr gross'].indexed)
                    Choice(label: name, on: info.textSize == i, onTap: () => lock.look(textSize: i)),
                ]),
                _row(context, 'Hell oder dunkel', [
                  for (final (i, name) in const ['Wie das Handy', 'Hell', 'Dunkel'].indexed)
                    Choice(label: name, on: info.theme == i, onTap: () => lock.look(theme: i)),
                ]),
                _row(context, 'Bewegte Landschaften', [
                  for (final (i, name) in const ['Wie das Handy', 'Immer', 'Nie'].indexed)
                    Choice(label: name, on: info.motion == i, onTap: () => lock.look(motion: i)),
                ]),
                if (info.motion == 0 && isStill(context, info))
                  Text(
                    info.powerSave
                        ? 'Gerade stehen sie still, weil dein Handy Strom spart.'
                        : 'Gerade stehen sie still, weil dein Handy Animationen reduziert.',
                    style: sans(15, color: context.muted),
                  ),
              ],
            ),
          ),
        ),
      ),
    );

Widget _row(BuildContext context, String title, List<Widget> choices) => Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: sans(17, strong: true, color: context.ink)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 4, children: choices),
        ],
      ),
    );
