#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""홍보 영상(릴스 · X · 스레드, 1080×1920) — 0초부터 실제 사용 화면.

    scripts/promo-video.py <spec.json> <out.mp4>

규칙(사용자, 2026-12-12): 처음 3초 안에 눈을 잡아야 한다. 글자 카드 · 그림으로 열지 않고
가장 핵심인 기능을 쓰는 화면이 첫 프레임부터 움직인다. 그래서 이 도구에는 여는 카드가 없다 —
"이런 분을 찾습니다" 같은 말은 녹화 위 말풍선(caption)으로 얹는다. 끝 카드(end)만 그림이다.

spec.json
  source   앱 녹화(.mov · .mp4)
  crop     [x, y, w, h] 녹화에서 폰 화면만 잘라 낼 곳 (없으면 전체)
  width    자른 화면의 폭 (없으면 690) — 화면 일부만 크게 보일 때
  bg       ["#위", "#아래"] 바탕 색
  accent   말풍선에서 *별표로 감싼 말* 의 색
  cuts     [{"from": 초, "to": 초, "caption": "말 *강조*"}] — 멈춰 있는 구간은 빼고 움직이는 곳만.
           첫 컷은 핵심 기능이 보이는 순간이어야 한다.
  end      {"image": 끝 카드 PNG, "seconds": 3.5} 또는 {"source": 영상, "from": 초, "to": 초}
           또는 할인 카드: {"icon": PNG, "name": "Sekki", "title": "한 줄\\n두 줄", "now": "$0.99", "was": "$4.99",
                          "what": "Plus Lifetime", "until": "Until Jan 3", "note": "작은 덧붙임", "seconds": 3.5}
           할인이 없으면 now 를 빼고 what 만 적는다 — 가격 대신 그 한 줄이 흰 칸에 들어간다.
"""
import json
import os
import subprocess
import sys
import tempfile

from PIL import Image, ImageDraw, ImageFilter, ImageFont

W, H = 1080, 1920
PHONE_W, PHONE_Y, RADIUS = 690, 352, 104
FONTS = ["/Library/Fonts/SF-Pro-Display-Heavy.otf", "/Library/Fonts/SF-Pro-Display-Bold.otf",
         "/Library/Fonts/SF-Compact-Display-Heavy.otf", "/System/Library/Fonts/Supplemental/Arial Bold.ttf"]


def font(size):
    for path in FONTS:
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def rgb(hex_):
    hex_ = hex_.lstrip("#")
    return tuple(int(hex_[i:i + 2], 16) for i in (0, 2, 4))


def background(colors, phone_h, path):
    top, bottom = rgb(colors[0]), rgb(colors[1])
    img = Image.new("RGB", (W, H))
    px = img.load()
    for y in range(H):
        k = y / (H - 1)
        row = tuple(round(top[i] + (bottom[i] - top[i]) * k) for i in range(3))
        for x in range(W):
            px[x, y] = row
    shadow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    x0 = (W - PHONE_W) // 2
    ImageDraw.Draw(shadow).rounded_rectangle([x0, PHONE_Y + 24, x0 + PHONE_W, PHONE_Y + phone_h + 24],
                                             RADIUS, fill=(0, 0, 0, 110))
    img.paste(shadow.filter(ImageFilter.GaussianBlur(36)), (0, 0), shadow.filter(ImageFilter.GaussianBlur(36)))
    img.save(path)


def mask(phone_h, path):
    img = Image.new("L", (PHONE_W, phone_h), 0)
    ImageDraw.Draw(img).rounded_rectangle([0, 0, PHONE_W - 1, phone_h - 1], RADIUS, fill=255)
    img.save(path)


def caption(text, accent, path):
    """흰 말풍선. *별표* 안은 강조 색. 폭을 넘으면 줄을 나눈다."""
    f = font(60)
    words, strong = [], False
    for part in text.split("*"):
        words += [(w, strong) for w in part.split()]
        strong = not strong
    space, lines, line, width = f.getlength(" "), [], [], 0
    for word, s in words:
        w = f.getlength(word)
        if line and width + space + w > 860:
            lines.append((line, width))
            line, width = [], 0
        width += (space if line else 0) + w
        line.append((word, s, w))
    lines.append((line, width))
    line_h, pad = 78, 44
    box_w = int(max(w for _, w in lines)) + pad * 2
    box_h = line_h * len(lines) + pad * 2 - 14
    x0, y0 = (W - box_w) // 2, PHONE_Y - 44 - box_h  # 폰 바로 위에 앉힌다
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    shadow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle([x0, y0 + 12, x0 + box_w, y0 + box_h + 12], 44, fill=(0, 0, 0, 90))
    img.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(20)))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([x0, y0, x0 + box_w, y0 + box_h], 44, fill=(255, 255, 255, 255))
    for i, (line, width) in enumerate(lines):
        x = (W - width) / 2
        for word, s, w in line:
            d.text((x, y0 + pad - 10 + i * line_h), word, font=f, fill=rgb(accent) if s else (28, 24, 16))
            x += w + space
    img.save(path)


def sale_card(end, base, colors, accent, path):
    """끝 할인 카드 — 앱 · 가격 · 끝나는 날 · 어디서 받는지."""
    background(colors, 0, path)
    img = Image.open(path).convert("RGBA")
    d = ImageDraw.Draw(img)
    white, ink = (255, 255, 255, 255), (28, 24, 16)

    def center(text, y, size, fill):
        f = font(size)
        while f.getlength(text) > W - 160:
            size -= 4
            f = font(size)
        d.text(((W - f.getlength(text)) / 2, y), text, font=f, fill=fill)
        return f.getlength(text)

    size = 260
    icon = Image.open(os.path.join(base, end["icon"])).convert("RGBA").resize((size, size), Image.LANCZOS)
    m = Image.new("L", (size * 4, size * 4), 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, size * 4 - 1, size * 4 - 1], 58 * 4, fill=255)
    img.paste(icon, ((W - size) // 2, 300), m.resize((size, size), Image.LANCZOS))
    center(end["name"], 590, 76, white)
    y = 720
    for line in end["title"].split("\n"):
        center(line, y, 66, white)
        y += 84
    if end.get("now"):
        d.rounded_rectangle([90, 950, W - 90, 1390], 60, fill=white)
        center(end["what"], 990, 56, ink)
        now, was = font(170), font(76)
        gap, wn, ww = 40, now.getlength(end["now"]), was.getlength(end["was"])
        x = (W - wn - gap - ww) / 2
        d.text((x, 1060), end["now"], font=now, fill=rgb(accent))
        d.text((x + wn + gap, 1140), end["was"], font=was, fill=(130, 126, 120))
        d.line([x + wn + gap - 6, 1188, x + wn + gap + ww + 6, 1188], fill=(130, 126, 120), width=7)
        center(end["until"], 1290, 56, ink)
    else:
        d.rounded_rectangle([90, 1020, W - 90, 1240], 60, fill=white)
        center(end["what"], 1090, 64, rgb(accent))
    if end.get("note"):
        center(end["note"], 1420, 42, white)
    center(f'Search \u201c{end["name"]}\u201d on the App Store', 1530, 56, white)
    img.convert("RGB").save(path)


def main():
    global PHONE_W
    spec_path, out = sys.argv[1], sys.argv[2]
    spec = json.load(open(spec_path, encoding="utf-8"))
    PHONE_W = spec.get("width", PHONE_W)
    base = os.path.dirname(os.path.abspath(spec_path))
    src = os.path.join(base, spec["source"])
    cuts = spec["cuts"]
    if cuts[0]["to"] - cuts[0]["from"] < 1.5:
        sys.exit("첫 컷이 1.5초보다 짧다 — 처음 3초는 핵심 기능을 쓰는 화면이어야 한다.")
    probe = subprocess.run(["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries",
                            "stream=width,height", "-of", "csv=p=0", src], capture_output=True, text=True)
    sw, sh = map(int, probe.stdout.strip().split(",")[:2])
    cx, cy, cw, ch = spec.get("crop", [0, 0, sw, sh])
    phone_h = round(PHONE_W * ch / cw / 2) * 2
    tmp = tempfile.mkdtemp(prefix="promo-video-")
    bg, mk = os.path.join(tmp, "bg.png"), os.path.join(tmp, "mask.png")
    background(spec.get("bg", ["#F7B32B", "#E8890C"]), phone_h, bg)
    mask(phone_h, mk)

    inputs, count = [], 0

    def add(*args):
        nonlocal count
        inputs.extend(args)
        count += 1
        return count - 1

    add("-i", src)
    i_bg, i_mask = add("-loop", "1", "-i", bg), add("-loop", "1", "-i", mk)
    graph, t, captions = [], 0.0, []
    for i, c in enumerate(cuts):
        graph.append(f"[0:v]trim={c['from']}:{c['to']},setpts=PTS-STARTPTS,fps=30,"
                     f"crop={cw}:{ch}:{cx}:{cy},scale={PHONE_W}:{phone_h}[c{i}]")
        length = c["to"] - c["from"]
        if c.get("caption"):
            p = os.path.join(tmp, f"cap{i}.png")
            caption(c["caption"], spec.get("accent", "#E8890C"), p)
            captions.append((add("-loop", "1", "-i", p), t, t + length))
        t += length
    body = t
    graph.append("".join(f"[c{i}]" for i in range(len(cuts))) + f"concat=n={len(cuts)}:v=1[ph]")
    graph.append(f"[ph][{i_mask}:v]alphamerge[pha]")
    graph.append(f"[{i_bg}:v][pha]overlay={(W - PHONE_W) // 2}:{PHONE_Y}:shortest=1[v0]")
    last = "v0"
    for k, (idx, a, b) in enumerate(captions):
        graph.append(f"[{last}][{idx}:v]overlay=0:0:enable='between(t,{a:.3f},{b - 0.001:.3f})'[v{k + 1}]")
        last = f"v{k + 1}"
    end = spec.get("end")
    if end:
        if end.get("icon"):
            card = os.path.join(tmp, "end.png")
            sale_card(end, base, spec.get("bg", ["#F7B32B", "#E8890C"]), spec.get("accent", "#E8890C"), card)
            end = {"image": card, "seconds": end.get("seconds", 3.5)}
        if end.get("image"):
            seconds = end.get("seconds", 3.5)
            idx = add("-loop", "1", "-t", str(seconds), "-i", os.path.join(base, end["image"]))
            graph.append(f"[{idx}:v]scale={W}:{H},fps=30,setsar=1[e]")
        else:
            seconds = end["to"] - end["from"]
            idx = add("-i", os.path.join(base, end["source"]))
            graph.append(f"[{idx}:v]trim={end['from']}:{end['to']},setpts=PTS-STARTPTS,fps=30,"
                         f"scale={W}:{H},setsar=1[e]")
        t += seconds
        graph.append(f"[{last}]trim=0:{body:.3f},setsar=1[m];[m][e]concat=n=2:v=1[out]")
        last = "out"
    i_audio = add("-f", "lavfi", "-t", f"{t:.3f}", "-i", "anullsrc=r=44100:cl=stereo")
    cmd = ["ffmpeg", "-v", "error", "-y", *inputs, "-filter_complex", ";".join(graph),
           "-map", f"[{last}]", "-map", f"{i_audio}:a",
           "-t", f"{t:.3f}", "-r", "30", "-c:v", "libx264", "-preset", "slow", "-crf", "18",
           "-pix_fmt", "yuv420p", "-c:a", "aac", "-movflags", "+faststart", out]
    subprocess.run(cmd, check=True)
    print(f"{out} · {t:.1f}초 · 0초부터 녹화, 끝 카드 {t - body:.1f}초")


if __name__ == "__main__":
    main()
