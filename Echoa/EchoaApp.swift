import SwiftUI

@main
struct EchoaApp: App {
    @State private var appModel = AppViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView().environment(appModel)
        }
        .defaultSize(width: 770, height: 570)
        ImmersiveSpace(id: appModel.immersiveSpaceID) {
            ImmersiveView().environment(appModel)
                .onAppear { appModel.immersiveSpaceState = .open }
                .onDisappear { appModel.immersiveSpaceState = .closed }
        }
        .immersionStyle(selection: .constant(.full), in: .full)
    }
}
