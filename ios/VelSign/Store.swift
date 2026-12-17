import Security
import SwiftUI

enum Vault {
  private static func query(_ id: String) -> [String: Any] {
    [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: "VelSign.P12",
      kSecAttrAccount as String: id,
    ]
  }
  static func save(_ password: String, _ id: String) throws {
    var q = query(id)
    q[kSecValueData as String] = Data(password.utf8)
    q[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
    let status = SecItemAdd(q as CFDictionary, nil)
    guard status == errSecSuccess else { throw Failure("Связка ключей недоступна (\(status))") }
  }
  static func read(_ id: String) throws -> String {
    var q = query(id)
    q[kSecReturnData as String] = true
    var item: CFTypeRef?
    guard SecItemCopyMatching(q as CFDictionary, &item) == errSecSuccess,
      let data = item as? Data
    else { throw Failure("Импортируйте сертификат заново. Пароль недоступен.") }
    return String(decoding: data, as: UTF8.self)
  }
  static func remove(_ id: String) throws {
    let s = SecItemDelete(query(id) as CFDictionary)
    if s != errSecSuccess && s != errSecItemNotFound {
      throw Failure("Не удалось удалить пароль (\(s))")
    }
  }
}

enum Kind: String, Codable, CaseIterable {
  case signed, project, cert, profile
  var title: String {
    switch self {
    case .signed: return "Подписанные IPA"
    case .project: return "Проекты"
    case .cert: return "Сертификаты"
    case .profile: return "Профили"
    }
  }
}
struct Entry: Identifiable, Codable {
  let id: String
  let kind: Kind
  let filename: String
  let meta: Meta
  let date: Date
  static var root: URL {
    FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
      .appendingPathComponent("VelSign")
  }
  var folder: URL { Self.root.appendingPathComponent(id) }
  var url: URL { folder.appendingPathComponent(filename) }
  var title: String { meta.name.flatMap { $0.isEmpty ? nil : $0 } ?? filename }
  static func create(kind: Kind, filename: String, work: (URL, URL) throws -> Meta) throws -> Entry
  {
    let id = UUID().uuidString
    let folder = root.appendingPathComponent(id)
    let fm = FileManager.default
    try fm.createDirectory(
      at: folder, withIntermediateDirectories: true,
      attributes: [.protectionKey: FileProtectionType.complete])
    do {
      var dir = folder
      var values = URLResourceValues()
      values.isExcludedFromBackup = true
      try dir.setResourceValues(values)
      let file = folder.appendingPathComponent(filename)
      let meta = try work(file, folder.appendingPathComponent("preview.png"))
      try fm.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: file.path)
      let entry = Entry(id: id, kind: kind, filename: filename, meta: meta, date: Date())
      try JSONEncoder().encode(entry).write(
        to: folder.appendingPathComponent("record.json"),
        options: [.atomic, .completeFileProtection])
      return entry
    } catch {
      try? fm.removeItem(at: folder)
      throw error
    }
  }
  static func load() -> [Entry] {
    let folders =
      (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil))
      ?? []
    return folders.compactMap { folder -> Entry? in
      guard let data = try? Data(contentsOf: folder.appendingPathComponent("record.json")),
        let item = try? JSONDecoder().decode(Entry.self, from: data),
        item.id == folder.lastPathComponent, item.filename == item.url.lastPathComponent,
        FileManager.default.fileExists(atPath: item.url.path)
      else { return nil }
      return item
    }.sorted { $0.date > $1.date }
  }
  static func output(_ pattern: String, _ project: Entry) -> String {
    let s = pattern.replacingOccurrences(of: "{name}", with: project.title)
      .replacingOccurrences(of: "{version}", with: project.meta.version ?? "1")
    let safe = String(
      s.unicodeScalars.map {
        CharacterSet.alphanumerics.contains($0) || "-_ .".unicodeScalars.contains($0)
          ? Character(String($0)) : "_"
      })
    let stem = (safe.lowercased().hasSuffix(".ipa") ? String(safe.dropLast(4)) : safe)
      .trimmingCharacters(in: CharacterSet(charactersIn: ". "))
    return String((stem.isEmpty ? "VelSign_signed" : stem).prefix(60)) + ".ipa"
  }
}

@MainActor
final class Store: ObservableObject {
  @Published var entries = Entry.load()
  @Published var tab = 0
  @Published var picker = false
  @Published var pending: URL?
  @Published var askPassword = false
  @Published var error: String?
  @Published var working = false
  @Published var signing = false
  @Published var progress = Meta()
  @Published var selected: [Kind: String] = [:]
  @Published var replacement = ""
  @Published var last: Entry?
  func list(_ k: Kind) -> [Entry] { entries.filter { $0.kind == k } }
  func current(_ k: Kind) -> Entry? {
    let rows = list(k)
    return rows.first { $0.id == selected[k] } ?? rows.first
  }
  func choose(_ e: Entry) {
    if e.kind == .project { replacement = "" }
    selected[e.kind] = e.id
    UserDefaults.standard.set(e.id, forKey: e.kind.rawValue)
  }
  init() {
    for k in Kind.allCases { selected[k] = UserDefaults.standard.string(forKey: k.rawValue) }
  }
  func remove(_ item: Entry) {
    do {
      if item.kind == .cert { try Vault.remove(item.id) }
      try FileManager.default.removeItem(at: item.folder)
      entries.removeAll { $0.id == item.id }
      if last?.id == item.id { last = nil }
      if item.kind == .project { replacement = "" }
    } catch { self.error = error.localizedDescription }
  }
  func opened(_ url: URL) {
    if url.pathExtension.lowercased() == "p12" {
      pending = url
      askPassword = true
    } else {
      load(url, "")
    }
  }
  func load(_ src: URL, _ password: String) {
    guard !working else { return }
    let kind: Kind
    switch src.pathExtension.lowercased() {
    case "p12": kind = .cert
    case "mobileprovision": kind = .profile
    case "ipa", "tipa": kind = .project
    default:
      error = "Выберите IPA, TIPA, P12 или mobileprovision"
      return
    }
    working = true
    pending = nil
    Task {
      defer { working = false }
      do {
        let item = try await Task.detached(priority: .userInitiated) {
          let access = src.startAccessingSecurityScopedResource()
          defer { if access { src.stopAccessingSecurityScopedResource() } }
          let info = try src.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
          guard info.isRegularFile == true, info.isSymbolicLink != true else {
            throw Failure("Нужен обычный файл")
          }
          let e = try Entry.create(kind: kind, filename: src.lastPathComponent) { file, icon in
            try FileManager.default.copyItem(at: src, to: file)
            return try Core.call(
              ["op": kind.rawValue, "path": file.path, "icon": icon.path], password: password)
          }
          if kind == .cert {
            do { try Vault.save(password, e.id) } catch {
              try? FileManager.default.removeItem(at: e.folder)
              throw error
            }
          }
          return e
        }.value
        entries.insert(item, at: 0)
        choose(item)
        tab = kind == .project ? 1 : 2
      } catch { self.error = error.localizedDescription }
    }
  }
  func sign(_ pattern: String) {
    guard !working else { return }
    guard let app = current(.project) else {
      picker = true
      return
    }
    guard let cert = current(.cert), let profile = current(.profile) else {
      tab = 2
      error = "Выберите сертификат P12 и профиль mobileprovision"
      return
    }
    let bundle = replacement.trimmingCharacters(in: .whitespacesAndNewlines)
    working = true
    signing = true
    progress = Meta()
    last = nil
    tab = 0
    Task {
      defer {
        working = false
        signing = false
      }
      do {
        let result = try await Task.detached(priority: .userInitiated) {
          let password = try Vault.read(cert.id)
          return try Entry.create(kind: .signed, filename: Entry.output(pattern, app)) { file, _ in
            try Core.call(
              [
                "op": "sign", "path": app.url.path, "cert": cert.url.path,
                "profile": profile.url.path, "bundle": bundle, "output": file.path,
              ], password: password)
          }
        }.value
        poll()
        entries.insert(result, at: 0)
        last = result
      } catch {
        poll()
        progress.log = (progress.log ?? []) + ["Операция остановлена"]
        self.error = error.localizedDescription
      }
    }
  }
  func poll() {
    if signing, let p = try? Core.call(["op": "status"]) { progress = p }
  }
}
