import SwiftUI

enum OnboardingPage {
    case pinch, volume, move, ready, about

    struct ActionID: Hashable {
        let destination: OnboardingPage
        let primary: Bool
    }

    struct Action: Identifiable {
        let title: LocalizedStringKey
        let destination: OnboardingPage
        let primary: Bool

        var id: ActionID { ActionID(destination: destination, primary: primary) }
    }

    var step: Int? {
        switch self {
        case .pinch: 1
        case .volume: 2
        case .move: 3
        case .ready, .about: nil
        }
    }

    var eyebrow: LocalizedStringKey {
        switch self {
        case .pinch, .volume, .move: "Passo \(step ?? 1) de 3"
        case .ready: "Echoa para Apple Vision Pro"
        case .about: "Criador do Echoa"
        }
    }

    var title: LocalizedStringKey {
        switch self {
        case .pinch: "Ligue um som"
        case .volume: "Interaja com as peças"
        case .move: "Mova o som"
        case .ready: "Explore no seu ritmo"
        case .about: "Quem é Yuri Elias?"
        }
    }

    var instructions: LocalizedStringKey {
        switch self {
        case .pinch: "Olhe para a peça e faça uma pinça rápida."
        case .volume: "Faça uma pinça e mova uma parte da peça."
        case .move: "Puxe ou empurre com uma mão.\nPara os lados, use duas."
        case .ready: "Combine os sons na Sala Cromática."
        case .about:
            """
            Sou Yuri Elias, criador do Echoa. Fiz essa experiência para explorar \
            como a gente pode brincar com o som no espaço.
            """
        }
    }

    var detail: LocalizedStringKey? {
        switch self {
        case .pinch, .volume, .move, .ready: nil
        case .about: "No Echoa, cada objeto é uma maneira de mudar o que você ouve ou de onde o som vem."
        }
    }

    var artwork: ImageResource {
        switch self {
        case .pinch: .onboardingPinch
        case .volume: .onboardingVolume
        case .move: .onboardingMove
        case .ready: .onboardingRoom
        case .about: .onboardingAbout
        }
    }

    var actions: [Action] {
        let skip = Action(title: "Pular tutorial", destination: .ready, primary: false)
        switch self {
        case .pinch:
            return [skip, Action(title: "Continuar", destination: .volume, primary: true)]
        case .volume:
            return [
                Action(title: "Voltar", destination: .pinch, primary: false),
                skip,
                Action(title: "Continuar", destination: .move, primary: true)
            ]
        case .move:
            return [
                Action(title: "Voltar", destination: .volume, primary: false),
                skip,
                Action(title: "Concluir tutorial", destination: .ready, primary: true)
            ]
        case .ready:
            return [
                Action(title: "Voltar", destination: .move, primary: false),
                Action(title: "Rever tutorial", destination: .pinch, primary: true)
            ]
        case .about:
            return [Action(title: "Ver primeiros gestos", destination: .pinch, primary: true)]
        }
    }
}
