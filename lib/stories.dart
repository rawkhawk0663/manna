import 'bible.dart';
import 'l10n.dart';
import 'stories_english.dart';

enum StoryGroup {
  old('Altes Testament', 'Old Testament'),
  jesus('Jesus', 'Jesus'),
  parables('Gleichnisse', 'Parables'),
  church('Die ersten Christen', 'The first Christians'),
  collections('Sammlungen', 'Collections');

  const StoryGroup(this._german, this._english);
  final String _german;
  final String _english;
  String get label => tr(_german, _english);
}

/// Eine Geschichte: Teile mit ihren Bibelstellen. Der Text kommt aus der
/// gewählten Übersetzung. [slug] steht auch im gespeicherten Fortschritt und
/// darf sich nie ändern, ebenso wenig die Bibelstellen (der Leseplatz zählt Verse). [minutes] prüft ein Test nach.
/// Die englischen Titel stehen in stories_english.dart.
class StoryDef {
  const StoryDef(this.slug, this._title, this.group, this.minutes, this._parts);
  final String slug;
  final String _title;
  final StoryGroup group;
  final int minutes;
  final List<(String, String)> _parts;

  String get title => tr(_title, storiesEnglish[slug]!.$1);

  /// Titel und Bibelstellen der Teile.
  List<(String, String)> get parts =>
      [for (final (i, (title, passages)) in _parts.indexed) (tr(title, storiesEnglish[slug]!.$2[i]), passages)];

  /// Alle Bücher sind im Neuen Testament, also auch in der Volxbibel.
  bool get inNew => passages.every((p) => p.book >= firstNew);

  Iterable<Passage> get passages => _parts.expand((p) => Passage.parse(p.$2));

  /// «1. Mose 37 und 39–45».
  String get source {
    final chapters = <int, List<(int, int)>>{};
    for (final p in passages) {
      final list = chapters[p.book] ??= [];
      if (list.isNotEmpty && p.from.$1 <= list.last.$2 + 1 && p.from.$1 >= list.last.$1) {
        list.last = (list.last.$1, p.to.$1);
      } else {
        list.add((p.from.$1, p.to.$1));
      }
    }
    return [
      for (final MapEntry(:key, :value) in chapters.entries)
        '${books[key].single} ${_list([for (final (a, b) in value) a == b ? '$a' : '$a–$b'])}',
    ].join('; ');
  }

  static String _list(List<String> l) => l.length < 2 ? l.join() : '${l.take(l.length - 1).join(', ')} ${tr('und', 'and')} ${l.last}';
}

StoryDef storyDef(String slug) => stories.firstWhere((s) => s.slug == slug);

/// Die Geschichte nach [slug], die es in dieser Übersetzung gibt.
StoryDef? storyAfter(String slug, Translation t) =>
    stories.skip(stories.indexWhere((s) => s.slug == slug) + 1).where((s) => s.inNew || !t.onlyNew).firstOrNull;

const _o = StoryGroup.old, _j = StoryGroup.jesus, _p = StoryGroup.parables, _c = StoryGroup.church, _s = StoryGroup.collections;

const stories = [
  StoryDef('schoepfung', 'Die Schöpfung', _o, 4, [
    ('Himmel, Meer und Land', '1. Mose 1:1-1:19'),
    ('Alles, was lebt', '1. Mose 1:20-2:3'),
  ]),
  StoryDef('eden', 'Der Garten Eden', _o, 6, [
    ('Der Garten', '1. Mose 2:4-2:25'),
    ('Die Schlange', '1. Mose 3:1-3:24'),
  ]),
  StoryDef('noah', 'Noah', _o, 10, [
    ('Die Arche', '1. Mose 6:5-7:10'),
    ('Die Flut', '1. Mose 7:11-7:24'),
    ('Die Taube', '1. Mose 8:1-8:22'),
    ('Der Bogen in den Wolken', '1. Mose 9:1-9:17'),
  ]),
  StoryDef('babel', 'Der Turm zu Babel', _o, 1, [('Bis an den Himmel', '1. Mose 11:1-11:9')]),
  StoryDef('abraham', 'Abraham', _o, 8, [
    ('Geh in ein Land', '1. Mose 12:1-12:9'),
    ('Zähle die Sterne', '1. Mose 15:1-15:6'),
    ('Drei Gäste', '1. Mose 18:1-18:15; 21:1-21:7'),
    ('Auf dem Berg', '1. Mose 22:1-22:19'),
  ]),
  StoryDef('rebekka', 'Isaak und Rebekka', _o, 9, [
    ('Am Brunnen', '1. Mose 24:1-24:28'),
    ('Willst du mitziehen?', '1. Mose 24:29-24:67'),
  ]),
  StoryDef('jakob', 'Jakob', _o, 16, [
    ('Das Linsengericht', '1. Mose 25:19-25:34'),
    ('Der gestohlene Segen', '1. Mose 27:1-27:45'),
    ('Die Leiter zum Himmel', '1. Mose 28:10-28:22'),
    ('Lea und Rahel', '1. Mose 29:1-29:30'),
    ('Der Kampf in der Nacht', '1. Mose 32:22-33:11'),
  ]),
  StoryDef('josef', 'Josef', _o, 36, [
    ('Der bunte Rock', '1. Mose 37:1-37:36'),
    ('Im Haus des Potifar', '1. Mose 39:1-39:23'),
    ('Träume im Gefängnis', '1. Mose 40:1-40:23'),
    ('Vor dem Pharao', '1. Mose 41:1-41:57'),
    ('Die Brüder kommen', '1. Mose 42:1-42:38'),
    ('Benjamin und der Becher', '1. Mose 43:1-44:34'),
    ('Josef gibt sich zu erkennen', '1. Mose 45:1-45:28'),
  ]),
  StoryDef('mose', 'Mose', _o, 11, [
    ('Das Kästchen im Schilf', '2. Mose 1:8-2:10'),
    ('Flucht nach Midian', '2. Mose 2:11-2:25'),
    ('Der brennende Busch', '2. Mose 3:1-3:22'),
    ('Was hast du in der Hand?', '2. Mose 4:1-4:17'),
  ]),
  StoryDef('auszug', 'Durch das Meer', _o, 9, [
    ('Die letzte Nacht', '2. Mose 12:21-12:42'),
    ('Vom Pharao verfolgt', '2. Mose 13:17-14:14'),
    ('Durch das Meer', '2. Mose 14:15-14:31'),
  ]),
  StoryDef('manna', 'Manna in der Wüste', _o, 6, [
    ('Brot vom Himmel', '2. Mose 16:1-16:21'),
    ('Genug für jeden Tag', '2. Mose 16:22-16:36'),
    ('Wasser aus dem Felsen', '2. Mose 17:1-17:7'),
  ]),
  StoryDef('gebote', 'Die Zehn Gebote', _o, 10, [
    ('Am Berg Sinai', '2. Mose 19:1-19:25'),
    ('Die Zehn Gebote', '2. Mose 20:1-20:21'),
    ('Das goldene Kalb', '2. Mose 32:1-32:20'),
    ('Neue Tafeln', '2. Mose 34:1-34:10'),
  ]),
  StoryDef('jericho', 'Jericho', _o, 8, [
    ('Rahab versteckt die Boten', 'Josua 2:1-2:24'),
    ('Die Mauern fallen', 'Josua 6:1-6:25'),
  ]),
  StoryDef('gideon', 'Gideon', _o, 8, [
    ('Du starker Held', 'Richter 6:11-6:24'),
    ('Das Zeichen mit der Wolle', 'Richter 6:33-6:40'),
    ('Dreihundert Mann', 'Richter 7:1-7:22'),
  ]),
  StoryDef('simson', 'Simson', _o, 13, [
    ('Ein besonderes Kind', 'Richter 13:1-13:25'),
    ('Das Rätsel', 'Richter 14:1-14:20'),
    ('Delila', 'Richter 16:4-16:22'),
    ('Die zwei Säulen', 'Richter 16:23-16:31'),
  ]),
  StoryDef('rut', 'Rut', _o, 13, [
    ('Wo du hingehst', 'Rut 1:1-1:22'),
    ('Auf dem Feld', 'Rut 2:1-2:23'),
    ('Nachts auf der Tenne', 'Rut 3:1-3:18'),
    ('Ein neuer Anfang', 'Rut 4:1-4:17'),
  ]),
  StoryDef('samuel', 'Samuel', _o, 7, [
    ('Hannas Gebet', '1. Samuel 1:1-1:28'),
    ('Die Stimme in der Nacht', '1. Samuel 3:1-3:21'),
  ]),
  StoryDef('david', 'David und Goliat', _o, 11, [
    ('Der Jüngste', '1. Samuel 16:1-16:13'),
    ('Der Riese', '1. Samuel 17:1-17:30'),
    ('Fünf glatte Steine', '1. Samuel 17:31-17:54'),
  ]),
  StoryDef('salomo', 'Salomo', _o, 4, [
    ('Ein Wunsch frei', '1. Könige 3:4-3:15'),
    ('Das weise Urteil', '1. Könige 3:16-3:28'),
  ]),
  StoryDef('elia', 'Elia', _o, 11, [
    ('Die Raben', '1. Könige 17:1-17:24'),
    ('Feuer auf dem Karmel', '1. Könige 18:17-18:46'),
    ('Ein leises Säuseln', '1. Könige 19:1-19:18'),
  ]),
  StoryDef('jona', 'Jona', _o, 7, [
    ('Auf der Flucht', 'Jona 1:1-1:17'),
    ('Im Bauch des Fisches', 'Jona 2:1-2:10'),
    ('Die grosse Stadt', 'Jona 3:1-3:10'),
    ('Unter dem Rizinus', 'Jona 4:1-4:11'),
  ]),
  StoryDef('feuerofen', 'Drei im Feuerofen', _o, 5, [
    ('Das goldene Bild', 'Daniel 3:1-3:18'),
    ('Vier im Feuer', 'Daniel 3:19-3:30'),
  ]),
  StoryDef('daniel', 'Daniel und die Löwen', _o, 5, [
    ('Das Gesetz', 'Daniel 6:1-6:15'),
    ('In der Löwengrube', 'Daniel 6:16-6:28'),
  ]),
  StoryDef('ester', 'Ester', _o, 23, [
    ('Das Fest des Königs', 'Ester 1:1-1:22'),
    ('Die neue Königin', 'Ester 2:1-2:23'),
    ('Hamans Plan', 'Ester 3:1-3:15'),
    ('Für eine Zeit wie diese', 'Ester 4:1-4:17'),
    ('Das erste Gastmahl', 'Ester 5:1-5:14'),
    ('Ehre für Mordechai', 'Ester 6:1-6:14'),
    ('Das zweite Gastmahl', 'Ester 7:1-7:10'),
    ('Die Rettung', 'Ester 8:1-8:17'),
  ]),
  StoryDef('weihnachten', 'Weihnachten', _j, 7, [
    ('Maria und der Engel', 'Lukas 1:26-1:38'),
    ('In der Krippe', 'Lukas 2:1-2:20'),
    ('Der Stern', 'Matthäus 2:1-2:23'),
  ]),
  StoryDef('fischer', 'Die Menschenfischer', _j, 1, [('Volle Netze', 'Lukas 5:1-5:11')]),
  StoryDef('kana', 'Die Hochzeit in Kana', _j, 1, [('Sechs Krüge', 'Johannes 2:1-2:11')]),
  StoryDef('sturm', 'Der Sturm', _j, 2, [
    ('Der Wind legt sich', 'Markus 4:35-4:41'),
    ('Auf dem Wasser', 'Matthäus 14:22-14:33'),
  ]),
  StoryDef('bergpredigt', 'Die Bergpredigt', _j, 13, [
    ('Selig sind', 'Matthäus 5:1-5:16'),
    ('Liebt eure Feinde', 'Matthäus 5:17-5:48'),
    ('Unser Vater', 'Matthäus 6:1-6:18'),
    ('Sorgt euch nicht', 'Matthäus 6:19-6:34'),
    ('Auf Fels gebaut', 'Matthäus 7:1-7:29'),
  ]),
  StoryDef('brote', 'Fünf Brote, zwei Fische', _j, 2, [('Genug für alle', 'Johannes 6:1-6:15')]),
  StoryDef('zachaeus', 'Zachäus', _j, 1, [('Auf dem Baum', 'Lukas 19:1-19:10')]),
  StoryDef('lazarus', 'Lazarus', _j, 4, [
    ('Vier Tage zu spät', 'Johannes 11:1-11:27'),
    ('Komm heraus!', 'Johannes 11:28-11:44'),
  ]),
  StoryDef('kreuz', 'Der Weg zum Kreuz', _j, 13, [
    ('Das letzte Mahl', 'Lukas 22:7-22:38'),
    ('In der Nacht am Ölberg', 'Lukas 22:39-22:53'),
    ('Der Hahn kräht', 'Lukas 22:54-22:71'),
    ('Vor Pilatus', 'Lukas 23:1-23:25'),
    ('Das Kreuz', 'Lukas 23:26-23:56'),
  ]),
  StoryDef('ostern', 'Ostern', _j, 9, [
    ('Das leere Grab', 'Johannes 20:1-20:18'),
    ('Der Weg nach Emmaus', 'Lukas 24:13-24:35'),
    ('Thomas', 'Johannes 20:19-20:31'),
    ('Frühstück am See', 'Johannes 21:1-21:19'),
  ]),
  StoryDef('saemann', 'Der Sämann', _p, 2, [('Vier Böden', 'Markus 4:1-4:20')]),
  StoryDef('samariter', 'Der barmherzige Samariter', _p, 2, [('Wer ist mein Nächster?', 'Lukas 10:25-10:37')]),
  StoryDef('schaf', 'Das verlorene Schaf', _p, 1, [('Gesucht und gefunden', 'Lukas 15:1-15:10')]),
  StoryDef('sohn', 'Der verlorene Sohn', _p, 3, [('Der Weg nach Hause', 'Lukas 15:11-15:32')]),
  StoryDef('pfingsten', 'Pfingsten', _c, 7, [
    ('Zum Himmel', 'Apostelgeschichte 1:1-1:14'),
    ('Wind und Feuer', 'Apostelgeschichte 2:1-2:21'),
    ('Dreitausend', 'Apostelgeschichte 2:22-2:47'),
  ]),
  StoryDef('saulus', 'Saulus sieht das Licht', _c, 3, [('Vor Damaskus', 'Apostelgeschichte 9:1-9:22')]),
  StoryDef('gefaengnis', 'Lieder im Gefängnis', _c, 4, [
    ('Lydia', 'Apostelgeschichte 16:11-16:18'),
    ('Mitternacht', 'Apostelgeschichte 16:19-16:40'),
  ]),
  StoryDef('schiffbruch', 'Schiffbruch', _c, 7, [
    ('Der Sturm kommt', 'Apostelgeschichte 27:1-27:26'),
    ('Alle an Land', 'Apostelgeschichte 27:27-27:44'),
    ('Auf Malta', 'Apostelgeschichte 28:1-28:10'),
  ]),
  StoryDef('trost', 'Trost', _s, 5, [
    ('Der gute Hirte', 'Psalmen 23:1-23:6'),
    ('Woher kommt mir Hilfe?', 'Psalmen 121:1-121:8'),
    ('Fürchte dich nicht', 'Jesaja 43:1-43:7'),
    ('Kommt her zu mir', 'Matthäus 11:28-11:30; Johannes 14:1-14:6; Johannes 14:27-14:27'),
    ('Nichts kann uns scheiden', 'Römer 8:31-8:39'),
    ('Alles neu', 'Offenbarung 21:1-21:7'),
  ]),
  StoryDef('dank', 'Loben und Danken', _s, 5, [
    ('Der Himmel über mir', 'Psalmen 8:1-8:9'),
    ('Die Himmel erzählen', 'Psalmen 19:1-19:14'),
    ('Jauchzet', 'Psalmen 100:1-100:5'),
    ('Vergiss nicht, was er Gutes tat', 'Psalmen 103:1-103:22'),
    ('Alles, was Odem hat', 'Psalmen 150:1-150:6'),
  ]),
  StoryDef('abend', 'Psalmen am Abend', _s, 6, [
    ('Ruhig schlafen', 'Psalmen 4:1-4:8'),
    ('Auf meinem Lager', 'Psalmen 63:1-63:11'),
    ('Unter seinen Flügeln', 'Psalmen 91:1-91:16'),
    ('Mehr als die Wächter', 'Psalmen 130:1-130:8'),
    ('Du kennst mich', 'Psalmen 139:1-139:24'),
  ]),
];
