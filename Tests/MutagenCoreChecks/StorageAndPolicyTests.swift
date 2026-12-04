import Foundation
import MutagenCore

func checkStorageAndPolicies(_ checks: CheckRunner) {
  checks.test("local store round-trips aliases, archive and project roots") {
    let url = FileManager.default.temporaryDirectory
      .appendingPathComponent("mutagen-local-store-\(UUID().uuidString).json")
    defer { try? FileManager.default.removeItem(at: url) }

    let archived = ArchivedSession(
      identifier: "sync_old",
      name: "old",
      alpha: "/tmp/a",
      beta: "/tmp/b",
      mode: "two-way-safe"
    )
    let archivedForward = ArchivedForwardingSession(
      identifier: "fwd_old",
      name: "old-forward",
      source: "tcp:localhost:8080",
      destination: "example.com:22:tcp:localhost:80"
    )
    let contents = LocalStore.Contents(
      aliases: ["sync_1": "Local Name"],
      archived: [archived],
      archivedForwards: [archivedForward],
      projectDirectories: ["/tmp/projects"],
      projectConfigurationPaths: ["/tmp/projects/custom.yml"]
    )
    let store = LocalStore(url: url)
    store.save(contents)
    let loaded = store.load()

    try checks.equal(loaded.aliases, ["sync_1": "Local Name"], "aliases")
    try checks.equal(loaded.archived.first?.name, "old", "archived session")
    try checks.equal(loaded.archivedForwards?.first?.name, "old-forward", "archived forward")
    try checks.equal(loaded.projectDirectories, ["/tmp/projects"], "project roots")
    try checks.equal(
      loaded.projectConfigurationPaths, ["/tmp/projects/custom.yml"], "project yaml paths")
  }

  checks.test("local store falls back to empty contents") {
    let url = FileManager.default.temporaryDirectory
      .appendingPathComponent("mutagen-local-store-\(UUID().uuidString).json")
    defer { try? FileManager.default.removeItem(at: url) }
    try "{ not json".write(to: url, atomically: true, encoding: .utf8)

    let loaded = LocalStore(url: url).load()
    try checks.expect(loaded.aliases.isEmpty, "no aliases")
    try checks.expect(loaded.archived.isEmpty, "no archive")
  }

  checks.test("data source policy accepts fixtures and defaults to live") {
    try checks.equal(
      DataSourcePolicy.resolve(environment: ["MUTAGEN_APP_DATA_SOURCE": "fixtures"]),
      .fixtures, "fixtures")
    try checks.equal(
      DataSourcePolicy.resolve(environment: ["MUTAGEN_APP_DATA_SOURCE": "SAMPLE"]),
      .fixtures, "sample synonym")
    try checks.equal(
      DataSourcePolicy.resolve(environment: ["MUTAGEN_APP_DATA_SOURCE": "live"]),
      .live, "live")
    try checks.equal(
      DataSourcePolicy.resolve(environment: [:]), .live, "default")
    try checks.equal(
      DataSourcePolicy.resolve(environment: ["MUTAGEN_APP_DATA_SOURCE": "nonsense"]),
      .live, "unknown defaults to live")
  }

  checks.test("data source display metadata is defined") {
    try checks.equal(DataSource.live.displayName, "Live", "live name")
    try checks.equal(DataSource.fixtures.displayName, "Sample", "fixtures name")
    try checks.expect(!DataSource.live.symbolName.isEmpty, "live symbol")
    try checks.expect(!DataSource.fixtures.symbolName.isEmpty, "fixtures symbol")
  }

  checks.test("CLI resolves executable binary paths and can rediscover") {
    if let found = MutagenCLI.locateBinary() {
      let cli = MutagenCLI(binaryPath: found)
      try checks.expect(cli.isAvailable, "installed path is available")
      try checks.equal(cli.resolvedBinaryPath(), found, "resolved path")

      let stale = MutagenCLI(binaryPath: "/tmp/mutagen-missing-\(UUID().uuidString)")
      try checks.expect(stale.isAvailable, "stale path falls back to a real install")
      try checks.equal(stale.resolvedBinaryPath(), found, "fallback path")
    } else {
      let missing = MutagenCLI(binaryPath: "/tmp/mutagen-missing-\(UUID().uuidString)")
      try checks.expect(!missing.isAvailable, "no CLI anywhere")
    }
  }

  checks.test("identical daemon snapshots are treated as unchanged") {
    let sync = Fixtures.syncSessions
    let forwards = Fixtures.forwardingSessions
    let projects = AppStore.sampleProjects()
    let daemon = Fixtures.daemon
    let snapshot = MutagenSnapshot(
      syncSessions: sync,
      forwardingSessions: forwards,
      projects: projects,
      daemon: daemon
    )
    try checks.expect(
      SnapshotDiff.isUnchanged(
        currentSync: sync,
        currentForwards: forwards,
        currentProjects: projects,
        currentDaemon: daemon,
        incoming: snapshot),
      "equal snapshot")

    var changedDaemon = daemon
    changedDaemon.pid = (daemon.pid ?? 0) + 1
    let changed = MutagenSnapshot(
      syncSessions: sync,
      forwardingSessions: forwards,
      projects: projects,
      daemon: changedDaemon
    )
    try checks.expect(
      !SnapshotDiff.isUnchanged(
        currentSync: sync,
        currentForwards: forwards,
        currentProjects: projects,
        currentDaemon: daemon,
        incoming: changed),
      "daemon change is detected")

    var aliased = sync
    if !aliased.isEmpty {
      aliased[0].localAlias = "My Alias"
    }
    try checks.expect(
      SnapshotDiff.isUnchanged(
        currentSync: aliased,
        currentForwards: forwards,
        currentProjects: projects,
        currentDaemon: daemon,
        incoming: snapshot),
      "local aliases are ignored for churn")
  }

  checks.test("accessory policy follows visible main windows") {
    try checks.expect(
      WindowPresentationPolicy.shouldEnterAccessoryMode(hasVisibleMainWindow: false),
      "no window -> accessory")
    try checks.expect(
      !WindowPresentationPolicy.shouldEnterAccessoryMode(hasVisibleMainWindow: true),
      "visible window -> regular")
  }
}
