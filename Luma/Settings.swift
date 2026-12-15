import SwiftUI

struct SettingsPage: View {
    @EnvironmentObject var library: Library
    @AppStorage("limit") private var limit = 0
    @AppStorage("eco") private var eco = true
    @AppStorage("resume") private var resume = true
    @AppStorage("subtitle") private var subtitle = ""
    @AppStorage("client") private var client = ""
    @State private var address = ""
    @State private var installing = false
    @State private var pairing = false
    @State private var code = ""
    @State private var confirm = false

    var body: some View {
        Form {
            Section {
                Toggle("Štednja baterije", isOn: $eco)
                Picker("HLS protok", selection: $limit) {
                    Text("Automatski").tag(0)
                    ForEach([1200, 2500, 5000, 10000], id: \.self) { Text("\($0) kb/s").tag($0) }
                }
                Toggle("Zapamti položaj", isOn: $resume)
                Picker("Ugrađeni titlovi", selection: $subtitle) {
                    Text("Sustav").tag("")
                    Text("Hrvatski").tag("hr")
                    Text("Engleski").tag("en")
                    Text("Srpski").tag("sr")
                    Text("Bosanski").tag("bs")
                }
            } header: { Text("Reprodukcija") } footer: {
                Text("Štednja ili iOS mod niske potrošnje traži najviše 720p i 2500 kb/s na prilagodljivim HLS izvorima. Dostupni jezici ovise o izvoru.")
            }
            Section {
                ForEach(library.addons) { addon in
                    HStack {
                        Text(addon.manifest.name)
                        Spacer()
                        Button(role: .destructive) {
                            do { try library.update(library.addons.filter { $0.id != addon.id }) }
                            catch { library.notice = error.localizedDescription }
                        } label: { Image(systemName: "trash") }.accessibilityLabel("Ukloni dodatak")
                    }
                }
                SecureField("https://…/manifest.json", text: $address).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                Button(installing ? "Provjeravam…" : "Dodaj dodatak") {
                    installing = true
                    Task {
                        defer { installing = false }
                        do {
                            let addon = try await API.install(address)
                            try library.update(library.addons.filter { $0.id != addon.id } + [addon])
                            address = ""
                        } catch { library.notice = (error as? Problem)?.errorDescription ?? "Ne mogu učitati manifest dodatka." }
                    }
                }.disabled(address.isEmpty || installing)
            } header: { Text("Stremio dodaci") } footer: {
                Text("Dodaj samo pouzdane izvore za koje imaš prava pristupa. Dodaci primaju ID odabrane epizode.")
            }
            Section {
                if library.linked {
                    Label("Povezano sa Simklom", systemImage: "checkmark.circle.fill")
                    Button("Odspoji", role: .destructive) {
                        do { try Vault.save("token", nil); library.linked = false }
                        catch { library.notice = error.localizedDescription }
                    }
                } else {
                    Link("Registriraj osobnu aplikaciju", destination: URL(string: "https://simkl.com/settings/developer/")!)
                    TextField("Simkl Client ID", text: $client).textInputAutocapitalization(.never).autocorrectionDisabled().disabled(pairing)
                    if !code.isEmpty {
                        Text(code).font(.title.monospaced()).textSelection(.enabled)
                        Link("Unesi PIN na Simklu", destination: URL(string: "https://simkl.com/pin/")!)
                    }
                    Button(pairing ? "Odustani" : "Prijavi se PIN-om") { pairing.toggle() }.disabled(client.isEmpty)
                }
            } header: { Text("Simkl") } footer: {
                Text("Po završetku epizode ili ručnom označavanju šalje se zapis u Simkl povijest. Odspajanje uklanja token s uređaja.")
            }
            Section {
                Button("Izbriši lokalnu povijest", role: .destructive) { confirm = true }
            }
        }.navigationTitle("Postavke")
            .confirmationDialog("Izbrisati napredak i pogledane epizode?", isPresented: $confirm) {
                Button("Izbriši", role: .destructive) { library.recent = []; library.watched = [] }
            }
            .task(id: pairing) {
                code = ""
                guard pairing else { return }
                do {
                    let pin: Simkl.Pin = try await API.get(Simkl.pinURL(client))
                    try Task.checkCancellation()
                    code = pin.user_code
                    let end = Date().addingTimeInterval(Double(pin.expires_in))
                    while Date() < end {
                        try await Task.sleep(for: .seconds(max(5, pin.interval)))
                        let result: Simkl.Access = try await API.get(Simkl.pinURL(client, code: pin.user_code))
                        try Task.checkCancellation()
                        if let token = result.access_token, !token.isEmpty {
                            try Vault.save("token", Data(token.utf8))
                            library.linked = true
                            pairing = false
                            return
                        }
                    }
                    throw Problem("PIN je istekao.")
                } catch {
                    if Task.isCancelled { return }
                    pairing = false
                    library.notice = error.localizedDescription
                }
            }
    }
}
