import UIKit
import SwiftUI

/// Halo 剪贴板键盘：在系统键盘里切换过来，点一条直接上屏。
/// 需要在设置里添加键盘并允许完全访问（读共享历史 + 剪贴板）。
final class KeyboardViewController: UIInputViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        let host = UIHostingController(rootView: KeyboardView(controller: self))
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
    }
}

private struct KeyboardView: View {
    weak var controller: UIInputViewController?
    @State private var items: [ClipItem] = []
    @State private var query = ""

    private var filtered: [ClipItem] {
        guard !query.isEmpty else { return items }
        return items.filter { $0.text.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                TextField("搜索剪贴板", text: $query)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 14))
                Button {
                    capture()
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 22))
                }
                .accessibilityLabel("收录当前剪贴板")
                Button {
                    controller?.advanceToNextInputMode()
                } label: {
                    Image(systemName: "globe")
                        .font(.system(size: 20))
                }
                Button {
                    controller?.textDocumentProxy.deleteBackward()
                } label: {
                    Image(systemName: "delete.left")
                        .font(.system(size: 20))
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 10)

            if filtered.isEmpty {
                Spacer()
                Text("还没有记录\n复制后点上方 + 收录，或打开 Halo 自动收录")
                    .font(.system(size: 14))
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
                                HStack(spacing: 8) {
                                    if item.pinned {
                                        Image(systemName: "pin.fill")
                                            .font(.system(size: 11))
                                            .foregroundStyle(.secondary)
                                    }
                                    Text(item.text)
                                        .font(.system(size: 15))
                                        .lineLimit(2)
                                        .multilineTextAlignment(.leading)
                                    Spacer(minLength: 0)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 10)
                                .background(RoundedRectangle(cornerRadius: 12)
                                    .fill(Color(uiColor: .secondarySystemBackground)))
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
        .onAppear { load() }
    }

    private func capture() {
        guard let text = UIPasteboard.general.string?
            .trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return }
        load()
        if let index = items.firstIndex(where: { $0.text == text }) {
            var item = items.remove(at: index)
            item.date = Date()
            items.insert(item, at: 0)
        } else {
            items.insert(ClipItem(text: text), at: 0)
        }
        let defaults = UserDefaults(suiteName: "group.com.storeswitch.app") ?? .standard
        if let data = try? JSONEncoder().encode(items) {
            defaults.set(data, forKey: "halo.clipboard.v1")
        }
    }

    private func load() {
        let defaults = UserDefaults(suiteName: "group.com.storeswitch.app") ?? .standard
        if let data = defaults.data(forKey: "halo.clipboard.v1"),
           let decoded = try? JSONDecoder().decode([ClipItem].self, from: data) {
            items = decoded
        }    }
}
