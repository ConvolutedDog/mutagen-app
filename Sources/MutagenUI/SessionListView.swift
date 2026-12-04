import MutagenCore
import SwiftUI

/// The middle column: a filterable list of sync sessions.
public struct SessionListView: View {
  @EnvironmentObject var store: AppStore

  public init() {}

  public var body: some View {
    VStack(spacing: 0) {
      listHeader
      Rectangle().fill(Theme.hairline).frame(height: 1)
      DataSourceBanner()
        .padding(.horizontal, 10)
        .padding(.top, 10)
      if store.filteredSyncSessions.isEmpty {
        EmptyStateView(
          symbolName: emptyStateSymbol,
          title: emptyStateTitle,
          message: emptyStateMessage,
          actionTitle: store.syncSessions.isEmpty ? "New Sync Session" : nil,
          actionSymbol: "plus"
        ) {
          store.beginCreateSession()
        }
      } else {
        ScrollableStack(fadeColor: Theme.listBackground) {
          VStack(spacing: 0) {
            ForEach(store.filteredSyncSessions) { session in
              SessionRow(
                session: session,
                isSelected: store.selectedSyncID == session.identifier,
                onRename: { rename(session) },
                onEdit: { edit(session) },
                onTogglePause: { store.togglePause(session) },
                onFlush: { store.flush(session) },
                onTerminate: { store.terminate(session) }
              ) {
                store.selectedSyncID = session.identifier
              }
              Rectangle()
                .fill(Theme.hairline)
                .frame(height: 1)
                .padding(.leading, 14)
            }
          }
        }
      }
    }
    .background(Theme.listBackground)
  }

  // MARK: Header

  private var listHeader: some View {
    VStack(alignment: .leading, spacing: 9) {
      HStack(alignment: .firstTextBaseline, spacing: 7) {
        Text("Sync Sessions")
          .font(.system(size: 14, weight: .bold))
          .foregroundStyle(Theme.primaryText)
        Text("\(store.syncSessions.count)")
          .font(.system(size: 10.5, weight: .semibold))
          .monospacedDigit()
          .foregroundStyle(Theme.tertiaryText)
          .padding(.horizontal, 5)
          .padding(.vertical, 1.5)
          .background(Capsule().fill(Theme.insetSurface))
        Spacer()
        IconButton(symbolName: "plus", help: "New sync session") {
          store.beginCreateSession()
        }
      }

      HStack(spacing: 5) {
        ForEach(SessionFilter.allCases) { filter in
          FilterPill(
            title: filter.title,
            count: count(for: filter),
            isSelected: store.filter == filter
          ) {
            store.filter = filter
          }
        }
      }
    }
    .padding(.horizontal, 14)
    .padding(.top, 12)
    .padding(.bottom, 10)
  }

  // MARK: Empty state

  /// The icon shown when the list has nothing to display.
  private var emptyStateSymbol: String {
    store.syncSessions.isEmpty ? "arrow.triangle.2.circlepath" : "magnifyingglass"
  }

  /// The headline shown when the list has nothing to display.
  private var emptyStateTitle: String {
    store.syncSessions.isEmpty ? "No sync sessions" : "No matching sessions"
  }

  /// The explanation shown when the list has nothing to display.
  private var emptyStateMessage: String {
    if store.syncSessions.isEmpty {
      return store.isLive
        ? "The Mutagen daemon is running, but no synchronization session is configured."
        : "Create a synchronization session to start syncing a local and a remote directory."
    }
    return "Adjust the filter or search terms to find the session you are looking for."
  }

  /// Opens the rename sheet for a session.
  private func rename(_ session: SyncSession) {
    store.selectedSyncID = session.identifier
    store.activeSheet = .rename(session)
  }

  /// Opens the full editor for a session.
  private func edit(_ session: SyncSession) {
    store.beginEdit(session)
  }

  private func count(for filter: SessionFilter) -> Int? {
    switch filter {
    case .all: return store.syncSessions.count
    case .active: return store.activeCount
    case .paused: return store.pausedCount
    case .attention: return store.attentionCount
    }
  }
}

/// A small toggleable chip used for list filters.
private struct FilterPill: View {
  var title: String
  var count: Int?
  var isSelected: Bool
  var action: () -> Void

  var body: some View {
    Button(action: action) {
      HStack(spacing: 3.5) {
        Text(title)
          .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium))
        if let count, count > 0 {
          Text("\(count)")
            .font(.system(size: 9.5, weight: .bold))
            .monospacedDigit()
        }
      }
      .foregroundStyle(isSelected ? .white : Theme.secondaryText)
      .padding(.horizontal, 8)
      .padding(.vertical, 3.5)
      .background(
        RoundedRectangle(cornerRadius: 5.5, style: .continuous)
          .fill(isSelected ? Theme.accent : Color.white)
      )
      .overlay(
        RoundedRectangle(cornerRadius: 5.5, style: .continuous)
          .stroke(isSelected ? Color.clear : Color.black.opacity(0.12), lineWidth: 1)
      )
    }
    .buttonStyle(.plain)
  }
}

// MARK: - Session Row

/// A row in the session list, showing status, endpoints and attention badges.
private struct SessionRow: View {
  var session: SyncSession
  var isSelected: Bool
  var onRename: () -> Void
  var onEdit: () -> Void
  var onTogglePause: () -> Void
  var onFlush: () -> Void
  var onTerminate: () -> Void
  var action: () -> Void

  private var style: StatusStyle { session.status.style }

  private var conflictCount: Int { session.conflicts.count }

  private var problemCount: Int {
    let alpha = session.alpha.state.map { $0.scanProblems.count + $0.transitionProblems.count } ?? 0
    let beta = session.beta.state.map { $0.scanProblems.count + $0.transitionProblems.count } ?? 0
    return alpha + beta
  }

  var body: some View {
    Button(action: action) {
      VStack(alignment: .leading, spacing: 6) {
        HStack(spacing: 7) {
          StatusDot(color: style.color, isBusy: style.isBusy, size: 7)
          Text(session.title)
            .font(.system(size: 12.5, weight: .semibold))
            .foregroundStyle(Theme.primaryText)
            .lineLimit(1)
          Spacer(minLength: 4)
          if session.paused {
            Image(systemName: "pause.circle.fill")
              .font(.system(size: 10))
              .foregroundStyle(Theme.amber)
          }
          if conflictCount > 0 {
            Badge(
              symbolName: "exclamationmark.triangle.fill", count: conflictCount,
              color: Theme.yellow, tooltip: "Conflicts")
          }
          if problemCount > 0 {
            Badge(
              symbolName: "folder.badge.questionmark", count: problemCount, color: Theme.orange,
              tooltip: "Problems")
          }
          if let lastError = session.lastError, !lastError.isEmpty {
            Badge(symbolName: "xmark.octagon.fill", color: Theme.red, tooltip: lastError)
          }
        }

        Text(session.paused ? "Paused" : style.label)
          .font(.system(size: 10.5))
          .foregroundStyle(Theme.tertiaryText)
          .padding(.leading, 14)

        if let summary = ignoreSummary {
          HStack(spacing: 4) {
            Image(systemName: "eye.slash")
              .font(.system(size: 8.5, weight: .medium))
            Text(summary)
              .font(.system(size: 9.5))
              .lineLimit(1)
          }
          .foregroundStyle(Theme.tertiaryText)
          .padding(.leading, 14)
        }

        HStack(spacing: 4) {
          EndpointChip(endpoint: session.alpha, side: "α")
          Image(
            systemName: session.mode.direction == .bidirectional
              ? "arrow.left.arrow.right" : "arrow.right"
          )
          .font(.system(size: 8.5, weight: .bold))
          .foregroundStyle(Theme.tertiaryText)
          .frame(width: 16)
          EndpointChip(endpoint: session.beta, side: "β")
          Spacer(minLength: 0)
        }
        .padding(.leading, 14)
      }
      .padding(.horizontal, 14)
      .padding(.vertical, 10)
      .background(isSelected ? Color.white : Color.clear)
      .overlay(alignment: .leading) {
        Rectangle()
          .fill(isSelected ? Theme.accent : Color.clear)
          .frame(width: 3)
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .contextMenu {
      Button("Rename\u{2026}") { onRename() }
      Button("Edit\u{2026}") { onEdit() }
      Button(session.paused ? "Resume" : "Pause") { onTogglePause() }
      Button("Flush") { onFlush() }
      Divider()
      Button("Copy YAML") { Clipboard.copy(YAMLExport.sync(session: session)) }
      Button("Export YAML\u{2026}") {
        YAMLExportPanel.export(
          YAMLExport.sync(session: session),
          suggestedName: session.title
        )
      }
      Divider()
      Button("Terminate", role: .destructive) { onTerminate() }
    }
  }

  /// A short summary of what the session ignores, or `nil` when it ignores
  /// nothing at all.
  private var ignoreSummary: String? {
    let paths = session.settings.ignorePaths.count
    let vcs = session.settings.ignoreVCS
    guard paths > 0 || vcs else { return nil }
    var parts: [String] = []
    if vcs { parts.append("VCS") }
    if paths > 0 { parts.append("\(paths) path\(paths == 1 ? "" : "s")") }
    return "Ignores " + parts.joined(separator: " + ")
  }
}
