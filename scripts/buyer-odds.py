#!/usr/bin/env python3
"""app-portfolio 의 "누가 왜 돈을 낼까" 예상을 품질 탭이 읽을 파일로 옮긴다.

원본은 app-portfolio/scripts/buyers.json — 앱마다 손으로 쓴 예상이다(측정이 아니다):
낼 가능성(odds: high · mid · low) · 누가 · 니즈 · 지갑을 여는 순간 · 왜 내나 · 안 낼 이유 · (낮은 앱만) 무엇을 바꾸면 낼지.
여기서는 기준을 정하지 않고 번들 id 로 묶어 옮기기만 한다.

결과: <Auto>/docs/buyer-odds.json — 허브 품질 탭 "내가 가꿀 것" 의 "낼 이유" 줄(`BuyerOdds.swift`).

    scripts/buyer-odds.py
"""
import datetime, glob, json, os

PORTFOLIO = os.path.expanduser("~/Documents/workspace/웹페이지/app-portfolio")
OUT = os.path.expanduser("~/Documents/workspace/Auto/docs/buyer-odds.json")


def main():
    data = json.load(open(os.path.join(PORTFOLIO, "scripts/buyers.json"), encoding="utf-8"))
    reasons = data.get("reasons", {})
    apps = []
    for path in sorted(glob.glob(os.path.join(PORTFOLIO, "projects/PortfolioCEO/PortfolioCEO/Data/apps/*.json"))):
        app = json.load(open(path, encoding="utf-8"))
        guess = data.get("apps", {}).get(os.path.basename(path)[:-5])
        if not guess or not app.get("bundleId"):
            continue
        apps.append({"bundleID": app["bundleId"], "name": app.get("name"), "odds": guess["odds"],
                     "reason": reasons.get(guess.get("reason"), guess.get("reason")),
                     **{k: guess.get(k) for k in ("who", "need", "when", "why", "doubt", "fix")}})
    now = datetime.datetime.now(datetime.timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w", encoding="utf-8") as f:
        json.dump({"generatedAt": now, "apps": apps}, f, ensure_ascii=False, indent=1)
    count = {o: sum(1 for a in apps if a["odds"] == o) for o in ("high", "mid", "low")}
    print(f"{len(apps)}개 앱 (높음 {count['high']} · 중간 {count['mid']} · 낮음 {count['low']}) → {OUT}")


if __name__ == "__main__":
    main()
