// FineTune/Settings/AppLanguage.swift
import AppKit
import Foundation
import SwiftUI

/// Localizations shipped with FineTune. `.system` follows macOS instead of
/// pinning an app-specific language.
enum AppLanguage: String, CaseIterable, Identifiable {
    case system
    case english = "en"
    case simplifiedChinese = "zh-Hans"

    var id: String { rawValue }

    /// Code written to the app's `AppleLanguages` override. `nil` removes the
    /// override so macOS resolves the language from the current settings.
    var languageCode: String? {
        self == .system ? nil : rawValue
    }

    var displayName: LocalizedStringKey {
        switch self {
        case .system: "System Default"
        case .english: "English"
        case .simplifiedChinese: "简体中文"
        }
    }

    /// Language explicitly chosen for this app, if any. Mirrors what
    /// System Settings → General → Language & Region → Applications stores.
    static var current: AppLanguage {
        guard
            let bundleID = Bundle.main.bundleIdentifier,
            let domain = UserDefaults.standard.persistentDomain(forName: bundleID),
            let codes = domain["AppleLanguages"] as? [String],
            let first = codes.first
        else { return .system }

        if first.hasPrefix("zh") { return .simplifiedChinese }
        if first.hasPrefix("en") { return .english }
        return .system
    }

    /// Persists the choice so the next launch uses it. The running process
    /// keeps its current localization until relaunched.
    func apply() {
        let defaults = UserDefaults.standard
        if let languageCode {
            defaults.set([languageCode], forKey: "AppleLanguages")
        } else {
            defaults.removeObject(forKey: "AppleLanguages")
        }
        // Make sure the override is on disk before the relaunch reads it.
        defaults.synchronize()
    }
}

@MainActor
enum AppRelauncher {
    /// Opens a fresh copy of the app bundle, then quits this process. Falls
    /// back to a plain quit when running outside an app bundle (e.g. tests).
    static func relaunch() {
        let url = Bundle.main.bundleURL
        guard url.pathExtension == "app" else {
            NSApp.terminate(nil)
            return
        }

        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: url, configuration: configuration) { _, error in
            Task { @MainActor in
                if error == nil {
                    NSApp.terminate(nil)
                }
            }
        }
    }
}
