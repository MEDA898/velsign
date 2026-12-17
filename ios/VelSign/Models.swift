import Foundation

struct CertInfo: Codable {
    var ok: Bool = false
    var error: String = ""
    var commonName: String = ""
    var teamId: String = ""
    var notBefore: String = ""
    var notAfter: String = ""
    var serial: String = ""
    var subject: String = ""
    var issuer: String = ""

    static func failed(_ msg: String) -> CertInfo {
        var c = CertInfo(); c.error = msg; return c
    }
}

struct ProfileInfo: Codable {
    var ok: Bool = false
    var error: String = ""
    var name: String = ""
    var teamId: String = ""
    var appId: String = ""
    var expiration: String = ""
    var uuid: String = ""
    var deviceCount: Int = 0
    var devices: [String] = []
    var entitlementsXml: String = ""

    static func failed(_ msg: String) -> ProfileInfo {
        var p = ProfileInfo(); p.error = msg; return p
    }
}

struct IpaInfo: Codable {
    var ok: Bool = false
    var error: String = ""
    var bundleId: String = ""
    var displayName: String = ""
    var version: String = ""
    var build: String = ""
    var executable: String = ""
    var architectures: [String] = []
    var size: UInt64 = 0
    var iconPath: String = ""

    static func failed(_ msg: String) -> IpaInfo {
        var i = IpaInfo(); i.error = msg; return i
    }
}

struct SignResult: Codable {
    var ok: Bool = false
    var error: String = ""
    var outputPath: String = ""
    var log: [String] = []

    static func failed(_ msg: String) -> SignResult {
        var s = SignResult(); s.error = msg; return s
    }
}

struct CertRecord: Identifiable, Codable {
    var id: String
    var fileName: String
    var info: CertInfo
    var createdAt: Date
}

struct ProfileRecord: Identifiable, Codable {
    var id: String
    var fileName: String
    var info: ProfileInfo
    var createdAt: Date
}

struct ProjectRecord: Identifiable, Codable {
    var id: String
    var originalName: String
    var info: IpaInfo
    var createdAt: Date
}

struct SignedRecord: Identifiable, Codable {
    var id: String
    var fileName: String
    var projectName: String
    var createdAt: Date
}
