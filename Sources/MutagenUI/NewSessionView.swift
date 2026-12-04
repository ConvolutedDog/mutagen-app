import MutagenCore
import SwiftUI

// MARK: - Sheet Mode

/// How the session sheet was opened.
public enum SessionSheetMode: Sendable {
  /// Create a brand-new session.
  case create
  /// Change the settings of a live session.
  case edit(SyncSession)
  /// Change the saved recipe of an archived session.
  case editArchived(ArchivedSession)

  public var title: String {
    switch self {
    case .create: return "New Sync Session"
    case .edit: return "Edit Sync Session"
    case .editArchived: return "Edit Archived Session"
    }
  }

  public var subtitle: String {
    switch self {
    case .create:
      return "Connect two locations and keep their files in sync."
    case .edit:
      return "Saving applies the changes by restarting the session."
    case .editArchived:
      return "Update the recipe used when this session is restarted."
    }
  }

  public var actionTitle: String {
    switch self {
    case .create: return "Create Session"
    case .edit, .editArchived: return "Save Changes"
    }
  }

  public var actionSymbol: String {
    switch self {
    case .create: return "plus"
    case .edit, .editArchived: return "checkmark"
    }
  }
}

// MARK: - New Session View

/// A friendly wizard for creating a session, editing a live one, or editing
/// the saved configuration of an archived one.
public struct NewSessionView: View {
  @EnvironmentObject var store: AppStore
  @Environment(\.dismiss) private var dismiss

  var mode: SessionSheetMode

  /// The folder browser is a full-width inline panel, not a nested sheet:
  /// that keeps the whole sheet usable for a VSCode-style browsing experience.
  @StateObject private var browser: FileBrowserModel

  /// Focus state for the fields of the wizard.
  @FocusState private var focusedField: Field?

  private enum Field: Hashable {
    case name
    case alphaPath
    case betaPath
  }

  public static let panelSize = CGSize(width: 720, height: 656)

  public init(mode: SessionSheetMode = .create) {
    self.mode = mode
    _browser = StateObject(wrappedValue: FileBrowserModel())
  }

  public var body: some View {
    Group {
      if browser.isOpen {
        FileBrowserPanel(
          model: browser,
          onCancel: { browser.close() },
          onChoose: { chooseFolder($0) }
        )
      } else {
        form
      }
    }
    .frame(width: Self.panelSize.width, height: Self.panelSize.height)
    .background(Theme.detailBackground)
    .interactiveDismissDisabled(store.isSheetOperationInFlight)
    .alert("Duplicate session", isPresented: duplicateAlertBinding) {
      Button("OK", role: .cancel) { store.duplicateWarning = nil }
    } message: {
      Text(store.duplicateWarning ?? "")
    }
  }

  // MARK: Form

  private var form: some View {
    VStack(spacing: 0) {
      header
      Rectangle().fill(Theme.hairline).frame(height: 1)

      ScrollableStack {
        VStack(alignment: .leading, spacing: 16) {
          nameField
          endpointRow
          behaviorSection
          advancedSection
          commandPreview
        }
        .padding(20)
      }

      Rectangle().fill(Theme.hairline).frame(height: 1)
      footer
    }
    .background(Theme.detailBackground)
    .onAppear(perform: focusNameField)
  }

  /// Focus is applied after the sheet has become key.
  ///
  /// A sheet that appears before the window is active can open without a
  /// first responder, which is exactly the "cannot type into the dialog"
  /// symptom. Activating the app and delaying the focus fixes both.
  private func focusNameField() {
    WindowActivation.activate()
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
      focusedField = .name
    }
  }

  // MARK: Header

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
        Image(systemName: "arrow.triangle.2.circlepath")
          .font(.system(size: 15, weight: .bold))
          .foregroundStyle(.white)
      }
      VStack(alignment: .leading, spacing: 2) {
        Text(mode.title)
          .font(.system(size: 15, weight: .bold))
          .foregroundStyle(Theme.primaryText)
        Text(mode.subtitle)
          .font(.system(size: 11.5))
          .foregroundStyle(Theme.secondaryText)
      }
      Spacer()
    }
    .padding(.horizontal, 20)
    .padding(.top, 16)
    .padding(.bottom, 14)
  }

  // MARK: Name

  private var nameField: some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack(spacing: 6) {
        Text("NAME")
          .font(.system(size: 9.5, weight: .bold))
          .tracking(0.7)
          .foregroundStyle(Theme.tertiaryText)
        if case .edit = mode {
          Text("also the name stored in the Mutagen daemon")
            .font(.system(size: 9.5))
            .foregroundStyle(Theme.tertiaryText)
        }
        Spacer()
      }
      TextField("e.g. website-assets", text: $store.draft.name)
        .textFieldStyle(.plain)
        .font(.system(size: 12))
        .focused($focusedField, equals: .name)
        .foregroundStyle(Theme.primaryText)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
          RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Color.white)
        )
        .overlay(
          RoundedRectangle(cornerRadius: 7, style: .continuous)
            .stroke(Color.black.opacity(0.13), lineWidth: 1)
        )
    }
  }

  // MARK: Endpoints

  private var endpointRow: some View {
    HStack(alignment: .top, spacing: 14) {
      endpointEditor(
        side: .alpha,
        title: "Alpha",
        caption: "The source side of the synchronization",
        accent: Theme.blue,
        pathFocus: .alphaPath,
        protocolBinding: $store.draft.alphaProtocol,
        pathBinding: $store.draft.alphaPath,
        userBinding: $store.draft.alphaUser,
        hostBinding: $store.draft.alphaHost,
        portBinding: $store.draft.alphaPort
      )
      endpointEditor(
        side: .beta,
        title: "Beta",
        caption: "The destination side of the synchronization",
        accent: Theme.purple,
        pathFocus: .betaPath,
        protocolBinding: $store.draft.betaProtocol,
        pathBinding: $store.draft.betaPath,
        userBinding: $store.draft.betaUser,
        hostBinding: $store.draft.betaHost,
        portBinding: $store.draft.betaPort
      )
    }
  }

  private func endpointEditor(
    side: FileSide,
    title: String,
    caption: String,
    accent: Color,
    pathFocus: Field,
    protocolBinding: Binding<EndpointProtocol>,
    pathBinding: Binding<String>,
    userBinding: Binding<String>,
    hostBinding: Binding<String>,
    portBinding: Binding<String>
  ) -> some View {
    let proto = protocolBinding.wrappedValue
    let remoteHostMissing =
      proto != .local && hostBinding.wrappedValue.trimmingCharacters(in: .whitespaces).isEmpty

    return VStack(alignment: .leading, spacing: 7) {
      HStack(spacing: 6) {
        Text(title.uppercased())
          .font(.system(size: 9.5, weight: .bold))
          .tracking(0.7)
          .foregroundStyle(accent)
        Text(caption)
          .font(.system(size: 10))
          .foregroundStyle(Theme.tertiaryText)
          .lineLimit(1)
          .truncationMode(.tail)
        Spacer(minLength: 0)
      }

      Card(padding: 12) {
        VStack(alignment: .leading, spacing: 10) {
          HStack(spacing: 6) {
            ForEach(EndpointProtocol.allCases, id: \.self) { option in
              ProtocolButton(
                option: option,
                isSelected: protocolBinding.wrappedValue == option
              ) {
                protocolBinding.wrappedValue = option
              }
            }
            Spacer(minLength: 0)
          }

          if proto != .local {
            HStack(spacing: 7) {
              if proto == .ssh {
                field("User", text: userBinding, placeholder: "deploy")
                field("Host", text: hostBinding, placeholder: "example.com")
                field("Port", text: portBinding, placeholder: "22")
              } else {
                field("User", text: userBinding, placeholder: "root")
                field("Container", text: hostBinding, placeholder: "container-name")
              }
            }
          }

          VStack(alignment: .leading, spacing: 4) {
            Text("PATH")
              .font(.system(size: 8.5, weight: .bold))
              .tracking(0.5)
              .foregroundStyle(Theme.tertiaryText)
            HStack(spacing: 6) {
              TextField(
                proto == .local ? "/Users/you/folder" : "/srv/data",
                text: pathBinding
              )
              .textFieldStyle(.plain)
              .font(.system(size: 11, design: .monospaced))
              .focused($focusedField, equals: pathFocus)
              .foregroundStyle(Theme.primaryText)
              .layoutPriority(1)
              .padding(.horizontal, 8)
              .padding(.vertical, 6)
              .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Theme.insetSurface)
              )
              .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                  .stroke(Color.black.opacity(0.09), lineWidth: 1)
              )

              SecondaryButton(
                title: proto == .local ? "Browse…" : "Connect & Browse…",
                symbolName: "folder"
              ) {
                openBrowser(
                  side: side,
                  proto: proto,
                  path: pathBinding.wrappedValue,
                  user: userBinding.wrappedValue,
                  host: hostBinding.wrappedValue,
                  port: portBinding.wrappedValue
                )
              }
              .disabled(remoteHostMissing)
              .opacity(remoteHostMissing ? 0.5 : 1)
              .help(
                remoteHostMissing
                  ? "Enter a host first"
                  : "Browse folders on this \(proto == .local ? "Mac" : "endpoint")"
              )
            }
          }
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  private func field(_ title: String, text: Binding<String>, placeholder: String) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(title.uppercased())
        .font(.system(size: 8.5, weight: .bold))
        .tracking(0.5)
        .foregroundStyle(Theme.tertiaryText)
      TextField(placeholder, text: text)
        .textFieldStyle(.plain)
        .font(.system(size: 11, design: .monospaced))
        .foregroundStyle(Theme.primaryText)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
          RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Theme.insetSurface)
        )
        .overlay(
          RoundedRectangle(cornerRadius: 6, style: .continuous)
            .stroke(Color.black.opacity(0.09), lineWidth: 1)
        )
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  // MARK: Behavior

  private var behaviorSection: some View {
    VStack(alignment: .leading, spacing: 7) {
      Text("BEHAVIOR")
        .font(.system(size: 9.5, weight: .bold))
        .tracking(0.7)
        .foregroundStyle(Theme.tertiaryText)

      Card(padding: 12) {
        VStack(alignment: .leading, spacing: 9) {
          HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
              Text("MODE")
                .font(.system(size: 8.5, weight: .bold))
                .tracking(0.5)
                .foregroundStyle(Theme.tertiaryText)
              Picker("Mode", selection: $store.draft.mode) {
                ForEach(SyncMode.allCases, id: \.self) { mode in
                  Text(mode.displayName).tag(mode)
                }
              }
              .pickerStyle(.menu)
              .labelsHidden()
              .font(.system(size: 12))
              .fixedSize()
            }
            VStack(alignment: .leading, spacing: 3) {
              Text("DESCRIPTION")
                .font(.system(size: 8.5, weight: .bold))
                .tracking(0.5)
                .foregroundStyle(Theme.tertiaryText)
              Text(store.draft.mode.explanation)
                .font(.system(size: 10.5))
                .foregroundStyle(Theme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
          }

          Rectangle().fill(Theme.hairline).frame(height: 1)

          HStack(spacing: 18) {
            Toggle("Create paused", isOn: $store.draft.advanced.paused)
              .toggleStyle(.switch)
              .font(.system(size: 11.5))
              .tint(Theme.accent)
              .fixedSize()

            Toggle("Ignore version control directories", isOn: $store.draft.ignoreVCS)
              .toggleStyle(.switch)
              .font(.system(size: 11.5))
              .tint(Theme.accent)
              .fixedSize()

            Spacer(minLength: 0)
          }

          VStack(alignment: .leading, spacing: 4) {
            Text("IGNORE PATTERNS")
              .font(.system(size: 8.5, weight: .bold))
              .tracking(0.5)
              .foregroundStyle(Theme.tertiaryText)
            TextField("node_modules, *.log", text: $store.draft.ignore)
              .textFieldStyle(.plain)
              .font(.system(size: 11, design: .monospaced))
              .foregroundStyle(Theme.primaryText)
              .padding(.horizontal, 8)
              .padding(.vertical, 6)
              .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Theme.insetSurface)
              )
              .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                  .stroke(Color.black.opacity(0.09), lineWidth: 1)
              )
          }
        }
      }
    }
  }

  // MARK: Advanced

  private var advancedSection: some View {
    VStack(alignment: .leading, spacing: 7) {
      Button {
        store.showAdvancedOptions.toggle()
      } label: {
        HStack(spacing: 6) {
          Image(systemName: "slider.horizontal.3")
            .font(.system(size: 9.5, weight: .bold))
            .foregroundStyle(Theme.tertiaryText)
          Text("ADVANCED OPTIONS")
            .font(.system(size: 9.5, weight: .bold))
            .tracking(0.7)
            .foregroundStyle(Theme.tertiaryText)
          Spacer()
          Text(store.showAdvancedOptions ? "Hide" : "Show")
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(Theme.accent)
          Image(systemName: store.showAdvancedOptions ? "chevron.up" : "chevron.down")
            .font(.system(size: 8.5, weight: .bold))
            .foregroundStyle(Theme.tertiaryText)
        }
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)

      if store.showAdvancedOptions {
        advancedContent
      }
    }
  }

  private var advancedContent: some View {
    Card(padding: 12) {
      VStack(alignment: .leading, spacing: 10) {
        advancedField("LABELS", "project=aurora, env=production", $store.draft.labelsText)
        Toggle(
          "Ignore the global Mutagen configuration file",
          isOn: $store.draft.advanced.noGlobalConfiguration
        )
        .toggleStyle(.switch)
        .font(.system(size: 11.5))
        .tint(Theme.accent)
        advancedField(
          "CONFIGURATION FILES", "/path/defaults.yml, /path/team.yml",
          $store.draft.advanced.configurationFiles)

        advancedRow(
          ("HASH", "sha1 | sha256 | xxh128", $store.draft.advanced.hash),
          ("MAX ENTRY COUNT", "e.g. 500000", $store.draft.advanced.maxEntryCount)
        )
        advancedRow(
          ("MAX STAGING SIZE", "e.g. 1 GB", $store.draft.advanced.maxStagingFileSize),
          ("PROBE MODE", "probe | assume", $store.draft.advanced.probeMode)
        )
        advancedRow(
          ("SCAN MODE", "full | accelerated", $store.draft.advanced.scanMode),
          ("STAGE MODE", "mutagen | neighboring", $store.draft.advanced.stageMode)
        )
        advancedRow(
          ("SYMLINK MODE", "ignore | portable | posix-raw", $store.draft.advanced.symlinkMode),
          ("WATCH MODE", "portable | force-poll | no-watch", $store.draft.advanced.watchMode)
        )
        advancedRow(
          ("WATCH INTERVAL", "seconds", $store.draft.advanced.watchPollingInterval),
          ("IGNORE SYNTAX", "mutagen | docker", $store.draft.advanced.ignoreSyntax)
        )
        advancedRow(
          ("PERMISSIONS", "portable | manual", $store.draft.advanced.permissionsMode),
          ("DEFAULT FILE MODE", "e.g. 0644", $store.draft.advanced.defaultFileMode)
        )
        advancedRow(
          ("DEFAULT DIR MODE", "e.g. 0755", $store.draft.advanced.defaultDirectoryMode),
          ("DEFAULT OWNER", "user", $store.draft.advanced.defaultOwner)
        )
        advancedRow(
          ("DEFAULT GROUP", "group", $store.draft.advanced.defaultGroup),
          ("COMPRESSION", "none | deflate | zstandard", $store.draft.advanced.compression)
        )

        Rectangle().fill(Theme.hairline).frame(height: 1)
        sideOverrideTable
      }
    }
  }

  private func advancedField(
    _ title: String, _ placeholder: String, _ text: Binding<String>
  ) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(title)
        .font(.system(size: 8.5, weight: .bold))
        .tracking(0.5)
        .foregroundStyle(Theme.tertiaryText)
      TextField(placeholder, text: text)
        .textFieldStyle(.plain)
        .font(.system(size: 10.5, design: .monospaced))
        .foregroundStyle(Theme.primaryText)
        .padding(.horizontal, 7)
        .padding(.vertical, 5)
        .background(
          RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Theme.insetSurface)
        )
        .overlay(
          RoundedRectangle(cornerRadius: 5, style: .continuous)
            .stroke(Color.black.opacity(0.08), lineWidth: 1)
        )
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  private func advancedRow(
    _ first: (String, String, Binding<String>),
    _ second: (String, String, Binding<String>)
  ) -> some View {
    HStack(alignment: .top, spacing: 9) {
      advancedField(first.0, first.1, first.2)
      advancedField(second.0, second.1, second.2)
    }
  }

  private var sideOverrideTable: some View {
    VStack(alignment: .leading, spacing: 7) {
      HStack(spacing: 8) {
        Text("PER-ENDPOINT OVERRIDES")
          .font(.system(size: 8.5, weight: .bold))
          .tracking(0.5)
          .foregroundStyle(Theme.tertiaryText)
          .frame(width: 140, alignment: .leading)
        Text("ALPHA")
          .font(.system(size: 8.5, weight: .bold))
          .foregroundStyle(Theme.blue)
          .frame(maxWidth: .infinity, alignment: .leading)
        Text("BETA")
          .font(.system(size: 8.5, weight: .bold))
          .foregroundStyle(Theme.purple)
          .frame(maxWidth: .infinity, alignment: .leading)
      }

      sideOverrideRow(
        "Probe mode", "probe | assume",
        $store.draft.advanced.alpha.probeMode,
        $store.draft.advanced.beta.probeMode)
      sideOverrideRow(
        "Scan mode", "full | accelerated",
        $store.draft.advanced.alpha.scanMode,
        $store.draft.advanced.beta.scanMode)
      sideOverrideRow(
        "Stage mode", "mutagen | neighboring",
        $store.draft.advanced.alpha.stageMode,
        $store.draft.advanced.beta.stageMode)
      sideOverrideRow(
        "Watch mode", "portable | force-poll | no-watch",
        $store.draft.advanced.alpha.watchMode,
        $store.draft.advanced.beta.watchMode)
      sideOverrideRow(
        "Watch interval", "seconds",
        $store.draft.advanced.alpha.watchPollingInterval,
        $store.draft.advanced.beta.watchPollingInterval)
      sideOverrideRow(
        "File mode", "0644",
        $store.draft.advanced.alpha.defaultFileMode,
        $store.draft.advanced.beta.defaultFileMode)
      sideOverrideRow(
        "Dir mode", "0755",
        $store.draft.advanced.alpha.defaultDirectoryMode,
        $store.draft.advanced.beta.defaultDirectoryMode)
      sideOverrideRow(
        "Owner", "user",
        $store.draft.advanced.alpha.defaultOwner,
        $store.draft.advanced.beta.defaultOwner)
      sideOverrideRow(
        "Group", "group",
        $store.draft.advanced.alpha.defaultGroup,
        $store.draft.advanced.beta.defaultGroup)
      sideOverrideRow(
        "Compression", "none | deflate | zstandard",
        $store.draft.advanced.alpha.compression,
        $store.draft.advanced.beta.compression)
    }
  }

  private func sideOverrideRow(
    _ title: String, _ placeholder: String,
    _ alpha: Binding<String>, _ beta: Binding<String>
  ) -> some View {
    HStack(spacing: 8) {
      Text(title)
        .font(.system(size: 10))
        .foregroundStyle(Theme.secondaryText)
        .frame(width: 140, alignment: .leading)
      sideOverrideField(placeholder, alpha)
      sideOverrideField(placeholder, beta)
    }
  }

  private func sideOverrideField(_ placeholder: String, _ text: Binding<String>) -> some View {
    TextField(placeholder, text: text)
      .textFieldStyle(.plain)
      .font(.system(size: 10, design: .monospaced))
      .foregroundStyle(Theme.primaryText)
      .padding(.horizontal, 6)
      .padding(.vertical, 4)
      .background(
        RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Theme.insetSurface)
      )
      .overlay(
        RoundedRectangle(cornerRadius: 5, style: .continuous)
          .stroke(Color.black.opacity(0.08), lineWidth: 1)
      )
      .frame(maxWidth: .infinity)
  }

  // MARK: Command Preview

  private var commandPreview: some View {
    VStack(alignment: .leading, spacing: 7) {
      HStack(spacing: 6) {
        Text("EQUIVALENT COMMAND")
          .font(.system(size: 9.5, weight: .bold))
          .tracking(0.7)
          .foregroundStyle(Theme.tertiaryText)
        Spacer()
        CopyButton(text: store.draft.commandPreview)
        Text("CLI escape hatch")
          .font(.system(size: 9.5))
          .foregroundStyle(Theme.tertiaryText)
      }
      Text(store.draft.commandPreview)
        .font(.system(size: 10.5, design: .monospaced))
        .foregroundStyle(Theme.primaryText)
        .lineLimit(8)
        .fixedSize(horizontal: false, vertical: true)
        .textSelection(.enabled)
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Theme.insetSurface))
        .overlay(
          RoundedRectangle(cornerRadius: 7, style: .continuous)
            .stroke(Color.black.opacity(0.07), lineWidth: 1)
        )
    }
  }

  // MARK: Footer

  private var footer: some View {
    HStack(spacing: 9) {
      if store.isSheetOperationInFlight {
        HStack(spacing: 6) {
          ProgressView()
            .controlSize(.small)
          Text(operationLabel)
            .font(.system(size: 11))
            .foregroundStyle(Theme.secondaryText)
        }
      } else if let error = store.sheetOperationError {
        Label(error, systemImage: "exclamationmark.triangle.fill")
          .font(.system(size: 11))
          .foregroundStyle(Theme.red)
          .lineLimit(2)
          .fixedSize(horizontal: false, vertical: true)
      } else if !store.draft.isValid {
        Label("Enter a path for both endpoints", systemImage: "exclamationmark.circle")
          .font(.system(size: 11))
          .foregroundStyle(Theme.tertiaryText)
      }
      Spacer()
      SecondaryButton(title: "Cancel", action: { dismiss() })
        .disabled(store.isSheetOperationInFlight)
      PrimaryButton(
        title: mode.actionTitle,
        symbolName: mode.actionSymbol,
        tint: store.draft.isValid ? Theme.accent : Theme.gray
      ) {
        apply()
      }
      .disabled(!store.draft.isValid || store.isSheetOperationInFlight)
    }
    .padding(.horizontal, 20)
    .padding(.vertical, 13)
  }

  // MARK: Actions

  private func apply() {
    guard store.draft.isValid else {
      store.notify("Enter a path for both endpoints", isError: true)
      return
    }
    switch mode {
    case .create:
      if let message = store.syncDuplicateMessage(for: store.draft) {
        store.duplicateWarning = message
        return
      }
      store.createSession(from: store.draft)
    case .edit(let session):
      if let message = store.syncDuplicateMessage(
        for: store.draft, excluding: session.identifier)
      {
        store.duplicateWarning = message
        return
      }
      store.applyEdit(session, draft: store.draft)
    case .editArchived(let archived):
      store.updateArchived(archived, draft: store.draft)
      dismiss()
    }
  }

  private var operationLabel: String {
    switch mode {
    case .create: return "Creating…"
    case .edit, .editArchived: return "Saving…"
    }
  }

  private var duplicateAlertBinding: Binding<Bool> {
    Binding(
      get: { store.duplicateWarning != nil },
      set: { if !$0 { store.duplicateWarning = nil } }
    )
  }

  /// Opens the folder browser for one endpoint editor.
  private func openBrowser(
    side: FileSide,
    proto: EndpointProtocol,
    path: String,
    user: String,
    host: String,
    port: String
  ) {
    let trimmedHost = host.trimmingCharacters(in: .whitespacesAndNewlines)
    let trimmedUser = user.trimmingCharacters(in: .whitespacesAndNewlines)
    let target: FileSystemTarget
    switch proto {
    case .local:
      target = .local
    case .ssh:
      guard !trimmedHost.isEmpty else { return }
      target = .ssh(
        user: trimmedUser.isEmpty ? nil : trimmedUser,
        host: trimmedHost,
        port: UInt16(port)
      )
    case .docker:
      guard !trimmedHost.isEmpty else { return }
      target = .docker(
        container: trimmedHost,
        user: trimmedUser.isEmpty ? nil : trimmedUser
      )
    }
    let title = target.displayName
    browser.open(
      side: side,
      target: target,
      targetName: title,
      initialPath: path.trimmingCharacters(in: .whitespacesAndNewlines)
    )
  }

  /// Writes the chosen folder back into the field that opened the browser.
  private func chooseFolder(_ path: String) {
    switch browser.side {
    case .alpha:
      store.draft.alphaPath = path
    case .beta:
      store.draft.betaPath = path
    }
    browser.close()
  }
}

/// A selectable transport button used in the endpoint editor.
private struct ProtocolButton: View {
  var option: EndpointProtocol
  var isSelected: Bool
  var action: () -> Void

  var body: some View {
    Button(action: action) {
      HStack(spacing: 5) {
        Image(systemName: option.symbolName)
          .font(.system(size: 10, weight: .semibold))
        Text(option.chipLabel)
          .font(.system(size: 11, weight: .medium))
      }
      .foregroundStyle(isSelected ? .white : Theme.secondaryText)
      .padding(.horizontal, 9)
      .padding(.vertical, 5)
      .background(
        RoundedRectangle(cornerRadius: 6, style: .continuous)
          .fill(isSelected ? Theme.accent : Theme.insetSurface)
      )
    }
    .buttonStyle(.plain)
  }
}
