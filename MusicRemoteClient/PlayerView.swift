import SwiftUI

struct PlayerView: View {

    @ObservedObject var remote: RemoteController

    @State private var seekValue: Double = 0
    @State private var volumeValue: Double = 0
    @State private var seeking = false
    @State private var adjustingVolume = false

    private let accent = Color(red: 0.20, green: 0.65, blue: 1.0)
    
    var body: some View {
        GeometryReader { geometry in

            let artworkSize = max(
                80,
                min(
                    geometry.size.width - 48,
                    geometry.size.height - 320,
                    340
                )
            )

            VStack(spacing: 14) {

                Spacer(minLength: 0)

                artworkView
                    .frame(
                        width: artworkSize,
                        height: artworkSize
                    )

                trackInfo

                seekBar

                playbackControls

                volumeControl

                modeControls

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 8)
            .frame(
                maxWidth: .infinity,
                maxHeight: .infinity
            )
        }
        .background(Color.black)
        .onAppear {
            seekValue = remote.position
            volumeValue = remote.volume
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
    }

    // MARK: - アートワーク

    private var artworkView: some View {
        Group {
            if let artwork = remote.artwork {
                Image(uiImage: artwork)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    Color(white: 0.12)

                    Image(systemName: "music.note")
                        .font(.system(size: 64))
                        .foregroundColor(accent)
                }
            }
        }
        .clipShape(
            RoundedRectangle(cornerRadius: 18)
        )
        .shadow(
            color: accent.opacity(0.15),
            radius: 15
        )
    }

    // MARK: - 楽曲情報

    private var trackInfo: some View {
        VStack(alignment: .leading, spacing: 4) {

            Text(
                remote.title.isEmpty
                ? "再生されていません"
                : remote.title
            )
            .font(.title3.bold())
            .lineLimit(1)

            Text(remote.artist)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(accent)
                .lineLimit(1)

            Text(remote.album)
                .font(.caption)
                .foregroundColor(.secondary)
                .lineLimit(1)
        }
        .frame(
            maxWidth: .infinity,
            alignment: .leading
        )
    }

    // MARK: - シークバー

    private var seekBar: some View {
        VStack(spacing: 2) {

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

                Text(
                    "-" + formatTime(
                        max(
                            remote.duration - seekValue,
                            0
                        )
                    )
                )
            }
            .font(.caption2)
            .foregroundColor(.secondary)
            .monospacedDigit()
        }
    }

    // MARK: - 再生操作

    private var playbackControls: some View {
        HStack {

            Spacer()

            Button {
                Task {
                    await remote.previous()
                }
            } label: {
                Image(systemName: "backward.fill")
                    .font(.system(size: 30))
                    .frame(width: 50, height: 50)
            }
            .accessibilityLabel("前の曲")

            Spacer()

            Button {
                Task {
                    await remote.togglePlay()
                }
            } label: {
                Image(
                    systemName: remote.playing
                    ? "pause.fill"
                    : "play.fill"
                )
                .font(.system(size: 42))
                .frame(width: 60, height: 60)
            }
            .accessibilityLabel(
                remote.playing ? "一時停止" : "再生"
            )

            Spacer()

            Button {
                Task {
                    await remote.next()
                }
            } label: {
                Image(systemName: "forward.fill")
                    .font(.system(size: 30))
                    .frame(width: 50, height: 50)
            }
            .accessibilityLabel("次の曲")

            Spacer()
        }
        .foregroundColor(.white)
    }

    // MARK: - 音量

    private var volumeControl: some View {
        HStack(spacing: 10) {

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
                .monospacedDigit()
                .foregroundColor(.secondary)
                .frame(width: 38)
        }
    }

    // MARK: - シャッフル・リピート

    private var modeControls: some View {
        HStack(spacing: 56) {

            Button {
                Task {
                    await remote.toggleShuffle()
                }
            } label: {
                Image(systemName: "shuffle")
                    .font(.system(size: 21))
                    .foregroundColor(
                        remote.shuffle ? accent : .gray
                    )
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("シャッフル")

            Button {
                Task {
                    await remote.toggleRepeat()
                }
            } label: {
                Image(
                    systemName: remote.repeatMode == "one"
                    ? "repeat.1"
                    : "repeat"
                )
                .font(.system(size: 21))
                .foregroundColor(
                    remote.repeatMode == "none"
                    ? .gray : accent
                )
                .frame(width: 44, height: 44)
            }
            .accessibilityLabel("リピート")
        }
    }

    // MARK: - 時間表示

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
