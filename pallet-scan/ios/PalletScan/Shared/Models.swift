import Foundation

struct Product: Codable, Identifiable, Hashable {
    let sku: String
    let name: String
    let description: String
    let category: String
    let scans: [PalletScan]

    var id: String { sku }
}

struct PalletScan: Codable, Identifiable, Hashable {
    let id: String
    let sku: String
    let palletId: String
    let lot: String
    let quantity: Int?
    let dimensions: Dimensions?
    let notes: String
    let scannedAt: Date
    /// USDZ: used by the app's 3D and AR views. Nil for scans uploaded as GLB only.
    let modelUrl: String?
    /// GLB: used by the website's 3D viewer.
    let glbUrl: String?
    let thumbnailUrl: String?
    let viewerUrl: String?

    var title: String { palletId.isEmpty ? "Scan" : "Pallet \(palletId)" }
}

/// Bounding box of a scan, in metres.
struct Dimensions: Codable, Hashable {
    var width: Double
    var depth: Double
    var height: Double

    var metric: String {
        let cm = { (m: Double) in Int((m * 100).rounded()) }
        return "\(cm(width)) × \(cm(depth)) × \(cm(height)) cm"
    }

    var imperial: String {
        let inch = { (m: Double) in Int((m * 39.3701).rounded()) }
        return "\(inch(width)) × \(inch(depth)) × \(inch(height)) in"
    }
}

extension JSONDecoder {
    static let api: JSONDecoder = {
        let decoder = JSONDecoder()
        let withFraction = ISO8601DateFormatter()
        withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let plain = ISO8601DateFormatter()
        decoder.dateDecodingStrategy = .custom { d in
            let s = try d.singleValueContainer().decode(String.self)
            if let date = withFraction.date(from: s) ?? plain.date(from: s) { return date }
            throw DecodingError.dataCorrupted(.init(codingPath: d.codingPath, debugDescription: "Bad date \(s)"))
        }
        return decoder
    }()
}
