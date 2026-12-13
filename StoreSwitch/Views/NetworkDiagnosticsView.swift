import SwiftUI

/// 网络诊断仪表盘：出口 IP / 归属地 + 本地接口 + 多节点延迟测速 + 局域网设备扫描。
struct NetworkDiagnosticsView: View {
    @StateObject private var engine = NetworkDiagnosticsEngine()
    @State private var customHost = ""
    @State private var scrolled = false

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(eyebrow: "Halo / Network", title: "网络诊断") {
                CircleActionButton(systemImage: "arrow.clockwise", prominent: true, label: "刷新诊断") {
                    Task { await engine.refreshAll() }
                }
            }
            .glassHeader(scrolled: scrolled)

            ScrollView {
                VStack(alignment: .leading, spacing: OrbitSpace.lg) {
                    overviewHero

                    SectionHeader(index: "01", title: "节点延迟探测", trailing: "\(engine.probes.count) 项")

                    HStack(spacing: OrbitSpace.sm) {
                        HaloSearchField(placeholder: "输入自定义域名或 URL，如 google.com", text: $customHost) {
                            submitCustomHost()
                        }
                        CircleActionButton(systemImage: "paperplane.fill", prominent: true, label: "测速") {
                            submitCustomHost()
                        }
                    }

                    LazyVStack(spacing: OrbitSpace.md) {
                        ForEach(engine.probes) { probe in
                            probeRow(probe)
                        }
                    }

                    SectionHeader(
                        index: "02",
                        title: "局域网设备发现 (Bonjour)",
                        trailing: "\(engine.lanServices.count)"
                    )

                    lanSection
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
        .onAppear { engine.start() }
        .onDisappear { engine.stop() }
    }

    private var overviewHero: some View {
        ClayHeroCard {
            VStack(alignment: .leading, spacing: OrbitSpace.md) {
                HStack {
                    MicroLabel(text: "Exit Node / Public IP", color: OrbitColor.muted)
                    Spacer()
                    StatusPill(
                        text: engine.connectionType,
                        systemImage: engine.isConnected ? "wifi" : "wifi.slash",
                        color: engine.isConnected ? OrbitColor.success : OrbitColor.danger,
                        filled: true
                    )
                }

                if engine.isLoadingIP {
                    HStack(spacing: 8) {
                        ProgressView().tint(OrbitColor.primary)
                        Text("正在获取公网出口信息…")
                            .font(OrbitType.body)
                            .foregroundStyle(OrbitColor.muted)
                    }
                } else {
                    Text(engine.publicIP)
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(OrbitColor.text)
                        .textSelection(.enabled)
                    Text(engine.geoSummary)
                        .font(.system(size: 13))
                        .foregroundStyle(OrbitColor.muted)
                }

                HStack(spacing: OrbitSpace.sm) {
                    StatusPill(
                        text: "内网 \(engine.localWiFiIP)",
                        systemImage: "network",
                        color: OrbitColor.primary
                    )
                    StatusPill(
                        text: engine.vpnActive ? "VPN 已挂载" : "直连",
                        systemImage: engine.vpnActive ? "lock.shield.fill" : "shield",
                        color: engine.vpnActive ? OrbitColor.warning : OrbitColor.muted
                    )
                }
            }
        }
    }

    private func probeRow(_ probe: ProbeResult) -> some View {
        HStack(spacing: OrbitSpace.md) {
            VStack(alignment: .leading, spacing: 3) {
                Text(probe.name)
                    .font(OrbitType.headline)
                    .foregroundStyle(OrbitColor.text)
                Text(probe.urlString)
                    .font(.system(size: 11.5))
                    .foregroundStyle(OrbitColor.dim)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            if probe.testing {
                ProgressView().tint(OrbitColor.primary)
            } else if let ms = probe.latencyMs {
                let color: Color = ms < 180 ? OrbitColor.success : (ms < 500 ? OrbitColor.warning : OrbitColor.danger)
                StatusPill(text: "\(ms) ms", color: color, filled: true)
                    .monospacedDigit()
            } else {
                StatusPill(text: "超时 / 不可达", color: OrbitColor.danger)
            }
        }
        .glassCard()
    }

    private var lanSection: some View {
        VStack(alignment: .leading, spacing: OrbitSpace.md) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(engine.isScanningLAN ? "正在扫描同网段服务…" : "发现同局域网设备与服务")
                        .font(OrbitType.headline)
                        .foregroundStyle(OrbitColor.text)
                    Text("扫描 _http._tcp · _airplay._tcp · _ssh._tcp")
                        .font(.system(size: 12))
                        .foregroundStyle(OrbitColor.muted)
                }
                Spacer()
                Button(engine.isScanningLAN ? "停止" : "扫描") {
                    if engine.isScanningLAN {
                        engine.stopLANScan()
                    } else {
                        engine.startLANScan()
                    }
                }
                .buttonStyle(OrbitButtonStyle(prominent: !engine.isScanningLAN))
            }

            if !engine.lanServices.isEmpty {
                Divider().overlay(OrbitColor.line)
                VStack(spacing: OrbitSpace.sm) {
                    ForEach(engine.lanServices) { service in
                        HStack {
                            Image(systemName: "desktopcomputer")
                                .foregroundStyle(OrbitColor.primary)
                            Text(service.name)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(OrbitColor.text)
                            Spacer()
                            Text(service.type)
                                .font(.system(size: 11))
                                .monospaced()
                                .foregroundStyle(OrbitColor.dim)
                        }
                    }
                }
            }
        }
        .glassCard()
    }

    private func submitCustomHost() {
        let target = customHost
        customHost = ""
        Task { await engine.testCustomTarget(target) }
    }
}
