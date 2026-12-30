#!/bin/zsh
# 주간 ASO 자동 작업(team-shift.sh)이 고친 스토어 문구를 그 앱 레포에 남긴다 — APPSTORE.md 하나만.
#   scripts/aso-commit.sh <앱 레포 폴더> "<무엇을 왜 바꿨나 한 줄>"
# 다른 파일은 건드리지 않는다. main · master 에서는 커밋만 하고 올리지 않는다(직접 푸시는 사람 몫) — 그때는 "푸시 안 함" 을 찍는다.
set -u
repo=$1; note=${2:?한 줄 설명이 필요하다}
[[ $repo == $HOME/Documents/workspace/Auto/* && -f $repo/APPSTORE.md ]] || { echo "Auto 아래 APPSTORE.md 가 있는 레포만 됩니다" >&2; exit 2 }
git -C $repo diff --quiet -- APPSTORE.md && { echo "바뀐 것 없음"; exit 0 }
git -C $repo commit -q -m "ASO: $note" -m "Co-Authored-By: Claude <noreply@anthropic.com>" -- APPSTORE.md || exit 1
branch=$(git -C $repo branch --show-current)
if [[ $branch == main || $branch == master || -z $branch ]]; then echo "커밋함 · 푸시 안 함($branch)"; else git -C $repo push -q origin $branch && echo "커밋 · 푸시함($branch)"; fi
