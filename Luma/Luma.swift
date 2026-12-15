import SwiftUI

extension Color {
    static let peach = Color(red: 1, green: 0.74, blue: 0.61)
    static let night = Color(red: 0.064, green: 0.048, blue: 0.089)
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
            TabView {
                NavigationStack { Home() }.tabItem { Label("Otkrij", systemImage: "moon.stars.fill") }
                NavigationStack { Search() }.tabItem { Label("Pretraži", systemImage: "magnifyingglass") }
                NavigationStack {
                    GridList(shows: library.saved).navigationTitle("Moja lista")
                }.tabItem { Label("Moja lista", systemImage: "bookmark.fill") }
                NavigationStack { SettingsPage() }.tabItem { Label("Postavke", systemImage: "slider.horizontal.3") }
            }
            .environmentObject(library).tint(.peach).preferredColorScheme(.dark)
            .alert("Luma", isPresented: Binding(get: { library.notice != nil }, set: { if !$0 { library.notice = nil } })) {
                Button("U redu") { library.notice = nil }
            } message: { Text(library.notice ?? "") }
        }
    }
}

struct Art: View {
    let show: Show
    var wide = false
    var body: some View {
        let fallback = "https://images.metahub.space/poster/medium/" + show.id + "/img"
        let url = API.secure((wide ? show.background : nil) ?? show.poster ?? fallback)
        Rectangle().fill(LinearGradient(colors: [.purple.opacity(0.45), .night], startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay {
                AsyncImage(url: url) { phase in
                    if let image = phase.image { image.resizable().scaledToFill() }
                    else if wide { Image("Dusk").resizable().scaledToFill() }
                    else { Image(systemName: "moon.stars").font(.largeTitle).foregroundStyle(Color.peach) }
                }
            }.clipped()
    }
}
struct Tile: View {
    let show: Show
    var body: some View {
        NavigationLink { Details(show: show) } label: {
            VStack(alignment: .leading, spacing: 9) {
                Art(show: show).aspectRatio(2.0/3, contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 16))
                Text(show.name).font(.subheadline.weight(.semibold)).lineLimit(2, reservesSpace: true).multilineTextAlignment(.leading)
            }
        }.buttonStyle(.plain)
    }
}
struct GridList: View {
    let shows: [Show]
    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 143, maximum: 210), spacing: 16)], spacing: 22) {
                ForEach(shows) { Tile(show: $0) }
            }.padding()
        }.background(Color.night).overlay {
            if shows.isEmpty { ContentUnavailableView("Nema naslova", systemImage: "moon.stars", description: Text("Pretraži serije ili istraži katalog.")) }
        }
    }
}
struct Home: View {
    @EnvironmentObject var library: Library
    @Environment(\.horizontalSizeClass) private var size
    @State private var region = 0
    @State private var feature: Show?
    @State private var featuredIndex = 0
    let korea = [Show(id: "tt10850932", name: "Crash Landing on You"),
        Show(id: "tt24640580", name: "Queen of Tears"), Show(id: "tt12867810", name: "Start-Up"),
        Show(id: "tt7923710", name: "My Mister"), Show(id: "tt10220588", name: "Hotel del Luna")]
    let china = [Show(id: "tt10542576", name: "The Untamed"), Show(id: "tt28071434", name: "Hidden Love"),
        Show(id: "tt14922556", name: "Love Between Fairy and Devil"), Show(id: "tt6483832", name: "Eternal Love")]
    var body: some View {
        let picks = region == 0 ? korea : china
        let pick = picks[featuredIndex % picks.count]
        let hero = feature?.name.lowercased() == pick.name.lowercased() ? (feature ?? pick) : pick
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack {
                    Label("Luma", systemImage: "moon.stars.fill").font(.system(.title, design: .serif).bold()).foregroundStyle(Color.peach)
                    Spacer()
                    Picker("Regija", selection: $region) {
                        Text("K-drama").tag(0)
                        Text("C-drama").tag(1)
                    }.pickerStyle(.segmented).frame(maxWidth: 210)
                }
                VStack(alignment: .leading) {
                    Spacer()
                    Text("IZBOR VEČERI").font(.caption.bold()).tracking(3).foregroundStyle(Color.peach)
                    Text(hero.name).font(.system(size: size == .regular ? 50 : 36, weight: .bold, design: .serif)).lineLimit(3).minimumScaleFactor(0.65)
                    HStack {
                        NavigationLink { Details(show: hero) } label: {
                            Label("Epizode", systemImage: "play.fill").font(.headline).padding(.horizontal, 22).padding(.vertical, 13).background(Color.peach, in: Capsule()).foregroundStyle(.black)
                        }
                        Spacer()
                        Button { featuredIndex += 1 } label: {
                            Image(systemName: "arrow.right").padding(15).background(.thinMaterial, in: Circle())
                        }.accessibilityLabel("Sljedeća preporuka")
                    }
                }.padding(24).frame(maxWidth: .infinity).frame(height: size == .regular ? 460 : 395)
                    .background(LinearGradient(colors: [.clear, .black.opacity(0.1), .black.opacity(0.95)], startPoint: .top, endPoint: .bottom))
                    .background(Art(show: hero, wide: true)).clipShape(RoundedRectangle(cornerRadius: 30))
                    .task(id: pick.id) {
                        let value = try? await API.details(pick)
                        if !Task.isCancelled { feature = value }
                    }
                if !library.recent.isEmpty {
                    Text("Nastavi gledati").font(.title2.bold())
                    ScrollView(.horizontal) {
                        LazyHStack {
                            ForEach(library.recent) { item in
                                NavigationLink { Sources(show: item.show, episode: item.episode) } label: {
                                    HStack {
                                        Art(show: item.show).frame(width: 64, height: 88).clipShape(RoundedRectangle(cornerRadius: 10))
                                        VStack(alignment: .leading) {
                                            Text(item.show.name).font(.headline).lineLimit(1)
                                            Text(item.episode.label).foregroundStyle(.secondary)
                                            ProgressView(value: item.seconds / max(item.duration, item.seconds, 1))
                                        }
                                    }.padding(10).frame(width: 275).background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 18))
                                }.buttonStyle(.plain)
                            }
                        }
                    }
                }
                Text(region == 0 ? "Iz Koreje" : "Iz Kine").font(.title2.bold())
                ScrollView(.horizontal) {
                    LazyHStack(alignment: .top, spacing: 14) {
                        ForEach(picks) { Tile(show: $0).frame(width: size == .regular ? 175 : 137) }
                    }
                }
                ForEach(library.addons) { addon in
                    ForEach((addon.manifest.catalogs ?? []).filter { $0.type == "series" }, id: \.id) { catalog in
                        NavigationLink { CatalogPage(addon: addon, catalog: catalog) } label: {
                            HStack {
                                Text(catalog.name ?? catalog.id).font(.headline)
                                Spacer()
                                Text(addon.manifest.name).font(.caption)
                                Image(systemName: "chevron.right")
                            }.padding().background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
                        }
                    }
                }
                if library.addons.isEmpty {
                    NavigationLink { SettingsPage() } label: { Label("Dodaj Stremio izvor za gledanje", systemImage: "plus.circle") }
                }
            }.padding(18).frame(maxWidth: 1100)
        }.scrollIndicators(.hidden).background(Color.night).toolbar(.hidden, for: .navigationBar)
    }
}

struct CatalogPage: View {
    let addon: Addon
    let catalog: Catalog
    @State private var results: [Show]?
    @State private var failed = false
    var body: some View {
        Group {
            if let results { GridList(shows: results) }
            else if failed { ContentUnavailableView("Katalog nije dostupan", systemImage: "wifi.exclamationmark") }
            else { ProgressView() }
        }.navigationTitle(catalog.name ?? catalog.id).task {
            do { results = try await API.catalog(addon.id, id: catalog.id) }
            catch { failed = true }
        }
    }
}

struct Search: View {
    @State private var query = ""
    @State private var results = [Show]()
    @State private var busy = false
    @State private var failed = false
    var body: some View {
        Group {
            if query.trimmingCharacters(in: .whitespacesAndNewlines).count < 2 {
                ScrollView { VStack(spacing: 22) {
                    Image("Dusk").resizable().scaledToFill().frame(height: 200)
                        .clipShape(RoundedRectangle(cornerRadius: 26)).accessibilityHidden(true)
                    Text("Što ti se gleda?").font(.system(.title, design: .serif).bold())
                    Text("Pretraži serije po naslovu ili odaberi prijedlog.").foregroundStyle(.secondary)
                    ForEach(["Lovely Runner", "Hidden Love", "The Glory", "The Double"], id: \.self) { title in
                        Button { query = title } label: {
                            HStack {
                                Image(systemName: "magnifyingglass")
                                Text(title)
                                Spacer()
                                Image(systemName: "arrow.up.left")
                            }.padding(.horizontal)
                        }
                    }
                }.padding().frame(maxWidth: 600) }
            }
            else if busy { ProgressView() }
            else if failed { ContentUnavailableView("Cinemeta nije dostupna", systemImage: "wifi.exclamationmark") }
            else { GridList(shows: results) }
        }.navigationTitle("Pretraži").searchable(text: $query, prompt: "Naziv serije")
            .task(id: query) {
                let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
                failed = false
                guard text.count >= 2 else { results = []; busy = false; return }
                busy = true
                do {
                    try await Task.sleep(for: .milliseconds(500))
                    let list = try await API.catalog(API.cinema, id: "top", search: text)
                    try Task.checkCancellation()
                    results = list
                } catch { if Task.isCancelled { return }; failed = true }
                busy = false
            }
    }
}
