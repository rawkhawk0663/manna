"""Baut assets/bibel/s51 und l12 aus den Textdateien von eBible.org.

Aufruf: python3 tool/make_bibeln.py <deu1951_vpl.txt> <deu1912_vpl.txt>
"""
import json, pathlib, re, sys

NAMES = '''1. Mose,2. Mose,3. Mose,4. Mose,5. Mose,Josua,Richter,Rut,1. Samuel,2. Samuel,1. Könige,2. Könige,
1. Chronik,2. Chronik,Esra,Nehemia,Ester,Hiob,Psalmen,Sprüche,Prediger,Hoheslied,Jesaja,Jeremia,Klagelieder,Hesekiel,
Daniel,Hosea,Joel,Amos,Obadja,Jona,Micha,Nahum,Habakuk,Zefanja,Haggai,Sacharja,Maleachi,Matthäus,Markus,Lukas,Johannes,
Apostelgeschichte,Römer,1. Korinther,2. Korinther,Galater,Epheser,Philipper,Kolosser,1. Thessalonicher,2. Thessalonicher,
1. Timotheus,2. Timotheus,Titus,Philemon,Hebräer,Jakobus,1. Petrus,2. Petrus,1. Johannes,2. Johannes,3. Johannes,Judas,
Offenbarung'''.replace('\n', '').split(',')

# In der Vorlage der Schlachter 1951 fehlen in Hesekiel 20,45 bis 21,32 die
# Versanfänge. Ergänzt nach derselben Ausgabe bei biblegateway.com (SCH1951).
CUT = 'Und |Men|und |und |Da |Und |Men|So |Wei|Und |Und |Und |Abe|Men|Zu |Er |Sch|Den|Und |Auf |Hau|So |Fer|Du |Mac|Den|In |Abe|Dar|Du |so |Zun|Und |wäh|Ste|Und |Du '.split('|')
CUT = dict(zip([(20, v) for v in range(45, 50)] + [(21, v) for v in range(1, 33)], CUT, strict=True))

# Dieser Vers ist in der Vorlage leer, Ergänzung ebenso.
MT_21_44 = 'Und wer auf diesen Stein fällt, der wird zerschmettert werden; auf wen er aber fällt, den wird er zermalmen.'

counts = {}
for folder, source in zip(('s51', 'l12'), sys.argv[1:]):
    out = pathlib.Path(__file__).parent.parent / 'assets/bibel' / folder
    out.mkdir(parents=True, exist_ok=True)
    books = {}
    for line in pathlib.Path(source).read_text('utf-8-sig').splitlines():
        code, chapter, verse, text = re.match(r'(\w+) (\d+):(\d+)\s*(.*)', line).groups()
        # Vermerke zur abweichenden Verszählung, z. B. «[32:1]» oder «(03-2)»
        text = re.sub(r'\[\d+(:\d+)?[a-z]?\]\s*|\(\d+-\d+[a-z]?\)\s*', '', text).strip()
        if folder == 's51' and code == 'EZE':
            text = CUT.get((int(chapter), int(verse)), '') + text
        if folder == 's51' and (code, chapter, verse) == ('MAT', '21', '44'):
            text = text or MT_21_44
        if text:
            books.setdefault(code, {}).setdefault(int(chapter), []).append([int(chapter), int(verse), text])
        else:
            print('leer:', folder, code, chapter, verse)
    # Reihenfolge der Datei = Reihenfolge der Bibel, aber sicher ist sicher
    assert len(books) == 66 and list(books)[0] == 'GEN' and list(books)[39] == 'MAT' and list(books)[65] == 'REV'
    for i, (name, chapters) in enumerate(zip(NAMES, books.values()), 1):
        parts = [{'title': '', 'verses': v} for v in chapters.values()]
        data = {'title': name, 'book': 'Psalm' if name == 'Psalmen' else name, 'chapters': True, 'parts': parts}
        (out / f'{i:02}.json').write_text(json.dumps(data, ensure_ascii=False, separators=(',', ':')), 'utf-8')
        counts.setdefault(name, set()).add(len(chapters))
for n, c in counts.items():
    assert len(c) == 1, (n, c)
    print(f"  Book('{n}', {max(c)}),")
