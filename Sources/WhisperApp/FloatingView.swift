import SwiftUI

struct FloatingView: View {
    @ObservedObject var state: AppState
    @State private var gradientRotation: Double = 0
    @State private var isHovering = false
    
    var body: some View {
        // Outer frame fills the window; capsule is centered inside
        ZStack {
            // The visible capsule
            capsuleContent
                .frame(width: currentWidth, height: currentHeight)
                .background(capsuleBackground)
                .clipShape(Capsule())
                .shadow(color: Color.black.opacity(0.3), radius: 4, x: 0, y: 2)
                .overlay(
                    Capsule()
                        .stroke(Color.white.opacity(0.2), lineWidth: 0.5)
                )
        }
        .frame(width: 200, height: 40) // Fixed window-sized frame
        .contentShape(Rectangle()) // Whole area responds to hover
        .onHover { hover in
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                isHovering = hover
            }
        }
        .onTapGesture {
            state.toggleRecordingAction?()
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.7), value: state.status)
        .animation(.spring(response: 0.4, dampingFraction: 0.7), value: isHovering)
    }
    
    // MARK: - Content
    
    @ViewBuilder
    var capsuleContent: some View {
        if state.status == .idle && !isHovering {
            // Idle: just tiny bar, no content
            Color.clear
        } else {
            HStack(spacing: 6) {
                Image(systemName: stateIcon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.white)
                
                if shouldShowText {
                    Text(stateText)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.white)
                        .fixedSize()
                }
            }
            .transition(.opacity.combined(with: .scale))
        }
    }
    
    // MARK: - Background
    
    @ViewBuilder
    var capsuleBackground: some View {
        if state.status == .transcribing {
            LinearGradient(
                gradient: Gradient(colors: [Color.purple, Color.blue, Color.pink, Color.purple]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .hueRotation(.degrees(gradientRotation))
            .onAppear {
                withAnimation(.linear(duration: 5.0).repeatForever(autoreverses: false)) {
                    gradientRotation = 360
                }
            }
        } else {
            backgroundColor
        }
    }
    
    // MARK: - Dynamic Properties
    
    var currentWidth: CGFloat {
        if state.status == .idle && !isHovering {
            return 40
        }
        if state.status == .recording {
            return 110
        }
        if state.status == .transcribing {
            return 130
        }
        return 100 // Hovering idle
    }
    
    var currentHeight: CGFloat {
        if state.status == .idle && !isHovering {
            return 6
        }
        return 32
    }
    
    var backgroundColor: Color {
        switch state.status {
        case .recording:
            return Color.red.opacity(0.9)
        case .error:
            return Color.yellow
        default:
            return isHovering ? Color.black.opacity(0.8) : Color.white.opacity(0.3)
        }
    }
    
    var shouldShowText: Bool {
        return (isHovering && state.status == .idle)
            || state.status == .recording
            || state.status == .transcribing
    }
    
    var stateIcon: String {
        switch state.status {
        case .idle: return "mic.fill"
        case .recording: return "waveform"
        case .transcribing: return "sparkles"
        case .error: return "exclamationmark.triangle"
        }
    }
    
    var stateText: String {
        switch state.status {
        case .idle: return "Start"
        case .recording: return "Listening"
        case .transcribing: return "Thinking..."
        case .error: return "Error"
        }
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
