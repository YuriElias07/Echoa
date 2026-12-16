import SwiftUI

struct ContentView: View {
    @Environment(AppViewModel.self) private var model
    @Environment(\.colorScheme) private var colorScheme
    @State private var page = OnboardingPage.welcome

    var body: some View {
        ZStack {
            if model.focusPlayer != nil, model.immersiveSpaceState != .open {
                focusControls
            } else {
                onboarding.frame(minWidth: 660, minHeight: 550)
            }
        }
        .alert("Reprodução de áudio", isPresented: Binding(
            get: { model.playbackError != nil },
            set: { if !$0 { model.playbackError = nil } }
        )) {
            Button("OK") { model.playbackError = nil }
        } message: {
            Text(model.playbackError ?? "")
        }
    }

    private var focusControls: some View {
        VStack(alignment: .leading, spacing: 18) {
            Label("Sua mistura", systemImage: "waveform")
                .font(.title2.bold())
            HStack {
                Button(model.focusPaused ? "Retomar" : "Pausar") { Task { await model.toggleFocusPlayback() } }
                    .disabled(model.immersiveSpaceState == .inTransition)
                ToggleImmersiveSpaceButton()
            }
        }
        .padding(24)
        .fixedSize()
        .glassBackgroundEffect()
    }

    private var onboarding: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 34) {
                header
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 58) {
                        instructions.frame(width: 470, alignment: .leading)
                        artwork.frame(width: 484)
                    }
                    VStack(alignment: .leading, spacing: 24) {
                        instructions.frame(maxWidth: 470, alignment: .leading)
                        artwork.frame(maxWidth: 484)
                    }
                }
                footer
            }
            .frame(maxWidth: 1012)
            .padding(.horizontal, 44)
            .padding(.vertical, 36)
            .frame(maxWidth: .infinity, alignment: .top)
        }
        .background(colorScheme == .dark ? .black.opacity(0.24) : .white.opacity(0.24))
        .clipShape(.rect(cornerRadius: 42))
        .glassBackgroundEffect(in: .rect(cornerRadius: 42))
        .opacity(model.immersiveSpaceState == .open ? 0 : 1)
        .allowsHitTesting(model.immersiveSpaceState != .open)
        .ornament(
            visibility: model.immersiveSpaceState != .closed ? .visible : .hidden,
            attachmentAnchor: .scene(model.immersiveSpaceState == .open ? UnitPoint(x: 0.5, y: 1.14) : .bottom)
        ) {
            HStack(spacing: 12) {
                if model.immersiveSpaceState == .open {
                    Button("Restaurar posições") { model.restorePositions() }
                }
                ToggleImmersiveSpaceButton()
                    .buttonStyle(.borderedProminent)
                    .tint(Palette.cobalt)
            }
            .padding(8)
            .glassBackgroundEffect()
        }
    }

    private var header: some View {
        HStack {
            Text("Echoa")
                .font(.system(size: 27, weight: .semibold))
                .foregroundStyle(.primary)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 12)
            HStack(spacing: 6) {
                tab("Conheça o Echoa", destination: .welcome, selected: page != .about)
                tab("Quem é Yuri Elias?", destination: .about, selected: page == .about)
            }
        }
    }

    private func tab(_ title: LocalizedStringKey, destination: OnboardingPage, selected: Bool) -> some View {
        Group {
            if selected {
                link(title, destination: destination)
                    .buttonStyle(.bordered)
                    .accessibilityAddTraits(.isSelected)
            } else {
                link(title, destination: destination)
                    .buttonStyle(.borderless)
            }
        }
    }

    private var instructions: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(page.eyebrow)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.secondary)
            Text(page.title)
                .font(.system(size: 48, weight: .semibold))
                .accessibilityAddTraits(.isHeader)
            Text(page.instructions)
                .font(.system(size: 23))
                .frame(maxWidth: 438, alignment: .leading)
            if let detail = page.detail {
                Text(detail)
                    .font(.system(size: 17))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: 418, alignment: .leading)
            }
        }
        .foregroundStyle(.primary)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var artwork: some View {
        Rectangle()
            .fill(.primary.opacity(0.06))
            .aspectRatio(484.0 / 384.0, contentMode: .fit)
            .overlay {
                GeometryReader { proxy in
                    Image(page.artwork)
                        .resizable()
                        .scaledToFill()
                        .frame(width: proxy.size.width, height: proxy.size.height)
                    if page == .volume {
                        OnboardingBalanceMotion()
                    }
                }
            }
            .clipShape(.rect(cornerRadius: 24))
            .overlay {
                RoundedRectangle(cornerRadius: 24)
                    .strokeBorder(.primary.opacity(0.12))
            }
            .accessibilityHidden(true)
    }

    private var footer: some View {
        HStack(spacing: 12) {
            if let previous = page.previous {
                link("Voltar", destination: previous)
                    .buttonStyle(.bordered)
            }
            Spacer()
            if let step = page.step {
                HStack(spacing: 6) {
                    ForEach(1...3, id: \.self) { index in
                        Capsule()
                            .fill(index == step ? AnyShapeStyle(.primary) : AnyShapeStyle(.tertiary))
                            .frame(width: index == step ? 26 : 9, height: 9)
                    }
                }
                .accessibilityHidden(true)
                Spacer()
            }
            Group {
                switch page {
                case .welcome:
                    link("Ver os gestos", destination: .pinch)
                    ToggleImmersiveSpaceButton()
                        .buttonStyle(.bordered)
                case .pinch:
                    link("Continuar", destination: .volume)
                case .volume:
                    link("Continuar", destination: .move)
                case .move:
                    ToggleImmersiveSpaceButton()
                case .about:
                    link("Conheça o Echoa", destination: .welcome)
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(Palette.cobalt)
        }
    }

    private func link(_ title: LocalizedStringKey, destination: OnboardingPage) -> some View {
        Button { page = destination } label: {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
        }
    }
}

private enum Palette {
    static let cobalt = Color("OnboardingCobalt")
}
