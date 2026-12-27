#!/usr/bin/env python3
"""Collects screenshot captions from translated listing files into
docs/store/captions.json ({lang: {tagline, cards}}).

  python3 tool/store/merge_captions.py <dir with <lang>.json / <lang>.captions.json>
"""
import json
import pathlib
import sys
import unicodedata


def nfc(s):
    return unicodedata.normalize('NFC', s)


src = pathlib.Path(sys.argv[1])
out = pathlib.Path('docs/store/captions.json')
caps = json.loads(out.read_text()) if out.exists() else {}
for f in sorted(src.glob('*.json')):
    if f.name.startswith('_'):
        continue
    d = json.loads(f.read_text())
    c = d.get('captions')
    if not c:
        continue
    # Non-breaking spaces stay out of the big titles: the fitter splits on spaces.
    cards = [[nfc(a).replace('\u00a0', ' '), nfc(b)] for a, b in c['cards']]
    assert len(cards) == 7, f
    caps[d['lang']] = {'tagline': nfc(c['tagline']), 'cards': cards}
# The early short key is superseded by the store code.
if 'en-US' in caps:
    caps.pop('en', None)
out.write_text(json.dumps(dict(sorted(caps.items())), ensure_ascii=False, indent=1) + '\n')
print(len(caps), 'languages:', ' '.join(sorted(caps)))
