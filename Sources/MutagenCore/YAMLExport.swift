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
      advanced: archived.advanced
    )
  }

  /// A YAML document describing one port forward.
  public static func forwarding(session: ForwardingSession) -> String {
    var lines = header("port forwarding session")
    lines.append("forward:")
    lines.append("  \(quote(session.title)):")
    lines.append("    source: \(quote(session.source.formattedURL))")
    lines.append("    destination: \(quote(session.destination.formattedURL))")
    if !session.labels.isEmpty {
      lines.append("    # labels: " + labelsComment(session.labels))
    }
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
    advanced: SyncAdvancedOptions?
  ) -> String {
    var lines = header("synchronization session")
    lines.append("sync:")
    lines.append("  \(quote(name.isEmpty ? "session" : name)):")
    lines.append("    alpha: \(quote(alpha))")
    lines.append("    beta: \(quote(beta))")
    lines.append("    mode: \(quote(mode))")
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
  }

  private static func header(_ kind: String) -> [String] {
    [
      "# Mutagen \(kind)",
      "# Exported by Mutagen for macOS. Start it with:",
      "#   mutagen project start -f <this-file>",
      "",
    ]
  }

  private static func labelsComment(_ labels: [String: String]) -> String {
    labels.sorted { $0.key < $1.key }
      .map { "\($0.key)=\($0.value)" }
      .joined(separator: ", ")
  }

  private static func quote(_ value: String) -> String {
    let escaped =
      value
      .replacingOccurrences(of: "\\", with: "\\\\")
      .replacingOccurrences(of: "\"", with: "\\\"")
    return "\"\(escaped)\""
  }
}
