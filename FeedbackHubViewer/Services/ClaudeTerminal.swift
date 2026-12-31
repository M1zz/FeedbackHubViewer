//
//  ClaudeTerminal.swift
//  FeedbackHubViewer
//
//  앱의 레포 폴더에서 터미널을 열고 Claude Code 를 켠다 — 피드백 · 리뷰를 읽다가 바로 고치러 가게.
//
//  허브는 샌드박스라 `workspace/Auto` · `개발중` · `자체라이브러리` · `code` 를 읽지 못한다. 그래서 레포 찾기는 터미널의
//  셸에 맡긴다: 허브는 작은 zsh 스크립트를 자기 컨테이너에 써 두고, 터미널에게 그것을 `source` 하라고만
//  말한다(Apple Events — entitlements 의 apple-events 예외 · Info.plist 의 NSAppleEventsUsageDescription).
//  스크립트는 두 폴더의 Xcode 프로젝트 · project.yml 에서 번들 ID 를 찾아 그 레포로 cd 하고 `claude` 를 켠다.
//  `source` 라 사용자의 셸 그대로다 — alias · PATH 가 살고, Claude 를 끝내면 그 레포 폴더에 남는다.
//
//  맥만 된다. 폰에는 레포도 터미널도 없다.
//

import Foundation
#if os(macOS)
import AppKit
#endif

enum ClaudeTerminal {

    static var isSupported: Bool {
        #if os(macOS)
        return true
        #else
        return false
        #endif
    }

    enum Failure: LocalizedError {
        case badProject
        case missingPhotos(got: Int, expected: Int)
        case script(String)

        var errorDescription: String? {
            switch self {
            case .badProject: return "이 앱의 번들 ID 를 몰라 레포를 찾을 수 없습니다."
            case .missingPhotos(let got, let expected):
                return "첨부 사진 \(expected)장 중 \(got)장만 받았습니다. 잠시 뒤 다시 눌러 주세요."
            case .script(let message): return "터미널을 열지 못했습니다: \(message)"
            }
        }
    }

    /// 레포에서 터미널을 연다. `prompt` 가 있으면 Claude 를 그 글로 시작하고, `attachments` 는 `@경로` 로 적어
    /// 사진까지 읽은 채로 시작하게 한다(사진 폴더는 `--add-dir` 로 열어 준다).
    static func open(project: String, prompt: String? = nil, attachments: [URL] = []) throws {
        #if os(macOS)
        // 셸 · AppleScript 에 그대로 들어가는 값이라 번들 ID 꼴만 받는다.
        guard project.range(of: #"^[A-Za-z0-9][A-Za-z0-9.\-]*$"#, options: .regularExpression) != nil else {
            throw Failure.badProject
        }
        let folder = try supportFolder()
        let script = folder.appendingPathComponent("open-claude.zsh")
        try Self.script.write(to: script, atomically: true, encoding: .utf8)

        var promptPath = ""
        var photoFolder = ""
        if var prompt = prompt?.trimmingCharacters(in: .whitespacesAndNewlines), !prompt.isEmpty {
            if let first = attachments.first {
                prompt += "\n\n첨부 사진 \(attachments.count)장:\n" + attachments.map { "@\($0.path)" }.joined(separator: "\n")
                photoFolder = first.deletingLastPathComponent().path
            }
            let file = folder.appendingPathComponent("prompt-\(UUID().uuidString).txt")
            try prompt.write(to: file, atomically: true, encoding: .utf8)
            promptPath = file.path
        }

        let command = "source \(shellQuoted(script.path)) \(project) \(shellQuoted(promptPath)) \(shellQuoted(photoFolder))"
        let source = """
        tell application "Terminal"
            activate
            do script "\(appleScriptEscaped(command))"
        end tell
        """
        var error: NSDictionary?
        NSAppleScript(source: source)?.executeAndReturnError(&error)
        if let error {
            let message = error[NSAppleScript.errorMessage] as? String ?? "\(error)"
            throw Failure.script(message)
        }
        #endif
    }

    /// 피드백 · 리뷰를 들고 시작할 때의 첫 말. 바로 고치지 말고 먼저 살피게 한다.
    static func prompt(kind: String, appName: String, text: String) -> String {
        """
        \(appName) 에 들어온 \(kind)입니다. 먼저 원인과 관련 코드를 찾아 무엇을 고치면 되는지 알려 주세요. 고치기 전에 계획을 보여 주세요.

        \(text)
        """
    }

    // MARK: - 속

    private static func supportFolder() throws -> URL {
        let base = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                               appropriateFor: nil, create: true)
        let folder = base.appendingPathComponent("ClaudeTerminal", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    private static func shellQuoted(_ text: String) -> String {
        "'" + text.replacingOccurrences(of: "'", with: #"'\''"#) + "'"
    }

    private static func appleScriptEscaped(_ text: String) -> String {
        text.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
    }

    /// 터미널이 `source` 하는 스크립트. 인자: 번들 ID, 첫 말 파일(없으면 빈 글), 사진 폴더(없으면 빈 글).
    /// 네 폴더(Auto → 개발중 → 자체라이브러리 → code 순서)에서 그 번들 ID 를 가진 프로젝트 파일을 찾고, 여럿이면 경로가 가장 짧은 것
    /// (레포 맨 위의 프로젝트 — 안쪽에 복사해 둔 옛 사본보다).
    private static let script = #"""
    __hub_open_claude() {
      emulate -L zsh
      local bundle="$1" prompt_file="$2" root hit best="" best_root="" rel repo
      local escaped="${bundle//./\\.}"
      local pattern="PRODUCT_BUNDLE_IDENTIFIER[[:space:]]*[=:][[:space:]]*\"?${escaped}\"?;?[[:space:]]*\$"
      for root in "$HOME/Documents/workspace/Auto" "$HOME/Documents/workspace/개발중" "$HOME/Documents/workspace/자체라이브러리" "$HOME/Documents/workspace/code"; do
        [[ -d "$root" ]] || continue
        while IFS= read -r hit; do
          [[ -n "$hit" ]] || continue
          if [[ -z "$best" || ${#hit} -lt ${#best} ]]; then best="$hit"; best_root="$root"; fi
        done < <(find "$root" -maxdepth 4 \( -name project.pbxproj -o -name project.yml \) \
                   -not -path '*/.build/*' -not -path '*/DerivedData/*' -not -path '*/node_modules/*' \
                   -print0 2>/dev/null | xargs -0 grep -ilE "$pattern" 2>/dev/null)
        [[ -n "$best" ]] && break
      done
      if [[ -z "$best" ]]; then
        echo "⚠️  $bundle 의 레포를 workspace/Auto · 개발중 · 자체라이브러리 · code 에서 찾지 못했습니다."
        cd "$HOME/Documents/workspace" 2>/dev/null
        [[ -n "$prompt_file" ]] && rm -f "$prompt_file"
        return 1
      fi
      rel="${best#$best_root/}"
      repo="$best_root/${rel%%/*}"
      cd "$repo" || return 1
      echo "📂 $repo"
      return 0
    }
    if __hub_open_claude "$@"; then
      if [[ -n "$2" && -s "$2" ]]; then
        __hub_prompt="$(<"$2")"; rm -f "$2"
        claude "$__hub_prompt" ${3:+--add-dir} ${3:+"$3"}
        unset __hub_prompt
      else
        claude
      fi
    fi
    unset -f __hub_open_claude
    """#
}
