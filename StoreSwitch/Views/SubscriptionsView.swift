import SwiftUI

private enum SubscriptionFilter: Hashable, CaseIterable {
    case all
    case monthly
    case yearly

    var title: String {
        switch self {
        case .all: return "全部"
        case .monthly: return "月付"
        case .yearly: return "年付"
        }
    }
}

struct SubscriptionsView: View {
    @StateObject private var store = SubscriptionStore()
    @State private var filter: SubscriptionFilter = .all
    @State private var editing: Subscription?
    @State private var showingAdd = false
    @State private var rowsAppeared = false
    @State private var scrolled = false

    private var filtered: [Subscription] {
        switch filter {
        case .all: return store.sorted
        case .monthly: return store.sorted.filter { $0.cycle == .monthly }
        case .yearly: return store.sorted.filter { $0.cycle == .yearly }
        }
    }

    private var yearlyEstimateText: String {
        let yearly = store.monthlyTotal * 12
        return yearly.truncatingRemainder(dividingBy: 1) == 0
            ? String(format: "¥%.0f", yearly)
            : String(format: "¥%.2f", yearly)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                PageHeader(eyebrow: "Halo / Cycle", title: "订阅") {
                    CircleActionButton(systemImage: "plus", prominent: true, label: "添加订阅") {
                        showingAdd = true
                    }
                }
                .glassHeader(scrolled: scrolled)

                if store.subscriptions.isEmpty {
                    OrbitEmptyState(
                        eyebrow: "Cycle / Halo",
                        headline: "光环还没闭合",
                        message: "添加订阅后按续费远近排列，续费前 3 天 09:00 本地提醒你。"
                    ) {
                        Button("添加订阅") { showingAdd = true }
                            .buttonStyle(OrbitButtonStyle(prominent: true))
                    }
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: OrbitSpace.lg) {
                            heroSummary

                            GlassTabs(
                                options: SubscriptionFilter.allCases,
                                selection: $filter
                            ) { $0.title }

                            SectionHeader(
                                index: "01",
                                title: "续费队列",
                                trailing: "\(filtered.count)"
                            )

                            if filtered.isEmpty {
                                Text("当前分类下还没有订阅。")
                                    .font(OrbitType.body)
                                    .foregroundStyle(OrbitColor.muted)
                                    .frame(maxWidth: .infinity, alignment: .center)
                                    .padding(.vertical, OrbitSpace.xl)
                                    .glassCard()
                            } else {
                                LazyVStack(spacing: OrbitSpace.md) {
                                    ForEach(Array(filtered.enumerated()), id: \.element.id) { index, subscription in
                                        subscriptionRow(subscription)
                                            .staggerIn(index: index, appeared: rowsAppeared)
                                    }
                                }
                            }

                            Text("续费前 3 天 09:00 本地提醒（每项可开关）。数据只存在本机。")
                                .font(.system(size: 12))
                                .foregroundStyle(OrbitColor.dim)
                                .padding(.horizontal, 4)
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
            .background { OrbitBackground() }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showingAdd) {
                SubscriptionEditView(store: store, subscription: nil).haloSheet()
            }
            .sheet(item: $editing) { subscription in
                SubscriptionEditView(store: store, subscription: subscription).haloSheet()
            }
            .onAppear {
                store.requestPermissionAndSchedule()
                DispatchQueue.main.async {
                    withAnimation(OrbitMotion.enter) { rowsAppeared = true }
                }
            }
        }
    }

    /// Clay 编辑级大数字主视觉摘要卡
    private var heroSummary: some View {
        let nearest = store.sorted.first
        let nearestDays = nearest?.daysUntilRenewal() ?? 0
        let urgent = nearest != nil && nearestDays <= 3

        return ClayHeroCard {
            VStack(alignment: .leading, spacing: OrbitSpace.md) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        MicroLabel(text: "Monthly Burn", color: OrbitColor.muted)
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(store.monthlyTotalText)
                                .font(OrbitType.heroDisplay)
                                .tracking(-1.2)
                                .monospacedDigit()
                                .foregroundStyle(OrbitColor.primary)
                                .contentTransition(.numericText(value: store.monthlyTotal))
                                .animation(OrbitMotion.slide, value: store.monthlyTotal)
                            Text("/ 月")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(OrbitColor.muted)
                        }
                    }
                    Spacer(minLength: 8)
                    if let nearest {
                        StatusPill(
                            text: nearestDays == 0 ? "今天 · \(nearest.name)" : "\(nearestDays) 天后 · \(nearest.name)",
                            systemImage: urgent ? "bell.badge.fill" : "clock",
                            color: urgent ? OrbitColor.warning : OrbitColor.primary,
                            filled: urgent
                        )
                    }
                }

                HStack(spacing: OrbitSpace.md) {
                    Text("年计约 \(yearlyEstimateText)")
                        .font(.system(size: 12.5, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(OrbitColor.muted)
                    Text("·")
                        .foregroundStyle(OrbitColor.dim)
                    Text("共 \(store.subscriptions.count) 项订阅")
                        .font(.system(size: 12.5))
                        .monospacedDigit()
                        .foregroundStyle(OrbitColor.dim)
                }
            }
        }
    }

    private func subscriptionRow(_ subscription: Subscription) -> some View {
        let days = subscription.daysUntilRenewal()
        let urgent = days <= 3
        return Button {
            editing = subscription
        } label: {
            HStack(spacing: OrbitSpace.md) {
                ZStack {
                    Circle().stroke(OrbitColor.line2, lineWidth: 3.5)
                    Circle()
                        .trim(from: 0, to: cycleFraction(subscription, days: days))
                        .stroke(urgent ? OrbitColor.warning : OrbitColor.primary,
                                style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Text("\(days)")
                        .font(.system(size: 15, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(urgent ? OrbitColor.warning : OrbitColor.primary)
                }
                .frame(width: 44, height: 44)

                VStack(alignment: .leading, spacing: OrbitSpace.xs) {
                    HStack(spacing: 6) {
                        Text(subscription.name)
                            .font(OrbitType.headline)
                            .foregroundStyle(OrbitColor.text)
                            .lineLimit(1)
                        if !subscription.reminderEnabled {
                            Image(systemName: "bell.slash")
                                .font(.system(size: 11))
                                .foregroundStyle(OrbitColor.dim)
                        }
                    }
                    Text(subscription.renewalText)
                        .font(.system(size: 12))
                        .monospacedDigit()
                        .foregroundStyle(OrbitColor.muted)
                    if !subscription.note.isEmpty {
                        Text(subscription.note)
                            .font(.system(size: 12))
                            .foregroundStyle(OrbitColor.dim)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 4) {
                    Text(subscription.amountText)
                        .font(.system(size: 18, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(OrbitColor.text)
                    StatusPill(
                        text: days == 0 ? "今天续费" : "\(days) 天后",
                        color: urgent ? OrbitColor.warning : OrbitColor.muted
                    )
                }
            }
            .glassCard()
            .contentShape(Rectangle())
        }
        .buttonStyle(OrbitCardButtonStyle())
        .contextMenu {
            Button { editing = subscription } label: {
                Label("编辑", systemImage: "pencil")
            }
            Button(role: .destructive) {
                withAnimation(OrbitMotion.exit) { store.delete(subscription) }
            } label: {
                Label("删除", systemImage: "trash")
            }
        }
    }

    private func cycleFraction(_ subscription: Subscription, days: Int) -> Double {
        let cycleDays = subscription.cycle == .monthly ? 30.0 : 365.0
        return min(max(1 - Double(days) / cycleDays, 0.04), 1)
    }
}

/// 添加/编辑订阅表单：定制 Liquid Glass 输入卡片
struct SubscriptionEditView: View {
    @ObservedObject var store: SubscriptionStore
    let subscription: Subscription?
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var amountText = ""
    @State private var cycle: Subscription.Cycle = .monthly
    @State private var renewalDay = 1
    @State private var renewalMonth = 1
    @State private var note = ""
    @State private var reminderEnabled = true
    @State private var loaded = false

    private var amount: Double? {
        Double(amountText.trimmingCharacters(in: .whitespaces))
    }
    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty && (amount ?? 0) > 0
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                PageHeader(
                    eyebrow: subscription == nil ? "Halo / New" : "Halo / Edit",
                    title: subscription == nil ? "添加订阅" : "编辑订阅"
                )

                ScrollView {
                    VStack(spacing: OrbitSpace.md) {
                        GlassInputContainer(label: "订阅名称") {
                            TextField("例如 iCloud+ 200GB", text: $name)
                        }

                        GlassInputContainer(label: "金额与周期") {
                            VStack(spacing: OrbitSpace.md) {
                                HStack(spacing: 8) {
                                    Text("¥")
                                        .font(.system(size: 18, weight: .bold))
                                        .foregroundStyle(OrbitColor.primary)
                                    TextField("金额", text: $amountText)
                                        .keyboardType(.decimalPad)
                                        .monospacedDigit()
                                }
                                GlassTabs(
                                    options: Subscription.Cycle.allCases,
                                    selection: $cycle
                                ) { $0.label }
                            }
                        }

                        GlassInputContainer(label: "续费日期") {
                            VStack(spacing: OrbitSpace.md) {
                                if cycle == .yearly {
                                    HStack {
                                        Text("续费月份")
                                            .foregroundStyle(OrbitColor.muted)
                                        Spacer()
                                        Picker("续费月", selection: $renewalMonth) {
                                            ForEach(1...12, id: \.self) { month in
                                                Text("\(month) 月").tag(month)
                                            }
                                        }
                                        .pickerStyle(.menu)
                                        .tint(OrbitColor.primary)
                                    }
                                }
                                HStack {
                                    Text("每月续费日")
                                        .foregroundStyle(OrbitColor.muted)
                                    Spacer()
                                    HStack(spacing: 12) {
                                        Button {
                                            renewalDay = renewalDay > 1 ? renewalDay - 1 : 31
                                        } label: {
                                            Image(systemName: "minus")
                                                .font(.system(size: 12, weight: .bold))
                                                .frame(width: 28, height: 28)
                                                .background(Circle().fill(OrbitColor.surface2))
                                        }
                                        .buttonStyle(OrbitCardButtonStyle())

                                        Text("\(renewalDay) 日")
                                            .font(.system(size: 15, weight: .semibold))
                                            .monospacedDigit()
                                            .frame(minWidth: 42)

                                        Button {
                                            renewalDay = renewalDay < 31 ? renewalDay + 1 : 1
                                        } label: {
                                            Image(systemName: "plus")
                                                .font(.system(size: 12, weight: .bold))
                                                .frame(width: 28, height: 28)
                                                .background(Circle().fill(OrbitColor.surface2))
                                        }
                                        .buttonStyle(OrbitCardButtonStyle())
                                    }
                                }
                            }
                        }

                        GlassInputContainer(label: "备注", trailingHint: "可选") {
                            TextField("套餐说明、到期时间等", text: $note)
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Toggle("续费前 3 天 09:00 提醒", isOn: $reminderEnabled)
                                .font(OrbitType.body)
                                .tint(OrbitColor.primary)
                            Text("本地通知，不联网。改动后提醒自动同步。")
                                .font(.system(size: 12))
                                .foregroundStyle(OrbitColor.dim)
                        }
                        .glassCard()

                        if subscription != nil {
                            Button(role: .destructive) {
                                if let subscription { store.delete(subscription) }
                                dismiss()
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: "trash")
                                    Text("删除这个订阅")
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
                    Button("保存") { save() }
                        .buttonStyle(OrbitButtonStyle(prominent: true))
                        .frame(maxWidth: .infinity)
                        .disabled(!canSave)
                        .opacity(canSave ? 1 : 0.45)
                }
                .padding(.horizontal, OrbitSpace.lg)
                .padding(.vertical, 12)
                .background(.ultraThinMaterial)
            }
            .onAppear { loadOnce() }
        }
    }

    private func loadOnce() {
        guard !loaded else { return }
        loaded = true
        guard let subscription else { return }
        name = subscription.name
        amountText = subscription.amount.truncatingRemainder(dividingBy: 1) == 0
            ? String(format: "%.0f", subscription.amount)
            : String(format: "%.2f", subscription.amount)
        cycle = subscription.cycle
        renewalDay = subscription.renewalDay
        renewalMonth = subscription.renewalMonth
        note = subscription.note
        reminderEnabled = subscription.reminderEnabled
    }

    private func save() {
        guard canSave, let amount else { return }
        var item = subscription ?? Subscription(
            name: "", amount: 0, cycle: cycle, renewalDay: renewalDay)
        item.name = name.trimmingCharacters(in: .whitespaces)
        item.amount = amount
        item.cycle = cycle
        item.renewalDay = renewalDay
        item.renewalMonth = renewalMonth
        item.note = note.trimmingCharacters(in: .whitespaces)
        item.reminderEnabled = reminderEnabled
        store.upsert(item)
        dismiss()
    }
}
