import Foundation

/// Renders sessions and projects as `mutagen.yml` documents.
///
/// The exported document uses the project configuration format, so it can be
/// started directly with `mutagen project start -f <file>`.
public enum YAMLExport {

  /// A YAML document describing one synchronization session.
  public static func sync(session: SyncSession) -> String {
    sync(
      name: session.title,
      alpha: session.alpha.formatted,
      beta: session.beta.formatted,
      mode: session.mode.rawValue,
      ignoreVCS: session.settings.ignoreVCS,
      ignorePaths: session.settings.ignorePaths,
      labels: session.labels,
      advanced: session.advancedOptions
    )
  }

  /// A YAML document describing an archived session.
  public static func sync(archived: ArchivedSession) -> String {
    sync(
      name: archived.name,
      alpha: archived.alpha,
      beta: archived.beta,
      mode: archived.mode,
      ignoreVCS: archived.ignoreVCS,
      ignorePaths: archived.ignorePaths,
      labels: [:],
      advanced: archived.advanced
    )
  }

  /// A YAML document describing one port forward.
  public static func forwarding(session: ForwardingSession) -> String {
    forwarding(
      name: session.title,
      source: session.source.formattedURL,
      destination: session.destination.formattedURL,
      labels: session.labels,
      socketConfiguration: session.socketConfiguration,
      sourceSocketConfiguration: session.source.socketConfiguration,
      destinationSocketConfiguration: session.destination.socketConfiguration
    )
  }

  /// A YAML document describing an archived port forward.
  public static func forwarding(archived: ArchivedForwardingSession) -> String {
    forwarding(
      name: archived.name,
      source: archived.source,
      destination: archived.destination,
      labels: archived.labels,
      socketConfiguration: archived.socketConfiguration,
      sourceSocketConfiguration: archived.sourceSocketConfiguration,
      destinationSocketConfiguration: archived.destinationSocketConfiguration
    )
  }

  private static func forwarding(
    name: String,
    source: String,
    destination: String,
    labels: [String: String],
    socketConfiguration: ForwardingSocketConfiguration?,
    sourceSocketConfiguration: ForwardingSocketConfiguration?,
    destinationSocketConfiguration: ForwardingSocketConfiguration?
  ) -> String {
    var lines = header("port forwarding session")
    lines.append("forward:")
    lines.append("  \(quote(name)):")
    lines.append("    source: \(quote(source))")
    lines.append("    destination: \(quote(destination))")
    appendLabels(labels, to: &lines, indent: 4)
    appendSocketConfiguration(socketConfiguration, to: &lines, indent: 4)
    appendForwardSideConfiguration(
      "configurationSource", sourceSocketConfiguration, to: &lines)
    appendForwardSideConfiguration(
      "configurationDestination", destinationSocketConfiguration, to: &lines)
    lines.append("")
    return lines.joined(separator: "\n")
  }

  /// The project's own configuration text, or a placeholder when unknown.
  public static func project(_ project: MutagenProject) -> String {
    if let text = project.configurationText, !text.isEmpty {
      return text.hasSuffix("\n") ? text : text + "\n"
    }
    return header("project").joined(separator: "\n")
      + "# No mutagen.yml was found for “\(project.name)” at \(project.path).\n"
  }

  // MARK: Rendering

  private static func sync(
    name: String,
    alpha: String,
    beta: String,
    mode: String,
    ignoreVCS: Bool,
    ignorePaths: [String],
    labels: [String: String],
    advanced: SyncAdvancedOptions?
  ) -> String {
    var lines = header("synchronization session")
    lines.append("sync:")
    lines.append("  \(quote(name.isEmpty ? "session" : name)):")
    lines.append("    alpha: \(quote(alpha))")
    lines.append("    beta: \(quote(beta))")
    lines.append("    mode: \(quote(mode))")
    let mergedLabels = mergedLabels(sessionLabels: labels, advanced: advanced)
    appendLabels(mergedLabels, to: &lines, indent: 4)
    let ignoreSyntax = advanced?.ignoreSyntax ?? ""
    if ignoreVCS || !ignorePaths.isEmpty || !ignoreSyntax.isEmpty {
      lines.append("    ignore:")
      if !ignoreSyntax.isEmpty {
        lines.append("      syntax: \(quote(ignoreSyntax))")
      }
      lines.append("      vcs: \(ignoreVCS ? "true" : "false")")
      if !ignorePaths.isEmpty {
        lines.append("      paths:")
        for path in ignorePaths {
          lines.append("        - \(quote(path))")
        }
      }
    }
    if let advanced {
      appendAdvanced(advanced, to: &lines)
    }
    lines.append("")
    return lines.joined(separator: "\n")
  }

  private static func mergedLabels(
    sessionLabels: [String: String],
    advanced: SyncAdvancedOptions?
  ) -> [String: String] {
    var merged = sessionLabels
    if let advanced {
      for (key, value) in advanced.labels where !key.isEmpty {
        merged[key] = value
      }
    }
    // Never re-emit the live project id — starting the export as a new project
    // would otherwise recreate sessions labeled with a dead identifier.
    merged.removeValue(forKey: MutagenProjectLabel.key)
    return merged.filter { !$0.key.isEmpty && !$0.value.isEmpty }
  }

  private static func appendLabels(
    _ labels: [String: String],
    to lines: inout [String],
    indent: Int
  ) {
    let cleaned = labels.filter {
      !$0.key.isEmpty && !$0.value.isEmpty && $0.key != MutagenProjectLabel.key
    }
    guard !cleaned.isEmpty else { return }
    let pad = String(repeating: " ", count: indent)
    lines.append("\(pad)labels:")
    for (key, value) in cleaned.sorted(by: { $0.key < $1.key }) {
      lines.append("\(pad)  \(key): \(quote(value))")
    }
  }

  private static func appendAdvanced(_ options: SyncAdvancedOptions, to lines: inout [String]) {
    func append(_ key: String, _ value: String) {
      guard !value.isEmpty else { return }
      lines.append("    \(key): \(quote(value))")
    }
    append("hash", options.hash)
    if let count = UInt64(options.maxEntryCount) {
      lines.append("    maxEntryCount: \(count)")
    }
    append("maxStagingFileSize", options.maxStagingFileSize)
    append("probeMode", options.probeMode)
    append("scanMode", options.scanMode)
    append("stageMode", options.stageMode)
    if !options.compression.isEmpty {
      lines.append("    compression:")
      lines.append("      algorithm: \(quote(options.compression))")
    }
    if !options.symlinkMode.isEmpty {
      lines.append("    symlink:")
      lines.append("      mode: \(quote(options.symlinkMode))")
    }
    if !options.watchMode.isEmpty || !options.watchPollingInterval.isEmpty {
      lines.append("    watch:")
      if !options.watchMode.isEmpty {
        lines.append("      mode: \(quote(options.watchMode))")
      }
      if !options.watchPollingInterval.isEmpty {
        if let interval = UInt32(options.watchPollingInterval) {
          lines.append("      pollingInterval: \(interval)")
        }
      }
    }
    if !options.permissionsMode.isEmpty || !options.defaultFileMode.isEmpty
      || !options.defaultDirectoryMode.isEmpty || !options.defaultOwner.isEmpty
      || !options.defaultGroup.isEmpty
    {
      lines.append("    permissions:")
      if !options.permissionsMode.isEmpty {
        lines.append("      mode: \(quote(options.permissionsMode))")
      }
      if !options.defaultFileMode.isEmpty {
        lines.append("      defaultFileMode: \(quote(options.defaultFileMode))")
      }
      if !options.defaultDirectoryMode.isEmpty {
        lines.append("      defaultDirectoryMode: \(quote(options.defaultDirectoryMode))")
      }
      if !options.defaultOwner.isEmpty {
        lines.append("      defaultOwner: \(quote(options.defaultOwner))")
      }
      if !options.defaultGroup.isEmpty {
        lines.append("      defaultGroup: \(quote(options.defaultGroup))")
      }
    }
    appendSideConfiguration("configurationAlpha", options.alpha, to: &lines)
    appendSideConfiguration("configurationBeta", options.beta, to: &lines)
  }

  private static func appendForwardSideConfiguration(
    _ key: String,
    _ socket: ForwardingSocketConfiguration?,
    to lines: inout [String]
  ) {
    guard let socket, !socket.isEmpty else { return }
    lines.append("    \(key):")
    appendSocketConfiguration(socket, to: &lines, indent: 6)
  }

  private static func appendSocketConfiguration(
    _ socket: ForwardingSocketConfiguration?,
    to lines: inout [String],
    indent: Int
  ) {
    guard let socket, !socket.isEmpty else { return }
    let pad = String(repeating: " ", count: indent)
    lines.append("\(pad)socket:")
    func append(_ name: String, _ value: String?) {
      guard let value, !value.isEmpty else { return }
      lines.append("\(pad)  \(name): \(quote(value))")
    }
    append("overwriteMode", socket.overwriteMode)
    append("owner", socket.owner)
    append("group", socket.group)
    append("permissionMode", socket.permissionMode)
  }

  private static func appendSideConfiguration(
    _ key: String,
    _ side: SyncSideOptions,
    to lines: inout [String]
  ) {
    guard !side.isEmpty else { return }
    lines.append("    \(key):")
    func append(_ name: String, _ value: String) {
      guard !value.isEmpty else { return }
      lines.append("      \(name): \(quote(value))")
    }
    append("probeMode", side.probeMode)
    append("scanMode", side.scanMode)
    append("stageMode", side.stageMode)
    if !side.watchMode.isEmpty || !side.watchPollingInterval.isEmpty {
      lines.append("      watch:")
      if !side.watchMode.isEmpty {
        lines.append("        mode: \(quote(side.watchMode))")
      }
      if !side.watchPollingInterval.isEmpty, let interval = UInt32(side.watchPollingInterval) {
        lines.append("        pollingInterval: \(interval)")
      }
    }
    if !side.defaultFileMode.isEmpty || !side.defaultDirectoryMode.isEmpty
      || !side.defaultOwner.isEmpty || !side.defaultGroup.isEmpty
    {
      lines.append("      permissions:")
      if !side.defaultFileMode.isEmpty {
        lines.append("        defaultFileMode: \(quote(side.defaultFileMode))")
      }
      if !side.defaultDirectoryMode.isEmpty {
        lines.append("        defaultDirectoryMode: \(quote(side.defaultDirectoryMode))")
      }
      if !side.defaultOwner.isEmpty {
        lines.append("        defaultOwner: \(quote(side.defaultOwner))")
      }
      if !side.defaultGroup.isEmpty {
        lines.append("        defaultGroup: \(quote(side.defaultGroup))")
      }
    }
    if !side.compression.isEmpty {
      lines.append("      compression:")
      lines.append("        algorithm: \(quote(side.compression))")
    }
  }

  private static func header(_ kind: String) -> [String] {
    [
      "# Mutagen \(kind)",
      "# Exported by Mutagen for macOS. Start it with:",
      "#   mutagen project start -f <this-file>",
      "",
    ]
  }

  private static func quote(_ value: String) -> String {
    let escaped =
      value
      .replacingOccurrences(of: "\\", with: "\\\\")
      .replacingOccurrences(of: "\"", with: "\\\"")
    return "\"\(escaped)\""
  }
}
