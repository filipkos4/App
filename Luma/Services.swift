import Foundation
#if canImport(Security)
import Security
#else
import FoundationNetworking
#endif

struct Episode: Codable, Identifiable {
    let id: String
    let title: String?
    let season, episode: Int?
    var label: String { "S\(season ?? 1) · E\(episode ?? 1)" }
}
struct Show: Codable, Identifiable {
    let id, name: String
    var poster, background, description: String?
    var videos: [Episode]?
    var provider: URL?
    var card: Show {
        var copy = self
        copy.videos = nil
        copy.provider = nil
        return copy
    }
}
struct Catalog: Codable {
    let type, id: String
    let name: String?
    struct Extra: Codable { let name: String; let isRequired: Bool? }
    var extra: [Extra]?
    var extraRequired: [String]?
    var title: String { name ?? id }
    var isSearch: Bool {
        (extra ?? []).contains { $0.name == "search" } || (extraRequired ?? []).contains("search") || title.lowercased().contains("search")
    }
    var browsable: Bool {
        guard type == "series", (extraRequired ?? []).isEmpty,
              !(extra ?? []).contains(where: { $0.isRequired == true }) else { return false }
        let text = title.lowercased()
        return !["search","calendar","more like this","recommendations for","similar to"].contains { text.contains($0) }
    }
    var displayTitle: String {
        switch title.lowercased() {
        case "seasonal chinese dramas": return "Kina ove sezone"
        case "chinese dramas (2025-forever)": return "Kineske drame od 2025."
        case "latest chinese drama": return "Novo iz Kine"
        case "latest korean shows aired": return "Nove epizode iz Koreje"
        case "korean dramas (2025-forever)": return "Korejske drame od 2025."
        default: return title
        }
    }
}
struct Manifest: Codable {
    let name: String
    let catalogs: [Catalog]?
}
struct Addon: Codable, Identifiable {
    let id: URL
    let manifest: Manifest
}
struct Stream: Decodable {
    let url, name, title, description: String?
    struct Hints: Decodable { let proxyHeaders: [String: [String: String]]? }
    let behaviorHints: Hints?
}
struct Source: Identifiable {
    let id: URL
    let name, detail: String
}
struct Problem: LocalizedError {
    let errorDescription: String?
    init(_ text: String) { errorDescription = text }
}

enum API {
    static let cinema = URL(string: "https://v3-cinemeta.strem.io")!
    static func secure(_ text: String?) -> URL? {
        guard let text, let url = URL(string: text), url.scheme == "https",
              url.host != nil, url.user == nil, url.password == nil else { return nil }
        return url
    }
    static func get<T: Decodable>(_ url: URL) async throws -> T {
        try await send(URLRequest(url: url, timeoutInterval: 15))
    }
    static func send<T: Decodable>(_ request: URLRequest) async throws -> T {
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.url?.scheme == "https",
              (200..<300).contains(http.statusCode) else { throw Problem("Poslužitelj nije prihvatio zahtjev.") }
        return try JSONDecoder().decode(T.self, from: data)
    }
    static func install(_ input: String) async throws -> Addon {
        let value = input.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "stremio://", with: "https://", options: .anchored)
        guard let url = secure(value), url.lastPathComponent == "manifest.json",
              url.query == nil, url.fragment == nil else { throw Problem("Unesi HTTPS adresu koja završava s /manifest.json.") }
        let manifest: Manifest = try await get(url)
        return Addon(id: url.deletingLastPathComponent(), manifest: manifest)
    }
    static func path(_ base: URL, _ parts: String...) throws -> URL {
        guard var c = URLComponents(url: base, resolvingAgainstBaseURL: false) else { throw URLError(.badURL) }
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-._~:"))
        for part in parts {
            guard !part.isEmpty, part != ".", part != "..", let encoded = part.addingPercentEncoding(withAllowedCharacters: allowed) else { throw URLError(.badURL) }
            if !c.percentEncodedPath.hasSuffix("/") { c.percentEncodedPath += "/" }
            c.percentEncodedPath += encoded
        }
        c.percentEncodedPath += ".json"
        guard let url = c.url else { throw URLError(.badURL) }
        return url
    }
    struct ListResponse: Decodable {
        let metas: [Show]
        private struct Entry: Decodable {
            let item: Show?
            init(from decoder: Decoder) throws { item = try? Show(from: decoder) }
        }
        private enum CodingKeys: String, CodingKey { case metas }
        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            var seen = Set<String>()
            metas = try container.decode([Entry].self, forKey: .metas).compactMap(\.item).filter {
                !$0.id.isEmpty && !$0.name.isEmpty && seen.insert($0.id).inserted
            }
        }
    }
    struct MetaResponse: Decodable { let meta: Show }
    struct Streams: Decodable { let streams: [Stream] }
    static func catalog(_ base: URL, id: String, search: String? = nil) async throws -> [Show] {
        var url = try path(base, "catalog", "series", id)
        if let search {
            guard let query = search.addingPercentEncoding(withAllowedCharacters: .alphanumerics),
                  let target = URL(string: url.deletingPathExtension().absoluteString + "/search=" + query + ".json") else { throw URLError(.badURL) }
            url = target
        }
        let list: ListResponse = try await get(url)
        return list.metas.map { item in
            var copy = item
            copy.provider = base
            return copy
        }
    }
    static func meta(_ id: String, base: URL = cinema) async throws -> Show {
        let response: MetaResponse = try await get(path(base, "meta", "series", id))
        return response.meta
    }
    static func details(_ show: Show, base: URL = cinema) async throws -> Show {
        let value = try await meta(show.id, base: base)
        // Verify curated titles before using their episode IDs.
        guard base == cinema, show.provider == nil, show.poster == nil,
              value.name.caseInsensitiveCompare(show.name) != .orderedSame else { return value }
        let results = try await catalog(cinema, id: "top", search: show.name)
        guard let match = results.first(where: { $0.name.caseInsensitiveCompare(show.name) == .orderedSame }) else {
            throw Problem("Naslov nije pronađen.")
        }
        return try await meta(match.id)
    }
    static func streams(_ addons: [Addon], episode: Episode) async -> [Source] {
        await withTaskGroup(of: [Source].self) { group in
            for addon in addons {
                group.addTask {
                    guard let result: Streams = try? await get(path(addon.id, "stream", "series", episode.id)) else { return [] }
                    return result.streams.compactMap { s in
                        guard let url = secure(s.url), s.behaviorHints?.proxyHeaders == nil else { return nil }
                        return Source(id: url, name: s.name ?? addon.manifest.name, detail: s.description ?? s.title ?? url.host ?? "")
                    }
                }
            }
            var seen = Set<URL>()
            var all = [Source]()
            for await values in group { all += values.filter { seen.insert($0.id).inserted } }
            return all
        }
    }
}

#if canImport(Security)
enum Vault {
    static func query(_ key: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "Luma",
         kSecAttrAccount as String: key]
    }
    static func read(_ key: String) -> Data? {
        var q = query(key)
        q[kSecReturnData as String] = true
        var item: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &item) == errSecSuccess else { return nil }
        return item as? Data
    }
    static func save(_ key: String, _ data: Data?) throws {
        var q = query(key)
        let status: OSStatus
        if let data {
            let fields: [String: Any] = [kSecValueData as String: data,
                kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly]
            let result = SecItemUpdate(q as CFDictionary, fields as CFDictionary)
            q.merge(fields) { _, new in new }
            status = result == errSecItemNotFound ? SecItemAdd(q as CFDictionary, nil) : result
        } else {
            let result = SecItemDelete(q as CFDictionary)
            status = result == errSecItemNotFound ? errSecSuccess : result
        }
        guard status == errSecSuccess else { throw Problem("Provjeri Keychain ovlasti kod potpisivanja.") }
    }
}

#endif

enum Simkl {
    struct Pin: Decodable { let user_code: String; let interval, expires_in: Int }
    struct Access: Decodable { let access_token, message: String? }
    static func pinURL(_ client: String, code: String? = nil) throws -> URL {
        var c = URLComponents(string: "https://api.simkl.com/oauth/pin")!
        if let code { c.path += "/" + code }
        c.queryItems = [URLQueryItem(name: "client_id", value: client)]
        guard let url = c.url else { throw URLError(.badURL) }
        return url
    }
    struct Result: Decodable {
        struct Count: Decodable { let episodes: Int? }
        let added: Count?
    }
    static func watched(_ show: Show, episode: Episode, client: String, token: Data) async throws {
        guard show.id.hasPrefix("tt"), let season = episode.season, let number = episode.episode else {
            throw Problem("Simkl treba IMDb ID i broj epizode.")
        }
        var request = URLRequest(url: URL(string: "https://api.simkl.com/sync/history")!)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(client, forHTTPHeaderField: "simkl-api-key")
        request.setValue("Bearer " + String(decoding: token, as: UTF8.self), forHTTPHeaderField: "Authorization")
        let entry: [String: Any] = ["ids": ["imdb": show.id], "seasons": [["number": season, "episodes": [["number": number]]]]]
        request.httpBody = try JSONSerialization.data(withJSONObject: ["shows": [entry]])
        let result: Result = try await API.send(request)
        guard (result.added?.episodes ?? 0) > 0 else { throw Problem("Simkl nije potvrdio dodavanje. Epizoda možda već postoji.") }
    }
}
