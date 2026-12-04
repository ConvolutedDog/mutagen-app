import CryptoKit
import Foundation

/// A dotted numeric application version, comparable across tags and plists.
public struct AppVersion: Comparable, Equatable, Sendable, CustomStringConvertible {
  public let components: [Int]

  public init?(_ raw: String) {
    var value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    if value.lowercased().hasPrefix("v") {
      value.removeFirst()
    }
    guard !value.isEmpty else { return nil }
    let parts = value.split(separator: ".", omittingEmptySubsequences: false)
    guard (1...4).contains(parts.count) else { return nil }
    var numbers: [Int] = []
    for part in parts {
      guard let number = Int(part), number >= 0 else { return nil }
      numbers.append(number)
    }
    while numbers.count < 3 {
      numbers.append(0)
    }
    self.components = numbers
  }

  public static func < (lhs: AppVersion, rhs: AppVersion) -> Bool {
    let count = max(lhs.components.count, rhs.components.count)
    for index in 0..<count {
      let left = index < lhs.components.count ? lhs.components[index] : 0
      let right = index < rhs.components.count ? rhs.components[index] : 0
      if left != right {
        return left < right
      }
    }
    return false
  }

  public var description: String {
    components.map(String.init).joined(separator: ".")
  }
}

/// GitHub repository that publishes the signed release archive.
public struct GitHubUpdateRepository: Equatable, Sendable {
  public var owner: String
  public var name: String

  public init(owner: String, name: String) {
    self.owner = owner
    self.name = name
  }

  public var latestReleaseURL: URL {
    URL(string: "https://api.github.com/repos/\(owner)/\(name)/releases/latest")!
  }

  public var releasesPageURL: URL {
    URL(string: "https://github.com/\(owner)/\(name)/releases")!
  }

  public static let mutagenApp = GitHubUpdateRepository(
    owner: "ConvolutedDog", name: "mutagen-app")
}

/// A release returned by the GitHub Releases API.
public struct UpdateRelease: Equatable, Sendable {
  public var version: AppVersion
  public var tagName: String
  public var title: String
  public var notes: String
  public var pageURL: URL
  public var zipURL: URL
  public var zipName: String
  public var checksumURL: URL
  public var checksumName: String

  public init(
    version: AppVersion,
    tagName: String,
    title: String,
    notes: String,
    pageURL: URL,
    zipURL: URL,
    zipName: String,
    checksumURL: URL,
    checksumName: String
  ) {
    self.version = version
    self.tagName = tagName
    self.title = title
    self.notes = notes
    self.pageURL = pageURL
    self.zipURL = zipURL
    self.zipName = zipName
    self.checksumURL = checksumURL
    self.checksumName = checksumName
  }
}

/// Errors surfaced by the update checker and installer.
public enum UpdateError: LocalizedError, Equatable {
  case invalidTag(String)
  case missingAsset(String)
  case invalidResponse
  case http(Int)
  case rateLimited
  case noReleases
  case invalidChecksum
  case checksumMismatch
  case unzipFailed
  case missingApp
  case notBundled
  case notWritable(String)
  case versionMismatch(expected: String, actual: String)
  case bundleMismatch(expected: String, actual: String)
  case signatureFailed
  case installFailed

  public var errorDescription: String? {
    switch self {
    case .invalidTag(let tag):
      return "The release tag “\(tag)” is not a valid version."
    case .missingAsset(let kind):
      return "The release does not contain a \(kind) asset."
    case .invalidResponse:
      return "GitHub returned an unexpected response."
    case .http(let status):
      return "GitHub returned HTTP \(status). Try again later."
    case .rateLimited:
      return "GitHub's API rate limit has been reached. Try again later."
    case .noReleases:
      return
        "Could not load the latest GitHub release. The repository must be public, and it needs a published release that includes MutagenApp-<version>.zip plus a matching .sha256 checksum."
    case .invalidChecksum:
      return "The release checksum could not be parsed."
    case .checksumMismatch:
      return "The downloaded update failed its SHA-256 verification."
    case .unzipFailed:
      return "The downloaded update could not be unpacked."
    case .missingApp:
      return "The downloaded archive does not contain Mutagen.app."
    case .notBundled:
      return "Updates can only be installed while running from the .app bundle."
    case .notWritable(let path):
      return
        "Mutagen cannot update itself in \(path). Move it to a writable folder such as ~/Applications."
    case .versionMismatch(let expected, let actual):
      return "The downloaded app is version \(actual), expected \(expected)."
    case .bundleMismatch(let expected, let actual):
      return "The downloaded app has bundle identifier \(actual), expected \(expected)."
    case .signatureFailed:
      return
        "The downloaded app failed code-signature verification. GitHub ad-hoc builds can only update an ad-hoc install; a Developer ID build cannot be replaced by an ad-hoc zip."
    case .installFailed:
      return "The update could not be installed."
    }
  }
}

extension UpdateSupport {
  /// Whether a candidate app's code signature is acceptable for in-app update.
  ///
  /// Early GitHub Releases are often ad-hoc signed and fail `codesign --strict`.
  /// Those builds may still update an equally ad-hoc installation; they must not
  /// replace a Developer ID / notarized install.
  public static func acceptsCodeSignature(
    candidatePassesStrict: Bool,
    currentPassesStrict: Bool
  ) -> Bool {
    if candidatePassesStrict { return true }
    return !currentPassesStrict
  }

  /// Shell script that replaces the running app after it exits.
  ///
  /// Always reopens something on failure/timeout so a cancelled or stuck quit
  /// does not leave the user without a launchable bundle.
  public static var installScriptSource: String {
    """
    #!/bin/sh
    pid="$1"
    target="$2"
    source="$3"
    work="$4"
    backup="$work/backup.app"
    i=0
    while kill -0 "$pid" 2>/dev/null; do
      i=$((i + 1))
      if [ "$i" -gt 300 ]; then
        /usr/bin/open "$target" 2>/dev/null || /usr/bin/open "$source" 2>/dev/null || true
        exit 1
      fi
      /bin/sleep 0.2
    done
    if ! /bin/mv "$target" "$backup"; then
      /usr/bin/open "$target" 2>/dev/null || true
      exit 1
    fi
    if /usr/bin/ditto "$source" "$target"; then
      /usr/bin/xattr -dr com.apple.quarantine "$target" 2>/dev/null || true
      /usr/bin/open "$target"
      /bin/rm -rf "$backup" "$work"
    else
      /bin/rm -rf "$target"
      if /bin/mv "$backup" "$target"; then
        /usr/bin/open "$target"
      else
        /usr/bin/open "$backup" 2>/dev/null || /usr/bin/open "$source" 2>/dev/null || true
      fi
      exit 1
    fi
    """
  }
}

/// Helpers shared by the updater and the test suite.
public enum UpdateSupport {
  public static func decodeRelease(from data: Data) throws -> UpdateRelease {
    let payload = try JSONDecoder().decode(GitHubRelease.self, from: data)
    guard let version = AppVersion(payload.tagName) else {
      throw UpdateError.invalidTag(payload.tagName)
    }
    let rawVersion =
      payload.tagName.lowercased().hasPrefix("v")
      ? String(payload.tagName.dropFirst()) : payload.tagName
    let expectedZip = "MutagenApp-\(rawVersion).zip"
    guard
      let zip =
        payload.assets.first(where: { $0.name == expectedZip })
        ?? payload.assets.first(where: { $0.name.lowercased().hasSuffix(".zip") })
    else {
      throw UpdateError.missingAsset("zip")
    }
    let expectedChecksum = zip.name + ".sha256"
    guard
      let checksum =
        payload.assets.first(where: { $0.name == expectedChecksum })
        ?? payload.assets.first(where: { $0.name.lowercased().hasSuffix(".sha256") })
    else {
      throw UpdateError.missingAsset("sha256")
    }
    let title = payload.name.flatMap { $0.isEmpty ? nil : $0 } ?? payload.tagName
    return UpdateRelease(
      version: version,
      tagName: payload.tagName,
      title: title,
      notes: payload.body ?? "",
      pageURL: payload.htmlURL,
      zipURL: zip.browserDownloadURL,
      zipName: zip.name,
      checksumURL: checksum.browserDownloadURL,
      checksumName: checksum.name
    )
  }

  public static func sha256Hex(_ data: Data) -> String {
    SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
  }

  public static func checksumToken(_ raw: String) -> String? {
    guard
      let token = raw.split(whereSeparator: { $0.isWhitespace }).first.map(String.init)?
        .lowercased(),
      token.count == 64,
      token.allSatisfy({ $0.isHexDigit })
    else {
      return nil
    }
    return token
  }

  private struct GitHubRelease: Decodable {
    var tagName: String
    var name: String?
    var body: String?
    var htmlURL: URL
    var assets: [GitHubAsset]

    enum CodingKeys: String, CodingKey {
      case tagName = "tag_name"
      case name
      case body
      case htmlURL = "html_url"
      case assets
    }
  }

  private struct GitHubAsset: Decodable {
    var name: String
    var browserDownloadURL: URL

    enum CodingKeys: String, CodingKey {
      case name
      case browserDownloadURL = "browser_download_url"
    }
  }
}
