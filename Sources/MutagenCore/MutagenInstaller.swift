import CryptoKit
import Foundation

/// How the user wants to obtain the Mutagen CLI.
public enum MutagenInstallMethod: String, Sendable, CaseIterable {
  /// Download the official Darwin archive from GitHub Releases.
  case github
  /// Run `brew install mutagen-io/mutagen/mutagen`.
  case homebrew
}

/// Errors raised while installing the Mutagen CLI for the app.
public enum MutagenInstallError: LocalizedError, Equatable {
  case unsupportedArchitecture
  case brewNotFound
  case missingAsset(String)
  case checksumMismatch
  case extractFailed(String)
  case binaryMissing
  case network(String)

  public var errorDescription: String? {
    switch self {
    case .unsupportedArchitecture:
      return "This Mac’s CPU architecture is not supported by the automatic Mutagen installer."
    case .brewNotFound:
      return
        "Homebrew was not found. Install Homebrew first, or use “Download from GitHub” / install Mutagen yourself."
    case .missingAsset(let name):
      return "The Mutagen release is missing the expected asset “\(name)”."
    case .checksumMismatch:
      return "The downloaded Mutagen archive failed its SHA-256 check."
    case .extractFailed(let detail):
      return "Could not unpack the Mutagen archive: \(detail)"
    case .binaryMissing:
      return "The Mutagen archive did not contain a usable `mutagen` binary."
    case .network(let detail):
      return detail
    }
  }
}

/// Installs a Mutagen CLI the app can drive when the user does not have one yet.
public enum MutagenInstaller {

  public static let brewInstallCommand = "brew install mutagen-io/mutagen/mutagen"
  public static let installGuideURL = URL(
    string: "https://mutagen.io/documentation/introduction/installation/")!

  /// Directory that holds a CLI installed by this app (GitHub method).
  public static func managedInstallDirectory(
    fileManager: FileManager = .default
  ) -> URL {
    let base =
      fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
      ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent(
        "Library/Application Support")
    return
      base
      .appendingPathComponent("MutagenApp", isDirectory: true)
      .appendingPathComponent("cli", isDirectory: true)
  }

  /// Path of a GitHub-installed `mutagen` binary.
  public static func managedBinaryPath(fileManager: FileManager = .default) -> String {
    managedInstallDirectory(fileManager: fileManager)
      .appendingPathComponent("mutagen").path
  }

  /// Asset file name for a Darwin Mutagen release archive.
  public static func darwinArchiveName(tagName: String, architecture: String) -> String? {
    let version =
      tagName.lowercased().hasPrefix("v")
      ? String(tagName.dropFirst()) : tagName
    let arch: String
    switch architecture {
    case "arm64": arch = "arm64"
    case "x86_64": arch = "amd64"
    default: return nil
    }
    return "mutagen_darwin_\(arch)_v\(version).tar.gz"
  }

  /// Current process architecture (`arm64` / `x86_64`).
  public static var hostArchitecture: String {
    #if arch(arm64)
      return "arm64"
    #else
      return "x86_64"
    #endif
  }

  /// Installs Mutagen using the chosen method.
  public static func install(
    method: MutagenInstallMethod,
    session: URLSession = .shared,
    fileManager: FileManager = .default
  ) async throws {
    switch method {
    case .github:
      try await installFromGitHub(session: session, fileManager: fileManager)
    case .homebrew:
      try await installFromHomebrew()
    }
  }

  // MARK: GitHub

  public static func installFromGitHub(
    session: URLSession = .shared,
    fileManager: FileManager = .default
  ) async throws {
    guard hostArchitecture == "arm64" || hostArchitecture == "x86_64" else {
      throw MutagenInstallError.unsupportedArchitecture
    }

    let releaseURL = URL(string: "https://api.github.com/repos/mutagen-io/mutagen/releases/latest")!
    var request = URLRequest(url: releaseURL)
    request.setValue("MutagenApp", forHTTPHeaderField: "User-Agent")
    request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")

    let data: Data
    let response: URLResponse
    do {
      (data, response) = try await session.data(for: request)
    } catch {
      throw MutagenInstallError.network(error.localizedDescription)
    }
    try validateHTTP(response)

    let payload: GitHubCLIRelease
    do {
      payload = try JSONDecoder().decode(GitHubCLIRelease.self, from: data)
    } catch {
      throw MutagenInstallError.network("Could not decode the Mutagen release feed.")
    }

    guard
      let expectedArchive = darwinArchiveName(
        tagName: payload.tagName, architecture: hostArchitecture)
    else {
      throw MutagenInstallError.unsupportedArchitecture
    }
    guard let asset = payload.assets.first(where: { $0.name == expectedArchive }) else {
      throw MutagenInstallError.missingAsset(expectedArchive)
    }

    let work = fileManager.temporaryDirectory
      .appendingPathComponent("MutagenCLIInstall-\(UUID().uuidString)", isDirectory: true)
    try fileManager.createDirectory(at: work, withIntermediateDirectories: true)
    defer { try? fileManager.removeItem(at: work) }

    let archiveURL = work.appendingPathComponent(expectedArchive)
    do {
      let (downloaded, downloadResponse) = try await session.download(
        from: asset.browserDownloadURL)
      try validateHTTP(downloadResponse)
      if fileManager.fileExists(atPath: archiveURL.path) {
        try fileManager.removeItem(at: archiveURL)
      }
      try fileManager.moveItem(at: downloaded, to: archiveURL)
    } catch let error as MutagenInstallError {
      throw error
    } catch {
      throw MutagenInstallError.network(error.localizedDescription)
    }

    if let sumsAsset = payload.assets.first(where: { $0.name == "SHA256SUMS" }) {
      do {
        let (sumsData, sumsResponse) = try await session.data(from: sumsAsset.browserDownloadURL)
        try validateHTTP(sumsResponse)
        if let expected = checksum(
          for: expectedArchive, in: String(decoding: sumsData, as: UTF8.self))
        {
          let actual = sha256Hex(try Data(contentsOf: archiveURL))
          guard actual.caseInsensitiveCompare(expected) == .orderedSame else {
            throw MutagenInstallError.checksumMismatch
          }
        }
      } catch let error as MutagenInstallError {
        throw error
      } catch {
        // Missing or unreadable checksums are non-fatal for the install path.
      }
    }

    let extractDir = work.appendingPathComponent("extracted", isDirectory: true)
    try fileManager.createDirectory(at: extractDir, withIntermediateDirectories: true)
    do {
      _ = try ShellCommand.run(
        "/usr/bin/tar",
        arguments: ["-xzf", archiveURL.path, "-C", extractDir.path],
        timeout: 120)
    } catch {
      throw MutagenInstallError.extractFailed(error.localizedDescription)
    }

    let binary = extractDir.appendingPathComponent("mutagen")
    guard fileManager.isReadableFile(atPath: binary.path) else {
      throw MutagenInstallError.binaryMissing
    }

    let destination = managedInstallDirectory(fileManager: fileManager)
    try fileManager.createDirectory(at: destination, withIntermediateDirectories: true)
    let installedBinary = destination.appendingPathComponent("mutagen")
    if fileManager.fileExists(atPath: installedBinary.path) {
      try fileManager.removeItem(at: installedBinary)
    }
    try fileManager.copyItem(at: binary, to: installedBinary)
    try fileManager.setAttributes(
      [.posixPermissions: 0o755], ofItemAtPath: installedBinary.path)

    let agents = extractDir.appendingPathComponent("mutagen-agents.tar.gz")
    if fileManager.isReadableFile(atPath: agents.path) {
      let installedAgents = destination.appendingPathComponent("mutagen-agents.tar.gz")
      if fileManager.fileExists(atPath: installedAgents.path) {
        try fileManager.removeItem(at: installedAgents)
      }
      try fileManager.copyItem(at: agents, to: installedAgents)
    }

    _ = try? ShellCommand.run(
      "/usr/bin/xattr",
      arguments: ["-dr", "com.apple.quarantine", destination.path],
      timeout: 15)

    _ = try? ShellCommand.run(
      installedBinary.path,
      arguments: ["daemon", "start"],
      timeout: 30)
  }

  // MARK: Homebrew

  public static func installFromHomebrew() async throws {
    guard
      let brew = ShellCommand.locate(
        "brew",
        extraPaths: ["/opt/homebrew/bin/brew", "/usr/local/bin/brew"])
    else {
      throw MutagenInstallError.brewNotFound
    }
    do {
      _ = try ShellCommand.run(
        brew,
        arguments: ["install", "mutagen-io/mutagen/mutagen"],
        timeout: 600)
    } catch let error as ShellError {
      throw MutagenInstallError.network(error.localizedDescription)
    }
  }

  // MARK: Helpers

  public static func checksum(for archiveName: String, in sumsFile: String) -> String? {
    for line in sumsFile.split(whereSeparator: \.isNewline) {
      let parts = line.split(whereSeparator: { $0.isWhitespace })
      guard parts.count >= 2 else { continue }
      let digest = String(parts[0]).lowercased()
      let name = String(parts[1]).trimmingCharacters(in: CharacterSet(charactersIn: "*"))
      guard name == archiveName, digest.count == 64, digest.allSatisfy(\.isHexDigit) else {
        continue
      }
      return digest
    }
    return nil
  }

  public static func sha256Hex(_ data: Data) -> String {
    SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
  }

  private static func validateHTTP(_ response: URLResponse) throws {
    guard let http = response as? HTTPURLResponse else { return }
    guard (200..<300).contains(http.statusCode) else {
      if http.statusCode == 403 || http.statusCode == 429 {
        throw MutagenInstallError.network(
          "GitHub rate-limited the download. Try again in a minute, or install with Homebrew.")
      }
      throw MutagenInstallError.network("GitHub returned HTTP \(http.statusCode).")
    }
  }
}

// MARK: - GitHub payload

private struct GitHubCLIRelease: Decodable {
  var tagName: String
  var assets: [GitHubCLIAsset]

  enum CodingKeys: String, CodingKey {
    case tagName = "tag_name"
    case assets
  }
}

private struct GitHubCLIAsset: Decodable {
  var name: String
  var browserDownloadURL: URL

  enum CodingKeys: String, CodingKey {
    case name
    case browserDownloadURL = "browser_download_url"
  }
}
