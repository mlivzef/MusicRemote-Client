import SwiftUI

struct QueueView: View {

    @ObservedObject var library: LibraryController

    @State private var showClearAlert = false
    @State private var busy = false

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

            if library.queue.isEmpty {

                Spacer()

                Image(systemName: "list.bullet")
                    .font(.system(size: 50))
                    .foregroundColor(.gray)

                Text("再生キューは空です")
                    .font(.headline)

                Text("検索画面から楽曲を追加できます")
                    .font(.caption)
                    .foregroundColor(.secondary)

                Spacer()

            } else {

                queueControls

                ScrollView {
                    LazyVStack(spacing: 0) {

                        ForEach(
                            Array(library.queue.enumerated()),
                            id: \.offset
                        ) { item in

                            queueRow(
                                item.element,
                                index: item.offset
                            )

                            Divider()
                                .padding(.leading, 80)
                        }
                    }
                }
                .refreshable {
                    await library.loadQueue()
                }
            }
        }
        .background(Color.black)
        .task {
            await library.loadQueue()

            while !Task.isCancelled {

                do {
                    try await Task.sleep(
                        nanoseconds: 2_000_000_000
                    )
                } catch {
                    break
                }

                if !busy {
                    await library.loadQueue()
                }
            }
        }
        .alert(
            "再生キューを消去しますか？",
            isPresented: $showClearAlert
        ) {

            Button("キャンセル", role: .cancel) {}

            Button("すべて消去", role: .destructive) {
                perform {
                    await library.clearQueue()
                }
            }

        } message: {
            Text("追加したすべての楽曲が削除されます。")
        }
    }

    // MARK: - ヘッダー

    private var header: some View {
        HStack {

            VStack(alignment: .leading, spacing: 4) {

                Text("再生キュー")
                    .font(.title2.bold())

                Text("\(library.queue.count)曲")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()

            Button {
                perform {
                    await library.loadQueue()
                }
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.title3)
                    .foregroundColor(accent)
            }
            .disabled(busy)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
    }

    // MARK: - キュー操作

    private var queueControls: some View {
        HStack(spacing: 12) {

            Button {
                perform {
                    await library.playQueue()
                }
            } label: {
                Label(
                    "再生",
                    systemImage: "play.fill"
                )
                .frame(maxWidth: .infinity)
                .padding(14)
                .background(accent)
                .foregroundColor(.white)
                .cornerRadius(12)
            }

            Button {
                showClearAlert = true
            } label: {
                Label(
                    "全消去",
                    systemImage: "trash"
                )
                .frame(maxWidth: .infinity)
                .padding(14)
                .background(Color(white: 0.13))
                .foregroundColor(.red)
                .cornerRadius(12)
            }
        }
        .font(.subheadline.bold())
        .padding(.horizontal, 16)
        .disabled(busy)
    }

    // MARK: - 楽曲一覧

    private func queueRow(
        _ track: RemoteTrack,
        index: Int
    ) -> some View {

        HStack(spacing: 12) {

            Text("\(index + 1)")
                .font(.caption)
                .foregroundColor(.gray)
                .frame(width: 20)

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

                if index == 0 {
                    Text("次に再生")
                        .font(.caption2.bold())
                        .foregroundColor(accent)
                }
            }

            Spacer(minLength: 4)

            Menu {

                Button {
                    perform {
                        await library.moveQueue(
                            track,
                            direction: "up"
                        )
                    }
                } label: {
                    Label(
                        "上へ移動",
                        systemImage: "arrow.up"
                    )
                }
                .disabled(index == 0)

                Button {
                    perform {
                        await library.moveQueue(
                            track,
                            direction: "down"
                        )
                    }
                } label: {
                    Label(
                        "下へ移動",
                        systemImage: "arrow.down"
                    )
                }
                .disabled(
                    index == library.queue.count - 1
                )

                Button(role: .destructive) {
                    perform {
                        await library.removeFromQueue(track)
                    }
                } label: {
                    Label(
                        "キューから削除",
                        systemImage: "trash"
                    )
                }

            } label: {
                Image(systemName: "ellipsis")
                    .font(.title3)
                    .foregroundColor(accent)
                    .frame(width: 44, height: 44)
            }
            .disabled(busy)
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
                    Color(white: 0.13)

                    Image(systemName: "music.note")
                        .foregroundColor(accent)
                }
            }
        }
        .frame(width: 48, height: 48)
        .clipShape(
            RoundedRectangle(cornerRadius: 8)
        )
    }

    // MARK: - 操作処理

    private func perform(
        _ action: @escaping @MainActor () async -> Void
    ) {

        guard !busy else { return }

        busy = true

        Task { @MainActor in
            defer {
                busy = false
            }

            await action()
        }
    }
}
