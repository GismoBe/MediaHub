import Foundation

// MARK: - Installed Addon
struct InstalledAddon: Codable, Identifiable, Equatable {
    var id: String { baseURL }
    let baseURL: String
    let manifest: StremioManifest
}

// MARK: - Manifest
struct StremioManifest: Codable, Identifiable, Equatable {
    let id: String
    let version: String
    let name: String
    let description: String?
    let logo: String?
    let types: [String]
    let catalogs: [StremioCatalogDefinition]?
}

struct StremioCatalogDefinition: Codable, Identifiable, Equatable {
    let type: String
    let id: String
    let name: String?
    
    var uniqueId: String { "\(type)_\(id)" }
}

// MARK: - Catalog & Meta
struct CatalogResponse: Codable {
    let metas: [MetaPreview]
}

struct MetaResponse: Codable {
    let meta: MetaDetail
}

struct MetaPreview: Codable, Identifiable, Equatable {
    let id: String
    let type: String
    let name: String
    let poster: String?
    let background: String?
    let description: String?
    let releaseInfo: String?
}

struct MetaDetail: Codable, Identifiable {
    let id: String
    let type: String
    let name: String
    let poster: String?
    let background: String?
    let description: String?
    let releaseInfo: String?
    let genres: [String]?
    let cast: [String]?
    let videos: [VideoEpisode]?
}

struct VideoEpisode: Codable, Identifiable {
    let id: String
    let title: String?
    let season: Int?
    let episode: Int?
    let overview: String?
    let thumbnail: String?
    let released: String?
}

// MARK: - Streams
struct StreamResponse: Codable {
    let streams: [StreamItem]
}

struct StreamItem: Codable, Identifiable {
    var id: String { url ?? infoHash ?? UUID().uuidString }
    let name: String?
    let title: String?
    let description: String?
    let url: String?
    let infoHash: String?
    let behaviorHints: BehaviorHints?
    
    var displayTitle: String {
        title ?? description ?? name ?? "Stream"
    }
    
    var isDirectPlayable: Bool {
        url != nil
    }
}

struct BehaviorHints: Codable {
    let bingeGroup: String?
    let filename: String?
}
