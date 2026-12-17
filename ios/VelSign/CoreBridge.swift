import Foundation

enum RustCore {
    static var version: String {
        guard let ptr = rs_core_version() else { return "unknown" }
        return String(cString: ptr)
    }

    static var arch: String {
        guard let ptr = rs_core_arch() else { return "arm64" }
        return String(cString: ptr)
    }

    static var isHealthy: Bool {
        rs_self_test() == 1
    }
}
