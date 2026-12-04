#!/usr/bin/env python3
"""우리집 가정법원 시안 캡처: fc_shoot.py <wt> <udid> <app> <prefix> <mode,...>
mode = light | lightHC | dark | darkHC. 홈 · 재판 화면을 OUT 에 찍는다."""
import importlib.util, json, pathlib, subprocess, sys, time

wt, udid, app, prefix, modes = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4], sys.argv[5].split(",")
spec = importlib.util.spec_from_file_location("cap", pathlib.Path(wt) / "scripts" / "capture_raw_screenshots.py")
cap = importlib.util.module_from_spec(spec); spec.loader.exec_module(cap)
OUT = pathlib.Path("/private/tmp/claude-501/-Users-hyunholee-Documents-workspace-Auto/81ea7f04-6e3a-4443-9fdf-a02958b4de30/scratchpad/shots/우리집 가정법원")
OUT.mkdir(parents=True, exist_ok=True)
sh = lambda *a: subprocess.run(a, capture_output=True, text=True)

sh("xcrun", "simctl", "bootstatus", udid, "-b")
cap.status_bar(udid)
sh("xcrun", "simctl", "install", udid, app)
container = pathlib.Path(sh("xcrun", "simctl", "get_app_container", udid, cap.BUNDLE, "data").stdout.strip())
state = json.dumps(cap.demo_state("ko"), ensure_ascii=False)
for mode in modes:
    sh("xcrun", "simctl", "ui", udid, "appearance", "dark" if mode.startswith("dark") else "light")
    sh("xcrun", "simctl", "ui", udid, "increase_contrast", "enabled" if mode.endswith("HC") else "disabled")
    for name, scene in (("home", "home"), ("trial", "trial")):
        sh("xcrun", "simctl", "terminate", udid, cap.BUNDLE)
        (container / "Documents").mkdir(parents=True, exist_ok=True)
        (container / "Documents" / "familycourt.json").write_text(state, encoding="utf-8")
        args = ["xcrun", "simctl", "launch", udid, cap.BUNDLE, "-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR",
                "-hasSeenOnboarding", "YES", "-FCScene", scene, "-leeo.celebration.done", "(welcome,tier.pro)",
                "-leeo.engagement.launchCount", "1", "-leeo.sale.snoozedUntil", "2099-01-01T00:00:00Z"]
        if scene == "trial":
            args += ["-FCCase", "c4"]
        sh(*args)
        time.sleep(7)
        out = OUT / f"{prefix}-{name}-{mode}.png"
        sh("xcrun", "simctl", "io", udid, "screenshot", str(out))
        print("captured", out.name)
sh("xcrun", "simctl", "terminate", udid, cap.BUNDLE)
