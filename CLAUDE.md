# Manna – Hinweise für die Entwicklung

Android-App mit Lesesperre. Der Besitzer programmiert nicht selbst: Änderungen in einfacher Sprache erklären. Plan und Entscheide stehen in `BAUPLAN.md`, nach jeder Etappe nachführen.

- **Sprache:** Oberfläche und Kommentare Deutsch, Schweizer Schreibweise («ss», Guillemets). Der Bibeltext bleibt im Wortlaut («daß»). Bezeichner im Code Englisch.
- **Aufbau:** Flutter für die Oberfläche (`lib/`), Kotlin für die Sperre (`android/app/src/main/kotlin/app/manna/manna/`). Regeln nur in `LockRules.kt` (ohne Android, mit Tests); Dart zeigt nur, was `state()` meldet.
- **Sperre:** `LockService` liest die Nutzungsdaten (`UsageStatsManager`) und startet `MainActivity`, wenn eine gesperrte App vorne ist. Das geht dank der Freigabe «Über anderen Apps einblenden» auch aus dem Hintergrund. Bewusst kein Bedienungshilfen-Dienst.
- **Kein Internet:** Die App hat die Berechtigung nicht. So lassen.
- **Bibeltexte:** nur gemeinfreie oder frei lizenzierte Übersetzungen, mit Quellenangabe. `assets/bibel/` wird erzeugt (`tool/make_bibeln.py`, `tool/make_volxbibel.py`), nie von Hand ändern. `s51`, `l12`, `volx` = Übersetzung, Dateiname = Nummer des Buchs (01 bis 66). Die Volxbibel ist nur nicht-kommerziell erlaubt.
- **Geschichten:** `lib/stories.dart` nennt nur Bibelstellen, der Text kommt aus der gewählten Übersetzung (`Story.compose`). Kennung `jona` (Schlachter), `jona@l12`, `jona@volx`. Kennungen und Stellen bestehender Geschichten nie ändern, sonst stimmt der gespeicherte Leseplatz nicht mehr. Neue Geschichte: Eintrag dort und eine Landschaft mit derselben Kennung in `lib/scenes.dart` (Tests prüfen Stellen, Lesezeit und Kontrast).
- **Landschaften:** `scenes` beschreibt Farben, Gelände und ein Motiv als SVG-Pfade; `ScenePainter` zeichnet alles, etwa 15 Bilder pro Sekunde. `isStill` entscheidet über Stillstand (Stromsparen, reduzierte Animationen, Einstellung `motion`). Ein Test verlangt, dass sich jede Landschaft sichtbar bewegt.
- **Leseplatz und Fortschritt:** im Android-Teil (`LockStore`: `position/<Kennung>`, `text/<Geschichte>`, `done`). Der Schlüssel `position` (Josef) stammt aus 0.1.2 und bleibt.
- **Andere Bibel-Apps:** `LockService.countReader` zählt über `ReaderClock` die Zeit, solange eine App aus `readers` vorne ist. Grundwert `LockRules.BIBLE_APPS`.
- **Lesezeichen:** `lib/marks.dart`, gespeichert als «l12/43:3:16». **Suche:** `lib/search.dart`, lädt eine Übersetzung im Hintergrund und vergleicht vereinfachten Text (ß = ss, ph = f, th = t).
- **Farben:** `context.ink` usw. wechseln mit hell und dunkel, `MannaColors` sind fest.
- **Gestaltung:** weiss, Petrol `#0E4A57`, Bändchen `#C4164F`; Literata und Hanken Grotesk. Farbe kommt aus den Landschaften. Animationen langsam und ruhig.
- **Bau:** Jeder Push auf `main` prüft, probiert die Sperre auf einem Emulator (`tool/check_lock.sh`) und erstellt ein Release mit `Manna.apk` für Obtainium. Version = `VERSION_PREFIX` + Build-Nummer. Signiert mit `MANNA_KEYSTORE`/`MANNA_KEYSTORE_PASSWORD` (Geheimnisse); den Schlüssel nie wechseln, sonst gehen keine Updates.
- **Prüfen:** `flutter analyze`, `flutter test` (Bildschirmfotos: `MANNA_SHOTS=<Ordner> flutter test`), `cd android && ./gradlew :app:testDebugUnitTest`.
