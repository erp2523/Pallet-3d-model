import Foundation

struct APIError: LocalizedError {
    let status: Int
    let message: String
    var errorDescription: String? { "Server error \(status): \(message)" }
}

struct APIClient {
    var baseURL = AppConfig.serverURL
    var apiKey = AppConfig.apiKey

    func absoluteURL(_ path: String) -> URL {
        URL(string: path, relativeTo: baseURL)!.absoluteURL
    }

    func health() async throws {
        _ = try await send(URLRequest(url: absoluteURL("/api/health")))
    }

    /// Searches by product name, SKU, pallet ID or lot number.
    func search(_ query: String) async throws -> [Product] {
        var comps = URLComponents(url: absoluteURL("/api/products"), resolvingAgainstBaseURL: false)!
        comps.queryItems = [URLQueryItem(name: "q", value: query)]
        return try JSONDecoder.api.decode([Product].self, from: try await send(URLRequest(url: comps.url!)))
    }

    func product(sku: String) async throws -> Product? {
        do {
            let data = try await send(URLRequest(url: absoluteURL("/api/products/\(sku.urlPathEscaped)")))
            return try JSONDecoder.api.decode(Product.self, from: data)
        } catch let error as APIError where error.status == 404 {
            return nil
        }
    }

    @discardableResult
    func upsertProduct(sku: String, name: String, category: String = "", description: String = "") async throws -> Product {
        var req = URLRequest(url: absoluteURL("/api/products/\(sku.urlPathEscaped)"))
        req.httpMethod = "PUT"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONEncoder().encode(["name": name, "category": category, "description": description])
        return try JSONDecoder.api.decode(Product.self, from: try await send(req))
    }

    /// Uploads a USDZ model (+ optional JPEG thumbnail) as a new pallet scan.
    /// The multipart body is streamed from a temp file so large models don't sit in memory.
    func uploadScan(sku: String, modelURL: URL, thumbnailJPEG: Data?, fields: [String: String]) async throws -> PalletScan {
        let boundary = "Boundary-\(UUID().uuidString)"
        let bodyURL = FileManager.default.temporaryDirectory.appendingPathComponent("upload-\(UUID().uuidString)")
        FileManager.default.createFile(atPath: bodyURL.path, contents: nil)
        defer { try? FileManager.default.removeItem(at: bodyURL) }

        let out = try FileHandle(forWritingTo: bodyURL)
        func write(_ s: String) { out.write(Data(s.utf8)) }
        for (key, value) in fields where !value.isEmpty {
            write("--\(boundary)\r\nContent-Disposition: form-data; name=\"\(key)\"\r\n\r\n\(value)\r\n")
        }
        if let thumbnailJPEG {
            write("--\(boundary)\r\nContent-Disposition: form-data; name=\"thumbnail\"; filename=\"thumb.jpg\"\r\nContent-Type: image/jpeg\r\n\r\n")
            out.write(thumbnailJPEG)
            write("\r\n")
        }
        write("--\(boundary)\r\nContent-Disposition: form-data; name=\"model\"; filename=\"scan.usdz\"\r\nContent-Type: model/vnd.usdz+zip\r\n\r\n")
        let model = try FileHandle(forReadingFrom: modelURL)
        while let chunk = try model.read(upToCount: 4 << 20), !chunk.isEmpty { out.write(chunk) }
        try model.close()
        write("\r\n--\(boundary)--\r\n")
        try out.close()

        var req = URLRequest(url: absoluteURL("/api/products/\(sku.urlPathEscaped)/scans"))
        req.httpMethod = "POST"
        req.timeoutInterval = 300
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        req.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        let (data, response) = try await URLSession.shared.upload(for: req, fromFile: bodyURL)
        try check(data, response)
        return try JSONDecoder.api.decode(PalletScan.self, from: data)
    }

    private func send(_ request: URLRequest) async throws -> Data {
        var req = request
        if !apiKey.isEmpty { req.setValue(apiKey, forHTTPHeaderField: "x-api-key") }
        let (data, response) = try await URLSession.shared.data(for: req)
        try check(data, response)
        return data
    }

    private func check(_ data: Data, _ response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) else { return }
        let message = (try? JSONDecoder().decode([String: String].self, from: data))?["error"] ?? "Unknown error"
        throw APIError(status: http.statusCode, message: message)
    }
}

/// Downloads USDZ files once and keeps them in Caches so 3D/AR views open instantly next time.
actor ModelCache {
    static let shared = ModelCache()
    private var inFlight: [String: Task<URL, Error>] = [:]

    func localURL(for scan: PalletScan, client: APIClient = APIClient()) async throws -> URL {
        let dir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Models", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let dest = dir.appendingPathComponent("\(scan.id).usdz") // QuickLook needs the .usdz extension
        if FileManager.default.fileExists(atPath: dest.path) { return dest }
        if let task = inFlight[scan.id] { return try await task.value }
        guard let modelPath = scan.modelUrl else { throw NoUSDZError() }

        let task = Task<URL, Error> {
            let (tmp, response) = try await URLSession.shared.download(from: client.absoluteURL(modelPath))
            if let http = response as? HTTPURLResponse, http.statusCode != 200 {
                throw APIError(status: http.statusCode, message: "Model download failed")
            }
            try? FileManager.default.removeItem(at: dest)
            try FileManager.default.moveItem(at: tmp, to: dest)
            return dest
        }
        inFlight[scan.id] = task
        defer { inFlight[scan.id] = nil }
        return try await task.value
    }
}

/// The scan was uploaded as GLB only; the app's viewers need USDZ.
struct NoUSDZError: LocalizedError {
    var errorDescription: String? { "This scan has no iPhone (USDZ) model. Open it on the website instead." }
}

private extension String {
    var urlPathEscaped: String {
        addingPercentEncoding(withAllowedCharacters: .urlPathAllowed.subtracting(CharacterSet(charactersIn: "/"))) ?? self
    }
}
