import AppKit
import Combine
import SwiftUI

// MARK: - Clipboard

/// Small wrapper around the system pasteboard.
public enum Clipboard {
  /// Copies a string to the general pasteboard.
  public static func copy(_ text: String) {
    let pasteboard = NSPasteboard.general
    pasteboard.clearContents()
    pasteboard.setString(text, forType: .string)
  }
}

// MARK: - Feedback

/// Tracks the short-lived "Copied" confirmation of a copy button.
///
/// The state lives in an `ObservableObject` because this project cannot use
/// `@State`: the macOS 27 SDK declares it as a macro and the matching plugin
/// is not part of the Command Line Tools installation.
final class CopyFeedbackModel: ObservableObject {
  @Published var copied = false
  private var resetTask: Task<Void, Never>?

  func markCopied() {
    copied = true
    resetTask?.cancel()
    resetTask = Task { @MainActor [weak self] in
      try? await Task.sleep(for: .seconds(1.6))
      guard !Task.isCancelled else { return }
      self?.copied = false
    }
  }

  deinit {
    resetTask?.cancel()
  }
}

// MARK: - Copy Button

/// A bordered button that copies a string and briefly confirms the copy.
public struct CopyButton: View {
  var text: String
  var help: String

  @StateObject private var feedback = CopyFeedbackModel()

  public init(text: String, help: String = "Copy to clipboard") {
    self.text = text
    self.help = help
  }

  public var body: some View {
    Button {
      Clipboard.copy(text)
      feedback.markCopied()
    } label: {
      HStack(spacing: 4) {
        Image(systemName: feedback.copied ? "checkmark" : "doc.on.doc")
          .font(.system(size: 9.5, weight: .semibold))
        Text(feedback.copied ? "Copied" : "Copy")
          .font(.system(size: 10.5, weight: .semibold))
      }
      .foregroundStyle(feedback.copied ? Theme.green : Theme.secondaryText)
      .padding(.horizontal, 7)
      .padding(.vertical, 3.5)
      .background(
        RoundedRectangle(cornerRadius: 5, style: .continuous)
          .fill(Color.white)
      )
      .overlay(
        RoundedRectangle(cornerRadius: 5, style: .continuous)
          .stroke(Color.black.opacity(0.12), lineWidth: 1)
      )
    }
    .buttonStyle(.plain)
    .help(help)
  }
}

// MARK: - Window Activation

/// Makes sure the app is active and its key window can receive keyboard input.
///
/// A sheet presented while the process is not the active application can open
/// without a first responder, which makes its text fields impossible to type
/// into. Activating the app before focusing a field avoids that.
public enum WindowActivation {
  public static func activate() {
    // The preview renderer runs without an NSApplication instance.
    guard let app = NSApp else { return }
    app.activate(ignoringOtherApps: true)
    app.keyWindow?.makeKeyAndOrderFront(nil)
  }
}
