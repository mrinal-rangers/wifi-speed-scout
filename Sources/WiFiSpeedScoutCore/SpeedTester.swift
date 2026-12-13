import Foundation

public enum SpeedMath {
    public static func megabitsPerSecond(bytes: Int, seconds: TimeInterval) -> Double {
        guard bytes > 0, seconds > 0 else { return 0 }
        return Double(bytes) * 8 / seconds / 1_000_000
    }

    public static func median(_ values: [Double]) -> Double? {
        guard !values.isEmpty else { return nil }
        let sorted = values.sorted()
        let mid = sorted.count / 2
        return sorted.count % 2 == 0 ? (sorted[mid - 1] + sorted[mid]) / 2 : sorted[mid]
    }
}

public enum SpeedTestError: LocalizedError {
    case badStatus(Int)

    public var errorDescription: String? {
        switch self {
        case .badStatus(let code): return "Speed test server returned HTTP \(code)"
        }
    }
}

/// Measures latency, download and upload throughput against Cloudflare's public speed test endpoints.
public struct SpeedTester: Sendable {
    public var baseURL: String
    public var downloadBytes: Int
    public var uploadBytes: Int
    public var latencySamples: Int

    public init(
        baseURL: String = "https://speed.cloudflare.com",
        downloadBytes: Int = 25_000_000,
        uploadBytes: Int = 8_000_000,
        latencySamples: Int = 6
    ) {
        self.baseURL = baseURL
        self.downloadBytes = downloadBytes
        self.uploadBytes = uploadBytes
        self.latencySamples = latencySamples
    }

    private func makeSession() -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        config.urlCache = nil
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 60
        config.waitsForConnectivity = false
        return URLSession(configuration: config)
    }

    private func request(_ path: String) -> URLRequest {
        var req = URLRequest(url: URL(string: "\(baseURL)/\(path)")!)
        req.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        return req
    }

    private static func check(_ response: URLResponse) throws {
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw SpeedTestError.badStatus(http.statusCode)
        }
    }

    /// Polls until the internet is reachable over the current interface (DHCP / captive portals can take a while after joining).
    public func waitForInternet(timeout: TimeInterval) async -> Bool {
        let session = makeSession()
        defer { session.invalidateAndCancel() }
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline, !Task.isCancelled {
            if let (_, response) = try? await session.data(for: request("__down?bytes=0")),
               (response as? HTTPURLResponse)?.statusCode == 200 {
                return true
            }
            try? await Task.sleep(nanoseconds: 1_000_000_000)
        }
        return false
    }

    public func run(progress: @escaping @Sendable (String) -> Void) async throws -> SpeedResult {
        let session = makeSession()
        defer { session.invalidateAndCancel() }

        progress("Measuring latency")
        var samples: [Double] = []
        // The first request pays for DNS + TLS setup, so it is discarded.
        for index in 0...latencySamples {
            let start = Date()
            let (_, response) = try await session.data(for: request("__down?bytes=0"))
            try Self.check(response)
            if index > 0 { samples.append(Date().timeIntervalSince(start) * 1000) }
        }

        progress("Testing download")
        let downStart = Date()
        let (data, downResponse) = try await session.data(for: request("__down?bytes=\(downloadBytes)"))
        let downSeconds = Date().timeIntervalSince(downStart)
        try Self.check(downResponse)

        progress("Testing upload")
        var upload = request("__up")
        upload.httpMethod = "POST"
        upload.setValue("application/octet-stream", forHTTPHeaderField: "Content-Type")
        let upStart = Date()
        let (_, upResponse) = try await session.upload(for: upload, from: Data(count: uploadBytes))
        let upSeconds = Date().timeIntervalSince(upStart)
        try Self.check(upResponse)

        return SpeedResult(
            downloadMbps: SpeedMath.megabitsPerSecond(bytes: data.count, seconds: downSeconds),
            uploadMbps: SpeedMath.megabitsPerSecond(bytes: uploadBytes, seconds: upSeconds),
            latencyMs: SpeedMath.median(samples) ?? 0
        )
    }
}
