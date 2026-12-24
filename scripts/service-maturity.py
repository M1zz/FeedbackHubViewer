#!/usr/bin/env python3
"""app-portfolio 의 서비스 숙성도 체크리스트를 앱마다 매겨 품질 탭이 읽을 파일을 쓴다.

기준은 여기서 정하지 않는다 — app-portfolio/scripts/build-portfolio-hub.py 의 CHECKLIST 가 원본이다.
피처마다 등급이 있다: 기본(모든 앱이 갖출 것 — 빠져 있으면 먼저 할 일) · 권장(기본 다음 차례) · 선택(세지 않는다).
값은 app-portfolio 의 앱 JSON(serviceMaturity)에 있고, 그건 scripts/sync-service-maturity.py 가 소스를 읽어 쓴다.

결과: <Auto>/docs/service-maturity.json — 허브 품질 탭 "내가 가꿀 것" 의 "기본 피처" · "권장 피처" 줄(`ServiceMaturity.swift`).

    scripts/service-maturity.py           # 지금 값으로 파일만 쓴다
    scripts/service-maturity.py --sync    # 먼저 소스와 스토어(영어 소개 · 소개 페이지)를 다시 잰다(몇 분, 지원 페이지 조회는 생략)
"""
import datetime, importlib.util, json, os, subprocess, sys

PORTFOLIO = os.path.expanduser("~/Documents/workspace/웹페이지/app-portfolio")
OUT = os.path.expanduser("~/Documents/workspace/Auto/docs/service-maturity.json")


def main():
    if "--sync" in sys.argv:
        # 스토어에서 재는 칸(영어 소개 · 소개 페이지)도 함께 — 안 재면 배포로 채운 뒤에도 "빠짐" 으로 남는다.
        # 영어는 빠졌다고 적힌 앱만 다시 본다. 네트워크가 안 되면 지난 값을 그대로 둔다.
        for script, *args in (("sync-global-reach.py", "--missing"), ("sync-intro-pages.py",)):
            subprocess.run([sys.executable, os.path.join(PORTFOLIO, "scripts", script), *args],
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        subprocess.run([sys.executable, os.path.join(PORTFOLIO, "scripts/sync-service-maturity.py"), "--offline"],
                       check=True, stdout=subprocess.DEVNULL)
    spec = importlib.util.spec_from_file_location("hub", os.path.join(PORTFOLIO, "scripts/build-portfolio-hub.py"))
    hub = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(hub)
    areas = {key: name for key, name, _ in hub.CHECK_CATS}

    apps = []
    for app in hub.live(hub.load_apps()):
        if not app.get("bundleId") or not app.get("serviceMaturity"):
            continue
        ck, miss, unknown = hub.todo_of(app)

        def tier(name):
            have, total = hub.tier_score(ck, name)
            return {"have": have, "total": total,
                    "missing": [{"name": ck[k][2], "area": areas.get(ck[k][1], ck[k][1])} for k in miss if ck[k][0] == name]}

        apps.append({"bundleID": app["bundleId"], "name": app.get("name"),
                     "evaluatedAt": app["serviceMaturity"].get("evaluatedAt"),
                     "base": tier("base"), "recommended": tier("rec"), "unknown": len(unknown)})
        print(f"{(app.get('name') or '')[:12]:12s} 기본 {apps[-1]['base']['have']}/{apps[-1]['base']['total']} · "
              f"권장 {apps[-1]['recommended']['have']}/{apps[-1]['recommended']['total']}")

    now = datetime.datetime.now(datetime.timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w", encoding="utf-8") as f:
        json.dump({"generatedAt": now, "apps": apps}, f, ensure_ascii=False, indent=1)
    print(f"\n{len(apps)}개 앱 → {OUT}")


if __name__ == "__main__":
    main()
