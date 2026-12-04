import Foundation

/// Pure matching helpers for the sidebar session / port lists.
public enum SessionListFiltering {

  /// Whether a sync session belongs in the filtered list for `filter` + `query`.
  public static func matches(sync session: SyncSession, filter: SessionFilter, query: String)
    -> Bool
  {
    let matchesFilter: Bool
    switch filter {
    case .all:
      matchesFilter = true
    case .active:
      matchesFilter = session.status.isActive
    case .paused:
      matchesFilter = session.paused
    case .attention:
      matchesFilter = session.needsAttention
    }
    guard matchesFilter else { return false }
    return matchesQuery(query, haystack: syncHaystack(session))
  }

  /// Whether a forwarding session matches the search query.
  public static func matches(forward session: ForwardingSession, query: String) -> Bool {
    matchesQuery(query, haystack: forwardHaystack(session))
  }

  // MARK: - Private

  private static func matchesQuery(_ query: String, haystack: String) -> Bool {
    let normalized = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    guard !normalized.isEmpty else { return true }
    return haystack.contains(normalized)
  }

  private static func syncHaystack(_ session: SyncSession) -> String {
    ([
      session.name,
      session.localAlias ?? "",
      session.identifier,
      session.alpha.path,
      session.beta.path,
      session.alpha.host ?? "",
      session.beta.host ?? "",
    ] + labelTokens(session.labels))
      .joined(separator: " ")
      .lowercased()
  }

  private static func forwardHaystack(_ session: ForwardingSession) -> String {
    ([
      session.name,
      session.identifier,
      session.source.endpoint,
      session.destination.endpoint,
      session.source.formattedURL,
      session.destination.formattedURL,
      session.source.user ?? "",
      session.source.host ?? "",
      session.destination.user ?? "",
      session.destination.host ?? "",
      session.lastError ?? "",
    ] + labelTokens(session.labels))
      .joined(separator: " ")
      .lowercased()
  }

  private static func labelTokens(_ labels: [String: String]) -> [String] {
    labels.flatMap { key, value in [key, value] }
  }
}
