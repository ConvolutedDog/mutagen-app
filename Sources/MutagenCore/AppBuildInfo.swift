import Foundation

/// Build metadata shared by the app, previews and the updater.
public enum AppBuildInfo {
  /// The bundle's marketing version, with a development fallback.
  public static var version: String {
    Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.0.1"
  }

  /// The bundle's build number, with a development fallback.
  public static var build: String {
    Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
  }
}
