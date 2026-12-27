import SwiftUI
import UIKit

struct ContentView: View {
    @State private var report = ScanReport()
    @State private var isScanning = false
    @State private var message: String?
    @State private var showConfirm = false
    @State private var showKeychainConfirm = false
    private let cleaner = Cleaner()

    private var vendorID: String {
        UIDevice.current.identifierForVendor?.uuidString ?? "当前不可用"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    header
                    summaryCard
                    actionCard
                    identifierCard
                    footer
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("27系统清理助手")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        scan()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .accessibilityLabel("重新扫描")
                }
            }
            .alert("清理应用缓存？", isPresented: $showConfirm) {
                Button("取消", role: .cancel) {}
                Button("清理", role: .destructive) { clearCaches() }
            } message: {
                Text("只会删除本应用沙盒中的缓存和临时文件，不会清理其他 App 的数据。")
            }
            .alert("清除本应用钥匙串？", isPresented: $showKeychainConfirm) {
                Button("取消", role: .cancel) {}
                Button("清除", role: .destructive) { clearKeychain() }
            } message: {
                Text("只会删除服务标识为本应用 Bundle ID 的通用密码项目。其他 App 和系统钥匙串项目不会受到影响。")
            }
            .alert("操作结果", isPresented: Binding(
                get: { message != nil },
                set: { if !$0 { message = nil } }
            )) {
                Button("好", role: .cancel) { message = nil }
            } message: {
                Text(message ?? "")
            }
            .onAppear { scan() }
        }
        .tint(.blue)
    }

    private var header: some View {
        VStack(spacing: 10) {
            Image(systemName: "shield.lefthalf.filled")
                .font(.system(size: 42, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 86, height: 86)
                .background(LinearGradient(colors: [.blue, .cyan], startPoint: .topLeading, endPoint: .bottomTrailing))
                .clipShape(RoundedRectangle(cornerRadius: 25))
            Text("轻量 · 安全 · 本地清理")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text("仅管理本应用有权访问的数据")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("可清理空间", systemImage: "internaldrive")
                    .font(.headline)
                Spacer()
                if isScanning { ProgressView() }
            }
            Text(ByteCountFormatter.string(fromByteCount: report.reclaimableBytes, countStyle: .file))
                .font(.system(size: 32, weight: .bold, design: .rounded))
                .contentTransition(.numericText())
            HStack {
                metric("缓存", bytes: report.cacheBytes)
                Spacer()
                metric("临时文件", bytes: report.tempBytes)
            }
            Button(action: scan) {
                Label("立即扫描", systemImage: "magnifyingglass")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .disabled(isScanning)
        }
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 20))
    }

    private var actionCard: some View {
        VStack(spacing: 0) {
            actionRow(icon: "trash", title: "清理应用缓存", subtitle: "删除本应用缓存与临时文件") {
                showConfirm = true
            }
            Divider().padding(.leading, 58)
            actionRow(icon: "key.fill", title: "清理本应用钥匙串", subtitle: "\(report.keychainItems) 项本应用通用密码记录") {
                showKeychainConfirm = true
            }
        }
        .padding(.horizontal)
        .background(.background, in: RoundedRectangle(cornerRadius: 20))
    }

    private var identifierCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("设备标识信息", systemImage: "fingerprint")
                .font(.headline)
            Text("Identifier for Vendor")
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(vendorID)
                .font(.footnote.monospaced())
                .textSelection(.enabled)
            Text("此标识由 iOS 管理。本应用只能读取，不能通过普通 IPA 重置或伪造。广告标识也受系统授权与隐私设置控制。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 20))
    }

    private var footer: some View {
        Text("本工具不访问其他 App 的沙盒、钥匙串或系统数据。")
            .font(.caption2)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .padding(.bottom, 12)
    }

    private func metric(_ title: String, bytes: Int64) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file))
                .font(.subheadline.weight(.semibold))
        }
    }

    private func actionRow(icon: String, title: String, subtitle: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundStyle(.blue)
                    .frame(width: 30)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                    Text(subtitle).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.vertical, 16)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func scan() {
        isScanning = true
        DispatchQueue.global(qos: .userInitiated).async {
            let result = cleaner.scan()
            DispatchQueue.main.async {
                report = result
                isScanning = false
            }
        }
    }

    private func clearCaches() {
        do {
            try cleaner.clearAppCaches()
            scan()
            message = "本应用缓存和临时文件已清理。"
        } catch {
            message = error.localizedDescription
        }
    }

    private func clearKeychain() {
        do {
            try cleaner.clearOwnKeychain()
            scan()
            message = "本应用专属钥匙串项目已清理。"
        } catch {
            message = error.localizedDescription
        }
    }
}
