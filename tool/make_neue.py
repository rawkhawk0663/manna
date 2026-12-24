"""Baut assets/bibel/neu aus der NeÜ bibel.heute von Karl-Heinz Vanheiden.

Aufruf: python3 -I tool/make_neue.py <Ordner mit den Seiten von neue.derbibelvertrauen.de>

Mit Erlaubnis des Übersetzers, unter seinen Bedingungen: Der Text bleibt
unverändert, Vorwort, Einleitungen und alle Fussnoten gehören dazu. Darum
behält er auch seine eigene Verszählung. Wo sie von der in Manna (s51)
abweicht, steht unter «s» die Stelle in Manna. Am Schluss vergleicht das
Skript jedes Buch Zeichen für Zeichen mit der Vorlage.

Ein Vers: [Kapitel, Vers, Text, {"s": [von, bis], "p": Kapitel, unter dem er
steht, "n": Fussnoten}]. Im Text stehen <i> und <b> für kursiv und fett.
"""
import html, json, pathlib, re, sys

src = pathlib.Path(sys.argv[1])
bible = pathlib.Path(__file__).parent.parent / 'assets/bibel'
out = bible / 'neu'
out.mkdir(parents=True, exist_ok=True)

FILES = ('1mo 2mo 3mo 4mo 5mo jos ri rut 1sam 2sam 1koe 2koe 1chr 2chr esra neh est hiob ps spr pred hl jes jer '
         'kla hes dan hos joel amos obadja jona mi nah hab zef hag sach mal mt mk lk jo apg roe 1kor 2kor gal eph '
         'phil kol 1thes 2thes 1tim 2tim tit phm hebr jak 1pt 2pt 1jo 2jo 3jo jud off').split()

# Buch: Verse, die in Manna zum Vers davor gehören.
JOIN = {8: [(21, 1)], 10: [(22, 44)], 12: [(12, 5)], 63: [(1, 15)]}
# Buch: Verse, die in Manna schon zum nächsten Vers gehören.
NEXT = {3: [(25, 19)], 65: [(12, 18)]}
# Buch: Verse, die in Manna zwei Verse umfassen.
DOUBLE = {15: [(7, 67)], 18: [(13, 6)], 43: [(19, 40)], 46: [(13, 12)]}

TOKEN = re.compile(
    r'<(?P<h>h[234])[^>]*>(?P<title>.*?)</(?P=h)>'
    r'|<p class="u3"[^>]*>(?P<broken>[^<]*)</h3>'  # Offenbarung 4, in der Vorlage falsch ausgezeichnet
    r'|<span class="u2">(?P<letter>.*?)</span>'
    r'|<div class="fn">(?P<note>.*?)</div>'
    r'|<a href="#top"><span class="kap">/(?P<chapter>\d+)\\</span></a>'
    r'|<span class="vers"[^>]*>\s*\(?(?:(?P<c>\d+),)?(?P<v>\d+)\)?\s*</span>', re.S)


def markup(s):
    """Nur <i>, <b> und Zeilenumbrüche bleiben von der Formatierung."""
    s = re.sub(r'[ \t\r\n]+', ' ', s)
    s = re.sub(r'</p> ?(<p[^>]*>)? ?|</?br ?/?> ?', '\n', s)
    s = re.sub(r'<(/?)(?:em|i)>', r'{\1i}', s)
    s = re.sub(r'<(/?)b>', r'{\1b}', s)
    s = html.unescape(re.sub(r'<[^>]*>', '', s))
    assert '<' not in s and '>' not in s, s
    s = re.sub(r'\{(/?[ib])\}', r'<\1>', s)
    s = re.sub(r'<([ib])></\1>', '', re.sub(r' *\n[ \n]*', '\n', s))
    return re.sub(r' +', ' ', s).strip(' \n\xa0')


def bare(s):
    """Nur die Zeichen, zum Vergleichen."""
    return re.sub(r'\s+', '', html.unescape(re.sub(r'<[^>]*>', '', s)))


def read(name):
    page = (src / f'{name}.html').read_text('utf-8-sig')
    title = markup(re.search(r'<h1>(.*?)</h1>', page, re.S)[1])
    first = re.search(r'<h[234]|<a href="#top"><span class="kap"|<span class="vers"', page).start()
    intro = [['h', title]]
    for m in re.finditer(r'<(div|p) class="(u0|e|u1)">(.*?)</\1>', page[:first], re.S):
        intro.append([{'u0': 'h', 'e': 'p', 'u1': 'p'}[m[2]], markup(m[3])])
    body = page[first:page.rindex('<hr>', 0, page.rindex('id="u"'))]

    parts, over, verses = [], [], []
    chapter, fresh, at = 0, True, 0
    letters = None

    def text(s):
        s = markup(s)
        if not s:
            return
        if verses[-1]['text'] and not fresh:  # nach einer Fussnote geht es weiter
            verses[-1]['text'] += '\n' + s
            return
        # Ein Zwischentitel oder neues Kapitel mitten im Vers: zweites Stück
        if fresh:
            add(verses[-1]['c'], verses[-1]['v'])
        verses[-1]['text'] = s

    def add(c, v):
        nonlocal fresh, over
        if fresh and over:
            parts.append({'over': [t for t in over[:-1]], 'title': over[-1], 'verses': []})
            over = []
        if not parts:  # kurze Briefe ohne Zwischentitel
            parts.append({'over': [], 'title': '', 'verses': []})
        fresh = False
        verses.append({'c': c, 'v': v, 'p': chapter, 'text': '', 'notes': []})
        parts[-1]['verses'].append(verses[-1])

    for m in TOKEN.finditer(body):
        text(body[at:m.start()])
        at = m.end()
        if m['h'] or m['letter'] or m['broken']:
            fresh = True
            over.append(markup(m['title'] or m['letter'] or m['broken']))
        elif m['note']:
            note = markup(m['note'])
            # «1,3: …», zweimal für ein ganzes Kapitel «Psalm 119: …»
            head = re.match(r'(?:(\d+),(\d+)|(?:Psalm|Hesekiel) (\d+):)', re.sub('<[^>]*>', '', note))
            c, v = (int(head[3]), 1) if head[3] else (int(head[1]), int(head[2]))
            same = [x for x in verses if (x['c'], x['v']) == (c, v)]
            if not same:
                print('Fussnote ohne Vers:', name, note[:60])
                same = verses[-1:]
            same[-1]['notes'].append(note)
        elif m['chapter']:
            chapter = int(m['chapter'])
            fresh = True
        else:
            add(int(m['c'] or chapter), int(m['v']))
    text(body[at:])
    assert not over, over
    # Kursives über mehrere Verse: in jedem Vers schliessen und neu öffnen
    open_ = ''
    for x in verses:
        x['text'] = open_ + x['text']
        open_ = ''.join(f'<{t}>' for t in 'ib' if x['text'].count(f'<{t}>') > x['text'].count(f'</{t}>'))
        x['text'] += open_[::-1].translate(str.maketrans('<>', '><')).replace('<', '</') if open_ else ''
        x['text'] = re.sub(r'<([ib])></\1>', '', x['text'])

    # Nichts verloren, nichts verändert
    mine = bare(''.join(t for _, t in intro))
    for part in parts:
        mine += bare(''.join(part['over']) + part['title']) + ''.join(bare(x['text']) for x in part['verses'])
    theirs = re.sub(r'<div class="fn">.*?</div>|<a href="#top">.*?</a>|<span class="vers".*?</span>', '', page[page.index('<h1>'):first] + body, flags=re.S)
    theirs = re.sub(r'(</h1>).*?(?=<(?:p|div) class="u0")', r'\1', theirs, flags=re.S)
    theirs = bare(theirs)
    if mine != theirs:
        i = next((i for i, (a, b) in enumerate(zip(mine, theirs)) if a != b), min(len(mine), len(theirs)))
        sys.exit(f'{name} weicht ab:\n  {mine[max(0, i - 50):i + 50]}\n  {theirs[max(0, i - 50):i + 50]}')
    notes = re.findall(r'<div class="fn">(.*?)</div>', body, re.S)
    assert sorted(map(bare, notes)) == sorted(bare(n) for x in verses for n in x['notes']), name
    return intro, parts, verses


def place(book, verses):
    """Sagt zu jedem Vers, wo er in der Zählung von Manna steht."""
    model = json.loads((bible / f's51/{book + 1:02}.json').read_text('utf-8'))
    target = [(v[0], v[1]) for p in model['parts'] for v in p['verses']]
    own = list(dict.fromkeys((x['c'], x['v']) for x in verses))
    where, i = {}, 0

    def take(o, n=1):
        nonlocal i
        where[o] = [list(target[i]), list(target[i + n - 1])]
        i += n

    for c in dict.fromkeys(c for c, _ in own) if book == 18 else [0]:
        these = [o for o in own if book != 18 or o[0] == c]
        extra = 0
        if book == 18:  # Psalmen: Überschriften zählen hier als eigene Verse
            extra = len(these) + (c == 13) - sum(t[0] == c for t in target)
            assert 0 <= extra <= 2, (c, extra)
        for n, o in enumerate(these):
            if n < extra or o in NEXT.get(book, []):
                where[o] = [list(target[i])] * 2
            elif o in JOIN.get(book, []):
                where[o] = where[these[n - 1]]
            else:
                assert i < len(target), (book, o)
                take(o, 2 if o in DOUBLE.get(book, []) else 1)
    assert i == len(target), (book, i, len(target))
    for x in verses:
        x['s'] = where[x['c'], x['v']]
    if book == 22:  # Jesaja 63,19 enthält auch 64,1
        a, b = [x for x in verses if (x['c'], x['v']) == (63, 19)]
        a['s'], b['s'] = [[63, 19]] * 2, [[64, 1]] * 2


if __name__ == '__main__':
    DOUBLE[22] = [(63, 19)]
    total = 0
    for book, name in enumerate(FILES):
        intro, parts, verses = read(name)
        place(book, verses)
        data = {'chapters': True, 'intro': intro, 'parts': []}
        for p in parts:
            rows = []
            for x in p['verses']:
                more = {}
                if x['s'] != [[x['c'], x['v']]] * 2:
                    more['s'] = x['s']
                if x['p'] != x['c']:
                    more['p'] = x['p']
                if x['notes']:
                    more['n'] = x['notes']
                assert x['text'], (name, x)
                rows.append([x['c'], x['v'], x['text']] + ([more] if more else []))
            data['parts'].append({'title': p['title'], **({'over': p['over']} if p['over'] else {}), 'verses': rows})
        total += sum(len(x['notes']) for x in verses)
        (out / f'{book + 1:02}.json').write_text(json.dumps(data, ensure_ascii=False, separators=(',', ':')), 'utf-8')

    page = (src / 'index.html').read_text('utf-8-sig')
    page = page[page.index('<h3>Vorwort'):page.index('<div align="right">')]
    items = []
    for m in re.finditer(r'<(h[34]|p|div)(?: [^>]*)?>(.*?)</\1>', page, re.S):
        body = markup(re.sub(r'<a href="#vorwort">.*?</a>', '', m[2], flags=re.S))
        if body:
            items.append(['h' if m[1][0] == 'h' else 'p', body])
    whole = re.sub(r'<ul>.*?(?=<p>)|<a href="#vorwort">.*?</a>', '', page, flags=re.S)
    assert bare(''.join(t for _, t in items)) == bare(whole)
    items.append(['p', 'Karl-Heinz Vanheiden'])
    (out / 'vorwort.json').write_text(json.dumps(items, ensure_ascii=False, indent=1), 'utf-8')
    print(total, 'Fussnoten,', len(items), 'Absätze im Vorwort')
