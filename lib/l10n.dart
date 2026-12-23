import 'package:flutter/widgets.dart';

/// Ist die Oberfläche gerade englisch? Setzt [Lock] nach der Einstellung.
bool english = false;

/// Jeder sichtbare Text steht so im Code: Deutsch, dann Englisch.
String tr(String german, String inEnglish) => english ? inEnglish : german;

/// Einstellung: 0 wie das Handy, 1 Deutsch, 2 Englisch. Handys in einer dritten Sprache bekommen Englisch.
bool isEnglish(int language) => switch (language) {
      1 => false,
      2 => true,
      _ => WidgetsBinding.instance.platformDispatcher.locale.languageCode != 'de',
    };
