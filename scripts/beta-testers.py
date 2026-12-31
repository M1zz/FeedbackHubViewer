#!/usr/bin/env python3
"""베타 테스터 돌보기 — 모집 중인 앱(TestFlight '테스터' 그룹)마다 초대 링크가 열려 있게 지킨다.

    scripts/beta-testers.py            지금 형편만 본다(아무것도 바꾸지 않는다)
    scripts/beta-testers.py --apply    그룹에 없는 최신 아이폰 빌드를 그룹에 넣고 애플 베타 심사에 낸다

베타 심사를 안 낸 빌드만 있으면 초대 링크가 "새 테스터를 받지 않습니다" 로 막힌다(2026-12 에 네 앱이 그랬다).
**이미 스토어에 나간 버전은 애플이 베타 심사를 받지 않는다**(CLOSED_VERSION, 2027-01-01 확인). 올린 뒤 출시되기 전에 내야 해서
~/.claude/locks/deploy.sh 가 배포 끝에 부른다. 한 번 통과한 빌드는 그 버전이 출시된 뒤에도 90일 동안 테스터가 쓴다.
사용자가 배포 때마다 이어서 내라고 허락했다(2027-01-01). 테스터에게 메시지를 보내지는 않는다.
"테스트할 내용" 이 비었으면 그 그룹의 앞 빌드에 쓴 글을 옮긴다. 옮길 글이 없으면 내지 않고 알린다.
"""
import os
import sys
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone

sys.path.insert(0, os.path.expanduser("~/Documents/workspace/Auto/서로나침반/scripts"))
from asc import call  # App Store Connect 열쇠와 부르기는 이미 있는 것을 쓴다

APPLY = "--apply" in sys.argv
LOCALE = "en-US"
RELEASED = ("READY_FOR_SALE", "REPLACED_WITH_NEW_VERSION")


def get(path):
    return call("GET", path)


def note(build):
    rows = get(f"/v1/builds/{build}/betaBuildLocalizations")["data"]
    return next((r for r in rows if r["attributes"]["locale"] == LOCALE), None)


def care(group, name, app):
    lines = []
    inside = get(f"/v1/betaGroups/{group}/builds?limit=20")["data"]
    latest = get(f"/v1/builds?filter[app]={app}&filter[preReleaseVersion.platform]=IOS&filter[processingState]=VALID"
                 "&filter[expired]=false&sort=-uploadedDate&limit=1")["data"]
    if not latest:
        return f"⚠️ {name}: 쓸 수 있는 아이폰 빌드가 없습니다"
    build = latest[0]
    number = build["attributes"]["version"]
    left = (datetime.fromisoformat(build["attributes"]["expirationDate"]) - datetime.now(timezone.utc)).days
    state = lambda b: get(f"/v1/builds/{b}/buildBetaDetail")["data"]["attributes"]["externalBuildState"]
    now = state(build["id"])
    # 이 버전이 벌써 스토어에 나갔으면 다음 버전을 기다린다 — 내 봐야 거절된다.
    version = get(f"/v1/builds/{build['id']}/preReleaseVersion")["data"]["attributes"]["version"]
    live = get(f"/v1/apps/{app}/appStoreVersions?filter[platform]=IOS&filter[versionString]={version}")["data"]
    closed = now == "READY_FOR_BETA_SUBMISSION" and any(v["attributes"]["appStoreState"] in RELEASED for v in live)

    joined = any(b["id"] == build["id"] for b in inside)
    if closed:
        lines.append(f"{version} 은 이미 출시돼 못 냄, 다음 배포 때 냄")
    elif now == "READY_FOR_BETA_SUBMISSION" or not joined:
        mine = note(build["id"])
        text = (mine or {}).get("attributes", {}).get("whatsNew")
        if not text:
            olds = sorted(inside, key=lambda b: b["attributes"]["uploadedDate"], reverse=True)
            text = next((n["attributes"]["whatsNew"] for n in (note(b["id"]) for b in olds) if n and n["attributes"].get("whatsNew")), None)
            if not text:
                return f"⚠️ {name} {number}: '테스트할 내용' 이 없어 내지 않았습니다"
            if APPLY:
                body = {"type": "betaBuildLocalizations", "attributes": {"whatsNew": text}}
                if mine:
                    call("PATCH", f"/v1/betaBuildLocalizations/{mine['id']}", {"data": {**body, "id": mine["id"]}})
                else:
                    body["attributes"]["locale"] = LOCALE
                    body["relationships"] = {"build": {"data": {"type": "builds", "id": build["id"]}}}
                    call("POST", "/v1/betaBuildLocalizations", {"data": body})
        if APPLY:
            if not joined:
                call("POST", f"/v1/betaGroups/{group}/relationships/builds", {"data": [{"type": "builds", "id": build["id"]}]})
            if now == "READY_FOR_BETA_SUBMISSION":
                call("POST", "/v1/betaAppReviewSubmissions", {"data": {"type": "betaAppReviewSubmissions",
                     "relationships": {"build": {"data": {"type": "builds", "id": build["id"]}}}}})
            now = state(build["id"])
            lines.append("냄")
        else:
            lines.append("낼 차례")
    open_link = any(state(b["id"]) in ("BETA_APPROVED", "IN_BETA_TESTING") for b in inside if not b["attributes"]["expired"])
    testers = get(f"/v1/betaGroups/{group}/betaTesters?limit=200")["data"]
    mark = "⚠️" if left < 14 or not open_link else "·"
    return f"{mark} {name} {number}: 링크 {'열림' if open_link else '막힘'} · {now} · 테스터 {len(testers)}명 · 만료 {left}일 뒤" + "".join(f" · {x}" for x in lines)


def main():
    groups = get("/v1/betaGroups?filter[name]=%ED%85%8C%EC%8A%A4%ED%84%B0&include=app&limit=200&fields[apps]=name")
    apps = {a["id"]: a["attributes"]["name"] for a in groups.get("included", [])}
    jobs = [(g["id"], apps[g["relationships"]["app"]["data"]["id"]], g["relationships"]["app"]["data"]["id"])
            for g in groups["data"] if g["attributes"]["name"] == "테스터"]

    def safe(job):
        try:
            return care(*job)
        except (Exception, SystemExit) as error:
            return f"⚠️ {job[1]}: {error}"

    with ThreadPoolExecutor(4) as pool:
        print("\n".join(pool.map(safe, jobs)))


if __name__ == "__main__":
    main()
