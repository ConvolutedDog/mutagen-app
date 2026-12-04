import Foundation
import MutagenCore

@MainActor
func checkAppStore(_ checks: CheckRunner) {
  func makeStore() -> AppStore {
    let url = FileManager.default.temporaryDirectory
      .appendingPathComponent("mutagen-store-\(UUID().uuidString).json")
    return AppStore(
      archivedSessions: Fixtures.archivedSessions,
      dataSource: .fixtures,
      localStore: LocalStore(url: url),
      autoLoad: false,
      autoRefresh: false
    )
  }

  checks.test("fixture store is not treated as missing Mutagen") {
    let store = makeStore()
    try checks.expect(!store.isMutagenMissing, "fixtures are not a missing-CLI state")
  }

  checks.test("menu bar presentation flag pauses background refresh path") {
    let store = makeStore()
    store.isMenuBarMenuPresented = true
    try checks.expect(store.isMenuBarMenuPresented, "menu open flag sticks")
    store.isMenuBarMenuPresented = false
    try checks.expect(!store.isMenuBarMenuPresented, "menu close clears flag")
  }

  checks.test("create session adds and selects it") {
    let store = makeStore()
    var draft = SessionDraft()
    draft.name = "unit-test"
    draft.alphaPath = "/tmp/alpha"
    draft.betaPath = "/tmp/beta"
    draft.betaProtocol = .local
    store.createSession(from: draft)

    try checks.equal(store.syncSessions.first?.title, "unit-test", "new session title")
    try checks.equal(
      store.selectedSyncID, store.syncSessions.first?.identifier, "selection")
    try checks.equal(
      store.syncSessions.first?.settings.ignoreVCS, draft.ignoreVCS, "ignore VCS")
    try checks.expect(!store.isSheetOperationInFlight, "operation finished")
    try checks.expect(store.sheetOperationError == nil, "no operation error")
    try checks.expect(store.activeSheet == nil, "sheet closed")
  }

  checks.test("terminate archives the session") {
    let store = makeStore()
    let session = try checks.require(store.syncSessions.first, "missing fixture session")
    let count = store.syncSessions.count
    store.terminate(session)

    try checks.equal(store.syncSessions.count, count - 1, "session count")
    try checks.expect(
      store.archivedSessions.contains { $0.name == session.title },
      "archive should contain the session")
  }

  checks.test("terminate archives the port forward") {
    let store = makeStore()
    let session = try checks.require(store.forwardingSessions.first, "missing fixture forward")
    let count = store.forwardingSessions.count
    store.terminate(session)

    try checks.equal(store.forwardingSessions.count, count - 1, "forward count")
    try checks.expect(
      store.archivedForwards.contains { $0.name == session.title },
      "archive should contain the forward")
  }

  checks.test("remove project unregisters without deleting YAML") {
    let store = makeStore()
    let root = FileManager.default.temporaryDirectory
      .appendingPathComponent("mutagen-project-remove-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: root) }
    var draft = ProjectDraft()
    draft.directory = root.path
    draft.alphaURL = root.appendingPathComponent("alpha").path
    draft.betaURL = root.appendingPathComponent("beta").path
    draft.startAfterCreate = false
    store.createProject(from: draft)
    let configuration = (root.appendingPathComponent("mutagen.yml").path as NSString)
      .standardizingPath
    let project = try checks.require(
      store.projects.first { $0.configurationPath == configuration },
      "created project")

    store.removeProject(project)

    try checks.expect(
      !store.projects.contains { $0.configurationPath == configuration },
      "project removed from list")
    try checks.expect(
      !store.projectConfigurationPaths.contains(where: {
        ($0 as NSString).standardizingPath == configuration
      }),
      "configuration unregistered")
    try checks.expect(
      FileManager.default.fileExists(atPath: configuration),
      "YAML left on disk")
  }

  checks.test("archived session can be edited") {
    let store = makeStore()
    let archived = try checks.require(store.archivedSessions.first, "missing archive")
    var draft = SessionDraft(archived: archived)
    draft.name = "edited-archive"
    draft.ignore = "build, node_modules"
    store.updateArchived(archived, draft: draft)

    let updated = try checks.require(
      store.archivedSessions.first { $0.identifier == archived.identifier },
      "missing updated archive")
    try checks.equal(updated.name, "edited-archive", "name")
    try checks.equal(updated.ignorePaths, ["build", "node_modules"], "ignore paths")
  }

  checks.test("duplicate session create is blocked") {
    let store = makeStore()
    let session = try checks.require(store.syncSessions.first, "missing fixture session")
    let count = store.syncSessions.count
    let draft = SessionDraft(session: session)
    store.createSession(from: draft)

    try checks.equal(store.syncSessions.count, count, "session count stays the same")
    try checks.expect(store.duplicateWarning != nil, "duplicate warning is set")
  }

  checks.test("duplicate forwarding create is blocked") {
    let store = makeStore()
    let session = try checks.require(
      store.forwardingSessions.first, "missing fixture forward")
    let count = store.forwardingSessions.count
    store.createForwarding(from: ForwardingDraft(session: session))

    try checks.equal(store.forwardingSessions.count, count, "forward count stays the same")
    try checks.expect(store.duplicateWarning != nil, "duplicate warning is set")
  }

  checks.test("duplicate restore is blocked") {
    let store = makeStore()
    let archived = try checks.require(store.archivedSessions.first, "missing archive")
    let existing = SyncSession(
      identifier: "sync_existing",
      name: archived.name,
      status: .watching,
      alpha: SyncEndpoint(
        transport: .local, path: archived.alpha, connected: true),
      beta: SyncEndpoint(
        transport: .local, path: archived.beta, connected: true)
    )
    store.syncSessions.append(existing)
    let count = store.syncSessions.count
    store.restore(archived)

    try checks.equal(store.syncSessions.count, count, "session count stays the same")
    try checks.expect(
      store.archivedSessions.contains { $0.identifier == archived.identifier },
      "archive entry is kept")
  }

  checks.test("opening the create sheet clears the duplicate warning") {
    let store = makeStore()
    store.duplicateWarning = "stale"
    store.sheetOperationError = "old error"
    store.isSheetOperationInFlight = true
    store.beginCreateSession()
    try checks.expect(store.duplicateWarning == nil, "warning was cleared")
    try checks.expect(store.sheetOperationError == nil, "operation error was cleared")
    try checks.expect(!store.isSheetOperationInFlight, "operation flag was cleared")
  }

  checks.test("editing a session excludes itself from duplicate checks") {
    let store = makeStore()
    let session = try checks.require(store.syncSessions.first, "missing fixture session")
    let draft = SessionDraft(session: session)
    let message = store.syncDuplicateMessage(
      for: draft, excluding: session.identifier)
    try checks.expect(message == nil, "self is not a duplicate")
  }

  checks.test("create forwarding adds and selects it") {
    let store = makeStore()
    var draft = ForwardingDraft()
    draft.name = "unit-forward"
    draft.source = ForwardingEndpointDraft(
      transport: .local, address: "localhost:18080")
    draft.destination = ForwardingEndpointDraft(
      transport: .ssh, address: "localhost:80", user: "deploy",
      host: "example.com", port: "22")
    let count = store.forwardingSessions.count
    store.createForwarding(from: draft)

    try checks.equal(store.forwardingSessions.count, count + 1, "forward count")
    try checks.equal(
      store.forwardingSessions.first?.title, "unit-forward", "forward title")
    try checks.equal(
      store.selectedForwardID, store.forwardingSessions.first?.identifier, "selection")
    try checks.expect(!store.isSheetOperationInFlight, "operation finished")
    try checks.expect(store.sheetOperationError == nil, "no operation error")
    try checks.expect(store.activeSheet == nil, "sheet closed")
  }

  checks.test("create project writes mutagen.yml and registers the folder") {
    let store = makeStore()
    let root = FileManager.default.temporaryDirectory
      .appendingPathComponent("mutagen-project-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: root) }
    var draft = ProjectDraft()
    draft.directory = root.path
    draft.alphaURL = root.appendingPathComponent("alpha").path
    draft.betaURL = root.appendingPathComponent("beta").path
    draft.startAfterCreate = false
    let projectCount = store.projects.count

    store.createProject(from: draft)

    let configuration = root.appendingPathComponent("mutagen.yml").path
    try checks.expect(
      FileManager.default.fileExists(atPath: configuration), "mutagen.yml exists")
    try checks.expect(
      store.projectDirectories.contains(
        (root.path as NSString).standardizingPath),
      "folder is registered")
    try checks.equal(store.projects.count, projectCount + 1, "project count")
    try checks.equal(store.selectedProjectID, configuration, "selection")
  }

  checks.test("duplicate project create is blocked") {
    let store = makeStore()
    let root = FileManager.default.temporaryDirectory
      .appendingPathComponent("mutagen-project-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: root) }
    var draft = ProjectDraft()
    draft.directory = root.path
    draft.alphaURL = root.appendingPathComponent("alpha").path
    draft.betaURL = root.appendingPathComponent("beta").path
    draft.startAfterCreate = false
    store.createProject(from: draft)
    let count = store.projects.count

    store.createProject(from: draft)

    try checks.equal(store.projects.count, count, "project count stays the same")
    try checks.expect(store.duplicateWarning != nil, "duplicate warning is set")
  }
}
