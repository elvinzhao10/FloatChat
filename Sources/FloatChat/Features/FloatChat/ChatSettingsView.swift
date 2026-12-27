import SwiftUI
import ServiceManagement

final class ChatSettingsFields: ObservableObject {
    @Published var name = ""
    @Published var address = ""
    @Published var generalSelected = false
    @Published var invalid = false
    @Published var draggedGroup: Bool?
    @Published var panelTranslucency = 0.0
}

struct ChatSettingsView: View {
    struct Row: Identifiable {
        let id: String
        let index: Int
        let name: String
        let url: URL
        let pinned: Bool
        let refreshingIcon: Bool
        let enabled: Bool
    }
    struct ShortcutControl: Identifiable {
        let id: String
        let title: String
        let checked: Bool
        let enabled: Bool
        let detail: String?
        let toggle: () -> Void
    }
    @ObservedObject var fields: ChatSettingsFields
    let pinnedFirst: Bool
    let setPinnedFirst: (Bool) -> Void
    let language: String
    let setLanguage: (String) -> Void
    let loginStatus: SMAppService.Status
    let setLaunchAtLogin: (Bool) -> Void
    let editEntry: (Int) -> Void
    let chooseIcon: (URL) -> Void
    let resetIcon: (URL) -> Void
    let refreshIcon: (URL) -> Void
    let clearWebsiteData: () -> Void
    let clearingWebsiteData: Bool
    let reloadPages: () -> Void
    let setPanelTranslucency: (Double) -> Void
    let centerOnOpen: Bool
    let hideOnClickAway: Bool
    let zoomKeysEnabled: Bool
    let showGenerationIndicator: Bool
    let websiteMacAudio: Bool
    let hiddenDictationPreview: Bool
    let keepRecordingCopyInDownloads: Bool
    let setPanelPreference: (Bool, String) -> Void
    let zoomFor: (String) -> Double
    let setZoom: (String, Double) -> Void
    static let retentionOptions = [0, 1, 5, 10, 30, 60]
    let instantRetention: Int
    let pinnedRetention: Int
    let setRetention: (Int, Bool) -> Void
    let shortcutControls: [ShortcutControl]
    let replayQuickStart: () -> Void
    let shortcuts: () -> Void
    let reorder: (IndexSet, Int) -> Void
    let remove: (Int) -> Void
    let unpin: (Int) -> Void
    let providers: [Row]
    let toggle: (Int) -> Void
    let add: (String, String) -> Bool
    private static let groupDragType = "dev.quickchat.omni.chat-group"

    private func move(_ offsets: IndexSet, to destination: Int, pinned: Bool) {
        let group = providers.filter { $0.pinned == pinned }
        let originals = IndexSet(offsets.map { group[$0].index })
        let target = destination < group.count ? group[destination].index : (group.last?.index ?? -1) + 1
        reorder(originals, target)
    }
    private func groupHeader(_ pinned: Bool) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "line.3.horizontal").foregroundStyle(.tertiary)
            Image(systemName: pinned ? "pin.fill" : "bubble.left")
            Spacer()
        }.padding(.vertical, 4).foregroundStyle(.secondary)
            .help(AppText.t(pinned ? "Pinned Conversations" : "Instant Chats") + " · " + AppText.t("Drag to move this group"))
            .onDrag {
                fields.draggedGroup = pinned
                let item = NSItemProvider()
                item.registerDataRepresentation(forTypeIdentifier: Self.groupDragType, visibility: .ownProcess) { completion in
                    completion(Data([pinned ? UInt8(1) : UInt8(0)]), nil)
                    return nil
                }
                return item
            }.onDrop(of: [Self.groupDragType], isTargeted: nil) { _ in
                guard let source = fields.draggedGroup, source != pinned else { return false }
                fields.draggedGroup = nil
                setPinnedFirst(!pinnedFirst)
                return true
            }.accessibilityLabel(AppText.t(pinned ? "Pinned Conversations" : "Instant Chats"))
            .accessibilityAction(named: Text(AppText.t("Move group first"))) { setPinnedFirst(pinned) }
            .listRowSeparator(.hidden).listRowBackground(Color.clear)
    }
    private func chatRow(_ provider: Row) -> some View {
        HStack(spacing: 12) {
            let icon = Image(nsImage: ProviderIcon.image(for: provider.url, size: 22))
                .resizable().scaledToFit().frame(width: 22, height: 22)
            if !provider.pinned {
                Menu {
                    Button(AppText.t("Choose Icon…")) { chooseIcon(provider.url) }
                    Button(AppText.t("Use Website Icon")) { resetIcon(provider.url) }
                    Button(AppText.t("Refresh Icon")) { refreshIcon(provider.url) }
                        .disabled(provider.refreshingIcon)
                } label: { icon }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .help(AppText.t("Website Icon"))
                .accessibilityLabel(AppText.t("Website Icon"))
            } else {
                icon
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(provider.name).fontWeight(.medium).lineLimit(1)
                Text(provider.url.host ?? "").font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            zoomControl(provider)
            Button { editEntry(provider.index) } label: { Image(systemName: "pencil") }
                .buttonStyle(.plain)
                .help(AppText.t(provider.pinned ? "Rename Pinned Chat" : "Edit Website"))
                .accessibilityLabel(AppText.t(provider.pinned ? "Rename Pinned Chat" : "Edit Website"))
            Toggle(provider.name, isOn: Binding(get: { provider.enabled }, set: { _ in toggle(provider.index) }))
                .labelsHidden().toggleStyle(.switch).controlSize(.small)
                .help(AppText.t("Show in the chat strip"))
            if provider.pinned {
                Button { unpin(provider.index) } label: { Image(systemName: "pin.slash") }
                    .buttonStyle(.plain).help(AppText.t("Unpin & close"))
                    .accessibilityLabel(AppText.t("Unpin & close") + " " + provider.name)
            } else {
                Button { remove(provider.index) } label: {
                    Image(systemName: "trash")
                }.buttonStyle(.plain)
                    .help(AppText.t("Remove Website")).accessibilityLabel(AppText.t("Remove Website") + " " + provider.name)
                    .disabled(providers.count == 1)
            }
        }.padding(.vertical, 4)
            .listRowBackground(Color.clear)
    }
    private func zoomControl(_ provider: Row) -> some View {
        let title = AppText.t("Website Zoom") + " · " + provider.name
        let zoom = Binding(get: { zoomFor(provider.id) }, set: { value in
            let rounded = (value * 20).rounded() / 20
            if rounded != zoomFor(provider.id) { setZoom(provider.id, rounded) }
        })
        return HStack(spacing: 5) {
            Slider(value: zoom, in: 0.6...2) { Text(title) }
                .labelsHidden().frame(width: 66)
            Button { zoom.wrappedValue = 1 } label: {
                Text(zoom.wrappedValue.formatted(.percent.precision(.fractionLength(0))))
                    .font(.caption.monospacedDigit()).frame(width: 36, alignment: .trailing)
            }
            .buttonStyle(.plain).help(AppText.t("Actual Size"))
            .accessibilityLabel(AppText.t("Actual Size") + " · " + provider.name)
        }
    }

    var body: some View {
        VStack(spacing: 6) {
            Picker(AppText.t("Settings"), selection: $fields.generalSelected) {
                Label(AppText.t("Chats"), systemImage: "bubble.left.and.bubble.right").tag(false)
                Label(AppText.t("General"), systemImage: "gearshape").tag(true)
            }
            .pickerStyle(.segmented).labelsHidden().fixedSize().padding(.top, 10).padding(.bottom, 4)
            if fields.generalSelected { general } else { chats }
        }
        .toggleStyle(.switch).controlSize(.small)
        .frame(maxWidth: .infinity, maxHeight: .infinity)

    }

    private var canAddWebsite: Bool {
        !fields.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !fields.address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func addWebsite() {
        guard canAddWebsite else { return }
        fields.invalid = !add(fields.name.trimmingCharacters(in: .whitespacesAndNewlines),
                              fields.address.trimmingCharacters(in: .whitespacesAndNewlines))
        if !fields.invalid { fields.name = ""; fields.address = "" }
    }

    private var chats: some View {
        VStack(alignment: .leading, spacing: 10) {
            List {
                ForEach(pinnedFirst ? [true, false] : [false, true], id: \.self) { pinned in
                    if !pinned || providers.contains(where: \.pinned) {
                        groupHeader(pinned)
                        ForEach(providers.filter { $0.pinned == pinned }) { provider in chatRow(provider) }
                            .onMove { move($0, to: $1, pinned: pinned) }
                    }
                }
            }.listStyle(.plain).scrollContentBackground(.hidden)
                .background(.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 12))
                .clipShape(RoundedRectangle(cornerRadius: 12))
            HStack(spacing: 12) {
                TextField(AppText.t("Website name"), text: $fields.name).frame(width: 120)
                TextField(AppText.t("Website address"), text: $fields.address)
                    .autocorrectionDisabled()
                Button(action: addWebsite) { Image(systemName: "plus.circle.fill").font(.title3) }
                    .buttonStyle(.plain).help(AppText.t("Add Website")).accessibilityLabel(AppText.t("Add Website"))
                    .disabled(!canAddWebsite)
            }.textFieldStyle(.roundedBorder).controlSize(.regular)
                .onSubmit(addWebsite)
                .onChange(of: fields.name) { fields.invalid = false }
                .onChange(of: fields.address) { fields.invalid = false }
                .padding(.horizontal, 4)
            if fields.invalid { Text(AppText.t("Enter a name and a unique HTTPS website address.")).font(.caption).foregroundStyle(.red) }
        }.padding(.horizontal, 16).padding(.bottom, 16)
    }

    private func panelSetting(_ value: Bool, _ key: String) -> Binding<Bool> {
        Binding(get: { value }, set: { setPanelPreference($0, key) })
    }

    private func retentionPicker(_ title: String, value: Int, pinned: Bool) -> some View {
        Picker(AppText.t(title), selection: Binding(get: { value }, set: { setRetention($0, pinned) })) {
            Text(AppText.t("Release immediately")).tag(0)
            ForEach(Self.retentionOptions.dropFirst(), id: \.self) { minutes in
                Text("\(minutes) " + AppText.t("min")).tag(minutes)
            }
        }
    }

    private func settingLabel(_ title: String, help: String) -> some View {
        HStack(spacing: 5) {
            Text(AppText.t(title))
            settingHelp(help)
        }
    }

    private func settingHelp(_ help: String) -> some View {
        SettingsHelpButton(explanation: AppText.t(help)).frame(width: 18, height: 18)
    }

    private func toggleWithHelp(_ title: String, isOn: Binding<Bool>, help: String) -> some View {
        LabeledContent {
            Toggle(AppText.t(title), isOn: isOn).labelsHidden()
        } label: {
            settingLabel(title, help: help)
        }
    }

    private var general: some View {
        Form {
            Button(action: replayQuickStart) {
                Label(AppText.t("Show Quick Start…"), systemImage: "book")
            }
            Toggle(AppText.t("Launch at Login"), isOn: Binding(
                get: { loginStatus == .enabled || loginStatus == .requiresApproval },
                set: { setLaunchAtLogin($0) }))
            if loginStatus == .requiresApproval {
                Button(AppText.t("Approve in Login Items…")) { SMAppService.openSystemSettingsLoginItems() }
            }
            Section(AppText.t("Shortcuts")) {
                ForEach(shortcutControls) { control in
                    Toggle(control.id == "miniChat" ? control.title + "  " + Shortcut.load().displayString : control.title, isOn: Binding(get: { control.checked }, set: { _ in control.toggle() }))
                        .disabled(!control.enabled)
                    if let detail = control.detail {
                        Text(detail).font(.caption).foregroundStyle(.secondary)
                    }
                }
                Button(AppText.t("Keyboard Shortcuts…"), action: shortcuts)
                Toggle(AppText.t("Website zoom shortcuts") + " (⌘+, ⌘−)", isOn: panelSetting(zoomKeysEnabled, "zoomKeysEnabled"))
            }
            Section(AppText.t("Floating Window")) {
                LabeledContent {
                    HStack(spacing: 8) {
                        Slider(value: Binding(get: { fields.panelTranslucency }, set: { setPanelTranslucency($0) }), in: 0...40) {
                            Text(AppText.t("Translucency"))
                        }
                        .labelsHidden()
                        .frame(width: 140)
                        .accessibilityValue((fields.panelTranslucency / 40).formatted(.percent.precision(.fractionLength(0))))
                        Button { setPanelTranslucency(16) } label: {
                            Text((fields.panelTranslucency / 40).formatted(.percent.precision(.fractionLength(0))))
                                .monospacedDigit()
                                .frame(width: 40, alignment: .trailing)
                        }
                        .buttonStyle(.plain)
                        .help(AppText.t("Reset translucency to 40%"))
                        .accessibilityLabel(AppText.t("Reset translucency to 40%"))
                        .accessibilityValue((fields.panelTranslucency / 40).formatted(.percent.precision(.fractionLength(0))))
                    }
                } label: {
                    settingLabel("Translucency", help: "Reveal more of the blurred glass behind the page. Text, images and controls stay at full opacity.")
                }
                Picker(AppText.t("Open window at"), selection: panelSetting(centerOnOpen, "centerOnOpen")) {
                    Text(AppText.t("Last position")).tag(false)
                    Text(AppText.t("Center on pointer’s display")).tag(true)
                }
                toggleWithHelp("Hide when clicking outside", isOn: panelSetting(hideOnClickAway, "hideOnClickAway"),
                               help: "Hide the chat window when you click elsewhere. Settings can stay open alongside it.")
                toggleWithHelp("Show reply indicator", isOn: panelSetting(showGenerationIndicator, "showGenerationIndicator"),
                               help: "Background replies have a small ring on their tab. A movable dot appears when the window is hidden.")
            }
            Section {
                if #available(macOS 14.2, *) {
                    Toggle(AppText.t("Website Dictation"),
                           isOn: panelSetting(websiteMacAudio, "websiteMacAudio"))
                    Toggle(AppText.t("Preview dictation when hidden"),
                           isOn: panelSetting(hiddenDictationPreview, "hiddenDictationPreview"))
                        .disabled(!websiteMacAudio)
                        .help(AppText.t("Click the dictation dot for live on-device captions on supported Macs. The website’s returned text can appear after you finish."))
                }
                Toggle(AppText.t("Keep a copy in Downloads"),
                       isOn: panelSetting(keepRecordingCopyInDownloads, "keepRecordingCopyInDownloads"))
            } header: {
                Text(AppText.t("Recordings"))
            } footer: {
                if #available(macOS 14.2, *) {
                    Text(AppText.t("Use the website’s microphone for editable text. Use FloatChat’s record button to attach audio."))
                }
            }
            Section(AppText.t("Web Pages")) {
                LabeledContent {
                    Picker(AppText.t("Language"), selection: Binding(get: { language }, set: { setLanguage($0) })) {
                        Text("English").tag("en")
                        Text("简体中文").tag("zh-Hans")
                        Text(AppText.t("System Default")).tag("system")
                    }.labelsHidden()
                } label: {
                    settingLabel("Language", help: "New pages use this language. A website's own saved language can take priority.")
                }
                Button(AppText.t("Reload open chats…"), action: reloadPages)
            }
            Section {
                retentionPicker("Instant Chats", value: instantRetention, pinned: false)
                retentionPicker("Pinned Conversations", value: pinnedRetention, pinned: true)
            } header: {
                settingLabel("Keep inactive chats", help: "After the time expires, instant chats start fresh and pins reopen their saved conversation. Sign-ins are kept.")
            }
            Section(AppText.t("Privacy")) {
                Button(AppText.t(clearingWebsiteData ? "Clearing website data…" : "Clear All Website Sign-ins…"),
                       action: clearWebsiteData)
                    .disabled(clearingWebsiteData)
            }
        }.formStyle(.grouped).scrollContentBackground(.hidden)
    }
}
