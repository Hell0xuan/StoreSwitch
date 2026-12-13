import SwiftUI

/// 剪贴板历史（小功能）：搜索、置顶、点按复制。浅色液态玻璃，与主界面同语言。
struct ClipboardView: View {
    @StateObject private var store = ClipboardStore()
    @State private var query = ""
    @State private var copiedID: UUID?
    @State private var rowsAppeared = false
    @Environment(\.scenePhase) private var scenePhase

    private var filtered: [ClipItem] {
        guard !query.isEmpty else { return store.items }
        return store.items.filter { $0.text.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                PageHeader(eyebrow: "Halo / Clipboard", title: "剪贴板") {
                    if !store.items.isEmpty {
                        Button { store.clearUnpinned() } label: {
                            Image(systemName: "trash")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(OrbitColor.highlight)
                                .frame(width: 36, height: 36)
                                .background(Circle().fill(OrbitColor.surface3))
                                .overlay { Circle().strokeBorder(OrbitColor.line3, lineWidth: 1) }
                        }
                        .buttonStyle(OrbitCardButtonStyle())
                        .accessibilityLabel("清空未置顶")
                    }
                }
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(OrbitColor.dim)
                    TextField("搜索剪贴板历史", text: $query)
                        .font(.system(size: 16))
                        .autocorrectionDisabled()
                }
                .padding(.horizontal, 14)
                .frame(height: 46)
                .background(Capsule().fill(OrbitColor.surface3))
                .overlay { Capsule().strokeBorder(OrbitColor.line3, lineWidth: 1) }
                .padding(.horizontal, 16)
                .padding(.bottom, 10)
                content
            }
            .background { OrbitBackground() }
            .toolbar(.hidden, for: .navigationBar)
            .onAppear {
                store.syncFromPasteboard()
                DispatchQueue.main.async {
                    withAnimation(OrbitMotion.enter) { rowsAppeared = true }
                }
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { store.syncFromPasteboard() }
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        if filtered.isEmpty {
            OrbitEmptyState(
                eyebrow: "Clipboard / Halo",
                headline: query.isEmpty ? "还没有记录" : "没搜到",
                message: query.isEmpty
                    ? "复制一段文字，再打开这里，就会自动收进来。点任意一条即可复制回去。"
                    : "换个关键词试试。")
        } else {
            List {
                Section {
                    ForEach(Array(filtered.enumerated()), id: \.element.id) { index, item in
                        row(item)
                            .glassCard()
                            .staggerIn(index: index, appeared: rowsAppeared)
                            .orbitRow()
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) { store.remove(item) } label: {
                                    Label("删除", systemImage: "trash")
                                }
                                Button { store.togglePin(item) } label: {
                                    Label(item.pinned ? "取消置顶" : "置顶",
                                          systemImage: item.pinned ? "pin.slash" : "pin")
                                }
                                .tint(OrbitColor.highlight)
                            }
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
        }
    }

    private func row(_ item: ClipItem) -> some View {
        Button {
            store.copy(item)
            copiedID = item.id
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                if copiedID == item.id { copiedID = nil }
            }
        } label: {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(item.text)
                        .font(.system(size: 15))
                        .foregroundStyle(OrbitColor.text)
                        .lineLimit(3)
                        .multilineTextAlignment(.leading)
                    HStack(spacing: 8) {
                        if item.pinned {
                            Text("已置顶")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(OrbitColor.muted)
                        }
                        Text(item.date.formatted(date: .abbreviated, time: .shortened))
                            .font(.system(size: 11))
                            .foregroundStyle(OrbitColor.dim)
                        Text("\(item.text.count) 字")
                            .font(.system(size: 11))
                            .monospacedDigit()
                            .foregroundStyle(OrbitColor.dim)
                    }
                }
                Spacer(minLength: 8)
                Image(systemName: copiedID == item.id ? "checkmark.circle.fill" : "doc.on.doc")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(copiedID == item.id ? Color.green : OrbitColor.dim)
                    .animation(OrbitMotion.press, value: copiedID)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(OrbitCardButtonStyle())
        .contextMenu {
            Button { store.togglePin(item) } label: {
                Label(item.pinned ? "取消置顶" : "置顶",
                      systemImage: item.pinned ? "pin.slash" : "pin")
            }
            Button(role: .destructive) { store.remove(item) } label: {
                Label("删除", systemImage: "trash")
            }
        }
    }
}
