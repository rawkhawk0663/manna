"""Baut assets/bibel/mng aus der Markdown-Fassung der Menge-Bibel.

Aufruf: python3 tool/make_menge.py <Ordner von github.com/renehamburger/Menge-Bibel>

Fussnoten und Zwischentitel werden weggelassen. Die Verse bekommen dieselbe
Zählung wie Schlachter und Luther in Manna (assets/bibel/s51 dient als Mass),
sonst passen Geschichten, Lesezeichen und Wechsel der Übersetzung nicht.
"""
import html, json, pathlib, re, sys

src = pathlib.Path(sys.argv[1]) / 'Bibel'
bible = pathlib.Path(__file__).parent.parent / 'assets/bibel'
out = bible / 'mng'
out.mkdir(parents=True, exist_ok=True)


def clean(s):
    s = re.sub(r'^#.*$', '', s, flags=re.M)
    s = re.sub(r'<sup title.*?</sup>|<span data-param.*?</span>', '', s, flags=re.S)
    s = html.unescape(re.sub(r'<[^>]*>', ' ' if '<blockquote' in s else '', s))
    s = re.sub(r'\s+', ' ', s.replace('*', '')).strip()
    # Menge stellt manchmal Vershälften um und schreibt «a» und «b» davor.
    s = re.sub(r'(?:^|(?<=[.!?] ))[ab] (?=\w)', '', s)
    return re.sub(r' ([,.;:!?])', r'\1', s)


def read(path):
    """Alle Verse als [Kapitel, Vers, Text] in der Zählung der Vorlage."""
    verses, chapter = [], 0
    text = re.sub(r'<sup title.*?</sup>', '', path.read_text('utf-8'), flags=re.S)
    marks = list(re.finditer(r'__(\d+)__|<sup>(\d+)</sup>', text))
    for m, after in zip(marks, marks[1:] + [None]):
        if m[1]:
            chapter = int(m[1])
            continue
        verse, body = int(m[2]), clean(text[m.end():after.start() if after else len(text)])
        if verses and verses[-1][:2] == [chapter, verse]:
            verses[-1][2] += ' ' + body  # Vers in zwei Stücken
        else:
            verses.append([chapter, verse, body])
    return verses


# Buch: Verse der Vorlage, die in Manna zum Vers davor gehören.
JOIN = {8: [(21, 1)], 10: [(22, 44)], 12: [(12, 5)], 63: [(1, 15)]}
# Buch: Verse der Vorlage, die in Manna zwei Verse umfassen.
DOUBLE = {15: {(7, 67): '67–68'}, 46: {(13, 12): '12–13'}}
# Diese Verse fehlen bei Menge, weil sie in den ältesten Handschriften nicht stehen.
MISSING = {40: [(9, 44), (9, 46)], 41: [(17, 36)], 43: [(24, 7)]}
SPLIT = 'O daß du doch den Himmel'  # Jesaja 63,19 enthält auch 64,1

# In der Vorlage leer, unvollständig oder doppelt. Ergänzt nach der Ausgabe von
# CrossWire (GerMenge 1.1), die mit * nach bibleserver.com. Zählung von Manna.
FIX = {
    (1, 22, 3): 'wenn aber die Sonne zur Zeit der Tat über ihm schon aufgegangen war, so soll ein Mord für ihn als vorliegend angenommen werden. Ersatz muß er unbedingt leisten; wenn er nichts besitzt, so soll er zum Ersatz für das von ihm Gestohlene verkauft werden.',
    (1, 35, 19): '[die Prachtkleider für den Dienst im Heiligtum,] die heiligen Kleider für den Priester Aaron und die Kleider seiner Söhne für den Priesterdienst.«',  # *
    (3, 13, 11): '[vom Stamme Joseph] vom Stamme Manasse: Gaddi, der Sohn Susis;',
    (9, 13, 34): '[Absalom aber hatte die Flucht ergriffen.] Als nun der Diener, der Wächter, Ausschau hielt, sah er viele Leute auf dem Wege nach Horonaim den Abhang herabkommen.',
    (10, 7, 18): 'Dann fertigte er die Granatäpfel an, und zwar zwei Reihen von Granatäpfeln aus Erz für das eine Flechtwerk; und ebenso verfertigte er sie für das andere Kapitell.',  # *
    (10, 7, 20): 'und der Granatäpfel waren zweihundert, in Reihen rings um das eine Kapitell; Und Kapitelle waren auf den beiden Säulen auch oberhalb nahe bei dem Wulst, der nach der Seite des Flechtwerks ging.',  # *
    (10, 11, 25): 'und war ein Widersacher Israels, solange Salomo lebte. (So kehrte denn Hadad in seine Heimat zurück,) und das Unheil, das er anrichtete, bestand darin, daß er Israel bedrängte und König über die Edomiter wurde.',  # *
    (15, 3, 26): '[die Tempelhörigen aber wohnten auf dem Ophel,] bis gegenüber dem Wassertor nach Osten zu und dem vorspringenden Turm. –',
    (19, 16, 11): '[Richtige] Waage und Waagschalen sind Gottes Sache; sein Werk sind alle Gewichtstücke im Beutel. –',
    (23, 23, 9): '[Über die Propheten:] Gebrochen ist mir das Herz in der Brust, es zittern mir alle Glieder; mir ist zu Sinn wie einem Trunkenen, wie einem Manne, den der Wein übermannt hat, vor dem HERRN und vor seinen heiligen Worten!',
    (25, 33, 15): 'so daß er das ihm Verpfändete zurückgibt, Geraubtes wiedererstattet und nach den Satzungen wandelt, deren Beobachtung zum Leben führt, so daß er nichts Böses mehr tut, so soll er gewißlich das Leben behalten und nicht sterben:',
    (25, 48, 22): '[Und vom Grundbesitz der Leviten und vom städtischen Grundbesitz an, die mitten zwischen dem liegen, was dem Fürsten gehört, soll alles, was zwischen dem Gebiet von Juda und dem Gebiet von Benjamin liegt, dem Fürsten gehören.]«',  # *
}


def number(book, verses, target):
    """Gibt den Versen die Zählung von [target]."""
    if book == 18:
        return psalms(verses, target)
    if book == 65:  # Offenbarung 12,18 gehört zu 13,1
        i = next(i for i, v in enumerate(verses) if v[:2] == [12, 18])
        verses[i + 1][2] = verses[i][2] + ' ' + verses[i + 1][2]
        del verses[i]
    double = DOUBLE.get(book, {})
    result = []
    for c, v, text in verses:
        if (c, v) in MISSING.get(book, []):
            assert not text
        elif (c, v) in JOIN.get(book, []):
            result[-1] += ' ' + text
        elif book == 22 and (c, v) == (63, 19):
            at = text.index(SPLIT)
            result += [text[:at].strip(), text[at:]]
        else:
            result.append(text)
    second = [(c, v + 1) for c, v in double]
    places = [(c, double.get((c, v), v)) for c, v in target if (c, v) not in MISSING.get(book, []) + second]
    assert len(places) == len(result), (book, len(places), len(result))
    return [[c, v, t] for (c, v), t in zip(places, result)]


def psalms(verses, target):
    """Überschriften zählen in der Vorlage als eigene Verse, in Manna gehören sie zu Vers 1."""
    result = []
    for psalm in range(1, 151):
        texts = [t for c, _, t in verses if c == psalm]
        if psalm == 13:  # Der letzte Vers umfasst zwei
            texts[-1:] = re.split(r' (?=Singen will ich)', texts[-1])
        places = [p for p in target if p[0] == psalm]
        extra = len(texts) - len(places)
        assert 0 <= extra <= 2, (psalm, extra)
        texts = [' '.join(texts[:extra + 1])] + texts[extra + 1:]
        result += [[c, v, t] for (c, v), t in zip(places, texts)]
    return result


files = sorted((src / 'Altes Testament').glob('*.md')) + sorted((src / 'Neues Testament').glob('*.md'))
assert len(files) == 66
for book, path in enumerate(files):
    model = json.loads((bible / f's51/{book + 1:02}.json').read_text('utf-8'))
    target = [(v[0], v[1]) for p in model['parts'] for v in p['verses']]
    chapters = {}
    for v in number(book, read(path), target):
        v[2] = FIX.pop((book, v[0], v[1]), '') or v[2].replace('und sagte: »Nacht bin ich', 'und sagte: »Nackt bin ich')
        assert v[2], (path.stem, v)
        chapters.setdefault(v[0], []).append(v)
    data = {'chapters': True, 'parts': [{'title': '', 'verses': v} for v in chapters.values()]}
    (out / f'{book + 1:02}.json').write_text(json.dumps(data, ensure_ascii=False, separators=(',', ':')), 'utf-8')
assert not FIX, FIX.keys()
