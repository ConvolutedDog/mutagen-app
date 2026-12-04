import Combine
import Foundation

// MARK: - Sidebar Section

/// The top-level category of work shown in the sidebar.
public enum SidebarSection: String, CaseIterable, Identifiable, Sendable {
  case sync
  case forwarding
  case projects
  case archived

  public var id: String { rawValue }

  public var title: String {
    switch self {
    case .sync: return "Sync Sessions"
    case .forwarding: return "Port Forwards"
    case .projects: return "Projects"
    case .archived: return "Archived"
    }
  }

  public var symbolName: String {
    switch self {
    case .sync: return "arrow.triangle.2.circlepath"
    case .forwarding: return "network"
    case .projects: return "square.stack.3d.up"
    case .archived: return "trash"
    }
  }
}

// MARK: - App Sheet

/// A modal sheet presented over the main window.
public enum AppSheet: Identifiable, Sendable {
  /// The sheet used to create a new synchronization session.
  case newSession
  /// The sheet used to give a session a different display name.
  case rename(SyncSession)
  /// The sheet used to change the settings of a live session.
  case edit(SyncSession)
  /// The sheet used to change the saved configuration of an archived session.
  case editArchived(ArchivedSession)
  /// The sheet used to create a port-forwarding session.
  case newForward
  /// The sheet used to change a live port-forwarding session.
  case editForward(ForwardingSession)
  /// The sheet used to create a Mutagen project.
  case newProject
  /// The sheet used to edit a project's YAML file.
  case editProject(MutagenProject)

  public var id: String {
    switch self {
    case .newSession: return "new-session"
    case .rename(let session): return "rename-\(session.identifier)"
    case .edit(let session): return "edit-\(session.identifier)"
    case .editArchived(let session): return "edit-archived-\(session.identifier)"
    case .newForward: return "new-forward"
    case .editForward(let session): return "edit-forward-\(session.identifier)"
    case .newProject: return "new-project"
    case .editProject(let project): return "edit-project-\(project.id)"
    }
  }
}

// MARK: - Session Filter

/// Filters applied to the session list column.
public enum SessionFilter: String, CaseIterable, Identifiable, Sendable {
  case all
  case active
  case paused
  case attention

  public var id: String { rawValue }

  public var title: String {
    switch self {
    case .all: return "All"
    case .active: return "Active"
    case .paused: return "Paused"
    case .attention: return "Attention"
    }
  }
}

// MARK: - Draft Session

/// A partially configured session, used by the new-session sheet.
public struct SessionDraft: Identifiable, Sendable {
  public var id = UUID()
  public var name: String = ""
  public var alphaProtocol: EndpointProtocol = .local
  public var alphaPath: String = ""
  public var alphaUser: String = ""
  public var alphaHost: String = ""
  public var alphaPort: String = ""
  public var betaProtocol: EndpointProtocol = .ssh
  public var betaPath: String = ""
  public var betaUser: String = ""
  public var betaHost: String = ""
  public var betaPort: String = ""
  public var mode: SyncMode = .twoWaySafe
  public var ignoreVCS: Bool = false
  public var ignore: String = ""
  public var advanced = SyncAdvancedOptions()
  public var labelsText: String = ""

  public init() {}

  /// Creates a draft from a live session so it can be edited.
  public init(session: SyncSession) {
    let alpha = EndpointURL.parse(session.alpha.formatted) ?? EndpointURL(endpoint: session.alpha)
    let beta = EndpointURL.parse(session.beta.formatted) ?? EndpointURL(endpoint: session.beta)
    self.name = session.title
    self.alphaProtocol = alpha.transport
    self.alphaUser = alpha.user ?? ""
    self.alphaHost = alpha.host ?? ""
    self.alphaPort = alpha.port.map(String.init) ?? ""
    self.alphaPath = alpha.path
    self.betaProtocol = beta.transport
    self.betaUser = beta.user ?? ""
    self.betaHost = beta.host ?? ""
    self.betaPort = beta.port.map(String.init) ?? ""
    self.betaPath = beta.path
    self.mode = session.mode
    self.ignoreVCS = session.settings.ignoreVCS
    self.ignore = session.settings.ignorePaths.joined(separator: ", ")
    self.advanced = session.advancedOptions
    self.labelsText = session.labels
      .sorted { $0.key < $1.key }
      .map { "\($0.key)=\($0.value)" }
      .joined(separator: ", ")
  }

  /// Creates a draft from an archived session so its recipe can be edited.
  public init(archived: ArchivedSession) {
    let alpha = EndpointURL.parse(archived.alpha)
    let beta = EndpointURL.parse(archived.beta)
    self.name = archived.name
    self.alphaProtocol = alpha?.transport ?? .local
    self.alphaUser = alpha?.user ?? ""
    self.alphaHost = alpha?.host ?? ""
    self.alphaPort = alpha?.port.map(String.init) ?? ""
    self.alphaPath = alpha?.path ?? archived.alpha
    self.betaProtocol = beta?.transport ?? .ssh
    self.betaUser = beta?.user ?? ""
    self.betaHost = beta?.host ?? ""
    self.betaPort = beta?.port.map(String.init) ?? ""
    self.betaPath = beta?.path ?? archived.beta
    self.mode = SyncMode(rawValue: archived.mode) ?? .twoWaySafe
    self.ignoreVCS = archived.ignoreVCS
    self.ignore = archived.ignorePaths.joined(separator: ", ")
    self.advanced = archived.advanced ?? SyncAdvancedOptions()
    self.labelsText = (archived.advanced?.labels ?? [:])
      .sorted { $0.key < $1.key }
      .map { "\($0.key)=\($0.value)" }
      .joined(separator: ", ")
  }

  /// The ignore specifications, split from the comma-separated input field.
  public var ignorePaths: [String] {
    ignore
      .split(separator: ",")
      .map { $0.trimmingCharacters(in: .whitespaces) }
      .filter { !$0.isEmpty }
  }

  /// Labels parsed from the comma-separated editor field.
  public var parsedLabels: [String: String] {
    var labels: [String: String] = [:]
    for pair in labelsText.split(separator: ",") {
      let pieces = pair.split(separator: "=", maxSplits: 1)
      guard pieces.count == 2 else { continue }
      let key = pieces[0].trimmingCharacters(in: .whitespaces)
      let value = pieces[1].trimmingCharacters(in: .whitespaces)
      guard !key.isEmpty else { continue }
      labels[key] = value
    }
    return labels
  }

  /// The advanced options with the label editor folded in.
  public var effectiveAdvanced: SyncAdvancedOptions {
    var options = advanced
    options.labels = parsedLabels
    return options
  }

  /// A `mutagen` CLI invocation equivalent to the current draft.
  public var commandPreview: String {
    SyncCommand.create(
      name: name,
      mode: mode.rawValue,
      ignoreVCS: ignoreVCS,
      ignorePaths: ignorePaths,
      alpha: alphaURL,
      beta: betaURL,
      advanced: effectiveAdvanced
    )
  }

  public var alphaURL: String {
    endpointURL(
      transport: alphaProtocol, path: alphaPath, user: alphaUser, host: alphaHost, port: alphaPort)
  }

  public var betaURL: String {
    endpointURL(
      transport: betaProtocol, path: betaPath, user: betaUser, host: betaHost, port: betaPort)
  }

  public var isValid: Bool {
    guard !alphaPath.isEmpty, !betaPath.isEmpty else { return false }
    if alphaProtocol != .local && alphaHost.isEmpty { return false }
    if betaProtocol != .local && betaHost.isEmpty { return false }
    return true
  }

  private func endpointURL(
    transport: EndpointProtocol, path: String, user: String, host: String, port: String
  ) -> String {
    switch transport {
    case .local:
      return path.isEmpty ? "<local path>" : path
    case .ssh:
      var result = host.isEmpty ? "<host>" : host
      if !user.isEmpty { result = "\(user)@\(result)" }
      if let p = Int(port), p > 0 { result = "\(result):\(p)" }
      return "\(result):\(path.isEmpty ? "<path>" : path)"
    case .docker:
      var result = host.isEmpty ? "<container>" : host
      if !user.isEmpty { result = "\(user)@\(result)" }
      let p = path.isEmpty ? "<path>" : (path.hasPrefix("/") ? path : "/\(path)")
      return "docker://\(result)\(p)"
    }
  }
}

// MARK: - Toast

/// A transient message shown over the user interface.
public struct Toast: Identifiable, Equatable, Sendable {
  public let id: UUID
  public var text: String
  public var isError: Bool

  public init(id: UUID = UUID(), text: String, isError: Bool = false) {
    self.id = id
    self.text = text
    self.isError = isError
  }
}

// MARK: - Edit Outcome

/// The result of applying an edit by terminating and recreating a session.
struct SessionEditOutcome: Sendable {
  /// The identifier of the recreated session, when the new configuration was
  /// accepted.
  var identifier: String?
  /// The failure reported by the daemon.
  var errorMessage: String?
  /// Whether the original session was recreated after a rejected change.
  var restoredPrevious: Bool
}

// MARK: - App Store

/// Central observable state for the application.
///
/// The store reads live session state from the local Mutagen daemon through
/// `MutagenBackend`. Sample data is only used when the app is explicitly put
/// into fixture mode (`MUTAGEN_APP_DATA_SOURCE=fixtures`), which is what the
/// preview renderer does.
@MainActor
public final class AppStore: ObservableObject {

  // MARK: Session state

  @Published public var syncSessions: [SyncSession]
  @Published public var forwardingSessions: [ForwardingSession]
  @Published public var projects: [MutagenProject]
  @Published public var daemon: DaemonStatus
  /// Whether this store was created by the preview renderer.
  ///
  /// Preview stores read the fixture arrays but keep the live code paths, so
  /// they need an explicit marker to avoid being labelled "Live data".
  public let isPreviewData: Bool

  // MARK: Local state

  /// Sessions that were terminated from the app but kept around so that they
  /// can be restored without re-entering their endpoints.
  @Published public var archivedSessions: [ArchivedSession]
  @Published public var archivedForwards: [ArchivedForwardingSession]
  /// Local display names, keyed by session identifier.
  ///
  /// The Mutagen daemon cannot rename a session, so the app keeps its own
  /// name for it.
  @Published public var sessionAliases: [String: String]

  // MARK: Data source state

  /// Where the session list currently comes from.
  @Published public var dataSource: DataSource
  /// Whether a live reload is currently in flight.
  @Published public var isLoading: Bool
  /// The reason the last live reload failed, if it did.
  @Published public var loadError: String?
  /// When the live state was last read successfully.
  @Published public var lastLoadedAt: Date?
  /// A duplicate-configuration warning raised by a create or restore action.
  ///
  /// Sheets present this as an alert so the request can be corrected without
  /// dismissing the editor.
  @Published public var duplicateWarning: String?
  /// An asynchronous create/edit failure shown inside the active sheet.
  @Published public var sheetOperationError: String?
  /// Whether a create/edit sheet is waiting for the daemon.
  @Published public var isSheetOperationInFlight = false
  /// Whether the menu-bar status menu is currently open.
  ///
  /// Auto-refresh is paused while this is true so SwiftUI does not rebuild the
  /// `MenuBarExtra` contents underneath the pointer mid-click.
  @Published public var isMenuBarMenuPresented = false

  // MARK: Selection state

  @Published public var section: SidebarSection = .sync
  @Published public var filter: SessionFilter = .all
  @Published public var searchText: String = ""
  @Published public var selectedSyncID: String?
  @Published public var selectedForwardID: String?
  @Published public var selectedProjectID: String?
  @Published public var selectedArchivedID: String?
  /// The sheet currently presented over the main window.
  @Published public var activeSheet: AppSheet?
  @Published public var draft = SessionDraft()
  /// Whether the advanced section of the session sheet is expanded.
  @Published public var showAdvancedOptions = false
  @Published public var forwardingDraft = ForwardingDraft()
  @Published public var showForwardAdvanced = false
  @Published public var projectDirectories: [String]
  /// Explicit project YAML paths, including custom `-f` names.
  @Published public var projectConfigurationPaths: [String]
  @Published public var projectDraft = ProjectDraft()
  @Published public var projectStartNoGlobalConfiguration = false

  // MARK: Messages

  /// The most recent successful action, kept for the session detail view.
  @Published public var lastActionMessage: String?
  /// The transient message shown over the user interface.
  @Published public var toast: Toast?

  /// The backend used to reach the daemon.
  private let backend: MutagenBackend
  /// The store for state that the daemon does not keep for us.
  private let localStore: LocalStore
  /// The pending dismissal of the current toast.
  private var toastDismissal: Task<Void, Never>?
  /// The loop that keeps the visible state in sync with the daemon.
  private var refreshTask: Task<Void, Never>?
  /// Monotonic load id so only the latest reload applies / clears `isLoading`.
  private var loadGeneration = 0

  /// How often the live state is refreshed, in seconds.
  public static let refreshInterval: Double = 5

  public init(
    syncSessions: [SyncSession]? = nil,
    forwardingSessions: [ForwardingSession]? = nil,
    projects: [MutagenProject]? = nil,
    archivedSessions: [ArchivedSession]? = nil,
    daemon: DaemonStatus? = nil,
    dataSource: DataSource = DataSourcePolicy.resolve(),
    backend: MutagenBackend = MutagenBackend(),
    localStore: LocalStore = LocalStore(),
    isPreviewData: Bool = false,
    autoLoad: Bool = true,
    autoRefresh: Bool = true
  ) {
    let isLive = dataSource == .live
    self.backend = backend
    self.localStore = localStore
    self.dataSource = dataSource
    self.isPreviewData = isPreviewData
    self.syncSessions = syncSessions ?? (isLive ? [] : Fixtures.syncSessions)
    self.forwardingSessions = forwardingSessions ?? (isLive ? [] : Fixtures.forwardingSessions)
    self.projects = projects ?? (isLive ? [] : AppStore.sampleProjects())
    self.daemon =
      daemon
      ?? (isLive
        ? DaemonStatus(
          running: false, version: "unknown", dataDirectory: backend.cli.dataDirectory,
          activeSessions: 0, pid: nil)
        : Fixtures.daemon)
    self.isLoading = false

    let local = localStore.load()
    self.sessionAliases = local.aliases
    self.archivedSessions = archivedSessions ?? local.archived
    self.archivedForwards = local.archivedForwards ?? []
    self.projectDirectories = local.projectDirectories ?? []
    self.projectConfigurationPaths = local.projectConfigurationPaths ?? []

    self.selectedSyncID = self.syncSessions.first?.identifier
    self.selectedForwardID = self.forwardingSessions.first?.identifier
    self.selectedProjectID = self.projects.first?.id
    self.selectedArchivedID =
      self.archivedSessions.first?.identifier
      ?? self.archivedForwards.first?.archiveEntryID

    if isLive {
      applyAliases()
      if autoLoad {
        reload()
      }
      if autoRefresh {
        startAutoRefresh()
      }
    }
  }

  deinit {
    refreshTask?.cancel()
    toastDismissal?.cancel()
  }

  /// A store filled with the bundled sample content, but presented as live
  /// data.
  ///
  /// The preview renderer uses this so the rendered images match the
  /// production layout — in particular, no "showing sample data" banner is
  /// drawn — while still containing enough content to review the design.
  public static func preview() -> AppStore {
    AppStore(
      syncSessions: Fixtures.syncSessions,
      forwardingSessions: Fixtures.forwardingSessions,
      projects: sampleProjects(),
      archivedSessions: Fixtures.archivedSessions,
      daemon: Fixtures.daemon,
      dataSource: .live,
      localStore: LocalStore(url: URL(fileURLWithPath: "/dev/null").appendingPathComponent("none")),
      isPreviewData: true,
      autoLoad: false,
      autoRefresh: false
    )
  }

  /// The sample projects shown when the app runs with fixture data.
  ///
  /// The timestamps are derived from `referenceDate` so that the sample data
  /// always reads as "recently" no matter when it is rendered, instead of
  /// drifting into the future.
  public nonisolated static func sampleProjects(referenceDate: Date = Date()) -> [MutagenProject] {
    func timestamp(minutesAgo: Double) -> String {
      let formatter = ISO8601DateFormatter()
      formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
      return formatter.string(from: referenceDate.addingTimeInterval(-minutesAgo * 60))
    }

    return [
      MutagenProject(
        id: "p1", name: "aurora", path: "~/Projects/aurora", syncCount: 2, forwardCount: 1,
        lastRun: timestamp(minutesAgo: 12),
        identifier: "proj_aurora",
        configurationPath: "~/Projects/aurora/mutagen.yml",
        isRunning: true,
        sessionIdentifiers: ["sync_aurora_code", "sync_aurora_assets"],
        configurationText: """
          sync:
            code:
              mode: "two-way-safe"
              ignore:
                - paths: [".git", "node_modules"]
              alpha: "file://~/Projects/aurora/code"
              beta: "docker://container/prod-app:/var/www"
            assets:
              mode: "one-way-safe"
              alpha: "file://~/Projects/aurora/assets"
              beta: "ssh://deploy@prod-01.acme.dev:22/var/www/assets"

          forward:
            api:
              alpha: "tcp://localhost:5432"
              beta: "tcp://prod-01.acme.dev:5432"
          """),
      MutagenProject(
        id: "p2", name: "design-system", path: "~/Projects/design-system", syncCount: 1,
        forwardCount: 0, lastRun: timestamp(minutesAgo: 4300),
        identifier: nil,
        configurationPath: "~/Projects/design-system/mutagen.yml",
        isRunning: false,
        configurationText: """
          sync:
            tokens:
              mode: "two-way-resolved"
              alpha: "file://~/Projects/design-system/tokens"
              beta: "ssh://deploy@prod-01.acme.dev:22/srv/tokens"
          """),
    ]
  }

  // MARK: Derived state

  public var filteredSyncSessions: [SyncSession] {
    syncSessions.filter {
      SessionListFiltering.matches(sync: $0, filter: filter, query: searchText)
    }
  }

  public var filteredForwardingSessions: [ForwardingSession] {
    forwardingSessions.filter {
      SessionListFiltering.matches(forward: $0, query: searchText)
    }
  }

  public var selectedSyncSession: SyncSession? {
    guard let selectedSyncID else { return nil }
    return syncSessions.first { $0.identifier == selectedSyncID }
  }

  public var selectedForwardingSession: ForwardingSession? {
    guard let selectedForwardID else { return nil }
    return forwardingSessions.first { $0.identifier == selectedForwardID }
  }

  public var selectedProject: MutagenProject? {
    guard let selectedProjectID else { return nil }
    return projects.first { $0.id == selectedProjectID }
  }

  /// The archived sync session shown in the detail pane.
  public var selectedArchivedSession: ArchivedSession? {
    guard let selectedArchivedID, !selectedArchivedID.hasPrefix("forward:") else { return nil }
    return archivedSessions.first { $0.identifier == selectedArchivedID }
  }

  /// The archived port forward shown in the detail pane.
  public var selectedArchivedForward: ArchivedForwardingSession? {
    guard let selectedArchivedID,
      selectedArchivedID.hasPrefix("forward:")
    else { return nil }
    let identifier = String(selectedArchivedID.dropFirst("forward:".count))
    return archivedForwards.first { $0.identifier == identifier }
  }

  /// Combined archive count for the sidebar badge.
  public var archivedItemCount: Int {
    archivedSessions.count + archivedForwards.count
  }

  public var attentionCount: Int {
    syncSessions.filter(\.needsAttention).count
  }

  public var activeCount: Int {
    syncSessions.filter { $0.status.isActive }.count
  }

  public var pausedCount: Int {
    syncSessions.filter(\.paused).count
  }

  /// Whether the app is showing live daemon state.
  public var isLive: Bool { dataSource == .live }

  /// Whether the live daemon path is blocked because the Mutagen CLI is missing.
  ///
  /// Finder-launched apps inherit a minimal `PATH`, so this is the most common
  /// first-run failure for people who have not installed Mutagen yet.
  public var isMutagenMissing: Bool {
    isLive && !isPreviewData && !backend.isAvailable
  }

  /// Whether this process was launched by `build-script.sh demo`.
  public var isDemoProfile: Bool {
    (ProcessInfo.processInfo.environment["MUTAGEN_APP_PROFILE"] ?? "") == "demo"
  }

  /// Whether the daemon behind this window is not the user's normal one.
  public var isUsingIsolatedDaemon: Bool {
    let current = (daemon.dataDirectory as NSString).expandingTildeInPath
    let standard = (MutagenCLI.standardDataDirectory() as NSString).expandingTildeInPath
    return current != standard
  }

  // MARK: Loading

  /// Re-reads the live state from the daemon.
  ///
  /// - Parameter showLoading: When false, background refreshes avoid flipping
  ///   `isLoading`, which would otherwise republish the whole UI — including
  ///   the menu-bar status menu — every few seconds.
  public func reload(showLoading: Bool = true) {
    guard dataSource == .live else { return }
    let backend = self.backend
    let projectSearchRoots = ProjectDiscovery.defaultSearchRoots + projectDirectories
    let registeredConfigurationPaths = projectConfigurationPaths
    loadGeneration += 1
    let generation = loadGeneration
    if showLoading {
      isLoading = true
    }
    if loadError != nil {
      loadError = nil
    }
    Task { [weak self] in
      // The CLI blocks, so it must not run on the main actor.
      let result = await Task.detached(priority: .userInitiated) {
        Result {
          try backend.load(
            projectSearchRoots: projectSearchRoots,
            registeredConfigurationPaths: registeredConfigurationPaths)
        }
      }.value
      guard let self else { return }
      // A newer reload started while this one was in flight — discard.
      guard generation == self.loadGeneration else { return }
      if self.isLoading {
        self.isLoading = false
      }
      switch result {
      case .success(let snapshot):
        self.apply(snapshot)
      case .failure(let error):
        let message = Self.message(for: error)
        if self.loadError != message {
          self.loadError = message
        }
      }
    }
  }

  /// Starts the loop that keeps the visible state in sync with the daemon.
  ///
  /// Sessions can be created, paused or terminated by other tools — most
  /// notably the `mutagen` command-line interface — so the app refreshes on
  /// its own instead of waiting for the user to press the reload button.
  private func startAutoRefresh() {
    refreshTask?.cancel()
    refreshTask = Task { [weak self] in
      while !Task.isCancelled {
        try? await Task.sleep(for: .seconds(Self.refreshInterval))
        guard let self, !Task.isCancelled else { return }
        self.reloadIfIdle()
      }
    }
  }

  /// Reloads the daemon state unless another load is already running.
  ///
  /// A sheet is left alone on purpose: reloading replaces the published
  /// session list, which would pull the keyboard focus out of the field the
  /// user is typing into.
  private func reloadIfIdle() {
    guard !isLoading else { return }
    guard activeSheet == nil else { return }
    guard !isMenuBarMenuPresented else { return }
    reload(showLoading: false)
  }

  /// Copies the stored display names onto the given sessions.
  private func applyAliases() {
    for index in syncSessions.indices {
      let identifier = syncSessions[index].identifier
      syncSessions[index].localAlias = sessionAliases[identifier]
    }
  }

  /// Writes the state that the daemon does not keep for us.
  private func persistLocalState() {
    let store = localStore
    let contents = LocalStore.Contents(
      aliases: sessionAliases,
      archived: archivedSessions,
      archivedForwards: archivedForwards,
      projectDirectories: projectDirectories,
      projectConfigurationPaths: projectConfigurationPaths
    )
    Task.detached(priority: .utility) {
      store.save(contents)
    }
  }

  /// Remembers a project YAML path (and its directory) so it survives Terminate.
  @discardableResult
  private func registerProjectConfigurationPath(_ path: String) -> Bool {
    let standardized = (path as NSString).standardizingPath
    guard !standardized.isEmpty else { return false }
    let directory = (standardized as NSString).deletingLastPathComponent
    var changed = false
    if !projectConfigurationPaths.contains(standardized) {
      projectConfigurationPaths.append(standardized)
      changed = true
    }
    if !projectDirectories.contains(directory) {
      projectDirectories.append(directory)
      changed = true
    }
    if changed {
      persistLocalState()
    }
    return changed
  }

  /// Persists configuration paths discovered via orphan / Spotlight resolve.
  private func rememberResolvedConfigurations(from projects: [MutagenProject]) {
    var changed = false
    for project in projects {
      guard let path = project.configurationPath else { continue }
      let standardized = (path as NSString).standardizingPath
      let directory = (standardized as NSString).deletingLastPathComponent
      if !projectConfigurationPaths.contains(standardized) {
        projectConfigurationPaths.append(standardized)
        changed = true
      }
      if !projectDirectories.contains(directory) {
        projectDirectories.append(directory)
        changed = true
      }
    }
    if changed {
      persistLocalState()
    }
  }

  /// Applies a freshly loaded snapshot to the visible state.
  private func apply(_ snapshot: MutagenSnapshot) {
    let unchanged = SnapshotDiff.isUnchanged(
      currentSync: syncSessions,
      currentForwards: forwardingSessions,
      currentProjects: projects,
      currentDaemon: daemon,
      incoming: snapshot
    )

    rememberResolvedConfigurations(from: snapshot.projects)

    if unchanged {
      return
    }

    syncSessions = snapshot.syncSessions
    forwardingSessions = snapshot.forwardingSessions
    projects = snapshot.projects
    daemon = snapshot.daemon
    lastLoadedAt = Date()
    applyAliases()

    // Keep the current selection if it still exists, otherwise fall back to
    // the first session of the section.
    if let selectedSyncID, syncSessions.contains(where: { $0.identifier == selectedSyncID }) {
      // Selection is still valid.
    } else if selectedSyncID != syncSessions.first?.identifier {
      self.selectedSyncID = syncSessions.first?.identifier
    }
    if let selectedForwardID,
      forwardingSessions.contains(where: { $0.identifier == selectedForwardID })
    {
      // Selection is still valid.
    } else if selectedForwardID != forwardingSessions.first?.identifier {
      self.selectedForwardID = forwardingSessions.first?.identifier
    }
    if let selectedProjectID, projects.contains(where: { $0.id == selectedProjectID }) {
      // Selection is still valid.
    } else if selectedProjectID != projects.first?.id {
      self.selectedProjectID = projects.first?.id
    }
  }

  // MARK: Messages

  /// Shows a transient message over the user interface.
  public func notify(_ text: String, isError: Bool = false) {
    if !isError {
      lastActionMessage = text
    }
    toastDismissal?.cancel()
    toast = Toast(text: text, isError: isError)
    toastDismissal = Task { [weak self] in
      try? await Task.sleep(for: .seconds(3.5))
      guard !Task.isCancelled else { return }
      self?.toast = nil
    }
  }

  /// Runs a backend command and refreshes the view afterwards.
  ///
  /// Errors are surfaced as a toast, so a failed command never leaves the
  /// interface in a state that suggests it succeeded.
  private func perform(
    successMessage: String,
    onSuccess: (() -> Void)? = nil,
    _ body: @escaping @Sendable (MutagenBackend) throws -> Void
  ) {
    let backend = self.backend
    Task { [weak self] in
      let result = await Task.detached(priority: .userInitiated) {
        Result { try body(backend) }
      }.value
      guard let self else { return }
      switch result {
      case .success:
        onSuccess?()
        self.notify(successMessage)
        self.reload()
      case .failure(let error):
        self.notify(Self.message(for: error), isError: true)
      }
    }
  }

  /// The user-facing description of an error.
  private static func message(for error: Error) -> String {
    if let error = error as? LocalizedError, let description = error.errorDescription {
      return description
    }
    return error.localizedDescription
  }

  // MARK: Actions

  public func togglePause(_ session: SyncSession) {
    guard isLive else {
      guard let index = syncSessions.firstIndex(where: { $0.identifier == session.identifier })
      else { return }
      syncSessions[index].paused.toggle()
      if syncSessions[index].paused {
        syncSessions[index].status = .disconnected
        lastActionMessage = "Paused “\(session.title)”"
      } else {
        syncSessions[index].status = .connectingAlpha
        lastActionMessage = "Resumed “\(session.title)”"
      }
      return
    }
    let wasPaused = session.paused
    perform(successMessage: wasPaused ? "Resumed “\(session.title)”" : "Paused “\(session.title)”")
    {
      backend in
      if wasPaused {
        try backend.resumeSyncSession(session.identifier)
      } else {
        try backend.pauseSyncSession(session.identifier)
      }
    }
  }

  public func terminate(_ session: SyncSession) {
    guard isLive else {
      let archive = ArchivedSession(session: session)
      syncSessions.removeAll { $0.identifier == session.identifier }
      self.archive(archive)
      if selectedSyncID == session.identifier {
        selectedSyncID = syncSessions.first?.identifier
      }
      lastActionMessage = "Terminated “\(session.title)” — moved to the archive"
      return
    }
    // The daemon forgets everything about a terminated session, so the recipe
    // needed to recreate it is kept locally before the session goes away.
    let archive = ArchivedSession(session: session)
    perform(
      successMessage: "Terminated “\(session.title)” — moved to the archive",
      onSuccess: { self.archive(archive) }
    ) { backend in
      try backend.terminateSyncSession(session.identifier)
    }
  }

  // MARK: Local names

  /// Gives a session a different display name.
  ///
  /// The Mutagen daemon has no command for renaming a session, so the new
  /// name only exists inside the app. The daemon name is kept and shown next
  /// to the alias so it stays clear which is which.
  public func rename(_ session: SyncSession, to newName: String) {
    let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
    let identifier = session.identifier
    if trimmed.isEmpty {
      sessionAliases.removeValue(forKey: identifier)
    } else {
      sessionAliases[identifier] = trimmed
    }
    if let index = syncSessions.firstIndex(where: { $0.identifier == identifier }) {
      syncSessions[index].localAlias = trimmed.isEmpty ? nil : trimmed
    }
    persistLocalState()
    notify(
      trimmed.isEmpty ? "Reset the name of “\(session.daemonName)”" : "Renamed to “\(trimmed)”")
  }

  /// Removes the local display name of a session.
  public func clearRename(_ session: SyncSession) {
    rename(session, to: "")
  }

  // MARK: Editing

  /// Opens the new-session sheet in its create mode.
  public func beginCreateSession() {
    draft = SessionDraft()
    showAdvancedOptions = false
    duplicateWarning = nil
    resetSheetOperation()
    activeSheet = .newSession
  }

  /// Opens the edit sheet for a live session.
  public func beginEdit(_ session: SyncSession) {
    selectedSyncID = session.identifier
    draft = SessionDraft(session: session)
    showAdvancedOptions = false
    duplicateWarning = nil
    resetSheetOperation()
    activeSheet = .edit(session)
  }

  /// Opens the edit sheet for an archived session.
  public func beginEdit(_ archived: ArchivedSession) {
    selectedArchivedID = archived.identifier
    draft = SessionDraft(archived: archived)
    showAdvancedOptions = false
    duplicateWarning = nil
    resetSheetOperation()
    activeSheet = .editArchived(archived)
  }

  /// Opens the port-forwarding sheet in its create mode.
  public func beginCreateForward() {
    forwardingDraft = ForwardingDraft()
    showForwardAdvanced = false
    duplicateWarning = nil
    resetSheetOperation()
    activeSheet = .newForward
  }

  /// Opens the port-forwarding sheet for a live session.
  public func beginEditForward(_ session: ForwardingSession) {
    selectedForwardID = session.identifier
    forwardingDraft = ForwardingDraft(session: session)
    showForwardAdvanced = false
    duplicateWarning = nil
    resetSheetOperation()
    activeSheet = .editForward(session)
  }

  /// Applies edited settings by recreating the session.
  ///
  /// Mutagen has no `sync set` command, so a changed endpoint, mode, ignore
  /// list or name can only be applied by terminating the session and creating
  /// it again. If the new configuration is rejected the old one is recreated,
  /// so a typo never leaves the user without a session.
  public func applyEdit(_ session: SyncSession, draft: SessionDraft) {
    guard draft.isValid else {
      notify("Enter a path for both endpoints", isError: true)
      return
    }
    if let message = syncDuplicateMessage(for: draft, excluding: session.identifier) {
      duplicateWarning = message
      notify(message, isError: true)
      return
    }
    let trimmedName = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
    let displayName = trimmedName.isEmpty ? session.title : trimmedName

    guard isLive else {
      guard let index = syncSessions.firstIndex(where: { $0.identifier == session.identifier })
      else { return }
      syncSessions[index].name = displayName
      syncSessions[index].localAlias = nil
      syncSessions[index].alpha.path = draft.alphaPath
      syncSessions[index].beta.path = draft.betaPath
      syncSessions[index].mode = draft.mode
      syncSessions[index].settings.ignoreVCS = draft.ignoreVCS
      syncSessions[index].settings.ignorePaths = draft.ignorePaths
      resetSheetOperation()
      activeSheet = nil
      lastActionMessage = "Saved changes to “\(displayName)”"
      return
    }

    let backend = self.backend
    let oldIdentifier = session.identifier
    let oldRecipe = ArchivedSession(session: session)
    let mode = draft.mode
    let ignoreVCS = draft.ignoreVCS
    let ignorePaths = draft.ignorePaths
    let alpha = draft.alphaURL
    let beta = draft.betaURL
    let advanced = draft.effectiveAdvanced
    isSheetOperationInFlight = true
    sheetOperationError = nil

    Task { [weak self] in
      let outcome = await Task.detached(priority: .userInitiated) { () -> SessionEditOutcome in
        do {
          try backend.terminateSyncSession(oldIdentifier)
        } catch {
          // Nothing was terminated, so there is nothing to roll back.
          return SessionEditOutcome(
            identifier: nil, errorMessage: error.localizedDescription,
            restoredPrevious: true)
        }
        do {
          let identifier = try backend.createSyncSession(
            name: trimmedName,
            mode: mode.rawValue,
            ignoreVCS: ignoreVCS,
            ignorePaths: ignorePaths,
            alpha: alpha,
            beta: beta,
            advanced: advanced
          )
          return SessionEditOutcome(
            identifier: identifier, errorMessage: nil, restoredPrevious: false)
        } catch {
          // The new configuration was rejected. Put the old session back so
          // the user is not left without a working sync.
          var restored = false
          do {
            _ = try backend.createSyncSession(
              name: oldRecipe.name,
              mode: oldRecipe.mode,
              ignoreVCS: oldRecipe.ignoreVCS,
              ignorePaths: oldRecipe.ignorePaths,
              alpha: oldRecipe.alpha,
              beta: oldRecipe.beta,
              advanced: oldRecipe.advanced ?? SyncAdvancedOptions()
            )
            restored = true
          } catch {
            restored = false
          }
          return SessionEditOutcome(
            identifier: nil, errorMessage: error.localizedDescription,
            restoredPrevious: restored)
        }
      }.value
      guard let self else { return }
      if let identifier = outcome.identifier {
        self.finishSheetOperation()
        self.activeSheet = nil
        // The new session carries the name it was created with, so any local
        // alias on the old identifier is no longer needed.
        self.sessionAliases.removeValue(forKey: oldIdentifier)
        self.persistLocalState()
        self.section = .sync
        self.filter = .all
        self.selectedSyncID = identifier.isEmpty ? self.syncSessions.first?.identifier : identifier
        self.notify("Saved changes to “\(displayName)” — the session was restarted")
        self.reload()
      } else {
        var message = outcome.errorMessage ?? "The session could not be updated."
        if !outcome.restoredPrevious {
          // The daemon rejected both the new configuration and the rollback.
          // Keep the old recipe in the archive so it can be restarted by hand.
          self.archive(oldRecipe)
          message += " The previous configuration was saved to Archived."
        }
        self.finishSheetOperation(error: message)
        self.reload()
      }
    }
  }

  // MARK: Archive

  /// Puts a terminated session into the archive.
  private func archive(_ session: ArchivedSession) {
    if let index = archivedSessions.firstIndex(where: { $0.identifier == session.identifier }) {
      archivedSessions[index] = session
    } else {
      archivedSessions.insert(session, at: 0)
    }
    sessionAliases.removeValue(forKey: session.identifier)
    persistLocalState()
  }

  /// Recreates an archived session with the daemon.
  public func restore(_ archived: ArchivedSession) {
    if let message = archivedDuplicateMessage(archived) {
      notify(message, isError: true)
      return
    }
    guard isLive else {
      archivedSessions.removeAll { $0.identifier == archived.identifier }
      persistLocalState()
      return
    }
    let backend = self.backend
    Task { [weak self] in
      let result = await Task.detached(priority: .userInitiated) {
        Result {
          try backend.createSyncSession(
            name: archived.name,
            mode: archived.mode,
            ignoreVCS: archived.ignoreVCS,
            ignorePaths: archived.ignorePaths,
            alpha: archived.alpha,
            beta: archived.beta,
            advanced: archived.advanced ?? SyncAdvancedOptions()
          )
        }
      }.value
      guard let self else { return }
      switch result {
      case .success(let identifier):
        self.archivedSessions.removeAll { $0.identifier == archived.identifier }
        self.persistLocalState()
        self.section = .sync
        self.filter = .all
        self.selectedSyncID = identifier.isEmpty ? self.syncSessions.first?.identifier : identifier
        self.notify("Restarted “\(archived.name)”")
        self.reload()
      case .failure(let error):
        self.notify(Self.message(for: error), isError: true)
      }
    }
  }

  /// Removes an archived session for good.
  public func deleteArchived(_ archived: ArchivedSession) {
    archivedSessions.removeAll { $0.identifier == archived.identifier }
    if selectedArchivedID == archived.identifier {
      selectedArchivedID = firstArchiveSelectionID()
    }
    persistLocalState()
    notify("Deleted “\(archived.name)” from the archive")
  }

  /// Unregisters a project from the app without deleting its YAML on disk.
  public func removeProject(_ project: MutagenProject) {
    let path = project.configurationPath.map { ($0 as NSString).standardizingPath }
    let directory = (project.path as NSString).standardizingPath
    if let path {
      projectConfigurationPaths.removeAll { ($0 as NSString).standardizingPath == path }
    }
    let stillHasConfigInDirectory = projectConfigurationPaths.contains {
      (($0 as NSString).deletingLastPathComponent as NSString).standardizingPath == directory
    }
    if !stillHasConfigInDirectory {
      projectDirectories.removeAll { ($0 as NSString).standardizingPath == directory }
    }
    projects.removeAll { $0.id == project.id }
    if selectedProjectID == project.id || selectedProjectID == path {
      selectedProjectID = projects.first?.id
    }
    persistLocalState()
    notify("Removed “\(project.name)” from the app (YAML left on disk)")
  }

  /// Replaces the saved configuration of an archived session.
  ///
  /// Nothing is running yet, so the change only rewrites the recipe kept on
  /// disk; the next restart uses the new values.
  public func updateArchived(_ archived: ArchivedSession, draft: SessionDraft) {
    let trimmed = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
    let updated = ArchivedSession(
      identifier: archived.identifier,
      name: trimmed.isEmpty ? archived.name : trimmed,
      alpha: draft.alphaURL,
      beta: draft.betaURL,
      mode: draft.mode.rawValue,
      ignorePaths: draft.ignorePaths,
      ignoreVCS: draft.ignoreVCS,
      advanced: draft.effectiveAdvanced,
      archivedAt: archived.archivedAt
    )
    if let index = archivedSessions.firstIndex(where: { $0.identifier == archived.identifier }) {
      archivedSessions[index] = updated
    }
    persistLocalState()
    notify("Updated “\(updated.name)”")
  }

  public func flush(_ session: SyncSession) {
    guard isLive else {
      guard let index = syncSessions.firstIndex(where: { $0.identifier == session.identifier })
      else { return }
      syncSessions[index].status = .transitioning
      lastActionMessage = "Flushing changes for “\(session.title)”"
      return
    }
    perform(successMessage: "Flushing changes for “\(session.title)”") { backend in
      try backend.flushSyncSession(session.identifier)
    }
  }

  public func reset(_ session: SyncSession) {
    guard isLive else {
      guard let index = syncSessions.firstIndex(where: { $0.identifier == session.identifier })
      else { return }
      syncSessions[index].successfulCycles = 0
      syncSessions[index].conflicts = []
      syncSessions[index].lastError = nil
      lastActionMessage = "Reset “\(session.title)”"
      return
    }
    perform(successMessage: "Reset “\(session.title)”") { backend in
      try backend.resetSyncSession(session.identifier)
    }
  }

  // MARK: Duplicate checks

  private func resetSheetOperation() {
    sheetOperationError = nil
    isSheetOperationInFlight = false
  }

  private func finishSheetOperation(error: String? = nil) {
    isSheetOperationInFlight = false
    sheetOperationError = error
    if let error {
      notify(error, isError: true)
    }
  }

  /// Returns a warning when a draft would duplicate a live sync session.
  public func syncDuplicateMessage(
    for draft: SessionDraft,
    excluding identifier: String? = nil
  ) -> String? {
    DuplicateCheck.syncDuplicateMessage(
      name: draft.name,
      alpha: draft.alphaURL,
      beta: draft.betaURL,
      sessions: syncSessions,
      excluding: identifier
    )
  }

  /// Returns a warning when restoring an archived session would duplicate a
  /// live session.
  public func archivedDuplicateMessage(_ archived: ArchivedSession) -> String? {
    DuplicateCheck.archivedDuplicateMessage(archived, sessions: syncSessions)
  }

  /// Returns a warning when a draft would duplicate a live port forward.
  public func forwardingDuplicateMessage(
    for draft: ForwardingDraft,
    excluding identifier: String? = nil
  ) -> String? {
    DuplicateCheck.forwardingDuplicateMessage(
      name: draft.name,
      source: draft.source.url,
      destination: draft.destination.url,
      sessions: forwardingSessions,
      excluding: identifier
    )
  }

  /// Returns a warning when a project would be created in a known folder.
  public func projectDuplicateMessage(for draft: ProjectDraft) -> String? {
    DuplicateCheck.projectDuplicateMessage(
      directory: draft.expandedDirectory,
      configurationPath: draft.configurationPath,
      projects: projects,
      registeredDirectories: projectDirectories,
      registeredConfigurationPaths: projectConfigurationPaths
    )
  }

  public func createSession(from draft: SessionDraft) {
    if let message = syncDuplicateMessage(for: draft) {
      duplicateWarning = message
      notify(message, isError: true)
      return
    }
    guard isLive else {
      let alpha = SyncEndpoint(
        transport: draft.alphaProtocol,
        user: draft.alphaUser.isEmpty ? nil : draft.alphaUser,
        host: draft.alphaHost.isEmpty ? nil : draft.alphaHost,
        port: UInt16(draft.alphaPort),
        path: draft.alphaPath,
        connected: false
      )
      let beta = SyncEndpoint(
        transport: draft.betaProtocol,
        user: draft.betaUser.isEmpty ? nil : draft.betaUser,
        host: draft.betaHost.isEmpty ? nil : draft.betaHost,
        port: UInt16(draft.betaPort),
        path: draft.betaPath,
        connected: false
      )
      let session = SyncSession(
        identifier: String(UUID().uuidString.replacingOccurrences(of: "-", with: "").prefix(20)),
        name: draft.name.isEmpty ? "Untitled Session" : draft.name,
        paused: false,
        status: .connectingAlpha,
        alpha: alpha,
        beta: beta,
        mode: draft.mode,
        creationTime: ISO8601DateFormatter().string(from: Date()),
        creatingVersion: daemon.version,
        settings: SyncSettings(
          ignorePaths: draft.ignorePaths, ignoreVCS: draft.ignoreVCS)
      )
      syncSessions.insert(session, at: 0)
      selectedSyncID = session.identifier
      section = .sync
      filter = .all
      resetSheetOperation()
      activeSheet = nil
      lastActionMessage = "Created “\(session.title)”"
      return
    }
    let backend = self.backend
    let displayName = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
    let mode = draft.mode
    let ignoreVCS = draft.ignoreVCS
    let ignorePaths = draft.ignorePaths
    let alpha = draft.alphaURL
    let beta = draft.betaURL
    let advanced = draft.effectiveAdvanced
    isSheetOperationInFlight = true
    sheetOperationError = nil
    Task { [weak self] in
      let result = await Task.detached(priority: .userInitiated) {
        Result {
          try backend.createSyncSession(
            name: displayName,
            mode: mode.rawValue,
            ignoreVCS: ignoreVCS,
            ignorePaths: ignorePaths,
            alpha: alpha,
            beta: beta,
            advanced: advanced
          )
        }
      }.value
      guard let self else { return }
      switch result {
      case .success(let identifier):
        self.finishSheetOperation()
        self.activeSheet = nil
        self.section = .sync
        self.filter = .all
        if !identifier.isEmpty {
          self.selectedSyncID = identifier
        }
        self.notify("Created “\(displayName.isEmpty ? "sync session" : displayName)”")
        self.reload()
      case .failure(let error):
        self.finishSheetOperation(error: Self.message(for: error))
      }
    }
  }

  public func togglePause(_ session: ForwardingSession) {
    guard isLive else {
      guard
        let index = forwardingSessions.firstIndex(where: { $0.identifier == session.identifier })
      else { return }
      forwardingSessions[index].paused.toggle()
      forwardingSessions[index].status =
        forwardingSessions[index].paused ? .disconnected : .connectingSource
      lastActionMessage =
        forwardingSessions[index].paused
        ? "Paused “\(session.title)”"
        : "Resumed “\(session.title)”"
      return
    }
    let wasPaused = session.paused
    perform(successMessage: wasPaused ? "Resumed “\(session.title)”" : "Paused “\(session.title)”")
    {
      backend in
      if wasPaused {
        try backend.resumeForwardingSession(session.identifier)
      } else {
        try backend.pauseForwardingSession(session.identifier)
      }
    }
  }

  public func terminate(_ session: ForwardingSession) {
    let archive = ArchivedForwardingSession(session: session)
    guard isLive else {
      forwardingSessions.removeAll { $0.identifier == session.identifier }
      archiveForward(archive)
      if selectedForwardID == session.identifier {
        selectedForwardID = forwardingSessions.first?.identifier
      }
      lastActionMessage = "Terminated “\(session.title)” — moved to the archive"
      return
    }
    perform(
      successMessage: "Terminated “\(session.title)” — moved to the archive",
      onSuccess: { self.archiveForward(archive) }
    ) { backend in
      try backend.terminateForwardingSession(session.identifier)
    }
  }

  /// Puts a terminated port forward into the archive.
  private func archiveForward(_ session: ArchivedForwardingSession) {
    if let index = archivedForwards.firstIndex(where: { $0.identifier == session.identifier }) {
      archivedForwards[index] = session
    } else {
      archivedForwards.insert(session, at: 0)
    }
    persistLocalState()
  }

  /// Recreates an archived port forward with the daemon.
  public func restoreForward(_ archived: ArchivedForwardingSession) {
    let draft = archived.restoreDraft
    if let message = forwardingDuplicateMessage(for: draft) {
      notify(message, isError: true)
      return
    }
    guard isLive else {
      archivedForwards.removeAll { $0.identifier == archived.identifier }
      if selectedArchivedID == archived.archiveEntryID {
        selectedArchivedID = firstArchiveSelectionID()
      }
      createForwarding(from: draft)
      return
    }
    perform(
      successMessage: "Restarted “\(archived.name)”",
      onSuccess: {
        self.archivedForwards.removeAll { $0.identifier == archived.identifier }
        if self.selectedArchivedID == archived.archiveEntryID {
          self.selectedArchivedID = self.firstArchiveSelectionID()
        }
        self.persistLocalState()
        self.section = .forwarding
      }
    ) { backend in
      _ = try backend.createForwardingSession(from: draft)
    }
  }

  /// Removes an archived port forward for good.
  public func deleteArchivedForward(_ archived: ArchivedForwardingSession) {
    archivedForwards.removeAll { $0.identifier == archived.identifier }
    if selectedArchivedID == archived.archiveEntryID {
      selectedArchivedID = firstArchiveSelectionID()
    }
    persistLocalState()
    notify("Deleted “\(archived.name)” from the archive")
  }

  private func firstArchiveSelectionID() -> String? {
    if let sync = archivedSessions.first { return sync.identifier }
    return archivedForwards.first?.archiveEntryID
  }

  // MARK: Forwarding editing

  private func fixtureEndpoint(from draft: ForwardingEndpointDraft) -> ForwardingEndpoint {
    let trimmedUser = draft.user.trimmingCharacters(in: .whitespaces)
    let trimmedHost = draft.host.trimmingCharacters(in: .whitespaces)
    return ForwardingEndpoint(
      transport: draft.transport,
      user: trimmedUser.isEmpty ? nil : trimmedUser,
      host: trimmedHost.isEmpty ? nil : trimmedHost,
      port: UInt16(draft.port),
      endpoint: "\(draft.forwardingProtocol):\(draft.address.trimmingCharacters(in: .whitespaces))",
      connected: true
    )
  }

  public func createForwarding(from draft: ForwardingDraft) {
    guard draft.isValid else {
      notify("Enter a valid source and destination", isError: true)
      return
    }
    if let message = forwardingDuplicateMessage(for: draft) {
      duplicateWarning = message
      notify(message, isError: true)
      return
    }
    let trimmedName = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
    let displayName = trimmedName.isEmpty ? "port forward" : trimmedName
    guard isLive else {
      let session = ForwardingSession(
        identifier: "fwd_\(UUID().uuidString.replacingOccurrences(of: "-", with: "").prefix(20))",
        name: trimmedName.isEmpty ? "New Forward" : trimmedName,
        labels: draft.parsedLabels,
        paused: draft.paused,
        status: .forwarding,
        source: fixtureEndpoint(from: draft.source),
        destination: fixtureEndpoint(from: draft.destination)
      )
      forwardingSessions.insert(session, at: 0)
      selectedForwardID = session.identifier
      section = .forwarding
      resetSheetOperation()
      activeSheet = nil
      lastActionMessage = "Created “\(session.title)”"
      return
    }
    let backend = self.backend
    isSheetOperationInFlight = true
    sheetOperationError = nil
    Task { [weak self] in
      let result = await Task.detached(priority: .userInitiated) {
        Result { try backend.createForwardingSession(from: draft) }
      }.value
      guard let self else { return }
      switch result {
      case .success(let identifier):
        self.finishSheetOperation()
        self.activeSheet = nil
        self.section = .forwarding
        if !identifier.isEmpty { self.selectedForwardID = identifier }
        self.notify("Created “\(displayName)”")
        self.reload()
      case .failure(let error):
        self.finishSheetOperation(error: Self.message(for: error))
      }
    }
  }

  public func applyForwardEdit(_ session: ForwardingSession, draft: ForwardingDraft) {
    guard draft.isValid else {
      notify("Enter a valid source and destination", isError: true)
      return
    }
    if let message = forwardingDuplicateMessage(for: draft, excluding: session.identifier) {
      duplicateWarning = message
      notify(message, isError: true)
      return
    }
    let trimmedName = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
    let displayName = trimmedName.isEmpty ? session.title : trimmedName
    guard isLive else {
      guard
        let index = forwardingSessions.firstIndex(where: { $0.identifier == session.identifier })
      else { return }
      forwardingSessions[index].name = displayName
      forwardingSessions[index].labels = draft.parsedLabels
      forwardingSessions[index].paused = draft.paused
      forwardingSessions[index].source = fixtureEndpoint(from: draft.source)
      forwardingSessions[index].destination = fixtureEndpoint(from: draft.destination)
      resetSheetOperation()
      activeSheet = nil
      lastActionMessage = "Saved changes to “\(displayName)”"
      return
    }

    let backend = self.backend
    let oldIdentifier = session.identifier
    let oldRecipe = ForwardingDraft(session: session)
    isSheetOperationInFlight = true
    sheetOperationError = nil

    Task { [weak self] in
      let outcome = await Task.detached(priority: .userInitiated) { () -> SessionEditOutcome in
        do {
          try backend.terminateForwardingSession(oldIdentifier)
        } catch {
          return SessionEditOutcome(
            identifier: nil, errorMessage: error.localizedDescription, restoredPrevious: true)
        }
        do {
          let identifier = try backend.createForwardingSession(from: draft)
          return SessionEditOutcome(
            identifier: identifier, errorMessage: nil, restoredPrevious: false)
        } catch {
          var restored = false
          do {
            _ = try backend.createForwardingSession(from: oldRecipe)
            restored = true
          } catch {
            restored = false
          }
          return SessionEditOutcome(
            identifier: nil, errorMessage: error.localizedDescription,
            restoredPrevious: restored)
        }
      }.value
      guard let self else { return }
      if let identifier = outcome.identifier {
        self.finishSheetOperation()
        self.activeSheet = nil
        self.section = .forwarding
        if !identifier.isEmpty { self.selectedForwardID = identifier }
        self.notify("Saved changes to “\(displayName)” — the forward was restarted")
        self.reload()
      } else {
        self.finishSheetOperation(
          error: outcome.errorMessage ?? "The port forward could not be updated.")
        self.reload()
      }
    }
  }

  // MARK: Projects

  public func beginCreateProject() {
    projectDraft = ProjectDraft()
    duplicateWarning = nil
    resetSheetOperation()
    activeSheet = .newProject
  }

  public func beginEditProject(_ project: MutagenProject) {
    activeSheet = .editProject(project)
  }

  /// Registers a directory that already contains a project YAML.
  ///
  /// Prefers `mutagen.yml`; otherwise accepts a single `*.yml` / `*.yaml` so
  /// custom `-f` layouts can be added without Locate YAML.
  public func addProjectDirectory(_ path: String) {
    let directory = (path as NSString).expandingTildeInPath
    guard let configuration = Self.preferredConfiguration(in: directory) else {
      notify(
        "No mutagen.yml (or single .yml/.yaml) was found in \(directory).",
        isError: true)
      return
    }
    registerProjectConfigurationPath(configuration)
    activeSheet = nil
    section = .projects
    selectedProjectID = configuration
    notify("Added the project in \((directory as NSString).lastPathComponent)")
    reload()
  }

  /// Attaches an arbitrary project YAML (including custom `-f` names) so actions
  /// like Terminate can pass `--project-file` regardless of where the file lives.
  public func attachProjectConfiguration(_ project: MutagenProject, configurationPath: String) {
    let path = (configurationPath as NSString).standardizingPath
    guard FileManager.default.isReadableFile(atPath: path) else {
      notify("Could not read \(path).", isError: true)
      return
    }
    let lockText = (try? String(contentsOfFile: path + ".lock", encoding: .utf8))?
      .trimmingCharacters(in: .whitespacesAndNewlines)
    if let identifier = project.identifier, let lockText, !lockText.isEmpty,
      lockText != identifier
    {
      notify(
        "That YAML’s lock file belongs to a different project (\(lockText)).",
        isError: true)
      return
    }
    registerProjectConfigurationPath(path)
    section = .projects
    selectedProjectID = path
    notify("Linked \((path as NSString).lastPathComponent)")
    reload()
  }

  /// Picks `mutagen.yml`, otherwise the sole YAML file in a directory.
  private static func preferredConfiguration(in directory: String) -> String? {
    let mutagenYml = (directory as NSString).appendingPathComponent(
      ProjectDiscovery.configurationFileName)
    if FileManager.default.fileExists(atPath: mutagenYml) {
      return (mutagenYml as NSString).standardizingPath
    }
    let url = URL(fileURLWithPath: directory)
    guard
      let contents = try? FileManager.default.contentsOfDirectory(
        at: url, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])
    else { return nil }
    let yamlFiles = contents.filter {
      let name = $0.lastPathComponent.lowercased()
      return name.hasSuffix(".yml") || name.hasSuffix(".yaml")
    }
    guard yamlFiles.count == 1 else { return nil }
    return yamlFiles[0].standardizedFileURL.path
  }

  @discardableResult
  public func createProject(from draft: ProjectDraft) -> Bool {
    guard draft.isValid else {
      notify("Choose a folder and fill in the required session fields.", isError: true)
      return false
    }
    if let message = projectDuplicateMessage(for: draft) {
      duplicateWarning = message
      notify(message, isError: true)
      return false
    }
    let path: String
    do {
      path = try draft.write()
    } catch {
      notify(Self.message(for: error), isError: true)
      return false
    }
    projectStartNoGlobalConfiguration = draft.noGlobalConfiguration
    registerProjectConfigurationPath(path)
    activeSheet = nil
    section = .projects
    selectedProjectID = path

    guard isLive else {
      let project = MutagenProject(
        id: path,
        name: draft.displayName,
        path: draft.expandedDirectory,
        syncCount: draft.includeSync ? 1 : 0,
        forwardCount: draft.includeForward ? 1 : 0,
        lastRun: ISO8601DateFormatter().string(from: Date()),
        identifier: draft.startAfterCreate ? "proj_demo" : nil,
        configurationPath: path,
        isRunning: draft.startAfterCreate,
        configurationText: draft.yaml
      )
      projects.insert(project, at: 0)
      notify("Created “\(draft.displayName)”")
      return true
    }

    guard draft.startAfterCreate else {
      notify("Created “\(draft.displayName)”")
      reload()
      return true
    }

    let backend = self.backend
    Task { [weak self] in
      let result = await Task.detached(priority: .userInitiated) {
        Result {
          try backend.startProject(
            configurationPath: path,
            noGlobalConfiguration: draft.noGlobalConfiguration)
        }
      }.value
      guard let self else { return }
      switch result {
      case .success:
        self.notify("Created and started “\(draft.displayName)”")
      case .failure(let error):
        self.notify(
          "Created “\(draft.displayName)”, but starting it failed: \(Self.message(for: error))",
          isError: true)
      }
      self.reload()
    }
    return true
  }

  public func startProject(_ project: MutagenProject) {
    let noGlobalConfiguration = projectStartNoGlobalConfiguration
    performProject(project, success: "Started “\(project.name)”", running: true) {
      backend, path in
      try backend.startProject(
        configurationPath: path,
        noGlobalConfiguration: noGlobalConfiguration)
    }
  }

  public func restartProject(_ project: MutagenProject) {
    let noGlobalConfiguration = projectStartNoGlobalConfiguration
    performProject(project, success: "Restarted “\(project.name)”", running: true) {
      backend, path in
      if project.isRunning {
        try backend.terminateProject(configurationPath: path)
      }
      try backend.startProject(
        configurationPath: path,
        noGlobalConfiguration: noGlobalConfiguration)
    }
  }

  public func terminateProject(_ project: MutagenProject) {
    performProject(project, success: "Terminated “\(project.name)”", running: false) {
      backend, path in
      try backend.terminateProject(configurationPath: path)
    }
  }

  public func pauseProject(_ project: MutagenProject) {
    performProject(project, success: "Paused “\(project.name)”") { backend, path in
      try backend.pauseProject(configurationPath: path)
    }
  }

  public func resumeProject(_ project: MutagenProject) {
    performProject(project, success: "Resumed “\(project.name)”") { backend, path in
      try backend.resumeProject(configurationPath: path)
    }
  }

  public func flushProject(_ project: MutagenProject) {
    performProject(project, success: "Flushed “\(project.name)”") { backend, path in
      try backend.flushProject(configurationPath: path)
    }
  }

  public func resetProject(_ project: MutagenProject) {
    performProject(project, success: "Reset “\(project.name)”") { backend, path in
      try backend.resetProject(configurationPath: path)
    }
  }

  public func runProjectCommand(_ project: MutagenProject, command: String) {
    let trimmed = command.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else {
      notify("Enter a command name declared in mutagen.yml.", isError: true)
      return
    }
    performProject(project, success: "Ran “\(trimmed)” in “\(project.name)”") {
      backend, path in
      try backend.runProjectCommand(configurationPath: path, command: trimmed)
    }
  }

  /// Replaces a project's YAML file.
  @discardableResult
  public func updateProjectYAML(_ project: MutagenProject, text: String) -> Bool {
    guard let path = project.configurationPath else {
      notify("This project has no editable configuration file.", isError: true)
      return false
    }
    do {
      try text.write(toFile: path, atomically: true, encoding: .utf8)
    } catch {
      notify(error.localizedDescription, isError: true)
      return false
    }
    notify("Saved \(project.name)/mutagen.yml")
    reload()
    return true
  }

  private func performProject(
    _ project: MutagenProject,
    success: String,
    running: Bool? = nil,
    _ action: @escaping @Sendable (MutagenBackend, String) throws -> Void
  ) {
    let knownPath = project.configurationPath
    let identifier = project.identifier
    let roots = ProjectDiscovery.defaultSearchRoots + projectDirectories
    let projectID = project.id

    guard isLive else {
      guard knownPath != nil || identifier != nil else {
        notify(
          "This project has no configuration file. Use Locate YAML to link the file passed to mutagen project start -f.",
          isError: true)
        return
      }
      if let knownPath {
        registerProjectConfigurationPath(knownPath)
      }
      if let running, let index = projects.firstIndex(where: { $0.id == projectID }) {
        projects[index].isRunning = running
        if running, projects[index].identifier == nil {
          projects[index].identifier = "proj_demo"
        }
      }
      notify(success)
      return
    }

    // Resolve lock files off the main actor — Spotlight can take hundreds of ms.
    Task { [weak self] in
      let resolved = await Task.detached(priority: .userInitiated) { () -> String? in
        if let knownPath { return knownPath }
        guard let identifier else { return nil }
        return ProjectDiscovery.resolveConfiguration(
          matchingIdentifier: identifier,
          searchRoots: roots
        )?.configurationPath
      }.value

      guard let self else { return }
      guard let path = resolved else {
        self.notify(
          "This project has no configuration file. Use Locate YAML to choose the file passed to mutagen project start -f.",
          isError: true)
        return
      }
      self.registerProjectConfigurationPath(path)
      self.perform(successMessage: success) { backend in
        try action(backend, path)
      }
    }
  }
}
