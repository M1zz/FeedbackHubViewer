#!/usr/bin/env python3
"""유입 설계도 — 사람이 앱까지 오는 길과 다시 부르는 장치를 앱마다 그린다.

    python3 scripts/acquisition-map.py [나갈 파일.html]

숫자가 아니라 "길이 있나 · 이어졌나 · 끊겼나" 를 본다. 파일을 안 적으면 허브 유입 탭이 여는 그림을 다시 그린다.
상태는 모두 아래에서 읽고, 손으로 적는 것은 빈칸에 만들 것(scripts/acquisition-plan.txt)뿐이다.
  앱 레포 코드와 소개 페이지(Auto/*), 홍보 기록(marketing-seed.json), 사용법 글(m1zz-site/howto),
  앱끼리 추천 짝(LeeoKit/family-apps.json), 스토어 공개 정보(iTunes lookup), 출처 몫(docs/who-stays-*.md).
"""
import subprocess
import json, os, re, sys, unicodedata, urllib.request
from concurrent.futures import ThreadPoolExecutor
from datetime import date
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parent
W = REPO.parent.parent
AUTO, SITE, KIT = W / "Auto", W / "웹페이지/m1zz-site", W / "자체라이브러리/LeeoKit"
nfc = lambda s: unicodedata.normalize("NFC", s)

# 소개 페이지가 레포 docs/ 가 아닌 앱
PAGE = {"보내죠": (SITE / "moa", "moa/"), "디자인실습": (AUTO / "디자인실습/app", "HigGym/app/"),
        "일행": (W / "웹페이지/tripmates-site", "tripmates-site/")}
# 스토어 번호를 레포에서 못 찾는 앱
TRACK = {"StickyPresenter": "6778457299"}
# who-stays 표의 이름 → 앱 폴더 (이름으로 못 찾는 것만)
SHARE = {"Clip Keyboard": "클립키보드", "Dalbit": "달빛", "Hantam": "한땀", "DontGoMart": "돈꼬마트", "Mochimo": "모찌모",
         "Rereminder": "두번알림", "Sekki": "세끼", "Rainbow of Desire": "욕망의 무지개", "인생 맛집": "인생맛집", "Goldweek": "골드위크",
         "불타는 내인생": "불타는내인생", "KORA": "한국길찾기", "Not My Tempo": "낫마템포", "TetraTint": "tetratint", "억울해요": "우리집 가정법원",
         "CatchSlide": "장표스냅", "앱 디자인 실습": "디자인실습", "Yeoul": "여울", "조주 연습": "조주기능사실기"}
CODE = {"cal": r"UNCalendarNotificationTrigger|timeInterval: fire\.timeIntervalSinceNow", "noti": r"UNMutableNotificationContent", "push": r"registerForRemoteNotifications|aps-environment",
        "widget": r"StaticConfiguration\(|AppIntentConfiguration\(|ActivityConfiguration\(", "siri": r":\s*AppShortcutsProvider",
        "spot": r"CSSearchableItem\(|IndexedEntity", "clip": r"on-demand-install-capable|appclips:", "invite": r"CKShare\b|inviteURL|inviteLink|InviteLink",
        "share": r"LeeoShare(App|Text)|ct=\w+-friend", "tag": r"ct=\w+-friend", "kit": r"import LeeoKit"}
CODE = {k: re.compile(v) for k, v in CODE.items()}
SKIP = {"build", ".build", "DerivedData", "Pods", "SourcePackages", "node_modules", ".git", "docs", ".claude", "worktrees"}


def scan(d):
    hit = set()
    for p, ds, fs in os.walk(d):
        ds[:] = [x for x in ds if x not in SKIP and not x.endswith("Tests")]
        for f in fs:
            if f.endswith((".swift", ".entitlements", ".pbxproj", ".plist")):
                t = (Path(p) / f).read_text(errors="ignore")
                hit |= {k for k, c in CODE.items() if k not in hit and c.search(t)}
    return hit


def plan():
    """scripts/acquisition-plan.txt — 빈칸에 무엇을 만들지. {앱: {칸: 글}}, 글이 "-" 로 시작하면 만들지 않는 이유."""
    out, cur = {}, None
    for l in (REPO / "scripts/acquisition-plan.txt").read_text().splitlines():
        l = l.strip()
        if l.startswith("["):
            cur = out.setdefault(l[1:-1], {})
        elif l and l[0] != "#":
            k, v = l.split(": ", 1)
            cur[k] = v
    return out


def counts_friend(d):
    """친구 소개 링크에 꼬리표가 붙는 LeeoKit(3.88.1 부터)인가."""
    v = [tuple(map(int, x.split("."))) for f in d.glob("*.xcodeproj/project.pbxproj")
         for x in re.findall(r'LeeoKit\.git";\s*requirement = \{[^}]*?minimumVersion = (\d+\.\d+\.\d+)', f.read_text(errors="ignore"))]
    return bool(v) and max(v) >= (3, 88, 1)


def lookup(ids):
    out = {}
    for c in ("us", "kr"):
        u = f"https://itunes.apple.com/lookup?id={','.join(ids)}&country={c}&limit=200"
        for r in json.load(urllib.request.urlopen(u, timeout=30))["results"]:
            out.setdefault(str(r["trackId"]), r)
    return out


def page(name, d):
    root, url = PAGE.get(name, (d / "docs", None))
    f = root / "index.html"
    if not f.exists():
        return None
    t = f.read_text(errors="ignore")
    if not url:
        s = d / "docs/site/site.json"
        url = json.loads(s.read_text())["url"].split("github.io/")[1] if s.exists() else ""
    return {"en": bool(re.search(r'<html[^>]*lang="en', t)), "cta": "ct=web-landing" in t, "url": f"https://m1zz.github.io/{url}" if url else ""}


def main():
    dirs = {nfc(p.name): p for p in AUTO.iterdir() if p.is_dir() and any(p.glob("*.xcodeproj")) or (p / "docs/site/site.json").exists()}
    # 앱들이 실제로 받아 가는 것은 원격 main 의 목록이다 (로컬은 다른 가지일 수 있다).
    subprocess.run(["git", "-C", str(KIT), "fetch", "-q", "origin", "main"])
    fam = json.loads(subprocess.check_output(["git", "-C", str(KIT), "show", "origin/main:family-apps.json"]))
    byid = {a["appStoreID"]: a for a in fam["apps"]}
    pairs_in = {}
    for a in fam["apps"]:
        for b in a.get("pairs", []):
            pairs_in[b] = pairs_in.get(b, 0) + 1
    track = dict(TRACK)
    for n, d in dirs.items():
        s = d / "docs/site/site.json"
        i = json.loads(s.read_text()).get("appStoreId", "") if s.exists() else ""
        if not i:
            h = PAGE.get(n, (d / "docs",))[0] / "index.html"
            m = re.search(r"apps\.apple\.com/(?:[a-z]{2}/)?app/(?:[^/\"]+/)?id(\d{6,})", h.read_text(errors="ignore")) if h.exists() else None
            i = m.group(1) if m else ""
        if i.strip("0"):
            track.setdefault(n, i)
    store = lookup(sorted(set(track.values())))
    seed = json.loads((REPO / "FeedbackHubViewer/Marketing/marketing-seed.json").read_text())
    posts = {}
    for x in seed:
        c = x["channel"]
        k = "ig" if c.startswith("인스타") else {"스레드": "th", "X": "x"}.get(c, "com")
        e = posts.setdefault(x["project"].lower().removesuffix("-tap"), {}).setdefault(k, {"done": 0, "link": 0, "wait": 0})
        t = " ".join(x.get(f) or "" for f in ("body", "bodyEn", "angle"))
        if "[내려간 글" in t:
            continue
        if (m := re.match(r"\[예약됨 (\S+)", x.get("angle") or "")):   # 시각까지 정해 둔 글은 손댈 것이 없다
            e["sched"] = min(e.get("sched", "9"), m[1])
        elif x["stage"] == "posted":   # 올린 뒤에 이은 것은 angle 에 [답글 주소 …] · [글에 앱 주소 있음 …] · [프로필 링크 안내 …] 로 적는다
            e["done"] += 1
            e["link"] += bool(re.search(r"apps\.apple\.com|m1zz\.github\.io|\[(글에 앱 주소 있음|프로필 링크 안내)", t))
        else:
            e["wait"] += 1
    howto = {}
    for f in {p.parent.name: p for p in (SITE / "howto").glob("*/*/index.html")}.values():   # 언어가 달라도 한 편
        for i in set(re.findall(r"apps\.apple\.com/app/id(\d+)\?pt=", f.read_text())):
            howto[i] = howto.get(i, 0) + 1
    share, shares_from = {}, max(REPO.glob("docs/who-stays-*.md"))
    for l in shares_from.read_text().splitlines():
        c = [x.strip() for x in l.split("|")]
        if len(c) > 6 and "%" in c[4] and c[3].isdigit():
            base = c[1].split(":")[0].split(" - ")[0].strip()
            n = SHARE.get(base, base)
            if n in dirs and "(맥)" not in c[1]:
                share[n] = [int(c[3]), {a: int(b) for a, b in re.findall(r"(검색|둘러보기|앱 클립|앱|웹|모름) (\d+)%", c[4])}]
    with ThreadPoolExecutor(4) as ex:
        scans = dict(zip(dirs, ex.map(scan, dirs.values())))

    apps, later, plans = [], [], plan()
    for n, d in sorted(dirs.items()):
        s, i = scans[n], track.get(n)
        r = store.get(i)
        if not r:
            later.append(n)
            continue
        f = byid.get(i, {})
        po = posts.get((f.get("bundleID") or r["bundleId"]).lower(), {})
        pg = page(n, d)
        o = {}

        def sns(k, where):
            e = po.get(k, {"done": 0, "link": 0, "wait": 0})
            if not e["done"] and e.get("sched"):
                return ["ok", f"{int(e['sched'][5:7])}월 {int(e['sched'][8:])}일에 올라가게 예약함"]
            if not e["done"]:
                return ["none", f"써 둔 초안 {e['wait']}개 올리기" if e["wait"] else "첫 글 쓰고 올리기"]
            if not e["link"]:
                return ["cut", f"글 {e['done']}개, 이어진 글 0개"]
            return ["ok" if e["link"] == e["done"] else "weak", f"글 {e['done']}개 중 {e['link']}개가 {where}"]
        o["ig"] = sns("ig", "프로필 링크로 이어짐")
        o["th"], o["x"] = sns("th", "앱 주소로 이어짐"), sns("x", "앱 주소로 이어짐")
        w = po.get("com", {}).get("wait", 0); dn = po.get("com", {}).get("done", 0)
        o["com"] = ["ok", f"글 {dn}개"] if dn else ["weak", f"써 둔 초안 {w}개 올리기"] if w else ["none", "커뮤니티에 소개 글 쓰기"]
        o["how"] = ["ok", f"사용법 글 {howto[i]}편이 앱으로 잇는다"] if i in howto else ["none", "이 앱으로 잇는 사용법 글 없음"]
        o["page"] = (["none", "소개 페이지 없음"] if not pg else ["ok", "첫 주소 영어, 다운로드 버튼 있음"] if pg["en"] and pg["cta"]
                     else ["weak", "첫 주소가 영어가 아님" if pg["cta"] else "다운로드 버튼에 꼬리표 없음"])
        en = "EN" in r["languageCodesISO2A"]
        o["store"] = ["ok", "영어 지원"] if en else ["weak", "영어판 만들기, 지금은 한국어뿐"]
        k = pairs_in.get(f.get("id"), 0)
        o["fam"] = ["weak" if not fam.get("providerToken") else "ok", f"내 앱 {k}곳이 추천" + ("" if fam.get("providerToken") else ", 세지 못함")] if k else ["none", "추천해 줄 내 앱 정하기"]
        o["friend"] = ["none", "설정에 소개하기 한 줄 넣기"] if "share" not in s else ["ok", "보낸 링크로 온 설치를 셈"] if "tag" in s or counts_friend(d) else ["weak", "있지만 세지 못함, LeeoKit 올리기"]
        o["clip"] = ["ok", "앱 클립 · 초대" if {"clip", "invite"} <= s else "앱 클립" if "clip" in s else "함께 쓰기 초대"] if s & {"clip", "invite"} else ["none", "쓰면서 남을 데려오는 길 없음"]
        o["noti"] = ["ok", "정한 날 · 시각에 알림"] if "cal" in s else ["weak", "쓰는 도중 알림뿐, 안 여는 사람은 못 부름"] if "noti" in s else ["none", "다시 부르는 알림 없음"]
        o["push"] = ["ok", "서버 푸시 받을 준비가 됨"] if "push" in s else ["none", "서버 푸시 없음"]
        o["widget"] = ["ok", "위젯 있음"] if "widget" in s else ["none", "위젯 없음"]
        o["siri"] = ["ok", "Siri · 단축어 있음"] if "siri" in s else ["none", "Siri · 단축어 없음"]
        o["spot"] = ["ok", "아이폰 검색에 나옴"] if "spot" in s else ["none", "아이폰 검색에 안 나옴"]
        # 비어 있는 칸은 "없음" 으로 두지 않고 만들 것을 제안한다. 만들지 않기로 한 칸만 skip.
        for k, v in o.items():
            p = plans.get(n, {}).get(k) or plans["*"].get(k, "")
            if v[0] == "none":
                o[k] = ["skip", p[2:]] if p.startswith("- ") else ["make", p or v[1]]
            elif v[0] == "weak" and p:
                # 만들지 않기로 한 커뮤니티 · 영어판은 빼고, 다른 칸은 지금 있는 것으로 충분하다는 뜻
                o[k] = (["skip", p[2:]] if k in ("com", "store") else ["ok", v[1]]) if p.startswith("- ") else ["weak", p]
        apps.append({"n": n, "b": r["bundleId"], "id": i, "t": r["trackName"], "url": pg and pg["url"], "r": o, "s": share.get(n)})
    tot = {k: {f: sum(p.get(k, {}).get(f, 0) for p in posts.values()) for f in ("done", "link", "wait")} for k in ("ig", "th", "x", "com")}
    data = {"apps": apps, "later": later, "tot": tot, "how": len({p.parent.name for p in (SITE / "howto").glob("*/*/index.html")}),
            "day": date.today().isoformat(), "shareDay": shares_from.stem[-10:], "pt": bool(fam.get("providerToken"))}
    out = Path(sys.argv[1]) if sys.argv[1:] and not sys.argv[1].startswith("-") else REPO / "FeedbackHubViewer/Blueprints/acquisition-map.html"   # 허브 유입 탭의 설계도
    t = (HERE / "acquisition-map-template.html").read_text()
    out.write_text(t.replace("/*DATA*/null", json.dumps(data, ensure_ascii=False).replace("</", "<\\/")))
    print("앱", len(apps), "· 아직 스토어에 없음", later, "· 글", tot)
    for k in apps[0]["r"]:
        c = {}
        for a in apps:
            c[a["r"][k][0]] = c.get(a["r"][k][0], 0) + 1
        print(f"  {k:7}", c)
    print("출처 몫 못 붙인 앱", [a["n"] for a in apps if not a["s"]])
    print("밖에서 부르는 글이 하나도 없는 앱", [a["n"] for a in apps if all(a["r"][k][0] in ("make", "skip") for k in ("ig", "th", "x", "how"))])
    print("다시 부르는 장치가 없는 앱", [a["n"] for a in apps if a["r"]["noti"][0] != "ok" and all(a["r"][k][0] in ("make", "skip") for k in ("push", "widget"))])
    print("페이지 문제", [(a["n"], a["r"]["page"][1]) for a in apps if a["r"]["page"][0] != "ok"])
    print(out)


main()
