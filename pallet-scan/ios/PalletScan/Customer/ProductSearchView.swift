import SwiftUI

struct ProductSearchView: View {
    @State private var query = ""
    @State private var results: [Product] = []
    @State private var error: String?
    @State private var loading = false

    var body: some View {
        NavigationStack {
            List(results) { product in
                NavigationLink(value: product) { ProductRow(product: product) }
            }
            .overlay {
                if let error {
                    ContentUnavailableView("Can't reach server", systemImage: "wifi.exclamationmark", description: Text(error))
                } else if !loading && results.isEmpty {
                    ContentUnavailableView.search(text: query)
                }
            }
            .navigationTitle("Products")
            .searchable(text: $query, prompt: "Name, SKU, pallet ID or lot")
            .task(id: query) {
                try? await Task.sleep(for: .milliseconds(250)) // debounce typing
                guard !Task.isCancelled else { return }
                await load()
            }
            .refreshable { await load() }
            .navigationDestination(for: Product.self) { ProductDetailView(product: $0) }
        }
    }

    private func load() async {
        loading = true
        defer { loading = false }
        do {
            results = try await APIClient().search(query)
            error = nil
        } catch is CancellationError {
        } catch {
            self.error = error.localizedDescription
        }
    }
}

private struct ProductRow: View {
    let product: Product

    var body: some View {
        HStack(spacing: 12) {
            ScanThumbnail(path: product.scans.first?.thumbnailUrl)
                .frame(width: 56, height: 56)
            VStack(alignment: .leading, spacing: 2) {
                Text(product.name).font(.headline)
                Text("SKU \(product.sku)").font(.caption).foregroundStyle(.secondary)
                Label(product.scans.isEmpty ? "No 3D scan yet" : "\(product.scans.count) 3D scan\(product.scans.count == 1 ? "" : "s")",
                      systemImage: "cube")
                    .font(.caption)
                    .foregroundStyle(product.scans.isEmpty ? Color.secondary : Color.accentColor)
            }
        }
    }
}

struct ScanThumbnail: View {
    let path: String?

    var body: some View {
        Group {
            if let path {
                AsyncImage(url: APIClient().absoluteURL(path)) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    Color.secondary.opacity(0.15)
                }
            } else {
                ZStack {
                    Color.secondary.opacity(0.15)
                    Image(systemName: "shippingbox").foregroundStyle(.secondary)
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}
