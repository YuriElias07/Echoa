import SwiftUI

struct ContentView: View {
    @Environment(AppViewModel.self) private var model

    var body: some View {
        VStack(spacing: 24) {
            Text("Echoa").font(.largeTitle.bold())
            Text("Crie seu espaço sonoro.").foregroundStyle(.secondary)
            ToggleImmersiveSpaceButton()
            if model.immersiveSpaceState == .open {
                Button("Restaurar posições") { model.restorePositions() }
                Text("Uma pinça rápida liga ou desliga o som. Com uma mão, arraste na vertical para ajustar o volume ou de lado para ajustar o cutoff da galáxia. No Arpejador, role a bola pela barra para ajustar o volume. Para mover o objeto, faça a pinça com as duas mãos e mova-as juntas.")
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
        .padding(40)
    }
}
