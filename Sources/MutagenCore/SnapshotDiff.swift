import Foundation

/// Helpers that keep auto-refresh from republishing identical daemon state.
public enum SnapshotDiff {
  /// Whether applying `incoming` would change anything the UI already shows.
  public static func isUnchanged(
    currentSync: [SyncSession],
    currentForwards: [ForwardingSession],
    currentProjects: [MutagenProject],
    currentDaemon: DaemonStatus,
    incoming: MutagenSnapshot
  ) -> Bool {
    currentSync == incoming.syncSessions
      && currentForwards == incoming.forwardingSessions
      && currentProjects == incoming.projects
      && currentDaemon == incoming.daemon
  }
}

/// Pure presentation rules shared by the app delegate and unit checks.
public enum WindowPresentationPolicy {
  /// Hide the Dock icon once no main window remains visible.
  public static func shouldEnterAccessoryMode(hasVisibleMainWindow: Bool) -> Bool {
    !hasVisibleMainWindow
  }
}
