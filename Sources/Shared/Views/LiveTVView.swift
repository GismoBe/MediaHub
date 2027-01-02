#if os(tvOS)
import SwiftUI
import AetherEngine

struct LiveChannel: Identifiable, Hashable {
    let id: String, name: String, group: String
    let logo: URL?, url: URL
    var streamID: String? = nil
    var archiveDays = 0
}
struct LiveProgram: Identifiable {
    var id: Date { start }
    let title: String, info: String
    let start: Date
    var end: Date
    var serverStart = ""
    var progress: Double { min(max(Date().timeIntervalSince(start) / max(end.timeIntervalSince(start), 1), 0), 1) }
    var time: String { "\(start.formatted(date: .omitted, time: .shortened)) – \(end.formatted(date: .omitted, time: .shortened))" }
}

@MainActor final class LiveTVModel: ObservableObject {
    static let shared = LiveTVModel()
    @Published var stamp = Date()        // verandert wanneer de gids opnieuw moet laden
    var lastLoad = Date.distantPast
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
        message = "Zenders laden…"; api = nil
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
                                       logo: URL(string: text(x["stream_icon"])), url: url, streamID: id,
                                       archiveDays: text(x["tv_archive"]) == "1" ? max(Int(text(x["tv_archive_duration"])) ?? 1, 1) : 0)
                }
            } else {
                guard let url = URL(string: base) else { throw URLError(.badURL) }
                channels = parse(String(decoding: try await data(url), as: UTF8.self))
            }
            var seen = Set<String>()
            groups = channels.map(\.group).filter { seen.insert($0).inserted }
            message = channels.isEmpty ? "Geen zenders gevonden. Controleer je gegevens." : ""
            lastLoad = Date(); refreshGuide()
        } catch {
            message = "Laden mislukt. Controleer adres en inloggegevens."
        }
    }

    func refreshGuide() { epg = [:]; stamp = Date() }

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

    /// Uitzendingen die al voorbij zijn en teruggekeken kunnen worden, nieuwste eerst.
    func archive(_ ch: LiveChannel) async -> [LiveProgram] {
        guard api != nil, let id = ch.streamID,
              let json = try? await call("get_simple_data_table", [.init(name: "stream_id", value: id)]) as? [String: Any],
              let list = json["epg_listings"] as? [[String: Any]] else { return [] }
        let oldest = Date().addingTimeInterval(-Double(ch.archiveDays) * 86400)
        func decode(_ v: Any?) -> String { Data(base64Encoded: text(v)).map { String(decoding: $0, as: UTF8.self) } ?? text(v) }
        let past: [LiveProgram] = list.compactMap { x in
            guard let s = Double(text(x["start_timestamp"])), let e = Double(text(x["stop_timestamp"])), e > s else { return nil }
            let start = Date(timeIntervalSince1970: s), end = Date(timeIntervalSince1970: e)
            guard start > oldest, end < Date() else { return nil }
            return LiveProgram(title: decode(x["title"]), info: "", start: start, end: end, serverStart: text(x["start"]))
        }
        var merged: [LiveProgram] = []
        for p in past.sorted(by: { $0.start < $1.start }) {
            if let last = merged.last, last.title == p.title, abs(p.start.timeIntervalSince(last.end)) <= 60,
               p.end.timeIntervalSince(last.start) <= 4 * 3600 {
                merged[merged.count - 1].end = p.end
            } else {
                merged.append(p)
            }
        }
        return merged.reversed()
    }

    /// Xtream verwacht de begintijd in de tijdzone van de server: "jjjj-mm-dd:uu-mm".
    func archiveURL(_ ch: LiveChannel, _ p: LiveProgram) -> URL? {
        let t = p.serverStart
        guard t.count >= 16, let id = ch.streamID else { return nil }
        let stamp = "\(t.prefix(10)):\(t.dropFirst(11).prefix(2))-\(t.dropFirst(14).prefix(2))"
        let minutes = Int((p.end.timeIntervalSince(p.start) / 60).rounded(.up))
        // live/<gebruiker>/<wachtwoord>/<id>.m3u8 -> timeshift/<gebruiker>/<wachtwoord>/<duur>/<start>/<id>.ts
        var base = ch.url
        for _ in 0..<4 { base.deleteLastPathComponent() }
        let login = ch.url.pathComponents.suffix(3).prefix(2).joined(separator: "/")
        return base.appendingPathComponent("timeshift/\(login)/\(minutes)/\(stamp)/\(id).ts")
    }

    func loadEPG(_ ch: LiveChannel) async {
        guard api != nil, let id = ch.streamID, epg[ch.id] == nil,
              let json = try? await call("get_short_epg", [.init(name: "stream_id", value: id), .init(name: "limit", value: "6")]) as? [String: Any],
              let list = json["epg_listings"] as? [[String: Any]] else { return }
        func decode(_ v: Any?) -> String { Data(base64Encoded: text(v)).map { String(decoding: $0, as: UTF8.self) } ?? text(v) }
        let raw: [LiveProgram] = list.compactMap { x in
            guard let s = Double(text(x["start_timestamp"])), let e = Double(text(x["stop_timestamp"])), e > s else { return nil }
            return LiveProgram(title: decode(x["title"]), info: decode(x["description"]),
                               start: Date(timeIntervalSince1970: s), end: Date(timeIntervalSince1970: e))
        }
        // Dubbele en overlappende uitzendingen opschonen
        var clean: [LiveProgram] = []
        for p in raw.sorted(by: { $0.start < $1.start }) {
            if let last = clean.last {
                if p.start.timeIntervalSince(last.start) < 60 { clean.removeLast() }
                else if last.end > p.start { clean[clean.count - 1].end = p.start }
            }
            clean.append(p)
        }
        epg[ch.id] = clean
    }
}

private struct ArchiveView: View {
    let model: LiveTVModel
    let channel: LiveChannel
    @State private var programs: [LiveProgram]?
    @State private var playing: ArchiveItem?

    private var days: [Date] {
        Set((programs ?? []).map { Calendar.current.startOfDay(for: $0.start) }).sorted(by: >)
    }
    private func dayName(_ d: Date) -> String {
        if Calendar.current.isDateInToday(d) { return "Vandaag" }
        if Calendar.current.isDateInYesterday(d) { return "Gisteren" }
        return d.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier: "nl_NL"))).capitalized
    }

    /// Eerst HLS proberen (speelt in de eigen speler), anders de gewone .ts-link.
    private func play(_ p: LiveProgram) async {
        guard let ts = model.archiveURL(channel, p) else { return }
        let hls = ts.deletingPathExtension().appendingPathExtension("m3u8")
        var url = ts
        if let (bytes, _) = try? await URLSession.shared.bytes(from: hls) {
            var first = ""
            do { for try await line in bytes.lines { first = line; break } } catch {}
            bytes.task.cancel()
            if first.hasPrefix("#EXTM3U") { url = hls }
        }
        playing = ArchiveItem(url: url, title: p.title)
    }

    var body: some View {
        VStack(spacing: 20) {
            Text("Terugkijken: \(channel.name)").font(.title3).bold()
            if let programs {
                if programs.isEmpty { Text("Niets beschikbaar om terug te kijken.") }
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(days, id: \.self) { day in
                            Text(dayName(day)).font(.headline).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 20)
                            ForEach(programs.filter { Calendar.current.isDate($0.start, inSameDayAs: day) }) { p in
                                Button { Task { await play(p) } } label: {
                                    HStack(spacing: 30) {
                                        Text(p.time).monospacedDigit().frame(width: 260, alignment: .leading)
                                        Text(p.title).lineLimit(1)
                                        Spacer()
                                        Text("\(Int(p.end.timeIntervalSince(p.start) / 60)) min").foregroundStyle(.secondary)
                                    }
                                    .font(.caption)
                                }
                                .buttonStyle(LiveRowStyle())
                            }
                        }
                    }.padding(20)
                }
            } else {
                ProgressView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(MHBackground())
        .task { programs = await model.archive(channel) }
        .fullScreenCover(item: $playing) { AetherEnginePlayerView(url: $0.url, title: $0.title) }
    }
}

private struct ArchiveItem: Identifiable {
    let url: URL, title: String
    var id: URL { url }
}

private struct LivePlayer: View {
    let list: [LiveChannel]
    @State var index: Int
    let first: LiveChannel

    var body: some View {
        let ch = list.indices.contains(index) ? list[index] : first
        return AetherEnginePlayerView(url: ch.url, title: ch.name, onZap: { step in
            if !list.isEmpty { index = (index + step + list.count) % list.count }
        })
        .id(ch.id)
        .task(id: ch.id) { remember(ch) }
    }

    private func remember(_ ch: LiveChannel) {
        let k = ch.streamID ?? ch.url.absoluteString
        var list = (UserDefaults.standard.string(forKey: "live_recent") ?? "").components(separatedBy: "\n").filter { !$0.isEmpty && $0 != k }
        list.insert(k, at: 0)
        UserDefaults.standard.set(list.prefix(15).joined(separator: "\n"), forKey: "live_recent")
    }
}

/// Klein live beeld. Start pas na een korte stilstand, zodat snel scrollen niets opent.
private struct MiniPlayer: View {
    let url: URL
    @State private var engine: AetherEngine?
    @State private var failed = false

    var body: some View {
        ZStack {
            Color.black
            if let engine { AetherPlayerSurface(engine: engine) }
            else if failed { Text("Geen voorbeeld").font(.caption).foregroundStyle(.secondary) }
            else { ProgressView() }
        }
        .task { await start() }
        .onDisappear { engine?.stop(); engine = nil }
    }

    /// Twee pogingen: sommige providers geven de vorige verbinding pas na even vrij.
    private func start() async {
        do { try await Task.sleep(for: .milliseconds(600)) } catch { return }
        for attempt in 1...2 {
            do {
                let e = try AetherEngine()
                engine = e
                try await e.load(url: url, startPosition: nil, options: LoadOptions())
                if Task.isCancelled { e.stop() } else { e.play() }
                return
            } catch {
                engine?.stop(); engine = nil
                if Task.isCancelled { return }
                if attempt == 1 {
                    do { try await Task.sleep(for: .seconds(2)) } catch { return }
                }
            }
        }
        failed = true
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

private struct LiveChannelsView: View {
    @ObservedObject private var model = LiveTVModel.shared
    @AppStorage("live_refresh") private var refreshHours = 6
    @AppStorage("live_mode") private var mode = "xtream"
    @AppStorage("live_address") private var address = ""
    @AppStorage("live_user") private var user = ""
    @AppStorage("live_pass") private var pass = ""
    @AppStorage("appTheme") private var themeRaw = AppTheme.mediaHub.rawValue
    @State private var group = ""
    @State private var guide = false
    @State private var setup = false
    @State private var query = ""
    @AppStorage("live_favorites") private var favorites = ""
    @State private var playing: LiveChannel?
    @FocusState private var focused: String?
    @State private var lookback: LiveChannel?

    private var accent: Color { (AppTheme(rawValue: themeRaw) ?? .mediaHub).accent }
    @AppStorage("live_hidden") private var hidden = ""
    @AppStorage("live_recent") private var recent = ""
    @State private var editGroups = false
    private let recentGroup = "Laatst bekeken"
    private var hiddenSet: Set<String> { Set(hidden.components(separatedBy: "\n")) }
    private var visibleGroups: [String] { model.groups.filter { !hiddenSet.contains($0) } }
    private func toggleHidden(_ g: String) {
        var h = hiddenSet
        if h.remove(g) == nil { h.insert(g) }
        hidden = h.joined(separator: "\n")
    }
    private let favoritesGroup = "★ Favorieten"
    private var favoriteSet: Set<String> { Set(favorites.components(separatedBy: "\n")) }
    private func key(_ ch: LiveChannel) -> String { ch.streamID ?? ch.url.absoluteString }
    private var shown: [LiveChannel] {
        if !query.isEmpty { let h = hiddenSet; return model.channels.filter { !h.contains($0.group) && $0.name.localizedCaseInsensitiveContains(query) } }
        if group == recentGroup {
            return recent.components(separatedBy: "\n").compactMap { k in model.channels.first { key($0) == k } }
        }
        if group == favoritesGroup { let f = favoriteSet; return model.channels.filter { f.contains(key($0)) } }
        return model.channels.filter { $0.group == group }
    }
    private func toggleFavorite(_ ch: LiveChannel) {
        var f = favoriteSet
        if f.remove(key(ch)) == nil { f.insert(key(ch)) }
        favorites = f.joined(separator: "\n")
    }

    var body: some View {
        Group {
            if setup { form } else { browser }
        }
        .onAppear { if address.isEmpty || (mode == "xtream" && (user.isEmpty || pass.isEmpty)) { setup = true } }
        .task {
            if group.isEmpty { group = visibleGroups.first ?? "" }
            while !Task.isCancelled {
                if !setup && !address.isEmpty && playing == nil && lookback == nil {
                    let age = Date().timeIntervalSince(model.lastLoad)
                    if model.channels.isEmpty || (refreshHours > 0 && age > Double(refreshHours) * 3600) {
                        await reload()
                    } else if Date().timeIntervalSince(model.stamp) > 1800 {
                        model.refreshGuide()
                    }
                }
                try? await Task.sleep(for: .seconds(60))
            }
        }
        .fullScreenCover(isPresented: $editGroups, onDismiss: {
            if hiddenSet.contains(group) { group = visibleGroups.first ?? favoritesGroup }
        }) {
            ScrollView {
                LazyVStack(spacing: 10) {
                    Text("Categorieën tonen of verbergen").font(.title3).bold()
                    ForEach(model.groups, id: \.self) { g in
                        Button { toggleHidden(g) } label: {
                            Label(g, systemImage: hiddenSet.contains(g) ? "circle" : "checkmark.circle.fill").frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .buttonStyle(LiveRowStyle())
                    }
                }.frame(width: 900).padding(40)
            }
            .frame(maxWidth: .infinity).background(MHBackground())
        }
        .fullScreenCover(item: $lookback) { ArchiveView(model: model, channel: $0) }
        .fullScreenCover(item: $playing) { LivePlayer(list: shown, index: shown.firstIndex(of: $0) ?? 0, first: $0) }
    }

    private func reload() async {
        await model.load(mode: mode, address: address, user: user, pass: pass)
        if !([recentGroup, favoritesGroup] + visibleGroups).contains(group) { group = visibleGroups.first ?? favoritesGroup }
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
            Button("Opslaan en laden") { setup = false; model.channels = []; model.groups = []; Task { await reload() } }.disabled(address.isEmpty || (mode == "xtream" && (user.isEmpty || pass.isEmpty)))
        }
        .frame(width: 900)
    }

    private var refreshName: String {
        switch refreshHours { case 0: return "bij app-start"; case 24: return "elke dag"; default: return "elke \(refreshHours) uur" }
    }

    private var browser: some View {
        HStack(alignment: .top, spacing: 40) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 8) {
                    Button { guide.toggle() } label: { Label(guide ? "Zenderlijst" : "Tv-gids", systemImage: "calendar").frame(maxWidth: .infinity, alignment: .leading) }
                        .buttonStyle(LiveRowStyle())
                    Button { editGroups = true } label: { Label("Categorieën", systemImage: "eye.slash").frame(maxWidth: .infinity, alignment: .leading) }
                        .buttonStyle(LiveRowStyle())
                    Button { Task { await reload() } } label: { Label("Nu vernieuwen", systemImage: "arrow.clockwise").frame(maxWidth: .infinity, alignment: .leading) }
                        .buttonStyle(LiveRowStyle())
                    Button {
                        let options = [0, 6, 12, 24]
                        refreshHours = options[((options.firstIndex(of: refreshHours) ?? 0) + 1) % options.count]
                    } label: { Label("Auto: \(refreshName)", systemImage: "timer").frame(maxWidth: .infinity, alignment: .leading) }
                        .buttonStyle(LiveRowStyle())
                    Button { setup = true } label: { Label("Bron wijzigen", systemImage: "gearshape").frame(maxWidth: .infinity, alignment: .leading) }
                        .buttonStyle(LiveRowStyle())
                    Divider()
                    ForEach([recentGroup, favoritesGroup] + visibleGroups, id: \.self) { g in
                        Button { group = g; query = "" } label: { Label(g, systemImage: g == favoritesGroup ? "star" : g == recentGroup ? "clock" : "folder").lineLimit(1).frame(maxWidth: .infinity, alignment: .leading) }
                            .buttonStyle(LiveRowStyle(selected: g == group))
                    }
                }.padding(12)
            }
            .frame(width: 340).focusSection()

            VStack(alignment: .leading, spacing: 16) {
                if !model.message.isEmpty { Text(model.message).foregroundStyle(.secondary) }
                TextField("Zender zoeken", text: $query)
                if group == favoritesGroup && query.isEmpty && shown.isEmpty {
                    Text("Houd een zender ingedrukt om hem als favoriet te bewaren.").foregroundStyle(.secondary)
                }
                preview
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(shown) { ch in
                            Button { playing = ch } label: { row(ch) }
                                .buttonStyle(LiveRowStyle())
                                .focused($focused, equals: ch.id)
                                .contextMenu {
                                    if ch.archiveDays > 0 { Button("Terugkijken") { lookback = ch } }
                                    Button(favoriteSet.contains(key(ch)) ? "Verwijder uit favorieten" : "Voeg toe aan favorieten") { toggleFavorite(ch) }
                                }
                                .task(id: model.stamp) { await model.loadEPG(ch) }
                        }
                    }
                    .padding(12)
                    .padding(.top, 28)
                }
                // Zachte vervaging in plaats van een harde snede onder het voorbeeld.
                .mask {
                    VStack(spacing: 0) {
                        LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                            .frame(height: 40)
                        Color.black
                    }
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
        return HStack(alignment: .top, spacing: 30) {
          Group {
              if let ch, playing == nil, lookback == nil, !editGroups { MiniPlayer(url: ch.url).id(ch.id) } else { Color.black }
          }
          .frame(width: 400, height: 225).clipShape(RoundedRectangle(cornerRadius: 14))
          VStack(alignment: .leading, spacing: 8) {
            Text(ch?.name ?? "").font(.caption).foregroundStyle(accent)
            Text(p?.title ?? "Geen informatie").font(.title3).bold().lineLimit(1)
            Text(p?.time ?? " ").font(.caption)
            Text(p?.info ?? " ").font(.caption).foregroundStyle(.secondary).lineLimit(3)
          }
        }
        .frame(maxWidth: .infinity, minHeight: 230, alignment: .topLeading)
    }

    private func row(_ ch: LiveChannel) -> some View {
        HStack(spacing: 20) {
            AsyncImage(url: ch.logo) { $0.resizable().scaledToFit() } placeholder: { Image(systemName: "tv") }
                .frame(width: 100, height: 56)
            Image(systemName: "clock.arrow.circlepath").foregroundStyle(accent).opacity(ch.archiveDays > 0 ? 1 : 0)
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
// MARK: Tabs Live TV / Series / Films

struct LiveTVView: View {
    @State private var tab = 0
    @AppStorage("iptv_player") private var iptvPlayer = ""
    @StateObject private var cinemeta = CinemetaService()

    var body: some View {
        VStack(spacing: 16) {
            Picker("", selection: $tab) {
                Text("Live TV").tag(0); Text("Series").tag(1); Text("Films").tag(2)
            }
            .pickerStyle(.segmented).frame(width: 700).focusSection()
            if tab != 0 {
                Button("Speler: \(VideoPlayerType(rawValue: iptvPlayer)?.rawValue ?? "Standaard")") {
                    // Elke klik kiest de volgende speler.
                    let options = [""] + VideoPlayerType.allCases.map(\.rawValue)
                    let next = (options.firstIndex(of: iptvPlayer) ?? 0) + 1
                    iptvPlayer = options[next % options.count]
                }
                .font(.caption).focusSection()
            }
            switch tab {
            case 1: IPTVLibraryView(series: true, cinemeta: cinemeta).id(1)
            case 2: IPTVLibraryView(series: false, cinemeta: cinemeta).id(2)
            default: LiveChannelsView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

struct IPTVEntry: Identifiable, Codable, Hashable {
    let id: String, name: String, poster: String?
    var rating: Double? = nil
    var added: Double? = nil
}

/// Verder kijken en favorieten van IPTV, los van Home.
enum IPTVStore {
    static var opened: IPTVEntry?

    static func list(_ kind: String, series: Bool) -> [IPTVEntry] {
        guard let data = UserDefaults.standard.data(forKey: "iptv_\(kind)_\(series)") else { return [] }
        return (try? JSONDecoder().decode([IPTVEntry].self, from: data)) ?? []
    }

    static func save(_ list: [IPTVEntry], _ kind: String, series: Bool) {
        UserDefaults.standard.set(try? JSONEncoder().encode(list), forKey: "iptv_\(kind)_\(series)")
    }

    static func markPlayed(series: Bool) {
        guard let e = opened else { return }
        save(Array(([e] + list("recent", series: series).filter { $0.id != e.id }).prefix(30)), "recent", series: series)
    }

    static func toggle(_ e: IPTVEntry, _ kind: String, series: Bool) {
        var l = list(kind, series: series)
        if l.contains(where: { $0.id == e.id }) { l.removeAll { $0.id == e.id } } else { l.insert(e, at: 0) }
        save(l, kind, series: series)
    }
}

/// Xtream-aanroep met de inloggegevens van Live TV.
private func iptvList(_ action: String, category: String? = nil) async -> [[String: Any]] {
    let d = UserDefaults.standard
    var base = (d.string(forKey: "live_address") ?? "").trimmingCharacters(in: .whitespaces)
    if !base.contains("://") { base = "http://" + base }
    while base.hasSuffix("/") { base.removeLast() }
    guard var c = URLComponents(string: base + "/player_api.php") else { return [] }
    c.queryItems = [.init(name: "username", value: d.string(forKey: "live_user")),
                    .init(name: "password", value: d.string(forKey: "live_pass")),
                    .init(name: "action", value: action)]
    if let category { c.queryItems?.append(.init(name: "category_id", value: category)) }
    let account = Data("\(base)|\(d.string(forKey: "live_user") ?? "")".utf8).base64EncodedString()
        .filter { $0.isLetter || $0.isNumber }.suffix(40)
    let file = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("iptv_\(account)_\(action)_\((category ?? "all").filter { $0.isLetter || $0.isNumber }).json")
    func parse(_ data: Data) -> [[String: Any]] {
        (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]] ?? []
    }
    let saved = try? Data(contentsOf: file)
    let date = (try? FileManager.default.attributesOfItem(atPath: file.path))?[.modificationDate] as? Date
    if let saved, let date, Date().timeIntervalSince(date) < 6 * 3600 { return parse(saved) }
    guard let url = c.url, let (data, _) = try? await URLSession.shared.data(from: url), !parse(data).isEmpty else {
        return saved.map(parse) ?? []
    }
    try? data.write(to: file)
    return parse(data)
}

private func iptvText(_ v: Any?) -> String { v.map { "\($0)" } ?? "" }

/// Afleveringen van één serie, per seizoen.
private func iptvList2(_ seriesID: String) async -> [String: Any] {
    let d = UserDefaults.standard
    var base = (d.string(forKey: "live_address") ?? "").trimmingCharacters(in: .whitespaces)
    if !base.contains("://") { base = "http://" + base }
    while base.hasSuffix("/") { base.removeLast() }
    guard var c = URLComponents(string: base + "/player_api.php") else { return [:] }
    c.queryItems = [.init(name: "username", value: d.string(forKey: "live_user")),
                    .init(name: "password", value: d.string(forKey: "live_pass")),
                    .init(name: "action", value: "get_series_info"),
                    .init(name: "series_id", value: seriesID)]
    guard let url = c.url, let (data, _) = try? await URLSession.shared.data(from: url),
          let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return [:] }
    return json["episodes"] as? [String: Any] ?? [:]
}

private struct IPTVInfo {
    var title = "", year = "", overview = "", backdrop = "", score = ""
}

private func iptvKey(_ s: String) -> String {
    s.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).filter { $0.isLetter || $0.isNumber }
}

/// Nederlandse info en achtergrond van TMDB, alleen bij een exacte titel.
@MainActor private func iptvInfo(_ e: IPTVEntry, series: Bool) async -> IPTVInfo {
    let title = iptvTitle(e.name)
    var info = IPTVInfo(title: title)
    let q = title.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""
    let url = "https://api.themoviedb.org/3/search/\(series ? "tv" : "movie")?query=\(q)&language=\(TMDBService.language)&api_key=\(TMDBService.apiKey)"
    let json = await MediaServerService.json(url) as? [String: Any]
    let list = json?["results"] as? [[String: Any]] ?? []
    let year = e.name.range(of: "(19|20)\\d\\d(?=\\)?\\s*$)", options: .regularExpression).map { String(e.name[$0]) }
    let exact = list.filter { r in
        ["name", "title", "original_name", "original_title"].contains { iptvKey(r[$0] as? String ?? "") == iptvKey(title) }
    }
    let date: ([String: Any]) -> String = { ($0[series ? "first_air_date" : "release_date"] as? String) ?? "" }
    guard let hit = exact.first(where: { year != nil && date($0).hasPrefix(year ?? "") }) ?? exact.first else { return info }
    info.title = hit[series ? "name" : "title"] as? String ?? title
    info.year = String(date(hit).prefix(4))
    info.overview = hit["overview"] as? String ?? ""
    if let path = hit["backdrop_path"] as? String { info.backdrop = "https://image.tmdb.org/t/p/original" + path }
    if let v = hit["vote_average"] as? Double, v > 0 { info.score = String(format: "TMDB %.1f", v) }
    return info
}

private struct IPTVLibraryView: View {
    let series: Bool
    @ObservedObject var cinemeta: CinemetaService
    @State private var categories: [(id: String, name: String)] = []
    @State private var selected = ""
    @State private var items: [IPTVEntry] = []
    @State private var loading = true
    @State private var query = ""
    @State private var sort = "added"
    @State private var featured: IPTVEntry?
    @State private var info = IPTVInfo()

    private var special: [(id: String, name: String)] {
        [("_recent", "▶ Verder kijken"), ("_fav", "♥ Favorieten"), ("_new", "✦ Recent toegevoegd"),
         ("_trend", "🔥 Trending"), ("_all", series ? "▦ Alle series" : "▦ Alle films")]
    }

    var body: some View {
        HStack(alignment: .top, spacing: 30) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 8) {
                    ForEach(special + categories, id: \.id) { c in
                        Button { query = ""; selected = c.id } label: {
                            Text(c.name).font(.caption).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .buttonStyle(LiveRowStyle(selected: selected == c.id))
                    }
                }.padding(12)
            }
            .frame(width: 340).focusSection()

            VStack(alignment: .leading, spacing: 8) {
                TextField(series ? "Serie zoeken" : "Film zoeken", text: $query)
                VStack(alignment: .leading, spacing: 8) {
                    Text(info.title).font(.title.weight(.heavy)).lineLimit(2)
                    Text([info.year, info.score].filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.caption.bold())
                    Text(info.overview).font(.caption).lineLimit(3)
                }
                .frame(maxWidth: 900, maxHeight: .infinity, alignment: .bottomLeading)
                .shadow(color: .black, radius: 6)

                HStack {
                    Text((special + categories).first { $0.id == selected }?.name ?? "").font(.headline)
                    Spacer()
                    Menu {
                        Picker("Sorteren", selection: $sort) {
                            Text("Datum toegevoegd").tag("added")
                            Text("Naam").tag("name")
                            Text("Score").tag("rating")
                        }
                    } label: { Label("Sorteren", systemImage: "line.3.horizontal.decrease") }
                }
                .focusSection()

                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: 30) {
                        if loading { ProgressView() }
                        else if items.isEmpty { Text("Niets gevonden.").foregroundStyle(.secondary) }
                        ForEach(items) { e in
                            IPTVPoster(entry: e, series: series, cinemeta: cinemeta) { featured = e }
                                .contextMenu {
                                    Button(IPTVStore.list("fav", series: series).contains { $0.id == e.id }
                                           ? "Verwijder uit favorieten" : "Voeg toe aan favorieten") {
                                        IPTVStore.toggle(e, "fav", series: series)
                                        if selected == "_fav" { items = IPTVStore.list("fav", series: series) }
                                    }
                                    if selected == "_recent" {
                                        Button("Verwijder uit Verder kijken") {
                                            IPTVStore.toggle(e, "recent", series: series)
                                            items = IPTVStore.list("recent", series: series)
                                        }
                                    }
                                }
                        }
                    }
                    .padding(.horizontal, 20).padding(.top, 20).padding(.bottom, 40)
                }
                .frame(height: 370)
                .id("\(selected)|\(sort)|\(query)")
                .focusSection()
            }
            .focusSection()
        }
        .padding(.horizontal, 40)
        .background {
            ZStack {
                AsyncImage(url: URL(string: info.backdrop)) { $0.resizable().scaledToFill() }
                    placeholder: { Color.clear }
                LinearGradient(colors: [.black.opacity(0.85), .black.opacity(0.2), .black.opacity(0.7)],
                               startPoint: .leading, endPoint: .trailing)
                    .opacity(info.backdrop.isEmpty ? 0 : 1)
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
        }
        .task(id: featured) {
            guard let e = featured else { info = IPTVInfo(); return }
            do { try await Task.sleep(for: .milliseconds(400)) } catch { return }
            let found = await iptvInfo(e, series: series)
            if !Task.isCancelled { info = found }
        }
        .task {
            let raw = await iptvList(series ? "get_series_categories" : "get_vod_categories")
            categories = raw.map { (iptvText($0["category_id"]), iptvText($0["category_name"])) }
            if selected.isEmpty {
                selected = IPTVStore.list("recent", series: series).isEmpty ? "_new" : "_recent"
            }
        }
        .task(id: "\(selected)|\(query)|\(sort)") { await reload() }
        .onAppear {
            if selected == "_recent" && query.isEmpty { items = IPTVStore.list("recent", series: series) }
        }
    }

    private func reload() async {
        let search = query.trimmingCharacters(in: .whitespaces)
        let searching = search.count >= 2
        if selected.isEmpty && !searching { return }
        if searching { do { try await Task.sleep(for: .milliseconds(500)) } catch { return } }
        loading = true; items = []
        var result: [IPTVEntry] = []
        if !searching && (selected == "_recent" || selected == "_fav") {
            result = IPTVStore.list(String(selected.dropFirst()), series: series)
        } else {
            let all = searching || selected.hasPrefix("_")
            let raw = await iptvList(series ? "get_series" : "get_vod_streams", category: all ? nil : selected)
            var seen = Set<String>()
            for x in raw {
                let id = iptvText(x[series ? "series_id" : "stream_id"]), name = iptvText(x["name"])
                if searching && !name.localizedStandardContains(search) { continue }
                guard !id.isEmpty, seen.insert(id).inserted else { continue }
                result.append(IPTVEntry(id: id, name: name, poster: x[series ? "cover" : "stream_icon"] as? String,
                                        rating: Double(iptvText(x["rating"])),
                                        added: Double(iptvText(x[series ? "last_modified" : "added"]))))
            }
        }
        if !searching && selected == "_new" {
            result = Array(result.sorted { ($0.added ?? 0) > ($1.added ?? 0) }.prefix(100))
        }
        if !searching && selected == "_trend" { result = await trending(result) }
        if Task.isCancelled { return }
        let stored = !searching && ["_recent", "_fav", "_trend"].contains(selected)
        if sort == "name" {
            result = result.map { (iptvTitle($0.name), $0) }
                .sorted { $0.0.localizedStandardCompare($1.0) == .orderedAscending }.map { $0.1 }
        } else if sort == "rating" {
            result.sort { ($0.rating ?? 0) > ($1.rating ?? 0) }
        } else if !stored {
            result.sort { ($0.added ?? 0) > ($1.added ?? 0) }
        }
        items = result
        featured = result.first
        loading = false
    }

    /// De trending titels van deze week die ook bij je provider staan.
    private func trending(_ all: [IPTVEntry]) async -> [IPTVEntry] {
        var wanted: [String] = []
        for page in 1...3 {
            let url = "https://api.themoviedb.org/3/trending/\(series ? "tv" : "movie")/week?language=en-US&page=\(page)&api_key=\(TMDBService.apiKey)"
            let json = await MediaServerService.json(url) as? [String: Any]
            for r in json?["results"] as? [[String: Any]] ?? [] {
                wanted.append(iptvKey(r[series ? "name" : "title"] as? String ?? ""))
            }
        }
        var byTitle: [String: IPTVEntry] = [:]
        for e in all {
            let key = iptvKey(iptvTitle(e.name))
            if byTitle[key] == nil { byTitle[key] = e }
        }
        return wanted.compactMap { byTitle[$0] }
    }
}

/// "MULTI ┃ Titel (2026) [4K]" wordt "Titel".
private func iptvTitle(_ name: String) -> String {
    var t = name
    for pattern in ["^\\s*[A-Z0-9+]{2,8}\\s*(\\p{So}|[|¦｜ǀ❘:]| - )\\s*", "\\([^)]*\\)|\\[[^\\]]*\\]",
                    "\\b(4K|UHD|FHD|HD|2160p|1080p|720p)\\b", "( -)?\\s+(19|20)\\d\\d\\s*$"] {
        t = t.replacingOccurrences(of: pattern, with: "", options: .regularExpression)
    }
    return t.trimmingCharacters(in: .whitespaces)
}

@MainActor private var posterCache: [String: String] = [:]

private struct IPTVPoster: View {
    let entry: IPTVEntry
    let series: Bool
    @ObservedObject var cinemeta: CinemetaService
    let onFocus: () -> Void
    @FocusState private var focused: Bool
    @State private var poster: String?

    var body: some View {
        NavigationLink {
            IPTVDetail(entry: entry, series: series, cinemeta: cinemeta)
        } label: {
            PosterCard(item: MediaItem(id: "iptv" + entry.id, name: iptvTitle(entry.name), type: series ? "series" : "movie",
                                       poster: poster ?? entry.poster, background: nil, description: nil, releaseInfo: nil,
                                       imdbRating: nil, genres: nil, runtime: nil, cast: nil, videos: nil, trailers: nil),
                       isFocused: focused, size: CGSize(width: 200, height: 297))
                .overlay(alignment: .topTrailing) {
                    if let r = entry.rating, r > 0 {
                        Text(String(format: "★ %.1f", r)).font(.caption2.bold()).foregroundStyle(.white)
                            .padding(6).background(.black.opacity(0.75), in: RoundedRectangle(cornerRadius: 8)).padding(8)
                    }
                }
        }
        .buttonStyle(MHFlatButtonStyle())
        .mhDisableNativeFocusEffect()
        .focused($focused)
        .onChange(of: focused) { _, now in if now { onFocus() } }
        .overlay(alignment: .bottom) {
            Text(iptvTitle(entry.name)).font(.caption2).lineLimit(1)
                .frame(width: 200).offset(y: 30)
        }
        .task {
            // Dezelfde posters als in de rest van de app, alleen bij een exacte titel.
            let title = iptvTitle(entry.name)
            let key = "\(series)|\(title)"
            if let known = posterCache[key] { poster = known.isEmpty ? nil : known; return }
            let found = await cinemeta.search(query: title)
            poster = found.first {
                $0.type == (series ? "series" : "movie") && $0.name.caseInsensitiveCompare(title) == .orderedSame
            }?.poster
            if !Task.isCancelled && !found.isEmpty { posterCache[key] = poster ?? "" }
        }
    }
}

/// Zoekt de IPTV-titel op en opent daarna de gewone detailpagina.
private struct IPTVDetail: View {
    let entry: IPTVEntry
    let series: Bool
    @ObservedObject var cinemeta: CinemetaService
    private var name: String { entry.name }
    @State private var match: MediaItem?
    @State private var missing = false

    var body: some View {
        if let match {
            MediaDetailView(item: match, cinemeta: cinemeta, iptvID: entry.id)
        } else {
            VStack(spacing: 20) {
                if missing { Text("Geen informatie gevonden voor \(name)") } else { ProgressView() }
                Button("Opnieuw zoeken") { Task { await find() } }.opacity(missing ? 1 : 0)
            }
            .task { await find() }
        }
    }

    private func find() async {
        missing = false
        IPTVStore.opened = entry
        let title = iptvTitle(name)
        let year = name.range(of: "(19|20)\\d\\d(?=\\)?\\s*$)", options: .regularExpression).map { String(name[$0]) }
        let found = await cinemeta.search(query: title).filter { $0.type == (series ? "series" : "movie") }
        let plain: (String) -> String = { $0.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).filter { $0.isLetter || $0.isNumber } }
        let exact = found.filter { plain($0.name) == plain(title) }
        match = exact.first { year != nil && ($0.releaseInfo ?? "").hasPrefix(year ?? "") } ?? exact.first
        // Geen exacte match: liever de gegevens van de provider dan die van een andere titel.
        if match == nil {
            var episodes: [CinemetaEpisode] = []
            if series {
                let info = await iptvList2(entry.id)
                for (key, value) in info {
                    for x in value as? [[String: Any]] ?? [] {
                        guard let s = Int(key), let e = Int(iptvText(x["episode_num"])) else { continue }
                        let extra = x["info"] as? [String: Any]
                        // "MULTI ┃ Serie (2026) - S01E01 - Naam" wordt "Naam".
                        let label = iptvText(x["title"]).replacingOccurrences(
                            of: "^.*S\\d+\\s*E\\d+\\s*(- )?", with: "", options: .regularExpression)
                        episodes.append(CinemetaEpisode(id: iptvText(x["id"]), title: label, name: nil,
                                                        season: s, episode: e, released: extra?["releasedate"] as? String,
                                                        overview: extra?["plot"] as? String,
                                                        thumbnail: extra?["movie_image"] as? String))
                    }
                }
                episodes.sort { ($0.season ?? 0, $0.episode ?? 0) < ($1.season ?? 0, $1.episode ?? 0) }
                if episodes.isEmpty { missing = true; return }
            }
            match = MediaItem(id: "iptv" + entry.id, name: title, type: series ? "series" : "movie", poster: entry.poster,
                              background: nil, description: nil, releaseInfo: year, imdbRating: nil,
                              genres: nil, runtime: nil, cast: nil, videos: series ? episodes : nil, trailers: nil)
        }
        missing = match == nil
    }
}

#endif
