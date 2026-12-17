import SwiftUI
import Combine

enum AppTab: Int, CaseIterable, Identifiable {
    case home, projects, certificate, files, settings
    var id: Int { rawValue }
    var title: String {
        switch self {
        case .home: return "Главная"
        case .projects: return "Проекты"
        case .certificate: return "Сертификат"
        case .files: return "Файлы"
        case .settings: return "Настройки"
        }
    }
    var icon: String {
        switch self {
        case .home: return "play.circle.fill"
        case .projects: return "shippingbox.fill"
        case .certificate: return "checkmark.seal.fill"
        case .files: return "folder.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

final class AppState: ObservableObject {
    @Published var selectedTab: AppTab = .home
    @Published var certs: [CertRecord] = []
    @Published var profiles: [ProfileRecord] = []
    @Published var projects: [ProjectRecord] = []
    @Published var signed: [SignedRecord] = []

    @Published var accentBlue: Bool = false
    @Published var particlesEnabled: Bool = true
    @Published var outputTemplate: String = "{name}_{version}_signed.ipa"

    private var certsFile: URL { Storage.root.appendingPathComponent("certs.json") }
    private var profilesFile: URL { Storage.root.appendingPathComponent("profiles.json") }
    private var projectsFile: URL { Storage.root.appendingPathComponent("projects.json") }
    private var signedFile: URL { Storage.root.appendingPathComponent("signed.json") }

    init() {
        load()
    }

    func load() {
        certs = Storage.load([CertRecord].self, from: certsFile) ?? []
        profiles = Storage.load([ProfileRecord].self, from: profilesFile) ?? []
        projects = Storage.load([ProjectRecord].self, from: projectsFile) ?? []
        signed = Storage.load([SignedRecord].self, from: signedFile) ?? []
    }

    private func persist() {
        Storage.save(certs, to: certsFile)
        Storage.save(profiles, to: profilesFile)
        Storage.save(projects, to: projectsFile)
        Storage.save(signed, to: signedFile)
    }

    func certFile(_ record: CertRecord) -> URL {
        Storage.certsDir.appendingPathComponent(record.fileName)
    }
    func profileFile(_ record: ProfileRecord) -> URL {
        Storage.profilesDir.appendingPathComponent(record.fileName)
    }
    func projectDir(_ record: ProjectRecord) -> URL {
        Storage.projectsDir.appendingPathComponent(record.id, isDirectory: true)
    }
    func projectIPA(_ record: ProjectRecord) -> URL {
        projectDir(record).appendingPathComponent("app.ipa")
    }
    func signedFileURL(_ record: SignedRecord) -> URL {
        Storage.signedDir.appendingPathComponent(record.fileName)
    }

    func importP12(from url: URL, password: String) -> String? {
        let id = Storage.uniqueID()
        let dest = Storage.certsDir.appendingPathComponent("\(id).p12")
        do { try Storage.copySecurityScoped(from: url, to: dest) }
        catch { return "copy: \(error.localizedDescription)" }

        let data = (try? Data(contentsOf: dest)) ?? Data()
        let info = RustCore.parseP12(der: data, password: password)
        if !info.ok {
            try? FileManager.default.removeItem(at: dest)
            return info.error.isEmpty ? "Не удалось разобрать .p12" : info.error
        }
        Keychain.save(password, forKey: "cert_\(id)")
        certs.append(CertRecord(id: id, fileName: "\(id).p12", info: info, createdAt: Date()))
        persist()
        return nil
    }

    func importProfile(from url: URL) -> String? {
        let id = Storage.uniqueID()
        let dest = Storage.profilesDir.appendingPathComponent("\(id).mobileprovision")
        do { try Storage.copySecurityScoped(from: url, to: dest) }
        catch { return "copy: \(error.localizedDescription)" }

        let data = (try? Data(contentsOf: dest)) ?? Data()
        let info = RustCore.parseProfile(data: data)
        if !info.ok {
            try? FileManager.default.removeItem(at: dest)
            return info.error.isEmpty ? "Не удалось разобрать профиль" : info.error
        }
        profiles.append(ProfileRecord(id: id, fileName: "\(id).mobileprovision", info: info, createdAt: Date()))
        persist()
        return nil
    }

    func importIPA(from url: URL) -> String? {
        let id = Storage.uniqueID()
        let folder = Storage.projectsDir.appendingPathComponent(id, isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let dest = folder.appendingPathComponent("app.ipa")
        do { try Storage.copySecurityScoped(from: url, to: dest) }
        catch { return "copy: \(error.localizedDescription)" }

        let iconDest = folder.appendingPathComponent("icon.png")
        let info = RustCore.inspectIPA(path: dest.path, iconOut: iconDest.path)
        if !info.ok {
            try? FileManager.default.removeItem(at: folder)
            return info.error.isEmpty ? "Не удалось разобрать IPA" : info.error
        }
        let rec = ProjectRecord(id: id, originalName: url.lastPathComponent, info: info, createdAt: Date())
        projects.append(rec)
        persist()
        return nil
    }

    func deleteCert(_ record: CertRecord) {
        try? FileManager.default.removeItem(at: certFile(record))
        Keychain.delete(forKey: "cert_\(record.id)")
        certs.removeAll { $0.id == record.id }
        persist()
    }

    func deleteProfile(_ record: ProfileRecord) {
        try? FileManager.default.removeItem(at: profileFile(record))
        profiles.removeAll { $0.id == record.id }
        persist()
    }

    func deleteProject(_ record: ProjectRecord) {
        try? FileManager.default.removeItem(at: projectDir(record))
        projects.removeAll { $0.id == record.id }
        persist()
    }

    func deleteSigned(_ record: SignedRecord) {
        try? FileManager.default.removeItem(at: signedFileURL(record))
        signed.removeAll { $0.id == record.id }
        persist()
    }

    func makeOutputName(project: ProjectRecord) -> String {
        let template = outputTemplate.isEmpty ? "{name}_{version}_signed.ipa" : outputTemplate
        let safeName = (project.info.displayName.isEmpty ? project.info.bundleId : project.info.displayName)
            .replacingOccurrences(of: " ", with: "_")
        let name = template
            .replacingOccurrences(of: "{name}", with: safeName)
            .replacingOccurrences(of: "{version}", with: project.info.version)
            .replacingOccurrences(of: "{bundle}", with: project.info.bundleId)
        let final = name.hasSuffix(".ipa") ? name : name + ".ipa"
        return final
    }
}
