import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct PlayerView: View {
    @EnvironmentObject private var library: MusicLibrary
    @State private var showingImporter = false
    @State private var showingPlaylistPrompt = false
    @State private var playlistName = ""
    @State private var selectedPlaylist: String?

    private let red = Color(red: 0.92, green: 0.08, blue: 0.18)

    var visibleTracks: [Track] {
        if let selectedPlaylist { return library.tracks(in: selectedPlaylist) }
        return library.tracks
    }

    var body: some View {
        ZStack {
            Color(red: 0.035, green: 0.035, blue: 0.045).ignoresSafeArea()
            VStack(spacing: 0) {
                header
                playerCard
                controls
                libraryList
            }
        }
        .tint(red)
        .fileImporter(isPresented: $showingImporter, allowedContentTypes: [.audio], allowsMultipleSelection: true) { result in
            if case let .success(urls) = result { library.importFiles(urls) }
        }
        .alert("New playlist", isPresented: $showingPlaylistPrompt) {
            TextField("Playlist name", text: $playlistName)
            Button("Create") { library.createPlaylist(named: playlistName); playlistName = "" }
            Button("Cancel", role: .cancel) { }
        }
        .onChange(of: library.isPlaying) { _ in }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text("CART3R").font(.system(size: 13, weight: .black, design: .monospaced)).tracking(4).foregroundStyle(red)
                Text("MUSIC").font(.system(size: 29, weight: .black, design: .rounded)).tracking(2)
            }
            Spacer()
            Button { showingPlaylistPrompt = true } label: {
                Image(systemName: "text.badge.plus").font(.title3.bold()).frame(width: 46, height: 46)
                    .background(Color.white.opacity(0.06), in: Circle())
            }.accessibilityLabel("Create playlist")
        }.padding(.horizontal, 22).padding(.top, 16).padding(.bottom, 14)
    }

    private var playerCard: some View {
        VStack(spacing: 15) {
            ZStack {
                RoundedRectangle(cornerRadius: 28).fill(LinearGradient(colors: [red.opacity(0.4), Color.black], startPoint: .topLeading, endPoint: .bottomTrailing))
                if let data = library.artworkData, let image = UIImage(data: data) {
                    Image(uiImage: image).resizable().scaledToFit().padding(20).clipShape(RoundedRectangle(cornerRadius: 22))
                } else {
                    Image(systemName: "waveform").font(.system(size: 72, weight: .light)).foregroundStyle(.white.opacity(0.92))
                }
                RoundedRectangle(cornerRadius: 28).stroke(red.opacity(0.6), lineWidth: 1)
            }.frame(height: 190)
            VStack(spacing: 4) {
                Text(library.currentTrack?.title ?? "Nothing playing").font(.title3.bold()).lineLimit(1)
                Text(library.currentTrack?.artist ?? "Import your own music to begin").font(.subheadline).foregroundStyle(.white.opacity(0.55)).lineLimit(1)
            }
            VStack(spacing: 4) {
                Slider(value: Binding(get: { library.progress }, set: { library.seek(to: $0) }), in: 0...1)
                HStack { Text(time(library.progress * library.duration)); Spacer(); Text(time(library.duration * (1 - library.progress))) }
                    .font(.system(size: 11, design: .monospaced)).foregroundStyle(.white.opacity(0.5))
            }
        }
        .padding(16).background(Color.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 32))
        .overlay(RoundedRectangle(cornerRadius: 32).stroke(Color.white.opacity(0.07), lineWidth: 1))
        .padding(.horizontal, 18)
    }

    private var controls: some View {
        HStack(spacing: 30) {
            Button { library.shuffle.toggle() } label: { Image(systemName: "shuffle").font(.title3).foregroundStyle(library.shuffle ? red : .white.opacity(0.5)) }
            Button { library.previous() } label: { Image(systemName: "backward.end.fill").font(.title2) }
            Button { library.togglePlayback() } label: {
                Image(systemName: library.isPlaying ? "pause.fill" : "play.fill").font(.title2.bold()).foregroundStyle(.black)
                    .frame(width: 62, height: 62).background(red, in: Circle())
            }
            Button { library.next() } label: { Image(systemName: "forward.end.fill").font(.title2) }
            Button { library.repeatTrack.toggle() } label: { Image(systemName: "repeat.1").font(.title3).foregroundStyle(library.repeatTrack ? red : .white.opacity(0.5)) }
        }.buttonStyle(.plain).padding(.vertical, 16)
    }

    private var libraryList: some View {
        VStack(spacing: 0) {
            HStack {
                Text("YOUR LIBRARY").font(.system(size: 11, weight: .bold, design: .monospaced)).tracking(2).foregroundStyle(.white.opacity(0.55))
                Spacer()
                Button { selectedPlaylist = nil } label: { Text("All") .foregroundStyle(selectedPlaylist == nil ? red : .white.opacity(0.6)) }
                ForEach(library.playlists.keys.sorted(), id: \.self) { name in
                    Button(name) { selectedPlaylist = name }.foregroundStyle(selectedPlaylist == name ? red : .white.opacity(0.6))
                        .contextMenu { Button("Add songs from library") { selectedPlaylist = name } }
                }
                Button { showingImporter = true } label: { Label("Import songs", systemImage: "plus") }
                    .font(.caption.bold()).foregroundStyle(red)
            }.padding(.horizontal, 20).padding(.vertical, 10)

            if visibleTracks.isEmpty {
                ContentUnavailableView("Your music goes here", systemImage: "music.note.list", description: Text("Import audio files you own to listen offline."))
            } else {
                List(visibleTracks) { track in
                    HStack(spacing: 12) {
                        Image(systemName: library.currentTrack == track && library.isPlaying ? "waveform" : "music.note")
                            .foregroundStyle(library.currentTrack == track ? red : .white.opacity(0.55)).frame(width: 30, height: 38)
                        Button { library.play(track, from: visibleTracks) } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(track.title).foregroundStyle(.white).lineLimit(1)
                                Text(track.artist).font(.caption).foregroundStyle(.white.opacity(0.5)).lineLimit(1)
                            }.frame(maxWidth: .infinity, alignment: .leading)
                        }
                        if !library.playlists.isEmpty {
                            Menu { ForEach(library.playlists.keys.sorted(), id: \.self) { name in Button("Add to \(name)") { library.add(track, to: name) } } } label: {
                                Image(systemName: "ellipsis").foregroundStyle(.white.opacity(0.6)).frame(width: 34, height: 38)
                            }
                        }
                    }.listRowBackground(Color.white.opacity(0.035))
                }.listStyle(.plain).scrollContentBackground(.hidden)
            }
        }
    }

    private func time(_ seconds: Double) -> String {
        guard seconds.isFinite else { return "0:00" }
        return String(format: "%d:%02d", Int(seconds) / 60, Int(seconds) % 60)
    }
}
