import AppKit
import Foundation
import PSUpdateKitUI
import SwiftUI

/// Updates through PSUpdateKit (third_party/ps-update-kit, the updater shared by Paolo's Mac
/// apps): once a day Stentor looks for a newer GitHub release (through the `gh` command signed
/// in on the Mac) and downloads its installer in the background. "Restart & Update" checks it
/// against the release's SHA256SUMS, installs it (one password prompt, no Installer window)
/// and opens Stentor again. A release carries `Stentor-<version>.pkg` and `SHA256SUMS`
/// (see README, "Release checklist").
@MainActor
enum Updates {
    static let repo = "PaoloSani/stentor"
    static let releasesPage = URL(string: "https://github.com/PaoloSani/stentor/releases/latest")!

    /// Version of the running app (from Info.plist; "dev" for unbundled builds).
    static var currentVersion: String {
        if let v = ProcessInfo.processInfo.environment["STENTOR_VERSION_OVERRIDE"] { return v } // tests
        return Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
    }

    /// A "dev" build (not from the installer) never updates itself.
    static var updatable: Bool { currentVersion != "dev" }

    static let model: PSUpdateModel = {
        let config = PSUpdateConfig.gitHubPackage(withName: "Stentor", version: updatable ? currentVersion : "0",
                                                  repo: repo, tagPrefix: "v")
        config.relaunchPath = "/Applications/Stentor.app" // where the installer puts it
        config.canInstallNow = {
            MainActor.assumeIsolated {
                (AppDelegate.shared?.project?.processing ?? false) ? "the enhancement finishes" : nil
            }
        }
        return PSUpdateModel(config: config)
    }()

    /// At launch: once a day at most.
    static func checkIfDue() {
        if updatable { model.checkIfDue() }
    }
}

/// "Version x.y.z · Check for Updates" line of the about card, with the result inline.
struct UpdateRow: View {
    var updates: PSUpdateModel = Updates.model

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 8) {
                Text("Version \(Updates.currentVersion)").font(.system(size: 10.5, design: .monospaced)).foregroundStyle(Theme.muted)
                Text("·").foregroundStyle(Theme.muted)
                Button { updates.check() } label: {
                    HStack(spacing: 4) {
                        if updates.state == .checking { ProgressView().controlSize(.mini) }
                        else { Image(systemName: "arrow.triangle.2.circlepath") }
                        Text("Check for Updates")
                    }
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(Theme.speech)
                }
                .buttonStyle(.plain)
                .disabled(updates.isBusy || !Updates.updatable)
                .help(Updates.updatable ? "Looks up the latest release on GitHub" : "A development build does not update itself")
            }
            switch updates.state {
            case .upToDate:
                Label("Stentor \(Updates.currentVersion) is the latest version.", systemImage: "checkmark.circle.fill")
                    .font(.system(size: 11)).foregroundStyle(Theme.speech)
            case .available, .ready:
                VStack(spacing: 6) {
                    Text("Stentor \(updates.latestVersion ?? "") is available.").font(.system(size: 11.5, weight: .semibold)).foregroundStyle(Theme.text)
                    HStack(spacing: 8) {
                        Button("Restart & Update") { updates.install() }.buttonStyle(PillStyle(active: true))
                        Button("What's new") { updates.openNotes() }.buttonStyle(PillStyle())
                    }
                    Text("Installs the new version (your password once) and opens Stentor again. Your settings stay.")
                        .font(.system(size: 10)).foregroundStyle(Theme.muted).multilineTextAlignment(.center).frame(maxWidth: 260)
                }
            case .downloading, .waiting, .installing, .installed:
                if let line = updates.statusLine {
                    Text(line).font(.system(size: 10.5)).foregroundStyle(Theme.muted).multilineTextAlignment(.center).frame(maxWidth: 260)
                }
            case .failed:
                Text(updates.message ?? "The update didn't work.").font(.system(size: 10.5)).foregroundStyle(Theme.danger)
                    .multilineTextAlignment(.center).frame(maxWidth: 260)
            default:
                EmptyView()
            }
        }
    }
}
