import Foundation

/// Per-endpoint CLI overrides for `mutagen sync create`.
public struct SyncSideOptions: Codable, Sendable, Hashable {
  public var probeMode: String = ""
  public var scanMode: String = ""
  public var stageMode: String = ""
  public var watchMode: String = ""
  public var watchPollingInterval: String = ""
  public var defaultFileMode: String = ""
  public var defaultDirectoryMode: String = ""
  public var defaultOwner: String = ""
  public var defaultGroup: String = ""
  public var compression: String = ""

  public init() {}

  public init(configuration: SyncEndpointConfiguration?) {
    guard let configuration else { return }
    self.probeMode = configuration.probeMode ?? ""
    self.scanMode = configuration.scanMode ?? ""
    self.stageMode = configuration.stageMode ?? ""
    self.watchMode = configuration.watchMode ?? ""
    self.watchPollingInterval = configuration.watchPollingInterval.map(String.init) ?? ""
    self.defaultFileMode = configuration.defaultFileMode ?? ""
    self.defaultDirectoryMode = configuration.defaultDirectoryMode ?? ""
    self.defaultOwner = configuration.defaultOwner ?? ""
    self.defaultGroup = configuration.defaultGroup ?? ""
    self.compression = configuration.compression ?? ""
  }

  public var isEmpty: Bool {
    probeMode.isEmpty && scanMode.isEmpty && stageMode.isEmpty && watchMode.isEmpty
      && watchPollingInterval.isEmpty && defaultFileMode.isEmpty
      && defaultDirectoryMode.isEmpty && defaultOwner.isEmpty && defaultGroup.isEmpty
      && compression.isEmpty
  }
}

/// Every non-default option accepted by `mutagen sync create`.
///
/// The new-session sheet, the session editor, the archive and the CLI command
/// preview all use this one representation, so the GUI and the printed command
/// cannot drift apart.
public struct SyncAdvancedOptions: Codable, Sendable, Hashable {
  public var paused: Bool = false
  public var noGlobalConfiguration: Bool = false
  public var configurationFiles: String = ""
  public var labels: [String: String] = [:]
  public var hash: String = ""
  public var maxEntryCount: String = ""
  public var maxStagingFileSize: String = ""
  public var probeMode: String = ""
  public var scanMode: String = ""
  public var stageMode: String = ""
  public var symlinkMode: String = ""
  public var watchMode: String = ""
  public var watchPollingInterval: String = ""
  public var ignoreSyntax: String = ""
  public var permissionsMode: String = ""
  public var defaultFileMode: String = ""
  public var defaultDirectoryMode: String = ""
  public var defaultOwner: String = ""
  public var defaultGroup: String = ""
  public var compression: String = ""
  public var alpha = SyncSideOptions()
  public var beta = SyncSideOptions()

  public init() {}

  /// The raw CLI arguments, in a stable order.
  public var commandArguments: [String] {
    var arguments: [String] = []
    if paused { arguments.append("--paused") }
    if noGlobalConfiguration { arguments.append("--no-global-configuration") }
    for file in configurationFiles.split(separator: ",") {
      let trimmed = file.trimmingCharacters(in: .whitespaces)
      if !trimmed.isEmpty { arguments.append("--configuration-file=\(trimmed)") }
    }
    for (key, value) in labels.sorted(by: { $0.key < $1.key }) where !key.isEmpty {
      arguments.append("-l")
      arguments.append("\(key)=\(value)")
    }

    func add(_ flag: String, _ value: String) {
      guard !value.isEmpty else { return }
      arguments.append("--\(flag)=\(value)")
    }
    add("hash", hash)
    add("max-entry-count", maxEntryCount)
    add("max-staging-file-size", maxStagingFileSize)
    add("probe-mode", probeMode)
    add("scan-mode", scanMode)
    add("stage-mode", stageMode)
    add("symlink-mode", symlinkMode)
    add("watch-mode", watchMode)
    add("watch-polling-interval", watchPollingInterval)
    add("ignore-syntax", ignoreSyntax)
    add("permissions-mode", permissionsMode)
    add("default-file-mode", defaultFileMode)
    add("default-directory-mode", defaultDirectoryMode)
    add("default-owner", defaultOwner)
    add("default-group", defaultGroup)
    add("compression", compression)

    func addSide(_ side: SyncSideOptions, suffix: String) {
      add("probe-mode-\(suffix)", side.probeMode)
      add("scan-mode-\(suffix)", side.scanMode)
      add("stage-mode-\(suffix)", side.stageMode)
      add("watch-mode-\(suffix)", side.watchMode)
      add("watch-polling-interval-\(suffix)", side.watchPollingInterval)
      add("default-file-mode-\(suffix)", side.defaultFileMode)
      add("default-directory-mode-\(suffix)", side.defaultDirectoryMode)
      add("default-owner-\(suffix)", side.defaultOwner)
      add("default-group-\(suffix)", side.defaultGroup)
      add("compression-\(suffix)", side.compression)
    }
    addSide(alpha, suffix: "alpha")
    addSide(beta, suffix: "beta")
    return arguments
  }
}

/// Builds the `mutagen sync create` command that recreates a session.
public enum SyncCommand {
  /// Builds an equivalent `mutagen sync create` invocation.
  public static func create(
    name: String,
    mode: String,
    ignoreVCS: Bool,
    ignorePaths: [String],
    alpha: String,
    beta: String,
    advanced: SyncAdvancedOptions = SyncAdvancedOptions()
  ) -> String {
    var parts = ["mutagen sync create"]
    let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
    if !trimmedName.isEmpty { parts.append("--name=\(quoteIfNeeded(trimmedName))") }
    if !mode.isEmpty { parts.append("--mode=\(mode)") }
    if ignoreVCS { parts.append("--ignore-vcs") }
    for path in ignorePaths where !path.isEmpty {
      parts.append("--ignore=\(quoteIfNeeded(path))")
    }
    parts.append(contentsOf: advanced.commandArguments.map(quoteIfNeeded))
    parts.append(quoteIfNeeded(alpha))
    parts.append(quoteIfNeeded(beta))
    return parts.joined(separator: " ")
  }

  /// Quotes a shell argument only when it contains characters a shell would
  /// split on, so the common case stays easy to read.
  private static func quoteIfNeeded(_ value: String) -> String {
    guard value.contains(where: { $0 == " " || $0 == "'" || $0 == "\"" }) else { return value }
    return ShellCommand.quote(value)
  }
}
