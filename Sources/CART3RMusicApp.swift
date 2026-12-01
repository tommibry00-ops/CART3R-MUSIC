import SwiftUI

@main
struct CART3RMusicApp: App {
    @StateObject private var library = MusicLibrary()

    var body: some Scene {
        WindowGroup {
            PlayerView()
                .environmentObject(library)
                .preferredColorScheme(.dark)
        }
    }
}
