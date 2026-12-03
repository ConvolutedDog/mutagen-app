import Foundation

/// Realistic sample data used for design previews and offline development.
/// These mirror the exact shape produced by Mutagen's `pkg/api/models` package.
public enum Fixtures {
  public static let daemon = DaemonStatus(
    running: true,
    version: "0.18.1",
    dataDirectory: "~/.mutagen",
    activeSessions: 6,
    pid: 4821
  )

  public static let syncSessions: [SyncSession] = [
    SyncSession(
      identifier: "8f3a2c91d7e64b0fa5c3",
      name: "aurora-website",
      labels: ["project": "aurora", "env": "production"],
      paused: false,
      status: .watching,
      alpha: SyncEndpoint(
        transport: .local,
        path: "/Users/example/Sites/aurora",
        connected: true,
        state: EndpointState(
          scanned: true,
          directories: 412,
          files: 12_847,
          symbolicLinks: 23,
          totalFileSize: 284_739_840
        )
      ),
      beta: SyncEndpoint(
        transport: .ssh,
        user: "deploy",
        host: "prod-01.acme.dev",
        port: 22,
        path: "/srv/www/aurora",
        connected: true,
        state: EndpointState(
          scanned: true,
          directories: 412,
          files: 12_847,
          symbolicLinks: 23,
          totalFileSize: 284_739_840
        )
      ),
      mode: .twoWaySafe,
      creationTime: "2026-11-04T09:12:33.421Z",
      creatingVersion: "0.18.1",
      successfulCycles: 1_284,
      events: [
        SyncEvent(
          id: "a1", timestamp: "2026-12-03T09:41:12+08:00", kind: .scan,
          message: "Scanned alpha root", detail: "412 directories · 12,847 files · 284.7 MB"),
        SyncEvent(
          id: "a2", timestamp: "2026-12-03T09:41:14+08:00", kind: .scan,
          message: "Scanned beta root", detail: "412 directories · 12,847 files · 284.7 MB"),
        SyncEvent(
          id: "a3", timestamp: "2026-12-03T09:41:15+08:00", kind: .cycle,
          message: "Cycle 1,284 completed", detail: "No changes to propagate"),
        SyncEvent(
          id: "a4", timestamp: "2026-12-03T09:41:16+08:00", kind: .info,
          message: "Watching for changes", detail: "Rescan scheduled in 5 seconds"),
      ],
      settings: SyncSettings(
        hash: "sha1", scanMode: "full", stageMode: "mutagen", symlinkMode: "portable",
        watchMode: "portable", permissionsMode: "portable",
        ignorePaths: ["node_modules", ".git", "*.log"], ignoreVCS: true),
    ),
    SyncSession(
      identifier: "c41e7b60aa9241d38f02",
      name: "design-assets",
      labels: ["project": "aurora"],
      paused: false,
      status: .stagingBeta,
      alpha: SyncEndpoint(
        transport: .local,
        path: "/Users/example/Design/Assets",
        connected: true,
        state: EndpointState(
          scanned: true,
          directories: 96,
          files: 3_204,
          symbolicLinks: 4,
          totalFileSize: 1_884_301_056
        )
      ),
      beta: SyncEndpoint(
        transport: .ssh,
        user: "deploy",
        host: "prod-01.acme.dev",
        path: "/srv/www/aurora/assets",
        connected: true,
        state: EndpointState(
          scanned: true,
          directories: 96,
          files: 3_204,
          symbolicLinks: 4,
          totalFileSize: 1_884_301_056,
          stagingProgress: StagingProgress(
            path: "brand/2026/hero-renders/",
            receivedSize: 942_080_000,
            expectedSize: 1_884_301_056,
            receivedFiles: 2_140,
            expectedFiles: 3_204,
            totalReceivedSize: 942_080_000
          )
        )
      ),
      mode: .twoWaySafe,
      creationTime: "2026-11-28T15:41:02.118Z",
      creatingVersion: "0.18.1",
      successfulCycles: 62,
      events: [
        SyncEvent(
          id: "d1", timestamp: "2026-12-03T09:38:02+08:00", kind: .scan,
          message: "Detected 3,204 new files on alpha",
          detail: "1.88 GB under brand/2026/hero-renders/"),
        SyncEvent(
          id: "d2", timestamp: "2026-12-03T09:38:04+08:00", kind: .stage,
          message: "Staging to beta over rsync",
          detail: "2,140 of 3,204 files · 942.1 MB of 1.88 GB"),
        SyncEvent(
          id: "d3", timestamp: "2026-12-03T09:38:05+08:00", kind: .cycle,
          message: "Cycle 62 completed", detail: "3,204 files reconciled"),
        SyncEvent(
          id: "d4", timestamp: "2026-12-03T09:38:05+08:00", kind: .info,
          message: "Applying changes on beta", detail: "Filesystem transition in progress"),
      ],
      settings: SyncSettings(
        hash: "sha1", scanMode: "full", stageMode: "mutagen", symlinkMode: "portable",
        watchMode: "portable", permissionsMode: "portable", ignorePaths: [".DS_Store", "*.tmp"],
        ignoreVCS: true),
    ),
    SyncSession(
      identifier: "2d90fb47e83a4c6d9b12",
      name: "obsidian-vault",
      labels: ["app": "notes"],
      paused: true,
      status: .disconnected,
      alpha: SyncEndpoint(
        transport: .local,
        path: "/Users/example/Documents/Vault",
        connected: false
      ),
      beta: SyncEndpoint(
        transport: .ssh,
        user: "wang",
        host: "nas.local",
        port: 2222,
        path: "/volume1/notes",
        connected: false
      ),
      mode: .oneWayReplica,
      creationTime: "2026-10-19T22:05:51.900Z",
      creatingVersion: "0.18.0",
      successfulCycles: 894,
      events: [
        SyncEvent(
          id: "o1", timestamp: "2026-11-30T18:22:41+08:00", kind: .cycle,
          message: "Cycle 894 completed", detail: "18 notes updated"),
        SyncEvent(
          id: "o2", timestamp: "2026-11-30T18:22:42+08:00", kind: .info, message: "Session paused",
          detail: "Paused from the command line"),
      ],
      settings: SyncSettings(
        hash: "sha256", scanMode: "accelerated", stageMode: "mutagen", symlinkMode: "portable",
        watchMode: "portable", permissionsMode: "portable",
        ignorePaths: [".obsidian/workspace.json"],
        ignoreVCS: false),
    ),
    SyncSession(
      identifier: "7e5c1a29f4b83d06a8c4",
      name: "node-modules",
      labels: ["project": "aurora", "kind": "cache"],
      paused: false,
      status: .scanning,
      alpha: SyncEndpoint(
        transport: .local,
        path: "/Users/example/Sites/aurora/node_modules",
        connected: true,
        state: EndpointState(scanned: false)
      ),
      beta: SyncEndpoint(
        transport: .docker,
        host: "aurora-builder",
        path: "/app/node_modules",
        connected: true,
        state: EndpointState(scanned: false)
      ),
      mode: .oneWaySafe,
      creationTime: "2026-12-01T08:00:00.000Z",
      creatingVersion: "0.18.1",
      events: [
        SyncEvent(
          id: "n1", timestamp: "2026-12-03T09:42:03+08:00", kind: .info,
          message: "Connected to container aurora-builder",
          detail: "docker://aurora-builder/app/node_modules"),
        SyncEvent(
          id: "n2", timestamp: "2026-12-03T09:42:05+08:00", kind: .scan,
          message: "Scanning alpha root", detail: "48,932 entries · in progress"),
      ],
      settings: SyncSettings(
        hash: "sha1", scanMode: "full", stageMode: "neighboring", symlinkMode: "ignore",
        watchMode: "no-watch", permissionsMode: "portable", ignorePaths: [], ignoreVCS: false),
    ),
    SyncSession(
      identifier: "f0b8327d5e91a4b3c672",
      name: "photo-archive",
      labels: ["kind": "backup"],
      paused: false,
      status: .haltedOnRootEmptied,
      alpha: SyncEndpoint(
        transport: .local,
        path: "/Users/example/Pictures/2024",
        connected: true,
        state: EndpointState(
          scanned: true,
          directories: 0,
          files: 0,
          symbolicLinks: 0,
          totalFileSize: 0
        )
      ),
      beta: SyncEndpoint(
        transport: .ssh,
        user: "wang",
        host: "nas.local",
        path: "/volume1/photos/2024",
        connected: true,
        state: EndpointState(
          scanned: true,
          directories: 1_204,
          files: 48_112,
          symbolicLinks: 0,
          totalFileSize: 412_884_213_120
        )
      ),
      mode: .oneWaySafe,
      creationTime: "2026-09-12T11:30:12.004Z",
      creatingVersion: "0.17.2",
      lastError:
        "Halted due to one-sided root emptying: the alpha root was emptied while the beta root retains 48,112 files.",
      successfulCycles: 312,
      events: [
        SyncEvent(
          id: "p1", timestamp: "2026-12-02T03:11:48+08:00", kind: .scan,
          message: "Scanned alpha root", detail: "Root is empty"),
        SyncEvent(
          id: "p2", timestamp: "2026-12-02T03:11:49+08:00", kind: .scan,
          message: "Scanned beta root", detail: "1,204 directories · 48,112 files · 412.9 GB"),
        SyncEvent(
          id: "p3", timestamp: "2026-12-02T03:11:49+08:00", kind: .error,
          message: "Halted: one-sided root emptying",
          detail: "Alpha was emptied while beta retains 48,112 files"),
        SyncEvent(
          id: "p4", timestamp: "2026-12-02T03:11:50+08:00", kind: .info,
          message: "No further cycles will run",
          detail: "Resolve the root difference, then reset the session"),
      ],
      settings: SyncSettings(
        hash: "sha1", scanMode: "full", stageMode: "mutagen", symlinkMode: "posix-raw",
        watchMode: "force-poll", permissionsMode: "manual", ignorePaths: [".@__thumbnails"],
        ignoreVCS: false),
    ),
    SyncSession(
      identifier: "b6d40e19a75c48f2be30",
      name: "shared-config",
      labels: ["env": "production"],
      paused: false,
      status: .watching,
      alpha: SyncEndpoint(
        transport: .local,
        path: "/Users/example/.config/app",
        connected: true,
        state: EndpointState(
          scanned: true,
          directories: 18,
          files: 142,
          symbolicLinks: 0,
          totalFileSize: 1_204_880
        )
      ),
      beta: SyncEndpoint(
        transport: .ssh,
        user: "deploy",
        host: "prod-01.acme.dev",
        path: "/etc/app",
        connected: true,
        state: EndpointState(
          scanned: true,
          directories: 18,
          files: 142,
          symbolicLinks: 0,
          totalFileSize: 1_204_880,
          scanProblems: [
            SyncProblem(path: "certs/api.pem", error: "permission denied")
          ]
        )
      ),
      mode: .twoWaySafe,
      creationTime: "2026-10-02T14:18:45.300Z",
      creatingVersion: "0.18.0",
      successfulCycles: 1_906,
      conflicts: [
        SyncConflict(
          root: "config/database.yml",
          alphaChanges: [SyncChange(path: "config/database.yml")],
          betaChanges: [SyncChange(path: "config/database.yml")]
        )
      ],
      events: [
        SyncEvent(
          id: "s1", timestamp: "2026-12-03T08:55:12+08:00", kind: .cycle,
          message: "Cycle 1,906 completed", detail: "142 files reconciled"),
        SyncEvent(
          id: "s2", timestamp: "2026-12-03T09:12:44+08:00", kind: .problem,
          message: "Scan problem on beta", detail: "certs/api.pem: permission denied"),
        SyncEvent(
          id: "s3", timestamp: "2026-12-03T09:12:45+08:00", kind: .conflict,
          message: "Conflict in config/database.yml",
          detail: "Both sides modified since the last cycle"),
      ],
      settings: SyncSettings(
        hash: "sha1", scanMode: "full", stageMode: "mutagen", symlinkMode: "portable",
        watchMode: "portable", permissionsMode: "manual", ignorePaths: ["*.pem", "*.key"],
        ignoreVCS: true),
    ),
  ]

  public static let forwardingSessions: [ForwardingSession] = [
    ForwardingSession(
      identifier: "3a9c6d80f1b24e57a9c3",
      name: "postgres-proxy",
      paused: false,
      status: .forwarding,
      source: ForwardingEndpoint(
        transport: .local,
        endpoint: "tcp:localhost:5432",
        connected: true
      ),
      destination: ForwardingEndpoint(
        transport: .ssh,
        user: "deploy",
        host: "prod-01.acme.dev",
        port: 22,
        endpoint: "tcp:localhost:5432",
        connected: true
      ),
      openConnections: 3,
      totalConnections: 18_402,
      totalOutboundData: 4_928_401_920,
      totalInboundData: 12_884_301_440
    ),
    ForwardingSession(
      identifier: "e1d72b094a8c36f5d247",
      name: "grafana-metrics",
      paused: false,
      status: .forwarding,
      source: ForwardingEndpoint(
        transport: .local,
        endpoint: "tcp:localhost:3000",
        connected: true
      ),
      destination: ForwardingEndpoint(
        transport: .ssh,
        user: "deploy",
        host: "prod-01.acme.dev",
        port: 22,
        endpoint: "tcp:localhost:3000",
        connected: true
      ),
      openConnections: 1,
      totalConnections: 842,
      totalOutboundData: 18_402_112,
      totalInboundData: 204_881_024
    ),
  ]

  /// Sessions that were terminated from the app and kept in the archive.
  ///
  /// They keep the full "recipe" needed to recreate them, so the user never
  /// has to type the endpoints and ignore rules again.
  public static let archivedSessions: [ArchivedSession] = [
    ArchivedSession(
      identifier: "b71f0c93de45a2781cd",
      name: "tvm-latest-sync",
      alpha: "/Users/example/Desktop/Github/tvm-latest",
      beta: "deploy@prod-01.acme.dev:~/Github/tvm-latest",
      mode: "two-way-safe",
      ignorePaths: ["build", "build-Debug", "build-Release"],
      ignoreVCS: true,
      archivedAt: referenceDate.addingTimeInterval(-3 * 3600)
    ),
    ArchivedSession(
      identifier: "f2c48a10b93d67e5a04",
      name: "legacy-backup",
      alpha: "/Users/example/Documents/Archive",
      beta: "wang@nas.local:/volume1/archive",
      mode: "one-way-safe",
      ignorePaths: [".DS_Store", "*.tmp", "node_modules"],
      ignoreVCS: false,
      archivedAt: referenceDate.addingTimeInterval(-26 * 3600)
    ),
    ArchivedSession(
      identifier: "9e04b6c85a1f27d3b6e8",
      name: "old-website",
      alpha: "/Users/example/Sites/old-site",
      beta: "deploy@prod-01.acme.dev:/srv/www/old-site",
      mode: "two-way-safe",
      ignorePaths: [],
      ignoreVCS: true,
      archivedAt: referenceDate.addingTimeInterval(-9 * 86400)
    ),
  ]

  /// The moment the sample data is considered to have been generated.
  ///
  /// Using a fixed reference point keeps relative timestamps ("3 hours ago")
  /// stable no matter when the previews are rendered.
  public static let referenceDate: Date = Date(timeIntervalSince1970: 1_793_112_000)

}
