#!/usr/bin/env python3
"""소개 페이지에 방문 수 재는 한 줄을 넣는다. 세는 코드는 m1zz.github.io/visit.js 한 곳에만 있다.

    scripts/site-visits.py [레포 이름…]     # 없으면 Auto 의 모든 레포와 m1zz-site
    scripts/site-visits.py --check          # 빠진 쪽이 있으면 끝 코드 1

방침에 GoatCounter 를 알리는 문장(LeeoKit scripts/privacy 의 WEB)이 있는 앱에만 넣는다. 먼저 sync.py 를 돌린다.
개인정보 처리방침 · 지원 · 약관 쪽과 다른 쪽으로 넘기기만 하는 쪽에는 넣지 않는다.
"""
import re, sys
from unicodedata import normalize
from pathlib import Path

AUTO = Path.home() / "Documents/workspace/Auto"
SITE = Path.home() / "Documents/workspace/웹페이지/m1zz-site"
TAG = '<script defer src="https://m1zz.github.io/visit.js"></script>'
SKIP_NAME = re.compile(r"privacy|support|terms|blueprint|^google|-\d\d-")
SKIP_BODY = re.compile(r'http-equiv="?refresh|location\.(replace|href\s*=)|window\.location\s*=')


ROOT_PAGES = {SITE.name, "디자인실습"}  # 소개 페이지가 docs/ 가 아니라 레포 맨 위에 있는 곳


def root_of(repo):
    return repo if normalize("NFC", repo.name) in ROOT_PAGES else repo / "docs"


def pages(repo):
    root = root_of(repo)
    for p in sorted(root.rglob("*.html")):
        parts = p.relative_to(root).parts
        if SKIP_NAME.search(p.name) or {"privacy", "support", "terms", "screenshots", "store", "go", "l", "_content", "node_modules"} & set(parts):
            continue
        text = p.read_text()
        if "</body>" in text and "<html" in text and not SKIP_BODY.search(text):
            yield p, text


def told(repo):
    return repo == SITE or any("GoatCounter" in p.read_text() for p in root_of(repo).rglob("*.[hm][td]*") if "privacy" in str(p.relative_to(repo)))


args = [a for a in sys.argv[1:] if not a.startswith("--")]
repos = [AUTO / a for a in args] or [d for d in sorted(AUTO.iterdir()) if root_of(d).is_dir() and (d / ".git").exists()] + [SITE]
missing = 0
for repo in repos:
    seen = new = 0
    if not told(repo):
        print(f"{repo.name}\t방침에 알림이 없어 건너뜀")
        continue
    for p, text in pages(repo):
        seen += 1
        if TAG in text:
            continue
        new += 1
        if "--check" not in sys.argv:
            head, tail = text.rsplit("</body>", 1)
            p.write_text(head + TAG + "\n</body>" + tail)
    missing += new
    print(f"{repo.name}\t쪽 {seen}\t{'빠짐' if '--check' in sys.argv else '새로'} {new}")
sys.exit(1 if "--check" in sys.argv and missing else 0)
