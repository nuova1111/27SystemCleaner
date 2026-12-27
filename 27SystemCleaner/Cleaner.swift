import Foundation
import Security

struct ScanReport {
    var cacheBytes: Int64 = 0
    var tempBytes: Int64 = 0
    var keychainItems: Int = 0

    var reclaimableBytes: Int64 { cacheBytes + tempBytes }
}

enum CleanerError: LocalizedError {
    case fileSystem(String)
    case keychain(OSStatus)

    var errorDescription: String? {
        switch self {
        case .fileSystem(let message): return message
        case .keychain(let status): return "钥匙串操作失败（错误码：\(status)）"
        }
    }
}

final class Cleaner {
    // 仅操作本应用沙盒中的缓存、临时文件和本应用专属 Keychain service。
    private let keychainService = Bundle.main.bundleIdentifier ?? "com.example.SystemCleaner27"

    func scan() -> ScanReport {
        var report = ScanReport()
        let fm = FileManager.default

        if let caches = fm.urls(for: .cachesDirectory, in: .userDomainMask).first {
            report.cacheBytes = directorySize(caches)
        }
        report.tempBytes = directorySize(URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true))
        report.keychainItems = countOwnKeychainItems()
        return report
    }

    func clearAppCaches() throws {
        let fm = FileManager.default
        if let caches = fm.urls(for: .cachesDirectory, in: .userDomainMask).first {
            try removeContents(of: caches, fileManager: fm)
        }
        let temp = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        try removeContents(of: temp, fileManager: fm)
    }

    func clearOwnKeychain() throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService
        ]
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw CleanerError.keychain(status)
        }
    }

    private func countOwnKeychainItems() -> Int {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecMatchLimit as String: kSecMatchLimitAll,
            kSecReturnAttributes as String: true
        ]
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess else { return 0 }
        if let rows = result as? [[String: Any]] { return rows.count }
        return result == nil ? 0 : 1
    }

    private func directorySize(_ url: URL) -> Int64 {
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(
            at: url,
            includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else { return 0 }

        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            guard let values = try? fileURL.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey]),
                  values.isRegularFile == true else { continue }
            total += Int64(values.fileSize ?? 0)
        }
        return total
    }

    private func removeContents(of directory: URL, fileManager: FileManager) throws {
        guard fileManager.fileExists(atPath: directory.path) else { return }
        let contents = try fileManager.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        )
        for item in contents {
            try fileManager.removeItem(at: item)
        }
    }
}
