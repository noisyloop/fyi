import AppKit
import Foundation
import ImageVerification

/// The btw factory disk: downloaded once from this version's GitHub release,
/// checked against btw's release key, unpacked next to the VMs, and cloned
/// (copy-on-write) into each new VM's disk.
enum FactoryImage {
    private static let archiveName = "btw-factory.tar.gz"
    private static let manifestName = "btw-factory.json"

    /// Always this app's own release, never "latest": an older app would
    /// otherwise get a newer image and keep it as its own.
    private static func releaseURL(_ file: String) -> URL {
        URL(string: "https://github.com/noisyloop/fyi/releases/download/v\(version)/\(file)")!
    }

    enum Failure: LocalizedError {
        case notPublished

        var errorDescription: String? {
            "No signed btw disk image has been published for this version."
        }
    }

    static func directory() throws -> URL {
        let support = try FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        let url = support.appendingPathComponent("btw/factory", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    /// Each app version boots the image from its own release, so the cache is
    /// keyed by version: a new app downloads its image once instead of reusing
    /// an older one.
    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
    }

    /// Only images that passed every check get this name, so one cached before
    /// btw checked them, or picked by hand, is never taken for a verified one.
    private static func verifiedImageURL() throws -> URL {
        try directory().appendingPathComponent("btw-factory-\(version)-verified.img")
    }

    /// Returns the unpacked factory image, downloading and checking it first if
    /// needed. If any check fails, the download is deleted and nothing changes.
    static func ensure() throws -> URL {
        let image = try verifiedImageURL()
        if FileManager.default.fileExists(atPath: image.path) { return image }

        // A development build, or one without a release key, has nothing it
        // could download and trust; the launcher asks for a local image then.
        guard version != "dev", !releasePublicKey.hasPrefix("REPLACE-") else { throw Failure.notPublished }
        let verifier = try ImageVerifier(publicKey: releasePublicKey)

        let folder = try directory().appendingPathComponent("download", isDirectory: true)
        try? FileManager.default.removeItem(at: folder)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }

        let window = ProgressWindow(title: "Setting up btw")
        defer { window.close() }

        // The signed manifest first: if it's no good, there's no point in
        // downloading the image.
        window.update("Checking this version of btw…")
        let manifestFile = try fetch(manifestName, into: folder, window: window)
        let signatureFile: URL
        do {
            signatureFile = try fetch(manifestName + ".sig", into: folder, window: window)
        } catch Failure.notPublished {
            throw VerificationError.badSignature
        }
        let manifest = try verifier.manifest(
            from: Data(contentsOf: manifestFile), signature: Data(contentsOf: signatureFile),
            version: version, file: archiveName)

        window.update("Downloading btw…")
        let archive = try fetch(archiveName, into: folder, window: window) { written, total in
            DispatchQueue.main.async {
                let done = ByteCountFormatter.string(fromByteCount: written, countStyle: .file)
                if total > 0 {
                    let all = ByteCountFormatter.string(fromByteCount: total, countStyle: .file)
                    window.update("Downloading btw: \(done) of \(all)", fraction: Double(written) / Double(total))
                } else {
                    window.update("Downloading btw: \(done)")
                }
            }
        }
        window.update("Checking btw…")
        try window.run { try verifier.check(archive, against: manifest) }
        return try unpack(archive, to: image, window: window)
    }

    /// Downloads one of the release's files.
    private static func fetch(
        _ file: String, into folder: URL, window: ProgressWindow,
        report: @escaping (Int64, Int64) -> Void = { _, _ in }
    ) throws -> URL {
        let destination = folder.appendingPathComponent(file)
        let download = FactoryDownload(destination: destination, report: report)
        window.onCancel = { download.cancel() }
        try window.run { try download.run(releaseURL(file)) }
        return destination
    }

    /// Uses a disk image the person picked: a btw-factory.img as is, or a
    /// btw-factory.tar.gz (from a release or a Build run's artifacts, possibly
    /// already un-gzipped by Safari) unpacked. It isn't checked: the person
    /// vouches for it, and it's kept apart from verified images.
    static func use(_ file: URL) throws -> URL {
        let name = file.lastPathComponent.lowercased()
        if name.hasSuffix(".img") { return file }
        guard name.hasSuffix(".tar.gz") || name.hasSuffix(".tgz") || name.hasSuffix(".tar") else {
            throw BTWError("Choose btw-factory.tar.gz or btw-factory.img.")
        }
        let window = ProgressWindow(title: "Setting up btw")
        defer { window.close() }
        let image = try directory().appendingPathComponent("btw-factory-local.img")
        return try unpack(file, to: image, window: window)
    }

    private static func unpack(_ archive: URL, to image: URL, window: ProgressWindow) throws -> URL {
        let directory = try directory()
        // Unpack into a scratch folder first so an interrupted unpack never
        // leaves a half-written image where the next launch would trust it.
        let scratch = directory.appendingPathComponent("unpacking", isDirectory: true)
        try? FileManager.default.removeItem(at: scratch)
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: scratch) }

        window.update("Unpacking btw…")
        let tar = Process()
        tar.executableURL = URL(fileURLWithPath: "/usr/bin/tar")
        tar.arguments = ["-xf", archive.path, "-C", scratch.path]  // tar detects gzip itself
        window.onCancel = { tar.terminate() }
        try window.run {
            try tar.run()
            tar.waitUntilExit()
            guard tar.terminationStatus == 0 else {
                throw BTWError("Couldn't unpack \(archive.lastPathComponent) (tar exited with status \(tar.terminationStatus)).")
            }
        }

        let unpacked = scratch.appendingPathComponent("btw-factory.img")
        guard FileManager.default.fileExists(atPath: unpacked.path) else {
            throw BTWError("\(archive.lastPathComponent) doesn't contain btw-factory.img.")
        }
        try? FileManager.default.removeItem(at: image)
        try FileManager.default.moveItem(at: unpacked, to: image)
        removeOlderImages(keeping: image)
        return image
    }

    /// Existing VMs hold their own copy-on-write clones, so older cached
    /// images can go without affecting them.
    private static func removeOlderImages(keeping current: URL) {
        guard let directory = try? directory(),
              let names = try? FileManager.default.contentsOfDirectory(atPath: directory.path)
        else { return }
        for name in names where name.hasPrefix("btw-factory") && name.hasSuffix(".img") && name != current.lastPathComponent {
            try? FileManager.default.removeItem(at: directory.appendingPathComponent(name))
        }
    }
}

/// A blocking download with progress, run off the main thread.
final class FactoryDownload: NSObject, URLSessionDownloadDelegate {
    private let destination: URL
    private let report: (Int64, Int64) -> Void
    private let finished = DispatchSemaphore(value: 0)
    private var failure: Error?
    private var task: URLSessionDownloadTask?

    init(destination: URL, report: @escaping (Int64, Int64) -> Void) {
        self.destination = destination
        self.report = report
    }

    func run(_ url: URL) throws {
        let session = URLSession(configuration: .default, delegate: self, delegateQueue: nil)
        let task = session.downloadTask(with: url)
        self.task = task
        task.resume()
        finished.wait()
        session.finishTasksAndInvalidate()
        if let failure { throw failure }
    }

    func cancel() {
        task?.cancel()
    }

    func urlSession(
        _ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64
    ) {
        report(totalBytesWritten, totalBytesExpectedToWrite)
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        let status = (downloadTask.response as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else {
            if status == 404 {
                failure = FactoryImage.Failure.notPublished
            } else {
                failure = BTWError("The download failed (HTTP \(status)).")
            }
            return
        }
        do {
            try? FileManager.default.removeItem(at: destination)
            try FileManager.default.moveItem(at: location, to: destination)
        } catch {
            failure = error
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let error, failure == nil { failure = error }
        finished.signal()
    }
}

/// Carries a background result back to the main thread.
final class ResultBox<T> {
    var value: Result<T, Error>?
}

/// A small modal window with a progress bar and Cancel, shown while work runs
/// on a background queue.
final class ProgressWindow: NSObject {
    var onCancel: (() -> Void)?
    private let window: NSWindow
    private let label = NSTextField(labelWithString: "")
    private let bar = NSProgressIndicator()
    private var cancelled = false

    init(title: String) {
        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 440, height: 120),
            styleMask: [.titled], backing: .buffered, defer: false)
        super.init()
        window.title = title
        window.isReleasedWhenClosed = false

        bar.style = .bar
        bar.minValue = 0
        bar.maxValue = 1
        bar.isIndeterminate = true

        let cancel = NSButton(title: "Cancel", target: self, action: #selector(cancelPressed))
        cancel.keyEquivalent = "\u{1b}"

        let stack = NSStackView(views: [label, bar, cancel])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 12
        stack.edgeInsets = NSEdgeInsets(top: 20, left: 20, bottom: 20, right: 20)
        stack.translatesAutoresizingMaskIntoConstraints = false

        let content = NSView()
        content.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            stack.topAnchor.constraint(equalTo: content.topAnchor),
            stack.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            bar.widthAnchor.constraint(equalToConstant: 400),
        ])
        window.contentView = content
    }

    func update(_ text: String, fraction: Double? = nil) {
        label.stringValue = text
        if let fraction {
            bar.isIndeterminate = false
            bar.doubleValue = fraction
        } else {
            bar.isIndeterminate = true
            bar.startAnimation(nil)
        }
    }

    /// Shows the window modally while `work` runs on a background queue, and
    /// returns its result. Throws CancellationError if Cancel was pressed.
    func run<T>(_ work: @escaping () throws -> T) throws -> T {
        let result = ResultBox<T>()
        DispatchQueue.global(qos: .userInitiated).async {
            let outcome = Result { try work() }
            DispatchQueue.main.async {
                result.value = outcome
                NSApplication.shared.stopModal()
            }
        }
        window.center()
        NSApplication.shared.activate(ignoringOtherApps: true)
        NSApplication.shared.runModal(for: window)
        window.orderOut(nil)
        if cancelled { throw CancellationError() }
        guard let outcome = result.value else { throw BTWError("Setup was interrupted.") }
        return try outcome.get()
    }

    func close() {
        window.close()
    }

    @objc private func cancelPressed() {
        cancelled = true
        onCancel?()
    }
}
