import MutagenCore
import SwiftUI

/// The software-update sheet.
public struct UpdateSheet: View {
  @EnvironmentObject private var updates: UpdateController
  @Environment(\.dismiss) private var dismiss

  public init() {}

  public var body: some View {
    VStack(spacing: 0) {
      header
      Rectangle().fill(Theme.hairline).frame(height: 1)
      ScrollableStack {
        content
          .padding(20)
          .frame(maxWidth: .infinity, alignment: .leading)
      }
      Rectangle().fill(Theme.hairline).frame(height: 1)
      footer
    }
    .frame(width: 560, height: 440)
    .background(Theme.detailBackground)
    .interactiveDismissDisabled(updates.blocksDismissal)
  }

  private var header: some View {
    HStack(spacing: 11) {
      ZStack {
        RoundedRectangle(cornerRadius: 8, style: .continuous)
          .fill(
            LinearGradient(
              colors: [Theme.accent, Color(red: 0.42, green: 0.30, blue: 0.95)],
              startPoint: .topLeading,
              endPoint: .bottomTrailing
            )
          )
          .frame(width: 34, height: 34)
        Image(systemName: "arrow.down.circle.fill")
          .font(.system(size: 16, weight: .bold))
          .foregroundStyle(.white)
      }
      VStack(alignment: .leading, spacing: 2) {
        Text("Software Update")
          .font(.system(size: 15, weight: .bold))
          .foregroundStyle(Theme.primaryText)
        Text("Mutagen \(updates.currentVersionString)")
          .font(.system(size: 11))
          .foregroundStyle(Theme.tertiaryText)
      }
      Spacer()
    }
    .padding(.horizontal, 20)
    .padding(.vertical, 15)
  }

  @ViewBuilder
  private var content: some View {
    switch updates.state {
    case .idle:
      statusBlock(
        symbol: "arrow.clockwise",
        tint: Theme.accent,
        title: "Check for updates",
        message: "Look for the latest Mutagen release on GitHub."
      )

    case .checking:
      VStack(spacing: 14) {
        ProgressView()
          .controlSize(.large)
        Text("Checking GitHub Releases…")
          .font(.system(size: 13, weight: .medium))
          .foregroundStyle(Theme.secondaryText)
      }
      .frame(maxWidth: .infinity)
      .padding(.top, 28)

    case .upToDate(let current):
      statusBlock(
        symbol: "checkmark.circle.fill",
        tint: Theme.green,
        title: "You're up to date",
        message: "Mutagen \(current) is the latest available version."
      )

    case .available(let release):
      VStack(alignment: .leading, spacing: 14) {
        statusBlock(
          symbol: "sparkles",
          tint: Theme.accent,
          title: "Mutagen \(release.version) is available",
          message: "You have \(updates.currentVersionString)."
        )
        VStack(alignment: .leading, spacing: 8) {
          Text("RELEASE NOTES")
            .font(.system(size: 9, weight: .bold))
            .tracking(0.7)
            .foregroundStyle(Theme.tertiaryText)
          ReleaseNotesView(notes: release.notes)
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
              RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Theme.insetSurface)
            )
        }
      }

    case .downloading(let progress):
      VStack(alignment: .leading, spacing: 14) {
        Text("Downloading update")
          .font(.system(size: 15, weight: .bold))
          .foregroundStyle(Theme.primaryText)
        if let progress {
          ProgressView(value: progress)
            .progressViewStyle(.linear)
            .tint(Theme.accent)
          Text("\(Int(progress * 100))%")
            .font(.system(size: 11, design: .monospaced))
            .foregroundStyle(Theme.tertiaryText)
        } else {
          ProgressView()
        }
      }
      .padding(.top, 18)

    case .installing:
      VStack(spacing: 14) {
        ProgressView()
          .controlSize(.large)
        Text("Installing update")
          .font(.system(size: 15, weight: .bold))
          .foregroundStyle(Theme.primaryText)
        Text("Mutagen will relaunch automatically.")
          .font(.system(size: 12))
          .foregroundStyle(Theme.secondaryText)
      }
      .frame(maxWidth: .infinity)
      .padding(.top, 24)

    case .failed(let message):
      VStack(alignment: .leading, spacing: 12) {
        statusBlock(
          symbol: "exclamationmark.triangle.fill",
          tint: Theme.red,
          title: "Update failed",
          message: message
        )
        Text(
          "Release feed: \(updates.repository.owner)/\(updates.repository.name). Use Release Notes to open the GitHub page, then Check Again."
        )
        .font(.system(size: 11))
        .foregroundStyle(Theme.tertiaryText)
        .fixedSize(horizontal: false, vertical: true)
      }
    }
  }

  private var footer: some View {
    HStack(spacing: 8) {
      SecondaryButton(title: "Release Notes", symbolName: "safari") {
        updates.openReleasePage()
      }
      Spacer()
      if !updates.blocksDismissal {
        SecondaryButton(title: "Close") { dismiss() }
      }
      switch updates.state {
      case .available:
        PrimaryButton(title: "Install Update", symbolName: "arrow.down.circle.fill") {
          updates.installAvailableUpdate()
        }
      case .failed, .idle, .upToDate:
        PrimaryButton(title: "Check Again", symbolName: "arrow.clockwise") {
          updates.checkForUpdates()
        }
      case .checking, .downloading, .installing:
        if case .downloading = updates.state {
          SecondaryButton(title: "Cancel", tint: Theme.red) {
            updates.cancelDownload()
          }
        }
      }
    }
    .padding(.horizontal, 20)
    .padding(.vertical, 13)
  }

  private func statusBlock(
    symbol: String,
    tint: Color,
    title: String,
    message: String
  ) -> some View {
    HStack(alignment: .top, spacing: 12) {
      Image(systemName: symbol)
        .font(.system(size: 18, weight: .semibold))
        .foregroundStyle(tint)
        .frame(width: 22)
      VStack(alignment: .leading, spacing: 5) {
        Text(title)
          .font(.system(size: 15, weight: .bold))
          .foregroundStyle(Theme.primaryText)
        Text(message)
          .font(.system(size: 12))
          .foregroundStyle(Theme.secondaryText)
          .fixedSize(horizontal: false, vertical: true)
      }
      Spacer(minLength: 0)
    }
  }

}

private struct ReleaseNotesView: View {
  let notes: String

  var body: some View {
    let lines = notes.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
    VStack(alignment: .leading, spacing: 5) {
      if lines.allSatisfy({ $0.trimmingCharacters(in: .whitespaces).isEmpty }) {
        Text("No release notes were provided.")
      } else {
        ForEach(Array(lines.enumerated()), id: \.offset) { _, rawLine in
          let line = rawLine.trimmingCharacters(in: .whitespaces)
          if line.isEmpty {
            Color.clear.frame(height: 2)
          } else if line.hasPrefix("### ") {
            Text(cleaned(String(line.dropFirst(4))))
              .font(.system(size: 12, weight: .semibold))
              .foregroundStyle(Theme.primaryText)
          } else if line.hasPrefix("## ") {
            Text(cleaned(String(line.dropFirst(3))))
              .font(.system(size: 12.5, weight: .bold))
              .foregroundStyle(Theme.primaryText)
          } else if line.hasPrefix("# ") {
            Text(cleaned(String(line.dropFirst(2))))
              .font(.system(size: 13, weight: .bold))
              .foregroundStyle(Theme.primaryText)
          } else if line.hasPrefix("- ") || line.hasPrefix("* ") {
            HStack(alignment: .top, spacing: 6) {
              Text("•")
              Text(cleaned(String(line.dropFirst(2))))
            }
          } else {
            Text(cleaned(line))
          }
        }
      }
    }
    .font(.system(size: 11.5))
    .foregroundStyle(Theme.secondaryText)
  }

  private func cleaned(_ value: String) -> String {
    value
      .replacingOccurrences(of: "**", with: "")
      .replacingOccurrences(of: "__", with: "")
  }
}

/// A compact banner shown when a new release is available.
public struct UpdateBanner: View {
  @EnvironmentObject private var updates: UpdateController

  public init() {}

  public var body: some View {
    if case .available(let release) = updates.state {
      HStack(spacing: 10) {
        Image(systemName: "arrow.down.circle.fill")
          .font(.system(size: 15, weight: .semibold))
          .foregroundStyle(Theme.accent)
        VStack(alignment: .leading, spacing: 1) {
          Text("Mutagen \(release.version.description) is available")
            .font(.system(size: 11.5, weight: .semibold))
            .foregroundStyle(Theme.primaryText)
          Text("A new version is ready to install.")
            .font(.system(size: 10))
            .foregroundStyle(Theme.tertiaryText)
        }
        Spacer(minLength: 8)
        SecondaryButton(title: "Later") { updates.dismissBanner() }
        PrimaryButton(title: "View Update", symbolName: "arrow.down.circle") {
          updates.isPresented = true
        }
      }
      .padding(.horizontal, 12)
      .padding(.vertical, 8)
      .background(
        RoundedRectangle(cornerRadius: 9, style: .continuous)
          .fill(Color.white)
      )
      .overlay(
        RoundedRectangle(cornerRadius: 9, style: .continuous)
          .stroke(Theme.accent.opacity(0.25), lineWidth: 1)
      )
      .shadow(color: Color.black.opacity(0.10), radius: 8, y: 3)
      .padding(.horizontal, 16)
      .padding(.top, 10)
    }
  }
}
