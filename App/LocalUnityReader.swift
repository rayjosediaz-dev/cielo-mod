import Foundation

enum LocalUnityError: LocalizedError {
    case invalid, unsupported, incomplete
    var errorDescription: String? {
        switch self {
        case .invalid: return "Archivo UnityFS inválido o truncado."
        case .unsupported: return "Versión UnityFS no compatible."
        case .incomplete: return "Lectura local disponible; falta integrar el editor de texturas."
        }
    }
}

struct LocalUnityHeader: Sendable {
    let version: UInt32
    let playerVersion: String
    let engineVersion: String
    let fileSize: UInt64
    let compressedInfoSize: UInt32
    let uncompressedInfoSize: UInt32
    let flags: UInt32
    static func read(_ url: URL) throws -> Self {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        let data = try handle.read(upToCount: 4096) ?? Data()
        let bytes = Array(data)
        var pos = 0
        func string() throws -> String {
            guard pos < bytes.count, let end = bytes[pos...].firstIndex(of: 0),
                  let value = String(bytes: bytes[pos..<end], encoding: .utf8) else { throw LocalUnityError.invalid }
            pos = end + 1
            return value
        }
        func number(_ count: Int) throws -> UInt64 {
            guard pos + count <= bytes.count else { throw LocalUnityError.invalid }
            var value: UInt64 = 0
            for b in bytes[pos..<pos+count] { value = (value << 8) | UInt64(b) }
            pos += count
            return value
        }
        guard try string() == "UnityFS" else { throw LocalUnityError.invalid }
        let version = UInt32(try number(4))
        guard (6...8).contains(version) else { throw LocalUnityError.unsupported }
        let player = try string()
        let engine = try string()
        let size = try number(8)
        let compressed = UInt32(try number(4))
        let uncompressed = UInt32(try number(4))
        let flags = UInt32(try number(4))
        let actual = try handle.seekToEnd()
        guard size == actual, compressed > 0, uncompressed > 0, UInt64(compressed) <= actual - UInt64(pos) else { throw LocalUnityError.invalid }
        return Self(version: version, playerVersion: player, engineVersion: engine, fileSize: size, compressedInfoSize: compressed, uncompressedInfoSize: uncompressed, flags: flags)
    }
}
