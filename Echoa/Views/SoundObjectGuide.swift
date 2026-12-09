import SwiftUI

struct SoundObjectGuide: View {
    let layer: SoundLayer
    let expanded: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Circle()
                    .fill(accent)
                    .frame(width: 10, height: 10)
                    .accessibilityHidden(true)
                Text(layer.name)
                    .font(.system(size: 20, weight: .semibold))
            }
            if expanded {
                Text(instruction)
                    .font(.system(size: 17, weight: .semibold))
                Divider()
                Text("Uma pinça rápida liga ou desliga. Empurre ou puxe com uma mão para mudar a distância.")
                    .font(.system(size: 15))
                    .foregroundStyle(Color("OnboardingSecondary"))
            }
        }
        .frame(width: expanded ? 280 : nil, alignment: .leading)
        .padding(.horizontal, expanded ? 18 : 14)
        .padding(.vertical, expanded ? 16 : 8)
        .foregroundStyle(Color("OnboardingInk"))
        .background(Color("OnboardingPaper"), in: .rect(cornerRadius: expanded ? 16 : 22))
        .fixedSize()
        .accessibilityElement(children: .combine)
    }

    private var instruction: LocalizedStringKey {
        switch layer.id {
        case 0: "Deslize a bola pela barra para ajustar o volume. Arraste na vertical para filtrar o som."
        case 1: "Deslize a bola pela onda. No topo, o som fica mais aberto. No vale, fica mais suave."
        case 2: "Suba ou desça o disco para ajustar o volume."
        default: "Deslize a peça pelo arco. O som para de avançar quando você para de mover a peça."
        }
    }

    private var accent: Color {
        switch layer.id {
        case 0: Color(red: 229 / 255, green: 161 / 255, blue: 26 / 255)
        case 1: Color("OnboardingCobalt")
        case 2: Color(red: 36 / 255, green: 87 / 255, blue: 71 / 255)
        default: Color(red: 186 / 255, green: 80 / 255, blue: 56 / 255)
        }
    }
}
