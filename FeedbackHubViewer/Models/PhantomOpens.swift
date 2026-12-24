//
//  PhantomOpens.swift
//  FeedbackHubViewer
//
//  사람이 열지 않았는데 "열었다"로 들어온 기록을 화면의 숫자에서 뺀다.
//
//  두번알림 2026.50.1 은 조용한 푸시 · 업데이트로 뒤에서 깨어난 실행까지 app_open 으로 보냈다. 하루 5~14곳이던
//  활동 설치가 2026-12-18 에 229곳이 됐는데 처음 보는 설치는 4곳, 무엇이든 누른 설치는 5곳뿐이었다.
//  앱은 2026.51.1 에서 고쳤고, 이미 들어온 것은 여기서 거른다.
//
//  **저장된 원본은 고치지 않는다.** 기기끼리 요약본을 합집합으로 합쳐서, 지워도 다른 기기에서 돌아온다.
//  읽을 때 거르면 어느 기기에서든 같은 수가 나오고 되돌릴 수도 있다.
//
//  기준: 그 버전을 쓰는 설치가 그날 저절로 나오는 이벤트(`automatic`)만 보냈으면 가짜로 본다. 정말로 열어
//  보기만 하고 닫은 사람도 함께 빠진다 — 둘을 가를 기록이 없어서, 부풀리는 쪽보다 적게 세는 쪽을 골랐다.
//

import Foundation

struct PhantomOpens {
    let project: String
    let version: String
    /// 그 버전이 나간 날. 이 날부터 거른다.
    let since: String
    /// 고친 버전이 나가기 전의 마지막 날. 그 뒤에는 다른 버전도 쓴 설치(= 업데이트한 설치)를 거르지 않는다.
    let lastDayBeforeFix: String
    /// 화면이 만들어지기만 해도 나가는 이벤트(`:` 앞 이름).
    let automatic: Set<String>

    static let known = [
        PhantomOpens(project: "com.xa.toki", version: "2026.50.1",
                     since: "2026-12-18", lastDayBeforeFix: "2026-12-20",
                     automatic: ["app_open", "founder_welcome_shown", "feedback_nudge_shown",
                                 "notification_off_banner_shown", "launch_incomplete"]),
    ]

    /// 가짜를 뺀 사본. 걸리는 앱이 없으면 그대로 돌려준다.
    static func removed(from rollups: UsageRollups) -> UsageRollups {
        var result = rollups
        for rule in known { rule.apply(to: &result) }
        result.rebuildDirtyPeriods()
        return result
    }

    private func apply(to rollups: inout UsageRollups) {
        guard var days = rollups.projects[project],
              let tallies = rollups.versionTallies[project],
              let suspects = tallies[version]?.installs else { return }
        let moved = tallies.filter { $0.key.compare(version, options: .numeric) == .orderedDescending }
            .values.reduce(into: Set<String>()) { $0.formUnion($1.installs) }

        for (day, original) in days where day >= since {
            guard let sent = original.eventInstalls else { continue }
            let real = sent.filter { !automatic.contains($0.key) }.values.reduce(into: Set<String>()) { $0.formUnion($1) }
            var phantom = original.installs.intersection(suspects).subtracting(real)
            if day > lastDayBeforeFix { phantom.subtract(moved) }
            guard !phantom.isEmpty else { continue }

            var bucket = original
            bucket.installs.subtract(phantom)
            for name in automatic {
                guard let senders = sent[name] else { continue }
                bucket.eventInstalls?[name] = senders.subtracting(phantom)
                // 이벤트는 설치마다 하루 한 번꼴이라 빠진 설치 수만큼 뺀다.
                guard let count = bucket.byEvent[name] else { continue }
                let dropped = min(count, senders.intersection(phantom).count)
                bucket.byEvent[name] = count - dropped
                bucket.events = max(0, bucket.events - dropped)
                rollups.eventTotals[project]?[name]?.count -= dropped
            }
            days[day] = bucket
            rollups.dirtyDays[project, default: []].insert(day)
        }
        rollups.projects[project] = days
    }

    /// 그 앱의 가짜 기록이 시작된 날. 걸리는 앱이 아니면 nil.
    static func firstDay(_ project: String) -> String? {
        known.first { $0.project == project }?.since
    }

    /// 적어 둔 하루 최고 기록이 가짜 날의 값이면 최근 90일의 진짜 최고값. 고칠 것이 없으면 nil.
    static func correctedPeak(project: String, recorded: Int, raw: UsageRollups, clean: UsageRollups,
                              now: Date = Date(), calendar: Calendar = .current) -> Int? {
        guard let first = firstDay(project), let days = raw.projects[project], let real = clean.projects[project],
              days.contains(where: { $0.key >= first && $0.value.installs.count == recorded
                  && (real[$0.key]?.installs.count ?? 0) < recorded }),
              let cutoff = calendar.date(byAdding: .day, value: -90, to: now) else { return nil }
        let from = UsageRollups.dayKey(cutoff, calendar: calendar)
        return real.filter { $0.key >= from }.map(\.value.installs.count).max()
    }

    /// 스냅샷의 마지막 활동 시각도 뒤에서 깨어날 때 새로 적혔다. 거른 기록에서 그 설치가 마지막으로 선 날로 되돌린다.
    static func corrected(_ snapshots: [UsageSnapshot], rollups: UsageRollups,
                          calendar: Calendar = .current) -> [UsageSnapshot] {
        var result = snapshots
        for rule in known {
            guard let days = rollups.projects[rule.project],
                  let since = UsageRollups.date(fromDayKey: rule.since, calendar: calendar) else { continue }
            var lastDay: [String: String] = [:]
            for (day, bucket) in days {
                for install in bucket.installs where (lastDay[install] ?? "") < day { lastDay[install] = day }
            }
            for index in result.indices {
                let snapshot = result[index]
                guard snapshot.projectKey == rule.project, snapshot.appVersion == rule.version,
                      (snapshot.lastActiveAt ?? .distantPast) >= since else { continue }
                let day = lastDay[snapshot.installID]
                if let day, day >= rule.since { continue }
                result[index].lastActiveAt = day.flatMap { UsageRollups.date(fromDayKey: $0, calendar: calendar) }
                    ?? snapshot.installDate
            }
        }
        return result
    }
}
