import Foundation

/// One line of the live conversation: the other party's speech, translated.
struct SubtitleEntry: Identifiable {
    let id: UUID
    var original: String      // recognised source text (e.g. English)
    var translated: String    // translation shown to the user (e.g. Chinese)
    var isFinal: Bool          // false = still being recognised (partial)
    let createdAt: Date
}

/// One thing the user typed in Chinese that we translate and speak in English.
struct OutboundMessage: Identifiable {
    enum State { case working, spoken, failed }
    let id: UUID
    var chinese: String
    var english: String?
    var state: State
    var detail: String?
    let createdAt: Date
}
