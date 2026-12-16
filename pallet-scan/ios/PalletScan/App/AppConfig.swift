import SwiftUI
import ARKit
import RealityKit

enum AppConfig {
    static let serverURLKey = "serverURL"
    static let apiKeyKey = "warehouseApiKey"
    static let staffModeKey = "staffMode"
    static let scannedByKey = "scannedBy"

    /// The live server customers' apps talk to. After deploying (see
    /// pallet-scan/DEPLOY.md), put your server's https:// address here.
    /// Staff can override it in Settings → Staff mode for local testing.
    static let defaultServerURL = "https://pallet-scan.onrender.com"

    static var serverURL: URL {
        let raw = UserDefaults.standard.string(forKey: serverURLKey) ?? defaultServerURL
        return URL(string: raw.trimmingCharacters(in: .whitespaces)) ?? URL(string: defaultServerURL)!
    }

    static var apiKey: String { UserDefaults.standard.string(forKey: apiKeyKey) ?? "" }
}

enum DeviceCapabilities {
    /// True on iPhone/iPad Pro models with a LiDAR scanner.
    static var hasLiDAR: Bool {
        ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh)
    }

    /// Object Capture on iOS needs LiDAR and an A14 or newer chip.
    @MainActor static var canCapturePallets: Bool {
        ObjectCaptureSession.isSupported
    }

    static var canUseAR: Bool { ARWorldTrackingConfiguration.isSupported }
}

struct SettingsView: View {
    @AppStorage(AppConfig.serverURLKey) private var serverURL = AppConfig.defaultServerURL
    @AppStorage(AppConfig.apiKeyKey) private var apiKey = ""
    @AppStorage(AppConfig.staffModeKey) private var staffMode = false
    @AppStorage(AppConfig.scannedByKey) private var scannedBy = ""
    @State private var status: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Staff mode (scan pallets)", isOn: $staffMode)
                    if staffMode {
                        SecureField("Warehouse API key", text: $apiKey)
                        TextField("Your name or badge ID", text: $scannedBy)
                        TextField("Server URL", text: $serverURL)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        Button("Reset to live server") { serverURL = AppConfig.defaultServerURL }
                        Button("Test connection") { Task { await test() } }
                        if let status { Text(status).font(.footnote).foregroundStyle(.secondary) }
                    }
                } header: {
                    Text("Warehouse")
                } footer: {
                    Text(DeviceCapabilities.hasLiDAR
                         ? "This device has a LiDAR scanner."
                         : "This device has no LiDAR scanner: it can view products but cannot scan pallets.")
                }
            }
            .navigationTitle("Settings")
        }
    }

    private func test() async {
        do {
            try await APIClient().health()
            status = "Connected."
        } catch {
            status = "Could not connect: \(error.localizedDescription)"
        }
    }
}
