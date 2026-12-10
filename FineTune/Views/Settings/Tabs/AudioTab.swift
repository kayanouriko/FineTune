// FineTune/Views/Settings/Tabs/AudioTab.swift
import SwiftUI

@MainActor
struct AudioTab: View {
    @Bindable var settings: SettingsManager
    @Bindable var audioEngine: AudioEngine
    @Bindable var deviceVolumeMonitor: DeviceVolumeMonitor

    /// Memoized sorted output devices for the system-sounds picker.
    @State private var sortedOutputDevices: [AudioDevice] = []

    /// Disclosure for the short Bluetooth-quality caveat.
    @State private var showBluetoothHelp = false

    private var unifiedLoudnessToggleBinding: Binding<Bool> {
        Binding(
            get: {
                settings.appSettings.loudnessCompensationEnabled
                    && settings.appSettings.loudnessEqualizationEnabled
            },
            set: { isEnabled in
                settings.appSettings.setUnifiedLoudnessEnabled(isEnabled)
            }
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                bluetoothProtectionSection
                volumeSection
                devicesSection
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.never)
        .onAppear { updateSortedDevices() }
        .onChange(of: audioEngine.outputDevices) { _, _ in updateSortedDevices() }
        .onChange(of: settings.appSettings.lockInputDevice) { oldValue, newValue in
            if !oldValue && newValue {
                audioEngine.handleInputLockEnabled()
            }
        }
        .onChange(of: settings.appSettings.loudnessCompensationEnabled) { _, newValue in
            audioEngine.setLoudnessCompensationEnabled(newValue)
        }
        .onChange(of: settings.appSettings.loudnessEqualizationEnabled) { _, newValue in
            audioEngine.setLoudnessEqualizationEnabled(newValue)
        }
        #if !APP_STORE
        .onChange(of: settings.appSettings.ddcVolumeControlEnabled) { _, newValue in
            audioEngine.setDDCVolumeControlEnabled(newValue)
        }
        #endif
        .onChange(of: settings.appSettings.callPassthroughEnabled) { _, _ in
            audioEngine.reconcileCallPassthrough()
        }
        .onChange(of: settings.appSettings.keepVolumeDuringCalls) { _, newValue in
            audioEngine.setCallDuckingProtectionEnabled(newValue)
        }
    }

    private var bluetoothProtectionSection: some View {
        SettingsSection("Bluetooth Audio Quality") {
            SettingsRow(
                "High-Quality Bluetooth Output",
                description: "Keeps Bluetooth on A2DP by using the built-in mic"
            ) {
                HStack(spacing: 10) {
                    Button {
                        showBluetoothHelp.toggle()
                    } label: {
                        Image(systemName: "info.circle")
                            .font(.system(size: 12))
                            .foregroundStyle(DesignTokens.Colors.textSecondary)
                    }
                    .buttonStyle(.plain)
                    .help("About Bluetooth audio quality")
                    .popover(isPresented: $showBluetoothHelp, arrowEdge: .bottom) {
                        Text("Call apps must also use the built-in mic. This guard never records audio and cannot stop an app from opening the Bluetooth mic, so it does not fully disable HFP/SCO. Turn it off to use FineTune's regular input-lock rules.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(12)
                            .frame(width: 280)
                    }

                    Toggle("", isOn: Binding(
                        get: { settings.appSettings.bluetoothInputProtection },
                        set: { audioEngine.setBluetoothInputProtection($0) }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
                }
            }

            SettingsRowDivider()
            SettingsRow(
                "Show Paired Devices",
                description: "List connectable Bluetooth devices in the popup"
            ) {
                Toggle("", isOn: $settings.appSettings.showPairedBluetoothDevices)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
            }

            if let warning = audioEngine.bluetoothCallModeWarning {
                Label(warning, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    // MARK: - Volume

    private var volumeSection: some View {
        SettingsSection("Volume") {
            SettingsRow(
                "Default Volume",
                description: "Initial volume for new apps"
            ) {
                VolumeSlider(
                    $settings.appSettings.defaultNewAppVolume,
                    range: 0.1...1.0,
                    width: 280
                )
            }
            SettingsRowDivider()
            SettingsRow(
                "Loudness Compensation",
                description: "Boost low frequencies at low volume"
            ) {
                Toggle("", isOn: unifiedLoudnessToggleBinding)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .labelsHidden()
            }
            SettingsRowDivider()
            SettingsRow(
                "Skip Apps on Calls",
                description: "Leave apps untouched while they use the microphone — fixes quiet call audio and echo"
            ) {
                Toggle("", isOn: $settings.appSettings.callPassthroughEnabled)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .labelsHidden()
            }
            SettingsRowDivider()
            SettingsRow(
                "Keep Volume During Calls",
                description: "Stop FaceTime and other calls from turning apps down"
            ) {
                Toggle("", isOn: $settings.appSettings.keepVolumeDuringCalls)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .labelsHidden()
            }
        }
    }

    // MARK: - Devices

    private var devicesSection: some View {
        SettingsSection("Devices") {
            SettingsRow(
                "Output Device Priority",
                description: "Use FineTune's device order; when off, follow macOS"
            ) {
                Toggle("", isOn: Binding(
                    get: { settings.appSettings.outputDevicePriorityEnabled },
                    set: { audioEngine.setOutputDevicePriorityEnabled($0) }
                ))
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .labelsHidden()
            }
            SettingsRowDivider()
            SettingsRow(
                "Lock Input Device",
                description: "Prevent auto-switching when devices connect"
            ) {
                Toggle("", isOn: $settings.appSettings.lockInputDevice)
                    .disabled(settings.appSettings.bluetoothInputProtection)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .labelsHidden()
            }
            #if !APP_STORE
            SettingsRowDivider()
            SettingsRow(
                "Monitor Volume Control (DDC)",
                description: "Control monitor speaker volume over HDMI/DisplayPort. Disable if an external display goes dark when FineTune launches."
            ) {
                Toggle("", isOn: $settings.appSettings.ddcVolumeControlEnabled)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .labelsHidden()
            }
            #endif
            SettingsRowDivider()
            SettingsRow(
                "System Sounds",
                description: "Where alerts and effects play"
            ) {
                SystemSoundsDevicePicker(
                    devices: sortedOutputDevices,
                    deviceIconOverrides: audioEngine.settingsManager.deviceIconOverrides,
                    selectedDeviceUID: deviceVolumeMonitor.systemDeviceUID,
                    defaultDeviceUID: deviceVolumeMonitor.defaultDeviceUID,
                    isFollowingDefault: deviceVolumeMonitor.isSystemFollowingDefault,
                    onDeviceSelected: { deviceUID in
                        if let device = sortedOutputDevices.first(where: { $0.uid == deviceUID }) {
                            deviceVolumeMonitor.setSystemDeviceExplicit(device.id)
                        }
                    },
                    onSelectFollowDefault: {
                        deviceVolumeMonitor.setSystemFollowDefault()
                    }
                )
            }
            SettingsRowDivider()
            SettingsRow(
                "Alert Volume",
                description: "Volume for alerts and notifications"
            ) {
                VolumeSlider(
                    Binding(
                        get: { deviceVolumeMonitor.alertVolume },
                        set: { deviceVolumeMonitor.setAlertVolume($0) }
                    ),
                    range: 0...1,
                    width: 280
                )
            }
            .task {
                // No CoreAudio listener for alert volume — must poll via AppleScript.
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(2))
                    deviceVolumeMonitor.refreshAlertVolume()
                }
            }
        }
    }

    private func updateSortedDevices() {
        sortedOutputDevices = audioEngine.prioritySortedOutputDevices
    }
}
