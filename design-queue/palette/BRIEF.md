# 앱별 색 시안 만들기 (한 앱)

목표: 이 앱의 **진짜 화면**에 새 접근성 색 묶음을 입혀, 사용자가 승인할 시안 스크린샷을 만든다.
지금 시안이 "다 똑같다"는 말을 들었다 — 공통 견본이 아니라 이 앱의 성격(소재, 아이콘, 지금 색)을 살린 팔레트와 이 앱의 실제 화면이어야 한다.

## 규칙
- **커밋 · 푸시하지 않는다.** 사용자가 아직 보는 시안이다.
- 원래 레포 작업 폴더는 건드리지 않는다. `git -C <repo> pull --ff-only` 후
  `git -C <repo> worktree add <SCR>/wt/<앱> -b design/palette-<영문짧은이름>` 로 따로 만들고 거기서만 고친다.
  (레포에 커밋 안 된 변경이 있어도 워크트리는 HEAD 기준이라 괜찮다. pull 이 안 되면 그대로 HEAD 에서.)
- 이 Mac 에서 빌드 · 시뮬레이터는 동시에 하나만. 시뮬레이터는 하나만 띄우고 끝나면 `xcrun simctl shutdown` 한다.
- 한국어 화면(`-AppleLanguages "(ko)" -AppleLocale ko_KR`). 레포에 스크린샷용 실행 방법(UI 테스트, `scripts/` 의 캡처 스크립트, 데모 데이터 런치 인자, 세일 배너 끄기 등)이 있으면 그것을 써서 `docs/screenshots/raw/ko` 와 같은 상태(데이터가 찬 화면)로 띄운다. DeployBar 기준은 `/Applications/DeployBar.app/Contents/MacOS/DeployBar --help` 참고.
- 결제 화면 · 온보딩이 가리면 레포의 스킵 인자를 찾는다. 못 찾으면 그 화면을 넘긴 상태를 만들 방법을 짧게 시도하고, 안 되면 보이는 화면으로 찍고 메모에 적는다.

## 할 일
1. 원래 상태로 빌드해 메인 화면(그리고 이 앱의 주황 · 노랑 · 초록 글자가 가장 많이 보이는 화면 하나)을 **라이트, 다크** 로 찍는다 → `before-<화면>-light.png`, `before-<화면>-dark.png`.
2. 팔레트를 정한다. 출발점: `<SCR>/palette/palettes.json` 의 이 앱 값(Brand, OnBrand, Warn, Good; light / lightHC / dark / darkHC).
   그대로 쓰지 말고 이 앱답게 다듬는다: 역할 이름을 앱 말로(예: 걱정주차장 `Asphalt`, `LaneYellow`), 필요하면 역할을 더하거나 뺀다(예: 별점, 지도 핀, 카테고리 색).
   모든 글자 색은 실제 바탕 대비 4.5:1 이상, 고대비 값은 7:1 이상 — python 으로 계산해 확인한다. 시스템 `.orange/.yellow/.mint/.cyan` 을 글자나 흰 글자 바탕으로 쓰지 않는다.
3. 워크트리에서 에셋 colorset(4 모양: 기본, `contrast: high`, `luminosity: dark`, 둘 다)을 만들고, 앱 색 · 시스템 주황/노랑/초록 글자 · 흰 글자 바탕을 새 색으로 바꾼다. 참고 구현: `/Users/hyunholee/Documents/workspace/Auto/햇빛바라기/SunlightTracker/Assets.xcassets/Day*.colorset`, `DashboardView.swift` 의 `enum DayPalette`.
   이 단계는 **색만** 바꾼다. 화면 구성(단추 위치 · 개수)은 바꾸지 않는다.
4. 빌드 통과 후 같은 화면을 라이트, 라이트 고대비, 다크, 다크 고대비로 찍는다
   (`xcrun simctl ui <UDID> appearance light|dark`, `xcrun simctl ui <UDID> increase_contrast enabled|disabled`)
   → `after-<화면>-light.png`, `-lightHC`, `-dark`, `-darkHC`.
5. `git -C <wt> diff > <OUT>/palette.patch` 로 변경을 남긴다(새 파일 포함: `git add -N .` 먼저).
6. `<OUT>/notes.json` 을 쓴다:
   `{"app":"", "screens":["home",…], "palette":[{"role":"앱 말 이름","use":"어디에 쓰는지(사용자 말)","light":"#","lightHC":"#","dark":"#","darkHC":"#","contrast":{"light":4.9,…}}], "changes":["주황 경고 글자 9곳 → Warn", …], "concerns":["…"]}`
   문장은 한국어, 사용자가 읽는 말로.

`<SCR>` = /private/tmp/claude-501/-Users-hyunholee-Documents-workspace-Auto/81ea7f04-6e3a-4443-9fdf-a02958b4de30/scratchpad
`<OUT>` = `<SCR>/shots/<앱 이름>/`

## 보고 (한국어, 짧게)
찍은 파일 목록, 팔레트 한 줄 요약, 못 한 것과 이유. 시뮬레이터를 끄고 끝낸다.

## 겪은 일 (앞 앱들에서)
- 다른 세션이 띄운 시뮬레이터는 쓰지도 끄지도 말고, 설정(모양 · 대비)도 바꾸지 않는다. 내 시뮬레이터 하나를 따로 부팅해 쓰고 끈다.
- 블랙프라이데이 세일 창이 홈을 가린다: 시뮬레이터 앱 기본값 `leeo.sale.snoozedUntil` 에 미래 시각을 넣어 넘긴다.
- iCloud 를 쓰는 앱은 서명 없이 빌드하면 켜자마자 꺼진다 → 서명해서 빌드.
- 앱 전체를 덮는 `.tint(...)` 가 앱 색을 가릴 수 있다. 보이면 메모(concerns)에 적는다.
- 다크 모드 꽉 찬 단추는 흰 글자가 안 되면 어두운 글자로(그 사실을 메모에).
- `simctl spawn ... defaults write <번들ID>` 가 안 먹으면 앱 컨테이너 안의 Preferences plist 경로로 직접 쓴다.
- LeeoKit 실행 횟수(`leeo.engagement.launchCount`)가 쌓이면 질문 창 등이 화면을 가릴 수 있다 → 찍을 때마다 1로 되돌린다.
- 한 앱에 30분을 넘기지 않는다. 막히면 찍을 수 있는 것만 찍고 메모에 적는다.
- 찍을 화면은 바뀐 색이 실제로 많이 보이는 화면으로 고른다. 메인에 앱 색이 거의 안 보이면 색이 보이는 화면(단추 · 경고 · 요금제 등)을 하나 더 찍는다.
- **디스크가 거의 찼다(남은 공간 약 9GB).** 빌드 산출물은 `<SCR>/dd-<앱>` 에 두고, 끝나면(찍기와 patch 저장 뒤) 반드시 `rm -rf` 로 지운다. 워크트리 안 `build/` 도 지운다. 시작할 때 `df -h /System/Volumes/Data` 로 3GB 미만이면 멈추고 보고한다.

## 새 짜임은 스위치 뒤에 (2026-12-04 사용자 결정)

화면 짜임을 바꾸는 시안은 한 번에 켜서 내지 않는다. 작업 전 `git pull`, LeeoKit 3.65.0 이상.
- 새 짜임은 `@AppStorage(LeeoPreview.key("design.new"))` 가 켜졌을 때만 보이고 기본은 꺼짐. Spec `roadmap` 에 `LeeoRoadmapItem.newDesign()`.
- 지금 화면은 `Legacy*` 파일로 그대로 남긴다. 색 · 아이콘은 스위치로 못 나누니 바로 적용.
- 새 화면 스크린샷은 실행 인자 `-leeo.preview.design.new YES`, 스위치를 끈 기본 화면도 깨지지 않았는지 함께 찍는다.
