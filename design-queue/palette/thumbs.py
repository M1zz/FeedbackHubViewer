# -*- coding: utf-8 -*-
import json, subprocess, os, glob, unicodedata
ROOT = '/Users/hyunholee/Documents/workspace/Auto'
S = '/private/tmp/claude-501/-Users-hyunholee-Documents-workspace-Auto/81ea7f04-6e3a-4443-9fdf-a02958b4de30/scratchpad/mock/thumbs'
os.makedirs(S, exist_ok=True)
apps = json.load(open(os.path.join(os.path.dirname(__file__), 'palettes.json')))
dirs = {'StickyPresenter 리모컨': 'StickyPresenter'}
BAD = ['ipad', 'watch', 'mac', 'header', 'search', 'creative', 'marketing', 'vision', 'duo', 'frame', 'icon', 'appletv', 'iap']
res = {}
for name in apps:
    d = os.path.join(ROOT, dirs.get(name, name))
    allp = [unicodedata.normalize('NFC', p) for p in glob.glob(d + '/**/*.png', recursive=True)]
    allp = [p for p in allp if '/build/' not in p and 'DerivedData' not in p]
    ko = [p for p in allp if '/ko/' in p and 'screenshot' in p.lower()]
    c = sorted(p for p in ko if not any(x in p.lower() for x in BAD))
    if not c:
        c = sorted(p for p in ko if not any(x in p.lower() for x in ['ipad', 'watch', 'mac', 'vision', 'icon', 'header', 'search']))
    if not c:
        res[name] = None; continue
    out = os.path.join(S, name + '.jpg')
    subprocess.run(['sips', '-s', 'format', 'jpeg', '-s', 'formatOptions', '60', '--resampleWidth', '220', c[0], '--out', out], capture_output=True)
    res[name] = c[0].replace(ROOT + '/', '')
json.dump(res, open(os.path.join(S, 'src.json'), 'w'), ensure_ascii=False, indent=1)
for k, v in res.items(): print(k, '->', v)
