import SwiftUI

struct ContentView: View {
    @Environment(AppViewModel.self) private var model

    private let lavender = Color(red: 0.76, green: 0.70, blue: 1)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text("Echoa")
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .accessibilityAddTraits(.isHeader)

                VStack(alignment: .leading, spacing: 12) {
                    Text("Como usar")
                        .font(.title3.weight(.semibold))
                        .accessibilityAddTraits(.isHeader)

                    gestureCard(
                        "Controlar o pad",
                        instruction: """
                        Pinça rápida liga ou desliga. Deslize a bola na barra horizontal para controlar o arpejo.\
                        Na onda, subir abre o cutoff e descer fecha.
                        """,
                        symbol: "hand.pinch",
                        color: lavender
                    )
                }

                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 12) { controls }
                    VStack(alignment: .leading, spacing: 12) { controls }
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .frame(maxWidth: 680)
            .padding(32)
            .frame(maxWidth: .infinity)
        }
        .background(Color(red: 0.12, green: 0.10, blue: 0.16))
        .environment(\.colorScheme, .dark)
    }

    @ViewBuilder
    private var controls: some View {
        if model.immersiveSpaceState == .open {
            Button("Restaurar posições") { model.restorePositions() }
        }
        ToggleImmersiveSpaceButton()
            .buttonStyle(.borderedProminent)
            .tint(lavender)
            .foregroundStyle(Color(red: 0.12, green: 0.08, blue: 0.23))
    }

    private func gestureCard(_ title: LocalizedStringKey, instruction: LocalizedStringKey,
                             symbol: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 21, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 42, height: 42)
                .background(color.opacity(0.13), in: .rect(cornerRadius: 12))
                .accessibilityHidden(true)
            Text(title)
                .font(.headline)
            Text(instruction)
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: 110, alignment: .topLeading)
        .padding(16)
        .background(.white.opacity(0.08), in: .rect(cornerRadius: 20))
        .overlay {
            RoundedRectangle(cornerRadius: 20)
                .strokeBorder(.white.opacity(0.13), lineWidth: 1)
        }
        .accessibilityElement(children: .combine)
    }
}
