import SwiftUI

struct SettingsPage: View {
    @EnvironmentObject var library: Library
    @AppStorage("skip") private var skip = 10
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
                Image("Moon").resizable().scaledToFill().frame(height: 144)
                    .overlay(LinearGradient(colors: [.clear,.black.opacity(0.9)], startPoint: .top, endPoint: .bottom))
                    .overlay(alignment: .bottomLeading) {
                        VStack(alignment: .leading) {
                            Text("luma").font(.system(size: 32, weight: .heavy, design: .rounded)).tracking(-1.7)
                            Text("2.1    •    MobileVLCKit").font(.caption.weight(.medium))
                        }.padding()
                    }.clipped().listRowInsets(EdgeInsets())
            }

            Section {
                Toggle("Štednja baterije", isOn: $eco)
                Picker("Premotavanje", selection: $skip) {
                    ForEach([10,15,30], id: \.self) { Text("\($0) sekundi").tag($0) }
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
                Text("Štednja smanjuje učestalost osvježavanja kontrola i traži do 720p na podržanim prilagodljivim izvorima. Vanjske titlove dodaj tijekom gledanja.")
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
        }.scrollContentBackground(.hidden).background(Color.night).tint(.blue).navigationTitle("Postavke")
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
