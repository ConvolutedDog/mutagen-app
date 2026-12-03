import Foundation
import MutagenCore

func checkForwarding(_ checks: CheckRunner) {
  checks.test("local forwarding URL round-trips") {
    let raw = "tcp:localhost:8080"
    let value = try checks.require(ForwardingURL.parse(raw), "parse local forward")
    try checks.equal(value.transport, .local, "transport")
    try checks.equal(value.protocolName, "tcp", "protocol")
    try checks.equal(value.address, "localhost:8080", "address")
    try checks.equal(value.formatted, raw, "format")
  }

  checks.test("SSH forwarding URL round-trips") {
    let raw = "deploy@example.com:22:tcp:localhost:80"
    let value = try checks.require(ForwardingURL.parse(raw), "parse SSH forward")
    try checks.equal(value.transport, .ssh, "transport")
    try checks.equal(value.user, "deploy", "user")
    try checks.equal(value.host, "example.com", "host")
    try checks.equal(value.port, 22, "port")
    try checks.equal(value.formatted, raw, "format")
  }

  checks.test("Docker forwarding URL round-trips") {
    let raw = "docker://root@container:tcp:localhost:80"
    let value = try checks.require(ForwardingURL.parse(raw), "parse docker forward")
    try checks.equal(value.transport, .docker, "transport")
    try checks.equal(value.user, "root", "user")
    try checks.equal(value.host, "container", "host")
    try checks.equal(value.formatted, raw, "format")
  }

  checks.test("unix forwarding URL round-trips") {
    let raw = "unix:/tmp/mutagen.sock"
    let value = try checks.require(ForwardingURL.parse(raw), "parse unix forward")
    try checks.equal(value.protocolName, "unix", "protocol")
    try checks.equal(value.address, "/tmp/mutagen.sock", "address")
    try checks.equal(value.formatted, raw, "format")
  }

  checks.test("forwarding draft builds command with advanced options") {
    var draft = ForwardingDraft()
    draft.name = "my proxy"
    draft.labelsText = "env=production"
    draft.paused = true
    draft.source = ForwardingEndpointDraft(
      transport: .local, address: "localhost:8080")
    draft.destination = ForwardingEndpointDraft(
      transport: .ssh, address: "localhost:80", user: "deploy", host: "example.com", port: "22")
    draft.socketOverwriteMode = "overwrite"
    draft.sourceOwner = "me"
    let command = draft.commandPreview
    try checks.expect(command.hasPrefix("mutagen forward create"), "prefix")
    try checks.expect(command.contains("--name='my proxy'"), "quoted name")
    try checks.expect(command.contains("-l env=production"), "label")
    try checks.expect(command.contains("--paused"), "paused")
    try checks.expect(command.contains("--socket-overwrite-mode=overwrite"), "overwrite")
    try checks.expect(command.contains("--socket-owner-source=me"), "owner")
    try checks.expect(command.contains("tcp:localhost:8080"), "source")
    try checks.expect(command.contains("deploy@example.com:22:tcp:localhost:80"), "destination")
  }

  checks.test("forwarding endpoints keep their protocol path") {
    let local = ForwardingEndpoint(
      transport: .local, endpoint: "tcp:localhost:8080", connected: true)
    try checks.equal(local.formattedURL, "tcp:localhost:8080", "local")
    let ssh = ForwardingEndpoint(
      transport: .ssh, user: "deploy", host: "example.com", port: 22,
      endpoint: "tcp:localhost:80", connected: true)
    try checks.equal(ssh.formattedURL, "deploy@example.com:22:tcp:localhost:80", "ssh")
    let docker = ForwardingEndpoint(
      transport: .docker, host: "container", endpoint: "tcp:localhost:80", connected: true)
    try checks.equal(docker.formattedURL, "docker://container:tcp:localhost:80", "docker")
  }

  checks.test("forwarding draft round-trips labels and socket options") {
    let session = ForwardingSession(
      identifier: "fwrd_round",
      name: "round-trip",
      labels: ["env": "demo"],
      status: .forwarding,
      source: ForwardingEndpoint(
        transport: .local, endpoint: "tcp:localhost:8080", connected: true,
        socketConfiguration: ForwardingSocketConfiguration(
          overwriteMode: "overwrite", owner: "me")),
      destination: ForwardingEndpoint(
        transport: .ssh, user: "deploy", host: "example.com", port: 22,
        endpoint: "tcp:localhost:80", connected: true),
      socketConfiguration: ForwardingSocketConfiguration(
        overwriteMode: "overwrite", owner: "me")
    )
    let draft = ForwardingDraft(session: session)
    try checks.equal(draft.parsedLabels, ["env": "demo"], "labels")
    try checks.equal(draft.socketOverwriteMode, "overwrite", "overwrite mode")
    try checks.equal(draft.sourceOwner, "me", "source owner")
    try checks.expect(
      draft.commandPreview.contains("--socket-overwrite-mode=overwrite"),
      "socket flag")
  }

  checks.test("forwarding session JSON decodes status and socket options") {
    let json = """
      [{
        "identifier": "fwrd_1",
        "creationTime": "2026-12-03T10:00:00.000Z",
        "creatingVersion": "0.18.1",
        "source": {
          "protocol": "local",
          "endpoint": "unix:/tmp/source.sock",
          "socket": {"overwriteMode": "overwrite", "owner": "me", "permissionMode": 384},
          "connected": true
        },
        "destination": {
          "protocol": "ssh",
          "user": "deploy",
          "host": "example.com",
          "port": 22,
          "endpoint": "tcp:localhost:80",
          "connected": true
        },
        "socket": {"group": "staff"},
        "name": "forwarded",
        "paused": false,
        "status": "forwarding"
      }]
      """
    let sessions = try MutagenCLI.decodeForwardingSessions(json)
    let session = try checks.require(sessions.first, "missing forwarding session")
    try checks.equal(session.status, .forwarding, "status")
    try checks.equal(session.name, "forwarded", "name")
    try checks.equal(session.socketConfiguration?.group, "staff", "global group")
    try checks.equal(session.source.socketConfiguration?.overwriteMode, "overwrite", "source mode")
    try checks.equal(session.source.socketConfiguration?.permissionMode, "0600", "source mode bits")
  }
}
