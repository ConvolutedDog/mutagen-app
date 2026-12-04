import Foundation

// MARK: - Archived Session

/// A synchronization session that was terminated from the app but kept
/// around so that it can be restored later without re-entering every
/// endpoint and ignore rule.
///
/// The Mutagen daemon cannot rename a session and forgets everything about a
/// terminated one, so the recipe needed to recreate it is kept on the client
/// side.
public struct ArchivedSession: Codable, Hashable, Identifiable, Sendable {
  /// The identifier the session had while it was alive.
  public var identifier: String
  /// The display name of the session, used when it is restored.
  ///
  /// A local alias wins over the daemon's name, so restoring a session
  /// brings back the name the user actually saw.
  public var name: String
  /// The alpha endpoint URL.
  public var alpha: String
  /// The beta endpoint URL.
  public var beta: String
  /// The synchronization mode.
  public var mode: String
  /// The ignore specifications.
  public var ignorePaths: [String]
  /// Whether version control directories were ignored.
  public var ignoreVCS: Bool
  /// Every additional `mutagen sync create` option used to create the session.
  public var advanced: SyncAdvancedOptions?
  /// When the session was archived.
  public var archivedAt: Date

  public var id: String { identifier }

  public init(
    identifier: String,
    name: String,
    alpha: String,
    beta: String,
    mode: String,
    ignorePaths: [String] = [],
    ignoreVCS: Bool = false,
    advanced: SyncAdvancedOptions? = nil,
    archivedAt: Date = Date()
  ) {
    self.identifier = identifier
    self.name = name
    self.alpha = alpha
    self.beta = beta
    self.mode = mode
    self.ignorePaths = ignorePaths
    self.ignoreVCS = ignoreVCS
    self.advanced = advanced
    self.archivedAt = archivedAt
  }

  /// Creates an archive entry from a live session.
  public init(session: SyncSession, archivedAt: Date = Date()) {
    self.init(
      identifier: session.identifier,
      name: session.title,
      alpha: session.alpha.formatted,
      beta: session.beta.formatted,
      mode: session.mode.rawValue,
      ignorePaths: session.settings.ignorePaths,
      ignoreVCS: session.settings.ignoreVCS,
      advanced: session.advancedOptions,
      archivedAt: archivedAt
    )
  }

  /// The `mutagen sync create` invocation that recreates this session.
  public var restoreCommand: String {
    SyncCommand.create(
      name: name,
      mode: mode,
      ignoreVCS: ignoreVCS,
      ignorePaths: ignorePaths,
      alpha: alpha,
      beta: beta,
      advanced: advanced ?? SyncAdvancedOptions()
    )
  }
}

// MARK: - Archived Forwarding Session

/// A port forward that was terminated from the app but kept so it can be
/// recreated without re-entering the source and destination.
public struct ArchivedForwardingSession: Codable, Hashable, Identifiable, Sendable {
  public var identifier: String
  public var name: String
  public var source: String
  public var destination: String
  public var labels: [String: String]
  public var socketConfiguration: ForwardingSocketConfiguration?
  public var sourceSocketConfiguration: ForwardingSocketConfiguration?
  public var destinationSocketConfiguration: ForwardingSocketConfiguration?
  public var archivedAt: Date

  public var id: String { identifier }

  /// Selection / list id that will not collide with sync archive identifiers.
  public var archiveEntryID: String { "forward:\(identifier)" }

  public init(
    identifier: String,
    name: String,
    source: String,
    destination: String,
    labels: [String: String] = [:],
    socketConfiguration: ForwardingSocketConfiguration? = nil,
    sourceSocketConfiguration: ForwardingSocketConfiguration? = nil,
    destinationSocketConfiguration: ForwardingSocketConfiguration? = nil,
    archivedAt: Date = Date()
  ) {
    self.identifier = identifier
    self.name = name
    self.source = source
    self.destination = destination
    self.labels = labels
    self.socketConfiguration = socketConfiguration
    self.sourceSocketConfiguration = sourceSocketConfiguration
    self.destinationSocketConfiguration = destinationSocketConfiguration
    self.archivedAt = archivedAt
  }

  public init(session: ForwardingSession, archivedAt: Date = Date()) {
    self.init(
      identifier: session.identifier,
      name: session.title,
      source: session.source.formattedURL,
      destination: session.destination.formattedURL,
      labels: session.labels,
      socketConfiguration: session.socketConfiguration,
      sourceSocketConfiguration: session.source.socketConfiguration,
      destinationSocketConfiguration: session.destination.socketConfiguration,
      archivedAt: archivedAt
    )
  }

  /// Draft used to recreate the forward with `mutagen forward create`.
  public var restoreDraft: ForwardingDraft {
    var draft = ForwardingDraft()
    draft.name = name
    draft.labelsText =
      labels
      .sorted { $0.key < $1.key }
      .map { "\($0.key)=\($0.value)" }
      .joined(separator: ", ")
    if let sourceURL = ForwardingURL.parse(source) {
      draft.source = ForwardingEndpointDraft(url: sourceURL)
    }
    if let destinationURL = ForwardingURL.parse(destination) {
      draft.destination = ForwardingEndpointDraft(url: destinationURL)
    }
    if let socket = socketConfiguration {
      draft.socketOverwriteMode = socket.overwriteMode ?? ""
      draft.socketOwner = socket.owner ?? ""
      draft.socketGroup = socket.group ?? ""
      draft.socketPermissionMode = socket.permissionMode ?? ""
    }
    if let socket = sourceSocketConfiguration {
      draft.sourceOverwriteMode = socket.overwriteMode ?? ""
      draft.sourceOwner = socket.owner ?? ""
      draft.sourceGroup = socket.group ?? ""
      draft.sourcePermissionMode = socket.permissionMode ?? ""
    }
    if let socket = destinationSocketConfiguration {
      draft.destinationOverwriteMode = socket.overwriteMode ?? ""
      draft.destinationOwner = socket.owner ?? ""
      draft.destinationGroup = socket.group ?? ""
      draft.destinationPermissionMode = socket.permissionMode ?? ""
    }
    return draft
  }

  public var restoreCommand: String {
    restoreDraft.commandPreview
  }
}

// MARK: - Local Store

/// On-disk state that the daemon does not keep for us.
///
/// It holds the local display names given to sessions and the archive of
/// terminated sessions. The file lives in the app's application support
/// directory and is written atomically.
public final class LocalStore: @unchecked Sendable {

  /// The on-disk representation.
  public struct Contents: Codable, Sendable {
    /// Local display names, keyed by session identifier.
    public var aliases: [String: String]
    /// Terminated sync sessions that can be restored.
    public var archived: [ArchivedSession]
    /// Terminated port forwards that can be restored.
    public var archivedForwards: [ArchivedForwardingSession]?
    /// Additional directories that contain a `mutagen.yml` project file.
    public var projectDirectories: [String]?
    /// Explicit project YAML paths (including custom `-f` names).
    ///
    /// Directories alone are not enough: after Terminate the sibling `.lock`
    /// disappears and discovery would miss `custom.yml` unless the path itself
    /// is remembered.
    public var projectConfigurationPaths: [String]?

    public init(
      aliases: [String: String] = [:],
      archived: [ArchivedSession] = [],
      archivedForwards: [ArchivedForwardingSession] = [],
      projectDirectories: [String] = [],
      projectConfigurationPaths: [String] = []
    ) {
      self.aliases = aliases
      self.archived = archived
      self.archivedForwards = archivedForwards
      self.projectDirectories = projectDirectories
      self.projectConfigurationPaths = projectConfigurationPaths
    }
  }

  /// The default location of the store file.
  ///
  /// `MUTAGEN_APP_PROFILE` keeps an isolated demo run from sharing aliases and
  /// archived recipes with the user's real app data.
  public static func defaultURL() -> URL {
    let base =
      FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
      ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent(
        "Library/Application Support")
    let directory =
      base
      .appendingPathComponent("MutagenApp", isDirectory: true)
    let rawProfile = ProcessInfo.processInfo.environment["MUTAGEN_APP_PROFILE"] ?? ""
    let profile = rawProfile.filter { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" }
    let filename = profile.isEmpty ? "local-store.json" : "local-store-\(profile).json"
    return directory.appendingPathComponent(filename)
  }

  /// The file the store is read from and written to.
  public let url: URL

  private let lock = NSLock()

  public init(url: URL = LocalStore.defaultURL()) {
    self.url = url
  }

  /// Reads the stored contents, falling back to empty contents when the file
  /// is missing or unreadable.
  public func load() -> Contents {
    lock.lock()
    defer { lock.unlock() }
    guard let data = try? Data(contentsOf: url) else { return Contents() }
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    guard let contents = try? decoder.decode(Contents.self, from: data) else { return Contents() }
    return contents
  }

  /// Writes the contents, replacing whatever was stored before.
  public func save(_ contents: Contents) {
    lock.lock()
    defer { lock.unlock() }
    let directory = url.deletingLastPathComponent()
    try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    encoder.dateEncodingStrategy = .iso8601
    guard let data = try? encoder.encode(contents) else { return }
    try? data.write(to: url, options: .atomic)
  }
}
