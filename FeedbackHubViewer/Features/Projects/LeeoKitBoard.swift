//
//  LeeoKitBoard.swift
//  FeedbackHubViewer
//
//  홈의 LeeoKit 탭 — 최신 LeeoKit 이 앱마다 레포까지 왔나, 스토어(사용자 손)까지 나갔나.
//  최신은 초록, 뒤처진 것은 주황과 "몇 버전 뒤". 스토어가 레포보다 뒤면 배포하면 따라온다.
//  스토어에 가장 오래된 것을 가진 앱이 위다. 재료는 `LeeoKitStatus`(`scripts/leeokit-status.py`).
//

import SwiftUI

struct LeeoKitBoard: View {
    /// 홈이 이미 만든 앱 줄 — 이름과 번들 id 의 대소문자를 여기서 얻는다.
    let rows: [AppGridHome.Row]

    @EnvironmentObject private var store: FeedbackStore
    @EnvironmentObject private var keywords: KeywordStore
    @ObservedObject private var icons = StoreIcons.shared

    private struct Line: Identifiable {
        let id: String
        let project: String?
        let name: String
        let shipped: LeeoKitStatus.Deploy?
        let repo: String?
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let status = keywords.leeoKitStatus, let latest = status.latest {
                let lines = lines(status)
                header(status, latest: latest, lines: lines)
                VStack(spacing: 6) {
                    columnTitles
                    ForEach(lines) { row($0, status: status) }
                }
            } else {
                Label("아직 모은 것이 없습니다. 맥에서 scripts/leeokit-status.py 를 돌리면 채워집니다.",
                      systemImage: "shippingbox")
                    .foregroundStyle(.secondary)
            }
        }
        .task(id: rows.count) {
            await icons.resolve(rows.map(\.project), keywords: keywords)
        }
    }

    private func lines(_ status: LeeoKitStatus) -> [Line] {
        let byBundle = Dictionary(rows.map { ($0.project.lowercased(), $0) }, uniquingKeysWith: { first, _ in first })
        let lines = status.apps.map { app -> Line in
            let row = byBundle[app.bundleID.lowercased()]
            let live = row.flatMap { keywords.storeApp(for: $0.project)?.version }
            return Line(id: app.bundleID, project: row?.project, name: row?.name ?? app.repo,
                        shipped: app.shipped(liveVersion: live), repo: app.leeoKit)
        }
        // 스토어에 가장 오래된 것을 가진 앱부터. 모르는 것은 맨 아래.
        let rank = { (line: Line) in status.behind(line.shipped?.leeoKit) ?? -1 }
        return lines.sorted { rank($0) == rank($1) ? $0.name < $1.name : rank($0) > rank($1) }
    }

    private func header(_ status: LeeoKitStatus, latest: String, lines: [Line]) -> some View {
        let repoDone = lines.filter { $0.repo == latest }.count
        let storeDone = lines.filter { $0.shipped?.leeoKit == latest }.count
        return VStack(alignment: .leading, spacing: 4) {
            Text("LeeoKit \(latest)").font(.title3.weight(.semibold))
            Text("레포 최신 \(repoDone) / \(lines.count) · 스토어 최신 \(storeDone) / \(lines.count)")
                .font(.title3.monospacedDigit())
            Text("모은 날 \(String(status.generatedAt.prefix(10)))")
                .font(.body)
                .foregroundStyle(.secondary)
        }
    }

    private var columnTitles: some View {
        HStack(spacing: 10) {
            Text("앱").frame(maxWidth: .infinity, alignment: .leading)
            Text("스토어").frame(width: 150, alignment: .trailing)
            Text("레포").frame(width: 110, alignment: .trailing)
        }
        .font(.body.weight(.semibold))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 10)
    }

    private func row(_ line: Line, status: LeeoKitStatus) -> some View {
        HStack(spacing: 10) {
            HStack(spacing: 10) {
                AppIcon(url: line.project.flatMap { icons.url(for: $0, keywords: keywords) }, size: 28)
                Text(line.name).font(.body.weight(.semibold)).lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            version(line.shipped?.leeoKit, status: status)
                .help(line.shipped.map { "앱 \($0.appVersion) (빌드 \($0.build)) · \($0.date) 배포" }
                      ?? "스토어 버전의 배포 기록을 레포에서 못 찾았습니다")
                .frame(width: 150, alignment: .trailing)
            version(line.repo, status: status)
                .frame(width: 110, alignment: .trailing)
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.03)))
        .accessibilityElement(children: .combine)
    }

    /// 최신이면 초록, 뒤면 주황과 몇 버전 뒤, 모르면 흐린 줄표.
    @ViewBuilder
    private func version(_ value: String?, status: LeeoKitStatus) -> some View {
        if let value {
            let behind = status.behind(value)
            HStack(spacing: 6) {
                Text(value).font(.body.weight(.semibold).monospacedDigit())
                if let behind, behind > 0 {
                    Text("\(behind) 뒤").font(.body.monospacedDigit())
                }
            }
            .foregroundStyle(behind == 0 ? .green : behind == nil ? .secondary : .orange)
        } else {
            Text("—").font(.body).foregroundStyle(.secondary)
        }
    }
}
