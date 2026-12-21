import SwiftUI

struct ContentView: View {

    @StateObject private var remote = RemoteController()
    @StateObject private var discovery = DiscoveryController()
    @StateObject private var library = LibraryController()

    @State private var selectedTab = 0
    @State private var connecting = false
    @State private var initialized = false

    @AppStorage("autoReconnect")
    private var autoReconnect = true

  private let accent = Color(red: 0.20, green: 0.65, blue: 1.0)

    
    var body: some View {
        VStack(spacing: 0) {

            header

            if remote.connected {

                TabView(selection: $selectedTab) {

                    PlayerView(remote: remote)
                        .tabItem {
                            Label(
                                "再生中",
                                systemImage: "play.circle.fill"
                            )
                        }
                        .tag(0)

                    SearchView(library: library)
                        .tabItem {
                            Label(
                                "検索",
                                systemImage: "magnifyingglass"
                            )
                        }
                        .tag(1)

                    LibraryView(library: library)
                        .tabItem {
                            Label(
                                "ライブラリ",
                                systemImage: "music.note.list"
                            )
                        }
                        .tag(2)

                    QueueView(library: library)
                        .tabItem {
                            Label(
                                "キュー",
                                systemImage: "list.bullet"
                            )
                        }
                        .tag(3)
                }
                .tint(accent)

            } else {

                ScrollView {
                    connectionView
                        .padding(24)
                }
            }
        }
        .background(Color.black.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .task {

            guard !initialized else { return }

            initialized = true

            remote.restoreAddress()
            discovery.start()

            if autoReconnect &&
                !remote.serverAddress.isEmpty {

                await connect()
            }
        }
        .onChange(of: remote.connected) { connected in

            if connected {
                library.serverAddress = remote.serverAddress
                discovery.stop()
            } else {
                discovery.start()
            }
        }
    }

    // MARK: - ヘッダー

    private var header: some View {
        HStack {

            VStack(alignment: .leading, spacing: 4) {

                Text("MusicRemote")
                    .font(.title2.bold())

                HStack(spacing: 6) {

                    Circle()
                        .fill(
                            remote.connected
                            ? Color.green
                            : Color.gray
                        )
                        .frame(width: 8, height: 8)

                    Text(remote.connectionStatus)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            Spacer()

            if remote.connected {

                Button {
                    remote.disconnect()
                    selectedTab = 0
                } label: {
                    Image(systemName: "wifi.slash")
                        .font(.title2)
                        .foregroundColor(accent)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("接続解除")
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
    }

    // MARK: - 接続画面

    private var connectionView: some View {
        VStack(spacing: 20) {

            Image(systemName: "music.note.house.fill")
                .font(.system(size: 70))
                .foregroundColor(accent)
                .padding(.vertical, 20)

            Text("サーバーに接続")
                .font(.title2.bold())

            if connecting {

                ProgressView("接続中...")
                    .tint(accent)

            } else {

                Text(discovery.status)
                    .font(.caption)
                    .foregroundColor(.secondary)

                if discovery.searching &&
                    discovery.servers.isEmpty {

                    ProgressView()
                        .tint(accent)
                }
            }

            ForEach(discovery.servers) { server in

                Button {

                    remote.serverAddress = server.url

                    Task {
                        await connect()
                    }

                } label: {

                    HStack(spacing: 14) {

                        Image(systemName: "iphone")
                            .font(.title2)
                            .foregroundColor(accent)

                        VStack(alignment: .leading, spacing: 4) {

                            Text(server.name)
                                .font(.headline)

                            Text(
                                "\(server.address):\(server.port)"
                            )
                            .font(.caption)
                            .foregroundColor(.secondary)
                        }

                        Spacer()

                        Image(systemName: "chevron.right")
                            .foregroundColor(.gray)
                    }
                    .padding()
                    .background(Color(white: 0.12))
                    .cornerRadius(14)
                }
                .foregroundColor(.white)
                .disabled(connecting)
            }

            Button {
                discovery.start()
            } label: {
                Label(
                    "再検索",
                    systemImage: "arrow.clockwise"
                )
                .foregroundColor(accent)
            }
            .disabled(connecting)

            Divider()

            Text("手動接続")
                .font(.headline)

            TextField(
                "192.168.1.100:8080",
                text: $remote.serverAddress
            )
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .keyboardType(.URL)
            .padding()
            .background(Color(white: 0.12))
            .cornerRadius(12)
            .disabled(connecting)
            .onSubmit {
                Task {
                    await connect()
                }
            }

            Button {
                Task {
                    await connect()
                }
            } label: {

                Text(
                    connecting
                    ? "接続中..."
                    : "接続する"
                )
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding()
                .background(accent)
                .foregroundColor(.white)
                .cornerRadius(12)
            }
            .disabled(
                connecting ||
                remote.serverAddress.isEmpty
            )

            Toggle(
                "起動時に自動再接続",
                isOn: $autoReconnect
            )
            .tint(accent)
            .padding()
            .background(Color(white: 0.12))
            .cornerRadius(12)

            Text("MusicRemote Client v0.2.0")
                .font(.caption2)
                .foregroundColor(.gray)
                .padding(.top, 12)
        }
    }

    // MARK: - 接続処理

    private func connect() async {

        guard !connecting else { return }

        connecting = true

        defer {
            connecting = false
        }

        library.searchResults = []
        library.playlists = []
        library.playlistTracks = []
        library.queue = []
        library.errorMessage = ""

        library.serverAddress = remote.serverAddress

        await remote.connect()

        if remote.connected {

            selectedTab = 0
            discovery.stop()

        } else {

            discovery.start()
        }
    }
}
