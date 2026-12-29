import SwiftUI

struct FloatingRootView: View {
    @EnvironmentObject var store: AppStore

    var body: some View {
        VStack(spacing: 0) {
            HeaderBar()
            Divider()
            SubtitleView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            Divider()
            ComposeView()
        }
        .frame(minWidth: 360, minHeight: 280)
    }
}

private struct HeaderBar: View {
    @EnvironmentObject var store: AppStore

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(store.isListening ? Color.green : Color.secondary)
                .frame(width: 8, height: 8)
            Text(store.status)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: 8)
            LevelMeter(level: store.captureLevel)
                .frame(width: 44, height: 6)
                .opacity(store.isListening ? 1 : 0.25)
            Button(store.isListening ? "停止" : "开始聆听") {
                store.toggleListening()
            }
            .controlSize(.small)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
}

/// Thin capture-level meter: fills with the meeting's incoming audio level.
private struct LevelMeter: View {
    let level: Float

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(.quaternary)
                Capsule()
                    .fill(Color.green)
                    .frame(width: max(2, geo.size.width * CGFloat(min(1, max(0, level)))))
            }
        }
    }
}
