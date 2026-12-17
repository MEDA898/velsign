import Foundation

@_silgen_name("rs_call")
private func rsCall(_ json: UnsafePointer<CChar>, _ password: UnsafePointer<CChar>)
  -> UnsafeMutablePointer<CChar>?
@_silgen_name("rs_free_string")
private func rsFree(_ ptr: UnsafeMutablePointer<CChar>)

struct Failure: LocalizedError {
  let message: String
  init(_ text: String) { message = text }
  var errorDescription: String? { message }
}

struct Meta: Codable {
  var name, team, bundle, version, build, exe, arch, rights: String?
  var start, end: Double?
  var size: Int64?
  var devices, log: [String]?
  var all, ok: Bool?
  var percent: Int?
  var error: String?
}

enum Core {
  static func call(_ request: [String: String], password: String = "") throws -> Meta {
    guard !password.utf8.contains(0) else { throw Failure("Недопустимый пароль") }
    let json = String(decoding: try JSONEncoder().encode(request), as: UTF8.self)
    return try json.withCString { input in
      try password.withCString { secret in
        guard let result = rsCall(input, secret) else { throw Failure("Ядро не ответило") }
        defer { rsFree(result) }
        let meta = try JSONDecoder().decode(Meta.self, from: Data(String(cString: result).utf8))
        if let error = meta.error { throw Failure("Не удалось выполнить операцию. \(error)") }
        return meta
      }
    }
  }
}
