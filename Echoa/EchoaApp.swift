import SwiftUI

@main
struct EchoaApp: App {
    @State private var appModel = AppViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView().environment(appModel)
        }
        ImmersiveSpace(id: appModel.immersiveSpaceID) {
            ImmersiveView().environment(appModel)
                .preferredSurroundingsEffect(.dim(intensity: 0.2))
                .onAppear { appModel.immersiveSpaceState = .open }
                .onDisappear { appModel.immersiveSpaceState = .closed }
        }
        .immersionStyle(selection: .constant(.mixed), in: .mixed)
    }
}
