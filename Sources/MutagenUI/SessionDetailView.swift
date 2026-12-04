import MutagenCore
import SwiftUI

/// The detail pane for a single synchronization session.
public struct SessionDetailView: View {
  @EnvironmentObject var store: AppStore
  var session: SyncSession

  public init(session: SyncSession) {
    self.session = session
  }

  private var style: StatusStyle { session.status.style }

  public var body: some View {
    ScrollableStack {
      VStack(alignment: .leading, spacing: 17) {
        header
        endpointSection
        ignoreSection
        activitySection
        if !session.events.isEmpty { timelineSection }
        if !session.conflicts.isEmpty { conflictSection }
        configurationSection
        commandSection
      }
      .padding(20)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .background(Theme.detailBackground)
  }

  // MARK: Header

  private var header: some View {
    VStack(alignment: .leading, spacing: 12) {
      VStack(alignment: .leading, spacing: 10) {
        VStack(alignment: .leading, spacing: 6) {
          HStack(spacing: 8) {
            Text(session.title)
              .font(.system(size: 21, weight: .bold))
              .foregroundStyle(Theme.primaryText)
              .lineLimit(1)
              .truncationMode(.tail)
            StatusPill(style: style)
            if session.paused {
              StatusPill(
                style: StatusStyle(color: Theme.amber, label: "Paused", symbolName: "pause.fill"))
            }
          }
          HStack(spacing: 7) {
            Text(session.identifier)
              .font(.system(size: 10.5, design: .monospaced))
              .foregroundStyle(Theme.tertiaryText)
              .lineLimit(1)
              .truncationMode(.middle)
              .layoutPriority(1)
            ForEach(session.labels.sorted(by: { $0.key < $1.key }), id: \.key) { key, value in
              LabelChip(key: key, value: value)
            }
          }
          if session.hasAlias {
            HStack(spacing: 5) {
              Image(systemName: "tag")
                .font(.system(size: 9))
              Text("daemon name: \(session.daemonName)")
                .font(.system(size: 10, design: .monospaced))
            }
            .foregroundStyle(Theme.tertiaryText)
          }
          HStack(spacing: 5) {
            Image(
              systemName: session.mode.direction == .bidirectional
                ? "arrow.left.arrow.right" : "arrow.right"
            )
            .font(.system(size: 9, weight: .bold))
            .foregroundStyle(Theme.tertiaryText)
            Text(session.mode.displayName)
              .font(.system(size: 11, weight: .medium))
              .foregroundStyle(Theme.secondaryText)
            Text("·")
              .font(.system(size: 11))
              .foregroundStyle(Theme.tertiaryText)
            Text(session.mode.direction == .bidirectional ? "Bidirectional" : "One-way")
              .font(.system(size: 11, weight: .medium))
              .foregroundStyle(Theme.secondaryText)
          }
        }
        HStack(spacing: 0) {
          Spacer(minLength: 0)
          actionBar
        }
      }

      if let lastError = session.lastError, !lastError.isEmpty {
        HStack(spacing: 7) {
          Image(systemName: "exclamationmark.octagon.fill")
            .font(.system(size: 11))
          Text(lastError)
            .font(.system(size: 11.5))
            .fixedSize(horizontal: false, vertical: true)
          Spacer(minLength: 0)
        }
        .foregroundStyle(Theme.red)
        .padding(10)
        .background(
          RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.red.opacity(0.08))
        )
        .overlay(
          RoundedRectangle(cornerRadius: 8, style: .continuous)
            .stroke(Theme.red.opacity(0.2), lineWidth: 1)
        )
      }
    }
  }

  private var actionBar: some View {
    HStack(spacing: 7) {
      if session.paused {
        PrimaryButton(
          title: "Resume", symbolName: "play.fill", action: { store.togglePause(session) })
      } else {
        SecondaryButton(
          title: "Pause", symbolName: "pause.fill", action: { store.togglePause(session) })
      }
      SecondaryButton(
        title: "Flush", symbolName: "arrow.triangle.2.circlepath", action: { store.flush(session) })
      SecondaryButton(
        title: "Reset", symbolName: "arrow.counterclockwise", action: { store.reset(session) })
      SecondaryButton(
        title: "Edit", symbolName: "slider.horizontal.3", action: { store.beginEdit(session) })
      IconButton(symbolName: "square.and.arrow.up", help: "Export YAML") {
        YAMLExportPanel.export(
          YAMLExport.sync(session: session),
          suggestedName: session.title
        )
      }
      IconButton(
        symbolName: "xmark.bin", help: "Terminate this session", tint: Theme.red,
        action: { store.terminate(session) })
    }
  }

  // MARK: Endpoints

  private var endpointSection: some View {
    VStack(alignment: .leading, spacing: 9) {
      SectionHeader(
        title: "Endpoints", symbolName: "point.topleft.down.to.point.bottomright.curvepath")
      HStack(alignment: .top, spacing: 12) {
        EndpointCard(
          title: "Alpha", subtitle: "Source of truth", endpoint: session.alpha, accent: Theme.blue)
        EndpointCard(
          title: "Beta", subtitle: "Mirror target", endpoint: session.beta, accent: Theme.purple)
      }
    }
  }

  // MARK: Ignored Paths

  private var ignoreSection: some View {
    VStack(alignment: .leading, spacing: 9) {
      SectionHeader(title: "Ignored Paths", symbolName: "eye.slash") {
        Text(ignoreSummary)
          .font(.system(size: 10.5))
          .foregroundStyle(Theme.tertiaryText)
      }
      IgnorePathsCard(
        ignoreVCS: session.settings.ignoreVCS,
        ignorePaths: session.settings.ignorePaths
      )
    }
  }

  // MARK: Activity

  @ViewBuilder
  private var activitySection: some View {
    VStack(alignment: .leading, spacing: 9) {
      SectionHeader(title: "Activity", symbolName: "waveform.path.ecg") {
        Text(session.status.description)
          .font(.system(size: 10.5))
          .foregroundStyle(Theme.tertiaryText)
      }
      Card {
        VStack(alignment: .leading, spacing: 10) {
          if let staging = session.beta.state?.stagingProgress
            ?? session.alpha.state?.stagingProgress
          {
            stagingProgress(staging)
            Rectangle().fill(Theme.hairline).frame(height: 1)
          }
          VStack(spacing: 5) {
            KeyValueRow(key: "Successful cycles", value: Format.count(session.successfulCycles))
            KeyValueRow(
              key: "Conflicts",
              value: session.conflicts.isEmpty ? "None" : "\(session.conflicts.count)",
              valueColor: session.conflicts.isEmpty ? Theme.primaryText : Theme.yellow)
            if session.excludedConflicts > 0 {
              KeyValueRow(key: "Excluded conflicts", value: Format.count(session.excludedConflicts))
            }
            KeyValueRow(key: "Last synchronization", value: lastSyncDescription)
          }
        }
      }
    }
  }

  private func stagingProgress(_ staging: StagingProgress) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack {
        Text("Staging \(staging.path)")
          .font(.system(size: 11.5, weight: .semibold))
          .foregroundStyle(Theme.primaryText)
        Spacer()
        Text("\(Int(staging.fraction * 100))%")
          .font(.system(size: 11, weight: .semibold))
          .monospacedDigit()
          .foregroundStyle(Theme.accent)
      }
      ProgressBar(fraction: staging.fraction)
      HStack(spacing: 10) {
        Text("\(Format.bytes(staging.receivedSize)) of \(Format.bytes(staging.expectedSize))")
        Text("·")
        Text(
          "\(Format.count(staging.receivedFiles)) of \(Format.count(staging.expectedFiles)) files")
      }
      .font(.system(size: 10.5))
      .foregroundStyle(Theme.tertiaryText)
    }
  }

  // MARK: Timeline

  private var timelineSection: some View {
    VStack(alignment: .leading, spacing: 9) {
      SectionHeader(title: "Activity Log", symbolName: "list.bullet.indent") {
        Text("\(session.events.count) entries")
          .font(.system(size: 10.5))
          .foregroundStyle(Theme.tertiaryText)
      }
      ActivityTimeline(events: session.events)
    }
  }

  /// A short human summary of the most recent synchronization cycle.
  private var lastSyncDescription: String {
    guard let last = session.events.last else { return "No cycles yet" }
    return "\(Format.relativeTime(last.timestamp)) · \(last.message)"
  }

  // MARK: Conflicts

  private var conflictSection: some View {
    VStack(alignment: .leading, spacing: 9) {
      SectionHeader(title: "Conflicts", symbolName: "exclamationmark.triangle.fill") {
        Text("\(session.conflicts.count) unresolved")
          .font(.system(size: 10.5))
          .foregroundStyle(Theme.tertiaryText)
      }
      VStack(spacing: 9) {
        ForEach(session.conflicts) { conflict in
          ConflictCard(conflict: conflict)
        }
      }
    }
  }

  // MARK: Configuration

  private var configurationSection: some View {
    VStack(alignment: .leading, spacing: 9) {
      SectionHeader(title: "Configuration", symbolName: "slider.horizontal.3") {
        Text("created with v\(session.creatingVersion)")
          .font(.system(size: 10.5))
          .foregroundStyle(Theme.tertiaryText)
      }
      Card {
        ConfigGrid(entries: [
          .init(label: "Symlinks", value: symlinkLabel),
          .init(label: "Scanning", value: scanLabel),
          .init(label: "Watching", value: watchLabel),
          .init(label: "Permissions", value: permissionsLabel),
          .init(label: "Ignored", value: ignoreSummary),
          .init(label: "Created", value: Format.relativeTime(session.creationTime)),
        ])
      }
    }
  }

  // MARK: Equivalent Command

  private var commandSection: some View {
    VStack(alignment: .leading, spacing: 9) {
      SectionHeader(title: "Equivalent Command", symbolName: "terminal") {
        CopyButton(text: session.equivalentCommand)
      }
      Text(session.equivalentCommand)
        .font(.system(size: 10.5, design: .monospaced))
        .foregroundStyle(Theme.primaryText)
        .fixedSize(horizontal: false, vertical: true)
        .textSelection(.enabled)
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Theme.insetSurface))
        .overlay(
          RoundedRectangle(cornerRadius: 7, style: .continuous)
            .stroke(Color.black.opacity(0.07), lineWidth: 1)
        )
    }
  }

  // MARK: Configuration Labels

  private var symlinkLabel: String {
    switch session.settings.symlinkMode {
    case "ignore": return "Ignored"
    case "posix-raw": return "POSIX raw"
    default: return "Portable"
    }
  }

  private var scanLabel: String {
    session.settings.scanMode == "accelerated" ? "Accelerated" : "Full"
  }

  private var watchLabel: String {
    switch session.settings.watchMode {
    case "no-watch": return "Disabled"
    case "force-poll": return "Force poll"
    default: return "Portable"
    }
  }

  private var permissionsLabel: String {
    session.settings.permissionsMode == "manual" ? "Manual" : "Portable"
  }

  /// A one-line summary of everything the session ignores.
  private var ignoreSummary: String {
    let paths = session.settings.ignorePaths
    var parts: [String] = []
    if session.settings.ignoreVCS {
      parts.append("VCS")
    }
    if !paths.isEmpty {
      parts.append("\(paths.count) path\(paths.count == 1 ? "" : "s")")
    }
    return parts.isEmpty ? "Nothing" : parts.joined(separator: " + ")
  }
}

// MARK: - Ignored Paths Card

/// A card that lists every ignored path of a session.
///
/// The daemon keeps the full ignore list, so it is shown in full here: a
/// truncated summary hides exactly the details that matter when a file fails
/// to synchronize.
public struct IgnorePathsCard: View {
  var ignoreVCS: Bool
  var ignorePaths: [String]

  public init(ignoreVCS: Bool, ignorePaths: [String]) {
    self.ignoreVCS = ignoreVCS
    self.ignorePaths = ignorePaths
  }

  public var body: some View {
    Card {
      VStack(alignment: .leading, spacing: 8) {
        if ignoreVCS {
          HStack(spacing: 6) {
            Image(systemName: "checkmark.circle.fill")
              .font(.system(size: 10))
              .foregroundStyle(Theme.green)
            Text("Version control directories are ignored")
              .font(.system(size: 11.5))
              .foregroundStyle(Theme.primaryText)
          }
        }
        ForEach(ignorePaths, id: \.self) { path in
          HStack(spacing: 6) {
            Image(systemName: "slash.circle")
              .font(.system(size: 10))
              .foregroundStyle(Theme.tertiaryText)
            Text(path)
              .font(.system(size: 11, design: .monospaced))
              .foregroundStyle(Theme.primaryText)
              .textSelection(.enabled)
          }
        }
        if !ignoreVCS && ignorePaths.isEmpty {
          Text("Nothing is ignored.")
            .font(.system(size: 11.5))
            .foregroundStyle(Theme.tertiaryText)
        }
      }
    }
  }
}

// MARK: - Endpoint Card

/// A card describing one side of a synchronization session.
public struct EndpointCard: View {
  var title: String
  var subtitle: String
  var endpoint: SyncEndpoint
  var accent: Color

  public init(title: String, subtitle: String, endpoint: SyncEndpoint, accent: Color) {
    self.title = title
    self.subtitle = subtitle
    self.endpoint = endpoint
    self.accent = accent
  }

  private var state: EndpointState? { endpoint.state }

  private var isScanning: Bool { state.map { !$0.scanned } ?? false }

  public var body: some View {
    Card(padding: 0) {
      VStack(alignment: .leading, spacing: 0) {
        // Header
        HStack(spacing: 7) {
          Text(title.uppercased())
            .font(.system(size: 10, weight: .bold))
            .tracking(0.6)
            .foregroundStyle(accent)
          Text(subtitle)
            .font(.system(size: 10))
            .foregroundStyle(Theme.tertiaryText)
          Spacer()
          HStack(spacing: 4) {
            Circle()
              .fill(endpoint.connected ? Theme.green : Theme.gray)
              .frame(width: 6, height: 6)
            Text(endpoint.connected ? "Connected" : "Disconnected")
              .font(.system(size: 10, weight: .medium))
              .foregroundStyle(endpoint.connected ? Theme.secondaryText : Theme.tertiaryText)
          }
        }
        .padding(.horizontal, 14)
        .padding(.top, 12)
        .padding(.bottom, 10)

        // Transport + host
        HStack(spacing: 6) {
          Image(systemName: endpoint.transport.symbolName)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(Theme.secondaryText)
          Text(endpoint.shortLabel)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(Theme.secondaryText)
          Spacer()
          Text(endpoint.transport.chipLabel.uppercased())
            .font(.system(size: 8.5, weight: .bold))
            .tracking(0.5)
            .foregroundStyle(Theme.tertiaryText)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(RoundedRectangle(cornerRadius: 4).fill(Theme.insetSurface))
        }
        .padding(.horizontal, 14)

        // Path
        Text(endpoint.path)
          .font(.system(size: 11.5, weight: .medium, design: .monospaced))
          .foregroundStyle(Theme.primaryText)
          .lineLimit(1)
          .truncationMode(.middle)
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(.horizontal, 14)
          .padding(.top, 6)

        Rectangle().fill(Theme.hairline).frame(height: 1).padding(.top, 12)

        // Counts
        if isScanning {
          HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
              .font(.system(size: 10))
            Text("Scanning…")
              .font(.system(size: 11))
          }
          .foregroundStyle(Theme.tertiaryText)
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(.horizontal, 14)
          .padding(.vertical, 11)
        } else if let state {
          VStack(spacing: 7) {
            HStack(spacing: 14) {
              countRow(label: "Directories", value: Format.count(state.directories))
              countRow(label: "Files", value: Format.count(state.files))
            }
            HStack(spacing: 14) {
              countRow(label: "Symbolic links", value: Format.count(state.symbolicLinks))
              countRow(label: "Total size", value: Format.bytes(state.totalFileSize))
            }
          }
          .padding(.horizontal, 14)
          .padding(.vertical, 11)
        } else {
          Text("No state available")
            .font(.system(size: 11))
            .foregroundStyle(Theme.tertiaryText)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
        }
      }
    }
  }

  private func countRow(label: String, value: String) -> some View {
    HStack(spacing: 6) {
      Text(label)
        .font(.system(size: 10.5))
        .foregroundStyle(Theme.secondaryText)
        .lineLimit(1)
      Spacer(minLength: 2)
      Text(value)
        .font(.system(size: 11, weight: .semibold))
        .monospacedDigit()
        .foregroundStyle(Theme.primaryText)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

// MARK: - Conflict Card

/// A card describing one reconciliation conflict.
private struct ConflictCard: View {
  var conflict: SyncConflict

  var body: some View {
    Card {
      VStack(alignment: .leading, spacing: 10) {
        HStack(spacing: 6) {
          Image(systemName: "exclamationmark.triangle.fill")
            .font(.system(size: 11))
            .foregroundStyle(Theme.yellow)
          Text(conflict.root)
            .font(.system(size: 12, weight: .semibold, design: .monospaced))
            .foregroundStyle(Theme.primaryText)
          Spacer()
          Text("Both sides modified")
            .font(.system(size: 10))
            .foregroundStyle(Theme.tertiaryText)
        }

        HStack(alignment: .top, spacing: 10) {
          changeColumn(title: "Alpha", changes: conflict.alphaChanges, color: Theme.blue)
          changeColumn(title: "Beta", changes: conflict.betaChanges, color: Theme.purple)
        }
      }
    }
  }

  private func changeColumn(title: String, changes: [SyncChange], color: Color) -> some View {
    VStack(alignment: .leading, spacing: 5) {
      Text(title.uppercased())
        .font(.system(size: 9, weight: .bold))
        .tracking(0.5)
        .foregroundStyle(color)
      if changes.isEmpty {
        Text("No changes")
          .font(.system(size: 10.5))
          .foregroundStyle(Theme.tertiaryText)
      } else {
        ForEach(Array(changes.enumerated()), id: \.offset) { _, change in
          HStack(spacing: 4) {
            Image(systemName: "doc.text")
              .font(.system(size: 9))
            Text(change.path)
              .font(.system(size: 10.5, design: .monospaced))
              .lineLimit(1)
              .truncationMode(.middle)
          }
          .foregroundStyle(Theme.secondaryText)
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(8)
    .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Theme.insetSurface))
  }
}
