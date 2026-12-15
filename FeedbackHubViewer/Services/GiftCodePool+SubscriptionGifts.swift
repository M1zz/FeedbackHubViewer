//
//  GiftCodePool+SubscriptionGifts.swift
//  FeedbackHubViewer
//
//  ⚠️ 손으로 고치지 않는다. scripts/gen-sub-gift-pools.py 가 app-portfolio/scripts/sub-gifts.json 에서 만든다.
//
//  구독 요금제 선물(LeeoKit 3.79 `LeeoGiftConfig.term`)의 오퍼 코드 묶음. 열쇠는 "<번들>#<구독 상품 ID>".
//  1개월 선물 = 월 구독 "1개월 무료"(LeeoKit Reward 1M, 채택 보상과 같은 오퍼 · 같은 묶음),
//  1년 선물 = 연 구독 "1년 무료"(LeeoKit Gift 1Y). 2026-12-15 사용자 결정: 모든 앱의 월 · 연 구독을 선물로 판다.
//

extension GiftCodePool {
    static let monthGiftPools: [String: [(productID: String, label: String)]] = [
        "com.Ysoup.CoolTime": [("com.Ysoup.CoolTime.plus.monthly", "Plus·1m"), ("com.Ysoup.CoolTime.pro.monthly", "Pro·1m")],
        "com.Ysoup.LeaveWise": [("com.Ysoup.LeaveWise.plus.monthly", "Plus·1m"), ("com.Ysoup.LeaveWise.pro.monthly", "Pro·1m")],
        "com.Ysoup.TokenMemo": [("com.Ysoup.TokenMemo.plus.monthly", "Plus·1m"), ("com.Ysoup.TokenMemo.pro.monthly", "Pro·1m")],
        "com.Ysoup.restaurantmap": [("com.Ysoup.restaurantmap.plus.monthly", "Plus·1m"), ("com.Ysoup.restaurantmap.pro.monthly", "Pro·1m")],
        "com.devkoan.CalendarSnap": [("com.devkoan.CalendarSnap.plus.monthly", "Plus·1m"), ("com.devkoan.CalendarSnap.pro.monthly", "Pro·1m")],
        "com.devkoan.FireTracker": [("com.devkoan.FireTracker.plus.monthly", "Plus·1m"), ("com.devkoan.FireTracker.pro.monthly", "Pro·1m")],
        "com.devkoan.IndonesianSmallTalk": [("com.devkoan.IndonesianSmallTalk.plus.monthly", "Plus·1m"), ("com.devkoan.IndonesianSmallTalk.pro.monthly", "Pro·1m")],
        "com.devkoan.ScheduleDensityApp": [("com.devkoan.ScheduleDensityApp.pro.monthly", "Pro·1m")],
        "com.devkoan.StaffSinger": [("com.devkoan.StaffSinger.pro.monthly", "Pro·1m")],
        "com.devkoan.StampCamera": [("com.devkoan.StampCamera.plus.monthly", "Plus·1m"), ("com.devkoan.StampCamera.pro.monthly", "Pro·1m")],
        "com.devkoan.worryparking": [("com.devkoan.worryparking.pro.monthly", "Pro·1m")],
        "com.example.MoonlitOrder": [("com.example.MoonlitOrder.pro.monthly", "Pro·1m")],
        "com.example.ScheduleDensityApp": [("com.example.ScheduleDensityApp.pro.monthly", "Pro·1m")],
        "com.lectureq.LectureQ": [("com.lectureq.LectureQ.plus.monthly", "Plus·1m"), ("com.lectureq.LectureQ.pro.monthly", "Pro·1m")],
        "com.leeo.FootprintDiary": [("com.leeo.FootprintDiary.plus.monthly", "Plus·1m"), ("com.leeo.FootprintDiary.pro.monthly", "Pro·1m")],
        "com.leeo.JuJob": [("com.leeo.JuJob.pro.monthly", "Pro·1m")],
        "com.leeo.JuniorDevMistakes": [("com.leeo.JuniorDevMistakes.pro.1monthly", "Pro·1m")],
        "com.leeo.LullabyRecipe": [("month", "Pro·1m")],
        "com.leeo.PixelMe": [("com.leeo.PixelMe.plus.monthly", "Plus·1m"), ("com.hantam.pro.monthly", "Pro·1m")],
        "com.leeo.ReboundJournal": [("com.leeo.ReboundJournal.pro.monthly", "Pro·1m")],
        "com.leeo.SkyDex": [("com.leeo.SkyDex.plus.monthly", "Plus·1m"), ("com.leeo.SkyDex.pro.monthly", "Pro·1m")],
        "com.leeo.StickyPresenter": [("com.leeo.StickyPresenter.mac.plus.monthly", "Plus·1m"), ("com.leeo.StickyPresenter.mac.pro.monthly", "Pro·1m")],
        "com.leeo.TetraTint": [("com.leeo.TetraTint.plus.monthly", "Plus·1m"), ("com.leeo.TetraTint.pro.monthly", "Pro·1m")],
        "com.leeo.bookmarkshot": [("com.leeo.bookmarkshot.plus.monthly", "Plus·1m"), ("com.leeo.bookmarkshot.pro.monthly", "Pro·1m")],
        "com.leeo.geusaie": [("com.leeo.geusaie.pro.monthly", "Pro·1m")],
        "com.leeo.higgym": [("com.leeo.higgym.pro.monthly", "Pro·1m")],
        "com.leeo.jomul": [("com.leeo.jomul.monthly", "Pro·1m")],
        "com.leeo.slidesnap": [("com.leeo.slidesnap.plus.monthly", "Plus·1m"), ("com.leeo.slidesnap.pro.monthly", "Pro·1m")],
        "com.leeo.sunflower": [("com.leeo.sunflower.pro.monthly", "Pro·1m")],
        "com.leeo.thinkflow": [("com.leeo.thinkflow.pro.monthly", "Pro·1m")],
        "com.leeo.wifisnap": [("com.leeo.wifisnap.plus.monthly", "Plus·1m"), ("com.leeo.wifisnap.pro.monthly", "Pro·1m")],
        "com.leeo.yeoul": [("com.leeo.yeoul.plus.monthly", "Plus·1m"), ("com.leeo.yeoul.pro.monthly", "Pro·1m")],
        "com.ysoup.RoutineCamera": [("com.ysoup.routinecamera.plus.monthly", "Plus·1m"), ("com.ysoup.routinecamera.pro.monthly", "Pro·1m")],
    ]

    static let yearGiftPools: [String: [(productID: String, label: String)]] = [
        "com.Ysoup.CoolTime": [("com.Ysoup.CoolTime.plus.yearly", "Plus·1y"), ("com.Ysoup.CoolTime.pro.yearly", "Pro·1y")],
        "com.Ysoup.LeaveWise": [("com.Ysoup.LeaveWise.plus.annual", "Plus·1y"), ("com.Ysoup.LeaveWise.pro.yearly", "Pro·1y")],
        "com.Ysoup.TokenMemo": [("com.Ysoup.TokenMemo.plus.yearly", "Plus·1y"), ("com.Ysoup.TokenMemo.pro.yearly", "Pro·1y")],
        "com.Ysoup.restaurantmap": [("com.Ysoup.restaurantmap.plus.yearly", "Plus·1y"), ("com.Ysoup.restaurantmap.pro.yearly", "Pro·1y")],
        "com.burningparchment.app": [("com.burningparchment.app.plus.yearly", "Plus·1y"), ("com.burningparchment.app.pro.yearly", "Pro·1y")],
        "com.devkoan.CalendarSnap": [("com.devkoan.CalendarSnap.plus.yearly", "Plus·1y"), ("com.devkoan.CalendarSnap.pro.yearly", "Pro·1y")],
        "com.devkoan.FireTracker": [("com.devkoan.FireTracker.plus.yearly", "Plus·1y"), ("com.devkoan.FireTracker.pro.yearly", "Pro·1y")],
        "com.devkoan.IndonesianSmallTalk": [("com.devkoan.IndonesianSmallTalk.plus.yearly", "Plus·1y"), ("com.devkoan.IndonesianSmallTalk.pro.yearly", "Pro·1y")],
        "com.devkoan.PairCompass": [("com.devkoan.PairCompass.pro.yearly", "Pro·1y")],
        "com.devkoan.ScheduleDensityApp": [("com.devkoan.ScheduleDensityApp.plus.yearly", "Plus·1y"), ("com.devkoan.ScheduleDensityApp.pro.yearly", "Pro·1y")],
        "com.devkoan.StaffSinger": [("com.devkoan.StaffSinger.pro.yearly", "Pro·1y")],
        "com.devkoan.StampCamera": [("com.devkoan.StampCamera.plus.yearly", "Plus·1y"), ("com.devkoan.StampCamera.pro.yearly", "Pro·1y")],
        "com.devkoan.worryparking": [("com.devkoan.worryparking.pro.yearly", "Pro·1y")],
        "com.example.MoonlitOrder": [("com.example.MoonlitOrder.pro.yearly", "Pro·1y")],
        "com.example.ScheduleDensityApp": [("com.example.ScheduleDensityApp.plus.annual", "Plus·1y"), ("com.example.ScheduleDensityApp.pro.annual", "Pro·1y")],
        "com.lectureq.LectureQ": [("com.lectureq.LectureQ.plus.yearly", "Plus·1y"), ("com.lectureq.LectureQ.pro.yearly", "Pro·1y")],
        "com.leeo.FootprintDiary": [("com.leeo.FootprintDiary.plus.yearly", "Plus·1y"), ("com.leeo.FootprintDiary.pro.yearly", "Pro·1y")],
        "com.leeo.HandsFreeMetronome": [("com.leeo.HandsFreeMetronome.pro.yearly", "Pro·1y")],
        "com.leeo.JuJob": [("com.leeo.JuJob.pro.yearly", "Pro·1y")],
        "com.leeo.JuniorDevMistakes": [("com.leeo.JuniorDevMistakes.pro.1yearly", "Pro·1y")],
        "com.leeo.LullabyRecipe": [("com.leeo.LullabyRecipe.pro.yearly", "Pro·1y")],
        "com.leeo.PixelMe": [("com.leeo.PixelMe.plus.yearly", "Plus·1y"), ("com.hantam.pro.yearly", "Pro·1y")],
        "com.leeo.ReboundJournal": [("com.leeo.ReboundJournal.pro.yearly", "Pro·1y")],
        "com.leeo.SkyDex": [("com.leeo.SkyDex.plus.yearly", "Plus·1y"), ("com.leeo.SkyDex.pro.yearly", "Pro·1y")],
        "com.leeo.StickyPresenter": [("com.leeo.StickyPresenter.mac.plus.yearly", "Plus·1y"), ("com.leeo.StickyPresenter.mac.pro.yearly", "Pro·1y")],
        "com.leeo.TetraTint": [("com.leeo.TetraTint.plus.yearly", "Plus·1y"), ("com.leeo.TetraTint.pro.yearly", "Pro·1y")],
        "com.leeo.bookmarkshot": [("com.leeo.bookmarkshot.plus.yearly", "Plus·1y"), ("com.leeo.bookmarkshot.pro.yearly", "Pro·1y")],
        "com.leeo.geusaie": [("com.leeo.geusaie.pro.yearly", "Pro·1y")],
        "com.leeo.jomul": [("com.leeo.jomul.yearly", "Pro·1y")],
        "com.leeo.slidesnap": [("com.leeo.slidesnap.plus.yearly", "Plus·1y"), ("com.leeo.slidesnap.pro.yearly", "Pro·1y")],
        "com.leeo.sunflower": [("com.leeo.sunflower.pro.yearly", "Pro·1y")],
        "com.leeo.thinkflow": [("com.leeo.thinkflow.pro.yearly", "Pro·1y")],
        "com.leeo.wifisnap": [("com.leeo.wifisnap.plus.yearly", "Plus·1y"), ("com.leeo.wifisnap.pro.yearly", "Pro·1y")],
        "com.leeo.yeoul": [("com.leeo.yeoul.plus.yearly", "Plus·1y"), ("com.leeo.yeoul.pro.yearly", "Pro·1y")],
        "com.xa.toki": [("com.xa.toki.plus.yearly", "Plus·1y"), ("com.xa.toki.pro.yearly", "Pro·1y")],
        "com.ysoup.RoutineCamera": [("com.ysoup.routinecamera.plus.yearly", "Plus·1y"), ("com.ysoup.routinecamera.pro.yearly", "Pro·1y")],
    ]
}
