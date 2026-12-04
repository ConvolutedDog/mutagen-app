import Foundation
import MutagenCore

func checkProjects(_ checks: CheckRunner) {
  checks.test("project draft generates valid YAML") {
    var draft = ProjectDraft()
    draft.directory = "/tmp/example-project"
    draft.alphaURL = "/tmp/example-project/alpha"
    draft.betaURL = "deploy@example.com:/srv/alpha"
    draft.mode = .twoWayResolved
    draft.ignore = "node_modules, *.log"
    draft.includeForward = true
    draft.forwardSource = "tcp:localhost:5432"
    draft.forwardDestination = "deploy@example.com:tcp:localhost:5432"
    let yaml = draft.yaml
    try checks.expect(yaml.contains("sync:"), "sync section")
    try checks.expect(yaml.contains("    mode: \"two-way-resolved\""), "mode")
    try checks.expect(yaml.contains("        - \"node_modules\""), "ignore path")
    try checks.expect(yaml.contains("forward:"), "forward section")
    try checks.expect(yaml.contains("    source: \"tcp:localhost:5432\""), "forward source")
  }

  checks.test("project draft writes a file and refuses silent overwrite") {
    let root = FileManager.default.temporaryDirectory
      .appendingPathComponent("MutagenProjectChecks-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: root) }
    var draft = ProjectDraft()
    draft.directory = root.path
    draft.alphaURL = root.appendingPathComponent("alpha").path
    draft.betaURL = root.appendingPathComponent("beta").path
    let path = try draft.write()
    try checks.expect(FileManager.default.fileExists(atPath: path), "file exists")
    try checks.expectThrows {
      _ = try draft.write()
    }
    draft.overwriteExisting = true
    _ = try draft.write()
  }

  checks.test("project discovery finds configurations and lock state") {
    let root = FileManager.default.temporaryDirectory
      .appendingPathComponent("MutagenProjectDiscovery-\(UUID().uuidString)")
    let aurora = root.appendingPathComponent("aurora")
    defer { try? FileManager.default.removeItem(at: root) }
    try FileManager.default.createDirectory(at: aurora, withIntermediateDirectories: true)
    try "sync: {}\n".write(
      to: aurora.appendingPathComponent("mutagen.yml"), atomically: true, encoding: .utf8)

    let stopped = ProjectDiscovery.discover(searchRoots: [root.path], maximumDepth: 2)
    try checks.equal(stopped.count, 1, "configuration count")
    try checks.equal(stopped[0].name, "aurora", "project name")
    try checks.equal(stopped[0].isRunning, false, "missing lock means stopped")
    try checks.equal(stopped[0].identifier, nil, "stopped identifier")

    try "proj_demo\n".write(
      to: aurora.appendingPathComponent("mutagen.yml.lock"), atomically: true, encoding: .utf8)
    let running = ProjectDiscovery.discover(searchRoots: [root.path], maximumDepth: 2)
    try checks.equal(running[0].isRunning, true, "lock means running")
    try checks.equal(running[0].identifier, "proj_demo", "running identifier")
  }

  checks.test("project discovery finds custom -f YAML names via lock files") {
    let root = FileManager.default.temporaryDirectory
      .appendingPathComponent("MutagenProjectCustomYAML-\(UUID().uuidString)")
    let folder = root.appendingPathComponent("anywhere")
    defer { try? FileManager.default.removeItem(at: root) }
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let yaml = folder.appendingPathComponent("custom-sync-test.yml")
    try "sync:\n  demo:\n    alpha: \"./a\"\n    beta: \"./b\"\n".write(
      to: yaml, atomically: true, encoding: .utf8)
    try "proj_custom_lock_id\n".write(
      to: folder.appendingPathComponent("custom-sync-test.yml.lock"),
      atomically: true,
      encoding: .utf8)

    let found = ProjectDiscovery.discover(searchRoots: [root.path], maximumDepth: 2)
    try checks.equal(found.count, 1, "custom yaml count")
    try checks.equal(
      found[0].configurationPath, yaml.standardizedFileURL.path, "custom yaml path")
    try checks.equal(found[0].identifier, "proj_custom_lock_id", "lock id")
    try checks.equal(found[0].isRunning, true, "custom yaml running")
  }

  checks.test("project discovery keeps registered -f YAML after the lock is gone") {
    let root = FileManager.default.temporaryDirectory
      .appendingPathComponent("MutagenProjectRegisteredYAML-\(UUID().uuidString)")
    let folder = root.appendingPathComponent("workspace")
    defer { try? FileManager.default.removeItem(at: root) }
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let yaml = folder.appendingPathComponent("my-sync.yml")
    try "sync: {}\n".write(to: yaml, atomically: true, encoding: .utf8)

    let withoutRegistration = ProjectDiscovery.discover(
      searchRoots: [folder.path], maximumDepth: 1)
    try checks.equal(withoutRegistration.count, 0, "custom yaml needs a lock or registration")

    let registered = ProjectDiscovery.discover(
      searchRoots: [],
      registeredConfigurationPaths: [yaml.path],
      maximumDepth: 1)
    try checks.equal(registered.count, 1, "registered yaml survives without lock")
    try checks.equal(
      registered[0].configurationPath, yaml.standardizedFileURL.path, "registered path")
    try checks.equal(registered[0].isRunning, false, "no lock means stopped")
  }

  checks.test("project catalog resolves orphans via machine-wide lock locator") {
    let root = FileManager.default.temporaryDirectory
      .appendingPathComponent("MutagenProjectOrphanResolve-\(UUID().uuidString)")
    let folder = root.appendingPathComponent("not-a-default-root")
    defer { try? FileManager.default.removeItem(at: root) }
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let yaml = folder.appendingPathComponent("custom-project.yml")
    let lock = folder.appendingPathComponent("custom-project.yml.lock")
    try "sync: {}\n".write(to: yaml, atomically: true, encoding: .utf8)
    try "proj_orphan_resolve\n".write(to: lock, atomically: true, encoding: .utf8)

    let sync = SyncSession(
      identifier: "sync_orphan",
      name: "orphan-sync",
      labels: [MutagenProjectLabel.key: "proj_orphan_resolve"],
      status: .watching,
      alpha: SyncEndpoint(transport: .local, path: "/tmp/alpha", connected: true),
      beta: SyncEndpoint(transport: .local, path: "/tmp/beta", connected: true)
    )
    // Empty search roots: resolution must come from the locator, not Downloads
    // heuristics or a directory walk.
    let projects = ProjectCatalog.build(
      configurations: [],
      syncSessions: [sync],
      forwardingSessions: [],
      orphanSearchRoots: [],
      lockLocator: FixedProjectLockLocator(paths: [lock.path])
    )
    try checks.equal(projects.count, 1, "resolved orphan count")
    try checks.equal(
      projects[0].configurationPath, yaml.standardizedFileURL.path, "resolved path")
    try checks.expect(projects[0].path != "Unknown location", "known path")
    try checks.expect(
      projects[0].configurationText?.contains("sync:") == true, "yaml text loaded")
  }

  checks.test("project lock path maps to configuration for any folder") {
    let root = FileManager.default.temporaryDirectory
      .appendingPathComponent("MutagenProjectLockMap-\(UUID().uuidString)")
    let folder = root.appendingPathComponent("random-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: root) }
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let yaml = folder.appendingPathComponent("from-cli.yml")
    let lock = folder.appendingPathComponent("from-cli.yml.lock")
    try "forward: {}\n".write(to: yaml, atomically: true, encoding: .utf8)
    try "proj_from_cli\n".write(to: lock, atomically: true, encoding: .utf8)

    let configuration = try checks.require(
      ProjectDiscovery.configuration(
        fromLockPath: lock.path, expectedIdentifier: "proj_from_cli"),
      "lock mapping")
    try checks.equal(configuration.configurationPath, yaml.standardizedFileURL.path, "yaml path")
    try checks.equal(configuration.identifier, "proj_from_cli", "identifier")
  }

  checks.test("project catalog attaches labeled sessions") {
    let configuration = MutagenProjectConfiguration(
      directory: "/tmp/aurora",
      name: "aurora",
      configurationPath: "/tmp/aurora/mutagen.yml",
      identifier: "proj_demo",
      isRunning: true,
      configurationText: "sync: {}\n"
    )
    let label = [MutagenProjectLabel.key: "proj_demo"]
    let sync = SyncSession(
      identifier: "sync_1",
      name: "aurora-code",
      labels: label,
      paused: true,
      status: .watching,
      alpha: SyncEndpoint(transport: .local, path: "/tmp/alpha", connected: true),
      beta: SyncEndpoint(transport: .local, path: "/tmp/beta", connected: true),
      creationTime: "2026-12-03T10:00:00Z"
    )
    let forward = ForwardingSession(
      identifier: "fwrd_1",
      name: "aurora-web",
      labels: label,
      paused: true,
      status: .forwarding,
      source: ForwardingEndpoint(
        transport: .local, endpoint: "tcp:localhost:8080", connected: false),
      destination: ForwardingEndpoint(
        transport: .ssh, host: "example.com", port: 22,
        endpoint: "tcp:localhost:80", connected: false)
    )

    let projects = ProjectCatalog.build(
      configurations: [configuration], syncSessions: [sync], forwardingSessions: [forward])
    try checks.equal(projects.count, 1, "project count")
    try checks.equal(projects[0].syncCount, 1, "sync count")
    try checks.equal(projects[0].forwardCount, 1, "forward count")
    try checks.equal(projects[0].sessionIdentifiers.sorted(), ["fwrd_1", "sync_1"], "identifiers")
  }

  checks.test("project catalog surfaces orphaned project sessions") {
    let sync = SyncSession(
      identifier: "sync_orphan",
      name: "orphan-sync",
      labels: [MutagenProjectLabel.key: "proj_orphan"],
      status: .watching,
      alpha: SyncEndpoint(transport: .local, path: "/tmp/alpha", connected: true),
      beta: SyncEndpoint(transport: .local, path: "/tmp/beta", connected: true)
    )
    let projects = ProjectCatalog.build(
      configurations: [], syncSessions: [sync], forwardingSessions: [])
    try checks.equal(projects.count, 1, "orphan project count")
    try checks.equal(projects[0].name, "proj_orphan", "orphan name")
    try checks.equal(projects[0].syncCount, 1, "orphan sync count")
    try checks.equal(projects[0].isRunning, true, "orphan is running")
  }
}
