"""Baut assets/bibel/volx aus den offiziellen Volxbibel-Daten.

Aufruf: python3 tool/make_volxbibel.py <Ordner von github.com/volxbibel/data>

Weggelassen werden Fussnoten mit ihren Zeichen und zweite Fassungen eines
Verses («Oder anders übersetzt»). Der übrige Wortlaut bleibt.
"""
import json, pathlib, re, sys
import xml.etree.ElementTree as ET

src = pathlib.Path(sys.argv[1])
out = pathlib.Path(__file__).parent.parent / 'assets/bibel/volx'
out.mkdir(parents=True, exist_ok=True)

FIXES = {'Esdauerte': 'Es dauerte', '─': '–'}  # Tippfehler der Vorlage


def clean(s):
    s = re.sub(r'\(\*+\d*\*?\)|\*', '', s).replace("''", '')
    for a, b in FIXES.items():
        s = s.replace(a, b)
    return re.sub(r'\s+', ' ', s).strip()


for f in sorted((src / 'volxbibel30/xml2').glob('*.xml')):
    book = ET.parse(f).getroot().find('Buch')
    name = re.sub(r'^(\d)\.', r'\1. ', book.findtext('Titel').strip())
    parts = []
    for chapter in book.iter('Kapitel'):
        number = int(chapter.findtext('Kapitelziffer'))
        seen = set()
        for section in chapter.iter('Abschnitt'):
            verses = []
            for v in section.iter('Vers'):
                span = [int(n) for n in v.findtext('Versziffer').split('/')]
                if seen & set(range(span[0], span[-1] + 1)):
                    continue  # zweite Fassung
                seen |= set(range(span[0], span[-1] + 1))
                text = clean(''.join(v.find('Verstext').itertext()))
                verses.append([number, '–'.join(map(str, span)), text])
            if verses:
                parts.append({'title': clean(section.findtext('Us1') or ''), 'verses': verses})
    # Gruss am Schluss eines Briefs («Euer Paulus»)
    for end in book.iter('Ausnahme'):
        greeting = clean(end.text or '')
        if greeting and not greeting.startswith('Oder'):
            parts[-1]['verses'][-1][2] += ' ' + greeting
    data = {'title': name, 'book': name, 'chapters': True, 'parts': parts}
    (out / f'{int(f.name[:2]) + 39}.json').write_text(json.dumps(data, ensure_ascii=False, separators=(',', ':')), 'utf-8')

(out / 'LIZENZ.txt').write_text((src / 'LICENSE.txt').read_text('latin-1').replace('\r\n', '\n'), 'utf-8')
