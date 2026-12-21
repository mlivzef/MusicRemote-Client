import Foundation
import Combine

struct RemoteTrack: Identifiable, Codable {
    let id: String
    let title: String
    let artist: String?
    let album: String?
    let artwork: String?
    let duration: Double?
    let queueId: String?
}

struct RemotePlaylist: Identifiable, Codable {
    let id: String
    let name: String
    let count: Int?
}

@MainActor
final class LibraryController: ObservableObject {

    @Published var searchResults: [RemoteTrack] = []
    @Published var playlists: [RemotePlaylist] = []
    @Published var playlistTracks: [RemoteTrack] = []
    @Published var queue: [RemoteTrack] = []

    @Published var loading = false
    @Published var errorMessage = ""

    var serverAddress = ""

    private let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 40
        return URLSession(configuration: config)
    }()

    private func request(
        _ path: String,
        method: String = "GET",
        body: [String: Any]? = nil
    ) async throws -> Data {

        var address = serverAddress
            .trimmingCharacters(in: .whitespacesAndNewlines)

        if !address.hasPrefix("http://") &&
           !address.hasPrefix("https://") {
            address = "http://" + address
        }

        guard var components = URLComponents(string: address),
              components.host != nil else {
            throw URLError(.badURL)
        }

        if components.port == nil {
            components.port = 8080
        }

        components.path = ""
        components.query = nil
        components.fragment = nil

        guard let base = components.url,
              let url = URL(string: path, relativeTo: base) else {
            throw URLError(.badURL)
        }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.cachePolicy = .reloadIgnoringLocalCacheData

        if let body = body {
            request.setValue(
                "application/json",
                forHTTPHeaderField: "Content-Type"
            )

            request.httpBody = try JSONSerialization.data(
                withJSONObject: body
            )
        }

        let (data, response) = try await session.data(for: request)

        guard let http = response as? HTTPURLResponse,
              (200...299).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }

        if let json = try? JSONSerialization.jsonObject(
            with: data
        ) as? [String: Any],
           json["success"] as? Bool == false {

            throw NSError(
                domain: "MusicRemoteClient",
                code: 1,
                userInfo: [
                    NSLocalizedDescriptionKey:
                        json["error"] as? String
                        ?? "操作に失敗しました"
                ]
            )
        }

        return data
    }

    private func decodeList<T: Decodable>(
        _ type: T.Type,
        data: Data,
        key: String
    ) throws -> [T] {

        let decoder = JSONDecoder()

        if let direct = try? decoder.decode(
            [T].self,
            from: data
        ) {
            return direct
        }

        guard let json = try JSONSerialization.jsonObject(
            with: data
        ) as? [String: Any],
              let items = json[key] else {
            throw URLError(.cannotParseResponse)
        }

        let listData = try JSONSerialization.data(
            withJSONObject: items
        )

        return try decoder.decode(
            [T].self,
            from: listData
        )
    }

    // MARK: - 楽曲検索

    func search(_ keyword: String) async {

        let term = keyword.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        guard !term.isEmpty else {
            searchResults = []
            return
        }

        loading = true
        errorMessage = ""

        defer {
            loading = false
        }

        do {
            let data = try await request(
                "/search",
                method: "POST",
                body: [
                    "q": term,
                    "keyword": term
                ]
            )

            searchResults = try decodeList(
                RemoteTrack.self,
                data: data,
                key: "songs"
            )

        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func playSong(_ track: RemoteTrack) async {
        await command("/catalog/play/\(track.id)")
    }

    // MARK: - プレイリスト

    func loadPlaylists() async {

        loading = true
        errorMessage = ""

        defer {
            loading = false
        }

        do {
            let data = try await request("/playlists")

            playlists = try decodeList(
                RemotePlaylist.self,
                data: data,
                key: "playlists"
            )

        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func loadPlaylistTracks(_ id: String) async {

        loading = true
        errorMessage = ""
        playlistTracks = []

        defer {
            loading = false
        }

        do {
            let data = try await request(
                "/playlist/\(id)"
            )

            playlistTracks = try decodeList(
                RemoteTrack.self,
                data: data,
                key: "tracks"
            )

        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func playPlaylist(_ id: String) async {
        await command("/playlist/\(id)/play")
    }

    func shufflePlaylist(_ id: String) async {
        await command("/playlist/\(id)/shuffle")
    }

    func playPlaylistTrack(
        _ id: String,
        index: Int
    ) async {
        await command(
            "/playlist/\(id)/track/\(index)"
        )
    }

    // MARK: - 再生キュー

    func loadQueue() async {
        do {
            let data = try await request("/queue")

            queue = try decodeList(
                RemoteTrack.self,
                data: data,
                key: "tracks"
            )

        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func addToQueue(
        _ track: RemoteTrack,
        next: Bool = false
    ) async {

        errorMessage = ""

        do {
            _ = try await request(
                "/queue/add",
                method: "POST",
                body: [
                    "id": track.id,
                    "title": track.title,
                    "artist": track.artist ?? "",
                    "album": track.album ?? "",
                    "artwork": track.artwork ?? "",
                    "duration": track.duration ?? 0,
                    "next": next
                ]
            )

            await loadQueue()

        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func removeFromQueue(_ track: RemoteTrack) async {
        guard let id = track.queueId else { return }

        await command("/queue/remove/\(id)")
        await loadQueue()
    }

    func moveQueue(
        _ track: RemoteTrack,
        direction: String
    ) async {
        guard let id = track.queueId else { return }

        await command(
            "/queue/move/\(id)/\(direction)"
        )

        await loadQueue()
    }

    func clearQueue() async {
        await command("/queue/clear")
        await loadQueue()
    }

    func playQueue() async {
        await command("/queue/play")
        await loadQueue()
    }

    // MARK: - 共通操作

    private func command(_ path: String) async {

        errorMessage = ""

        do {
            _ = try await request(
                path,
                method: "POST"
            )
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
