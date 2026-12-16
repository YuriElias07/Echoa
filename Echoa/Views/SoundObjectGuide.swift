import SwiftUI

struct SoundObjectGuide: View {
    let layer: SoundLayer
    let expanded: Bool
    let toggleHelp: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            helpButton
            if expanded {
                Text(instruction)
                    .font(.system(size: 17, weight: .semibold))
                Text(response)
                    .font(.system(size: 15))
                    .foregroundStyle(Color("OnboardingSecondary"))
                Divider()
                Text("Pinça rápida para ligar ou desligar.")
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
        .accessibilityElement(children: .contain)
    }

    private var helpButton: some View {
        Button(action: toggleHelp) {
            HStack(spacing: 8) {
                Circle()
                    .fill(accent)
                    .frame(width: 10, height: 10)
                    .accessibilityHidden(true)
                Text(layer.name)
                    .font(.system(size: 20, weight: .semibold))
                Text("?")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(expanded ? Color("OnboardingPaper") : Color("OnboardingInk"))
                    .frame(minWidth: 32, minHeight: 32)
                    .background(expanded ? Color("OnboardingCobalt") : Color("OnboardingSand"), in: .circle)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(expanded ? "Fechar ajuda de \(layer.name)" : "Como usar: \(layer.name)")
    }

    private var instruction: LocalizedStringKey {
        switch layer.id {
        case 0: "Role a bola pela barra para ajustar o volume."
        case 1: "Pince a bola e siga a onda. O mar fica mais alto nas cristas e mais baixo nos vales."
        case 2: "Deslize o disco para ajustar o volume."
        default: "Pince uma folha e gire o catavento."
        }
    }

    private var response: LocalizedStringKey {
        switch layer.id {
        case 0: "Arraste para cima ou para baixo para deixar o som mais aberto ou suave."
        case 1: "No alto, o som abre. Nos vales, fica mais suave."
        case 2: "Para cima aumenta. Para baixo diminui."
        default: "Gire para a direita para ouvir mais as folhas ou para a esquerda para suavizar a brisa."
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
