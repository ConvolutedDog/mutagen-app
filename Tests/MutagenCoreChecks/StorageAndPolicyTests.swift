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
    let contents = LocalStore.Contents(
      aliases: ["sync_1": "Local Name"],
      archived: [archived],
      projectDirectories: ["/tmp/projects"]
    )
    let store = LocalStore(url: url)
    store.save(contents)
    let loaded = store.load()

    try checks.equal(loaded.aliases, ["sync_1": "Local Name"], "aliases")
    try checks.equal(loaded.archived.first?.name, "old", "archived session")
    try checks.equal(loaded.projectDirectories, ["/tmp/projects"], "project roots")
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
}
