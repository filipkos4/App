# Luma 2.0

Osobna aplikacija za korejske i kineske serije za iOS i iPadOS 17+. SwiftUI, MobileVLCKit i Keychain. Bez uključenih izvora za streaming ili vlastitog poslužitelja.

[Preuzmi Luma 2.0 za Feather](https://raw.githubusercontent.com/filipkos4/App/ios-build-v2/Luma.ipa) · [GitHub Actions](https://github.com/filipkos4/App/actions/workflows/ipa.yml) · [Arhiva 1.0](https://github.com/filipkos4/App/tree/ios-build-v1)

## Instalacija

Preuzmi IPA, otvori ga u Featheru i potpiši vlastitim certifikatom s odgovarajućim provisioning profilom. Pri nadogradnji koristi isti Team i Bundle ID radi pristupa Keychainu. IPA izravno s poveznice ne treba raspakirati. Artefakt Luma-unsigned iz GitHub Actionsa je ZIP koji treba raspakirati jednom.

## Gledanje

- Otvori zupčanik na početnom zaslonu. U **Stremio dodaci** zalijepi pouzdani HTTPS ili stremio:// URL koji završava s /manifest.json. Koristi samo ovlaštene izvore. Konfiguracija u putanji je podržana, parametri iza manifest.json nisu.
- Povuci naslovnu sliku ulijevo za drugu preporuku. Plus sprema seriju u biblioteku. Odaberi seriju, epizodu i izvor. Slike odabranih preporuka ilustrativne su i generirane za aplikaciju. Pretraga koristi Cinemetu, a rezultati koriste postere iz metapodataka ili s MetaHuba.
- Podržana je prva stranica kataloga serija bez obaveznih filtara, metapodaci i izravni HTTPS streamovi. Nema prijave u Stremio račun, P2P-a, posebnih HTTP zaglavlja ni integracije za DRM licence. Format spremnika i kodeci utječu na reprodukciju.
- Dodir videa prikazuje kontrole. U izborniku reprodukcije promijeni brzinu, zvuk i titlove ili uvezi lokalnu SRT, VTT, SSA ili ASS datoteku. Pomak titla podešava se u koracima od 250 ms. Položaj se sprema za video poznatog trajanja. Štednja baterije usporava osvježavanje kontrola i za podržane prilagodljive izvore traži najviše 720p. Stvarna potrošnja ovisi o uređaju i kodeku.
- Za Simkl registriraj osobnu aplikaciju preko poveznice u postavkama. Unesi **Client ID**, zatraži PIN i potvrdi ga na Simklu. Ne unosi client secret. Token i dodaci spremaju se u Keychain. Slanje povijesti je jednosmjerno za nove dovršene epizode s IMDb ID-om. Nema uvoza ni automatskog ponavljanja neuspjelih slanja. Za ponovni pokušaj označi epizodu nepogledanom pa ponovno pogledanom.

## Razvoj i provjera

Na Macu otvori Luma.xcodeproj. Xcode će preuzeti paket MobileVLCKit. Za novu nepotpisanu izradu pokreni `bash build.sh` s Xcodeom i XcodeGenom. Nakon promjene popisa datoteka ili project.yml pokreni `xcodegen generate`. GitHub Actions pokreće provjere, gradi IPA i pokreće simulatore. Otvori **Actions → Luma unsigned IPA → Run workflow** za ručnu izradu. Na fizičkom uređaju provjeri potpisivanje, stvarne izvore, Simkl, zvuk i potrošnju baterije.

`swiftc Luma/Services.swift Tests/main.swift -o /tmp/luma-test && /tmp/luma-test` provjerava lokalne primjere protokola. `bash screenshots.sh` na Macu koristi simulator, snima iPhone i iPad i provjerava prikazuje li VLC lokalni testni MKV. Sintetički uzorak u Tests napravljen je alatom FFmpeg i nije dio IPA-a.

## Licence

MobileVLCKit 3.7.3 © Pierre d'Herbemont i VideoLAN, [LGPL 2.1 ili novija](Licenses/MobileVLCKit.txt). [Izvorni kod VLCKita](https://code.videolan.org/videolan/VLCKit) · [Swift paket](https://github.com/MobileVLCKit-SPM/MobileVLCKit-SPM/tree/07cd8b5510b95d8d0ff559966139df3deb1fad2d). Za povezivanje izmijenjene biblioteke zamijeni ovisnost u project.yml i ponovno izgradi aplikaciju.
