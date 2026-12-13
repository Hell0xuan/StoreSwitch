import SwiftUI

struct SubscriptionsView: View {
    @StateObject private var store = SubscriptionStore()
    @State private var editing: Subscription?
    @State private var showingAdd = false
    @State private var rowsAppeared = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                PageHeader(eyebrow: "Halo / Subscriptions", title: "订阅") {
                    Button { showingAdd = true } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(OrbitColor.background)
                            .frame(width: 40, height: 40)
                            .background(Circle().fill(OrbitColor.highlight))
                            .overlay { Circle().strokeBorder(Color.white.opacity(0.9), lineWidth: 1) }
                    }
                    .buttonStyle(OrbitCardButtonStyle())
                    .accessibilityLabel("添加订阅")
                }
                summary
                content
            }
            .background { OrbitBackground() }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showingAdd) {
                SubscriptionEditView(store: store, subscription: nil)
            }
            .sheet(item: $editing) { subscription in
                SubscriptionEditView(store: store, subscription: subscription)
            }
            .onAppear {
                store.requestPermissionAndSchedule()
                DispatchQueue.main.async {
                    withAnimation(OrbitMotion.enter) { rowsAppeared = true }
                }
            }
        }
    }

    /// Clay 大数字汇总：一屏一个主张
    private var summary: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(store.monthlyTotalText)
                    .font(.system(size: 52, weight: .bold))
                    .tracking(-1.6)
                    .monospacedDigit()
                    .foregroundStyle(OrbitColor.highlight)
                    .contentTransition(.numericText(value: store.monthlyTotal))
                    .animation(OrbitMotion.slide, value: store.monthlyTotal)
                Text("/月")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(OrbitColor.muted)
            }
            MicroLabel(text: "\(store.subscriptions.count) Active · Monthly Total")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.bottom, 18)
    }

    @ViewBuilder
    private var content: some View {
        if store.subscriptions.isEmpty {
            OrbitEmptyState(
                eyebrow: "Cycle / Halo",
                headline: "光环还没闭合",
                message: "添加订阅后，这里按续费远近排队，续费前 3 天提醒你。") {
                Button("添加订阅") { showingAdd = true }
                    .buttonStyle(OrbitButtonStyle(prominent: true))
            }
        } else {
            List {
                Section {
                    ForEach(Array(store.sorted.enumerated()), id: \.element.id) { index, subscription in
                        subscriptionRow(subscription)
                            .staggerIn(index: index, appeared: rowsAppeared)
                            .orbitRow()
                    }
                    .onDelete { offsets in
                        offsets.map { store.sorted[$0] }.forEach { store.delete($0) }
                    }
                } header: {
                    MicroLabel(text: "Next Renewal First")
                        .padding(.bottom, 4)
                } footer: {
                    Text("续费前 3 天 09:00 本地提醒（每项可开关）。数据只存在本机。")
                        .font(.system(size: 12))
                        .foregroundStyle(OrbitColor.dim)
                        .padding(.top, 8)
                }
            }
            .listStyle(.plain)
            .orbitListStyle()
        }
    }

    private func subscriptionRow(_ subscription: Subscription) -> some View {
        let days = subscription.daysUntilRenewal()
        let urgent = days <= 3
        return Button {
            editing = subscription
        } label: {
            HStack(spacing: 14) {
                // 周期环：距续费越近环越满，≤3 天才上强调色
                ZStack {
                    Circle().stroke(OrbitColor.line2, lineWidth: 3.5)
                    Circle()
                        .trim(from: 0, to: cycleFraction(subscription, days: days))
                        .stroke(urgent ? Color.orange : OrbitColor.highlight,
                                style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Text("\(days)")
                        .font(.system(size: 15, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(urgent ? Color.orange : OrbitColor.highlight)
                }
                .frame(width: 48, height: 48)

                VStack(alignment: .leading, spacing: 3) {
                    Text(subscription.name)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(OrbitColor.text)
                        .lineLimit(1)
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
                VStack(alignment: .trailing, spacing: 3) {
                    Text(subscription.amountText)
                        .font(.system(size: 17, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(OrbitColor.highlight)
                    MicroLabel(text: days == 0 ? "Today" : "In \(days) Days",
                               color: urgent ? .orange : OrbitColor.dim)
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
            Button(role: .destructive) { store.delete(subscription) } label: {
                Label("删除", systemImage: "trash")
            }
        }
    }

    /// 周期进度：月付按 30 天、年付按 365 天估算环填充
    private func cycleFraction(_ subscription: Subscription, days: Int) -> Double {
        let cycleDays = subscription.cycle == .monthly ? 30.0 : 365.0
        return min(max(1 - Double(days) / cycleDays, 0.04), 1)
    }
}

/// 添加/编辑订阅表单：液态玻璃底 + 黑白控件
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
                PageHeader(eyebrow: subscription == nil ? "Halo / New" : "Halo / Edit",
                           title: subscription == nil ? "添加订阅" : "编辑订阅")
                Form {
                    Section {
                        TextField("名称，如 iCloud+", text: $name)
                        HStack {
                            Text("¥").foregroundStyle(OrbitColor.muted)
                            TextField("金额", text: $amountText)
                                .keyboardType(.decimalPad)
                                .monospacedDigit()
                        }
                        Picker("周期", selection: $cycle) {
                            ForEach(Subscription.Cycle.allCases, id: \.self) { item in
                                Text(item.label).tag(item)
                            }
                        }
                        .pickerStyle(.segmented)
                        if cycle == .yearly {
                            Picker("续费月", selection: $renewalMonth) {
                                ForEach(1...12, id: \.self) { month in
                                    Text("\(month) 月").tag(month)
                                }
                            }
                        }
                        Stepper(value: $renewalDay, in: 1...31) {
                            HStack {
                                Text("续费日")
                                Spacer()
                                Text("\(renewalDay) 日")
                                    .monospacedDigit()
                                    .foregroundStyle(OrbitColor.muted)
                            }
                        }
                        TextField("备注（可选）", text: $note)
                    }
                    Section {
                        Toggle("续费前 3 天 09:00 提醒", isOn: $reminderEnabled)
                            .tint(OrbitColor.highlight)
                    } footer: {
                        Text("本地通知，不联网。改动后提醒自动同步。")
                            .foregroundStyle(OrbitColor.dim)
                    }
                    if subscription != nil {
                        Section {
                            Button(role: .destructive) {
                                if let subscription { store.delete(subscription) }
                                dismiss()
                            } label: {
                                Text("删除这个订阅")
                            }
                        }
                    }
                }
                .scrollContentBackground(.hidden)
            }
            .background { OrbitBackground() }
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .bottom) {
                HStack(spacing: 14) {
                    Button("取消") { dismiss() }
                        .buttonStyle(OrbitButtonStyle())
                    Button("保存") { save() }
                        .buttonStyle(OrbitButtonStyle(prominent: true))
                        .disabled(!canSave)
                        .opacity(canSave ? 1 : 0.4)
                }
                .padding(.bottom, 12)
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
