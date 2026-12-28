// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "btw",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(name: "btw", dependencies: ["ImageVerification"], path: "Sources/btw"),
        // On its own so it can be tested without a VM, a window or a download.
        .target(name: "ImageVerification", path: "Sources/ImageVerification"),
        .testTarget(name: "ImageVerificationTests", dependencies: ["ImageVerification"]),
    ]
)
