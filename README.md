# Luma 🌙

Osobna aplikacija za serije za iPhone i iPad s iOS-om 17 ili novijim. SwiftUI, AVKit i Keychain. Bez uključenih videoizvora i bez vlastitog poslužitelja.

## Nepotpisani IPA

1. Prenesi projekt u svoj repozitorij na GitHubu, uključujući skrivenu mapu `.github`. Za privatnu aplikaciju koristi privatni repozitorij. GitHub Actions mora biti omogućen. Izrada na macOS-u može trošiti plaćene minute.
2. Nakon pusha otvori **Actions → Luma unsigned IPA**. Postupak se može pokrenuti i preko **Run workflow**.
3. Nakon uspješne izrade preuzmi **Artifacts → Luma-unsigned**. U Datotekama raspakiraj ZIP samo jednom i uvezi **Luma.ipa** u Feather.
4. Odaberi svoj certifikat i odgovarajući provisioning profil, potpiši i instaliraj. Za sljedeće verzije koristi isti Team i Bundle ID radi pristupa Keychainu. Sama nepotpisana datoteka ne može se instalirati.

Lokalno na Macu s Xcodeom 16 ili novijim i XcodeGenom pokreni `bash build.sh`. Za simulator pokreni `xcodegen generate` i otvori Luma.xcodeproj.

## Prva uporaba

- U **Postavke → Stremio dodaci** zalijepi pouzdani HTTPS ili stremio:// URL koji završava s /manifest.json. Koristi samo ovlaštene izvore. Konfiguracija u putanji je podržana, parametri iza manifest.json nisu.
- Pretraživanje koristi Cinemetu. Naslovnice koristi iz metapodataka ili s MetaHuba. Dodaci mogu pružiti prvu stranicu kataloga serija bez obaveznih filtara, metapodatke i streamove. Nema prijave u Stremio račun, P2P-a, pretvaranja kodeka, vanjskih titlova, posebnih HTTP zaglavlja ni integracije za DRM licence. Izravni URL nije jamstvo kompatibilnosti. Preporuka je HLS ili MP4 s H.264/HEVC i AAC zvukom.
- Za Simkl registriraj osobnu aplikaciju preko poveznice u postavkama. Unesi **Client ID**, zatraži PIN i potvrdi ga na Simklu. Ne unosi client secret. Token i dodaci spremaju se u Keychain. Slanje povijesti je jednosmjerno za nove dovršene epizode s IMDb ID-om. Nema uvoza ni automatskog ponavljanja neuspjelih slanja. Za ponovni pokušaj označi epizodu nepogledanom pa ponovno pogledanom.
- Lista, položaj i povijest ostaju lokalno. Štednja baterije uključena je prema zadanim postavkama. AVPlayer sam bira dostupnu kvalitetu. Nema automatskih najava ni reprodukcije u pozadini.

## Provjera

Pokreni `swiftc Luma/Services.swift Tests/main.swift -o /tmp/luma-test && /tmp/luma-test` za lokalne primjere protokola. Izrada IPA-a pokreće isti test. Na uređaju provjeri oba smjera rotacije, iPad Split View, povratak nakon zaključavanja, nastavak nakon zatvaranja, promjenu titlova i pojavu dovršene epizode u Simklu. Za usporedbu potrošnje koristi isti HLS izvor i istu svjetlinu uz Instruments Power Profiler.
