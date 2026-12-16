# LeeoKit 이 기기 밖으로 보내는 데이터 — 항목별 정리 (App Store 개인정보 라벨용)

- 작성일: 2026-12-12
- 대상: LeeoKit v3.73.1 (`main` 55c95af), `Sources/LeeoKit/**`
- 이 문서는 코드에서 확인한 **사실**과 Apple 라벨 **분류 후보**만 적는다. 법적 판단은 하지 않는다.
- 파일:줄은 모두 `Sources/LeeoKit/` 기준이다.
- "허브 컨테이너" = 앱 Spec 의 `feedback.containerIdentifier`. Leeo 앱들은 보통 `iCloud.com.Ysoup.FeedbackHub` 하나를 같이 쓴다(FeedbackHubViewer `Services/CloudKitService.swift:61`).

---

## 0. 먼저 알아야 할 공통 사실 (모든 public DB 레코드에 해당)

1. **public DB 의 모든 레코드에는 CloudKit 이 `creatorUserRecordID` 를 자동으로 붙인다.** 사용자가 iCloud 에 로그인해 있지 않으면 public DB 에 쓸 수 없다. 그래서 LeeoKit 이 public DB 에 쓰는 레코드는 하나도 빠짐없이 그 사람의 iCloud 계정에서 나온 "컨테이너 안 사용자 ID"(`_` 로 시작하는 recordName)를 달고 간다.
   - 이 ID 는 **같은 컨테이너 안에서는 재설치해도, 기기가 달라도, 앱이 달라도 같다.** 허브 컨테이너를 같이 쓰는 Leeo 앱 전부에서 한 사람이 같은 ID 로 보인다. 컨테이너가 다르면 값도 다르다.
   - 이름, 이메일, Apple ID 그 자체는 아니다. 다만 개발자(컨테이너 소유자)는 이 값으로 레코드들을 한 사람 단위로 묶을 수 있다.
   - **개발자는 실제로 이 값을 써서 묶는다.** FeedbackHubViewer 는 피드백을 `creatorID` 로 사람별로 센다(`FeedbackHubViewer/Models/Feedback.swift:140`, `Store/FeedbackStore.swift:1617-1644`). 채택 지갑 레코드 이름에도 그 사용자 ID 가 들어간다(`Feedback/LeeoFeedbackWallet.swift:125`, `:147`).
   - LeeoKit 쪽 주석 "설치 식별자조차 붙이지 않는다(크래시)"(`Diagnostics/LeeoDiagnostics.swift:22-23`)와 화면 문구 "누가 보냈는지도 알 수 없어요"(`Privacy/LeeoDataPromise.swift:130`)는 **앱이 직접 넣는 필드**만 놓고 하면 맞는 말이다. 그러나 CloudKit 이 저장하는 `creatorUserRecordID` 메타데이터는 이 말에 들어 있지 않다. 그래서 아래 표의 "사용자와 연결" 칸은 대부분 "불확실" 로 적었다.
2. **private DB** 레코드는 사용자 본인의 iCloud 에만 있다. 개발자는 Dashboard 에서도 볼 수 없다. 개발자가 읽을 수 없으므로 Apple 이 말하는 "수집(collect)"에 들지 않을 가능성이 크다(불확실 — Apple 정의상 "개발자 또는 제3자가 접근 가능"한지가 기준).
3. **옵트아웃 스위치는 하나다.** `LeeoImprovementData.isOn`(UserDefaults 키 `leeo.sendsImprovementData`, 기본값 **켜짐**)이다(`Privacy/LeeoDataPromise.swift:28-35`). 사용자는 앱이 `LeeoDataPromiseLink` 를 설정에 넣어 둔 경우에만 이 스위치를 볼 수 있다. 이 스위치를 보는 코드는 다음 세 곳뿐이다.
   - 사용 스냅숏 `Usage/LeeoUsageReporter.swift:171`
   - 사용 이벤트 `Usage/LeeoUsageReporter.swift:250`
   - 크래시·행·디스크쓰기 진단 `Diagnostics/LeeoDiagnostics.swift:92`
   - ⚠️ **성능 묶음(MetricKit `MXMetricPayload` → CrashReport kind `metrics`)은 이 스위치를 보지 않는다**(`Diagnostics/LeeoDiagnostics.swift:141-142`). 사용자가 스위치를 꺼도 버전마다 한 건이 나간다. 화면 문구 "끄면 아무것도 보내지 않아요"(`Privacy/LeeoDataPromise.swift:130`)와 맞지 않는다.
4. **installID** (`Usage/LeeoUsageReporter.swift:76-86`)
   - 만드는 법: 처음 쓰일 때 `UUID().uuidString` 를 만들어 `UserDefaults.standard` 의 `leeo.usage.installID` 에 저장한다. 기기 ID(IDFV/IDFA)나 계정에서 나온 값이 아니다.
   - 다음 경우에는 새로 생긴다. 앱을 지우고 백업 복원 없이 다시 설치할 때, 또 다른 기기에서 새로 설치할 때.
   - ⚠️ **다음 경우에는 그대로 남을 수 있다.**
     - (a) LeeoVault 가 `UserDefaults.standard` 도메인을 통째로 떠서 iCloud private DB 에 올리고, 복원할 때 되돌린다(`Vault/LeeoVault.swift:172-178`, `:276-282`, `:443`). 새 기기나 재설치 뒤에 금고 복원을 하면 같은 installID 가 돌아온다.
     - (b) iOS 기기 백업·복원이나 기기 이전도 UserDefaults 를 옮긴다(iOS 기본 동작).
   - 그래서 주석의 "재설치하면 새로 생긴다"(`Usage/LeeoUsageReporter.swift:78`)는 위 두 경우가 아닐 때만 맞다.
5. **언제 아무것도 안 나가나:** 단위 시험 실행 중일 때(`AppSpec/LeeoKitBootstrap.swift:79`), 그리고 iCloud 미로그인일 때(public 쓰기는 모두 실패하거나 앞에서 걸러진다).

---

## 1. CloudKit 저장 — 전수 목록

### 1-1. 사용 스냅숏 `UsageSnapshot` (public, 허브 컨테이너)
- 근거: `Usage/LeeoUsageReporter.swift:143-203`
- recordName: `usage-<installID>`(`:177`). 설치마다 1건이고, 보낼 때마다 덮어쓴다(upsert).
- 필드(`:181-194`):

| 필드 | 들어가는 값 |
|---|---|
| `appId` | `Spec.feedback.appIdentifier`(앱 구분값, 있으면) |
| `appName` | `Spec.appName` |
| `appVersion` | CFBundleShortVersionString |
| `platform` | "iOS" / "macCatalyst" / "macOS" / "unknown" |
| `osVersion` | "major.minor.patch" |
| `locale` | `Locale.current.identifier` (예: `ko_KR`, 언어+지역) |
| `launchCount` | 실행 횟수(LeeoEngagement, 기기 안 UserDefaults) |
| `eventCount` | 의미 있는 행동 횟수 |
| `daysSinceInstall` | 처음 쓴 날부터 지난 일수 |
| `installDate` | 처음 쓴 날짜 (UserDefaults, `Review/LeeoEngagement.swift:35-38`) |
| `lastActiveAt` | 보낸 시각 |
| `metrics` | 앱이 `report(metrics:)` 로 넘긴 `[String: Double]` JSON. bootstrap 경로는 빈 값(`AppSpec/LeeoKitBootstrap.swift:106`). 앱이 직접 넣으면 내용은 앱마다 다르다 |
| (자동) `creatorUserRecordID` | 0-1 참고 |

- 언제 보내나: `LeeoKit.bootstrap` 이 앱 시작 때 1회 보낸다. 앞선 전송 뒤 12시간이 안 지났으면 건너뛴다(`:173-174`).
- 끌 수 있나:
  - 사용자: `LeeoImprovementData` 스위치(`:171`)
  - 앱: `Spec.analytics` 가 `LeeoNoopAnalytics`(기본값)면 bootstrap 이 아예 켜지 않는다(`AppSpec/LeeoKitBootstrap.swift:103`). `bootstrap(usageReporting: false)` 로도 끈다.
- 필수/선택: 앱이 analytics 싱크를 꽂았을 때만 켜진다(선택).

### 1-2. 사용 이벤트 `UsageEvent` (public, 허브 컨테이너)
- 근거: `Usage/LeeoUsageReporter.swift:248-266`
- 레코드: 이벤트 1건마다 새 레코드 1개(recordName 은 CloudKit 자동 UUID).
- 필드: `appId`, `appName`, `event`(이벤트 이름), `appVersion`, `platform`, **`installID`**, `occurredAt`(+ 자동 `creatorUserRecordID`)
- 파라미터는 보내지 않는다. `LeeoUsageAnalytics.track` 은 `event.usageName` 만 넘긴다(`Analytics/LeeoAnalytics.swift:144-146`).
- LeeoKit 이 스스로 보내는 이벤트 이름:

| 이벤트 | 언제 | 근거 |
|---|---|---|
| `app_open` | 하루 한 번, 앱이 앞으로 올 때 | `Usage/LeeoUsageReporter.swift:334-358`, `:394-415` |
| `core_action:<행동>` | 앱이 부를 때, 행동마다 하루 한 번 | `:241-243`, `Analytics/LeeoAnalytics.swift:160-162` |
| `paywall_shown` / `paywall_shown:<계기>` | 페이월이 뜰 때 | `Paywall/LeeoPaywallView.swift:111`, `Analytics/LeeoAnalytics.swift:74` |
| `purchase_started`, `purchase_completed` | 구매 시도와 성공. 상품 ID 는 이름에 안 붙는다 | `Paywall/LeeoStore.swift:247`, `:263` |
| `purchase_failed:<cancelled/pending/unknown/unverified/오류이유>` | 구매 실패 | `Paywall/LeeoStore.swift:255-278` |
| `purchase_restored` | 구매 복원 | `Paywall/LeeoStore.swift:321` |
| `handoff_sent`, `handoff_received` | 앱 사이 넘기기 | `Handoff/LeeoAppHandoff.swift:182`, `:236` |
| `cross_promo_opened`, `cross_promo_closed` | 다른 앱 권하기 카드 | `CrossPromo/LeeoCrossPromoCard.swift:121-133` |
| `support_ask_shown` | 후원 요청이 보일 때 | `Tip/LeeoSupportAsk.swift:157` |
| `interview_shown`, `interview_sent:<survey/interview>` | 인터뷰 시트 | `Review/LeeoInterview.swift:158`, `:373` |
| `voice_shown:<질문>`, `voice_sent:<질문>` | 한 문장 질문 | `Review/LeeoVoice.swift:187-200` |
| `launch_incomplete:<이름>` | 앱이 크래시 루프 가드를 쓸 때. 한 번에 최대 3건 | `Diagnostics/LeeoCrashLoopGuard.swift:350-365` |
| 앱 고유 이벤트(`.custom`) | 앱이 정함 | — |

- 끌 수 있나: 사용자 스위치(`:250`). 앱 쪽에서는 `Spec.analytics` 를 noop 로 두면 LeeoKit 내부 이벤트가 나가지 않는다. `Spec.sendsDailyAppOpen = false` 로 두면 `app_open` 자동 전송만 꺼진다(`AppSpec/LeeoAppSpec.swift:78`, `:124`).
- 필수/선택: 선택(analytics 싱크를 꽂은 앱만).

### 1-3. 크래시 · 행 · 디스크쓰기 진단 `CrashReport` (public, 허브 컨테이너)
- 근거: `Diagnostics/LeeoDiagnostics.swift:90-134`, 업로드 `:199-221`
- 출처: MetricKit `MXDiagnosticPayload`. iOS 가 하루 한 번쯤 묶어서 준다. iOS 전용이다(macOS·Catalyst 는 아무것도 하지 않음, `:60`, `:224-233`).
- kind: `crash` / `hang` / `disk_write`. 한 페이로드에서 종류마다 최대 5건(`:69`).
- 필드:

| 필드 | 들어가는 값 |
|---|---|
| `appId` | 앱 구분값 |
| `kind` | 위 셋 중 하나 |
| `detail` | 종료 사유 / 행 시간 / 쓰기량 |
| `appVersion` | 보낼 때 깔린 버전 |
| `osVersion` | OS 버전 |
| `deviceType` | 기종 식별자 (예: `iPhone17,2`) |
| `stack` | 콜스택 텍스트(프레임과 바이너리 UUID) |
| `occurredAt` | 일어난 시각 |
| `buildNumber` | 빌드 번호 |
| `exceptionType`, `exceptionCode`, `signal` | 크래시일 때만 |
| (자동) `creatorUserRecordID` | 0-1 참고 |

- installID 는 붙이지 않는다(필드를 보면 확인된다).
- 끌 수 있나:
  - 사용자: 스위치(`:92`)
  - 앱: `bootstrap(diagnostics: false)`(`AppSpec/LeeoKitBootstrap.swift:94`), 또는 `start(isEnabled:)` 로 원격 킬스위치를 건다(`:82`).
- 필수/선택: **기본으로 켜진다.** analytics 싱크가 없는 앱도 bootstrap 만 부르면 켜진다.

### 1-4. 성능 묶음 `CrashReport` kind=`metrics` (public, 허브 컨테이너)
- 근거: `Diagnostics/LeeoDiagnostics.swift:141-165`, `Diagnostics/LeeoMetricsSummary.swift`
- `detail` 한 줄에 담는 것: 첫 화면까지 걸린 시간 중앙값(`launch_ms`), 행 시간, 앞에 떠 있던 시간, 최대 메모리. `stack` 은 빈 값이다. 나머지 필드는 1-3 과 같다.
- 언제: **앱 버전마다 한 번.** UserDefaults `leeo.metrics.sentVersion` 으로 막는다. 앞에 1분 이상 떠 있던 날의 묶음만 쓴다.
- 끌 수 있나: ⚠️ **사용자 스위치를 보지 않는다**(`:142`). 끄는 길은 앱의 `bootstrap(diagnostics:false)` 와 `isEnabled` 훅뿐이다.

### 1-5. 피드백 `Feedback` (public, 허브 컨테이너) — 사용자가 직접 보낸다
- 근거: `Feedback/LeeoFeedbackService.swift:489-581`
- recordType 은 `Spec.feedback.recordType`(기본 `Feedback`, `AppSpec/LeeoAppSpec.swift:191`).
- 필드:

| 필드 | 들어가는 값 |
|---|---|
| `type` | `bug`/`feature`/… 또는 `survey`/`interview`/`voice.*`/`tip` |
| `message` | 사용자가 쓴 글(질문과 답을 조립한 것) |
| `deviceInfo` | 자동 첨부 정보(아래) |
| `contactName` | 사용자가 넣었을 때만 |
| `contactEmail` | 사용자가 넣었을 때만 |
| `appVersion`, `locale`, `platform` | 앱 버전, 언어+지역, 플랫폼 |
| `appId`, `appName` | 허브 모드일 때 |
| `screenshot1~3` (CKAsset, JPEG) | `acceptsScreenshots == true`(기본 false)이고 사용자가 붙였을 때만 |
| (자동) `creatorUserRecordID` | 0-1 참고 |

- `deviceInfo` 첫 줄: `App <버전> (<빌드>) | <기종 식별자> | <OS 버전>`(`:590-601`)
- 그 아래 줄들:
  - 앱이 넘긴 `extraInfo`(보낸 화면, Pro 여부 같은 것, 앱마다 다름)
  - 버그 분류를 고르면 **묻지 않고 붙이는 진단**(`Feedback/LeeoBugProbe.swift`, 분류별 목록 `Feedback/LeeoBugCategory.swift:273-284`). 보내기 전에 "자동 첨부 정보" 카드에 그대로 보인다(`Feedback/LeeoFeedbackView.swift:626`).

    | 진단 | 내용 |
    |---|---|
    | `device` | 남은 저장 공간, 메모리 크기, 저전력 모드, 발열 |
    | `purchases` | **보유 상품 ID, 구매일, 가족 공유 여부, 만료일, 환불(회수)된 상품과 날짜** |
    | `appReceipt` | **처음 받은 날**, 처음 받은 빌드, 설치 환경 |
    | `storefront` | **App Store 국가**, 결제 가능 여부 |
    | `iCloud` | 계정 상태 |
    | `notifications` | 알림 설정, 대기 중인 알림 수 |
    | `widgets` | 놓인 위젯 종류 |
    | `display` | 선호 언어 3개, 앱 언어, 지역, 글자 크기, 굵은 글씨, 다크 모드 |

- 언제: 사용자가 "보내기"를 누를 때만(`Feedback/LeeoFeedbackView.swift:715-739`). 앱 안 피드백 화면은 iCloud 에 로그인돼 있어야 한다(`Feedback/LeeoFeedbackService.swift:541-546`).
- 회신 이름·이메일 칸은 앱이 `showsContactFields: true` 로 열 때만 보인다(기본 false, `Feedback/LeeoFeedbackView.swift:82`). 입력한 값은 이 기기 UserDefaults 에도 기억해 둔다(`Feedback/LeeoFeedbackService.swift:470-476`).
- 끌 수 있나: 사용자 스위치와 상관없다. 사용자가 스스로 보낼 때만 나간다.
- 메일로 대신 보낼 때(1-14)는 같은 내용이 메일로 간다.

### 1-6. 인터뷰 · 설문 (Feedback 레코드, `type` = `survey` / `interview`)
- 근거: `Review/LeeoInterview.swift:364-387`, 대상 조건 `:142-153`, 줄 구성 `:166-185`
- `message`: "어떻게 알게 되셨어요?" 답(App Store 검색/추천/친구/SNS/웹/기타)과 "어떤 일에 쓰세요?" 자유 입력
- `contactEmail`: 인터뷰에 응하면 **이메일 또는 메신저 ID**("KakaoTalk: id" 꼴)
- `deviceInfo` 추가 줄: `알게 된 곳:`, `설치: N일`, `핵심 행동: N`, `실행: N`, `연락 방법: <채널>`, `보상 안내: …`
- 언제: 7일 이상 쓰고 핵심 행동을 3회 이상 한 사람(핵심 행동을 안 보내는 앱이면 5회 이상 실행)에게, 핵심 행동 직후 설치마다 한 번 시트를 띄운다. 사용자가 "보내기"를 눌렀을 때만 전송한다.
- 끌 수 있나:
  - 앱: 루트 화면에 `.leeoInterviewSurvey(Spec.self)` 를 달아야만 동작한다(`:428-432`). Spec `interview = .off` 로 끈다(`AppSpec/LeeoAppSpec.swift:100`, 기본 `isEnabled: true`).
  - 사용자: 닫으면 끝이고 다시 묻지 않는다.
- README 도 "연락처 정보 — 이메일 주소(개발자 연락용, 사용자와 연결)"를 라벨에 더하라고 적어 두었다(`README.md:878-879`).

### 1-7. 한 문장 질문 Voice (Feedback 레코드, `type` = `voice.useful` / `voice.unmet` / `voice.wish` / `voice.notPaid`)
- 근거: `Review/LeeoVoice.swift:313-336`, 줄 구성 `:120-129`
- `message`: 사용자가 쓴 한 문장
- `deviceInfo` 추가 줄: `질문:`, `쓸모: n/3`, `설치: N일`, `유료: 예/아니오`(**구매 여부**)
- 언제: `.leeoSatisfactionCheck` 를 단 앱은 저절로 들어간다(`Review/LeeoReviewGate.swift:106-130`). `.leeoVoiceCheck` 로 따로 달 수도 있다. 사용자가 보낼 때만 전송한다.
- 끌 수 있나: Spec 스위치가 **없다.** 만족도 체크를 단 앱은 끌 수 없다(불확실 — 정책 인자로 간격만 바꿀 수 있음).

### 1-8. 팁 한 마디 (Feedback 레코드, `type` = `tip`)
- 근거: `Tip/LeeoTipJarView.swift:36-51`, `:273-288`
- `message`: 사용자가 쓴 한 마디(최대 500자)
- `deviceInfo` 추가 줄: `응원: N번째`, `단계: <후원 단계>`(**구매 내역에서 나온 값**)
- 언제: 팁을 낸 뒤 사용자가 쓰고 "보내기"를 눌렀을 때만.

### 1-9. 피드백 읽음 확인 `FeedbackReply` (public, 허브 컨테이너)
- 근거: `Feedback/LeeoFeedbackReplies.swift:274-301`
- recordName `read-<피드백 recordName>`
- 필드: `feedbackID`, `message`(사용자가 읽은 **개발자 답장 글**을 그대로), `appId`
- 언제: 답장이 있는 사용자가 답장을 열 때, 또는 다음 갱신 때 다시 보낸다(`:265`). 백그라운드 새로고침도 부른다(`Feedback/LeeoFeedbackReplyNotice.swift:101`, `:211`).
- 답장을 받아 오는 일(읽기)은 사용자가 보낸 피드백 ID 로만 한다(`:228-262`).
- 성격: 사용자가 만든 내용이 아니고, "읽었다" 신호다.

### 1-10. 채택 지갑 사용 `LeeoFeedbackSpend` (public, 허브 컨테이너)
- 근거: `Feedback/LeeoFeedbackWallet.swift:206-249`
- recordName `feedbackspend-<번들>-<iCloud 사용자 recordName>-<n>`. **레코드 이름 안에 사용자 ID 가 있다.**
- 필드: `tier`, `cost`, `poolKey`, `appStoreID`, `code`(꺼낸 오퍼 코드)
- 언제: 사용자가 채택 포인트로 Plus·Pro 를 바꿀 때.
- 함께 `LeeoOfferCodeClaim` 레코드가 생긴다(1-11).

### 1-11. 오퍼 코드 가져가기 · 발급 · 환불 표시 `LeeoOfferCodeClaim` (public, 선물 설정의 컨테이너 — 보통 허브)
- 근거: `Gift/LeeoOfferCodePool.swift:52-95`, 환불 `Gift/LeeoGiftStore.swift:331-343`

| recordName | 필드 |
|---|---|
| `offerclaim-<묶음 레코드>` | `transactionId`, `bundleId` |
| `offerissue-<번들/묶음>-<결제 번호>` | `code`, `transactionId`, `bundleId`, `poolRecord` |
| `offerrefund-<번들>-<결제 번호>` | `code`, `transactionId`, `bundleId` |

- `transactionId` 의 값:
  - 선물 결제일 때: **StoreKit 결제 번호**(`Gift/LeeoGiftStore.swift:305`)
  - 피드백 선물일 때: `feedback-<피드백 ID>`(`Feedback/LeeoFeedbackReplies.swift:309`)
  - 지갑일 때: `feedbackspend-<사용자ID>-<n>`(`Feedback/LeeoFeedbackWallet.swift:283`)
- 언제: 선물을 사거나 채택 선물·지갑 코드를 꺼낼 때. 사용자 행동에서 시작한다.
- 공개 범위: 주석상 Security Role 은 기본값(World read)이다(`Gift/LeeoOfferCodePool.swift:19-20`). 그렇다면 다른 사용자도 레코드 이름을 알면 읽을 수 있다(불확실 — Dashboard 설정에 달림).

### 1-12. 선물 받기 기록 `LeeoGiftRedemption` / 시험 선물 `LeeoGift` (public)
- 근거: `Gift/LeeoGiftStore.swift:362-371`(시험 선물, 개발자 전용), `:398-406`, `:441-450`
- 받기 기록 필드: `jws`(**보낸 사람의 서명된 StoreKit 결제 전체**), `code`
- 예전 자체 코드 선물을 받는 길로만 남아 있다. 새로 보내는 선물은 오퍼 코드 방식(1-11)을 쓴다.

### 1-13. private DB (사용자 본인 iCloud, 개발자는 볼 수 없음)

| 레코드 | 근거 | 내용 | 언제 / 끄기 |
|---|---|---|---|
| `LeeoBackup.<번들>.<0-2>` | `Vault/LeeoVault.swift:561-588` | 앱 데이터 전체 묶음(`archive` 자산: Documents · Application Support · 앱 그룹 · **UserDefaults**), `appId`, `createdAt`, `appVersion`, `device`(iOS 는 `UIDevice.model` = "iPhone", **macOS 는 `Host.current().localizedName` = 컴퓨터 이름**, `:456-463`), `bytes` | 하루 한 번(20시간 간격). 사용자: 금고 화면 토글(`iCloudEnabled`, 기본 켬 `:113`). 앱: `Spec.vaultUsesICloud = false` |
| `LeeoSupporter/supporter` | `Tip/LeeoSupporter.swift:166-195` | `tips`: "번들\|결제 번호\|잔 수" 줄 목록(구매 내역) | 팁 화면·동기화 때 |
| `LeeoForeverPass/foreverpass` | `Ladder/LeeoForeverPass.swift:113-145` | `passes`: 평생 패스 결제 JWS 목록 | 패스를 산 앱이 갱신할 때 |
| `LeeoGiftClaims/giftclaims-<번들>` | `Gift/LeeoGiftStore.swift:544-560` | `transactionIds` | 선물을 받을 때 |

### 1-14. 쓰기 없음(읽기만)
- `RemoteFlags`(`flags_<appId>`, `RemoteFlags/LeeoRemoteFlags.swift:121-140`), 공지(`Notice/LeeoNotice.swift:191-215`), 답장, 지갑, 오퍼 코드 묶음은 읽기만 한다. 요청에는 고정 recordName 이나 사용자가 보낸 피드백 ID 만 실린다. public DB 읽기는 로그인 없이도 될 수 있다.

---

## 2. CloudKit 밖 네트워크 · 그 밖의 경로

| 경로 | 근거 | 보내는 것 | 빈도 |
|---|---|---|---|
| iTunes Lookup (업데이트 확인) | `Update/LeeoUpdate.swift:110-132` | GET `itunes.apple.com/lookup?bundleId=<번들>&country=<지역코드>` | 반나절에 한 번 |
| iTunes Lookup (다른 앱 권하기) | `CrossPromo/LeeoCrossPromoCard.swift:31-43` | GET `?id=<앱ID>&country=<지역코드>` | 카드를 보일 때 |
| GitHub raw `sale.json` | `Sale/LeeoSale.swift:86`, `:122-134` | GET, 따로 붙이는 값 없음 | 반나절에 한 번 |
| GitHub raw `family-apps.json` | `CrossPromo/LeeoCrossPromo.swift:62`, `:96-106` | GET | 하루 한 번 |
| GitHub raw `pass-apps.json` | `Ladder/LeeoForeverPassApps.swift:40`, `:103-113` | GET | 하루 한 번 |
| 메일 폴백 (MFMailCompose / mailto) | `Feedback/LeeoFeedbackView.swift:741-805`, `Feedback/LeeoMailComposer.swift:28-37` | 피드백 글, 자동 첨부 정보, 이름·이메일, 사진. 사용자 메일 앱으로 사용자가 보낸다 | 사용자가 고를 때 |
| 팁 화면 메일 (고마운 사람들) | `Tip/LeeoTipJarView.swift:333-345` | 사용자가 쓰는 메일(이름, 주문 번호) | 사용자가 고를 때 |
| App Store / 웹 링크 열기 | 여러 곳(`openURL`) | 링크 열기뿐 | — |

- URLSession 요청은 모두 GET 이고, 식별자·쿠키·사용자 데이터를 따로 붙이지 않는다. 서버(Apple, GitHub)는 IP 와 요청 URL(번들 ID, 지역 코드)을 받는다. 라벨 대상이 아닐 가능성이 크다(불확실 — Apple·GitHub 가 받는 IP 는 개발자가 수집하는 것이 아님).
- 서드파티 SDK, IDFA, IDFV, 위치, 연락처 API 사용은 **없다.** `ASIdentifierManager` · `identifierForVendor` · `CLLocation` · `NSUbiquitousKeyValueStore` 는 검색 결과 0건이다.

---

## 3. 라벨 분류 후보 표

표기: 추적 = Apple 의 "Tracking"(다른 회사 데이터와 연결하거나 데이터 브로커에 넘김). LeeoKit 에는 그런 코드가 없다.

| # | 데이터 항목 | 출처 | Apple 분류 후보 | 목적 후보 | 사용자와 연결? | 추적? |
|---|---|---|---|---|---|---|
| A | installID (UUID) | 1-2 | 식별자 ▸ 기기 ID | 분석 | 불확실 — 값 자체는 무작위지만 같은 레코드에 `creatorUserRecordID` 가 붙는다. Vault·iOS 백업 복원 때 유지된다 | 아니오 |
| B | iCloud 컨테이너 사용자 ID (`creatorUserRecordID`, 지갑·spend 레코드 이름) | 모든 public 레코드, 1-10 | 식별자 ▸ 사용자 ID | 앱 기능(지갑·선물·피드백 채택) · 분석 | 예 — 계정 단위 ID 이고, 허브가 실제로 사람별로 묶는다(FeedbackStore:1617) | 아니오 |
| C | 앱 버전, OS, 플랫폼, 기종, locale | 1-1·1-2·1-3·1-5 | (단독으로는 라벨 항목 아님. 진단·사용 데이터에 딸림) | 분석 | — | 아니오 |
| D | 실행 횟수, 행동 횟수, 설치일, 마지막 활동, app_open, 이벤트 이름 | 1-1·1-2 | 사용 데이터 ▸ 제품 상호 작용 | 분석 | 불확실 — A·B 와 같음 | 아니오 |
| E | 페이월 노출, 구매 시작·완료·실패 이벤트 | 1-2 | 사용 데이터 ▸ 제품 상호 작용 (구입 ▸ 구입 내역 후보도 있음: 불확실 — 상품 ID·금액은 안 보냄) | 분석 | 불확실 — A·B | 아니오 |
| F | 앱별 `metrics` JSON | 1-1 | 사용 데이터 ▸ 제품 상호 작용 또는 기타 (앱마다 내용 확인 필요) | 분석 | 불확실 | 아니오 |
| G | 크래시·행 콜스택, 종료 사유, 예외, 신호 | 1-3 | 진단 ▸ 충돌 데이터 | 분석 (앱 기능도 가능) | 불확실 — installID 는 없지만 `creatorUserRecordID` 가 붙는다. README 는 "미연결"로 신고하라고 적음 | 아니오 |
| H | 디스크 쓰기 예외, 성능 묶음(launch_ms, 행 시간, 메모리) | 1-3·1-4 | 진단 ▸ 성능 데이터 | 분석 | 불확실 — G 와 같음 | 아니오 |
| I | 피드백 본문, 버그 답, 설문·Voice·팁 한 마디 | 1-5~1-8 | 사용자 콘텐츠 ▸ 고객 지원 (설문·Voice 는 ▸ 기타 사용자 콘텐츠 후보) | 앱 기능(지원) · 제품 개선(분석) | 예 쪽에 가까움 — B 로 묶이고, 연락처가 있으면 사람이 드러남 | 아니오 |
| J | 증상 사진(JPEG) | 1-5 (`acceptsScreenshots` 켠 앱만) | 사용자 콘텐츠 ▸ 사진 또는 비디오 (또는 고객 지원) | 앱 기능(지원) | 예 쪽 — I 와 같음 | 아니오 |
| K | 회신 이메일 | 1-5 (`showsContactFields` 켠 앱), 1-6 | 연락처 정보 ▸ 이메일 주소 | 앱 기능(지원·인터뷰 연락) | 예 | 아니오 |
| L | 회신 이름 | 1-5 | 연락처 정보 ▸ 이름 | 앱 기능 | 예 | 아니오 |
| M | 메신저 ID(KakaoTalk·LINE·WhatsApp 등) | 1-6 | 연락처 정보 ▸ 기타 사용자 연락처 정보 | 앱 기능(인터뷰 연락) | 예 | 아니오 |
| N | 버그 진단: 보유 상품·구매일·환불 이력·처음 받은 날 | 1-5 (purchase·dataLoss 분류) | 구입 ▸ 구입 내역 | 앱 기능(지원) | 예 쪽 — I 와 같음 | 아니오 |
| O | 버그 진단: 저장 공간·메모리·발열·알림 설정·위젯·글자 크기 | 1-5 | 진단 ▸ 기타 진단 데이터 | 앱 기능(지원) | 예 쪽 — I 와 같음 | 아니오 |
| P | App Store 국가, 지역 (storefront·display·locale) | 1-5·1-1 | 불확실 — 위치 ▸ 대략적 위치로 볼지 정해야 함(국가 단위라 보통 위치로 안 본다는 해석이 많음). Apple 정의 확인 필요 | 분석 · 앱 기능 | — | 아니오 |
| Q | Voice `유료: 예/아니오`, 팁 `응원: N번째`·`단계` | 1-7·1-8 | 구입 ▸ 구입 내역 (불확실 — 여부·횟수만) | 분석 · 앱 기능 | 예 쪽 — I 와 같음 | 아니오 |
| R | 인터뷰 `알게 된 곳`, `설치 N일`, `핵심 행동 N`, `실행 N` | 1-6 | 사용 데이터 ▸ 제품 상호 작용 (알게 된 곳은 기타 데이터 후보) | 분석 | 예 쪽 — K 와 함께 감 | 아니오 |
| S | 읽음 확인(답장 글 사본) | 1-9 | 사용 데이터 ▸ 제품 상호 작용 (불확실) | 앱 기능 | 예 — B | 아니오 |
| T | 오퍼 코드 · StoreKit 결제 번호 · 선물 JWS | 1-10~1-12 | 구입 ▸ 구입 내역 | 앱 기능(선물·보상) | 예 — B, 그리고 레코드 이름에 사용자 ID | 아니오 |
| U | private DB 백업 · 후원 장부 · 평생 패스 · 선물 claims | 1-13 | 수집 아님 후보 (개발자가 접근할 수 없음) | 앱 기능 | 불확실 — Apple 의 "수집" 정의 확인 필요 | 아니오 |
| V | URLSession GET (lookup·json) | 2 | 수집 아님 후보 | 앱 기능 | 아니오 | 아니오 |

---

## 4. Apple '선택적 공개(Optional Disclosure)' 예외 후보

Apple 은 다음 조건을 **모두** 만족하는 데이터를 라벨에서 뺄 수 있게 한다(App Privacy Details 문서, 원문 확인 필요).
- 추적이나 광고·마케팅에 쓰지 않는다.
- 드물게 일어나고, 앱의 주 기능이 아니며, 사용자에게 선택이다.
- 사용자가 화면에서 무엇을 보내는지 분명히 알고, **그 양식에 사용자 이름이나 계정 이름이 눈에 띄게 보이며**, 매번 직접 보내기를 고른다.

| 항목 | 해당 가능성 | 걸리는 점 |
|---|---|---|
| 피드백 본문·사진·자동 첨부 정보(1-5) | 후보 | 사용자가 매번 "보내기"를 누르고, 자동 첨부 정보가 화면에 보인다. 그러나 **양식에 사용자 이름·계정 이름을 보여 주지 않는다**(LeeoFeedbackView). `creatorUserRecordID` 는 화면에 안 보인다. 버그 진단(구매 이력 등)은 사용자가 고르지 않고 자동으로 붙는다(보이기는 함) |
| 회신 이름·이메일(1-5) | 후보 | 위와 같다. 칸이 선택이고 비우면 안 간다 |
| 팁 한 마디(1-8) | 후보 | 드물고 선택이다. 계정 이름 표시는 없다 |
| Voice 한 문장(1-7) | 불확실 | 시트를 **앱이 먼저 띄운다**(사용자가 찾아간 양식이 아님). 대상 조건이 맞으면 반복해서 묻는다 |
| 인터뷰·설문(1-6) | 불확실 | 앱이 먼저 띄우지만 설치마다 한 번이다. README 는 이미 "연락처 정보 — 이메일(연결)"로 신고하라고 적었다 |
| 크래시·성능·사용 통계(1-1~1-4) | 해당 없음 | 사용자가 보내기를 고르지 않는다(기본 켜짐, 자동 전송) |
| 선물·지갑·오퍼 코드(1-10~1-12) | 해당 없음 가능성 큼 | 앱 기능(구매·보상)에 들어 있다 |

---

## 5. 앱마다 라벨을 정할 때 확인할 스위치

| 앱 쪽 설정 | 바뀌는 것 |
|---|---|
| `Spec.analytics` (기본 `LeeoNoopAnalytics`) | noop 이면 1-1·1-2 가 bootstrap 에서 켜지지 않는다. 다만 앱이 `LeeoUsageReporter` 를 직접 부르면 나간다 |
| `bootstrap(diagnostics:)` (기본 true) | 1-3·1-4 |
| `bootstrap(usageReporting:)` (기본 true) | 1-1 · app_open |
| `Spec.sendsDailyAppOpen` | app_open 자동 전송 |
| `Spec.feedback.acceptsScreenshots` (기본 false) | 사진(J) |
| `LeeoFeedbackView(showsContactFields:)` (기본 false) | 이름·이메일(K·L) |
| `.leeoInterviewSurvey` 를 달았는가 / `Spec.interview` | 인터뷰(K·M·R) |
| `.leeoSatisfactionCheck` 를 달았는가 | Voice(1-7) |
| 팁 · 선물 · 지갑 · 평생 패스를 쓰는가 | 1-8, 1-10~1-13 |
| `Spec.vaultUsesICloud` (기본 true) | private 백업 |
| 설정에 `LeeoDataPromiseLink` 를 넣었는가 | 사용자 옵트아웃 스위치가 보이는지 |

---

## 6. 코드와 문구가 어긋나는 곳 (참고, 고치지 않음)

1. 성능 묶음(1-4)이 사용자 스위치를 무시한다 — `Diagnostics/LeeoDiagnostics.swift:142`. 화면 문구 "끄면 아무것도 보내지 않아요"와 다르다.
2. "누가 보냈는지도 알 수 없어요"(`Privacy/LeeoDataPromise.swift:130`)와 "설치 식별자조차 붙이지 않는다"(`Diagnostics/LeeoDiagnostics.swift:22`)는 CloudKit 이 자동으로 붙이는 `creatorUserRecordID` 를 셈에 넣지 않은 말이다.
3. "재설치하면 새로 생긴다"(`Usage/LeeoUsageReporter.swift:78`)는 Vault 복원·iOS 백업 복원 때는 맞지 않다(installID 가 UserDefaults 에 있고, Vault 가 UserDefaults 를 백업·복원한다).
4. 사용자 스위치 값도 UserDefaults 에 있어서 Vault 복원 때 함께 되돌아간다(의도인지 불확실).
5. macOS 의 Vault 백업 `device` 필드는 컴퓨터 이름이다(사용자 이름이 들어 있을 수 있음). 다만 private DB 라 개발자는 볼 수 없다.
