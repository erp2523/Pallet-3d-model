import SwiftUI

struct ProductDetailView: View {
    let product: Product

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text(product.name).font(.title2.bold())
                    Text("SKU \(product.sku)\(product.category.isEmpty ? "" : " · \(product.category)")")
                        .foregroundStyle(.secondary)
                    if !product.description.isEmpty { Text(product.description).padding(.top, 4) }
                }
            }
            Section(product.scans.isEmpty ? "No 3D scans yet" : "Scanned pallets") {
                ForEach(product.scans) { scan in
                    NavigationLink {
                        ScanViewer(scan: scan, productName: product.name)
                    } label: {
                        HStack(spacing: 12) {
                            ScanThumbnail(path: scan.thumbnailUrl).frame(width: 72, height: 72)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(scan.title).font(.headline)
                                if !scan.lot.isEmpty { Text("Lot \(scan.lot)").font(.caption) }
                                if let d = scan.dimensions { Text(d.metric).font(.caption) }
                                Text(scan.scannedAt, style: .date).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle(product.sku)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Shows one pallet scan: a 3D view, and an AR view that places the actual
/// scanned pallet in the customer's space at true size.
struct ScanViewer: View {
    enum Mode: String, CaseIterable { case model3D = "3D", ar = "In your space" }

    let scan: PalletScan
    let productName: String
    @State private var localURL: URL?
    @State private var error: String?
    @State private var mode: Mode = .model3D
    @State private var showQuickLook = false

    var body: some View {
        VStack(spacing: 0) {
            Picker("View", selection: $mode) {
                ForEach(Mode.allCases, id: \.self) { Text($0.rawValue) }
            }
            .pickerStyle(.segmented)
            .padding()
            .disabled(!DeviceCapabilities.canUseAR)

            ZStack(alignment: .bottom) {
                if let localURL {
                    switch mode {
                    case .model3D: Model3DPreview(url: localURL)
                    case .ar: ARPlacementView(modelURL: localURL).ignoresSafeArea(edges: .bottom)
                    }
                } else if scan.modelUrl == nil {
                    // GLB-only scan: the website's viewer shows it in 3D and AR.
                    ContentUnavailableView {
                        Label("View on the web", systemImage: "safari")
                    } description: {
                        Text("This scan opens in 3D and AR in Safari.")
                    } actions: {
                        Link("Open 3D view", destination: APIClient().absoluteURL("/scan/\(scan.id)"))
                            .buttonStyle(.borderedProminent)
                    }
                } else if let error {
                    ContentUnavailableView("Download failed", systemImage: "exclamationmark.triangle", description: Text(error))
                } else {
                    ProgressView("Downloading 3D scan…").frame(maxHeight: .infinity)
                }
                infoCard.padding()
            }
        }
        .navigationTitle(scan.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if localURL != nil {
                Button { showQuickLook = true } label: { Label("AR Quick Look", systemImage: "arkit") }
                ShareLink(item: APIClient().absoluteURL("/scan/\(scan.id)")) // web link works in Safari, no app needed
            }
        }
        .fullScreenCover(isPresented: $showQuickLook) {
            if let localURL { ARQuickLookView(url: localURL).ignoresSafeArea() }
        }
        .task {
            guard scan.modelUrl != nil else { return }
            do { localURL = try await ModelCache.shared.localURL(for: scan) }
            catch { self.error = error.localizedDescription }
        }
    }

    private var infoCard: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(productName).font(.headline)
            if let d = scan.dimensions { Text("\(d.metric)  ·  \(d.imperial)").font(.caption) }
            if let q = scan.quantity { Text("\(q) units on pallet").font(.caption) }
            if mode == .ar {
                Label(DeviceCapabilities.hasLiDAR ? "LiDAR: true-to-size placement with occlusion" : "Move your phone to find the floor",
                      systemImage: DeviceCapabilities.hasLiDAR ? "sensor.tag.radiowaves.forward" : "iphone")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
    }
}
