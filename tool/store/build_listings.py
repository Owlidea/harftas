#!/usr/bin/env python3
"""All store listing text in one file: docs/store/listing_all.json.

Sources: docs/store/listing.json (the first 20 App Store locales, from
translations.py) and docs/store/l10n/<lang>.json (the other languages, one
file each). Checks the store limits and the listing rules (no 'video', the
three word languages named). Run: python3 tool/store/build_listings.py
"""
import json
import pathlib
import unicodedata

ROOT = pathlib.Path(__file__).resolve().parents[2]
base = json.loads((ROOT / 'docs/store/listing.json').read_text())['locales']
out = {}
for lang, v in base.items():
    out[lang] = {k: v[k] for k in ('name', 'subtitle', 'promotionalText', 'keywords', 'description', 'whatsNew')}
for f in sorted((ROOT / 'docs/store/l10n').glob('*.json')):
    if f.name.endswith('.captions.json'):
        continue
    v = json.loads(f.read_text())
    out[v['lang']] = {k: v[k] for k in ('name', 'subtitle', 'promotionalText', 'keywords', 'description', 'whatsNew', 'playShort')}
problems = []
for lang, v in out.items():
    for k in v:
        v[k] = unicodedata.normalize('NFC', v[k]).strip()
    lim = {'name': 30, 'subtitle': 30, 'promotionalText': 170, 'description': 4000, 'whatsNew': 4000, 'playShort': 80}
    for k, n in lim.items():
        if k in v and len(v[k]) > n:
            problems.append(f'{lang} {k} {len(v[k])}>{n}')
    if len(v['keywords']) > 100:  # Apple counts characters
        problems.append(f"{lang} keywords {len(v['keywords'])} chars")
    if 'video' in (v['description'] + v['promotionalText'] + v['whatsNew']).lower():
        problems.append(f'{lang} says video')
(ROOT / 'docs/store/listing_all.json').write_text(json.dumps({'_note': __doc__.strip().splitlines()[0], 'locales': out}, ensure_ascii=False, indent=1))
print(len(out), 'languages;', 'problems:', problems or 'none')
