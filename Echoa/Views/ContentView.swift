import SwiftUI

struct ContentView: View {
    @Environment(AppViewModel.self) private var model
    @State private var page = OnboardingPage.pinch

    var body: some View {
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
        .background(Palette.paper.ignoresSafeArea())
        .clipShape(.rect(cornerRadius: 42))
        .opacity(model.immersiveSpaceState == .open ? 0 : 1)
        .allowsHitTesting(model.immersiveSpaceState != .open)
        .ornament(
            visibility: showsExperienceControls ? .visible : .hidden,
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

    private var showsExperienceControls: Bool {
        page == .ready || model.immersiveSpaceState != .closed
    }

    private var header: some View {
        HStack {
            Text("Echoa")
                .font(.system(size: 27, weight: .semibold))
                .foregroundStyle(Palette.cobalt)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 12)
            HStack(spacing: 6) {
                tab("Primeiros gestos", destination: .pinch, selected: page != .about)
                tab("Quem é Yuri Elias?", destination: .about, selected: page == .about)
            }
        }
    }

    private func tab(_ title: LocalizedStringKey, destination: OnboardingPage, selected: Bool) -> some View {
        link(title, background: selected ? Palette.cobalt : Palette.paper,
             foreground: selected ? Palette.paper : Palette.cobalt, destination: destination)
            .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var instructions: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(page.eyebrow)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Palette.cobalt)
            Text(page.title)
                .font(.system(size: 48, weight: .semibold))
                .accessibilityAddTraits(.isHeader)
            Text(page.instructions)
                .font(.system(size: 23))
                .frame(maxWidth: 438, alignment: .leading)
            if let detail = page.detail {
                Text(detail)
                    .font(.system(size: 17))
                    .foregroundStyle(Palette.secondary)
                    .frame(maxWidth: 418, alignment: .leading)
            }
        }
        .foregroundStyle(Palette.ink)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var artwork: some View {
        Color.clear
            .aspectRatio(484.0 / 384.0, contentMode: .fit)
            .overlay {
                GeometryReader { proxy in
                    Image(page.artwork)
                        .resizable()
                        .scaledToFill()
                        .frame(width: proxy.size.width, height: proxy.size.height)
                }
            }
            .clipShape(.rect(cornerRadius: 24))
            .accessibilityHidden(true)
    }

    private var footer: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 16) {
                progress
                Spacer(minLength: 0)
                actions
            }
            VStack(alignment: .leading, spacing: 12) {
                progress
                actions
            }
            VStack(alignment: .leading, spacing: 12) {
                progress
                ForEach(page.actions) { action in
                    actionButton(action)
                }
            }
        }
    }

    @ViewBuilder
    private var progress: some View {
        if let step = page.step {
            HStack(spacing: 6) {
                ForEach(1...3, id: \.self) { index in
                    Capsule()
                        .fill(index == step ? Palette.cobalt : Palette.divider)
                        .frame(width: index == step ? 26 : 9, height: 9)
                }
            }
            .accessibilityHidden(true)
        } else {
            Text(page == .ready ? "Tutorial concluído" : "Sobre o projeto")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Palette.secondary)
        }
    }

    private var actions: some View {
        HStack(spacing: 8) {
            ForEach(page.actions) { action in
                actionButton(action)
            }
        }
        .fixedSize(horizontal: true, vertical: false)
    }

    private func actionButton(_ action: OnboardingPage.Action) -> some View {
        link(action.title, background: action.primary ? Palette.cobalt : Palette.sand,
             foreground: action.primary ? Palette.paper : Palette.cobalt, destination: action.destination)
    }

    private func link(
        _ title: LocalizedStringKey, background: Color, foreground: Color, destination: OnboardingPage
    ) -> some View {
        Button { page = destination } label: {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(foreground)
                .padding(.horizontal, 19)
                .padding(.vertical, 12)
                .background(background, in: .rect(cornerRadius: 22))
                .contentShape(.rect(cornerRadius: 22))
        }
        .buttonStyle(.plain)
    }
}

private enum Palette {
    static let paper = Color("OnboardingPaper")
    static let sand = Color("OnboardingSand")
    static let ink = Color("OnboardingInk")
    static let secondary = Color("OnboardingSecondary")
    static let cobalt = Color("OnboardingCobalt")
    static let divider = Color("OnboardingDivider")
}
