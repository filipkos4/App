import Combine
import SwiftUI
import AVFAudio
import UniformTypeIdentifiers

struct Details: View {
    let show: Show
    @EnvironmentObject var library: Library
    @State private var meta: Show?
    @State private var expanded = false
    @State private var season = 1
    @State private var failed = false
    @State private var attempt = 0
    var episodes: [Episode] { meta?.videos ?? [] }
    var seasons: [Int] { Set(episodes.map { $0.season ?? 1 }).sorted() }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                Art(show: meta ?? show, wide: true).frame(height: 410)
                    .overlay(LinearGradient(colors: [.black.opacity(0.25),.clear,.night], startPoint: .top, endPoint: .bottom))
                    .overlay(alignment: .bottomLeading) {
                        HStack(alignment: .bottom) {
                            Text(show.name).font(.system(size: 36, weight: .bold)).minimumScaleFactor(0.7)
                            Spacer()
                            SaveButton(show: show)
                        }.padding(20)
                    }
            }
            LazyVStack(alignment: .leading, spacing: 15) {
                if let info = meta?.description ?? show.description {
                    Text(info).foregroundStyle(.secondary).font(.subheadline).lineSpacing(4).lineLimit(expanded ? nil : 3)
                    Button(expanded ? "Manje" : "Više o seriji") { expanded.toggle() }.font(.subheadline.bold())
                }
                if let next = episodes.filter({ ($0.season ?? 1) > 0 && !library.watched.contains($0.id) }).min(by: { ($0.season ?? 1, $0.episode ?? 0) < ($1.season ?? 1, $1.episode ?? 0) }) {
                    NavigationLink { Sources(show: (meta ?? show).card, episode: next) } label: {
                        Label("Gledaj " + next.label, systemImage: "play.fill").font(.headline)
                            .frame(maxWidth: .infinity).padding(.vertical, 16).background(.white, in: Capsule()).foregroundStyle(.black)
                    }
                }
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
        }.ignoresSafeArea(edges: .top).background(Color.night).navigationBarTitleDisplayMode(.inline).toolbarBackground(.hidden, for: .navigationBar)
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
                        Text("Nema izravnih HTTPS izvora ili dodatak ne odgovara. Provjeri postavke dodatka.")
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
        }.scrollContentBackground(.hidden).background(Color.night).navigationTitle(episode.label)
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

struct CanvasVideo: UIViewRepresentable {
    let engine: Engine
    func makeUIView(context: Context) -> UIView { engine.surface }
    func updateUIView(_ uiView: UIView, context: Context) {}
}

struct Playback: View {
    let url: URL
    let show: Show
    let episode: Episode
    @EnvironmentObject var library: Library
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @AppStorage("eco") private var eco = true
    @AppStorage("resume") private var resume = true
    @AppStorage("subtitle") private var language = ""
    @AppStorage("skip") private var skip = 10
    @State private var engine = Engine()
    @State private var position = 0.0
    @State private var duration = 0.0
    @State private var playing = false
    @State private var started = false
    @State private var ended = false
    @State private var seeking = false
    @State private var canSeek = false
    @State private var revealed = true
    @State private var locked = false
    @State private var lastTouch = Date()
    @State private var filePicker = false
    @State private var settings = false
    @State private var error = ""
    @State private var external: URL?
    @State private var selectedSpeed: Float = 1
    @State private var delay = 0
    @State private var retry = 0

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            CanvasVideo(engine: engine).ignoresSafeArea().allowsHitTesting(false)
            Color.clear.contentShape(Rectangle()).onTapGesture {
                lastTouch = Date()
                withAnimation(.easeOut(duration: 0.2)) { revealed.toggle() }
            }
            if !error.isEmpty {
                VStack(spacing: 20) {
                    Image(systemName: "wifi.exclamationmark").font(.largeTitle)
                    Text(error).multilineTextAlignment(.center)
                    Button("Pokušaj ponovno") { engine.stop(); error = ""; retry += 1 }
                        .buttonStyle(.bordered)
                    Button("Promijeni izvor") { dismiss() }
                }.padding(30).background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24))
            } else if revealed || !started {
                controls
            }
        }.statusBarHidden(!revealed).persistentSystemOverlays(revealed ? .visible : .hidden)
            .task(id: retry) { await monitor() }
            .onChange(of: phase) { _, value in
                if value == .background { engine.pause(); save() }
            }
            .onDisappear {
                save()
                engine.stop()
                UIApplication.shared.isIdleTimerDisabled = false
                try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
                if let external { try? FileManager.default.removeItem(at: external) }
            }
            .sheet(isPresented: $settings, onDismiss: { lastTouch = Date() }) { options }
            .fileImporter(isPresented: $filePicker, allowedContentTypes: [.data]) { result in
                guard case .success(let file) = result else { return }
                let access = file.startAccessingSecurityScopedResource()
                defer { if access { file.stopAccessingSecurityScopedResource() } }
                do {
                    let ext = file.pathExtension.lowercased()
                    guard ["srt","vtt","ass","ssa"].contains(ext) else { throw Problem("Odaberi SRT, VTT, ASS ili SSA datoteku.") }
                    let target = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension(ext)
                    try FileManager.default.copyItem(at: file, to: target)
                    guard engine.attach(target) else {
                        try? FileManager.default.removeItem(at: target)
                        throw Problem("Titl nije učitan.")
                    }
                    if let external { try? FileManager.default.removeItem(at: external) }
                    external = target
                } catch { subtitleError = error.localizedDescription }
            }.alert("Titlovi", isPresented: Binding(get: { !subtitleError.isEmpty }, set: { _ in subtitleError = "" })) {
                Button("U redu") { subtitleError = "" }
            } message: { Text(subtitleError) }
    }
    @State private var subtitleError = ""

    private var controls: some View {
        ZStack {
            LinearGradient(colors: [.black.opacity(0.82), .black.opacity(0.1), .black.opacity(0.82)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea().allowsHitTesting(false)
            VStack(spacing: 10) {
                HStack(spacing: 15) {
                    if !locked {
                        Button { dismiss() } label: { Image(systemName: "chevron.down").frame(width: 46,height: 46).background(.thinMaterial, in: Circle()) }.accessibilityLabel("Zatvori")
                        VStack(alignment: .leading) {
                            Text(show.name).font(.headline).lineLimit(1)
                            Text(episode.label).font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Button { locked.toggle(); lastTouch = Date() } label: { Image(systemName: locked ? "lock.fill" : "lock.open").frame(width: 44,height: 44) }.accessibilityLabel("Zaključavanje kontrola")
                    if !locked {
                        Button { settings = true } label: { Image(systemName: "slider.horizontal.3").frame(width: 44,height: 44) }.accessibilityLabel("Titlovi, zvuk i brzina")
                    }
                }
                Spacer()
                if !locked {
                    if !started { ProgressView("Otvaram izvor…").tint(.white) }
                    else {
                        HStack(spacing: 32) {
                            Button { jump(-skip) } label: { Image(systemName: "gobackward.\(skip)").frame(width: 48, height: 48) }.disabled(!canSeek)
                            Button {
                                lastTouch = Date()
                                if playing { engine.pause() } else { engine.play() }
                                playing.toggle()
                            } label: {
                                Image(systemName: playing ? "pause.fill" : "play.fill").frame(width: 74,height: 74)
                                    .foregroundStyle(.black).background(.white, in: Circle())
                            }.accessibilityLabel(playing ? "Pauza" : "Nastavi")
                            Button { jump(skip) } label: { Image(systemName: "goforward.\(skip)").frame(width: 48, height: 48) }.disabled(!canSeek)
                        }.font(.title)
                    }
                }
                Spacer()
                if !locked {
                    if duration > 0 {
                        Slider(value: $position, in: 0...max(1,duration), onEditingChanged: { editing in
                            seeking = editing
                            lastTouch = Date()
                            if !editing { engine.seek(position) }
                        }).disabled(!canSeek)
                        HStack { Text(clock(position)); Spacer(); Text("−" + clock(duration - position)) }
                            .font(.caption.monospacedDigit())
                    } else { Text(clock(position)).font(.caption.monospacedDigit()) }
                }
            }.padding(.horizontal, 22).padding(.vertical, 16)
        }
    }
    private var options: some View {
        NavigationStack {
            List {
                Picker("Brzina", selection: $selectedSpeed) {
                    ForEach([Float(0.5),0.75,1,1.25,1.5,1.75,2], id: \.self) { value in Text("\(value, specifier: "%.3g")×").tag(value) }
                }.onChange(of: selectedSpeed) { _, value in engine.speed = value }
                Section("Zvuk") {
                    let tracks = engine.voices
                    ForEach(tracks.indices, id: \.self) { i in
                        Button { engine.audio = i; settings = false } label: {
                            HStack { Text(tracks[i]); Spacer(); if engine.audio == i { Image(systemName: "checkmark") } }
                        }
                    }
                }
                Section("Titlovi") {
                    let tracks = engine.captions
                    ForEach(tracks.indices, id: \.self) { i in
                        Button { engine.subtitle = i; settings = false } label: {
                            HStack { Text(tracks[i]); Spacer(); if engine.subtitle == i { Image(systemName: "checkmark") } }
                        }
                    }
                    Button("Uvezi iz Datoteka") {
                        settings = false
                        Task { try? await Task.sleep(for: .milliseconds(500)); filePicker = true }
                    }
                    Stepper("Pomak: \(delay) ms",value: $delay,in: -15000...15000,step: 250)
                        .onChange(of: delay) { _, value in engine.offset = value }
                }
            }.navigationTitle("Reprodukcija").navigationBarTitleDisplayMode(.inline)
                .toolbar { Button("Gotovo") { settings = false } }
        }.presentationDetents([.medium,.large]).presentationDragIndicator(.visible)
    }
    private func jump(_ value: Int) {
        lastTouch = Date()
        position = min(duration,max(0,position + Double(value)))
        engine.seek(position)
    }
    private func clock(_ value: Double) -> String {
        let n = Int(max(0,value))
        return n >= 3600 ? String(format: "%d:%02d:%02d",n/3600,n/60%60,n%60) : String(format: "%02d:%02d",n/60,n%60)
    }
    @MainActor private func monitor() async {
        let audio = AVAudioSession.sharedInstance()
        try? audio.setCategory(.playback, mode: .moviePlayback)
        try? audio.setActive(true)
        var options = [":network-caching=1500"]
        if !language.isEmpty { options.append(":sub-language=" + language) }
        let saving = eco || ProcessInfo.processInfo.isLowPowerModeEnabled
        if saving { options.append(":adaptive-maxheight=720") }
        var pending = resume ? library.recent.first(where: { $0.id == episode.id })?.seconds : nil
        started = false
        lastTouch = Date()
        let began = Date()
        var checkpoint = Date()
        engine.open(url, options: options)
        while !Task.isCancelled {
            do { try await Task.sleep(for: .milliseconds(saving ? 900 : 450)) } catch { return }
            if engine.failed || (!started && Date().timeIntervalSince(began) > 40) {
                error = "Izvor nije dostupan ili se ne može otvoriti."
                engine.stop()
                UIApplication.shared.isIdleTimerDisabled = false
                return
            }
            if engine.ended {
                ended = true
                library.complete(show, episode)
                dismiss()
                return
            }
            let active = engine.playing
            if phase == .background && active { engine.pause() }
            if playing != active { playing = active }
            if UIApplication.shared.isIdleTimerDisabled != active { UIApplication.shared.isIdleTimerDisabled = active }
            #if DEBUG && targetEnvironment(simulator)
            if url.isFileURL, engine.seconds > 1, engine.decoded {
                let proof = FileManager.default.temporaryDirectory.appendingPathComponent("VLC-ready")
                if !FileManager.default.fileExists(atPath: proof.path) { try? Data("decoded".utf8).write(to: proof) }
            }
            #endif
            if active && !started { started = true; lastTouch = Date() }
            if !started { continue }
            duration = engine.duration
            canSeek = engine.seekable && duration > 0
            if canSeek, let second = pending {
                if second < duration - 3 { engine.seek(second) }
                pending = nil
            } else if !seeking { position = engine.seconds }
            if active && revealed && !settings && !seeking && Date().timeIntervalSince(lastTouch) >= 4 {
                withAnimation(.easeOut(duration: 0.25)) { revealed = false }
            }
            if Date().timeIntervalSince(checkpoint) >= 30 { save(); checkpoint = Date() }
        }
    }
    private func save() {
        guard resume, !ended, started, position > 5, duration > 0 else { return }
        let entry = Resume(show: show.card, episode: episode, seconds: position, duration: duration)
        library.recent = [entry] + library.recent.filter { $0.id != episode.id }.prefix(39)
    }
}
