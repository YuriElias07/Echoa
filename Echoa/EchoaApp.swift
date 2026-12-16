import AVFAudio
import SwiftUI

@main
struct EchoaApp: App {
    @State private var appModel = AppViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView().environment(appModel)
                .task { await appModel.startAmbientSound() }
                .onReceive(NotificationCenter.default.publisher(
                    for: AVAudioSession.didBecomeInactiveNotification
                )) { _ in
                    Task { await appModel.pauseFocusPlayback() }
                }
                .onDisappear { Task { await appModel.pauseFocusPlayback() } }
        }
        .windowStyle(.plain)
        .windowResizability(.contentSize)
        .defaultSize(width: 1100, height: 630)
        ImmersiveSpace(id: appModel.immersiveSpaceID) {
            ImmersiveView().environment(appModel)
                .onAppear { appModel.immersiveSpaceState = .open }
                .onDisappear { appModel.roomDidClose() }
        }
        .immersionStyle(selection: .constant(.full), in: .full)
    }
}
