import AppKit
import Combine
import MutagenCore
import SwiftUI

/// Holds the editable YAML text and the optional command name.
final class ProjectYAMLDraft: ObservableObject {
  @Published var text: String = ""
  @Published var command: String = ""
}

/// A built-in editor for a project's `mutagen.yml`.
public struct ProjectYAMLSheet: View {
  @EnvironmentObject var store: AppStore
  @Environment(\.dismiss) private var dismiss

  var project: MutagenProject
  @StateObject private var draft: ProjectYAMLDraft

  public init(project: MutagenProject) {
    self.project = project
    let draft = ProjectYAMLDraft()
    draft.text = project.configurationText ?? ""
    _draft = StateObject(wrappedValue: draft)
  }

  public var body: some View {
    VStack(spacing: 0) {
      header
      Rectangle().fill(Theme.hairline).frame(height: 1)

      VStack(alignment: .leading, spacing: 12) {
        HStack(spacing: 7) {
          Text(project.configurationPath ?? "No configuration file")
            .font(.system(size: 10.5, design: .monospaced))
            .foregroundStyle(Theme.secondaryText)
            .lineLimit(1)
            .truncationMode(.middle)
          Spacer()
          SecondaryButton(title: "Open Folder", symbolName: "folder") {
            NSWorkspace.shared.open(URL(fileURLWithPath: project.path))
          }
        }

        TextEditor(text: $draft.text)
          .font(.system(size: 11, design: .monospaced))
          .scrollContentBackground(.hidden)
          .padding(8)
          .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.white)
          )
          .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
              .stroke(Color.black.opacity(0.10), lineWidth: 1)
          )
          .frame(height: 390)

        VStack(alignment: .leading, spacing: 6) {
          Text("RUN A PROJECT COMMAND")
            .font(.system(size: 9, weight: .bold))
            .tracking(0.6)
            .foregroundStyle(Theme.tertiaryText)
          HStack(spacing: 7) {
            TextField("command name declared under commands:", text: $draft.command)
              .textFieldStyle(.plain)
              .font(.system(size: 11, design: .monospaced))
              .padding(.horizontal, 8)
              .padding(.vertical, 6)
              .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Theme.insetSurface)
              )
              .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                  .stroke(Color.black.opacity(0.09), lineWidth: 1)
              )
            SecondaryButton(title: "Save & Run", symbolName: "play.fill") {
              guard project.configurationPath != nil else { return }
              guard store.updateProjectYAML(project, text: draft.text) else { return }
              DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                store.runProjectCommand(project, command: draft.command)
              }
            }
          }
        }
      }
      .padding(20)

      Rectangle().fill(Theme.hairline).frame(height: 1)
      footer
    }
    .frame(width: 760, height: 620)
    .background(Theme.detailBackground)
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
        Image(systemName: "curlybraces")
          .font(.system(size: 14, weight: .bold))
          .foregroundStyle(.white)
      }
      VStack(alignment: .leading, spacing: 2) {
        Text("Edit \(project.name)")
          .font(.system(size: 15, weight: .bold))
          .foregroundStyle(Theme.primaryText)
        Text("The YAML file is the source of truth for this project.")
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
      SecondaryButton(title: "Cancel", action: { dismiss() })
      PrimaryButton(title: "Save YAML", symbolName: "checkmark") {
        if store.updateProjectYAML(project, text: draft.text) {
          dismiss()
        }
      }
    }
    .padding(.horizontal, 20)
    .padding(.vertical, 13)
  }
}
