import Combine
import MutagenCore
import SwiftUI

/// Holds the name that is currently being typed into the rename field.
///
/// The text lives in a reference type so that the sheet can own it with
/// `@StateObject`. Plain `@State` cannot be used in this project: the macOS 27
/// SDK declares it as a macro and the matching `SwiftUIMacros` plugin is not
/// part of the Command Line Tools installation.
final class RenameSessionDraft: ObservableObject {
  @Published var name: String = ""
}

/// The sheet that gives a session a different display name.
///
/// The Mutagen daemon has no command for renaming a session, so the name
/// entered here is stored by the app and shown everywhere the session is
/// listed. The daemon name stays untouched and is displayed underneath, so
/// it is always obvious which is which.
public struct RenameSessionSheet: View {
  @EnvironmentObject var store: AppStore
  @Environment(\.dismiss) private var dismiss

  var session: SyncSession

  @StateObject private var draft: RenameSessionDraft
  @FocusState private var isNameFocused: Bool

  public init(session: SyncSession) {
    self.session = session
    let draft = RenameSessionDraft()
    draft.name = session.title
    _draft = StateObject(wrappedValue: draft)
  }

  public var body: some View {
    VStack(spacing: 0) {
      header
      Rectangle().fill(Theme.hairline).frame(height: 1)

      VStack(alignment: .leading, spacing: 12) {
        VStack(alignment: .leading, spacing: 6) {
          Text("NAME")
            .font(.system(size: 9.5, weight: .bold))
            .tracking(0.7)
            .foregroundStyle(Theme.tertiaryText)
          TextField("e.g. website-assets", text: $draft.name)
            .textFieldStyle(.plain)
            .font(.system(size: 12))
            .foregroundStyle(Theme.primaryText)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Color.white))
            .overlay(
              RoundedRectangle(cornerRadius: 7, style: .continuous)
                .stroke(Color.black.opacity(0.13), lineWidth: 1)
            )
            .focused($isNameFocused)
            .onSubmit { save() }
        }

        VStack(alignment: .leading, spacing: 3) {
          Text("DAEMON NAME")
            .font(.system(size: 9.5, weight: .bold))
            .tracking(0.7)
            .foregroundStyle(Theme.tertiaryText)
          Text(session.daemonName)
            .font(.system(size: 11, design: .monospaced))
            .foregroundStyle(Theme.secondaryText)
          Text("Mutagen cannot rename a session, so this name only exists in the app.")
            .font(.system(size: 10))
            .foregroundStyle(Theme.tertiaryText)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      .padding(20)

      Rectangle().fill(Theme.hairline).frame(height: 1)
      footer
    }
    .frame(width: 420)
    .background(Theme.detailBackground)
    .onAppear {
      isNameFocused = true
    }
  }

  private var header: some View {
    HStack(alignment: .top, spacing: 11) {
      ZStack {
        RoundedRectangle(cornerRadius: 8, style: .continuous)
          .fill(
            LinearGradient(
              colors: [Theme.accent, Color(red: 0.42, green: 0.30, blue: 0.95)],
              startPoint: .topLeading,
              endPoint: .bottomTrailing
            )
          )
          .frame(width: 30, height: 30)
        Image(systemName: "pencil")
          .font(.system(size: 14, weight: .bold))
          .foregroundStyle(.white)
      }
      VStack(alignment: .leading, spacing: 2) {
        Text("Rename Session")
          .font(.system(size: 15, weight: .bold))
          .foregroundStyle(Theme.primaryText)
        Text("Change the name this session is listed under.")
          .font(.system(size: 11.5))
          .foregroundStyle(Theme.secondaryText)
      }
      Spacer()
    }
    .padding(.horizontal, 20)
    .padding(.top, 16)
    .padding(.bottom, 14)
  }

  private var footer: some View {
    HStack(spacing: 9) {
      Spacer()
      SecondaryButton(title: "Cancel") { dismiss() }
      PrimaryButton(title: "Save", symbolName: "checkmark") { save() }
    }
    .padding(.horizontal, 20)
    .padding(.vertical, 13)
  }

  private func save() {
    store.rename(session, to: draft.name)
    dismiss()
  }
}
