import CryptoKit
import Foundation

/// What a release says about its disk image. It's published next to the image
/// as btw-factory.json, with an Ed25519 signature of its exact bytes in
/// btw-factory.json.sig (scripts/sign-image.sh makes both).
public struct ImageManifest: Codable, Equatable {
    public let version: String
    public let file: String
    public let size: Int64
    public let sha256: String
}

public enum VerificationError: LocalizedError, Equatable {
    case badKey
    case badSignature
    case unreadableManifest
    case wrongVersion(found: String, expected: String)
    case wrongFile(String)
    case wrongSize
    case wrongHash

    public var errorDescription: String? {
        switch self {
        case .badKey:
            return "This build of btw has a release key it can't read, so it can't check downloads."
        case .badSignature:
            return "The btw disk image isn't signed by btw's release key, so it wasn't used."
        case .unreadableManifest:
            return "The btw disk image's description couldn't be read, so it wasn't used."
        case .wrongVersion(let found, let expected):
            return "The btw disk image is for version \(found), not \(expected), so it wasn't used."
        case .wrongFile(let name):
            return "The signature is for another file (\(name)), so the btw disk image wasn't used."
        case .wrongSize:
            return "The btw disk image is incomplete or has the wrong size. Try downloading it again."
        case .wrongHash:
            return "The btw disk image doesn't match its signed checksum, so it wasn't used."
        }
    }
}

/// Checks a release's disk image before anything unpacks it. Every check must
/// pass; there's no way to carry on without one.
public struct ImageVerifier {
    private let key: Curve25519.Signing.PublicKey

    /// `publicKey` is the raw 32-byte Ed25519 key in base64.
    public init(publicKey: String) throws {
        guard let raw = Data(base64Encoded: publicKey),
              let key = try? Curve25519.Signing.PublicKey(rawRepresentation: raw)
        else { throw VerificationError.badKey }
        self.key = key
    }

    /// The signature comes first: nothing in the manifest is even parsed
    /// before the bytes are known to be the release's own.
    public func manifest(from data: Data, signature: Data, version: String, file: String) throws -> ImageManifest {
        guard key.isValidSignature(signature, for: data) else { throw VerificationError.badSignature }
        guard let manifest = try? JSONDecoder().decode(ImageManifest.self, from: data) else {
            throw VerificationError.unreadableManifest
        }
        // An older release's files are signed too, so the version has to match.
        guard manifest.version == version else {
            throw VerificationError.wrongVersion(found: manifest.version, expected: version)
        }
        guard manifest.file == file else { throw VerificationError.wrongFile(manifest.file) }
        return manifest
    }

    /// Checks the downloaded file against a manifest that passed the above.
    public func check(_ archive: URL, against manifest: ImageManifest) throws {
        let attributes = try FileManager.default.attributesOfItem(atPath: archive.path)
        guard let size = attributes[.size] as? NSNumber, size.int64Value == manifest.size else {
            throw VerificationError.wrongSize
        }
        guard try Self.sha256(of: archive) == manifest.sha256.lowercased() else {
            throw VerificationError.wrongHash
        }
    }

    /// Hashes in 4 MiB pieces: the image is far too big to hold in memory.
    static func sha256(of file: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: file)
        defer { try? handle.close() }
        var hash = SHA256()
        while try autoreleasepool(invoking: {
            guard let chunk = try handle.read(upToCount: 4 << 20), !chunk.isEmpty else { return false }
            hash.update(data: chunk)
            return true
        }) {}
        return hash.finalize().map { String(format: "%02x", $0) }.joined()
    }
}
