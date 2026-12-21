import SwiftUI

struct ContentView: View {

    @StateObject private var remote = RemoteController()
    @StateObject private var discovery = DiscoveryController()

    @State private var seekValue: Double = 0
    @State private var volumeValue: Double = 0
    @State private var seeking = false
    @State private var adjustingVolume = false

    private let accent = Color.pink

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {

                header

                if remote.connected {
                    artworkView
                    trackInfo
                    seekBar
                    playbackControls
                    volumeControl
                    modeControls
                } else {
                    connectionView
                }

                Text("MusicRemote Client v0.1.0")
                    .font(.caption2)
                    .foregroundColor(.gray)
                    .padding(.top, 12)
            }
            .padding(24)
        }
        .background(Color.black.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .onAppear {
            remote.restoreAddress()
            discovery.start()
        }
        .onChange(of: remote.position) { value in
            if !seeking {
                seekValue = value
            }
        }
        .onChange(of: remote.volume) { value in
            if !adjustingVolume {
                volumeValue = value
            }
        }
        .onChange(of: remote.connected) { connected in
            if connected {
                seekValue = remote.position
                volumeValue = remote.volume
            }
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 5) {

                Text("MusicRemote")
                    .font(.title2.bold())

                HStack(spacing: 6) {
                    Circle()
                        .fill(remote.connected ? Color.green : Color.gray)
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
                    discovery.start()
                } label: {
                    Image(systemName: "wifi.slash")
                        .font(.title2)
                        .foregroundColor(accent)
                }
            }
        }
    }

    private var artworkView: some View {
        Group {
            if let artwork = remote.artwork {
                Image(uiImage: artwork)
                    .resizable()
                    .scaledToFit()
            } else {
                ZStack {
                    Color(white: 0.12)

                    Image(systemName: "music.note")
                        .font(.system(size: 80))
                        .foregroundColor(accent)
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: 340)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .shadow(color: accent.opacity(0.15), radius: 20)
    }

    private var trackInfo: some View {
        VStack(alignment: .leading, spacing: 6) {

            Text(remote.title.isEmpty ? "再生されていません" : remote.title)
                .font(.title2.bold())
                .lineLimit(2)

            Text(remote.artist)
                .font(.headline)
                .foregroundColor(accent)

            Text(remote.album)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var seekBar: some View {
        VStack(spacing: 4) {

            Slider(
                value: $seekValue,
                in: 0...max(remote.duration, 1),
                onEditingChanged: { editing in

                    seeking = editing

                    if !editing {
                        let value = seekValue

                        Task {
                            await remote.seek(value)
                        }
                    }
                }
            )
            .tint(accent)
            .disabled(remote.duration <= 0)

            HStack {
                Text(formatTime(seekValue))

                Spacer()

                Text("-" + formatTime(
                    max(remote.duration - seekValue, 0)
                ))
            }
            .font(.caption)
            .foregroundColor(.secondary)
        }
    }

    private var playbackControls: some View {
        HStack(spacing: 45) {

            Button {
                Task {
                    await remote.previous()
                }
            } label: {
                Image(systemName: "backward.fill")
                    .font(.system(size: 32))
            }

            Button {
                Task {
                    await remote.togglePlay()
                }
            } label: {
                Image(systemName: remote.playing
                      ? "pause.fill"
                      : "play.fill")
                    .font(.system(size: 42))
                    .frame(width: 65, height: 65)
            }

            Button {
                Task {
                    await remote.next()
                }
            } label: {
                Image(systemName: "forward.fill")
                    .font(.system(size: 32))
            }
        }
        .foregroundColor(.white)
        .padding(.vertical, 8)
    }

    private var volumeControl: some View {
        HStack(spacing: 12) {

            Image(systemName: "speaker.fill")
                .foregroundColor(.secondary)

            Slider(
                value: $volumeValue,
                in: 0...1,
                onEditingChanged: { editing in

                    adjustingVolume = editing

                    if !editing {
                        let value = volumeValue

                        Task {
                            await remote.setVolume(value)
                        }
                    }
                }
            )
            .tint(accent)

            Image(systemName: "speaker.wave.3.fill")
                .foregroundColor(.secondary)

            Text("\(Int(volumeValue * 100))%")
                .font(.caption)
                .foregroundColor(.secondary)
                .frame(width: 40)
        }
    }

    private var modeControls: some View {
        HStack(spacing: 50) {

            Button {
                Task {
                    await remote.toggleShuffle()
                }
            } label: {
                Image(systemName: "shuffle")
                    .font(.title2)
                    .foregroundColor(
                        remote.shuffle ? accent : .gray
                    )
            }

            Button {
                Task {
                    await remote.toggleRepeat()
                }
            } label: {
                Image(systemName: remote.repeatMode == "one"
                      ? "repeat.1"
                      : "repeat")
                    .font(.title2)
                    .foregroundColor(
                        remote.repeatMode == "none"
                        ? .gray : accent
                    )
            }
        }
    }

    private var connectionView: some View {
        VStack(spacing: 20) {

            Image(systemName: "music.note.house.fill")
                .font(.system(size: 70))
                .foregroundColor(accent)
                .padding(.vertical, 20)

            Text("サーバーに接続")
                .font(.title2.bold())

            Text(discovery.status)
                .font(.caption)
                .foregroundColor(.secondary)

            if discovery.searching {
                ProgressView()
                    .tint(accent)
            }

            ForEach(discovery.servers) { server in
                Button {
                    remote.serverAddress = server.url

                    Task {
                        await remote.connect()
                    }
                } label: {
                    HStack {

                        Image(systemName: "iphone")
                            .font(.title2)

                        VStack(alignment: .leading) {
                            Text(server.name)
                                .font(.headline)

                            Text(server.address)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }

                        Spacer()

                        Image(systemName: "chevron.right")
                    }
                    .padding()
                    .background(Color(white: 0.12))
                    .cornerRadius(14)
                }
                .foregroundColor(.white)
            }

            Button {
                discovery.start()
            } label: {
                Label("再検索", systemImage: "arrow.clockwise")
                    .foregroundColor(accent)
            }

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

            Button {
                Task {
                    await remote.connect()
                }
            } label: {
                Text("接続する")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(accent)
                    .foregroundColor(.white)
                    .cornerRadius(12)
            }
        }
    }

    private func formatTime(_ seconds: Double) -> String {
        guard seconds.isFinite else {
            return "0:00"
        }

        let total = Int(max(seconds, 0))

        return String(
            format: "%d:%02d",
            total / 60,
            total % 60
        )
    }
}
