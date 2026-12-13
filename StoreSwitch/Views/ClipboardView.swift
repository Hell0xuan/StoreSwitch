import SwiftUI

/// 剪贴板历史（小功能）：搜索、置顶、点按复制。浅色液态玻璃，与主界面同语言。
struct ClipboardView: View {
    @EnvironmentObject private var store: ClipboardStore
    @State private var query = ""
    @State private var copiedID: UUID?
    @State private var rowsAppeared = false
    @Environment(\.scenePhase) private var scenePhase
    @State private var scrolled = false

    private var filtered: [ClipItem] {
        guard !query.isEmpty else { return store.items }
        return store.items.filter { $0.text.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                VStack(spacing: 0) {
                PageHeader(eyebrow: "Halo / Clipboard", title: "剪贴板") {
                    Button { store.syncFromPasteboard() } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 40, height: 40)
                            .background(Circle().fill(OrbitColor.primary))
                    }
                    .buttonStyle(OrbitCardButtonStyle())
                    .accessibilityLabel("收录当前剪贴板")
                    if !store.items.isEmpty {
                        Button { store.clearUnpinned() } label: {
                            Image(systemName: "trash")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(OrbitColor.primary)
                                .frame(width: 40, height: 40)
                                .background(Circle().fill(OrbitColor.primarySoft))
                                .overlay { Circle().strokeBorder(OrbitColor.line3, lineWidth: 1) }
                        }
                        .buttonStyle(OrbitCardButtonStyle())
                        .accessibilityLabel("清空未置顶")
                    }
                }
                HaloSearchField(placeholder: "搜索剪贴板历史", text: $query)
                    .padding(.horizontal, OrbitSpace.lg)
                    .padding(.bottom, OrbitSpace.md)
                }
                .glassHeader(scrolled: scrolled)
                content
            }
            .background { OrbitBackground() }
            .toolbar(.hidden, for: .navigationBar)
            .onAppear {
                store.reload(); store.syncFromPasteboard()
                DispatchQueue.main.async {
                    withAnimation(OrbitMotion.enter) { rowsAppeared = true }
                }
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { store.reload(); store.syncFromPasteboard() }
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
                    ? "复制一段文字，再打开这里自动收录，或点右上 + 手动收录。若没反应，去设置 → Halo → 从其他 App 粘贴选允许。"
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
                                .tint(OrbitColor.primary)
                            }
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .contentMargins(.bottom, 16, for: .scrollContent)
            .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y > 24 } action: { _, v in
                scrolled = v
            }
            .animation(OrbitMotion.slide, value: filtered.map(\.id))
        }
    }

    private func row(_ item: ClipItem) -> some View {
        Button {
            store.copy(item)
            withAnimation(OrbitMotion.morph) { copiedID = item.id }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                if copiedID == item.id { copiedID = nil }
            }
        } label: {
            HStack(alignment: .top, spacing: OrbitSpace.md) {
                VStack(alignment: .leading, spacing: OrbitSpace.xs) {
                    Text(item.text)
                        .font(.system(size: 15))
                        .foregroundStyle(OrbitColor.text)
                        .lineLimit(3)
                        .multilineTextAlignment(.leading)
                    HStack(spacing: OrbitSpace.sm) {
                        if item.pinned {
                            StatusPill(text: "已置顶", systemImage: "pin.fill")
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
                Spacer(minLength: OrbitSpace.sm)
                Image(systemName: copiedID == item.id ? "checkmark.circle.fill" : "doc.on.doc")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(copiedID == item.id ? OrbitColor.success : OrbitColor.dim)
                    .scaleEffect(copiedID == item.id ? 1.25 : 1)
                    .contentTransition(.symbolEffect(.replace))
                    .animation(OrbitMotion.morph, value: copiedID)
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
