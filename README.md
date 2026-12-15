# Luma 🌙

Osobna aplikacija za serije za iPhone i iPad s iOS-om 17 ili novijim. SwiftUI, AVKit i Keychain. Bez uključenih videoizvora i bez vlastitog poslužitelja.

[Preuzmi Luma 1.0 za Feather](https://raw.githubusercontent.com/filipkos4/App/ios-build-v1/Luma.ipa) · [GitHub Actions](https://github.com/filipkos4/App/actions/workflows/ipa.yml)

Potvrđena izrada u Xcodeu 16.4 za iPhoneOS, ARM64, oba tipa uređaja. SHA-256 datoteke Luma.ipa za verziju 1.0 je `bfa7655abfeb7f0a9d9175ed6701ea08ec69e0e80f58509f2a373685fbc5cb09`. Izravno preuzeti IPA ne raspakiravaj.

## Nepotpisani IPA

1. Projekt je na GitHubu. Za novu izradu GitHub Actions mora biti omogućen.
2. Nakon pusha otvori **Actions → Luma unsigned IPA**. Postupak se može pokrenuti i preko **Run workflow**.
3. Nakon uspješne izrade preuzmi **Artifacts → Luma-unsigned**. U Datotekama raspakiraj ZIP samo jednom i uvezi **Luma.ipa** u Feather.
4. Odaberi svoj certifikat i odgovarajući provisioning profil, potpiši i instaliraj. Za sljedeće verzije koristi isti Team i Bundle ID radi pristupa Keychainu. Sama nepotpisana datoteka ne može se instalirati.

Lokalno na Macu s Xcodeom 16 ili novijim i XcodeGenom pokreni `bash build.sh`. Za simulator izravno otvori Luma.xcodeproj. Nakon promjene popisa datoteka ili project.yml pokreni `xcodegen generate`.

## Prva uporaba

- U **Postavke → Stremio dodaci** zalijepi pouzdani HTTPS ili stremio:// URL koji završava s /manifest.json. Koristi samo ovlaštene izvore. Konfiguracija u putanji je podržana, parametri iza manifest.json nisu.
- Pretraživanje koristi Cinemetu. Naslovnice koristi iz metapodataka ili s MetaHuba. Dodaci mogu pružiti prvu stranicu kataloga serija bez obaveznih filtara, metapodatke i streamove. Nema prijave u Stremio račun, P2P-a, pretvaranja kodeka, vanjskih titlova, posebnih HTTP zaglavlja ni integracije za DRM licence. Izravni URL nije jamstvo kompatibilnosti. Preporuka je HLS ili MP4 s H.264/HEVC i AAC zvukom.
- Za Simkl registriraj osobnu aplikaciju preko poveznice u postavkama. Unesi **Client ID**, zatraži PIN i potvrdi ga na Simklu. Ne unosi client secret. Token i dodaci spremaju se u Keychain. Slanje povijesti je jednosmjerno za nove dovršene epizode s IMDb ID-om. Nema uvoza ni automatskog ponavljanja neuspjelih slanja. Za ponovni pokušaj označi epizodu nepogledanom pa ponovno pogledanom.
- Lista, položaj i povijest ostaju lokalno. Štednja baterije uključena je prema zadanim postavkama. AVPlayer sam bira dostupnu kvalitetu. Nema automatskih najava ni reprodukcije u pozadini.

## Provjera

Pokreni `swiftc Luma/Services.swift Tests/main.swift -o /tmp/luma-test && /tmp/luma-test` za lokalne primjere protokola. Izrada IPA-a pokreće isti test. Na uređaju provjeri oba smjera rotacije, iPad Split View, povratak nakon zaključavanja, nastavak nakon zatvaranja, promjenu titlova i pojavu dovršene epizode u Simklu. Za usporedbu potrošnje koristi isti HLS izvor i istu svjetlinu uz Instruments Power Profiler.
