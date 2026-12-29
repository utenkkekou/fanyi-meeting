import SwiftUI

struct ComposeView: View {
    @EnvironmentObject var store: AppStore
    @State private var text = ""

    var body: some View {
        VStack(spacing: 6) {
            if let last = store.outbox.last {
                HStack(spacing: 6) {
                    Image(systemName: icon(last.state))
                        .foregroundStyle(color(last.state))
                    Text(last.english ?? last.chinese)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                    Spacer()
                }
            }
            QuickPhrasesBar { store.send($0) }

            HStack(spacing: 8) {
                TextField("打中文 → 翻成英文并说进会议…", text: $text, axis: .vertical)
                    .textFieldStyle(.roundedBorder)
                    .lineLimit(1...3)
                    .onSubmit(send)
                Button("说出", action: send)
                    .keyboardShortcut(.return, modifiers: [.command])
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(12)
    }

    private func send() {
        store.send(text)
        text = ""
    }

    private func icon(_ s: OutboundMessage.State) -> String {
        switch s {
        case .working: return "ellipsis.circle"
        case .spoken: return "checkmark.circle.fill"
        case .failed: return "exclamationmark.triangle.fill"
        }
    }

    private func color(_ s: OutboundMessage.State) -> Color {
        switch s {
        case .working: return .secondary
        case .spoken: return .green
        case .failed: return .orange
        }
    }
}

/// One-tap common meeting phrases (typed in Chinese, spoken in English).
private struct QuickPhrasesBar: View {
    let onTap: (String) -> Void

    private let phrases = [
        "稍等一下", "请再说一遍好吗？", "我明白了", "我同意",
        "这个我们会后跟进", "能麻烦发到聊天框吗？",
    ]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(phrases, id: \.self) { phrase in
                    Button(phrase) { onTap(phrase) }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                }
            }
        }
    }
}
