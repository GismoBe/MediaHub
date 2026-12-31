import SwiftUI

enum Tracker: String, Identifiable {
    case trakt = "Trakt", simkl = "Simkl"
    var id: String { rawValue }
}

/// Aanmelden met een code en bekeken titels doorsturen naar Trakt en Simkl.
@MainActor
enum TrackerSync {
    private static let traktID = "C2cAylW-ZsQFu7hTwX7vJ2vsgpQ8ToXwypZnJMhnBlo"
    private static let simklID = "9215828a431ffb2d4e5a043b6cc686d4f6edb5c42d7ff5e9c539cb203c629d5e"
    private static var sent: Set<String> = []

    struct Code {
        let userCode: String
        let url: String
        let deviceCode: String
        let interval: Int
        let expires: Date
        let legacy: Bool // oude Simkl PIN-methode
    }

    private static func call(_ tracker: Tracker, _ path: String, body: [String: Any]? = nil,
                             form: Bool = false, token: String? = nil) async -> (Int, [String: Any]) {
        let oauth = path.hasPrefix("oauth")
        let host = tracker == .trakt ? (oauth ? "auth.trakt.tv" : "api.trakt.tv") : "api.simkl.com"
        var parts = URLComponents(string: "https://\(host)/\(path)")!
        if tracker == .simkl {
            parts.queryItems = [URLQueryItem(name: "client_id", value: simklID),
                                URLQueryItem(name: "app-name", value: "mediahub"),
                                URLQueryItem(name: "app-version", value: "1.0")]
        }
        var request = URLRequest(url: parts.url!)
        request.setValue("mediahub/1.0", forHTTPHeaderField: "User-Agent")
        if tracker == .trakt {
            request.setValue("2", forHTTPHeaderField: "trakt-api-version")
            request.setValue(traktID, forHTTPHeaderField: "trakt-api-key")
        }
        if let token { request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization") }
        if let body {
            request.httpMethod = "POST"
            if form {
                var encoded = URLComponents()
                encoded.queryItems = body.map { URLQueryItem(name: $0.key, value: "\($0.value)") }
                request.httpBody = encoded.percentEncodedQuery?.data(using: .utf8)
                request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
            } else {
                request.httpBody = try? JSONSerialization.data(withJSONObject: body)
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            }
        }
        guard let (data, response) = try? await URLSession.shared.data(for: request) else { return (0, [:]) }
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        return ((response as? HTTPURLResponse)?.statusCode ?? 0, json ?? [:])
    }

    static func requestCode(_ tracker: Tracker) async -> Code? {
        var legacy = false
        var result: (Int, [String: Any])
        if tracker == .trakt {
            result = await call(.trakt, "oauth/device/code", body: ["client_id": traktID])
        } else {
            result = await call(.simkl, "oauth2/device",
                                body: ["client_id": simklID, "scope": "media:read media:write"], form: true)
            if result.0 != 200 {
                legacy = true
                result = await call(.simkl, "oauth/pin")
            }
        }
        let json = result.1
        guard result.0 == 200, let user = json["user_code"] as? String else { return nil }
        return Code(userCode: user,
                    url: json["verification_url"] as? String ?? json["verification_uri"] as? String ?? "",
                    deviceCode: json["device_code"] as? String ?? "",
                    interval: json["interval"] as? Int ?? 5,
                    expires: Date().addingTimeInterval(Double(json["expires_in"] as? Int ?? 600)),
                    legacy: legacy)
    }

    /// Wacht tot de code op de telefoon is bevestigd.
    static func waitForApproval(_ tracker: Tracker, _ code: Code) async -> Bool {
        while !Task.isCancelled && Date() < code.expires {
            try? await Task.sleep(for: .seconds(code.interval))
            let result: (Int, [String: Any])
            if tracker == .trakt {
                result = await call(.trakt, "oauth/device/token",
                                    body: ["code": code.deviceCode, "client_id": traktID])
            } else if code.legacy {
                result = await call(.simkl, "oauth/pin/" + code.userCode)
            } else {
                result = await call(.simkl, "oauth2/token", body: [
                    "grant_type": "urn:ietf:params:oauth:grant-type:device_code",
                    "device_code": code.deviceCode, "client_id": simklID], form: true)
            }
            if result.0 == 200, result.1["access_token"] is String {
                store(tracker, result.1)
                return true
            }
            if [404, 409, 410, 418].contains(result.0) { return false }
        }
        return false
    }

    private static func store(_ tracker: Tracker, _ json: [String: Any]) {
        guard let access = json["access_token"] as? String else { return }
        if tracker == .trakt { TokenStore.shared.traktToken = access }
        else { TokenStore.shared.simklToken = access }
        OpenSubtitlesAccount.save(json["refresh_token"] as? String ?? "", tracker.rawValue + "Refresh")
        let life = json["expires_in"] as? Int ?? 0
        UserDefaults.standard.set(life > 0 ? Date().timeIntervalSince1970 + Double(life) : 0,
                                  forKey: tracker.rawValue + "Expires")
    }

    static func disconnect(_ tracker: Tracker) {
        if tracker == .trakt { TokenStore.shared.traktToken = "" }
        else { TokenStore.shared.simklToken = "" }
        OpenSubtitlesAccount.save("", tracker.rawValue + "Refresh")
    }

    /// Geldige token, zo nodig eerst vernieuwd.
    private static func token(_ tracker: Tracker) async -> String? {
        let current = tracker == .trakt ? TokenStore.shared.traktToken : TokenStore.shared.simklToken
        guard !current.isEmpty else { return nil }
        let expires = UserDefaults.standard.double(forKey: tracker.rawValue + "Expires")
        guard expires > 0, expires < Date().timeIntervalSince1970 + 3600 else { return current }
        var body: [String: Any] = [
            "grant_type": "refresh_token",
            "refresh_token": OpenSubtitlesAccount.read(tracker.rawValue + "Refresh"),
            "client_id": tracker == .trakt ? traktID : simklID]
        if tracker == .trakt { body["redirect_uri"] = "urn:ietf:wg:oauth:2.0:oob" }
        let result = await call(tracker, tracker == .trakt ? "oauth/token" : "oauth2/token",
                                body: body, form: tracker == .simkl)
        guard result.0 == 200 else { return nil }
        store(tracker, result.1)
        return result.1["access_token"] as? String
    }

    private static var isKidsProfile: Bool {
        guard let data = UserDefaults.standard.data(forKey: "mh_profiles"),
              let profiles = try? JSONDecoder().decode([UserProfile].self, from: data) else { return false }
        let active = UserDefaults.standard.string(forKey: "activeProfileId")
        return profiles.first { $0.id == active }?.isKids ?? false
    }

    /// key is "tt123" (film) of "tt123:seizoen:aflevering".
    static func markWatched(_ key: String) {
        let parts = key.split(separator: ":").map(String.init)
        guard let id = parts.first, id.hasPrefix("tt"), !isKidsProfile, !sent.contains(key) else { return }
        sent.insert(key)
        var item: [String: Any] = ["ids": ["imdb": id]]
        var kind = "movies"
        if parts.count == 3, let season = Int(parts[1]), let episode = Int(parts[2]) {
            item["seasons"] = [["number": season, "episodes": [["number": episode]]]]
            kind = "shows"
        }
        let body: [String: Any] = [kind: [item]]
        Task {
            for tracker in [Tracker.trakt, .simkl] {
                guard let access = await token(tracker) else { continue }
                let status = await call(tracker, "sync/history", body: body, token: access).0
                if status != 200 && status != 201 { sent.remove(key) }
            }
        }
    }
}

struct TrackerLoginView: View {
    let tracker: Tracker
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var tokens = TokenStore.shared
    @State private var code: TrackerSync.Code?
    @State private var message = ""

    private var connected: Bool {
        !(tracker == .trakt ? tokens.traktToken : tokens.simklToken).isEmpty
    }

    var body: some View {
        ZStack {
            MHBackground()
            VStack(spacing: 30) {
                Text(tracker.rawValue).font(.largeTitle.bold())
                if connected {
                    Text(tr("Verbonden"))
                    Button(tr("Disconnect")) { TrackerSync.disconnect(tracker) }
                } else if let code {
                    Text(tr("Go to this address on your phone and enter the code"))
                    Text(code.url)
                    Text(code.userCode).font(.system(size: 60, weight: .heavy, design: .monospaced))
                    ProgressView()
                }
                Text(message)
                Button(tr("Klaar")) { dismiss() }
            }
            .foregroundStyle(.white)
            .padding(40)
        }
        .task {
            guard !connected else { return }
            code = await TrackerSync.requestCode(tracker)
            guard let code else { message = tr("Sign-in failed. Try again."); return }
            if !(await TrackerSync.waitForApproval(tracker, code)), !Task.isCancelled {
                self.code = nil
                message = tr("Sign-in failed. Try again.")
            }
        }
    }
}
