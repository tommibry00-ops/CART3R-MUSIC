import AVFoundation
import MediaPlayer
import SwiftUI
import UniformTypeIdentifiers
import UIKit

struct Track: Identifiable, Codable, Equatable {
    var id: UUID
    var filename: String
    var title: String
    var artist: String

    var url: URL { MusicLibrary.musicFolder.appendingPathComponent(filename) }
}

@MainActor
final class MusicLibrary: ObservableObject {
    static let musicFolder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("Music", isDirectory: true)
    private static let libraryFile = musicFolder.appendingPathComponent("library.json")

    @Published private(set) var tracks: [Track] = []
    @Published var currentTrack: Track?
    @Published var isPlaying = false
    @Published var shuffle = false
    @Published var repeatTrack = false
    @Published var progress: Double = 0
    @Published var duration: Double = 0
    @Published var artworkData: Data?
    @Published var playlists: [String: [UUID]] = [:]

    private var player: AVPlayer?
    private var timer: Timer?
    private var queue: [Track] = []
    private var queueIndex = 0

    init() {
        try? FileManager.default.createDirectory(at: Self.musicFolder, withIntermediateDirectories: true)
        loadLibrary()
        configureAudioSession()
        configureRemoteCommands()
        NotificationCenter.default.addObserver(self, selector: #selector(itemEnded), name: .AVPlayerItemDidPlayToEndTime, object: nil)
    }

    func importFiles(_ urls: [URL]) {
        for source in urls {
            let access = source.startAccessingSecurityScopedResource()
            defer { if access { source.stopAccessingSecurityScopedResource() } }
            let filename = UUID().uuidString + "." + source.pathExtension
            let destination = Self.musicFolder.appendingPathComponent(filename)
            do {
                try FileManager.default.copyItem(at: source, to: destination)
                let asset = AVURLAsset(url: destination)
                let title = asset.commonMetadata.first { $0.commonKey?.rawValue == "title" }?.stringValue
                    ?? source.deletingPathExtension().lastPathComponent
                let artist = asset.commonMetadata.first { $0.commonKey?.rawValue == "artist" }?.stringValue ?? "Unknown artist"
                tracks.append(Track(id: UUID(), filename: filename, title: title, artist: artist))
            } catch { print("Could not import audio file: \(error)") }
        }
        saveLibrary()
    }

    func play(_ track: Track, from list: [Track]? = nil) {
        queue = list ?? tracks
        queueIndex = queue.firstIndex(of: track) ?? 0
        startCurrent()
    }

    func togglePlayback() {
        guard let player else {
            if let first = tracks.first { play(first) }
            return
        }
        if isPlaying { player.pause() } else { player.play() }
        isPlaying.toggle()
    }

    func next() {
        guard !queue.isEmpty else { return }
        if shuffle { queueIndex = Int.random(in: queue.indices) }
        else { queueIndex = (queueIndex + 1) % queue.count }
        startCurrent()
    }

    func previous() {
        guard !queue.isEmpty else { return }
        if progress > 3 { seek(to: 0) }
        else { queueIndex = (queueIndex - 1 + queue.count) % queue.count; startCurrent() }
    }

    func seek(to value: Double) {
        guard duration.isFinite else { return }
        player?.seek(to: CMTime(seconds: value * duration, preferredTimescale: 600))
        progress = value
    }

    func createPlaylist(named name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, playlists[trimmed] == nil else { return }
        playlists[trimmed] = []
        saveLibrary()
    }

    func add(_ track: Track, to playlist: String) {
        guard playlists[playlist] != nil, playlists[playlist]?.contains(track.id) == false else { return }
        playlists[playlist, default: []].append(track.id)
        saveLibrary()
    }

    func tracks(in playlist: String) -> [Track] {
        let ids = playlists[playlist] ?? []
        return ids.compactMap { id in tracks.first { $0.id == id } }
    }

    private func startCurrent() {
        guard queue.indices.contains(queueIndex) else { return }
        let track = queue[queueIndex]
        currentTrack = track
        let item = AVPlayerItem(url: track.url)
        player = AVPlayer(playerItem: item)
        player?.play()
        isPlaying = true
        progress = 0
        duration = 0
        artworkData = nil
        loadArtwork(for: track)
        updateNowPlaying()
        startProgressTimer()
    }

    @objc private func itemEnded() {
        if repeatTrack { startCurrent() } else if queueIndex + 1 < queue.count || shuffle { next() }
        else { isPlaying = false; progress = 0 }
    }

    private func configureAudioSession() {
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch { print("Audio session setup failed: \(error)") }
    }

    private func configureRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { [weak self] _ in Task { @MainActor in self?.player?.play(); self?.isPlaying = true }; return .success }
        center.pauseCommand.addTarget { [weak self] _ in Task { @MainActor in self?.player?.pause(); self?.isPlaying = false }; return .success }
        center.nextTrackCommand.addTarget { [weak self] _ in Task { @MainActor in self?.next() }; return .success }
        center.previousTrackCommand.addTarget { [weak self] _ in Task { @MainActor in self?.previous() }; return .success }
    }

    private func updateNowPlaying() {
        guard let track = currentTrack else { return }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: track.title,
            MPMediaItemPropertyArtist: track.artist,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: 0,
            MPNowPlayingInfoPropertyPlaybackRate: 1.0
        ]
        if let data = artworkData, let image = UIImage(data: data) {
            info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    private func loadArtwork(for track: Track) {
        Task {
            let asset = AVURLAsset(url: track.url)
            guard let metadata = try? await asset.load(.commonMetadata),
                  let artwork = AVMetadataItem.metadataItems(from: metadata, filteredByIdentifier: .commonIdentifierArtwork).first,
                  let data = try? await artwork.load(.dataValue),
                  currentTrack?.id == track.id else { return }
            artworkData = data
            updateNowPlaying()
        }
    }

    private func startProgressTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, let item = self.player?.currentItem else { return }
                let total = item.duration.seconds
                let elapsed = self.player?.currentTime().seconds ?? 0
                if total.isFinite && total > 0 {
                    self.duration = total
                    self.progress = min(max(elapsed / total, 0), 1)
                    MPNowPlayingInfoCenter.default().nowPlayingInfo?[MPNowPlayingInfoPropertyElapsedPlaybackTime] = elapsed
                }
            }
        }
    }

    private func loadLibrary() {
        guard let data = try? Data(contentsOf: Self.libraryFile),
              let saved = try? JSONDecoder().decode(SavedLibrary.self, from: data) else { return }
        tracks = saved.tracks.filter { FileManager.default.fileExists(atPath: $0.url.path) }
        playlists = saved.playlists
    }

    private func saveLibrary() {
        let saved = SavedLibrary(tracks: tracks, playlists: playlists)
        if let data = try? JSONEncoder().encode(saved) { try? data.write(to: Self.libraryFile, options: .atomic) }
    }
}

private struct SavedLibrary: Codable {
    var tracks: [Track]
    var playlists: [String: [UUID]]
}
