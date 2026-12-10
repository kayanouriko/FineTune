// FineTune/Views/Settings/Tabs/ShortcutsTab.swift
import SwiftUI
import KeyboardShortcuts

@MainActor
struct ShortcutsTab: View {
    @Bindable var settings: SettingsManager
    @Bindable var audioEngine: AudioEngine
    @Bindable var accessibility: AccessibilityPermissionService
    @Bindable var mediaKeyStatus: MediaKeyStatus
    let mediaKeyMonitor: MediaKeyMonitor
    let shortcutsRegistry: ShortcutsRegistry

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                volumeSection
                mediaKeysSection
                hotkeysSection
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.never)
        .onChange(of: settings.appSettings.mediaKeyControlEnabled) { _, _ in
            mediaKeyMonitor.reconcile()
        }
    }

    // MARK: - Volume

    private var volumeSection: some View {
        SettingsSection("Volume") {
            SettingsRow(
                "Volume Step",
                description: "How much each keypress changes the volume. Applies to media keys, configured hotkeys, and arrow-key nav in the popup."
            ) {
                Picker("", selection: $settings.appSettings.volumeHotkeyStep) {
                    ForEach(VolumeHotkeyStep.allCases) { step in
                        Text(step.description).tag(step)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .fixedSize()
            }
        }
    }

    // MARK: - Media Keys

    private var mediaKeysSection: some View {
        SettingsSection("Media Keys") {
            SettingsRow(
                "Media Keys Control",
                description: "Use F11/F12 (or volume keys) to control FineTune"
            ) {
                Toggle("", isOn: $settings.appSettings.mediaKeyControlEnabled)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .labelsHidden()
            }

            if !accessibility.isTrustedCached {
                SettingsRowDivider()
                AccessibilityPromptStrip(accessibility: accessibility)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
            }

            if mediaKeyStatus.isOffline {
                SettingsRowDivider()
                MediaKeyOfflineCard {
                    mediaKeyMonitor.reconcile()
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }

            if settings.appSettings.mediaKeyControlEnabled {
                SettingsRowDivider()
                SettingsRow(
                    "Volume HUD",
                    description: "Show FineTune's volume indicator for media keys and volume hotkeys"
                ) {
                    Toggle("", isOn: $settings.appSettings.volumeHUDEnabled)
                        .toggleStyle(.switch)
                        .controlSize(.small)
                        .labelsHidden()
                }

                if settings.appSettings.volumeHUDEnabled {
                    SettingsRowDivider()
                    SettingsRow(
                        "HUD Style",
                        description: "How the volume indicator appears"
                    ) {
                        HUDStyleSegmentedControl(selection: $settings.appSettings.hudStyle)
                    }
                }
            }
        }
    }

    // MARK: - Hotkeys

    private var hotkeysSection: some View {
        SettingsSection("Hotkeys") {
            ForEach(Array(ShortcutAction.allCases.enumerated()), id: \.element) { index, action in
                if index > 0 { SettingsRowDivider() }
                SettingsRow(
                    action.displayName,
                    description: description(for: action)
                ) {
                    HStack(spacing: 12) {
                        if action == .switchOutputDevice {
                            outputDeviceShortcutPicker
                        }
                        KeyboardShortcuts.Recorder(
                            for: shortcutsRegistry.name(for: action),
                            onChange: shortcutsRegistry.recordCallback(for: action)
                        )
                    }
                }
            }
        }
    }

    /// Target selector for the switch-output-device shortcut. Lives in the same
    /// row as its recorder, right after the description text.
    private var outputDeviceShortcutPicker: some View {
        Picker("", selection: outputDeviceShortcutTargetBinding) {
            Text("Select an Output Device").tag("")
            ForEach(audioEngine.prioritySortedOutputDevices) { device in
                Text(device.name).tag(device.uid)
            }
            // Keep a disconnected target visible instead of silently clearing
            // the selection. It becomes selectable again when reconnected.
            if let selectedUID = settings.appSettings.outputDeviceShortcutTargetUID,
               !audioEngine.outputDevices.contains(where: { $0.uid == selectedUID }) {
                Text("Unavailable Output Device").tag(selectedUID)
            }
        }
        .pickerStyle(.menu)
        .labelsHidden()
        .frame(width: 180)
    }

    private var outputDeviceShortcutTargetBinding: Binding<String> {
        Binding(
            get: { settings.appSettings.outputDeviceShortcutTargetUID ?? "" },
            set: { settings.appSettings.outputDeviceShortcutTargetUID = $0.isEmpty ? nil : $0 }
        )
    }

    private func description(for action: ShortcutAction) -> LocalizedStringKey {
        switch action {
        case .togglePopup: "Show or hide the menu bar popup"
        case .targetAppVolumeUp: "Raise volume for the app playing audio"
        case .targetAppVolumeDown: "Lower volume for the app playing audio"
        case .targetAppMuteToggle: "Mute or unmute the app playing audio"
        case .switchOutputDevice: "Switch to the selected output device"
        }
    }
}
