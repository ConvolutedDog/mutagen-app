import Foundation
import MutagenCore

func checkDuplicatesAndExports(_ checks: CheckRunner) {
  func makeSync(
    id: String = "sync_1",
    name: String,
    alpha: String,
    beta: String,
    labels: [String: String] = [:]
  ) -> SyncSession {
    SyncSession(
      identifier: id,
      name: name,
      labels: labels,
      status: .watching,
      alpha: SyncEndpoint(transport: .local, path: alpha, connected: true),
      beta: SyncEndpoint(transport: .ssh, host: "example.com", path: beta, connected: true)
    )
  }

  checks.test("duplicate sync name is rejected") {
    let session = makeSync(name: "website", alpha: "/tmp/a", beta: "/srv/a")
    let message = DuplicateCheck.syncDuplicateMessage(
      name: "Website", alpha: "/tmp/b", beta: "/srv/b", sessions: [session])
    try checks.expect(message?.contains("website") == true, "mentions the existing session")
  }

  checks.test("duplicate sync endpoints are rejected in either order") {
    let session = makeSync(name: "website", alpha: "/tmp/a", beta: "/srv/a")
    let same = DuplicateCheck.syncDuplicateMessage(
      name: "other", alpha: "/tmp/a/", beta: "example.com:/srv/a", sessions: [session])
    try checks.expect(same != nil, "same endpoints")
    let reversed = DuplicateCheck.syncDuplicateMessage(
      name: "other", alpha: "example.com:/srv/a", beta: "/tmp/a", sessions: [session])
    try checks.expect(reversed != nil, "reversed endpoints")
    let distinct = DuplicateCheck.syncDuplicateMessage(
      name: "other", alpha: "/tmp/c", beta: "/srv/c", sessions: [session])
    try checks.expect(distinct == nil, "distinct endpoints")
  }

  checks.test("duplicate forwarding listener is rejected") {
    let forward = ForwardingSession(
      identifier: "fwrd_1",
      name: "postgres",
      status: .forwarding,
      source: ForwardingEndpoint(
        transport: .local, endpoint: "tcp:localhost:5432", connected: true),
      destination: ForwardingEndpoint(
        transport: .ssh, host: "example.com", port: 22,
        endpoint: "tcp:localhost:5432", connected: true)
    )
    let message = DuplicateCheck.forwardingDuplicateMessage(
      name: "other",
      source: "tcp:127.0.0.1:5432",
      destination: "other@example.com:22:tcp:localhost:5432",
      sessions: [forward]
    )
    try checks.expect(message?.contains("already listens") == true, "port conflict")
  }

  checks.test("duplicate forwarding name is rejected") {
    let forward = ForwardingSession(
      identifier: "fwrd_1",
      name: "postgres",
      status: .forwarding,
      source: ForwardingEndpoint(
        transport: .local, endpoint: "tcp:localhost:5432", connected: true),
      destination: ForwardingEndpoint(
        transport: .ssh, host: "example.com", port: 22,
        endpoint: "tcp:localhost:5432", connected: true)
    )
    let message = DuplicateCheck.forwardingDuplicateMessage(
      name: "Postgres",
      source: "tcp:localhost:9999",
      destination: "example.com:22:tcp:localhost:99",
      sessions: [forward]
    )
    try checks.expect(message?.contains("already exists") == true, "name conflict")
  }

  checks.test("duplicate project folder is rejected") {
    let project = MutagenProject(
      id: "/tmp/aurora/mutagen.yml",
      name: "aurora",
      path: "/tmp/aurora",
      syncCount: 1,
      forwardCount: 0,
      lastRun: "",
      configurationPath: "/tmp/aurora/mutagen.yml",
      isRunning: false
    )
    let exists = DuplicateCheck.projectDuplicateMessage(
      directory: "/tmp/aurora/", projects: [project], registeredDirectories: [])
    try checks.expect(exists?.contains("already used") == true, "known project")

    let registered = DuplicateCheck.projectDuplicateMessage(
      directory: "/tmp/other", projects: [], registeredDirectories: ["/tmp/other/"])
    try checks.expect(registered != nil, "registered directory")

    let secondYAML = DuplicateCheck.projectDuplicateMessage(
      directory: "/tmp/aurora",
      configurationPath: "/tmp/aurora/other.yml",
      projects: [project],
      registeredDirectories: ["/tmp/aurora"],
      registeredConfigurationPaths: ["/tmp/aurora/mutagen.yml"]
    )
    try checks.expect(secondYAML == nil, "second -f yaml in same folder is allowed")
  }

  checks.test("editing a session does not conflict with itself") {
    let session = makeSync(name: "website", alpha: "/tmp/a", beta: "/srv/a")
    let message = DuplicateCheck.syncDuplicateMessage(
      name: "website",
      alpha: "/tmp/a",
      beta: "example.com:/srv/a",
      sessions: [session],
      excluding: session.identifier
    )
    try checks.expect(message == nil, "self is excluded")
  }

  checks.test("restoring an archived session checks endpoints") {
    let live = makeSync(name: "other", alpha: "/tmp/a", beta: "/srv/a")
    let archived = ArchivedSession(
      identifier: "archived_1",
      name: "an-old-name",
      alpha: "/tmp/a",
      beta: "example.com:/srv/a",
      mode: "two-way-safe"
    )
    let message = DuplicateCheck.archivedDuplicateMessage(archived, sessions: [live])
    try checks.expect(message != nil, "same endpoints")
  }

  checks.test("home-relative and absolute endpoints are equivalent") {
    let home = FileManager.default.homeDirectoryForCurrentUser.path
    let relative = DuplicateCheck.canonicalEndpoint("~/Sites/aurora")
    let absolute = DuplicateCheck.canonicalEndpoint(home + "/Sites/aurora")
    try checks.equal(relative, absolute, "tilde expansion")
  }

  checks.test("plural counts use the right noun") {
    try checks.equal(Format.plural(0, "session"), "0 sessions", "zero")
    try checks.equal(Format.plural(1, "session"), "1 session", "one")
    try checks.equal(Format.plural(2, "port"), "2 ports", "many")
  }

  checks.test("session and forward export as project YAML") {
    let sync = makeSync(name: "website", alpha: "/tmp/a", beta: "/srv/a")
    let syncYAML = YAMLExport.sync(session: sync)
    try checks.expect(syncYAML.contains("sync:"), "sync section")
    try checks.expect(syncYAML.contains("\"website\":"), "session name")
    try checks.expect(syncYAML.contains("alpha: \"/tmp/a\""), "alpha")
    try checks.expect(syncYAML.contains("beta: \"example.com:/srv/a\""), "beta")

    let forward = ForwardingSession(
      identifier: "fwrd_1",
      name: "postgres",
      status: .forwarding,
      source: ForwardingEndpoint(
        transport: .local, endpoint: "tcp:localhost:5432", connected: true),
      destination: ForwardingEndpoint(
        transport: .ssh, host: "example.com", port: 22,
        endpoint: "tcp:localhost:5432", connected: true)
    )
    let forwardYAML = YAMLExport.forwarding(session: forward)
    try checks.expect(forwardYAML.contains("forward:"), "forward section")
    try checks.expect(forwardYAML.contains("\"postgres\":"), "forward name")
    try checks.expect(forwardYAML.contains("source: \"tcp:localhost:5432\""), "source")
  }

  checks.test("archived session exports the saved recipe") {
    let archived = ArchivedSession(
      identifier: "archived_1",
      name: "archive-site",
      alpha: "/tmp/alpha",
      beta: "deploy@example.com:/srv/alpha",
      mode: "one-way-safe",
      ignorePaths: ["build"],
      ignoreVCS: true
    )
    let yaml = YAMLExport.sync(archived: archived)
    try checks.expect(yaml.contains("\"archive-site\":"), "name")
    try checks.expect(yaml.contains("mode: \"one-way-safe\""), "mode")
    try checks.expect(yaml.contains("- \"build\""), "ignore path")
  }

  checks.test("forward YAML exports socket and side configurations") {
    let forward = ForwardingSession(
      identifier: "fwrd_sock",
      name: "unix-proxy",
      status: .forwarding,
      source: ForwardingEndpoint(
        transport: .local,
        endpoint: "unix:/tmp/src.sock",
        connected: true,
        socketConfiguration: ForwardingSocketConfiguration(
          overwriteMode: "overwrite", owner: "src-user")
      ),
      destination: ForwardingEndpoint(
        transport: .local,
        endpoint: "unix:/tmp/dst.sock",
        connected: true,
        socketConfiguration: ForwardingSocketConfiguration(
          group: "staff", permissionMode: "0600")
      ),
      socketConfiguration: ForwardingSocketConfiguration(
        overwriteMode: "leave", permissionMode: "0660")
    )
    let yaml = YAMLExport.forwarding(session: forward)
    try checks.expect(yaml.contains("socket:"), "session socket block")
    try checks.expect(yaml.contains("overwriteMode: \"leave\""), "session overwrite")
    try checks.expect(yaml.contains("permissionMode: \"0660\""), "session permission")
    try checks.expect(yaml.contains("configurationSource:"), "source overrides")
    try checks.expect(yaml.contains("owner: \"src-user\""), "source owner")
    try checks.expect(yaml.contains("configurationDestination:"), "destination overrides")
    try checks.expect(yaml.contains("group: \"staff\""), "destination group")
    try checks.expect(yaml.contains("permissionMode: \"0600\""), "destination permission")
  }

  checks.test("YAML export maps advanced options to valid keys") {
    var advanced = SyncAdvancedOptions()
    advanced.maxEntryCount = "500000"
    advanced.compression = "zstandard"
    advanced.ignoreSyntax = "docker"
    advanced.watchMode = "force-poll"
    advanced.watchPollingInterval = "10"
    advanced.labels = ["env": "ci"]
    advanced.alpha.probeMode = "assume"
    advanced.beta.compression = "deflate"
    let archived = ArchivedSession(
      identifier: "archived_1",
      name: "advanced",
      alpha: "/tmp/a",
      beta: "/tmp/b",
      mode: "two-way-safe",
      advanced: advanced
    )
    let yaml = YAMLExport.sync(archived: archived)
    try checks.expect(yaml.contains("maxEntryCount: 500000"), "numeric entry count")
    try checks.expect(
      yaml.contains("compression:\n      algorithm: \"zstandard\""), "compression block")
    try checks.expect(yaml.contains("syntax: \"docker\""), "ignore syntax")
    try checks.expect(yaml.contains("pollingInterval: 10"), "numeric interval")
    try checks.expect(yaml.contains("labels:"), "labels block")
    try checks.expect(yaml.contains("env: \"ci\""), "label value")
    try checks.expect(yaml.contains("configurationAlpha:"), "alpha overrides")
    try checks.expect(yaml.contains("probeMode: \"assume\""), "alpha probe mode")
    try checks.expect(yaml.contains("configurationBeta:"), "beta overrides")
    try checks.expect(
      yaml.contains("algorithm: \"deflate\""), "beta compression")
  }

  checks.test("forward YAML exports labels as real keys") {
    let forward = ForwardingSession(
      identifier: "fwrd_1",
      name: "db",
      labels: ["tier": "data"],
      status: .forwarding,
      source: ForwardingEndpoint(
        transport: .local, endpoint: "tcp:localhost:5432", connected: true),
      destination: ForwardingEndpoint(
        transport: .ssh, host: "example.com", port: 22,
        endpoint: "tcp:localhost:5432", connected: true)
    )
    let yaml = YAMLExport.forwarding(session: forward)
    try checks.expect(yaml.contains("labels:"), "labels section")
    try checks.expect(yaml.contains("tier: \"data\""), "label entry")
    try checks.expect(!yaml.contains("# labels:"), "not a comment")
  }

  checks.test("YAML export strips live project identity labels") {
    let sync = makeSync(
      name: "website",
      alpha: "/tmp/a",
      beta: "/srv/a",
      labels: [
        MutagenProjectLabel.key: "proj_dead",
        "env": "prod",
      ]
    )
    let yaml = YAMLExport.sync(session: sync)
    try checks.expect(!yaml.contains(MutagenProjectLabel.key), "no project id label")
    try checks.expect(!yaml.contains("proj_dead"), "no project id value")
    try checks.expect(yaml.contains("env: \"prod\""), "keeps user labels")
  }

  checks.test("project export uses the stored configuration") {
    let project = MutagenProject(
      id: "/tmp/aurora/mutagen.yml",
      name: "aurora",
      path: "/tmp/aurora",
      syncCount: 1,
      forwardCount: 0,
      lastRun: "",
      configurationPath: "/tmp/aurora/mutagen.yml",
      isRunning: false,
      configurationText: "sync:\n  code:\n    alpha: \"/tmp/a\"\n"
    )
    try checks.equal(
      YAMLExport.project(project), "sync:\n  code:\n    alpha: \"/tmp/a\"\n", "stored YAML")

    var missing = project
    missing.configurationText = nil
    try checks.expect(
      YAMLExport.project(missing).contains("No mutagen.yml"),
      "placeholder for missing configuration")
  }
}
