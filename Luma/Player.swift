import Combine
import SwiftUI
import AVKit

struct Details: View {
    let show: Show
    @EnvironmentObject var library: Library
    @State private var meta: Show?
    @State private var season = 1
    @State private var failed = false
    @State private var attempt = 0
    var episodes: [Episode] { meta?.videos ?? [] }
    var seasons: [Int] { Set(episodes.map { $0.season ?? 1 }).sorted() }

    var body: some View {
        let saved = library.saved.contains { $0.id == show.id }
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                Art(show: meta ?? show, wide: true).frame(height: 285).clipShape(RoundedRectangle(cornerRadius: 24))
                HStack {
                    Text(show.name).font(.system(.largeTitle, design: .serif).bold())
                    Spacer()
                    Button {
                        if saved { library.saved.removeAll { $0.id == show.id } }
                        else { library.saved.insert((meta ?? show).card, at: 0) }
                    } label: {
                        Image(systemName: saved ? "bookmark.fill" : "bookmark").font(.title2).padding(12)
                    }.accessibilityLabel(saved ? "Ukloni s liste" : "Spremi na listu")
                }
                Text(meta?.description ?? show.description ?? "").foregroundStyle(.secondary)
                if failed {
                    Button("Nema epizoda • Pokušaj ponovno") { attempt += 1 }
                } else if meta == nil { ProgressView() }
                else {
                    Picker("Sezona", selection: $season) {
                        ForEach(seasons, id: \.self) { Text("Sezona \($0)").tag($0) }
                    }.pickerStyle(.menu)
                    ForEach(episodes.filter { ($0.season ?? 1) == season }.sorted { ($0.episode ?? 0) < ($1.episode ?? 0) }) { episode in
                        NavigationLink { Sources(show: (meta ?? show).card, episode: episode) } label: {
                            HStack {
                                Text(episode.label).monospacedDigit().foregroundStyle(Color.peach)
                                Text(episode.title ?? "Epizoda").lineLimit(2)
                                Spacer()
                                Image(systemName: library.watched.contains(episode.id) ? "checkmark.circle.fill" : "play.circle")
                            }.padding().background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 15))
                        }.buttonStyle(.plain)
                    }
                }
            }.padding().frame(maxWidth: 850)
        }.background(Color.night).navigationBarTitleDisplayMode(.inline)
            .task(id: attempt) {
                failed = false
                var item = show.videos?.isEmpty == false ? show : nil
                if item == nil {
                    var providers = [show.provider ?? API.cinema]
                    if providers.first != API.cinema { providers.append(API.cinema) }
                    if !show.id.hasPrefix("tt") { providers += library.addons.map(\.id) }
                    for base in providers {
                        if Task.isCancelled { return }
                        if let value = try? await API.details(show, base: base), value.videos?.isEmpty == false {
                            item = value
                            break
                        }
                    }
                }
                meta = item
                failed = item == nil
                season = seasons.first(where: { $0 > 0 }) ?? seasons.first ?? 1
            }
    }
}

struct Sources: View {
    let show: Show
    let episode: Episode
    @EnvironmentObject var library: Library
    @State private var sources: [Source]?
    @State private var selection: Source?
    @State private var retry = 0
    var body: some View {
        List {
            Section(show.name) {
                if library.addons.isEmpty {
                    NavigationLink("Dodaj Stremio izvor") { SettingsPage() }
                } else if let sources {
                    if sources.isEmpty {
                        Text("Nema izravnih HTTPS izvora ili dodatak ne odgovara. Za AVPlayer odaberi HLS ili MP4.")
                        Button("Pokušaj ponovno") { retry += 1 }
                    }
                    ForEach(sources) { source in
                        Button { selection = source } label: {
                            VStack(alignment: .leading, spacing: 5) {
                                Label(source.name, systemImage: "play.fill").font(.headline)
                                Text(source.detail).font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                    }
                } else { ProgressView("Tražim izvore…") }
            }
            if library.watched.contains(episode.id) {
                Button("Označi kao nepogledano samo lokalno") { library.watched.removeAll { $0 == episode.id } }
            } else {
                Button("Označi kao pogledano") { library.complete(show, episode) }
            }
        }.navigationTitle(episode.label)
            .task(id: "\(retry)-\(library.addons.count)") {
                sources = nil
                let list = await API.streams(library.addons, episode: episode)
                if !Task.isCancelled { sources = list }
            }
            .fullScreenCover(item: $selection) { source in
                Playback(url: source.id, show: show, episode: episode)
            }
    }
}

struct Playback: View {
    let url: URL
    let show: Show
    let episode: Episode
    @EnvironmentObject var library: Library
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @AppStorage("limit") private var limit = 0
    @AppStorage("eco") private var eco = true
    @AppStorage("resume") private var resume = true
    @AppStorage("subtitle") private var subtitle = ""
    @State private var player = AVPlayer()
    @State private var observer: Any?
    @State private var statusWatch: AnyCancellable?
    @State private var failed = false
    @State private var finished = false
    @State private var item: AVPlayerItem?

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()
            VideoPlayer(player: player).overlay {
                if failed {
                    ContentUnavailableView("Izvor se ne može reproducirati", systemImage: "exclamationmark.triangle", description: Text("Odaberi drugi HLS ili MP4 izvor."))
                }
            }
            Button { dismiss() } label: {
                Image(systemName: "xmark").padding(14).background(.ultraThinMaterial, in: Circle())
            }.padding().accessibilityLabel("Zatvori")
        }.onAppear { start() }
        .onChange(of: phase) { _, value in
            if value == .background { player.pause(); save() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .AVPlayerItemDidPlayToEndTime)) { note in
            guard let item, note.object as? AVPlayerItem === item else { return }
            finished = true
            library.complete(show, episode)
            dismiss()
        }
        .onReceive(NotificationCenter.default.publisher(for: .AVPlayerItemFailedToPlayToEndTime)) { note in
            if let item, note.object as? AVPlayerItem === item { failed = true }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)) { _ in adjust() }
        .onDisappear {
            player.pause()
            save()
            if let observer { player.removeTimeObserver(observer); self.observer = nil }
            statusWatch = nil
            player.replaceCurrentItem(with: nil)
            item = nil
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    private func adjust() {
        let saving = eco || ProcessInfo.processInfo.isLowPowerModeEnabled
        let cap = saving ? min(limit == 0 ? 2500 : limit, 2500) : limit
        item?.preferredPeakBitRate = Double(cap) * 1000
        item?.preferredMaximumResolution = saving ? CGSize(width: 1280, height: 720) : .zero
    }
    private func start() {
        guard item == nil else { return }
        let audio = AVAudioSession.sharedInstance()
        try? audio.setCategory(.playback, mode: .moviePlayback)
        try? audio.setActive(true)
        let current = AVPlayerItem(url: url)
        item = current
        adjust()
        if !subtitle.isEmpty {
            let criteria = AVPlayerMediaSelectionCriteria(preferredLanguages: [subtitle], preferredMediaCharacteristics: nil)
            player.setMediaSelectionCriteria(criteria, forMediaCharacteristic: .legible)
        }
        player.replaceCurrentItem(with: current)
        if resume, let last = library.recent.first(where: { $0.id == episode.id }) {
            player.seek(to: CMTime(seconds: last.seconds, preferredTimescale: 600))
        }
        observer = player.addPeriodicTimeObserver(forInterval: CMTime(seconds: 30, preferredTimescale: 1), queue: .main) { _ in
            Task { @MainActor in save() }
        }
        statusWatch = current.publisher(for: \.status)
            .receive(on: DispatchQueue.main)
            .sink { status in if status == .failed { failed = true } }
        player.play()
    }
    private func save() {
        guard resume, !finished, let item else { return }
        let time = player.currentTime().seconds
        let duration = item.duration.seconds
        guard time.isFinite, time > 5 else { return }
        let entry = Resume(show: show.card, episode: episode, seconds: time, duration: duration.isFinite ? duration : 0)
        library.recent = [entry] + library.recent.filter { $0.id != episode.id }.prefix(39)
    }
}
