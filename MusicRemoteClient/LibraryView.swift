import SwiftUI

struct LibraryView: View {

    @ObservedObject var library: LibraryController

    @State private var selectedPlaylist: RemotePlaylist?

    private let accent = Color(red: 0.20, green: 0.65, blue: 1.0)

    var body: some View {
        VStack(spacing: 12) {

            header

            if !library.errorMessage.isEmpty {
                Text(library.errorMessage)
                    .font(.caption)
                    .foregroundColor(.red)
                    .padding(.horizontal)
            }

            if library.loading {

                Spacer()

                ProgressView("読み込み中...")
                    .tint(accent)

                Spacer()

            } else if let playlist = selectedPlaylist {

                playlistDetail(playlist)

            } else {

                playlistList
            }
        }
        .background(Color.black)
        .task {
            if selectedPlaylist == nil {
                await library.loadPlaylists()
            }
        }
    }

    // MARK: - ヘッダー

    private var header: some View {
        HStack {

            if selectedPlaylist != nil {
                Button {
                    selectedPlaylist = nil
                    library.errorMessage = ""
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.title3.bold())
                        .foregroundColor(accent)
                }
                .disabled(library.loading)
            }

            Text(selectedPlaylist?.name ?? "ライブラリ")
                .font(.title2.bold())
                .lineLimit(1)

            Spacer()

            Button {
                Task {
                    if let playlist = selectedPlaylist {
                        await library.loadPlaylistTracks(
                            playlist.id
                        )
                    } else {
                        await library.loadPlaylists()
                    }
                }
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.title3)
                    .foregroundColor(accent)
            }
            .disabled(library.loading)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
    }

    // MARK: - プレイリスト一覧

    private var playlistList: some View {
        Group {

            if library.playlists.isEmpty {

                VStack(spacing: 16) {

                    Spacer()

                    Image(systemName: "music.note.list")
                        .font(.system(size: 50))
                        .foregroundColor(.gray)

                    Text("プレイリストがありません")
                        .foregroundColor(.secondary)

                    Spacer()
                }

            } else {

                ScrollView {
                    LazyVStack(spacing: 0) {

                        ForEach(library.playlists) { playlist in

                            Button {
                                selectedPlaylist = playlist

                                Task {
                                    await library.loadPlaylistTracks(
                                        playlist.id
                                    )
                                }
                            } label: {

                                playlistRow(playlist)
                            }
                            .buttonStyle(.plain)

                            Divider()
                                .padding(.leading, 86)
                        }
                    }
                }
                .refreshable {
                    await library.loadPlaylists()
                }
            }
        }
    }

    private func playlistRow(
        _ playlist: RemotePlaylist
    ) -> some View {

        HStack(spacing: 14) {

            ZStack {
                Color(white: 0.13)

                Image(systemName: "music.note.list")
                    .font(.title2)
                    .foregroundColor(accent)
            }
            .frame(width: 58, height: 58)
            .cornerRadius(10)

            VStack(alignment: .leading, spacing: 5) {

                Text(playlist.name)
                    .font(.headline)
                    .foregroundColor(.white)
                    .lineLimit(1)

                if let count = playlist.count {
                    Text("\(count)曲")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.caption.bold())
                .foregroundColor(.gray)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    // MARK: - プレイリスト詳細

    private func playlistDetail(
        _ playlist: RemotePlaylist
    ) -> some View {

        VStack(spacing: 16) {

            HStack(spacing: 12) {

                Button {
                    Task {
                        await library.playPlaylist(
                            playlist.id
                        )
                    }
                } label: {
                    Label("再生", systemImage: "play.fill")
                        .frame(maxWidth: .infinity)
                        .padding(14)
                        .background(Color(white: 0.13))
                        .foregroundColor(accent)
                        .cornerRadius(12)
                }

                Button {
                    Task {
                        await library.shufflePlaylist(
                            playlist.id
                        )
                    }
                } label: {
                    Label(
                        "シャッフル",
                        systemImage: "shuffle"
                    )
                    .frame(maxWidth: .infinity)
                    .padding(14)
                    .background(Color(white: 0.13))
                    .foregroundColor(accent)
                    .cornerRadius(12)
                }
            }
            .font(.subheadline.bold())
            .padding(.horizontal, 16)

            HStack {

                Text("\(library.playlistTracks.count)曲")
                    .font(.caption)
                    .foregroundColor(.secondary)

                Spacer()
            }
            .padding(.horizontal, 20)

            if library.playlistTracks.isEmpty {

                Spacer()

                Text("楽曲がありません")
                    .foregroundColor(.secondary)

                Spacer()

            } else {

                ScrollView {
                    LazyVStack(spacing: 0) {

                        ForEach(
                            Array(
                                library.playlistTracks.enumerated()
                            ),
                            id: \.offset
                        ) { item in

                            Button {
                                Task {
                                    await library.playPlaylistTrack(
                                        playlist.id,
                                        index: item.offset
                                    )
                                }
                            } label: {
                                trackRow(
                                    item.element,
                                    index: item.offset
                                )
                            }
                            .buttonStyle(.plain)

                            Divider()
                                .padding(.leading, 76)
                        }
                    }
                }
                .refreshable {
                    await library.loadPlaylistTracks(
                        playlist.id
                    )
                }
            }
        }
    }

    // MARK: - 楽曲一覧

    private func trackRow(
        _ track: RemoteTrack,
        index: Int
    ) -> some View {

        HStack(spacing: 12) {

            Text("\(index + 1)")
                .font(.caption)
                .foregroundColor(.gray)
                .frame(width: 22)

            ZStack {
                Color(white: 0.13)

                Image(systemName: "music.note")
                    .foregroundColor(accent)
            }
            .frame(width: 44, height: 44)
            .cornerRadius(7)

            VStack(alignment: .leading, spacing: 4) {

                Text(track.title)
                    .font(.subheadline.weight(.medium))
                    .foregroundColor(.white)
                    .lineLimit(1)

                Text(track.artist ?? "")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            Text(formatTime(track.duration ?? 0))
                .font(.caption)
                .foregroundColor(.gray)

            Image(systemName: "play.fill")
                .font(.caption)
                .foregroundColor(accent)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    private func formatTime(
        _ seconds: Double
    ) -> String {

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
