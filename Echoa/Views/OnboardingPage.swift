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
        case .volume: "Ajuste o volume"
        case .move: "Mova o som"
        case .ready: "Explore no seu ritmo"
        case .about: "Quem é Yuri Elias?"
        }
    }

    var instructions: LocalizedStringKey {
        switch self {
        case .pinch: "Olhe para um objeto flutuante. Junte o polegar e o indicador e solte logo em seguida."
        case .volume: "Olhe para a bola do pad contínuo, faça uma pinça e deslize a bola pela barra."
        case .move: "Faça uma pinça com uma mão e empurre ou puxe para mudar a distância do objeto."
        case .ready: "Combine os sons e encontre um lugar para cada um na sala."
        case .about:
            """
            Sou Yuri Elias, criador do Echoa. Fiz essa experiência para explorar \
            como a gente pode brincar com o som no espaço.
            """
        }
    }

    var detail: LocalizedStringKey {
        switch self {
        case .pinch: "A mesma pinça rápida desliga o som com um fade."
        case .volume: "A posição da bola na barra define o volume."
        case .move: "Com duas mãos, você também pode mover o objeto para os lados."
        case .ready:
            "No arpejador, a bola no topo da onda deixa o som mais aberto. No vale, ele fica mais suave."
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
