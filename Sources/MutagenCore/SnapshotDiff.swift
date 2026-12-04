import Foundation

/// Helpers that keep auto-refresh from republishing identical daemon state.
public enum SnapshotDiff {
  /// Whether applying `incoming` would change anything the UI already shows.
  ///
  /// Local aliases are stripped before comparing sync sessions: the daemon
  /// snapshot never carries them, so leaving them in would force a full UI
  /// republish on every refresh whenever any alias exists.
  public static func isUnchanged(
    currentSync: [SyncSession],
    currentForwards: [ForwardingSession],
    currentProjects: [MutagenProject],
    currentDaemon: DaemonStatus,
    incoming: MutagenSnapshot
  ) -> Bool {
    stripAliases(currentSync) == stripAliases(incoming.syncSessions)
      && currentForwards == incoming.forwardingSessions
      && currentProjects == incoming.projects
      && currentDaemon == incoming.daemon
  }

  private static func stripAliases(_ sessions: [SyncSession]) -> [SyncSession] {
    sessions.map { session in
      var copy = session
      copy.localAlias = nil
      return copy
    }
  }
}

/// Pure presentation rules shared by the app delegate and unit checks.
public enum WindowPresentationPolicy {
  /// Hide the Dock icon once no main window remains visible.
  public static func shouldEnterAccessoryMode(hasVisibleMainWindow: Bool) -> Bool {
    !hasVisibleMainWindow
  }
}
