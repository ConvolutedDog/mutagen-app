import Foundation
import MutagenCore

func checkSyncCommands(_ checks: CheckRunner) {
  checks.test("sync command includes core flags") {
    let command = SyncCommand.create(
      name: "website",
      mode: "two-way-safe",
      ignoreVCS: true,
      ignorePaths: ["node_modules", "*.log"],
      alpha: "/Users/me/site",
      beta: "deploy@example.com:22:/srv/site"
    )
    try checks.expect(command.hasPrefix("mutagen sync create"), "prefix")
    try checks.expect(command.contains("--name=website"), "name flag")
    try checks.expect(command.contains("--mode=two-way-safe"), "mode flag")
    try checks.expect(command.contains("--ignore-vcs"), "VCS flag")
    try checks.expect(command.contains("--ignore=node_modules"), "first ignore")
    try checks.expect(command.contains("--ignore=*.log"), "second ignore")
    try checks.expect(
      command.hasSuffix("/Users/me/site deploy@example.com:22:/srv/site"), "endpoints")
  }

  checks.test("arguments with spaces are quoted") {
    let command = SyncCommand.create(
      name: "my site",
      mode: "one-way-safe",
      ignoreVCS: false,
      ignorePaths: ["build output"],
      alpha: "/Users/me/my site",
      beta: "/tmp/beta"
    )
    try checks.expect(command.contains("--name='my site'"), "quoted name")
    try checks.expect(command.contains("--ignore='build output'"), "quoted ignore")
    try checks.expect(command.contains("'/Users/me/my site'"), "quoted alpha")
  }

  checks.test("advanced sync options cover the CLI flags") {
    var advanced = SyncAdvancedOptions()
    advanced.paused = true
    advanced.labels = ["env": "production"]
    advanced.hash = "xxh128"
    advanced.maxEntryCount = "500000"
    advanced.maxStagingFileSize = "1 GB"
    advanced.probeMode = "assume"
    advanced.scanMode = "accelerated"
    advanced.stageMode = "neighboring"
    advanced.symlinkMode = "ignore"
    advanced.watchMode = "force-poll"
    advanced.watchPollingInterval = "10"
    advanced.ignoreSyntax = "docker"
    advanced.permissionsMode = "manual"
    advanced.defaultFileMode = "0644"
    advanced.defaultDirectoryMode = "0755"
    advanced.defaultOwner = "me"
    advanced.defaultGroup = "staff"
    advanced.compression = "zstandard"
    advanced.alpha.scanMode = "full"
    advanced.beta.compression = "deflate"
    advanced.noGlobalConfiguration = true
    advanced.configurationFiles = "/tmp/defaults.yml"
    let command = SyncCommand.create(
      name: "advanced",
      mode: "two-way-safe",
      ignoreVCS: true,
      ignorePaths: [],
      alpha: "/a",
      beta: "/b",
      advanced: advanced
    )
    let expected = [
      "--paused", "-l env=production", "--no-global-configuration",
      "--configuration-file=/tmp/defaults.yml", "--hash=xxh128",
      "--max-entry-count=500000", "--max-staging-file-size=1 GB",
      "--probe-mode=assume", "--scan-mode=accelerated", "--stage-mode=neighboring",
      "--symlink-mode=ignore", "--watch-mode=force-poll", "--watch-polling-interval=10",
      "--ignore-syntax=docker", "--permissions-mode=manual", "--default-file-mode=0644",
      "--default-directory-mode=0755", "--default-owner=me", "--default-group=staff",
      "--compression=zstandard", "--scan-mode-alpha=full", "--compression-beta=deflate",
    ]
    for flag in expected {
      try checks.expect(command.contains(flag), "missing \(flag)")
    }
  }
}
