import SwiftUI

private enum ClipboardFilter: Hashable, CaseIterable {
    case all
    case pinned

    var title: String {
        switch self {
        case .all: return "全部"
        case .pinned: return "已置顶"
        }
    }
}

/// 剪贴板历史：Clay 留白布局 + GlassButtonGroup 头部聚合 + Travel 分段透镜过滤。
struct ClipboardView: View {
    @EnvironmentObject private var store: ClipboardStore
    @State private var query = ""
    @State private var filter: ClipboardFilter = .all
    @State private var copiedID: UUID?
    @State private var rowsAppeared = false
    @Environment(\.scenePhase) private var scenePhase
    @State private var scrolled = false

    private var filtered: [ClipItem] {
        let base = filter == .pinned ? store.items.filter(\.pinned) : store.items
        guard !query.isEmpty else { return base }
        return base.filter { $0.text.localizedCaseInsensitiveContains(query) }
    }

    private var pinnedCount: Int {
        store.items.filter(\.pinned).count
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                VStack(spacing: OrbitSpace.sm) {
                    PageHeader(eyebrow: "Halo / Clipboard", title: "剪贴板") {
                        GlassButtonGroup {
                            Button {
                                withAnimation(OrbitMotion.slide) {
                                    store.syncFromPasteboard(force: true)
                                }
                            } label: {
                                Image(systemName: "plus")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 36, height: 36)
                                    .background(Circle().fill(OrbitColor.primary))
                            }
                            .buttonStyle(OrbitCardButtonStyle())
                            .accessibilityLabel("收录当前剪贴板")

                            if !store.items.isEmpty {
                                Button {
                                    withAnimation(OrbitMotion.exit) {
                                        store.clearUnpinned()
                                    }
                                } label: {
                                    Image(systemName: "trash")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(OrbitColor.muted)
                                        .frame(width: 36, height: 36)
                                        .background(Circle().fill(Color.white.opacity(0.75)))
                                }
                                .buttonStyle(OrbitCardButtonStyle())
                                .accessibilityLabel("清空未置顶")
                            }
                        }
                    }

                    HaloSearchField(placeholder: "搜索剪贴板历史", text: $query)
                        .padding(.horizontal, OrbitSpace.lg)

                    GlassTabs(
                        options: ClipboardFilter.allCases,
                        selection: $filter
                    ) { option in
                        switch option {
                        case .all:
                            return "全部 · \(store.items.count)"
                        case .pinned:
                            return "已置顶 · \(pinnedCount)"
                        }
                    }
                    .padding(.horizontal, OrbitSpace.lg)
                    .padding(.bottom, OrbitSpace.md)
                }
                .glassHeader(scrolled: scrolled)

                content
            }
            .background { OrbitBackground() }
            .toolbar(.hidden, for: .navigationBar)
            .onAppear {
                store.reload()
                store.syncFromPasteboard()
                DispatchQueue.main.async {
                    withAnimation(OrbitMotion.enter) { rowsAppeared = true }
                }
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active {
                    store.reload()
                    store.syncFromPasteboard()
                }
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        if filtered.isEmpty {
            OrbitEmptyState(
                eyebrow: "Clipboard / Halo",
                headline: emptyHeadline,
                message: emptyMessage
            ) {
                if query.isEmpty && filter == .all {
                    Button {
                        store.syncFromPasteboard(force: true)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "doc.on.clipboard")
                                .font(.system(size: 13, weight: .bold))
                            Text("收录当前剪贴板")
                        }
                    }
                    .buttonStyle(OrbitButtonStyle(prominent: true))
                }
            }
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: OrbitSpace.md) {
                    SectionHeader(
                        index: "01",
                        title: filter == .pinned ? "置顶片段" : "历史记录",
                        trailing: "\(filtered.count)"
                    )

                    LazyVStack(spacing: OrbitSpace.md) {
                        ForEach(Array(filtered.enumerated()), id: \.element.id) { index, item in
                            row(item)
                                .staggerIn(index: index, appeared: rowsAppeared)
                        }
                    }
                }
                .padding(.horizontal, OrbitSpace.lg)
                .padding(.top, OrbitSpace.xs)
                .padding(.bottom, OrbitSpace.dockClearance)
                .animation(OrbitMotion.slide, value: filtered.map(\.id))
            }
            .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y > 16 } action: { _, v in
                scrolled = v
            }
        }
    }

    private var emptyHeadline: String {
        if !query.isEmpty { return "没找到匹配记录" }
        return filter == .pinned ? "还没有置顶内容" : "剪贴板空空如也"
    }

    private var emptyMessage: String {
        if !query.isEmpty { return "换个关键词试试。" }
        if filter == .pinned { return "长按或点卡片右侧图钉，即可固定常用文本。" }
        return "复制文字后切到 Halo 键盘会自动收录，也可点右上 + 立即同步。"
    }

    private func row(_ item: ClipItem) -> some View {
        let isCopied = copiedID == item.id

        return HStack(alignment: .top, spacing: OrbitSpace.md) {
            Button {
                store.copy(item)
                withAnimation(OrbitMotion.morph) { copiedID = item.id }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                    if copiedID == item.id {
                        withAnimation(OrbitMotion.exit) { copiedID = nil }
                    }
                }
            } label: {
                VStack(alignment: .leading, spacing: 8) {
                    Text(item.text)
                        .font(OrbitType.body)
                        .foregroundStyle(OrbitColor.text)
                        .lineLimit(3)
                        .multilineTextAlignment(.leading)

                    HStack(spacing: OrbitSpace.sm) {
                        if item.pinned {
                            StatusPill(text: "置顶", systemImage: "pin.fill", color: OrbitColor.primary)
                        }
                        Text(item.date.formatted(date: .abbreviated, time: .shortened))
                            .font(.system(size: 11.5))
                            .foregroundStyle(OrbitColor.dim)
                        Text("· \(item.text.count) 字")
                            .font(.system(size: 11.5))
                            .monospacedDigit()
                            .foregroundStyle(OrbitColor.dim)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(OrbitCardButtonStyle())

            VStack(spacing: OrbitSpace.sm) {
                Button {
                    withAnimation(OrbitMotion.slide) { store.togglePin(item) }
                } label: {
                    Image(systemName: item.pinned ? "pin.fill" : "pin")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(item.pinned ? OrbitColor.primary : OrbitColor.dim)
                        .frame(width: 32, height: 32)
                        .background(Circle().fill(item.pinned ? OrbitColor.primarySoft : OrbitColor.surface2))
                }
                .buttonStyle(OrbitCardButtonStyle())
                .accessibilityLabel(item.pinned ? "取消置顶" : "置顶")

                Image(systemName: isCopied ? "checkmark.circle.fill" : "doc.on.doc")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(isCopied ? OrbitColor.success : OrbitColor.dim)
                    .frame(width: 32, height: 32)
                    .contentTransition(.symbolEffect(.replace))
            }
        }
        .glassCard()
        .contextMenu {
            Button {
                store.copy(item)
            } label: {
                Label("复制文本", systemImage: "doc.on.doc")
            }
            Button {
                withAnimation(OrbitMotion.slide) { store.togglePin(item) }
            } label: {
                Label(item.pinned ? "取消置顶" : "置顶",
                      systemImage: item.pinned ? "pin.slash" : "pin")
            }
            Divider()
            Button(role: .destructive) {
                withAnimation(OrbitMotion.exit) { store.remove(item) }
            } label: {
                Label("删除", systemImage: "trash")
            }
        }
    }
}
