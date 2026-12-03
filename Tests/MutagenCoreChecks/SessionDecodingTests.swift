import Foundation
import MutagenCore

func checkSessionDecoding(_ checks: CheckRunner) {
  checks.test("active session decodes endpoint state") {
    let json = """
      [{
        "identifier": "sync_active",
        "creationTime": "2026-12-03T10:00:00.000Z",
        "creatingVersion": "0.18.1",
        "alpha": {
          "protocol": "local",
          "path": "/Users/me/site",
          "connected": true,
          "scanned": true,
          "directories": 3,
          "files": 7,
          "symbolicLinks": 0,
          "totalFileSize": 1024
        },
        "beta": {
          "protocol": "ssh",
          "user": "deploy",
          "host": "example.com",
          "port": 22,
          "path": "/srv/site",
          "connected": true,
          "scanned": true,
          "directories": 1,
          "files": 2,
          "symbolicLinks": 0,
          "totalFileSize": 512
        },
        "name": "active",
        "paused": false,
        "status": "watching",
        "mode": "two-way-safe"
      }]
      """
    let sessions = try MutagenCLI.decodeSyncSessions(json)
    let session = try checks.require(sessions.first, "missing decoded session")
    try checks.equal(session.name, "active", "name")
    try checks.equal(session.alpha.state?.scanned, true, "alpha scanned")
    try checks.equal(session.alpha.state?.files, 7, "alpha files")
    try checks.equal(session.beta.port, 22, "beta port")
  }

  checks.test("paused session without state fields decodes") {
    // Mutagen omits every live-state field for a paused session, including
    // `scanned`. This used to break decoding of the entire session list.
    let json = """
      [{
        "identifier": "sync_paused",
        "creationTime": "2026-12-03T10:00:00.000Z",
        "creatingVersion": "0.18.1",
        "alpha": {
          "protocol": "local",
          "path": "/Users/me/site",
          "connected": true
        },
        "beta": {
          "protocol": "ssh",
          "host": "example.com",
          "path": "/srv/site",
          "connected": true
        },
        "name": "paused",
        "paused": true,
        "status": "disconnected",
        "mode": "two-way-safe",
        "ignore": {"paths": ["build"], "vcs": true}
      }]
      """
    let sessions = try MutagenCLI.decodeSyncSessions(json)
    let session = try checks.require(sessions.first, "missing decoded paused session")
    try checks.expect(session.paused, "session should be paused")
    try checks.expect(session.alpha.state == nil, "paused alpha should have no state")
    try checks.expect(session.beta.state == nil, "paused beta should have no state")
    try checks.equal(session.settings.ignorePaths, ["build"], "ignore paths")
    try checks.expect(session.settings.ignoreVCS, "VCS ignore")
  }

  checks.test("created session identifier parsing") {
    try checks.equal(
      MutagenBackend.createdIdentifier(from: "Created session sync_abc123\n"),
      "sync_abc123",
      "identifier"
    )
    try checks.equal(MutagenBackend.createdIdentifier(from: "noise\n"), "", "empty identifier")
  }
}
