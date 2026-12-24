import Foundation
import Translation
// 영어 등 → 한국어. stdin: 문장 배열(JSON) → stdout: 뜻 배열(JSON, 못 옮긴 것은 빈 글).
// 애플 번역을 이 맥 안에서 쓴다. 한꺼번에 묶어 보낸다 — 하나씩 부르면 몇 백 개에서 멈춘 듯 느려진다.
let texts = try JSONDecoder().decode([String].self, from: FileHandle.standardInput.readDataToEndOfFile())
let from = Locale.Language(identifier: "en"), to = Locale.Language(identifier: "ko")
guard await LanguageAvailability().status(from: from, to: to) == .installed else {
    FileHandle.standardError.write(Data("영어 → 한국어 번역이 이 맥에 없다. 시스템 설정 ▸ 일반 ▸ 언어 및 지역 ▸ 번역 언어에서 받는다\n".utf8))
    exit(2)
}
let session = TranslationSession(installedSource: from, target: to)
var meanings = [String](repeating: "", count: texts.count)
let requests = texts.enumerated().map { TranslationSession.Request(sourceText: $1, clientIdentifier: String($0)) }
for try await response in session.translate(batch: requests) {
    if let id = response.clientIdentifier.flatMap(Int.init) { meanings[id] = response.targetText }
    FileHandle.standardError.write(Data(".".utf8))
}
print(String(decoding: try JSONEncoder().encode(meanings), as: UTF8.self))
