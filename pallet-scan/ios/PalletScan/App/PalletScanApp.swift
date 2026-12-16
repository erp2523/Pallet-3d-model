import SwiftUI

@main
struct PalletScanApp: App {
    var body: some Scene {
        WindowGroup { RootView() }
    }
}

/// Customers see product lookup. Warehouse staff turn on "Staff mode" in
/// Settings to get the LiDAR scanning tab.
struct RootView: View {
    @AppStorage(AppConfig.staffModeKey) private var staffMode = false

    var body: some View {
        TabView {
            ProductSearchView()
                .tabItem { Label("Products", systemImage: "magnifyingglass") }
            if staffMode {
                WarehouseHomeView()
                    .tabItem { Label("Scan Pallet", systemImage: "cube.transparent") }
            }
            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape") }
        }
    }
}
