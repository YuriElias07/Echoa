import SwiftUI

struct ContentView: View {
    @Environment(AppViewModel.self) private var model

    private let columns = [GridItem(.adaptive(minimum: 250), spacing: 14)]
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

                    LazyVGrid(columns: columns, spacing: 14) {
                        gestureCard(
                            "Ligar ou desligar",
                            instruction: "Olhe para um objeto e faça uma pinça rápida.",
                            symbol: "hand.pinch",
                            color: lavender
                        )
                        gestureCard(
                            "Ajustar o volume",
                            instruction: "Deslize a bola, siga os anéis ou arraste a fita e as peças na vertical.",
                            symbol: "arrow.up.and.down",
                            color: Color(red: 1, green: 0.78, blue: 0.51)
                        )
                        gestureCard(
                            "Mover um objeto",
                            instruction: "Faça uma pinça com cada mão e mova as duas juntas.",
                            symbol: "arrow.up.and.down.and.arrow.left.and.right",
                            color: Color(red: 0.59, green: 0.85, blue: 1)
                        )
                        gestureCard(
                            "Filtrar o som",
                            instruction: "Arraste na vertical sobre a barra para abrir ou abafar o som.",
                            symbol: "waveform",
                            color: Color(red: 1, green: 0.68, blue: 0.85)
                        )
                    }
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
        .background {
            GeometryReader { geometry in
                Image("CoastalRoomPreview")
                    .resizable()
                    .scaledToFill()
                    .frame(width: geometry.size.width, height: geometry.size.height)
                    .clipped()
                    .overlay {
                        LinearGradient(
                            colors: [.black.opacity(0.76), .black.opacity(0.62)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    }
            }
            .accessibilityHidden(true)
        }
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
