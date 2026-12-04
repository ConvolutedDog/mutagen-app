import Foundation
import MutagenCore

func checkSessionListFiltering(_ checks: CheckRunner) {
  func makeSync(
    name: String,
    status: SyncStatus = .watching,
    paused: Bool = false,
    alpha: String = "/tmp/alpha",
    beta: String = "/tmp/beta",
    host: String? = nil,
    labels: [String: String] = [:],
    lastError: String? = nil
  ) -> SyncSession {
    SyncSession(
      identifier: "sync_\(name)",
      name: name,
      labels: labels,
      paused: paused,
      status: status,
      alpha: SyncEndpoint(transport: .local, path: alpha, connected: true),
      beta: SyncEndpoint(
        transport: host == nil ? .local : .ssh,
        host: host,
        path: beta,
        connected: true
      ),
      lastError: lastError
    )
  }

  func makeForward(
    name: String,
    labels: [String: String] = [:],
    source: String = "tcp:localhost:5432",
    destination: String = "tcp:localhost:5432"
  ) -> ForwardingSession {
    ForwardingSession(
      identifier: "fwrd_\(name)",
      name: name,
      labels: labels,
      status: .forwarding,
      source: ForwardingEndpoint(transport: .local, endpoint: source, connected: true),
      destination: ForwardingEndpoint(
        transport: .ssh, host: "example.com", port: 22, endpoint: destination, connected: true)
    )
  }

  checks.test("sync filter selects active paused and attention sessions") {
    let active = makeSync(name: "busy", status: .scanning)
    let watching = makeSync(name: "idle", status: .watching)
    let paused = makeSync(name: "paused", paused: true)
    let attention = makeSync(name: "broken", lastError: "conflict")
    let sessions = [active, watching, paused, attention]

    try checks.equal(
      sessions.filter { SessionListFiltering.matches(sync: $0, filter: .all, query: "") }.count,
      4,
      "all")
    try checks.equal(
      sessions.filter { SessionListFiltering.matches(sync: $0, filter: .active, query: "") }
        .map(\.name),
      ["busy"],
      "active")
    try checks.equal(
      sessions.filter { SessionListFiltering.matches(sync: $0, filter: .paused, query: "") }
        .map(\.name),
      ["paused"],
      "paused")
    try checks.expect(
      sessions.filter { SessionListFiltering.matches(sync: $0, filter: .attention, query: "") }
        .map(\.name)
        .sorted() == ["broken", "paused"],
      "attention includes paused and errored")
  }

  checks.test("sync search matches name path host and labels") {
    let session = makeSync(
      name: "website",
      alpha: "/Users/example/Sites/website",
      beta: "/srv/website",
      host: "deploy.example.com",
      labels: ["env": "staging"]
    )
    try checks.expect(
      SessionListFiltering.matches(sync: session, filter: .all, query: "website"),
      "name")
    try checks.expect(
      SessionListFiltering.matches(sync: session, filter: .all, query: "Sites"),
      "alpha path")
    try checks.expect(
      SessionListFiltering.matches(sync: session, filter: .all, query: "deploy.example"),
      "host")
    try checks.expect(
      SessionListFiltering.matches(sync: session, filter: .all, query: "staging"),
      "label value")
    try checks.expect(
      !SessionListFiltering.matches(sync: session, filter: .all, query: "missing"),
      "non-match")
    try checks.expect(
      SessionListFiltering.matches(sync: session, filter: .all, query: "  "),
      "whitespace query keeps match")
  }

  checks.test("forward search matches name endpoints and labels") {
    let session = makeForward(
      name: "postgres",
      labels: ["env": "ci", "role": "db"],
      source: "tcp:localhost:15432",
      destination: "tcp:localhost:5432"
    )
    try checks.expect(
      SessionListFiltering.matches(forward: session, query: "postgres"), "name")
    try checks.expect(
      SessionListFiltering.matches(forward: session, query: "15432"), "source endpoint")
    try checks.expect(
      SessionListFiltering.matches(forward: session, query: "ci"), "label value")
    try checks.expect(
      SessionListFiltering.matches(forward: session, query: "role"), "label key")
    try checks.expect(
      !SessionListFiltering.matches(forward: session, query: "redis"), "non-match")
  }

  checks.test("forward search matches SSH host and formatted URL") {
    let session = ForwardingSession(
      identifier: "fwrd_ssh",
      name: "remote-db",
      status: .forwarding,
      source: ForwardingEndpoint(
        transport: .local, endpoint: "tcp:localhost:15432", connected: true),
      destination: ForwardingEndpoint(
        transport: .ssh,
        user: "deploy",
        host: "prod.example.com",
        port: 22,
        endpoint: "tcp:localhost:5432",
        connected: true)
    )
    try checks.expect(
      SessionListFiltering.matches(forward: session, query: "prod.example"),
      "destination host")
    try checks.expect(
      SessionListFiltering.matches(forward: session, query: "deploy@"),
      "formatted user@host")
  }
}
