import Foundation
import SwiftUI

@MainActor
final class RemoteController: ObservableObject {

    @Published var serverAddress = ""
    @Published var connected = false
    @Published var connectionStatus = "未接続"

    @Published var title = ""
    @Published var artist = ""
    @Published var album = ""

    @Published var playing = false
    @Published var duration: Double = 0
    @Published var position: Double = 0
    @Published var volume: Double = 0

    @Published var shuffle = false
    @Published var repeatMode = "none"
    @Published var artwork: UIImage?

    private var timer: Timer?
    private var refreshing = false

    private let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 5
        config.timeoutIntervalForResource = 10
        return URLSession(configuration: config)
    }()

    private var baseURL: URL? {
        var address = serverAddress
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard !address.isEmpty else { return nil }

        if !address.hasPrefix("http://") &&
           !address.hasPrefix("https://") {
            address = "http://" + address
        }

        guard var components = URLComponents(string: address),
              components.host != nil else {
            return nil
        }

        if components.port == nil {
            components.port = 8080
        }

        components.path = ""
        components.query = nil
        components.fragment = nil

        return components.url
    }

    func connect() async {

        disconnect()

        connectionStatus = "接続中..."

        guard baseURL != nil else {
            connectionStatus = "アドレスが無効です"
            return
        }

        await refreshStatus()

        if connected {
            UserDefaults.standard.set(
                serverAddress,
                forKey: "lastServerAddress"
            )
            startPolling()
        }
    }

    func disconnect() {
        timer?.invalidate()
        timer = nil
        connected = false
        connectionStatus = "未接続"
    }

    func restoreAddress() {
        serverAddress = UserDefaults.standard.string(
            forKey: "lastServerAddress"
        ) ?? ""
    }

    private func request(
        _ path: String,
        method: String = "GET"
    ) async throws -> Data {

        guard let baseURL,
              let url = URL(
                string: path,
                relativeTo: baseURL
              ) else {
            throw URLError(.badURL)
        }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.cachePolicy = .reloadIgnoringLocalCacheData

        let (data, response) = try await session.data(
            for: request
        )

        guard let http = response as? HTTPURLResponse,
              (200...299).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }

        return data
    }

    func refreshStatus() async {

        guard !refreshing else { return }

        refreshing = true
        defer { refreshing = false }

        do {
            let data = try await request("/status")

            guard let json = try JSONSerialization
                .jsonObject(with: data) as? [String: Any] else {
                throw URLError(.cannotParseResponse)
            }

            let newTitle = json["title"] as? String ?? ""
            let newArtist = json["artist"] as? String ?? ""
            let newAlbum = json["album"] as? String ?? ""

            let changed =
                title != newTitle ||
                artist != newArtist ||
                album != newAlbum

            title = newTitle
            artist = newArtist
            album = newAlbum

            playing = json["playing"] as? Bool ?? false
            duration = json["duration"] as? Double ?? 0
            position = json["position"] as? Double ?? 0
            volume = json["volume"] as? Double ?? 0

            shuffle = json["shuffle"] as? Bool ?? false
            repeatMode = json["repeat"] as? String ?? "none"

            connected = true
            connectionStatus = "接続済み"

            if changed || artwork == nil {
                await refreshArtwork()
            }

        } catch {
            connected = false
            connectionStatus = "接続できません"
        }
    }

    func refreshArtwork() async {
        do {
            let data = try await request("/artwork")
            artwork = UIImage(data: data)
        } catch {
            artwork = nil
        }
    }

    private func startPolling() {

        timer?.invalidate()

        timer = Timer.scheduledTimer(
            withTimeInterval: 1,
            repeats: true
        ) { [weak self] _ in

            Task { @MainActor in
                await self?.refreshStatus()
            }
        }
    }

    private func command(_ path: String) async {
        do {
            _ = try await request(path, method: "POST")
            await refreshStatus()
        } catch {
            connectionStatus = "操作に失敗しました"
        }
    }

    func play() async {
        await command("/play")
    }

    func pause() async {
        await command("/pause")
    }

    func togglePlay() async {
        if playing {
            await pause()
        } else {
            await play()
        }
    }

    func next() async {
        await command("/next")
    }

    func previous() async {
        await command("/previous")
    }

    func toggleShuffle() async {
        await command("/shuffle")
    }

    func toggleRepeat() async {
        await command("/repeat")
    }

    func seek(_ seconds: Double) async {
        await command("/seek/\(seconds)")
    }

    func setVolume(_ value: Double) async {
        await command("/volume/\(value)")
    }
}
