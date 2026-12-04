import MutagenCore
import SwiftUI

/// How the port-forwarding sheet was opened.
public enum ForwardingSheetMode: Sendable {
  case create
  case edit(ForwardingSession)

  public var title: String {
    switch self {
    case .create: return "New Port Forward"
    case .edit: return "Edit Port Forward"
    }
  }

  public var subtitle: String {
    switch self {
    case .create:
      return "Expose a local listener to a service on another endpoint."
    case .edit:
      return "Saving restarts the forward with the new configuration."
    }
  }

  public var actionTitle: String {
    switch self {
    case .create: return "Create Forward"
    case .edit: return "Save Changes"
    }
  }

  public var actionSymbol: String {
    switch self {
    case .create: return "plus"
    case .edit: return "checkmark"
    }
  }
}

/// The create/edit sheet for a port-forwarding session.
public struct NewForwardingView: View {
  @EnvironmentObject var store: AppStore
  @Environment(\.dismiss) private var dismiss

  var mode: ForwardingSheetMode
  @FocusState private var focusedField: Field?

  private enum Field: Hashable {
    case name
    case address
  }

  public static let panelSize = CGSize(width: 720, height: 640)

  public init(mode: ForwardingSheetMode = .create) {
    self.mode = mode
  }

  public var body: some View {
    VStack(spacing: 0) {
      header
      Rectangle().fill(Theme.hairline).frame(height: 1)

      ScrollableStack {
        VStack(alignment: .leading, spacing: 16) {
          nameField
          reverseForwardHint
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
    .frame(width: Self.panelSize.width, height: Self.panelSize.height)
    .background(Theme.detailBackground)
    .interactiveDismissDisabled(store.isSheetOperationInFlight)
    .alert("Duplicate port forward", isPresented: duplicateAlertBinding) {
      Button("OK", role: .cancel) { store.duplicateWarning = nil }
    } message: {
      Text(store.duplicateWarning ?? "")
    }
    .onAppear {
      WindowActivation.activate()
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
        focusedField = .name
      }
    }
  }

  // MARK: Header

  @ViewBuilder
  private var reverseForwardHint: some View {
    if store.forwardingDraft.source.transport != .local {
      Label(
        "Reverse forward: the listener is created on the remote source endpoint.",
        systemImage: "arrow.uturn.left"
      )
      .font(.system(size: 10.5))
      .foregroundStyle(Theme.amber)
      .padding(.horizontal, 10)
      .padding(.vertical, 7)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(
        RoundedRectangle(cornerRadius: 6, style: .continuous)
          .fill(Theme.amber.opacity(0.08))
      )
    }
  }

  private var header: some View {
    HStack(alignment: .top, spacing: 11) {
      ZStack {
        RoundedRectangle(cornerRadius: 8, style: .continuous)
          .fill(
            LinearGradient(
              colors: [Theme.blue, Theme.accent],
              startPoint: .topLeading,
              endPoint: .bottomTrailing
            )
          )
          .frame(width: 30, height: 30)
        Image(systemName: "network")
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
      Text("NAME")
        .font(.system(size: 9.5, weight: .bold))
        .tracking(0.7)
        .foregroundStyle(Theme.tertiaryText)
      TextField("e.g. postgres-proxy", text: $store.forwardingDraft.name)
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
        title: "Source",
        caption: "Where the listener is created",
        accent: Theme.blue,
        draft: $store.forwardingDraft.source
      )
      endpointEditor(
        title: "Destination",
        caption: "Where connections are forwarded",
        accent: Theme.purple,
        draft: $store.forwardingDraft.destination
      )
    }
  }

  private func endpointEditor(
    title: String,
    caption: String,
    accent: Color,
    draft: Binding<ForwardingEndpointDraft>
  ) -> some View {
    let transport = draft.wrappedValue.transport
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
        Spacer(minLength: 0)
      }

      Card(padding: 12) {
        VStack(alignment: .leading, spacing: 10) {
          HStack(spacing: 6) {
            ForEach(EndpointProtocol.allCases, id: \.self) { option in
              transportButton(option: option, isSelected: transport == option) {
                draft.wrappedValue.transport = option
                if option == .ssh && draft.wrappedValue.address == "localhost:8080" {
                  draft.wrappedValue.address = "localhost:80"
                }
              }
            }
            Spacer(minLength: 0)
          }

          if transport != .local {
            HStack(spacing: 7) {
              compactField("User", text: draft.user, placeholder: "deploy")
              if transport == .ssh {
                compactField("Host", text: draft.host, placeholder: "example.com")
                compactField("Port", text: draft.port, placeholder: "22")
              } else {
                compactField("Container", text: draft.host, placeholder: "container-name")
              }
            }
          }

          VStack(alignment: .leading, spacing: 4) {
            Text("FORWARDING PROTOCOL")
              .font(.system(size: 8.5, weight: .bold))
              .tracking(0.5)
              .foregroundStyle(Theme.tertiaryText)
            Picker("Protocol", selection: draft.forwardingProtocol) {
              ForEach(ForwardingURL.protocols, id: \.self) { value in
                Text(value).tag(value)
              }
            }
            .pickerStyle(.menu)
            .labelsHidden()
            .font(.system(size: 11))
            .fixedSize()
          }

          VStack(alignment: .leading, spacing: 4) {
            Text("ADDRESS")
              .font(.system(size: 8.5, weight: .bold))
              .tracking(0.5)
              .foregroundStyle(Theme.tertiaryText)
            TextField(placeholder(for: draft.wrappedValue.forwardingProtocol), text: draft.address)
              .textFieldStyle(.plain)
              .font(.system(size: 11, design: .monospaced))
              .focused($focusedField, equals: .address)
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
            Text(draft.wrappedValue.url)
              .font(.system(size: 9.5, design: .monospaced))
              .foregroundStyle(Theme.tertiaryText)
              .lineLimit(1)
              .truncationMode(.middle)
          }
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  private func placeholder(for protocolName: String) -> String {
    switch protocolName {
    case "unix": return "/tmp/mutagen.sock"
    case "npipe": return "\\\\.\\pipe\\mutagen"
    default: return "localhost:8080"
    }
  }

  private func compactField(
    _ title: String, text: Binding<String>, placeholder: String
  ) -> some View {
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

  private func transportButton(
    option: EndpointProtocol, isSelected: Bool, action: @escaping () -> Void
  ) -> some View {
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

  // MARK: Behavior

  private var behaviorSection: some View {
    VStack(alignment: .leading, spacing: 7) {
      Text("BEHAVIOR")
        .font(.system(size: 9.5, weight: .bold))
        .tracking(0.7)
        .foregroundStyle(Theme.tertiaryText)
      Card(padding: 12) {
        Toggle("Create paused", isOn: $store.forwardingDraft.paused)
          .toggleStyle(.switch)
          .font(.system(size: 11.5))
          .tint(Theme.accent)
          .fixedSize()
      }
    }
  }

  // MARK: Advanced

  private var advancedSection: some View {
    VStack(alignment: .leading, spacing: 7) {
      Button {
        store.showForwardAdvanced.toggle()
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
          Text(store.showForwardAdvanced ? "Hide" : "Show")
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(Theme.accent)
          Image(systemName: store.showForwardAdvanced ? "chevron.up" : "chevron.down")
            .font(.system(size: 8.5, weight: .bold))
            .foregroundStyle(Theme.tertiaryText)
        }
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)

      if store.showForwardAdvanced {
        Card(padding: 12) {
          VStack(alignment: .leading, spacing: 10) {
            advancedField(
              "LABELS", "project=aurora, env=production", $store.forwardingDraft.labelsText)
            Toggle(
              "Ignore the global Mutagen configuration file",
              isOn: $store.forwardingDraft.noGlobalConfiguration
            )
            .toggleStyle(.switch)
            .font(.system(size: 11.5))
            .tint(Theme.accent)
            advancedField(
              "CONFIGURATION FILES", "/path/defaults.yml",
              $store.forwardingDraft.configurationFiles)
            HStack(alignment: .top, spacing: 9) {
              advancedField(
                "OVERWRITE MODE", "leave | overwrite",
                $store.forwardingDraft.socketOverwriteMode)
              advancedField("OWNER", "user", $store.forwardingDraft.socketOwner)
            }
            HStack(alignment: .top, spacing: 9) {
              advancedField("GROUP", "group", $store.forwardingDraft.socketGroup)
              advancedField(
                "PERMISSION MODE", "e.g. 0600",
                $store.forwardingDraft.socketPermissionMode)
            }

            Rectangle().fill(Theme.hairline).frame(height: 1)
            perSideTable
          }
        }
      }
    }
  }

  private var perSideTable: some View {
    VStack(alignment: .leading, spacing: 7) {
      HStack(spacing: 8) {
        Text("PER-ENDPOINT SOCKET OPTIONS")
          .font(.system(size: 8.5, weight: .bold))
          .tracking(0.5)
          .foregroundStyle(Theme.tertiaryText)
          .frame(width: 140, alignment: .leading)
        Text("SOURCE")
          .font(.system(size: 8.5, weight: .bold))
          .foregroundStyle(Theme.blue)
          .frame(maxWidth: .infinity, alignment: .leading)
        Text("DESTINATION")
          .font(.system(size: 8.5, weight: .bold))
          .foregroundStyle(Theme.purple)
          .frame(maxWidth: .infinity, alignment: .leading)
      }
      sideRow(
        "Overwrite mode", "leave | overwrite",
        $store.forwardingDraft.sourceOverwriteMode,
        $store.forwardingDraft.destinationOverwriteMode)
      sideRow(
        "Owner", "user",
        $store.forwardingDraft.sourceOwner,
        $store.forwardingDraft.destinationOwner)
      sideRow(
        "Group", "group",
        $store.forwardingDraft.sourceGroup,
        $store.forwardingDraft.destinationGroup)
      sideRow(
        "Permission mode", "0600",
        $store.forwardingDraft.sourcePermissionMode,
        $store.forwardingDraft.destinationPermissionMode)
    }
  }

  private func sideRow(
    _ title: String, _ placeholder: String,
    _ source: Binding<String>, _ destination: Binding<String>
  ) -> some View {
    HStack(spacing: 8) {
      Text(title)
        .font(.system(size: 10))
        .foregroundStyle(Theme.secondaryText)
        .frame(width: 140, alignment: .leading)
      sideField(placeholder, source)
      sideField(placeholder, destination)
    }
  }

  private func sideField(_ placeholder: String, _ text: Binding<String>) -> some View {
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

  // MARK: Command Preview

  private var commandPreview: some View {
    VStack(alignment: .leading, spacing: 7) {
      HStack(spacing: 6) {
        Text("EQUIVALENT COMMAND")
          .font(.system(size: 9.5, weight: .bold))
          .tracking(0.7)
          .foregroundStyle(Theme.tertiaryText)
        Spacer()
        CopyButton(text: store.forwardingDraft.commandPreview)
      }
      Text(store.forwardingDraft.commandPreview)
        .font(.system(size: 10.5, design: .monospaced))
        .foregroundStyle(Theme.primaryText)
        .lineLimit(5)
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
      } else if !store.forwardingDraft.isValid {
        Label("Enter a valid source and destination", systemImage: "exclamationmark.circle")
          .font(.system(size: 11))
          .foregroundStyle(Theme.tertiaryText)
      }
      Spacer()
      SecondaryButton(title: "Cancel", action: { dismiss() })
        .disabled(store.isSheetOperationInFlight)
      PrimaryButton(
        title: mode.actionTitle,
        symbolName: mode.actionSymbol,
        tint: store.forwardingDraft.isValid ? Theme.accent : Theme.gray
      ) {
        apply()
      }
      .disabled(!store.forwardingDraft.isValid || store.isSheetOperationInFlight)
    }
    .padding(.horizontal, 20)
    .padding(.vertical, 13)
  }

  private func apply() {
    guard store.forwardingDraft.isValid else {
      store.notify("Enter a valid source and destination", isError: true)
      return
    }
    switch mode {
    case .create:
      if let message = store.forwardingDuplicateMessage(for: store.forwardingDraft) {
        store.duplicateWarning = message
        return
      }
      store.createForwarding(from: store.forwardingDraft)
    case .edit(let session):
      if let message = store.forwardingDuplicateMessage(
        for: store.forwardingDraft, excluding: session.identifier)
      {
        store.duplicateWarning = message
        return
      }
      store.applyForwardEdit(session, draft: store.forwardingDraft)
    }
  }

  private var operationLabel: String {
    switch mode {
    case .create: return "Creating…"
    case .edit: return "Saving…"
    }
  }

  private var duplicateAlertBinding: Binding<Bool> {
    Binding(
      get: { store.duplicateWarning != nil },
      set: { if !$0 { store.duplicateWarning = nil } }
    )
  }
}
