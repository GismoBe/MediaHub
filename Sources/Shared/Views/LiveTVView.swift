#if os(tvOS)
import SwiftUI

struct LiveChannel: Identifiable, Hashable {
    let id: String, name: String, group: String
    let logo: URL?, url: URL
    var streamID: String? = nil
}
struct LiveProgram: Identifiable {
    var id: Date { start }
    let title: String, info: String
    let start: Date, end: Date
    var progress: Double { min(max(Date().timeIntervalSince(start) / max(end.timeIntervalSince(start), 1), 0), 1) }
    var time: String { "\(start.formatted(date: .omitted, time: .shortened)) – \(end.formatted(date: .omitted, time: .shortened))" }
}

@MainActor final class LiveTVModel: ObservableObject {
    @Published var groups: [String] = []
    @Published var channels: [LiveChannel] = []
    @Published var epg: [String: [LiveProgram]] = [:]
    @Published var message = ""
    private var api: URLComponents?

    private func data(_ url: URL) async throws -> Data {
        let (d, r) = try await URLSession.shared.data(from: url)
        if let h = r as? HTTPURLResponse, h.statusCode >= 400 { throw URLError(.badServerResponse) }
        return d
    }
    private func call(_ action: String, _ extra: [URLQueryItem] = []) async throws -> Any {
        var c = api!
        c.queryItems! += [URLQueryItem(name: "action", value: action)] + extra
        return try JSONSerialization.jsonObject(with: await data(c.url!))
    }
    private func text(_ v: Any?) -> String { v.map { "\($0)" } ?? "" }

    func load(mode: String, address: String, user: String, pass: String) async {
        message = "Zenders laden…"; channels = []; groups = []; epg = [:]; api = nil
        var base = address.trimmingCharacters(in: .whitespaces)
        if !base.contains("://") { base = "http://" + base }
        do {
            if mode == "xtream" {
                while base.hasSuffix("/") { base.removeLast() }
                guard var c = URLComponents(string: base + "/player_api.php") else { throw URLError(.badURL) }
                c.queryItems = [.init(name: "username", value: user), .init(name: "password", value: pass)]
                api = c
                let cats = try await call("get_live_categories") as? [[String: Any]] ?? []
                var names: [String: String] = [:]
                for x in cats { names[text(x["category_id"])] = text(x["category_name"]) }
                let list = try await call("get_live_streams") as? [[String: Any]] ?? []
                channels = list.compactMap { x in
                    let id = text(x["stream_id"])
                    guard let url = URL(string: base)?.appendingPathComponent("live/\(user)/\(pass)/\(id).m3u8") else { return nil }
                    return LiveChannel(id: id, name: text(x["name"]), group: names[text(x["category_id"])] ?? "Overig",
                                       logo: URL(string: text(x["stream_icon"])), url: url, streamID: id)
                }
            } else {
                guard let url = URL(string: base) else { throw URLError(.badURL) }
                channels = parse(String(decoding: try await data(url), as: UTF8.self))
            }
            var seen = Set<String>()
            groups = channels.map(\.group).filter { seen.insert($0).inserted }
            message = channels.isEmpty ? "Geen zenders gevonden. Controleer je gegevens." : ""
        } catch {
            message = "Laden mislukt. Controleer adres en inloggegevens."
        }
    }

    private func parse(_ m3u: String) -> [LiveChannel] {
        func attr(_ key: String, _ line: String) -> String {
            guard let a = line.range(of: key + "=\""),
                  let b = line[a.upperBound...].firstIndex(of: "\"") else { return "" }
            return String(line[a.upperBound..<b])
        }
        var out: [LiveChannel] = [], info = ""
        for raw in m3u.split(whereSeparator: \.isNewline) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("#EXTINF") { info = line }
            else if !line.hasPrefix("#"), !info.isEmpty, let url = URL(string: line) {
                let group = attr("group-title", info)
                out.append(LiveChannel(id: "\(out.count)", name: info.components(separatedBy: ",").last ?? "Zender",
                                       group: group.isEmpty ? "Overig" : group, logo: URL(string: attr("tvg-logo", info)), url: url))
                info = ""
            }
        }
        return out
    }

    func loadEPG(_ ch: LiveChannel) async {
        guard api != nil, let id = ch.streamID, epg[ch.id] == nil,
              let json = try? await call("get_short_epg", [.init(name: "stream_id", value: id), .init(name: "limit", value: "6")]) as? [String: Any],
              let list = json["epg_listings"] as? [[String: Any]] else { return }
        func decode(_ v: Any?) -> String { Data(base64Encoded: text(v)).map { String(decoding: $0, as: UTF8.self) } ?? text(v) }
        epg[ch.id] = list.compactMap { x in
            guard let s = Double(text(x["start_timestamp"])), let e = Double(text(x["stop_timestamp"])), e > s else { return nil }
            return LiveProgram(title: decode(x["title"]), info: decode(x["description"]),
                               start: Date(timeIntervalSince1970: s), end: Date(timeIntervalSince1970: e))
        }
    }
}

private struct LiveRowStyle: ButtonStyle {
    var selected = false
    func makeBody(configuration: Configuration) -> some View { Row(c: configuration, selected: selected) }
    struct Row: View {
        let c: ButtonStyleConfiguration, selected: Bool
        @Environment(\.isFocused) private var focused
        var body: some View {
            c.label.padding(.horizontal, 20).padding(.vertical, 12)
                .background(.white.opacity(focused ? 0.28 : selected ? 0.18 : 0.07), in: RoundedRectangle(cornerRadius: 18))
                .overlay(RoundedRectangle(cornerRadius: 18).stroke(.white.opacity(focused ? 0.8 : 0), lineWidth: 2))
                .scaleEffect(focused ? 1.02 : 1)
                .animation(.easeOut(duration: 0.15), value: focused)
        }
    }
}

struct LiveTVView: View {
    @StateObject private var model = LiveTVModel()
    @AppStorage("live_mode") private var mode = "xtream"
    @AppStorage("live_address") private var address = ""
    @AppStorage("live_user") private var user = ""
    @AppStorage("live_pass") private var pass = ""
    @AppStorage("appTheme") private var themeRaw = AppTheme.mediaHub.rawValue
    @State private var group = ""
    @State private var guide = false
    @State private var setup = false
    @State private var playing: LiveChannel?
    @FocusState private var focused: String?

    private var accent: Color { (AppTheme(rawValue: themeRaw) ?? .mediaHub).accent }
    private var shown: [LiveChannel] { model.channels.filter { $0.group == group } }

    var body: some View {
        Group {
            if setup || address.isEmpty { form } else { browser }
        }
        .task { if !address.isEmpty && model.channels.isEmpty { await reload() } }
        .fullScreenCover(item: $playing) { AetherEnginePlayerView(url: $0.url, title: $0.name) }
    }

    private func reload() async {
        await model.load(mode: mode, address: address, user: user, pass: pass)
        group = model.groups.first ?? ""
    }

    private var form: some View {
        VStack(spacing: 24) {
            Text("Live TV instellen").font(.title2)
            Picker("Type", selection: $mode) { Text("Xtream").tag("xtream"); Text("M3U").tag("m3u") }.pickerStyle(.segmented)
            TextField(mode == "xtream" ? "Serveradres" : "M3U-link", text: $address)
            if mode == "xtream" {
                TextField("Gebruikersnaam", text: $user)
                SecureField("Wachtwoord", text: $pass)
            }
            Button("Opslaan en laden") { setup = false; Task { await reload() } }.disabled(address.isEmpty)
        }
        .frame(width: 900)
    }

    private var browser: some View {
        HStack(alignment: .top, spacing: 40) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 8) {
                    Button { guide.toggle() } label: { Label(guide ? "Zenderlijst" : "Tv-gids", systemImage: "calendar").frame(maxWidth: .infinity, alignment: .leading) }
                        .buttonStyle(LiveRowStyle())
                    Button { setup = true } label: { Label("Bron wijzigen", systemImage: "gearshape").frame(maxWidth: .infinity, alignment: .leading) }
                        .buttonStyle(LiveRowStyle())
                    Divider()
                    ForEach(model.groups, id: \.self) { g in
                        Button { group = g } label: { Label(g, systemImage: "folder").lineLimit(1).frame(maxWidth: .infinity, alignment: .leading) }
                            .buttonStyle(LiveRowStyle(selected: g == group))
                    }
                }.padding(12)
            }
            .frame(width: 440).focusSection()

            VStack(alignment: .leading, spacing: 16) {
                if !model.message.isEmpty { Text(model.message).foregroundStyle(.secondary) }
                if guide { preview }
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(shown) { ch in
                            Button { playing = ch } label: { row(ch) }
                                .buttonStyle(LiveRowStyle())
                                .focused($focused, equals: ch.id)
                                .task { await model.loadEPG(ch) }
                        }
                    }.padding(12)
                }
            }
            .focusSection()
        }
        .padding(.horizontal, 40)
    }

    private func now(_ ch: LiveChannel) -> LiveProgram? {
        model.epg[ch.id]?.first { $0.start <= Date() && $0.end > Date() }
    }

    private var preview: some View {
        let ch = shown.first { $0.id == focused } ?? shown.first
        let p = ch.flatMap { now($0) }
        return VStack(alignment: .leading, spacing: 8) {
            Text(ch?.name ?? "").font(.caption).foregroundStyle(accent)
            Text(p?.title ?? "Geen informatie").font(.title3).bold().lineLimit(1)
            Text(p?.time ?? " ").font(.caption)
            Text(p?.info ?? " ").font(.caption).foregroundStyle(.secondary).lineLimit(3)
        }
        .frame(maxWidth: .infinity, minHeight: 210, alignment: .topLeading)
    }

    private func row(_ ch: LiveChannel) -> some View {
        HStack(spacing: 20) {
            AsyncImage(url: ch.logo) { $0.resizable().scaledToFit() } placeholder: { Image(systemName: "tv") }
                .frame(width: 100, height: 56)
            if guide {
                Text(ch.name).font(.caption).lineLimit(1).frame(width: 220, alignment: .leading)
                timeline(ch)
            } else {
                VStack(alignment: .leading) {
                    Text(ch.name).font(.headline).lineLimit(1)
                    Text(now(ch)?.title ?? " ").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer()
                if let p = now(ch) {
                    VStack(alignment: .trailing) {
                        Text(p.time).font(.caption2)
                        ProgressView(value: p.progress).tint(accent).frame(width: 180)
                    }
                }
            }
        }
    }

    /// Twee uur vooruit, breedte naar duur.
    private func timeline(_ ch: LiveChannel) -> some View {
        GeometryReader { geo in
            let from = Date(timeIntervalSince1970: (Date().timeIntervalSince1970 / 1800).rounded(.down) * 1800)
            let scale = geo.size.width / 7200
            ZStack(alignment: .leading) {
                ForEach(model.epg[ch.id] ?? []) { p in
                    let a = max(p.start.timeIntervalSince(from), 0), b = min(p.end.timeIntervalSince(from), 7200)
                    if b > a {
                        VStack(alignment: .leading) {
                            Text(p.title).font(.caption2).bold()
                            Text(p.time).font(.system(size: 18))
                        }
                        .lineLimit(1).padding(.horizontal, 8)
                        .frame(width: max((b - a) * scale - 4, 0), height: 60, alignment: .leading)
                        .background(p.start <= Date() && p.end > Date() ? accent.opacity(0.35) : .white.opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        .offset(x: a * scale)
                    }
                }
            }
            .frame(width: geo.size.width, height: 60, alignment: .leading)
        }
        .frame(height: 60)
    }
}
#endif
