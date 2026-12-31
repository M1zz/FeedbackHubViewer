#!/usr/bin/env python3
"""사람이 기기에서 QA 할 앱의 차례 — 결제도 유입도 잘 일어나는 앱이 먼저.

최근 28일 동안
  결제  돈을 낸 인앱 결제 금액(무료 코드 · 0원 제외), 달러로 맞춘 것
  유입  첫 다운로드 수(업데이트 · 재다운로드 제외)
를 앱마다 가장 큰 앱을 1 로 놓고 맞춰 `결제 0.6 + 유입 0.4` 로 줄을 세운다.
위 `MAIN` 개가 메인(계속 본다), 나머지는 서브(정기적으로 돈다). 매일 다시 매기니 계속 잘 나가면 계속 메인이다.

허브가 받아 둔 판매 리포트만 읽는다(새로 받지 않는다).
결과: QARotation 레포 맨 위 `qa-focus.json` — 앱 번들과 차례만(금액 · 수는 싣지 않는다. 공개 레포다).
QARotation 앱이 이 파일을 받아 메인은 우선순위 '메인', 서브는 '서브' 로 맞춘다.

    scripts/qa-focus.py            계산하고 바뀌었으면 QARotation 레포에 커밋 · 푸시
    scripts/qa-focus.py --dry      표만 보여 준다
"""
import json, os, subprocess, sys
from datetime import date, datetime, timedelta, timezone

CACHE = os.path.expanduser("~/Library/Containers/com.Ysoup.FeedbackHubViewer.prod/Data/Library/"
                           "Application Support/FeedbackHubViewer")
QA_REPO = os.path.expanduser("~/Documents/workspace/자체라이브러리/QARotation")
OUT = os.path.join(QA_REPO, "qa-focus.json")
DAYS = 28
MAIN = 5
REVENUE_WEIGHT, ACQUISITION_WEIGHT = 0.6, 0.4
FIRST_DOWNLOAD = {"1", "1F", "1T", "F1"}
# 더 관리하지 않는 앱 — 허브 FeedbackStore.retiredProjects 와 같게.
RETIRED = {"com.devkoan.ScheduleDensityApp"}


def load(name):
    with open(os.path.join(CACHE, name)) as f:
        return json.load(f)


def main():
    dry = "--dry" in sys.argv
    sales = load("sales-days.json")
    rates = load("exchange-rates.json")["perUSD"]
    apps = load("connect-apps-v2.json")
    catalogs = load("store-catalogs-v2.json")

    # 앱 appleID · 상품 appleID → 번들
    owner = {a["id"]: bundle for bundle, a in apps.items()}
    for bundle, c in catalogs.items():
        for p in c.get("products", []):
            owner[p["id"]] = bundle

    since = (date.today() - timedelta(days=DAYS)).isoformat()
    revenue, downloads = {}, {}
    for day, lines in sales.items():
        if day < since:
            continue
        for l in lines:
            bundle = owner.get(l["appleID"])
            if not bundle:
                continue
            kind = l["productType"]
            if kind in FIRST_DOWNLOAD:
                downloads[bundle] = downloads.get(bundle, 0) + l["units"]
            elif (kind.startswith("IA") or kind.startswith("FI")) and l["customerPrice"] != 0:
                usd = l["customerPrice"] * l["units"] / rates.get(currency(l), 1)
                revenue[bundle] = revenue.get(bundle, 0) + max(0, usd)

    top_r = max(revenue.values(), default=0) or 1
    top_d = max(downloads.values(), default=0) or 1
    bundles = (set(apps) | set(revenue) | set(downloads)) - RETIRED
    scored = sorted(bundles, key=lambda b: (-(REVENUE_WEIGHT * revenue.get(b, 0) / top_r
                                              + ACQUISITION_WEIGHT * downloads.get(b, 0) / top_d),
                                            apps.get(b, {}).get("name", b)))
    rows = [{"bundleID": b, "rank": i + 1, "group": "main" if i < MAIN else "sub"} for i, b in enumerate(scored)]

    for r in rows[:12]:
        b = r["bundleID"]
        print(f'{r["rank"]:>2} {r["group"]:<4} {apps.get(b, {}).get("name", b)[:24]:<24} '
              f'결제 ${revenue.get(b, 0):>7.0f} · 첫 다운로드 {downloads.get(b, 0):>5}')
    if dry:
        return

    body = {"windowDays": DAYS, "main": MAIN, "apps": rows}
    old = None
    if os.path.exists(OUT):
        with open(OUT) as f:
            old = json.load(f)
    if old and {k: v for k, v in old.items() if k != "generatedAt"} == body:
        print("차례 그대로 — 커밋 없음")
        return
    body = {"generatedAt": datetime.now(timezone.utc).astimezone().isoformat(timespec="seconds"), **body}
    with open(OUT, "w") as f:
        json.dump(body, f, ensure_ascii=False, indent=1)
        f.write("\n")
    git = lambda *a: subprocess.run(["git", "-C", QA_REPO, *a], capture_output=True, text=True)
    git("pull", "--ff-only", "-q")
    git("add", "qa-focus.json")
    git("commit", "-q", "-m", "data(qa-focus): 결제 · 유입 순 QA 차례 새로 매김")
    push = git("push", "-q")
    print("푸시함" if push.returncode == 0 else "푸시 실패: " + push.stderr.strip())


def currency(line):
    """고객 가격의 통화. 판매 리포트 줄의 수익 통화가 그 나라 통화다."""
    return line["proceedsCurrency"]


if __name__ == "__main__":
    main()
