"""Baut assets/bibel/bsb, web und kjv aus den Textdateien von eBible.org.

Aufruf: python3 tool/make_english.py <engbsb_vpl.txt> <engwebp_vpl.txt> <eng-kjv2006_vpl.txt>
"""
import json, pathlib, re, sys

for folder, source in zip(('bsb', 'web', 'kjv'), sys.argv[1:], strict=True):
    out = pathlib.Path(__file__).parent.parent / 'assets/bibel' / folder
    out.mkdir(parents=True, exist_ok=True)
    books = {}
    for line in pathlib.Path(source).read_text('utf-8-sig').splitlines():
        code, chapter, verse, text = re.match(r'(\w+) (\d+):(\d+)\s*(.*)', line).groups()
        # Absatzzeichen und die Klammern um Wörter, die im Druck kursiv stehen
        text = re.sub(r'\s+', ' ', re.sub(r'[¶\[\]]', '', text)).strip()
        if text:
            books.setdefault(code, {}).setdefault(int(chapter), []).append([int(chapter), int(verse), text])
    assert len(books) == 66 and list(books)[0] == 'GEN' and list(books)[39] == 'MAT' and list(books)[65] == 'REV'
    for i, chapters in enumerate(books.values(), 1):
        data = {'chapters': True, 'parts': [{'title': '', 'verses': v} for v in chapters.values()]}
        (out / f'{i:02}.json').write_text(json.dumps(data, ensure_ascii=False, separators=(',', ':')), 'utf-8')
