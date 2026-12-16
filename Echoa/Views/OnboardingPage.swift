import SwiftUI

enum OnboardingPage {
    case pinch, volume, move, welcome, about

    var step: Int? {
        switch self {
        case .pinch: 1
        case .volume: 2
        case .move: 3
        case .welcome, .about: nil
        }
    }

    var eyebrow: LocalizedStringKey {
        switch self {
        case .pinch, .volume, .move: "Passo \(step ?? 1) de 3"
        case .welcome: "Echoa para Apple Vision Pro"
        case .about: "Criador do Echoa"
        }
    }

    var title: LocalizedStringKey {
        switch self {
        case .pinch: "Faça a primeira peça soar"
        case .volume: "Deslize para mudar o que ouve"
        case .move: "Mova e gire a peça"
        case .welcome: "Crie sua trilha para trabalhar ou relaxar"
        case .about: "Quem é Yuri Elias?"
        }
    }

    var instructions: LocalizedStringKey {
        switch self {
        case .pinch: "Olhe para uma bolha e faça uma pinça rápida para estourá-la e ouvir a peça."
        case .volume: "Pince a parte móvel de uma peça e deslize devagar. Ouça como o instrumento muda."
        case .move:
            "Pince a peça com as duas mãos. Mova as mãos juntas ou gire como se segurasse um volante."
        case .welcome:
            "Cada peça toca um instrumento. Combine suas favoritas para estudar com foco ou fazer uma pausa."
        case .about:
            """
            Sou Yuri Elias, criador do Echoa. Fiz essa experiência para explorar \
            como a gente pode brincar com o som no espaço.
            """
        }
    }

    var detail: LocalizedStringKey? {
        switch self {
        case .pinch, .volume, .move, .welcome: nil
        case .about: "No Echoa, cada objeto é uma maneira de mudar o que você ouve ou de onde o som vem."
        }
    }

    var artwork: ImageResource {
        switch self {
        case .pinch: .onboardingPinch
        case .volume: .onboardingVolume
        case .move: .onboardingMove
        case .welcome: .onboardingRoom
        case .about: .onboardingAbout
        }
    }

    var previous: OnboardingPage? {
        switch self {
        case .welcome, .about: nil
        case .pinch: .welcome
        case .volume: .pinch
        case .move: .volume
        }
    }
}
