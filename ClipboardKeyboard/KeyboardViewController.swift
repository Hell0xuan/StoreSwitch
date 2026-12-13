import UIKit
import SwiftUI

/// Halo 剪贴板键盘：在系统键盘里切换过来，点一条直接上屏。
/// 需要在设置里添加键盘并允许完全访问（读共享历史 + 剪贴板）。
final class KeyboardViewController: UIInputViewController {
    private let store = ClipboardStore()
    private let accessState = KeyboardAccessState()
    private var pollTimer: Timer?
    private var observers: [NSObjectProtocol] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        accessState.hasFullAccess = hasFullAccess

        let host = UIHostingController(rootView: KeyboardView(
            controller: self,
            store: store,
            accessState: accessState,
            onManualCapture: { [weak self] in
                self?.syncFromSystem(force: true)
            }
        ))
        addChild(host)
        host.view.backgroundColor = .clear
        host.view.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(host.view)
        NSLayoutConstraint.activate([
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            view.heightAnchor.constraint(equalToConstant: 300)
        ])
        host.didMove(toParent: self)

        let center = NotificationCenter.default
        let names: [NSNotification.Name] = [
            UIPasteboard.changedNotification,
            .NSExtensionHostWillEnterForeground,
            .NSExtensionHostDidBecomeActive
        ]
        observers = names.map { name in
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.syncFromSystem()
                }
            }
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        syncFromSystem()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        syncFromSystem()
        startPolling()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stopPolling()
    }

    override func textDidChange(_ textInput: (any UITextInput)?) {
        super.textDidChange(textInput)
        syncFromSystem()
    }

    deinit {
        pollTimer?.invalidate()
        for token in observers {
            NotificationCenter.default.removeObserver(token)
        }
    }

    private func startPolling() {
        stopPolling()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 0.6, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self,
                      self.hasFullAccess,
                      UIPasteboard.general.changeCount != self.store.lastSyncedChangeCount else { return }
                self.syncFromSystem()
            }
        }
    }

    private func stopPolling() {
        pollTimer?.invalidate()
        pollTimer = nil
    }

    private func syncFromSystem(force: Bool = false) {
        accessState.hasFullAccess = hasFullAccess
        store.reload()
        if hasFullAccess {
            store.syncFromPasteboard(force: force)
        }
    }
}

@MainActor
private final class KeyboardAccessState: ObservableObject {
    @Published var hasFullAccess = true
}

private struct KeyboardView: View {
    weak var controller: UIInputViewController?
    @ObservedObject var store: ClipboardStore
    @ObservedObject var accessState: KeyboardAccessState
    var onManualCapture: () -> Void
    @State private var query = ""

    private var filtered: [ClipItem] {
        guard !query.isEmpty else { return store.items }
        return store.items.filter { $0.text.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.secondary)
                    TextField("搜索剪贴板", text: $query)
                        .font(.system(size: 14))
                    if !query.isEmpty {
                        Button {
                            query = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 14))
                                .foregroundStyle(.tertiary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12)
                .frame(height: 36)
                .background {
                    Capsule()
                        .fill(.ultraThinMaterial)
                        .overlay(Capsule().strokeBorder(Color.primary.opacity(0.08), lineWidth: 1))
                }

                HStack(spacing: 6) {
                    Button {
                        onManualCapture()
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 30, height: 30)
                            .background(Circle().fill(Color.accentColor))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("收录当前剪贴板")

                    Button {
                        controller?.advanceToNextInputMode()
                    } label: {
                        Image(systemName: "globe")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(.primary)
                            .frame(width: 30, height: 30)
                    }
                    .buttonStyle(.plain)

                    Button {
                        controller?.textDocumentProxy.deleteBackward()
                    } label: {
                        Image(systemName: "delete.left")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(.primary)
                            .frame(width: 30, height: 30)
                    }
                    .buttonStyle(.plain)
                }
                .padding(3)
                .background {
                    Capsule()
                        .fill(.ultraThinMaterial)
                        .overlay(Capsule().strokeBorder(Color.primary.opacity(0.08), lineWidth: 1))
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 10)

            if !accessState.hasFullAccess {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(.orange)
                    Text("未开启「允许完全访问」，请在 设置 → 通用 → 键盘 → Halo 剪贴板 开启")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.orange)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14)
            }

            if filtered.isEmpty {
                Spacer()
                Text("还没有记录\n复制文字后切到本键盘会自动收录，也可点上方 + 手动收录")
                    .font(.system(size: 13.5))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(filtered) { item in
                            Button {
                                controller?.textDocumentProxy.insertText(item.text)
                            } label: {
                                HStack(spacing: 10) {
                                    if item.pinned {
                                        Image(systemName: "pin.fill")
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundStyle(Color.accentColor)
                                            .frame(width: 22, height: 22)
                                            .background(Circle().fill(Color.accentColor.opacity(0.14)))
                                    }
                                    Text(item.text)
                                        .font(.system(size: 14.5))
                                        .lineLimit(2)
                                        .multilineTextAlignment(.leading)
                                    Spacer(minLength: 4)
                                    Text("\(item.text.count)字")
                                        .font(.system(size: 11))
                                        .monospacedDigit()
                                        .foregroundStyle(.tertiary)
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                                .background {
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .fill(.ultraThinMaterial)
                                        .overlay {
                                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                                        }
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.bottom, 12)
                }
            }
        }
        .onAppear { store.reload() }
    }
}
