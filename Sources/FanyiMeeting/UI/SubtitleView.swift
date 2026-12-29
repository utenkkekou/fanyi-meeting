import SwiftUI

struct SubtitleView: View {
    @EnvironmentObject var store: AppStore
    @EnvironmentObject var settings: Settings

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 10) {
                    if store.entries.isEmpty {
                        Text("点击「开始聆听」后，这里会实时显示对方话语的中文翻译。")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, 24)
                    }
                    ForEach(store.entries) { entry in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(entry.translated)
                                .font(.body)
                                .foregroundStyle(entry.isFinal ? .primary : .secondary)
                                .textSelection(.enabled)
                            if settings.showOriginal {
                                Text(entry.original)
                                    .font(.caption)
                                    .foregroundStyle(.tertiary)
                                    .textSelection(.enabled)
                            }
                        }
                        .id(entry.id)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(12)
            }
            .onChange(of: store.entries.count) {
                if let last = store.entries.last {
                    withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                }
            }
        }
    }
}
