import Foundation

actor AddonClient {
    static let shared = AddonClient()
    private let session: URLSession
    
    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 15
        self.session = URLSession(configuration: config)
    }
    
    static func normalizeBaseURL(_ rawURL: String) -> String {
        var cleaned = rawURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("stremio://") {
            cleaned = cleaned.replacingOccurrences(of: "stremio://", with: "https://")
        }
        if cleaned.hasSuffix("/manifest.json") {
            cleaned = String(cleaned.dropLast("/manifest.json".count))
        }
        if cleaned.hasSuffix("/") {
            cleaned.removeLast()
        }
        return cleaned
    }
    
    private func fetch<T: Decodable>(urlString: String) async throws -> T {
        guard let url = URL(string: urlString) else {
            throw URLError(.badURL)
        }
        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(T.self, from: data)
    }
    
    func fetchManifest(from rawURL: String) async throws -> StremioManifest {
        let base = Self.normalizeBaseURL(rawURL)
        return try await fetch(urlString: "\(base)/manifest.json")
    }
    
    func fetchCatalog(baseURL: String, type: String, id: String, search: String? = nil) async throws -> [MetaPreview] {
        let base = Self.normalizeBaseURL(baseURL)
        var endpoint = "\(base)/catalog/\(type)/\(id)"
        if let search, !search.isEmpty,
           let encoded = search.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) {
            endpoint += "/search=\(encoded)"
        }
        endpoint += ".json"
        
        let response: CatalogResponse = try await fetch(urlString: endpoint)
        return response.metas
    }
    
    func fetchMeta(baseURL: String, type: String, id: String) async throws -> MetaDetail {
        let base = Self.normalizeBaseURL(baseURL)
        let response: MetaResponse = try await fetch(urlString: "\(base)/meta/\(type)/\(id).json")
        return response.meta
    }
    
    func fetchStreams(baseURL: String, type: String, id: String) async throws -> [StreamItem] {
        let base = Self.normalizeBaseURL(baseURL)
        let response: StreamResponse = try await fetch(urlString: "\(base)/stream/\(type)/\(id).json")
        return response.streams.filter { $0.isDirectPlayable }
    }
}
