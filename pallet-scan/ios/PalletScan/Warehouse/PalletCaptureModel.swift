import SwiftUI
import RealityKit
import ModelIO
import QuickLookThumbnailing

/// Drives one pallet scan end to end:
/// LiDAR capture (ObjectCaptureSession) → on-device reconstruction
/// (PhotogrammetrySession) → measure + thumbnail → upload to the server.
@MainActor @Observable
final class PalletCaptureModel {
    enum Phase {
        case idle
        case capturing
        case reconstructing(progress: Double)
        case review(ScanResult)
        case uploading
        case uploaded(PalletScan)
        case failed(String)
    }

    struct ScanResult {
        let modelURL: URL
        var dimensions: Dimensions
        let thumbnail: UIImage?
    }

    private(set) var phase: Phase = .idle
    private(set) var session: ObjectCaptureSession?
    var uploadError: String?
    var details = ScanDetails()
    private var folder: URL?
    private var stateTask: Task<Void, Never>?

    private var imagesDir: URL? { folder?.appendingPathComponent("Images", isDirectory: true) }
    private var checkpointDir: URL? { folder?.appendingPathComponent("Checkpoint", isDirectory: true) }
    private var modelURL: URL? { folder?.appendingPathComponent("Pallet.usdz") }

    func start() {
        reset()
        details = ScanDetails()
        uploadError = nil
        let root = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Scans/\(UUID().uuidString)", isDirectory: true)
        folder = root
        do {
            for dir in [imagesDir!, checkpointDir!] {
                try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            }
        } catch {
            phase = .failed("Couldn't create scan folder: \(error.localizedDescription)")
            return
        }

        let session = ObjectCaptureSession()
        var config = ObjectCaptureSession.Configuration()
        config.checkpointDirectory = checkpointDir
        session.start(imagesDirectory: imagesDir!, configuration: config)
        self.session = session
        phase = .capturing

        stateTask = Task { [weak self] in
            for await state in session.stateUpdates {
                guard let self else { return }
                switch state {
                case .completed:
                    // The capture session must be released before reconstruction can start.
                    self.session = nil
                    await self.reconstruct()
                    return
                case .failed(let error):
                    self.session = nil
                    self.phase = .failed("Capture failed: \(error.localizedDescription)")
                    return
                default:
                    break
                }
            }
        }
    }

    func cancel() {
        session?.cancel()
        reset()
        phase = .idle
    }

    private func reset() {
        stateTask?.cancel()
        stateTask = nil
        session = nil
        if let folder { try? FileManager.default.removeItem(at: folder) }
        folder = nil
    }

    private func reconstruct() async {
        guard let imagesDir, let checkpointDir, let modelURL else { return }
        phase = .reconstructing(progress: 0)
        do {
            var config = PhotogrammetrySession.Configuration()
            config.checkpointDirectory = checkpointDir
            let photogrammetry = try PhotogrammetrySession(input: imagesDir, configuration: config)
            try photogrammetry.process(requests: [.modelFile(url: modelURL)])
            outputLoop: for try await output in photogrammetry.outputs {
                switch output {
                case .requestProgress(_, let fraction):
                    phase = .reconstructing(progress: fraction)
                case .requestError(_, let error):
                    throw error
                case .processingCancelled:
                    phase = .idle
                    return
                case .processingComplete:
                    break outputLoop
                default:
                    break
                }
            }
            guard FileManager.default.fileExists(atPath: modelURL.path) else {
                throw CocoaError(.fileNoSuchFile)
            }
            let dims = Self.measure(modelURL)
            let thumb = await Self.thumbnail(for: modelURL)
            // Keep the photos only until the model exists; they are large.
            try? FileManager.default.removeItem(at: imagesDir)
            try? FileManager.default.removeItem(at: checkpointDir)
            phase = .review(ScanResult(modelURL: modelURL, dimensions: dims, thumbnail: thumb))
        } catch {
            phase = .failed("Reconstruction failed: \(error.localizedDescription)")
        }
    }

    func upload(_ result: ScanResult) async {
        phase = .uploading
        uploadError = nil
        let api = APIClient()
        let sku = details.sku.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            if try await api.product(sku: sku) == nil || !details.productName.isEmpty {
                try await api.upsertProduct(sku: sku,
                                            name: details.productName.isEmpty ? sku : details.productName,
                                            category: details.category)
            }
            let d = result.dimensions
            let scan = try await api.uploadScan(
                sku: sku,
                modelURL: result.modelURL,
                thumbnailJPEG: result.thumbnail?.jpegData(compressionQuality: 0.8),
                fields: [
                    "palletId": details.palletId,
                    "lot": details.lot,
                    "quantity": details.quantity,
                    "notes": details.notes,
                    "scannedBy": UserDefaults.standard.string(forKey: AppConfig.scannedByKey) ?? "",
                    "width": String(d.width), "depth": String(d.depth), "height": String(d.height),
                ])
            if let folder { try? FileManager.default.removeItem(at: folder) }
            folder = nil
            phase = .uploaded(scan)
        } catch {
            // Go back to review so nothing is lost and the user can retry.
            phase = .review(result)
            uploadError = error.localizedDescription
        }
    }

    /// Object Capture outputs real-world metres with Y up. Width is the longer
    /// side of the footprint, depth the shorter.
    static func measure(_ url: URL) -> Dimensions {
        let box = MDLAsset(url: url).boundingBox
        let size = box.maxBounds - box.minBounds
        let a = Double(size.x), b = Double(size.z)
        return Dimensions(width: max(a, b), depth: min(a, b), height: Double(size.y))
    }

    static func thumbnail(for url: URL) async -> UIImage? {
        let request = QLThumbnailGenerator.Request(fileAt: url, size: CGSize(width: 512, height: 512),
                                                   scale: 1, representationTypes: .thumbnail)
        return try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request).uiImage
    }
}

struct ScanDetails {
    var sku = ""
    var productName = ""
    var category = ""
    var palletId = ""
    var lot = ""
    var quantity = ""
    var notes = ""
}
