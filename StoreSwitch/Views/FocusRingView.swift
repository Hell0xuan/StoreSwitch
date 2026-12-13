import SwiftUI

private enum FocusTab: Hashable, CaseIterable {
    case pomodoro
    case countdown

    var title: String {
        switch self {
        case .pomodoro: return "番茄钟"
        case .countdown: return "倒数日"
        }
    }
}

/// 专注光环：番茄钟 + 倒数日（共享数据直通桌面 & 锁屏小组件）。
struct FocusRingView: View {
    @StateObject private var store = FocusRingStore()
    @ObservedObject private var router = HaloRouter.shared
    @State private var activeTab: FocusTab = .pomodoro
    @State private var showingAddCountdown = false
    @State private var editingCountdown: CountdownItem?
    @State private var scrolled = false
    @Environment(\.scenePhase) private var scenePhase

    private let presets: [(minutes: Int, label: String)] = [
        (15, "快速 15分"),
        (25, "标准 25分"),
        (45, "深度 45分"),
        (5, "短休 5分")
    ]

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: OrbitSpace.sm) {
                PageHeader(eyebrow: "Halo / Focus Ring", title: "专注光环") {
                    if activeTab == .countdown {
                        CircleActionButton(systemImage: "plus", prominent: true, label: "添加倒数日") {
                            showingAddCountdown = true
                        }
                    } else if let notice = store.finishedNotice {
                        StatusPill(
                            text: notice,
                            systemImage: "checkmark.circle.fill",
                            color: OrbitColor.success,
                            filled: true
                        )
                    }
                }

                GlassTabs(options: FocusTab.allCases, selection: $activeTab) { $0.title }
                    .padding(.horizontal, OrbitSpace.lg)
                    .padding(.bottom, OrbitSpace.md)
            }
            .glassHeader(scrolled: scrolled)

            ScrollView {
                Group {
                    switch activeTab {
                    case .pomodoro:
                        pomodoroSection
                    case .countdown:
                        countdownSection
                    }
                }
                .padding(.horizontal, OrbitSpace.lg)
                .padding(.top, OrbitSpace.xs)
                .padding(.bottom, OrbitSpace.dockClearance)
            }
            .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y > 16 } action: { _, v in
                scrolled = v
            }
        }
        .background { OrbitBackground() }
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showingAddCountdown) {
            CountdownEditView(store: store, item: nil).haloSheet()
        }
        .sheet(item: $editingCountdown) { item in
            CountdownEditView(store: store, item: item).haloSheet()
        }
        .onAppear {
            store.reload()
            consumePendingActionButton()
        }
        .onChange(of: router.pendingFocusMinutes) { _, _ in
            consumePendingActionButton()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { store.reload() }
        }
    }

    private func consumePendingActionButton() {
        guard let minutes = router.pendingFocusMinutes else { return }
        router.pendingFocusMinutes = nil
        activeTab = .pomodoro
        store.startPreset(minutes: minutes, label: "操作按钮专注 \(minutes)分")
    }

    // MARK: - 番茄钟

    private var pomodoroSection: some View {
        VStack(spacing: OrbitSpace.lg) {
            ClayHeroCard {
                VStack(spacing: OrbitSpace.lg) {
                    HStack {
                        MicroLabel(text: store.timerState.label, color: OrbitColor.primary)
                        Spacer()
                        StatusPill(
                            text: store.timerState.isRunning ? "专注中" : "已暂停",
                            systemImage: store.timerState.isRunning ? "flame.fill" : "pause.fill",
                            color: store.timerState.isRunning ? OrbitColor.primary : OrbitColor.muted,
                            filled: store.timerState.isRunning
                        )
                    }

                    ZStack {
                        Circle()
                            .stroke(OrbitColor.surface3.opacity(0.85), lineWidth: 16)

                        Circle()
                            .trim(from: 0, to: store.progress)
                            .stroke(
                                AngularGradient(
                                    colors: [OrbitColor.primary, OrbitColor.primarySoft, OrbitColor.primary],
                                    center: .center
                                ),
                                style: StrokeStyle(lineWidth: 16, lineCap: .round)
                            )
                            .rotationEffect(.degrees(-90))
                            .shadow(color: OrbitColor.primary.opacity(0.25), radius: 12)
                            .animation(OrbitMotion.slide, value: store.progress)

                        VStack(spacing: 4) {
                            Text(store.formattedRemaining)
                                .font(OrbitType.heroDisplay)
                                .tracking(-1.0)
                                .monospacedDigit()
                                .foregroundStyle(OrbitColor.text)
                                .contentTransition(.numericText())
                            Text("支持桌面与锁屏小组件实时同步")
                                .font(.system(size: 11.5))
                                .foregroundStyle(OrbitColor.dim)
                        }
                    }
                    .frame(width: 230, height: 230)
                    .frame(maxWidth: .infinity)

                    HStack(spacing: OrbitSpace.md) {
                        Button {
                            withAnimation(OrbitMotion.slide) {
                                store.resetTimer()
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "arrow.counterclockwise")
                                Text("重置")
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(OrbitButtonStyle())

                        Button {
                            withAnimation(OrbitMotion.morph) {
                                store.togglePlayPause()
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: store.timerState.isRunning ? "pause.fill" : "play.fill")
                                Text(store.timerState.isRunning ? "暂停" : "开始专注")
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(OrbitButtonStyle(prominent: true))
                    }
                }
            }

            SectionHeader(index: "01", title: "快速预设")

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: OrbitSpace.md) {
                ForEach(presets, id: \.minutes) { preset in
                    let isSelected = store.timerState.durationSeconds == preset.minutes * 60 && store.timerState.isRunning
                    Button {
                        withAnimation(OrbitMotion.slide) {
                            store.startPreset(minutes: preset.minutes, label: preset.label)
                        }
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("\(preset.minutes) 分钟")
                                    .font(OrbitType.headline)
                                    .monospacedDigit()
                                    .foregroundStyle(OrbitColor.text)
                                Text(preset.label)
                                    .font(.system(size: 12))
                                    .foregroundStyle(OrbitColor.muted)
                            }
                            Spacer()
                            Image(systemName: "play.circle.fill")
                                .font(.system(size: 20))
                                .foregroundStyle(isSelected ? OrbitColor.primary : OrbitColor.dim)
                        }
                        .glassCard()
                    }
                    .buttonStyle(OrbitCardButtonStyle())
                }
            }
        }
    }

    // MARK: - 倒数日

    private var countdownSection: some View {
        VStack(alignment: .leading, spacing: OrbitSpace.lg) {
            if let nearest = store.sortedCountdowns.first {
                ClayHeroCard {
                    let days = nearest.daysRemaining()
                    HStack(alignment: .center) {
                        VStack(alignment: .leading, spacing: 6) {
                            MicroLabel(text: "Nearest Event", color: OrbitColor.primary)
                            Text(nearest.title)
                                .font(.system(size: 20, weight: .bold))
                                .foregroundStyle(OrbitColor.text)
                            Text(nearest.targetDate.formatted(date: .long, time: .omitted))
                                .font(.system(size: 12.5))
                                .foregroundStyle(OrbitColor.muted)
                        }
                        Spacer(minLength: 8)
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("\(abs(days))")
                                .font(OrbitType.heroDisplay)
                                .monospacedDigit()
                                .foregroundStyle(days == 0 ? OrbitColor.warning : OrbitColor.primary)
                            Text(days == 0 ? "就是今天" : (days > 0 ? "天后" : "天前"))
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(OrbitColor.muted)
                        }
                    }
                }
            }

            if store.sortedCountdowns.isEmpty {
                OrbitEmptyState(
                    eyebrow: "Countdown / Halo",
                    headline: "还没有倒数日",
                    message: "添加考试、发薪日、旅行或纪念日，可在桌面与锁屏小组件直接查看。"
                ) {
                    Button("添加倒数日") { showingAddCountdown = true }
                        .buttonStyle(OrbitButtonStyle(prominent: true))
                }
            } else {
                SectionHeader(index: "01", title: "全部倒数日", trailing: "\(store.sortedCountdowns.count)")

                LazyVStack(spacing: OrbitSpace.md) {
                    ForEach(store.sortedCountdowns) { item in
                        let days = item.daysRemaining()
                        Button {
                            editingCountdown = item
                        } label: {
                            HStack(spacing: OrbitSpace.md) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(item.title)
                                        .font(OrbitType.headline)
                                        .foregroundStyle(OrbitColor.text)
                                    Text(item.targetDate.formatted(date: .abbreviated, time: .omitted))
                                        .font(.system(size: 12))
                                        .foregroundStyle(OrbitColor.muted)
                                    if !item.note.isEmpty {
                                        Text(item.note)
                                            .font(.system(size: 12))
                                            .foregroundStyle(OrbitColor.dim)
                                            .lineLimit(1)
                                    }
                                }
                                Spacer()
                                StatusPill(
                                    text: item.statusText(),
                                    color: days == 0 ? OrbitColor.warning : (days > 0 ? OrbitColor.primary : OrbitColor.muted),
                                    filled: days == 0
                                )
                            }
                            .glassCard()
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(OrbitCardButtonStyle())
                        .contextMenu {
                            Button { editingCountdown = item } label: {
                                Label("编辑", systemImage: "pencil")
                            }
                            Button(role: .destructive) {
                                withAnimation(OrbitMotion.exit) { store.deleteCountdown(item) }
                            } label: {
                                Label("删除", systemImage: "trash")
                            }
                        }
                    }
                }
            }
        }
    }
}

private struct CountdownEditView: View {
    @ObservedObject var store: FocusRingStore
    let item: CountdownItem?
    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var targetDate = Date()
    @State private var note = ""
    @State private var loaded = false

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                PageHeader(
                    eyebrow: item == nil ? "Halo / New" : "Halo / Edit",
                    title: item == nil ? "添加倒数日" : "编辑倒数日"
                )

                ScrollView {
                    VStack(spacing: OrbitSpace.md) {
                        GlassInputContainer(label: "事件名称") {
                            TextField("例如 旅行出发 / 发薪日", text: $title)
                        }

                        GlassInputContainer(label: "目标日期") {
                            DatePicker("日期", selection: $targetDate, displayedComponents: .date)
                                .labelsHidden()
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        GlassInputContainer(label: "备注", trailingHint: "可选") {
                            TextField("补充说明", text: $note)
                        }

                        if let item {
                            Button(role: .destructive) {
                                store.deleteCountdown(item)
                                dismiss()
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: "trash")
                                    Text("删除这个倒数日")
                                }
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(OrbitColor.danger)
                                .frame(maxWidth: .infinity)
                                .frame(height: 44)
                            }
                            .glassCard(padding: 8)
                        }
                    }
                    .padding(.horizontal, OrbitSpace.lg)
                    .padding(.bottom, 96)
                }
            }
            .background { OrbitBackground() }
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .bottom) {
                HStack(spacing: OrbitSpace.md) {
                    Button("取消") { dismiss() }
                        .buttonStyle(OrbitButtonStyle())
                        .frame(maxWidth: .infinity)
                    Button("保存") {
                        var model = item ?? CountdownItem(title: "", targetDate: targetDate)
                        model.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
                        model.targetDate = targetDate
                        model.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
                        store.upsertCountdown(model)
                        dismiss()
                    }
                    .buttonStyle(OrbitButtonStyle(prominent: true))
                    .frame(maxWidth: .infinity)
                    .disabled(!canSave)
                    .opacity(canSave ? 1 : 0.45)
                }
                .padding(.horizontal, OrbitSpace.lg)
                .padding(.vertical, 12)
                .background(.ultraThinMaterial)
            }
            .onAppear {
                guard !loaded else { return }
                loaded = true
                if let item {
                    title = item.title
                    targetDate = item.targetDate
                    note = item.note
                }
            }
        }
    }
}
