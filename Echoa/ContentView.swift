import SwiftUI

struct ContentView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(spacing: 24) {
            Text("Echoa").font(.largeTitle.bold())
            Text("Crie seu espaço sonoro.").foregroundStyle(.secondary)
            ToggleImmersiveSpaceButton()
            if model.immersiveSpaceState == .open {
                Button("Restaurar posições") { model.resetCount += 1 }
                Text("Selecione uma forma para ajustar sua camada. Segure e arraste para mover.")
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
        .padding(40)
    }
}
