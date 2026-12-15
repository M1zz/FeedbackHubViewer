//
//  CrashIssue+CommandLine.swift
//  FeedbackHubViewer
//
//  화면 없이 진단 탭을 뽑는다: `FeedbackHubViewer --dump-diagnostics`.
//  켤 때의 일(캐시 · CloudKit 새로고침)이 끝나면 앱마다 진단 탭과 같은 `crashIssues(for:)` 를 읽어
//  이슈 하나씩 표준 출력에 적고 끝낸다. 고칠 앱 레포에서 콜스택을 되돌려 볼 수 있게 최신 한 건의
//  스택과 심볼 되돌리기 명령까지 싣는다.
//
//  ⚠️ 진단 레코드에는 사용자 ID 가 없다. "기기" 는 기기 모델 · OS 조합의 수라 사용자 수의 아래 어림이다.
//

import Foundation

extension CrashIssue {
    static var dumpRequested: Bool { CommandLine.arguments.contains("--dump-diagnostics") }

    @MainActor
    static func dumpFromCommandLine(store: FeedbackStore) async {
        store.start()
        await store.awaitStartup()

        let now = Date()
        let twoWeeksAgo = now.addingTimeInterval(-14 * 86_400)
        let day = ISO8601DateFormatter()
        day.formatOptions = [.withFullDate]
        func date(_ value: Date?) -> String { value.map(day.string(from:)) ?? "-" }

        var out: [String] = ["# 진단 이슈 \(ISO8601DateFormatter().string(from: now))"]
        for app in store.crashingProjects {
            for issue in store.crashIssues(for: app.key) {
                let recent = issue.reports.filter { ($0.happenedAt ?? .distantPast) >= twoWeeksAgo }
                let devices = Set(recent.map { "\($0.deviceType)|\($0.osVersion)" }).count
                let sample = issue.reports[0]
                out.append("""

                ## \(app.displayName) (\(app.key)) · \(issue.title)
                지문: \(issue.id)
                건수: 전체 \(issue.count) · 14일 \(recent.count) · 7일 \(issue.last7Days) · 14일 기기(모델·OS) \(devices)
                처음 \(date(issue.firstSeen)) · 마지막 \(date(issue.lastSeen)) · 자리 \(issue.variants)곳
                버전: \(issue.versions.prefix(6).map { "\($0.version)×\($0.count)" }.joined(separator: ", "))
                OS: \(issue.osVersions.prefix(4).map { "\($0.os)×\($0.count)" }.joined(separator: ", "))
                기기: \(issue.devices.prefix(4).map { "\($0.device)×\($0.count)" }.joined(separator: ", "))
                범인: \(issue.culpritText ?? "-") · \(sample.signalLabel ?? "-")
                사유: \(sample.detail.prefix(300))
                --- 최신 스택 (\(sample.versionLabel))
                \(sample.stack.prefix(6000))
                --- 되돌리기
                \(sample.symbolicationScript ?? "(내 코드 프레임 없음)")
                """)
            }
        }
        out.append("\n# 끝")
        FileHandle.standardOutput.write(Data(out.joined(separator: "\n").utf8))
    }
}
