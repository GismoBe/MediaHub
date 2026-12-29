import SwiftUI

/// Plex koppelen met een code op plex.tv/link.
struct PlexLoginView: View {
    @EnvironmentObject var store: StreamingSourcesStore
    @State private var code = ""
    @State private var message = ""
    @State private var task: Task<Void, Never>?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(tr("Sign in with a code. Nothing to type on the Apple TV.")).font(.caption)
            if !code.isEmpty {
                Text(tr("Go to plex.tv/link and enter this code:")).font(.callout)
                Text(code).font(.system(size: 64, weight: .heavy, design: .monospaced))
            }
            Button {
                task?.cancel()
                task = Task { await link() }
            } label: {
                MHPillLabel(title: tr("Sign in with Plex"), icon: "qrcode", isPrimary: false, accent: .white)
            }
            .buttonStyle(MHFlatButtonStyle())
            if !message.isEmpty { Text(message).font(.caption) }
        }
        .foregroundStyle(.white)
        .onDisappear { task?.cancel() }
    }

    private func link() async {
        message = ""
        let pin = await MediaServerService.json("https://plex.tv/api/v2/pins",
                                                headers: MediaServerService.plexHeaders(), post: true) as? [String: Any]
        guard let id = pin?["id"] as? Int, let value = pin?["code"] as? String else {
            message = tr("Could not reach Plex.")
            return
        }
        code = value
        for _ in 0..<120 {
            try? await Task.sleep(for: .seconds(3))
            if Task.isCancelled { return }
            let state = await MediaServerService.json("https://plex.tv/api/v2/pins/\(id)",
                                                      headers: MediaServerService.plexHeaders()) as? [String: Any]
            if let token = state?["authToken"] as? String {
                await connect(token)
                code = ""
                return
            }
        }
        code = ""
    }

    private func connect(_ token: String) async {
        let list = await MediaServerService.json("https://plex.tv/api/v2/resources?includeHttps=1",
                                                 headers: MediaServerService.plexHeaders(token)) as? [[String: Any]] ?? []
        for server in list where (server["provides"] as? String)?.contains("server") == true {
            let access = server["accessToken"] as? String ?? token
            let connections = server["connections"] as? [[String: Any]] ?? []
            // Eerst thuisnetwerk proberen
            let sorted = connections.sorted { ($0["local"] as? Bool == true) && ($1["local"] as? Bool != true) }
            for connection in sorted {
                guard let uri = connection["uri"] as? String,
                      await MediaServerService.json(uri + "/identity", headers: MediaServerService.plexHeaders(access)) != nil
                else { continue }
                OpenSubtitlesAccount.save(access, "plexToken")
                store.plexURL = uri
                message = tr("Connected")
                return
            }
        }
        message = tr("No reachable Plex server found.")
    }
}

/// Jellyfin of Emby: adres, gebruikersnaam en wachtwoord.
struct JellyfinLoginView: View {
    @EnvironmentObject var store: StreamingSourcesStore
    @State private var address = ""
    @State private var username = ""
    @State private var password = ""
    @State private var message = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            field("Address", "With its port, as you open it in a browser.") {
                TextField("192.168.1.20:8096", text: $address)
            }
            field("Username", "Your Jellyfin or Emby username.") {
                TextField(tr("Username"), text: $username)
            }
            field("Password", "Only used to sign in. MediaHub keeps the server's sign-in key, not your password.") {
                SecureField(tr("Password (leave empty if none)"), text: $password)
            }
            Button {
                Task {
                    let ok = await MediaServerService.jellyfinSignIn(address: address, username: username, password: password)
                    if ok { store.jellyfinURL = address }
                    password = ""
                    message = tr(ok ? "Connected" : "Sign in failed. Check the address and your details.")
                }
            } label: {
                MHPillLabel(title: tr("Add server"), icon: "plus", isPrimary: false, accent: .white)
            }
            .buttonStyle(MHFlatButtonStyle())
            if !message.isEmpty { Text(message).font(.caption) }
        }
        .foregroundStyle(.white)
        .autocorrectionDisabled()
        .textInputAutocapitalization(.never)
        .onAppear { address = store.jellyfinURL }
    }

    private func field<F: View>(_ title: String, _ help: String, @ViewBuilder input: () -> F) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(tr(title)).font(.headline)
            Text(tr(help)).font(.caption).opacity(0.75)
            input()
        }
    }
}
