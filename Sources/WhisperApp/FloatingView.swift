import SwiftUI

struct FloatingView: View {
    @ObservedObject var state: AppState
    @State private var isHovering = false
    
    var body: some View {
        ZStack {
            // Background Capsule
            Capsule()
                .fill(backgroundColor)
                .frame(width: currentWidth, height: currentHeight)
                .shadow(color: Color.black.opacity(0.3), radius: 4, x: 0, y: 2)
                .overlay(
                    // Subtle border in idle state to be visible on dark backgrounds
                    Capsule()
                        .stroke(Color.white.opacity(0.2), lineWidth: 0.5)
                )
            
            // Content
            HStack(spacing: 6) {
                if state.status != .idle || isHovering {
                    Image(systemName: stateIcon)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.white)
                        .transition(.scale.combined(with: .opacity))
                }
                
                if shouldShowText {
                    Text(stateText)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.white)
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                        .fixedSize()
                }
            }
        }
        .frame(width: 200, height: 40) // Container frame to allow expansion without clipping
        .contentShape(Rectangle()) // Make the whole area hoverable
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
    
    // MARK: - Dynamic Properties
    
    var currentWidth: CGFloat {
        if state.status == .idle && !isHovering {
            return 60 // Minimal small bar
        }
        if state.status == .recording {
            return 110
        }
        if state.status == .transcribing {
            return 130
        }
        // Hovering idle
        return 100
    }
    
    var currentHeight: CGFloat {
        if state.status == .idle && !isHovering {
            return 8 // Very thin bar
        }
        return 32 // Expanded height
    }
    
    var backgroundColor: Color {
        switch state.status {
        case .recording: return Color.red.opacity(0.9)
        case .transcribing: return Color.blue.opacity(0.9)
        case .error: return Color.yellow
        default:
            return isHovering ? Color.black.opacity(0.8) : Color.white.opacity(0.2)
        }
    }
    
    var shouldShowText: Bool {
        return (isHovering && state.status == .idle) || state.status == AppState.Status.recording || state.status == AppState.Status.transcribing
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
