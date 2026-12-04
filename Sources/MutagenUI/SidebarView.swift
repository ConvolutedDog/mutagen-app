import MutagenCore
import SwiftUI

/// The app's source list: a section switcher plus daemon health.
public struct SidebarView: View {
  @EnvironmentObject var store: AppStore

  public init() {}

  public var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      header
      searchField
      sectionList
      Spacer(minLength: 12)
      daemonFooter
    }
    .background(Theme.sidebarBackground)
  }

  // MARK: Header

  private var header: some View {
    HStack(spacing: 9) {
      if let logo = AppArtwork.logo {
        Image(nsImage: logo)
          .resizable()
          .interpolation(.high)
          .frame(width: 28, height: 28)
          .clipShape(RoundedRectangle(cornerRadius: 6.5, style: .continuous))
          .shadow(color: Color.black.opacity(0.12), radius: 2, y: 1)
      } else {
        ZStack {
          RoundedRectangle(cornerRadius: 7, style: .continuous)
            .fill(
              LinearGradient(
                colors: [Theme.accent, Color(red: 0.42, green: 0.30, blue: 0.95)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
              )
            )
            .frame(width: 26, height: 26)
          Image(systemName: "arrow.triangle.2.circlepath")
            .font(.system(size: 13, weight: .bold))
            .foregroundStyle(.white)
        }
      }
      VStack(alignment: .leading, spacing: 0) {
        Text("Mutagen")
          .font(.system(size: 13, weight: .bold))
          .foregroundStyle(Theme.primaryText)
        Text("File sync for macOS")
          .font(.system(size: 9.5))
          .foregroundStyle(Theme.tertiaryText)
        Text("Version \(AppBuildInfo.version)")
          .font(.system(size: 9.5, weight: .medium))
          .foregroundStyle(Theme.tertiaryText)
      }
      Spacer()
    }
    .padding(.horizontal, 12)
    .padding(.top, 14)
    .padding(.bottom, 10)
  }

  // MARK: Search

  private var searchField: some View {
    SearchField(text: $store.searchText, placeholder: searchPlaceholder)
      .padding(.horizontal, 10)
      .padding(.bottom, 12)
  }

  private var searchPlaceholder: String {
    switch store.section {
    case .sync: return "Search sessions"
    case .forwarding: return "Search port forwards"
    case .projects: return "Search projects"
    case .archived: return "Search archive"
    }
  }

  // MARK: Sections

  private var sectionList: some View {
    VStack(alignment: .leading, spacing: 2) {
      Text("LIBRARY")
        .font(.system(size: 9, weight: .bold))
        .tracking(0.8)
        .foregroundStyle(Theme.tertiaryText)
        .padding(.horizontal, 17)
        .padding(.bottom, 4)

      ForEach(SidebarSection.allCases) { section in
        SidebarRow(
          title: section.title,
          symbolName: section.symbolName,
          count: count(for: section),
          isSelected: store.section == section,
          badge: badge(for: section)
        ) {
          store.section = section
          if !store.searchText.isEmpty { store.searchText = "" }
          if section == .archived, store.selectedArchivedID == nil {
            store.selectedArchivedID =
              store.archivedSessions.first?.identifier
              ?? store.archivedForwards.first?.archiveEntryID
          }
        }
      }
    }
  }

  private func count(for section: SidebarSection) -> Int {
    switch section {
    case .sync: return store.syncSessions.count
    case .forwarding: return store.forwardingSessions.count
    case .projects: return store.projects.count
    case .archived: return store.archivedItemCount
    }
  }

  private func badge(for section: SidebarSection) -> (Int, Color)? {
    switch section {
    case .sync where store.attentionCount > 0:
      return (store.attentionCount, Theme.orange)
    case .forwarding
    where store.forwardingSessions.contains(where: { !$0.paused && $0.status != .forwarding }):
      return nil
    default:
      return nil
    }
  }

  // MARK: Daemon

  private var daemonFooter: some View {
    VStack(alignment: .leading, spacing: 0) {
      Rectangle()
        .fill(Theme.hairline)
        .frame(height: 1)
        .padding(.bottom, 9)

      HStack(spacing: 7) {
        StatusDot(color: store.daemon.running ? Theme.green : Theme.red, size: 7)
        VStack(alignment: .leading, spacing: 1) {
          Text(store.daemon.running ? "Daemon running" : "Daemon stopped")
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(Theme.primaryText)
          Text(daemonVersionLine)
            .font(.system(size: 9.5))
            .foregroundStyle(Theme.tertiaryText)
            .lineLimit(1)
        }
        Spacer(minLength: 4)
        if store.isLive {
          IconButton(
            symbolName: "arrow.clockwise",
            help: "Reload from the daemon",
            tint: store.isLoading ? Theme.accent : Theme.secondaryText
          ) {
            store.reload()
          }
          .disabled(store.isLoading)
          .opacity(store.isLoading ? 0.55 : 1)
        }
      }
      .padding(.horizontal, 14)
      .padding(.bottom, 9)

      Text(daemonCountLine)
        .font(.system(size: 9.5, weight: .medium))
        .foregroundStyle(Theme.tertiaryText)
        .lineLimit(1)
        .minimumScaleFactor(0.75)
        .padding(.horizontal, 14)
        .padding(.bottom, 7)

      dataSourceRow
        .padding(.horizontal, 14)
        .padding(.bottom, 12)
    }
  }

  /// The version and process of the daemon.
  private var daemonVersionLine: String {
    guard store.daemon.running else { return "Not reachable" }
    var parts = ["v\(store.daemon.version)"]
    if let pid = store.daemon.pid { parts.append("PID \(pid)") }
    return parts.joined(separator: " · ")
  }

  /// Sync sessions, port forwards and projects are counted separately, so a
  /// busy session list never turns into an ambiguous "17 sessions".
  private var daemonCountLine: String {
    guard store.daemon.running else { return "" }
    return [
      Format.plural(store.syncSessions.count, "session"),
      Format.plural(store.forwardingSessions.count, "port"),
      Format.plural(store.projects.count, "project"),
    ].joined(separator: " · ")
  }

  /// Shows whether the visible sessions come from the daemon or from the
  /// bundled sample set.
  private var dataSourceRow: some View {
    HStack(spacing: 5) {
      Image(systemName: dataSourceSymbol)
        .font(.system(size: 9.5, weight: .semibold))
        .foregroundStyle(dataSourceTint)
      Text(dataSourceTitle)
        .font(.system(size: 9.5, weight: .semibold))
        .foregroundStyle(dataSourceTint)
      Spacer(minLength: 4)
      if store.isLive, !store.isPreviewData, let lastLoadedAt = store.lastLoadedAt {
        Text(Format.relativeDate(lastLoadedAt))
          .font(.system(size: 9))
          .foregroundStyle(Theme.tertiaryText)
      }
    }
  }

  private var dataSourceTitle: String {
    MenuBarPresentation.dataSourceTitle(
      isPreviewData: store.isPreviewData,
      isLive: store.isLive,
      isDemoProfile: store.isDemoProfile,
      isIsolatedDaemon: store.isUsingIsolatedDaemon)
  }

  private var dataSourceSymbol: String {
    MenuBarPresentation.dataSourceSymbol(
      isPreviewData: store.isPreviewData,
      isLive: store.isLive,
      isDemoProfile: store.isDemoProfile,
      isIsolatedDaemon: store.isUsingIsolatedDaemon)
  }

  private var dataSourceTint: Color {
    if store.isPreviewData { return Theme.amber }
    if !store.isLive { return Theme.amber }
    if store.isDemoProfile { return Theme.blue }
    if store.isUsingIsolatedDaemon { return Theme.amber }
    return Theme.green
  }
}

/// One row in the sidebar source list.
private struct SidebarRow: View {
  var title: String
  var symbolName: String
  var count: Int
  var isSelected: Bool
  var badge: (Int, Color)?
  var action: () -> Void

  var body: some View {
    Button(action: action) {
      HStack(spacing: 8) {
        Image(systemName: symbolName)
          .font(.system(size: 11.5, weight: .medium))
          .foregroundStyle(isSelected ? Theme.accent : Theme.secondaryText)
          .frame(width: 16)
        Text(title)
          .font(.system(size: 12.5, weight: isSelected ? .semibold : .regular))
          .foregroundStyle(isSelected ? Theme.primaryText : Theme.secondaryText)
        Spacer(minLength: 4)
        if let badge {
          Text("\(badge.0)")
            .font(.system(size: 9.5, weight: .bold))
            .monospacedDigit()
            .foregroundStyle(.white)
            .padding(.horizontal, 5)
            .padding(.vertical, 1.5)
            .background(Capsule().fill(badge.1))
        } else {
          Text("\(count)")
            .font(.system(size: 10.5, weight: .medium))
            .monospacedDigit()
            .foregroundStyle(Theme.tertiaryText)
        }
      }
      .padding(.horizontal, 9)
      .padding(.vertical, 5.5)
      .background(
        RoundedRectangle(cornerRadius: 6, style: .continuous)
          .fill(isSelected ? Color.white : Color.clear)
      )
      .overlay(
        RoundedRectangle(cornerRadius: 6, style: .continuous)
          .stroke(isSelected ? Color.black.opacity(0.06) : Color.clear, lineWidth: 1)
      )
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .padding(.horizontal, 8)
  }
}
