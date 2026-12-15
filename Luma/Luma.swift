import SwiftUI

extension Color {
    static let peach = Color.white
    static let night = Color(white: 0.035)
}
struct Resume: Codable, Identifiable {
    let show: Show
    let episode: Episode
    let seconds, duration: Double
    var id: String { episode.id }
}

@MainActor final class Library: ObservableObject {
    @Published var addons = (try? JSONDecoder().decode([Addon].self, from: Vault.read("addons") ?? Data())) ?? []
    @Published var saved: [Show] = load("saved") { didSet { store(saved, "saved") } }
    @Published var recent: [Resume] = load("recent") { didSet { store(recent, "recent") } }
    @Published var watched: [String] = load("watched") { didSet { store(watched, "watched") } }
    @Published var notice: String?
    @Published var linked = Vault.read("token") != nil
    static func load<T: Decodable>(_ key: String) -> [T] {
        (try? JSONDecoder().decode([T].self, from: UserDefaults.standard.data(forKey: key) ?? Data())) ?? []
    }
    func store<T: Encodable>(_ items: [T], _ key: String) {
        UserDefaults.standard.set(try? JSONEncoder().encode(items), forKey: key)
    }
    func update(_ list: [Addon]) throws {
        try Vault.save("addons", JSONEncoder().encode(list))
        addons = list
    }
    func complete(_ show: Show, _ episode: Episode) {
        recent.removeAll { $0.id == episode.id }
        guard !watched.contains(episode.id) else { return }
        watched.append(episode.id)
        guard let token = Vault.read("token"), let client = UserDefaults.standard.string(forKey: "client") else { return }
        Task {
            do { try await Simkl.watched(show, episode: episode, client: client, token: token) }
            catch { notice = "Spremljeno lokalno. " + error.localizedDescription }
        }
    }
}

@main struct LumaApp: App {
    @StateObject private var library = Library()
    var body: some Scene {
        WindowGroup {
            Group {
                #if DEBUG && targetEnvironment(simulator)
                if ProcessInfo.processInfo.arguments.contains("--test-mkv"), let url = Bundle.main.url(forResource: "sample", withExtension: "mkv") {
                    Playback(url: url, show: Picks.korea[0], episode: Episode(id: "test", title: nil, season: 1, episode: 1))
                } else { Root() }
                #else
                Root()
                #endif
            }
            #if DEBUG && targetEnvironment(simulator)
            .onAppear {
                if ProcessInfo.processInfo.arguments.contains("--catalog-test") {
                    let catalogs = ["Series Search","Calendar videos","More Like This","Seasonal Chinese Dramas","Latest Korean Shows Aired"].enumerated().map {
                        Catalog(type: "series", id: $0.offset == 3 ? "cn" : String($0.offset), name: $0.element)
                    }
                    library.addons = [Addon(id: URL(string:"https://fixture.invalid")!,manifest: Manifest(name:"AIOStreams",catalogs:catalogs))]
                }
            }
            #endif
            .environmentObject(library).preferredColorScheme(.dark).tint(.white)
                .alert("Luma", isPresented: Binding(get: { library.notice != nil }, set: { if !$0 { library.notice = nil } })) {
                    Button("U redu") { library.notice = nil }
                } message: { Text(library.notice ?? "") }
        }
    }
}

struct Root: View {
    @State private var section = 0
    @State private var settings = false
    private let tabs = [("Početna","house.fill"), ("Pretraga","magnifyingglass"), ("Biblioteka","rectangle.stack.fill")]
    var body: some View {
        NavigationStack {
            Group {
                    if section == 0 { Home(settings: $settings) }
                    else if section == 1 { Search() }
                    else { CollectionPage(settings: $settings) }
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.night.ignoresSafeArea())
            .safeAreaInset(edge: .bottom, spacing: 0) {
                HStack(spacing: 2) {
                    ForEach(tabs.indices, id: \.self) { i in
                        Button { section = i } label: {
                            VStack(spacing: 4) {
                                Image(systemName: tabs[i].1).font(.system(size: 19, weight: .semibold)).frame(height: 22)
                                Text(tabs[i].0).font(.system(size: 11, weight: .semibold))
                            }.frame(maxWidth: .infinity).frame(height: 53)
                                .foregroundStyle(section == i ? .white : .white.opacity(0.65))
                                .background(.white.opacity(section == i ? 0.14 : 0), in: Capsule())
                        }.accessibilityAddTraits(section == i ? .isSelected : [])
                    }
                }.padding(5).frame(maxWidth: 375).background(.ultraThinMaterial, in: Capsule())
                    .overlay(Capsule().stroke(.white.opacity(0.14))).shadow(color: .black.opacity(0.35), radius: 15)
                    .padding(.horizontal, 22).padding(.vertical, 6).frame(maxWidth: .infinity)
                    .background(Color.night.ignoresSafeArea(edges: .bottom))
            }.toolbar(.hidden, for: .navigationBar)
                .sheet(isPresented: $settings) {
                    NavigationStack {
                        SettingsPage().toolbar { Button("Gotovo") { settings = false } }
                    }.presentationDragIndicator(.visible)
                }
        }
    }
}

enum Picks {
    static let korea = [
        Show(id: "tt10850932", name: "Crash Landing on You"),
        Show(id: "tt27668559", name: "Queen of Tears"),
        Show(id: "tt12867810", name: "Start-Up"),
        Show(id: "tt7923710", name: "My Mister"),
        Show(id: "tt10220588", name: "Hotel del Luna")]
    static let china = [
        Show(id: "tt10542576", name: "The Untamed"),
        Show(id: "tt28071434", name: "Hidden Love"),
        Show(id: "tt14922556", name: "Love Between Fairy and Devil"),
        Show(id: "tt6483832", name: "Eternal Love")]
    static let posters = Array(korea.dropFirst()) + china
}

struct Art: View {
    let show: Show
    var wide = false
    var body: some View {
        Color(white: 0.10).overlay {
            if show.poster == nil, let index = Picks.posters.firstIndex(where: { $0.id == show.id }), !wide {
                GeometryReader { geo in
                    let w = geo.size.width
                    let h = geo.size.height
                    let scale = max(w * 4, h * 2) * 1.015
                    Image("Reel").resizable().frame(width: scale, height: scale)
                        .offset(x: w/2 - scale * (CGFloat(index % 4) + 0.5)/4,
                                y: h/2 - scale * (CGFloat(index / 4) + 0.5)/2)
                }
            } else if show.poster == nil && show.id == Picks.korea[0].id { Image("Snow").resizable().scaledToFill() }
            else if show.poster == nil && show.id == Picks.china[2].id { Image("Moon").resizable().scaledToFill() }
            else {
                AsyncImage(url: API.secure((wide ? show.background : nil) ?? show.poster ?? "https://images.metahub.space/poster/medium/\(show.id)/img")) { phase in
                    if let image = phase.image { image.resizable().scaledToFill() }
                    else { Image("Dusk").resizable().scaledToFill() }
                }
            }
        }.clipped().accessibilityHidden(true)
    }
}
struct Tile: View {
    let show: Show
    var body: some View {
        NavigationLink { Details(show: show) } label: {
            VStack(alignment: .leading, spacing: 9) {
                Art(show: show).aspectRatio(0.69, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 13))
                    .overlay(RoundedRectangle(cornerRadius: 13).stroke(.white.opacity(0.11)))
                Text(show.name).font(.subheadline.weight(.medium)).lineLimit(2, reservesSpace: true).multilineTextAlignment(.leading)
            }
        }.buttonStyle(.plain)
    }
}
struct GridList: View {
    let shows: [Show]
    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 135, maximum: 195), spacing: 14)], spacing: 18) {
                ForEach(shows) { Tile(show: $0) }
            }.padding(20).padding(.bottom, 18)
        }.background(Color.night).overlay {
            if shows.isEmpty { ContentUnavailableView("Nema rezultata", systemImage: "magnifyingglass", description: Text("Pokušaj pretražiti izvorni naziv serije.")) }
        }
    }
}
struct Rail: View {
    let title: String
    let shows: [Show]
    @Environment(\.horizontalSizeClass) private var size
    var body: some View {
        let inset: CGFloat = size == .regular ? 38 : 20
        VStack(alignment: .leading, spacing: 13) {
            NavigationLink { GridList(shows: shows).navigationTitle(title) } label: {
                HStack { Text(title).font(.title2.bold()).lineLimit(1).minimumScaleFactor(0.8); Image(systemName: "chevron.right").font(.subheadline.bold()).foregroundStyle(.secondary) }
            }.padding(.horizontal, inset)
            ScrollView(.horizontal) {
                LazyHStack(alignment: .top, spacing: 12) {
                    ForEach(shows) { Tile(show: $0).frame(width: size == .regular ? 183 : 132) }
                }.padding(.horizontal, inset)
            }.scrollIndicators(.hidden)
        }
    }
}
struct SaveButton: View {
    let show: Show
    @EnvironmentObject var library: Library
    var body: some View {
        let saved = library.saved.contains { $0.id == show.id }
        Button {
            if saved { library.saved.removeAll { $0.id == show.id } }
            else { library.saved.insert(show.card, at: 0) }
        } label: {
            Image(systemName: saved ? "checkmark" : "plus").font(.title3.bold()).frame(width: 50, height: 50)
                .background(.white.opacity(0.19), in: Circle()).contentTransition(.symbolEffect(.replace))
        }.accessibilityLabel(saved ? "Ukloni iz biblioteke" : "Dodaj u biblioteku")
    }
}
struct Spotlight: View {
    @Environment(\.horizontalSizeClass) var size
    let show: Show
    let index: Int
    var body: some View {
        let large = size == .regular
        ZStack(alignment: .bottom) {
            Art(show: show, wide: true)
            LinearGradient(stops: [.init(color: .black.opacity(0.32), location: 0), .init(color: .clear, location: 0.24), .init(color: .clear, location: 0.41), .init(color: .night.opacity(0.82), location: 0.82), .init(color: .night, location: 1)], startPoint: .top, endPoint: .bottom)
            VStack(spacing: 12) {
                Text(index == 0 ? "사랑의 불시착" : "苍兰诀").tracking(6).font(.subheadline.bold())
                Text(index == 0 ? "Crash Landing\non You" : "Love Between\nFairy and Devil")
                    .font(.system(size: large ? 59 : 41, weight: .semibold, design: .serif))
                    .tracking(-1.3).multilineTextAlignment(.center).lineSpacing(-5).minimumScaleFactor(0.7)
                Text(index == 0 ? "Koreja    ·    Romansa    ·    2019" : "Kina    ·    Fantazija    ·    2022")
                    .font(.subheadline.weight(.medium)).foregroundStyle(.white.opacity(0.84))
                HStack(spacing: 12) {
                    NavigationLink { Details(show: show) } label: {
                        Label("Pogledaj epizode", systemImage: "play.fill")
                            .font(.headline).frame(width: large ? 264 : 223, height: 50)
                            .foregroundStyle(.black).background(.white, in: Capsule())
                    }
                    SaveButton(show: show)
                }.padding(.top, 6)
            }.shadow(color: .black.opacity(0.25), radius: 7).padding(.bottom, 42)
        }
    }
}
struct ContinueRail: View {
    @EnvironmentObject var library: Library
    var body: some View {
        if !library.recent.isEmpty {
            VStack(alignment: .leading, spacing: 14) {
                Text("Nastavi gledati").font(.title2.bold()).padding(.horizontal, 20)
                ScrollView(.horizontal) {
                    LazyHStack(spacing: 15) {
                        ForEach(library.recent) { item in
                            NavigationLink { Sources(show: item.show, episode: item.episode) } label: {
                                Art(show: item.show, wide: true).frame(width: 266, height: 150)
                                    .overlay(LinearGradient(colors: [.clear,.black.opacity(0.88)], startPoint: .top, endPoint: .bottom))
                                    .overlay(alignment: .bottomLeading) {
                                        VStack(alignment: .leading, spacing: 6) {
                                            Text(item.show.name).font(.headline).lineLimit(1)
                                            Text(item.episode.label).font(.caption)
                                            ProgressView(value: item.seconds / max(item.duration, item.seconds, 1))
                                        }.padding(14)
                                    }.clipShape(RoundedRectangle(cornerRadius: 15))
                            }.contextMenu {
                                Button("Ukloni iz nastavka", role: .destructive) { library.recent.removeAll { $0.id == item.id } }
                            }
                        }
                    }.padding(.horizontal, 20)
                }.scrollIndicators(.hidden)
            }.padding(.bottom, 22)
        }
    }
}
struct Home: View {
    @Binding var settings: Bool
    @State private var page = 0
    @EnvironmentObject var library: Library
    var body: some View {
        GeometryReader { geo in
            ScrollViewReader { reader in
            ScrollView {
                LazyVStack(spacing: 0) {
                    TabView(selection: $page) {
                        Spotlight(show: Picks.korea[0], index: 0).tag(0)
                        Spotlight(show: Picks.china[2], index: 1).tag(1)
                    }.tabViewStyle(.page(indexDisplayMode: .never))
                        .frame(height: min(815, max(465, (geo.size.height + geo.safeAreaInsets.top) * 0.695)))
                        .overlay(alignment: .bottom) {
                            HStack(spacing: 6) {
                                ForEach(0..<2, id: \.self) { n in
                                    Capsule().fill(.white.opacity(n == page ? 1 : 0.32)).frame(width: n == page ? 20 : 6, height: 6)
                                }
                            }.padding(.bottom, 16)
                        }
                        .overlay(alignment: .top) {
                            HStack {
                                Text("luma").font(.system(size: 32, weight: .heavy, design: .rounded)).tracking(-1.7)
                                Spacer()
                                Button { settings = true } label: {
                                    Image(systemName: "gearshape.fill").frame(width: 43, height: 43).background(.ultraThinMaterial, in: Circle())
                                }.accessibilityLabel("Postavke")
                            }.shadow(radius: 6).padding(.horizontal, 22).padding(.top, geo.safeAreaInsets.top + 6)
                        }
                    ContinueRail()
                    if library.addons.contains(where: { $0.manifest.catalogs?.contains(where: { $0.browsable }) == true }) { CatalogShelves().padding(.top, 12).id("catalogs") }
                    Rail(title: page == 0 ? "Korejske drame" : "Kineske drame", shows: page == 0 ? Array(Picks.korea.dropFirst()) : Picks.china)
                    Rail(title: page == 0 ? "Kineske drame" : "Korejske drame", shows: page == 0 ? Picks.china : Picks.korea)
                    if !library.saved.isEmpty { Rail(title: "Moja lista", shows: library.saved) }
                }.padding(.bottom, 22)
            }.scrollIndicators(.hidden)
            #if DEBUG && targetEnvironment(simulator)
                .task {
                    if ProcessInfo.processInfo.arguments.contains("--catalog-test") {
                        try? await Task.sleep(for: .seconds(2))
                        reader.scrollTo("catalogs",anchor: .top)
                    }
                }
            #endif
            }
                .overlay(alignment: .top) {
                    LinearGradient(colors: [.black.opacity(0.90),.black.opacity(0.64),.clear], startPoint: .top, endPoint: .bottom)
                        .frame(height: geo.safeAreaInsets.top + 16).allowsHitTesting(false)
                }.ignoresSafeArea(edges: .top)
        }
    }
}

struct CatalogLink: Identifiable {
    let addon: Addon
    let catalog: Catalog
    var id: String { addon.id.absoluteString + "#" + catalog.id }
}
struct CatalogShelves: View {
    @EnvironmentObject var library: Library
    @State private var rows: [CatalogLink] = []
    @State private var content: [String: [Show]] = [:]
    @State private var loading = false
    @State private var more = 0
    @State private var reload = 0
    var links: [CatalogLink] {
        library.addons.flatMap { addon in
            (addon.manifest.catalogs ?? []).filter(\.browsable).map { CatalogLink(addon: addon, catalog: $0) }
        }
    }
    var body: some View {
        VStack(spacing: 0) {
            ForEach(rows) { link in
                if let titles = content[link.id], !titles.isEmpty {
                    Rail(title: link.catalog.displayTitle, shows: titles)
                }
            }
            if loading { ProgressView().padding() }
            else if more < links.count {
                Button("Prikaži još kolekcija") { reload += 1 }.font(.subheadline.bold()).padding()
            } else if rows.isEmpty && !links.isEmpty {
                Button("Ponovno učitaj kolekcije") { more = 0; reload += 1 }.font(.subheadline).padding()
            }
        }.task(id: reload) { await load() }
            .onChange(of: links.map(\.id)) { _,_ in more = 0; reload += 1 }
    }
    @MainActor private func load() async {
        let catalogs = links
        if more > catalogs.count { more = 0 }
        if more == 0 { rows = []; content = [:] }
        loading = true
        let end = min(more + 6,catalogs.count)
        var known = Set(content.values.flatMap { $0.prefix(4).map(\.id) })
        while more < end {
            let batch = Array(catalogs[more..<min(end,more + 2)])
            await withTaskGroup(of: (String,[Show]).self) { group in
                for link in batch {
                    group.addTask {
                        #if DEBUG && targetEnvironment(simulator)
                        if link.addon.id.host == "fixture.invalid" {
                            return (link.id, link.catalog.id == "cn" ? Picks.china : Picks.korea)
                        }
                        #endif
                        let titles = try? await API.catalog(link.addon.id, id: link.catalog.id)
                        return (link.id, titles ?? [])
                    }
                }
                var loaded: [String:[Show]] = [:]
                for await (key, values) in group { loaded[key] = values }
                guard !Task.isCancelled else { return }
                for link in batch {
                    guard let items = loaded[link.id], !items.isEmpty, content[link.id] == nil else { continue }
                    let fresh = items.filter { !known.contains($0.id) }
                    guard !fresh.isEmpty else { continue }
                    content[link.id] = fresh + items.filter { known.contains($0.id) }
                    known.formUnion(fresh.prefix(4).map(\.id))
                    rows.append(link)
                }
            }
            if Task.isCancelled { return }
            more += batch.count
        }
        loading = false
    }
}
struct CollectionPage: View {
    @Binding var settings: Bool
    @EnvironmentObject var library: Library
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Text("Biblioteka").font(.largeTitle.bold())
                    Spacer()
                    Button { settings = true } label: { Image(systemName: "gearshape.fill").font(.title2).frame(width: 44,height: 44) }
                }.padding(.horizontal, 20)
                ContinueRail()
                if library.saved.isEmpty {
                    ContentUnavailableView("Spremi za poslije", systemImage: "plus.circle", description: Text("Dodirni + uz seriju i pronađi je ovdje."))
                } else { Rail(title: "Moja lista", shows: library.saved) }
                Rail(title: "Otkrij nešto novo", shows: [Picks.china[1], Picks.korea[2], Picks.korea[4], Picks.china[0]])
            }.padding(.bottom, 18)
        }
    }
}
struct Search: View {
    @EnvironmentObject var library: Library
    @State private var selected = ""
    var engines: [CatalogLink] {
        library.addons.compactMap { addon in
            guard let item = addon.manifest.catalogs?.first(where: { $0.type == "series" && $0.isSearch }) else { return nil }
            return CatalogLink(addon: addon,catalog: item)
        }
    }
    @State private var query = ""
    @State private var results = [Show]()
    @State private var busy = false
    @State private var failed = false
    @FocusState private var typing: Bool
    var body: some View {
        VStack(alignment: .leading) {
            HStack {
                Text("Pretraži").font(.largeTitle.bold())
                Spacer()
                if !engines.isEmpty {
                    Picker("Izvor",selection: $selected) {
                        Text("Cinemeta").tag("")
                        ForEach(engines) { link in Text(link.addon.manifest.name).tag(link.id) }
                    }.pickerStyle(.menu)
                }
            }.padding(.horizontal,20)
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Naslov serije", text: $query).focused($typing).autocorrectionDisabled().submitLabel(.search)
                if !query.isEmpty { Button { query = "" } label: { Image(systemName: "xmark.circle.fill") } }
            }.padding(14).background(.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 15)).padding(.horizontal, 20)
            if query.trimmingCharacters(in: .whitespacesAndNewlines).count < 2 {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        Text("Popularne pretrage").font(.title2.bold())
                        ForEach(["Lovely Runner", "Hidden Love", "The Glory", "The Double"], id: \.self) { title in
                            Button { typing = false; query = title } label: {
                                HStack { Image(systemName: "arrow.up.right").foregroundStyle(.secondary); Text(title); Spacer() }.frame(height: 30)
                            }
                        }
                    }.padding(20)
                    Rail(title: "Za tvoju večer", shows: [Picks.china[0], Picks.korea[3], Picks.china[3], Picks.korea[4]])
                }.padding(.bottom, 12)
            }
            else if busy { ProgressView().frame(maxWidth: .infinity,maxHeight: .infinity) }
            else if failed { ContentUnavailableView("Pretraga nije dostupna", systemImage: "wifi.exclamationmark") }
            else { GridList(shows: results) }
        }.task(id: [query,selected]) {
                let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
                failed = false
                guard text.count >= 2 else { results = []; busy = false; return }
                busy = true
                do {
                    try await Task.sleep(for: .milliseconds(500))
                    let engine = engines.first { $0.id == selected }
                    let list = try await API.catalog(engine?.addon.id ?? API.cinema, id: engine?.catalog.id ?? "top", search: text)
                    try Task.checkCancellation()
                    results = list
                } catch { if Task.isCancelled { return }; failed = true }
                busy = false
            }
    }
}
