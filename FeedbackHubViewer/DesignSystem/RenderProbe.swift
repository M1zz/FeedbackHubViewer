//
//  RenderProbe.swift
//  FeedbackHubViewer
//
//  화면이 왜 버벅이는지 재는 조사 도구 — 몸통(`body`)이 몇 번 돌고 얼마나 걸렸나.
//
//      FeedbackHubViewer -RenderProbe YES
//
//  재고 싶은 셈을 `RenderProbe.measure("이름") { … }` 로 감싸면 1초마다 이름별 횟수 · 합 · 최대를
//  표준 오류에 한 줄씩 적는다. 플래그가 없으면 아무 일도 하지 않고, 릴리즈 빌드에는 없다.
//

import Foundation

@MainActor
enum RenderProbe {
    #if DEBUG
    static let isOn = UserDefaults.standard.bool(forKey: "RenderProbe")
    private static var tallies: [String: (count: Int, total: Double, worst: Double)] = [:]
    private static var flushing = false
    #endif

    @discardableResult
    static func measure<Value>(_ name: String, _ work: () -> Value) -> Value {
        #if DEBUG
        guard isOn else { return work() }
        let started = CFAbsoluteTimeGetCurrent()
        let value = work()
        let elapsed = (CFAbsoluteTimeGetCurrent() - started) * 1000
        var tally = tallies[name] ?? (0, 0, 0)
        tally.count += 1
        tally.total += elapsed
        tally.worst = max(tally.worst, elapsed)
        tallies[name] = tally
        if !flushing {
            flushing = true
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                let lines = tallies.sorted { $0.value.total > $1.value.total }.map {
                    String(format: "⏱ %@ ×%d 합 %.0fms 최대 %.0fms", $0.key, $0.value.count, $0.value.total, $0.value.worst)
                }
                FileHandle.standardError.write(Data((lines.joined(separator: "\n") + "\n⏱ ──\n").utf8))
                tallies = [:]
                flushing = false
            }
        }
        return value
        #else
        return work()
        #endif
    }
}
