import SwiftUI
import VisionKit

/// After reconstruction: preview the model, check the LiDAR-measured size,
/// tag it with SKU / pallet ID / lot (typed or scanned from the label) and upload.
struct ScanReviewView: View {
    let result: PalletCaptureModel.ScanResult
    let error: String?
    @Binding var details: ScanDetails
    let onUpload: () -> Void
    let onDiscard: () -> Void

    @State private var knownProduct: Product?
    @State private var barcodeTarget: WritableKeyPath<ScanDetails, String>?
    @State private var showAR = false

    var body: some View {
        Form {
            Section {
                Model3DPreview(url: result.modelURL)
                    .frame(height: 260)
                    .listRowInsets(EdgeInsets())
                Button { showAR = true } label: { Label("Check in AR at true size", systemImage: "arkit") }
            }

            Section("Measured by LiDAR") {
                LabeledContent("Size", value: result.dimensions.metric)
                LabeledContent("", value: result.dimensions.imperial)
            }

            Section {
                scanField("SKU (required)", \.sku)
                if let knownProduct {
                    LabeledContent("Product", value: knownProduct.name)
                } else if !details.sku.isEmpty {
                    TextField("New product name", text: $details.productName)
                    TextField("Category", text: $details.category)
                }
            } header: {
                Text("Product")
            } footer: {
                if knownProduct == nil && !details.sku.isEmpty {
                    Text("This SKU isn't on the server yet. It will be created.")
                }
            }

            Section("Pallet") {
                scanField("Pallet ID / LPN", \.palletId)
                scanField("Lot / batch", \.lot)
                TextField("Units on pallet", text: $details.quantity).keyboardType(.numberPad)
                TextField("Notes", text: $details.notes, axis: .vertical)
            }

            if let error {
                Section { Text(error).foregroundStyle(.red) }
            }

            Section {
                Button("Upload for customers", action: onUpload)
                    .frame(maxWidth: .infinity)
                    .disabled(details.sku.trimmingCharacters(in: .whitespaces).isEmpty)
                Button("Discard scan", role: .destructive, action: onDiscard)
                    .frame(maxWidth: .infinity)
            }
        }
        .task(id: details.sku) {
            try? await Task.sleep(for: .milliseconds(400))
            let sku = details.sku.trimmingCharacters(in: .whitespaces)
            knownProduct = sku.isEmpty ? nil : try? await APIClient().product(sku: sku)
        }
        .sheet(item: Binding(get: { barcodeTarget.map(BarcodeTarget.init) }, set: { barcodeTarget = $0?.keyPath })) { target in
            BarcodeScannerView { code in
                details[keyPath: target.keyPath] = code
                barcodeTarget = nil
            }
            .ignoresSafeArea()
        }
        .fullScreenCover(isPresented: $showAR) {
            ARQuickLookView(url: result.modelURL).ignoresSafeArea()
        }
    }

    private func scanField(_ title: String, _ keyPath: WritableKeyPath<ScanDetails, String>) -> some View {
        HStack {
            TextField(title, text: Binding(get: { details[keyPath: keyPath] }, set: { details[keyPath: keyPath] = $0 }))
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
            if DataScannerViewController.isSupported {
                Button { barcodeTarget = keyPath } label: { Image(systemName: "barcode.viewfinder") }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Scan barcode for \(title)")
            }
        }
    }
}

private struct BarcodeTarget: Identifiable {
    let keyPath: WritableKeyPath<ScanDetails, String>
    var id: String { "\(keyPath)" }
}

/// Reads the first barcode or QR code it sees (pallet labels, SSCC, GS1-128…).
struct BarcodeScannerView: UIViewControllerRepresentable {
    let onCode: (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onCode: onCode) }

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(recognizedDataTypes: [.barcode()],
                                                qualityLevel: .accurate,
                                                isHighlightingEnabled: true)
        scanner.delegate = context.coordinator
        try? scanner.startScanning()
        return scanner
    }

    func updateUIViewController(_ controller: DataScannerViewController, context: Context) {}

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let onCode: (String) -> Void
        private var done = false
        init(onCode: @escaping (String) -> Void) { self.onCode = onCode }

        func dataScanner(_ scanner: DataScannerViewController, didAdd items: [RecognizedItem], allItems: [RecognizedItem]) {
            guard !done else { return }
            for item in items {
                if case .barcode(let code) = item, let value = code.payloadStringValue, !value.isEmpty {
                    done = true
                    scanner.stopScanning()
                    onCode(value)
                    return
                }
            }
        }
    }
}
