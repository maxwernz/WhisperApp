import SwiftUI

struct FloatingView: View {
    @ObservedObject var state: AppState
    @State private var isHovering = false

    var body: some View {
        ZStack {
            capsuleContent
                .frame(width: currentWidth, height: currentHeight)
                .background(capsuleBackground)
                .clipShape(Capsule())
                .overlay(
                    Capsule()
                        .strokeBorder(outlineDark, lineWidth: 1.8)
                )
                .overlay(
                    Capsule()
                        .strokeBorder(outlineLight, lineWidth: 0.9)
                )
        }
        .frame(width: UIConstants.floatingWindowWidth, height: UIConstants.floatingWindowHeight)
        .contentShape(Rectangle())
        .onHover { hover in
            withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                isHovering = hover
            }
        }
        .onTapGesture {
            state.toggleRecordingAction?()
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.75), value: state.status)
        .animation(.spring(response: 0.35, dampingFraction: 0.75), value: isHovering)
    }

    // MARK: - Content

    @ViewBuilder
    var capsuleContent: some View {
        if state.status == .idle && !isHovering {
            Color.clear
        } else {
            HStack(spacing: 8) {
                statusIndicator

                if shouldShowText {
                    Text(stateText)
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(stateTextColor)
                        .fixedSize()
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .transition(.opacity.combined(with: .scale))
        }
    }

    // MARK: - Background

    var capsuleBackground: some View {
        ZStack {
            Capsule()
                .fill(glassBase)

            Capsule()
                .fill(glassGradient)

            Capsule()
                .fill(glassHighlight)
                .blendMode(.screen)

            Capsule()
                .fill(glassShade)
                .blendMode(.multiply)

            Capsule()
                .fill(statusTint)
                .blendMode(.screen)
        }
    }

    // MARK: - Dynamic Properties

    var currentWidth: CGFloat {
        if state.status == .idle && !isHovering {
            return 38
        }
        switch state.status {
        case .recording:
            return 122
        case .transcribing:
            return 130
        case .error:
            return 108
        case .idle:
            return 96
        }
    }

    var currentHeight: CGFloat {
        if state.status == .idle && !isHovering {
            return 9
        }
        return 28
    }

    var statusTint: Color {
        switch state.status {
        case .recording:
            return Color.red.opacity(isHovering ? 0.4 : 0.3)
        case .transcribing:
            return Color(red: 0.25, green: 0.55, blue: 0.95).opacity(isHovering ? 0.35 : 0.25)
        case .error:
            return Color.orange.opacity(isHovering ? 0.4 : 0.3)
        case .idle:
            return Color.clear
        }
    }

    var glassBase: Color {
        Color.black.opacity(isHovering ? 0.48 : 0.4)
    }

    var glassGradient: LinearGradient {
        LinearGradient(
            colors: [
                Color.white.opacity(isHovering ? 0.5 : 0.4),
                Color.white.opacity(isHovering ? 0.18 : 0.12),
                Color.white.opacity(0.06)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    var glassHighlight: LinearGradient {
        LinearGradient(
            colors: [
                Color.white.opacity(isHovering ? 0.9 : 0.75),
                Color.white.opacity(0.25),
                Color.clear
            ],
            startPoint: .top,
            endPoint: .center
        )
    }

    var glassShade: LinearGradient {
        LinearGradient(
            colors: [
                Color.black.opacity(0.35),
                Color.clear
            ],
            startPoint: .bottom,
            endPoint: .top
        )
    }

    var outlineDark: Color {
        Color.black.opacity(0.7)
    }

    var outlineLight: Color {
        Color.white.opacity(0.75)
    }


    var shouldShowText: Bool {
        return (isHovering && state.status == .idle)
            || state.status == .recording
            || state.status == .transcribing
            || state.status == .error
    }

    var stateText: String {
        switch state.status {
        case .idle: return "Start"
        case .recording: return "Listening"
        case .transcribing: return "Thinking"
        case .error: return "Error"
        }
    }

    var stateTextColor: Color {
        switch state.status {
        case .transcribing:
            return Color.secondary
        case .idle:
            return Color.secondary
        default:
            return Color.primary
        }
    }

    @ViewBuilder
    var statusIndicator: some View {
        switch state.status {
        case .idle:
            Image(systemName: "mic.fill")
                .font(.system(size: 12, weight: .semibold))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(Color.primary)
        case .recording:
            RecordingIndicator()
        case .transcribing:
            ThinkingIndicator()
        case .error:
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Color.orange)
        }
    }
}

private struct RecordingIndicator: View {
    @State private var pulse = false

    var body: some View {
        ZStack {
            Circle()
                .fill(Color.red)
                .frame(width: 7, height: 7)

            Circle()
                .stroke(Color.red.opacity(0.45), lineWidth: 2)
                .frame(width: 16, height: 16)
                .scaleEffect(pulse ? 1.0 : 0.6)
                .opacity(pulse ? 0.0 : 0.6)
        }
        .onAppear {
            withAnimation(.easeOut(duration: 1.2).repeatForever(autoreverses: false)) {
                pulse = true
            }
        }
    }
}

private struct ThinkingIndicator: View {
    @State private var spin = false
    @State private var pulse = false
    @State private var shimmer = false

    var body: some View {
        ZStack {
            Circle()
                .strokeBorder(rainbowGradient, lineWidth: 2.4)
                .frame(width: 16, height: 16)
                .rotationEffect(.degrees(spin ? 360 : 0))
                .animation(.linear(duration: 1.1).repeatForever(autoreverses: false), value: spin)

            Circle()
                .strokeBorder(rainbowGradient, lineWidth: 1.4)
                .frame(width: 19, height: 19)
                .rotationEffect(.degrees(shimmer ? -360 : 0))
                .opacity(0.35)
                .blur(radius: 0.4)
                .animation(.linear(duration: 2.4).repeatForever(autoreverses: false), value: shimmer)

            Circle()
                .strokeBorder(rainbowGradient.opacity(0.55), lineWidth: 1.2)
                .frame(width: 24, height: 24)
                .opacity(pulse ? 0.2 : 0.6)
                .scaleEffect(pulse ? 1.18 : 0.88)
                .blur(radius: 0.2)
                .animation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true), value: pulse)

            Circle()
                .fill(Color.white.opacity(0.9))
                .frame(width: 3, height: 3)
                .shadow(color: Color.white.opacity(0.7), radius: 4)
        }
        .onAppear {
            spin = true
            pulse = true
            shimmer = true
        }
    }

    private var rainbowGradient: AngularGradient {
        AngularGradient(
            gradient: Gradient(colors: [
                Color(red: 0.98, green: 0.41, blue: 0.45),
                Color(red: 1.0, green: 0.64, blue: 0.2),
                Color(red: 0.98, green: 0.9, blue: 0.32),
                Color(red: 0.4, green: 0.9, blue: 0.55),
                Color(red: 0.22, green: 0.78, blue: 0.95),
                Color(red: 0.36, green: 0.55, blue: 0.98),
                Color(red: 0.78, green: 0.48, blue: 0.98),
                Color(red: 0.98, green: 0.41, blue: 0.45)
            ]),
            center: .center
        )
    }
}

class AppState: ObservableObject {
    enum Status {
        case idle
        case recording
        case transcribing
        case error
    }

    @Published var status: Status = .idle
    var toggleRecordingAction: (() -> Void)?
}
