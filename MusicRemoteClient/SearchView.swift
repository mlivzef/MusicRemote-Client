import SwiftUI

struct SearchView: View {

    @ObservedObject var library: LibraryController

    @State private var keyword = ""
    @State private var searched = false
    @State private var notification = ""

    private let accent = Color(red: 0.20, green: 0.65, blue: 1.0)

    var body: some View {
        VStack(spacing: 12) {

            searchBar

            if !notification.isEmpty {
                Text(notification)
                    .font(.caption)
                    .foregroundColor(.green)
            }

            if !library.errorMessage.isEmpty {
                Text(library.errorMessage)
                    .font(.caption)
                    .foregroundColor(.red)
                    .padding(.horizontal)
            }

            if library.loading {

                Spacer()

                ProgressView("検索中...")
                    .tint(accent)

                Spacer()

            } else if library.searchResults.isEmpty {

                Spacer()

                Image(systemName: "magnifyingglass")
                    .font(.system(size: 48))
                    .foregroundColor(.gray)

                Text(
                    searched
                    ? "楽曲が見つかりませんでした"
                    : "曲名やアーティスト名で検索"
                )
                .font(.subheadline)
                .foregroundColor(.secondary)

                Spacer()

            } else {

                HStack {
                    Text("\(library.searchResults.count)件の楽曲")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    Spacer()
                }
                .padding(.horizontal, 20)

                ScrollView {
                    LazyVStack(spacing: 0) {

                        ForEach(library.searchResults) { track in

                            trackRow(track)

                            Divider()
                                .padding(.leading, 82)
                        }
                    }
                }
                .refreshable {
                    await performSearch()
                }
            }
        }
        .background(Color.black)
    }

    // MARK: - 検索バー

    private var searchBar: some View {
        HStack(spacing: 12) {

            Image(systemName: "magnifyingglass")
                .foregroundColor(.secondary)

            TextField(
                "曲名・アーティスト・アルバム",
                text: $keyword
            )
            .submitLabel(.search)
            .autocorrectionDisabled()
            .onSubmit {
                Task {
                    await performSearch()
                }
            }

            if !keyword.isEmpty {
                Button {
                    keyword = ""
                    searched = false
                    notification = ""
                    library.searchResults = []
                    library.errorMessage = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.gray)
                }
                .disabled(library.loading)
            }

            Button {
                Task {
                    await performSearch()
                }
            } label: {
                Text("検索")
                    .font(.subheadline.bold())
                    .foregroundColor(accent)
            }
            .disabled(
                keyword.trimmingCharacters(
                    in: .whitespacesAndNewlines
                ).isEmpty || library.loading
            )
        }
        .padding(14)
        .background(Color(white: 0.12))
        .cornerRadius(12)
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    // MARK: - 楽曲一覧

    private func trackRow(
        _ track: RemoteTrack
    ) -> some View {

        HStack(spacing: 12) {

            artworkView(track)

            VStack(alignment: .leading, spacing: 4) {

                Text(track.title)
                    .font(.subheadline.weight(.medium))
                    .foregroundColor(.white)
                    .lineLimit(1)

                Text(track.artist ?? "")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(1)

                Text(track.album ?? "")
                    .font(.caption2)
                    .foregroundColor(.gray)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            Menu {

                Button {
                    Task {
                        await library.playSong(track)
                        showResult("再生を開始しました")
                    }
                } label: {
                    Label(
                        "今すぐ再生",
                        systemImage: "play.fill"
                    )
                }

                Button {
                    Task {
                        await library.addToQueue(
                            track,
                            next: true
                        )

                        showResult("次に再生へ追加しました")
                    }
                } label: {
                    Label(
                        "次に再生",
                        systemImage: "text.insert"
                    )
                }

                Button {
                    Task {
                        await library.addToQueue(track)

                        showResult("キューに追加しました")
                    }
                } label: {
                    Label(
                        "キューの末尾に追加",
                        systemImage: "text.append"
                    )
                }

            } label: {
                Image(systemName: "ellipsis")
                    .font(.title3)
                    .foregroundColor(accent)
                    .frame(width: 44, height: 44)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
    }

    // MARK: - アートワーク

    private func artworkView(
        _ track: RemoteTrack
    ) -> some View {

        AsyncImage(
            url: URL(string: track.artwork ?? "")
        ) { phase in

            if let image = phase.image {

                image
                    .resizable()
                    .scaledToFill()

            } else {

                ZStack {
                    Color(white: 0.15)

                    Image(systemName: "music.note")
                        .foregroundColor(accent)
                }
            }
        }
        .frame(width: 54, height: 54)
        .clipShape(
            RoundedRectangle(cornerRadius: 8)
        )
    }

    // MARK: - 検索処理

    private func performSearch() async {

        guard !library.loading else { return }

        let term = keyword.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        guard !term.isEmpty else { return }

        searched = true
        notification = ""

        await library.search(term)
    }

    private func showResult(_ message: String) {

        guard library.errorMessage.isEmpty else {
            notification = ""
            return
        }

        notification = message
    }
}
