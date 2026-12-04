import AppKit
import Combine
import Foundation
import MutagenCore

/// The visible state of the software-update flow.
public enum UpdateState: Equatable {
  case idle
  case checking
  case upToDate(current: String)
  case available(UpdateRelease)
  case downloading(progress: Double?)
  case installing
  case failed(String)
}

/// Checks GitHub Releases and installs a newer app bundle.
@MainActor
public final class UpdateController: ObservableObject {
  @Published public private(set) var state: UpdateState = .idle
  @Published public var isPresented = false

  public let repository: GitHubUpdateRepository
  public let currentVersionString: String
  public let currentVersion: AppVersion

  private let defaults: UserDefaults
  private let lastCheckKey = "mutagen.update.lastCheck"
  private let automaticCheckInterval: TimeInterval = 6 * 60 * 60
  private var activeTask: Task<Void, Never>?
  /// Development-only token for testing a private repository. Never embed a
  /// token in a distributed build; end users require a public release feed.
  private let developmentToken =
    ProcessInfo.processInfo.environment["MUTAGEN_UPDATE_TOKEN"].flatMap {
      $0.isEmpty ? nil : $0
    }

  public init(
    repository: GitHubUpdateRepository = .mutagenApp,
    currentVersion: String? = nil,
    initialState: UpdateState = .idle,
    defaults: UserDefaults = .standard
  ) {
    self.repository = repository
    self.defaults = defaults
    let version = currentVersion ?? AppBuildInfo.version
    self.currentVersionString = version
    self.currentVersion = AppVersion(version) ?? AppVersion("0.0.0")!
    self.state = initialState
  }

  public var isBusy: Bool {
    switch state {
    case .checking, .downloading, .installing: return true
    default: return false
    }
  }

  /// Downloads and installations must not be dismissed while in progress.
  public var blocksDismissal: Bool {
    switch state {
    case .downloading, .installing: return true
    default: return false
    }
  }

  /// Checks GitHub Releases. Silent checks are rate-limited and never surface
  /// errors to the user.
  public func checkForUpdates(interactive: Bool = true) {
    if interactive {
      if case .available = state {
        isPresented = true
        return
      }
    }
    guard !isBusy else {
      if interactive { isPresented = true }
      return
    }
    if !interactive, recentlyChecked() {
      return
    }
    if interactive {
      isPresented = true
    }
    state = .checking
    activeTask?.cancel()
    activeTask = Task { [weak self] in
      guard let self else { return }
      do {
        var request = URLRequest(url: self.repository.latestReleaseURL)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue(
          "MutagenApp/\(self.currentVersionString)", forHTTPHeaderField: "User-Agent")
        if let token = self.developmentToken {
          request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        let (data, response) = try await URLSession.shared.data(for: request)
        try Task.checkCancellation()
        try self.validate(response)
        let release = try UpdateSupport.decodeRelease(from: data)
        self.defaults.set(Date(), forKey: self.lastCheckKey)
        if release.version > self.currentVersion {
          self.state = .available(release)
        } else if interactive {
          self.state = .upToDate(current: self.currentVersionString)
        } else {
          self.state = .idle
        }
      } catch {
        guard !Task.isCancelled else { return }
        if interactive {
          self.state = .failed(self.message(for: error))
        } else {
          self.state = .idle
        }
      }
    }
  }

  /// Downloads and installs the release currently in `.available`.
  public func installAvailableUpdate() {
    guard case .available(let release) = state else { return }
    guard Bundle.main.bundleURL.pathExtension == "app" else {
      state = .failed(UpdateError.notBundled.localizedDescription)
      isPresented = true
      return
    }
    let target = Bundle.main.bundleURL
    let parent = target.deletingLastPathComponent()
    guard FileManager.default.isWritableFile(atPath: parent.path) else {
      state = .failed(UpdateError.notWritable(parent.path).localizedDescription)
      isPresented = true
      return
    }
    let work = FileManager.default.temporaryDirectory
      .appendingPathComponent("MutagenUpdate-\(UUID().uuidString)", isDirectory: true)
    state = .downloading(progress: 0)
    activeTask?.cancel()
    activeTask = Task { [weak self] in
      guard let self else { return }
      do {
        try FileManager.default.createDirectory(
          at: work, withIntermediateDirectories: true)
        let zip = work.appendingPathComponent(release.zipName)
        try await self.download(release.zipURL, to: zip)
        try Task.checkCancellation()

        var checksumRequest = URLRequest(url: release.checksumURL)
        if let token = self.developmentToken {
          checksumRequest.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        let (checksumData, checksumResponse) = try await URLSession.shared.data(
          for: checksumRequest)
        try self.validate(checksumResponse)
        guard
          let expected = UpdateSupport.checksumToken(
            String(decoding: checksumData, as: UTF8.self))
        else {
          throw UpdateError.invalidChecksum
        }
        let actual = UpdateSupport.sha256Hex(try Data(contentsOf: zip))
        guard actual.caseInsensitiveCompare(expected) == .orderedSame else {
          throw UpdateError.checksumMismatch
        }

        let unpacked = work.appendingPathComponent("unpacked", isDirectory: true)
        try FileManager.default.createDirectory(
          at: unpacked, withIntermediateDirectories: true)
        try self.unzip(zip, to: unpacked)
        let newApp = try self.appBundle(in: unpacked)
        try self.validate(
          newApp,
          expectedVersion: release.version,
          expectedBundleIdentifier: self.expectedBundleIdentifier)

        let script = try self.makeInstallScript(in: work)
        try self.spawnInstaller(
          script: script, target: target, source: newApp, work: work)
        state = .installing
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
          NSApp.terminate(nil)
        }
      } catch {
        try? FileManager.default.removeItem(at: work)
        guard !Task.isCancelled else { return }
        self.state = .failed(self.message(for: error))
        self.isPresented = true
      }
    }
  }

  public func openReleasePage() {
    NSWorkspace.shared.open(repository.releasesPageURL)
  }

  public func cancelDownload() {
    guard case .downloading = state else { return }
    activeTask?.cancel()
    state = .idle
  }

  public func dismissBanner() {
    if case .available = state {
      state = .idle
    }
  }

  // MARK: Checking

  private func recentlyChecked() -> Bool {
    guard let last = defaults.object(forKey: lastCheckKey) as? Date else { return false }
    return Date().timeIntervalSince(last) < automaticCheckInterval
  }

  private func validate(_ response: URLResponse) throws {
    guard let http = response as? HTTPURLResponse else {
      throw UpdateError.invalidResponse
    }
    switch http.statusCode {
    case 200:
      return
    case 404:
      throw UpdateError.noReleases
    case 403, 429:
      throw UpdateError.rateLimited
    default:
      throw UpdateError.http(http.statusCode)
    }
  }

  private func message(for error: Error) -> String {
    if let updateError = error as? UpdateError {
      return updateError.localizedDescription
    }
    return error.localizedDescription
  }

  // MARK: Downloading

  private func download(_ url: URL, to destination: URL) async throws {
    let delegate = DownloadProgressDelegate { [weak self] fraction in
      Task { @MainActor [weak self] in
        guard let self else { return }
        if case .downloading = self.state {
          self.state = .downloading(progress: fraction)
        }
      }
    }
    var request = URLRequest(url: url)
    if let token = developmentToken {
      request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
    }
    let (temporary, response) = try await URLSession.shared.download(
      for: request, delegate: delegate)
    try validate(response)
    if FileManager.default.fileExists(atPath: destination.path) {
      try FileManager.default.removeItem(at: destination)
    }
    try FileManager.default.moveItem(at: temporary, to: destination)
  }

  // MARK: Installation

  private var expectedBundleIdentifier: String {
    let current = Bundle.main.bundleIdentifier ?? "io.mutagen.macapp"
    if current.hasSuffix(".debug") {
      return String(current.dropLast(".debug".count))
    }
    return current
  }

  private func unzip(_ zip: URL, to destination: URL) throws {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
    process.arguments = ["-x", "-k", zip.path, destination.path]
    process.standardOutput = FileHandle.nullDevice
    process.standardError = FileHandle.nullDevice
    try process.run()
    process.waitUntilExit()
    guard process.terminationStatus == 0 else {
      throw UpdateError.unzipFailed
    }
  }

  private func appBundle(in directory: URL) throws -> URL {
    let entries = try FileManager.default.contentsOfDirectory(
      at: directory, includingPropertiesForKeys: nil)
    guard let app = entries.first(where: { $0.pathExtension == "app" }) else {
      throw UpdateError.missingApp
    }
    return app
  }

  private func validate(
    _ app: URL,
    expectedVersion: AppVersion,
    expectedBundleIdentifier: String
  ) throws {
    let infoURL = app.appendingPathComponent("Contents/Info.plist")
    guard let info = NSDictionary(contentsOf: infoURL) as? [String: Any] else {
      throw UpdateError.missingApp
    }
    let versionString = info["CFBundleShortVersionString"] as? String ?? ""
    guard let version = AppVersion(versionString), version == expectedVersion else {
      throw UpdateError.versionMismatch(
        expected: expectedVersion.description, actual: versionString)
    }
    let bundleIdentifier = info["CFBundleIdentifier"] as? String ?? ""
    guard bundleIdentifier == expectedBundleIdentifier else {
      throw UpdateError.bundleMismatch(
        expected: expectedBundleIdentifier, actual: bundleIdentifier)
    }
    let candidateStrict = Self.passesStrictCodeSign(app)
    let currentStrict = Self.passesStrictCodeSign(Bundle.main.bundleURL)
    guard
      UpdateSupport.acceptsCodeSignature(
        candidatePassesStrict: candidateStrict,
        currentPassesStrict: currentStrict)
    else {
      throw UpdateError.signatureFailed
    }
  }

  private static func passesStrictCodeSign(_ app: URL) -> Bool {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/codesign")
    process.arguments = ["--verify", "--deep", "--strict", app.path]
    process.standardOutput = FileHandle.nullDevice
    process.standardError = FileHandle.nullDevice
    do {
      try process.run()
      process.waitUntilExit()
      return process.terminationStatus == 0
    } catch {
      return false
    }
  }

  private func makeInstallScript(in work: URL) throws -> URL {
    let script = work.appendingPathComponent("install.sh")
    let contents = """
      #!/bin/sh
      pid="$1"
      target="$2"
      source="$3"
      work="$4"
      backup="$work/backup.app"
      i=0
      while kill -0 "$pid" 2>/dev/null; do
        i=$((i + 1))
        [ "$i" -gt 300 ] && exit 1
        /bin/sleep 0.2
      done
      if ! /bin/mv "$target" "$backup"; then
        /usr/bin/open "$target"
        exit 1
      fi
      if /usr/bin/ditto "$source" "$target"; then
        /usr/bin/xattr -dr com.apple.quarantine "$target" 2>/dev/null || true
        /usr/bin/open "$target"
        /bin/rm -rf "$backup" "$work"
      else
        /bin/rm -rf "$target"
        /bin/mv "$backup" "$target"
        /usr/bin/open "$target"
        exit 1
      fi
      """
    try contents.write(to: script, atomically: true, encoding: .utf8)
    try FileManager.default.setAttributes(
      [.posixPermissions: 0o755], ofItemAtPath: script.path)
    return script
  }

  private func spawnInstaller(script: URL, target: URL, source: URL, work: URL) throws {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/bin/sh")
    process.arguments = [
      script.path,
      String(ProcessInfo.processInfo.processIdentifier),
      target.path,
      source.path,
      work.path,
    ]
    process.standardOutput = FileHandle.nullDevice
    process.standardError = FileHandle.nullDevice
    do {
      try process.run()
    } catch {
      throw UpdateError.installFailed
    }
  }
}

private final class DownloadProgressDelegate: NSObject, URLSessionDownloadDelegate,
  @unchecked Sendable
{
  private let onProgress: @Sendable (Double) -> Void

  init(onProgress: @escaping @Sendable (Double) -> Void) {
    self.onProgress = onProgress
  }

  func urlSession(
    _ session: URLSession,
    downloadTask: URLSessionDownloadTask,
    didWriteData bytesWritten: Int64,
    totalBytesWritten: Int64,
    totalBytesExpectedToWrite: Int64
  ) {
    guard totalBytesExpectedToWrite > 0 else { return }
    let fraction = Double(totalBytesWritten) / Double(totalBytesExpectedToWrite)
    onProgress(min(max(fraction, 0), 1))
  }

  func urlSession(
    _ session: URLSession,
    downloadTask: URLSessionDownloadTask,
    didFinishDownloadingTo location: URL
  ) {}
}
