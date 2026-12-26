# -*- coding: utf-8 -*-
"""스펙이 가리키는 이벤트가 **실제로 들어오고 있는지** 허브가 쌓아 둔 자료로 본다.

`check_one_spec.py` 는 앱 코드에 그 이름이 있는지만 본다. 이름은 남아 있는데 부르는 자리가
사라졌거나, 넣었는데 한 번도 안 오는 경우는 거기서 통과하고 화면의 그 칸은 조용히 0 이 된다.

자료가 말하는 것은 "안 왔다" 뿐이다 — 고장인지 아무도 안 한 것인지는 사람이 가린다. 그래서 알리기만 하고
실패로 끝내지 않는다. 쓰는 사람이 적은 앱은 0 이 당연하므로 30일에 `MIN_ACTIVE` 대가 넘는 앱만 본다.
"""

import datetime
import glob
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import spec_drift  # noqa: E402

ROLLUPS = os.path.expanduser('~/Library/Containers/com.Ysoup.FeedbackHubViewer.prod/Data/Library/'
                             'Application Support/FeedbackHubViewer/rollups-production.json')
MIN_ACTIVE = 20
# 안 오는 것이 좋은 이벤트 — 사고를 알리는 이름.
BAD_NEWS = {'launch_incomplete', 'purchase_failed'}


def main():
    if not os.path.exists(ROLLUPS):
        return
    rollups = json.load(open(ROLLUPS, encoding='utf-8'))
    projects = {key.lower(): key for key in rollups['projects']}
    today = datetime.date.today()
    window = [(today - datetime.timedelta(days=n)).isoformat() for n in range(1, 31)]
    lines = []
    for path in sorted(glob.glob('FeedbackHubViewer/Specs/*usage-spec.json')):
        spec = json.load(open(path, encoding='utf-8'))
        key = projects.get((spec.get('appId') or '').lower())
        if not key:
            continue
        days = rollups['projects'][key]
        active, seen = set(), set()
        for day in window:
            bucket = days.get(day) or {}
            active.update(bucket.get('installs', []))
            seen.update(bucket.get('eventInstalls') or {})
        if len(active) < MIN_ACTIVE:
            continue
        for event in sorted(spec_drift.referenced_events(spec)):
            name = event.split(':')[0]
            if name in seen or name in BAD_NEWS:
                continue
            last = max((day for day, bucket in days.items()
                        if any(sent.split(':')[0] == name for sent in bucket.get('byEvent', {}))), default=None)
            lines.append(f'{spec.get("appName")}: "{event}" — 30일 동안 {len(active)}대가 썼는데 0건 '
                         f'({"마지막 " + last if last else "온 적 없음"})')
    if lines:
        print('⚠️  스펙이 읽는데 요즘 안 들어오는 이벤트 — 부르는 자리가 사라졌는지 볼 것')
        for line in lines:
            print(f'      {line}')


main()
