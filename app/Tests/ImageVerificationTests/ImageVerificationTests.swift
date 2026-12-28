import CryptoKit
import XCTest

@testable import ImageVerification

/// Every test signs with a throwaway key made on the spot.
final class ImageVerificationTests: XCTestCase {
    private let key = Curve25519.Signing.PrivateKey()
    private let image = Data((0..<100_000).map { UInt8(truncatingIfNeeded: $0 &* 31) })
    private let file = "btw-factory.tar.gz"
    private var archive: URL!

    override func setUpWithError() throws {
        archive = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try image.write(to: archive)
    }

    override func tearDownWithError() throws {
        try FileManager.default.removeItem(at: archive)
    }

    private func verifier() throws -> ImageVerifier {
        try ImageVerifier(publicKey: key.publicKey.rawRepresentation.base64EncodedString())
    }

    private func manifest(version: String = "1.2.3", file: String = "btw-factory.tar.gz") throws -> Data {
        let hash = SHA256.hash(data: image).map { String(format: "%02x", $0) }.joined()
        return try JSONEncoder().encode(
            ImageManifest(version: version, file: file, size: Int64(image.count), sha256: hash))
    }

    /// The whole check, in the order the app does it.
    private func verify(_ data: Data, signature: Data) throws {
        let verifier = try verifier()
        let manifest = try verifier.manifest(from: data, signature: signature, version: "1.2.3", file: file)
        try verifier.check(archive, against: manifest)
    }

    private func assertRefused(
        _ data: Data, signature: Data, _ expected: VerificationError, line: UInt = #line
    ) {
        XCTAssertThrowsError(try verify(data, signature: signature), line: line) {
            XCTAssertEqual($0 as? VerificationError, expected, line: line)
        }
    }

    func testValidImage() throws {
        let data = try manifest()
        XCTAssertNoThrow(try verify(data, signature: key.signature(for: data)))
    }

    func testChangedImage() throws {
        let data = try manifest()
        var changed = image
        changed[50_000] ^= 1  // one bit, same size
        try changed.write(to: archive)
        assertRefused(data, signature: try key.signature(for: data), .wrongHash)
    }

    func testShortDownload() throws {
        let data = try manifest()
        try image.dropLast().write(to: archive)
        assertRefused(data, signature: try key.signature(for: data), .wrongSize)
    }

    func testChangedManifest() throws {
        var data = try manifest()
        let signature = try key.signature(for: data)
        data.append(0x20)  // still the same JSON, but not the signed bytes
        assertRefused(data, signature: signature, .badSignature)
    }

    func testWrongKey() throws {
        let data = try manifest()
        let other = Curve25519.Signing.PrivateKey()
        assertRefused(data, signature: try other.signature(for: data), .badSignature)
    }

    func testMissingSignature() throws {
        assertRefused(try manifest(), signature: Data(), .badSignature)
    }

    func testWrongVersion() throws {
        let data = try manifest(version: "1.2.2")
        assertRefused(data, signature: try key.signature(for: data), .wrongVersion(found: "1.2.2", expected: "1.2.3"))
    }

    func testWrongFile() throws {
        let data = try manifest(file: "other.tar.gz")
        assertRefused(data, signature: try key.signature(for: data), .wrongFile("other.tar.gz"))
    }

    func testSignedButNotAManifest() throws {
        let data = Data("{}".utf8)
        assertRefused(data, signature: try key.signature(for: data), .unreadableManifest)
    }

    func testPlaceholderKey() {
        XCTAssertThrowsError(try ImageVerifier(publicKey: "REPLACE-WITH-YOUR-PUBLIC-KEY"))
    }
}
