#!/bin/zsh
# 읽기만 하는 git — 자동 조사(plan-investigate.sh)가 앱 레포의 기록을 읽을 때 쓴다.
#   scripts/git-read.sh <레포 폴더> <log|diff|show|tag|blame|ls-files|describe|shortlog> [옵션…]
# 그 밖의 명령(commit · checkout · reset · push …)은 거절한다 — 조사는 레포를 바꾸지 않는다.
repo=$1; command=${2:-}
case $command in
  log|diff|show|tag|blame|ls-files|describe|shortlog) ;;
  *) echo "읽는 명령만 됩니다: log diff show tag blame ls-files describe shortlog" >&2; exit 2 ;;
esac
# tag 는 목록만(만들기 · 지우기 금지), 어느 명령이든 파일로 쓰는 옵션은 받지 않는다.
shift 2
for arg in "$@"; do
  case $arg in --output*|-o|-d|--delete|-f|--force|-a|-s|-m) echo "쓸 수 없는 옵션: $arg" >&2; exit 2 ;; esac
done
[[ $command == tag ]] && set -- --list "$@"
exec git --no-pager -C "$repo" $command "$@"
