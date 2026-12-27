import Foundation

@MainActor
class DownloadManager: ObservableObject {
    static let shared = DownloadManager()

    @Published var downloadingURLs: Set<String> = []
    @Published var downloadedURLs: Set<String> = []

    private var savedMap: [String: String] = [:] // streamURL -> bestandsnaam

    init() {
        if let saved = UserDefaults.standard.dictionary(forKey: "mh_downloadedStreams") as? [String: String] {
            savedMap = saved
            downloadedURLs = Set(saved.keys)
        }
    }

    func localFileURL(for streamURL: String) -> URL? {
        guard let filename = savedMap[streamURL] else { return nil }
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
        let url = docs?.appendingPathComponent(filename)
        if let u = url, FileManager.default.fileExists(atPath: u.path) {
            return u
        }
        return nil
    }

    func downloadStream(urlString: String, suggestedName: String) {
        guard let url = URL(string: urlString), !downloadingURLs.contains(urlString) else { return }
        downloadingURLs.insert(urlString)

        let cleanName = suggestedName
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: " ", with: ".")
        let finalFilename = cleanName.hasSuffix(".mp4") || cleanName.hasSuffix(".mkv")
            ? cleanName
            : "\(cleanName).mp4"

        Task {
            do {
                let (tempURL, _) = try await URLSession.shared.download(from: url)
                let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                let destURL = docs.appendingPathComponent(finalFilename)
                if FileManager.default.fileExists(atPath: destURL.path) {
                    try FileManager.default.removeItem(at: destURL)
                }
                try FileManager.default.moveItem(at: tempURL, to: destURL)

                self.savedMap[urlString] = finalFilename
                self.downloadedURLs.insert(urlString)
                UserDefaults.standard.set(self.savedMap, forKey: "mh_downloadedStreams")
            } catch {
                print("Download error: \(error.localizedDescription)")
            }
            self.downloadingURLs.remove(urlString)
        }
    }
}
