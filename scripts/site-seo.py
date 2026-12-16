#!/usr/bin/env python3
"""앱 소개 페이지(m1zz.github.io/<레포>/)가 검색에 잘 잡히게 — 머리말의 검색 태그를 채운다.

레포마다 `docs/<언어>/index.html` 이 그 언어의 소개 페이지다. 페이지 글은 건드리지 않고 <head> 만 고친다.

  1. 구조화 데이터(JSON-LD SoftwareApplication) — 앱 이름 · 설명 · 가격 · 별점 · 운영체제 · 받는 곳.
     구글이 검색 결과에 "앱" 으로 알아보고 별점 · 가격을 붙일 수 있게. 값은 그 언어 나라의 App Store 에서.
     `<!-- seo:app -->` 사이에 두어 다시 돌리면 새 값으로 바뀐다.
  2. 빠진 것만 채운다 — description · canonical · og:title/description/url/image · twitter:card ·
     apple-itunes-app(사파리 앱 배너). 이미 있는 태그는 그대로 둔다.

스토어에 아직 없는 앱은 1 을 넣지 않는다(가격 · 받는 곳이 없다). noindex 페이지 · 넘김 페이지는 건너뛴다.

    scripts/site-seo.py [레포 이름…]      # 없으면 Auto 의 모든 레포
    scripts/site-seo.py --dry 일행
"""
import glob, html, importlib.util, json, os, re, sys, unicodedata, urllib.parse, urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
AUTO = os.path.expanduser("~/Documents/workspace/Auto")
SITE = "https://m1zz.github.io"
START, END = "<!-- seo:app -->", "<!-- /seo:app -->"

# 페이지 언어 → App Store 나라
COUNTRY = {"ko": "kr", "en": "us", "ja": "jp", "zh-hans": "cn", "zh-hant": "tw", "zh": "cn", "de": "de", "fr": "fr",
           "es": "es", "pt-br": "br", "pt-pt": "pt", "pt": "br", "it": "it", "ru": "ru", "cs": "cz", "da": "dk",
           "el": "gr", "fi": "fi", "id": "id", "nb": "no", "no": "no", "nl": "nl", "pl": "pl", "sv": "se",
           "th": "th", "tr": "tr", "vi": "vn", "ar": "sa", "uk": "ua", "hi": "in", "ms": "my", "he": "il",
           "hu": "hu", "ro": "ro", "sk": "sk", "hr": "hr", "ca": "es", "es-mx": "mx", "en-gb": "gb",
           "fr-ca": "ca", "en-au": "au", "en-ca": "ca", "ko-kr": "kr"}

# App Store 분류 → schema.org applicationCategory
CATEGORY = {"Utilities": "UtilitiesApplication", "Productivity": "BusinessApplication", "Business": "BusinessApplication",
            "Education": "EducationalApplication", "Lifestyle": "LifestyleApplication",
            "Health & Fitness": "HealthApplication", "Medical": "HealthApplication", "Travel": "TravelApplication",
            "Navigation": "TravelApplication", "Finance": "FinanceApplication", "Entertainment": "EntertainmentApplication",
            "Music": "MultimediaApplication", "Photo & Video": "MultimediaApplication",
            "Developer Tools": "DeveloperApplication", "Games": "GameApplication", "Reference": "ReferenceApplication",
            "Books": "ReferenceApplication", "Food & Drink": "LifestyleApplication",
            "Social Networking": "SocialNetworkingApplication", "Sports": "SportsApplication",
            "Graphics & Design": "DesignApplication", "News": "EntertainmentApplication",
            "Weather": "UtilitiesApplication", "Shopping": "ShoppingApplication"}


def load_icons_module():
    spec = importlib.util.spec_from_file_location("app_icons", os.path.join(HERE, "app-icons.py"))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def lookup(params):
    url = "https://itunes.apple.com/lookup?" + urllib.parse.urlencode(params)
    with urllib.request.urlopen(url, timeout=30) as response:
        return json.load(response).get("results", [])


def track_ids(repos):
    """레포 → App Store 앱 번호. 페이지에 적힌 번호를 먼저, 없으면 번들 id 로 묻는다."""
    found = {}
    for repo in repos:
        for page in glob.glob(os.path.join(AUTO, repo, "docs", "**", "*.html"), recursive=True):
            text = open(page, errors="ignore").read()
            m = re.search(r'apple-itunes-app" content="app-id=(\d+)', text) or re.search(r"apps\.apple\.com/[^\"'\s]*?id(\d{6,})", text)
            if m:
                found[repo] = m.group(1)
                break
    left = {b: os.path.basename(r) for b, r in load_icons_module().apps_by_repo().items()
            if os.path.basename(r) in repos and os.path.basename(r) not in found}
    if left:
        for result in lookup({"bundleId": ",".join(left), "country": "kr"}):
            repo = left.get(result["bundleId"].lower())
            if repo:
                found[repo] = str(result["trackId"])
    return found


def store_info(ids, countries):
    """(나라, 앱 번호) → App Store 정보."""
    info = {}
    for country in sorted(countries):
        try:
            for result in lookup({"id": ",".join(sorted(set(ids))), "country": country, "entity": "software,macSoftware"}):
                info[(country, str(result["trackId"]))] = result
        except Exception as error:
            print(f"  ⚠️ {country} 조회 실패: {error}")
    return info


def meta(text, key, attr="name"):
    m = re.search(rf'<meta\s+{attr}="{re.escape(key)}"\s+content="([^"]*)"', text)
    return html.unescape(m.group(1)) if m else None


def plain(fragment):
    return re.sub(r"\s+", " ", html.unescape(re.sub(r"<[^>]+>", " ", fragment))).strip()


def summary(text):
    """설명이 없을 때 — 첫 제목과 첫 문단으로 155자 안쪽."""
    h1 = re.search(r"<h1[^>]*>(.*?)</h1>", text, re.S)
    p = re.search(r"<p[^>]*>(.*?)</p>", text[h1.end():] if h1 else text, re.S)
    words = " ".join(x for x in [plain(h1.group(1)) if h1 else "", plain(p.group(1)) if p else ""] if x)
    return words if len(words) <= 155 else words[:154].rsplit(" ", 1)[0] + "…"


def page_language(text, path):
    m = re.search(r'<html[^>]*\blang="([^"]+)"', text)
    return (m.group(1) if m else os.path.basename(os.path.dirname(path))).strip()


def pages_url(repo_dir):
    """레포의 GitHub 이름으로 사이트 주소를 — 폴더 이름(한국어)과 다르다."""
    remote = os.popen(f"git -C '{repo_dir}' remote get-url origin 2>/dev/null").read().strip()
    m = re.search(r"github\.com[:/][^/]+/([^/]+?)(?:\.git)?$", remote)
    return f"{SITE}/{m.group(1)}/" if m else None


def json_ld(app, page_url, language, description, genre):
    rating = {}
    if app.get("userRatingCount"):
        rating = {"aggregateRating": {"@type": "AggregateRating", "ratingValue": round(app["averageUserRating"], 1),
                                      "ratingCount": app["userRatingCount"]}}
    mac = app.get("kind") == "mac-software"
    data = {"@context": "https://schema.org", "@type": "SoftwareApplication", "name": app["trackName"],
            "description": description or app.get("description", "")[:300], "url": page_url, "inLanguage": language,
            "operatingSystem": "macOS" if mac else "iOS",
            "applicationCategory": CATEGORY.get(genre, "LifestyleApplication"),
            "image": app.get("artworkUrl512") or app.get("artworkUrl100"),
            "downloadUrl": app["trackViewUrl"].split("?")[0],
            "author": {"@type": "Person", "name": app.get("artistName", "")},
            "offers": {"@type": "Offer", "price": app.get("price", 0), "priceCurrency": app.get("currency", "USD")},
            **rating}
    body = json.dumps(data, ensure_ascii=False).replace("</", "<\\/")
    return f'{START}\n<script type="application/ld+json">{body}</script>\n{END}'


def improve(path, base_url, track, info, us):
    text = open(path, errors="ignore").read()
    if "<head" not in text or "location.replace" in text or 'http-equiv="refresh"' in text or "noindex" in text:
        return None
    language = page_language(text, path)
    country = COUNTRY.get(language.lower(), COUNTRY.get(language.lower().split("-")[0], "us"))
    app = info.get((country, track)) or us
    relative = os.path.relpath(path, os.path.join(os.path.dirname(path).split("/docs")[0], "docs"))
    page_url = base_url + relative.replace("index.html", "")
    title = plain(re.search(r"<title>(.*?)</title>", text, re.S).group(1)) if "<title>" in text else (app or {}).get("trackName", "")
    description = meta(text, "description") or summary(text)

    adds = []
    if not meta(text, "description") and description:
        adds.append(f'<meta name="description" content="{html.escape(description)}">')
    if 'rel="canonical"' not in text:
        adds.append(f'<link rel="canonical" href="{page_url}">')
    for key, value in [("og:type", "website"), ("og:title", title), ("og:description", description), ("og:url", page_url),
                       ("og:image", (app or {}).get("artworkUrl512"))]:
        if value and f'property="{key}"' not in text:
            adds.append(f'<meta property="{key}" content="{html.escape(str(value))}">')
    if 'name="twitter:card"' not in text:
        adds.append('<meta name="twitter:card" content="summary">')
    if track and app and 'name="apple-itunes-app"' not in text:
        adds.append(f'<meta name="apple-itunes-app" content="app-id={track}">')

    new = re.sub(rf"\n?{re.escape(START)}.*?{re.escape(END)}", "", text, flags=re.S)
    block = "\n".join(adds)
    if app:
        block = (block + "\n" if block else "") + json_ld(app, page_url, language, description, (us or app).get("primaryGenreName", ""))
    if block:
        new = re.sub(r"</head>", block + "\n</head>", new, count=1)
    if new != text:
        return new, adds
    return None


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    dry = "--dry" in sys.argv
    repos = sorted(unicodedata.normalize("NFD", a) for a in args) if args else \
        sorted(os.path.basename(os.path.dirname(os.path.dirname(p))) for p in glob.glob(os.path.join(AUTO, "*", "docs", "index.html")))
    ids = track_ids(repos)
    pages = {r: glob.glob(os.path.join(AUTO, r, "docs", "index.html")) + glob.glob(os.path.join(AUTO, r, "docs", "*", "index.html"))
             for r in repos}
    countries = {"us"}
    for files in pages.values():
        for f in files:
            lang = page_language(open(f, errors="ignore").read(), f).lower()
            countries.add(COUNTRY.get(lang, COUNTRY.get(lang.split("-")[0], "us")))
    info = store_info(ids.values(), countries) if ids else {}
    for repo in repos:
        base = pages_url(os.path.join(AUTO, repo))
        if not base:
            print(f"{unicodedata.normalize('NFC', repo)}: GitHub 주소를 몰라 건너뜀")
            continue
        track = ids.get(repo)
        us = (info.get(("us", track)) or info.get(("kr", track))) if track else None
        changed, added = 0, set()
        for path in pages[repo]:
            result = improve(path, base, track, info, us)
            if result:
                changed += 1
                added.update(a.split('"')[1] for a in result[1])
                if not dry:
                    open(path, "w").write(result[0])
        name = unicodedata.normalize("NFC", repo)
        note = "스토어에 없음 — 구조화 데이터 빼고" if not us else f"앱 {track}"
        print(f"{name}: 페이지 {changed}/{len(pages[repo])} 고침 · {note}" + (f" · 채운 태그 {', '.join(sorted(added))}" if added else ""))


if __name__ == "__main__":
    main()
