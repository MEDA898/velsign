import Foundation

@_silgen_name("rs_core_version")
func rs_core_version() -> UnsafePointer<CChar>

@_silgen_name("rs_core_arch")
func rs_core_arch() -> UnsafePointer<CChar>

@_silgen_name("rs_self_test")
func rs_self_test() -> Int32

@_silgen_name("rs_parse_p12")
func rs_parse_p12(_ der: UnsafePointer<UInt8>?, _ derLen: Int, _ pass: UnsafePointer<UInt8>?, _ passLen: Int) -> UnsafeMutablePointer<CChar>?

@_silgen_name("rs_parse_profile")
func rs_parse_profile(_ data: UnsafePointer<UInt8>?, _ len: Int) -> UnsafeMutablePointer<CChar>?

@_silgen_name("rs_inspect_ipa")
func rs_inspect_ipa(_ path: UnsafePointer<CChar>?, _ iconOut: UnsafePointer<CChar>?) -> UnsafeMutablePointer<CChar>?

@_silgen_name("rs_sign_ipa")
func rs_sign_ipa(
    _ ipa: UnsafePointer<CChar>?,
    _ p12: UnsafePointer<CChar>?,
    _ password: UnsafePointer<CChar>?,
    _ profile: UnsafePointer<CChar>?,
    _ output: UnsafePointer<CChar>?,
    _ workdir: UnsafePointer<CChar>?,
    _ cb: (@convention(c) (Int32, UnsafePointer<CChar>?, UnsafeMutableRawPointer?) -> Void)?,
    _ ctx: UnsafeMutableRawPointer?
) -> UnsafeMutablePointer<CChar>?

@_silgen_name("rs_free_string")
func rs_free_string(_ ptr: UnsafeMutablePointer<CChar>?)

final class SignProgressContext {
    var onProgress: ((Double, String) -> Void)?
}

enum RustCore {
    static var version: String { String(cString: rs_core_version()) }
    static var arch: String { String(cString: rs_core_arch()) }
    static var isHealthy: Bool { rs_self_test() == 1 }

    private static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        return d
    }()

    private static func consume(_ ptr: UnsafeMutablePointer<CChar>?) -> String {
        guard let ptr else { return "{}" }
        let s = String(cString: ptr)
        rs_free_string(ptr)
        return s
    }

    private static func decode<T: Decodable>(_ type: T.Type, _ json: String) -> T? {
        guard let data = json.data(using: .utf8) else { return nil }
        return try? decoder.decode(type, from: data)
    }

    static func parseP12(der: Data, password: String) -> CertInfo {
        let json: String = der.withUnsafeBytes { derBuf in
            let passData = Array(password.utf8)
            return passData.withUnsafeBufferPointer { passBuf in
                let ptr = rs_parse_p12(
                    derBuf.bindMemory(to: UInt8.self).baseAddress, der.count,
                    passBuf.baseAddress, passData.count
                )
                return consume(ptr)
            }
        }
        return decode(CertInfo.self, json) ?? CertInfo.failed("decode")
    }

    static func parseProfile(data: Data) -> ProfileInfo {
        let json: String = data.withUnsafeBytes { buf in
            consume(rs_parse_profile(buf.bindMemory(to: UInt8.self).baseAddress, data.count))
        }
        return decode(ProfileInfo.self, json) ?? ProfileInfo.failed("decode")
    }

    static func inspectIPA(path: String, iconOut: String) -> IpaInfo {
        let json: String = path.withCString { p in
            iconOut.withCString { ic in
                consume(rs_inspect_ipa(p, ic))
            }
        }
        return decode(IpaInfo.self, json) ?? IpaInfo.failed("decode")
    }

    static func signIPA(
        ipaPath: String,
        p12Path: String,
        password: String,
        profilePath: String,
        outputPath: String,
        workdir: String,
        onProgress: @escaping (Double, String) -> Void
    ) -> SignResult {
        let ctx = SignProgressContext()
        ctx.onProgress = onProgress
        let ctxPtr = Unmanaged.passRetained(ctx).toOpaque()
        defer { Unmanaged<SignProgressContext>.fromOpaque(ctxPtr).release() }

        let cb: @convention(c) (Int32, UnsafePointer<CChar>?, UnsafeMutableRawPointer?) -> Void = { pct, msg, ptr in
            guard let ptr = ptr else { return }
            let obj = Unmanaged<SignProgressContext>.fromOpaque(ptr).takeUnretainedValue()
            let s = msg.map { String(cString: $0) } ?? ""
            obj.onProgress?(Double(pct), s)
        }

        let json: String = ipaPath.withCString { ipa in
            p12Path.withCString { p12 in
                password.withCString { pass in
                    profilePath.withCString { prof in
                        outputPath.withCString { out in
                            workdir.withCString { wd in
                                consume(rs_sign_ipa(ipa, p12, pass, prof, out, wd, cb, ctxPtr))
                            }
                        }
                    }
                }
            }
        }
        return decode(SignResult.self, json) ?? SignResult.failed("decode")
    }
}
