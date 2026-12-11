# -*- coding: utf-8 -*-
"""품질 스크립트들이 잴 앱 폴더 — 한 곳에서 정한다.

앱 레포는 workspace/Auto 에 있고, 손을 덜 대는 앱은 workspace/유산 으로 옮긴다(탭클립키보드 · 꿈을 찾아서).
유산으로 옮겨도 스토어에 있고 허브에 뜨는 앱이라 똑같이 잰다 — Auto 만 보면 그 앱들의 기록이 옮긴 날에 멈춘다.
더 관리하지 않는 앱(허브 `FeedbackStore.retiredProjects`)만 뺀다.
"""
import glob
import os
import re
import unicodedata

WORKSPACE = os.path.expanduser("~/Documents/workspace")
ROOTS = [os.path.join(WORKSPACE, "Auto"), os.path.join(WORKSPACE, "유산")]
# 허브 FeedbackStore.retiredProjects 와 같게.
RETIRED_BUNDLES = {"com.devkoan.ScheduleDensityApp"}


def _retired(path):
    for pbx in glob.glob(os.path.join(path, "*.xcodeproj", "project.pbxproj")):
        with open(pbx, encoding="utf-8", errors="replace") as fh:
            ids = set(re.findall(r"PRODUCT_BUNDLE_IDENTIFIER = \"?([A-Za-z0-9.\-]+)\"?;", fh.read()))
        if ids & RETIRED_BUNDLES:
            return True
    return False


def app_folders(recursive=False):
    """(이름, 경로) — Xcode 프로젝트가 든 최상위 폴더. 이름은 모아 쓴 한글(NFC), 같은 이름이면 Auto 가 먼저."""
    seen = set()
    for root in ROOTS:
        if not os.path.isdir(root):
            continue
        for raw in sorted(os.listdir(root)):
            name, path = unicodedata.normalize("NFC", raw), os.path.join(root, raw)
            if name in seen or name.startswith(".") or not os.path.isdir(path):
                continue
            pattern = os.path.join(path, "**", "*.xcodeproj") if recursive else os.path.join(path, "*.xcodeproj")
            if glob.glob(pattern, recursive=recursive) and not _retired(path):
                seen.add(name)
                yield name, path


def folder_path(name):
    """이름으로 폴더 경로. 없으면 None."""
    return next((p for n, p in app_folders(recursive=True) if n == unicodedata.normalize("NFC", name)), None)
