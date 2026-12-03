import Foundation
import MutagenCore

/// Prints the state that the app reads from the local Mutagen daemon.
///
/// The app is a graphical application, so this mode exists to expose the very
/// same data pipeline to the command line, which makes it easy to verify that
/// the daemon is reachable and to script against the app.
enum DumpState {

  /// A shared helper that mirrors the app's project search roots.
  private static func searchRoots() -> [String] {
    let local = LocalStore().load()
    return ProjectDiscovery.defaultSearchRoots + (local.projectDirectories ?? [])
  }

  /// Loads the daemon state, prints it and terminates the process.
  static func run() -> Never {
    let backend = MutagenBackend()
    let profile = ProcessInfo.processInfo.environment["MUTAGEN_APP_PROFILE"] ?? ""
    if profile == "demo" {
      print("data source : demo (isolated daemon)")
    } else {
      print("data source : \(backend.isAvailable ? "live" : "live (mutagen binary not found)")")
    }

    do {
      // Mirror the app's search roots: the defaults plus any extra project
      // directories remembered in the local store.
      let snapshot = try backend.load(projectSearchRoots: searchRoots())
      let daemon = snapshot.daemon
      print("daemon      : \(daemon.running ? "running" : "not running")")
      print("version     : \(daemon.version)")
      print("pid         : \(daemon.pid.map(String.init) ?? "-")")
      print("data dir    : \(daemon.dataDirectory)")
      print("")

      print("sync sessions (\(snapshot.syncSessions.count)):")
      for session in snapshot.syncSessions {
        print("  \(session.identifier)  \(session.title)")
        print(
          "    status  : \(session.status.rawValue)  paused=\(session.paused)"
            + "  mode=\(session.mode.rawValue)  cycles=\(session.successfulCycles)")
        print("    alpha   : \(session.alpha.formatted)  [\(session.alpha.transport.rawValue)]")
        print("    beta    : \(session.beta.formatted)  [\(session.beta.transport.rawValue)]")
        if !session.labels.isEmpty {
          print(
            "    labels  : "
              + session.labels.map { "\($0.key)=\($0.value)" }.sorted().joined(separator: " "))
        }
        let ignore = session.settings
        if ignore.ignoreVCS || !ignore.ignorePaths.isEmpty {
          print(
            "    ignore  : vcs=\(ignore.ignoreVCS)"
              + "  paths=[\(ignore.ignorePaths.joined(separator: ", "))]")
        }
        if let lastError = session.lastError, !lastError.isEmpty {
          print("    error   : \(lastError)")
        }
      }
      print("")

      print("forwarding sessions (\(snapshot.forwardingSessions.count)):")
      for session in snapshot.forwardingSessions {
        print(
          "  \(session.identifier)  \(session.title)  status=\(session.status.rawValue)"
            + "  \(session.source.endpoint) -> \(session.destination.endpoint)")
      }
      print("")

      print("projects (\(snapshot.projects.count)):")
      for project in snapshot.projects {
        print(
          "  \(project.name)  \(project.isRunning ? "running" : "stopped")"
            + "  sync=\(project.syncCount) forward=\(project.forwardCount)")
        print("    path    : \(project.path)")
        if let identifier = project.identifier {
          print("    id      : \(identifier)")
        }
      }
    } catch {
      print("error: \(error.localizedDescription)")
    }

    exit(0)
  }

  /// Prints project-format YAML for one session, or for every session when no
  /// name is supplied. Handy for scripted exports and smoke tests.
  static func runYAML(name: String?) -> Never {
    let backend = MutagenBackend()
    do {
      let snapshot = try backend.load(projectSearchRoots: searchRoots())
      var documents: [String] = []
      for session in snapshot.syncSessions
      where name == nil || session.title == name || session.daemonName == name {
        documents.append(YAMLExport.sync(session: session))
      }
      for session in snapshot.forwardingSessions
      where name == nil || session.title == name {
        documents.append(YAMLExport.forwarding(session: session))
      }
      guard !documents.isEmpty else {
        print("error: no session named '\(name ?? "")'")
        exit(1)
      }
      print(documents.joined(separator: "\n---\n"))
    } catch {
      print("error: \(error.localizedDescription)")
      exit(1)
    }
    exit(0)
  }
}
