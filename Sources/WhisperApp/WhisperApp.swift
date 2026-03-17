import Cocoa
import SwiftUI
import AVFoundation

@main
struct WhisperApp {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.run()
    }
}

@MainActor
class AppDelegate: NSObject, NSApplicationDelegate {
    var statusItem: NSStatusItem!
    var audioRecorder: AudioRecorder!
    var transcriber: Transcriber!
    var inputInjector: InputInjector!
    var liveTranscriber: LiveTranscriber!
    var hotkeyManager: HotkeyManager!
    
    var window: NSWindow!
    var appState = AppState()

    var isRecording = false
    private let liveTranscriptionMode: LiveTranscriptionMode = .balanced
    
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Initialize Components
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "mic", accessibilityDescription: "Whisper App")
        }
        
        setupMenu()
        setupFloatingWindow()
        
        audioRecorder = AudioRecorder()

        // Local Transcriber does not need API Key
        transcriber = Transcriber()
        inputInjector = InputInjector()
        liveTranscriber = LiveTranscriber(
            transcriber: transcriber,
            inputInjector: inputInjector,
            config: LiveTranscriptionConfig.forMode(liveTranscriptionMode)
        )
        let liveTranscriber = liveTranscriber
        audioRecorder.onSampleBuffer = { samples in
            Task {
                await liveTranscriber.appendSamples(samples)
            }
        }
        
        // Wire up validation and actions
        appState.toggleRecordingAction = { [weak self] in
            self?.toggleRecording()
        }
        
        hotkeyManager = HotkeyManager()
        hotkeyManager.onKeyDown = { [weak self] in
            self?.toggleRecording()
        }
        
        // Request permissions
        requestMicrophonePermission()
    }
    
    func setupFloatingWindow() {
        let contentView = FloatingView(state: appState)
        let hostingController = NSHostingController(rootView: contentView)
        
        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: UIConstants.floatingWindowWidth, height: UIConstants.floatingWindowHeight),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        
        window.contentViewController = hostingController
        window.backgroundColor = .clear
        window.isOpaque = false
        window.hasShadow = false
        window.level = .floating
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        
        // Force the window to the exact size we want
        window.setContentSize(NSSize(width: UIConstants.floatingWindowWidth, height: UIConstants.floatingWindowHeight))
        
        // Show and center
        window.orderFront(nil)
        centerWindow()
        
        // Listen for screen changes (e.g. plugging in a monitor)
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in
                self?.centerWindow()
            }
        }
    }
    
    func centerWindow() {
        guard let window = window else { return }
        
        // Find screen with mouse cursor
        let mouseLocation = NSEvent.mouseLocation
        let targetScreen = NSScreen.screens.first { NSMouseInRect(mouseLocation, $0.frame, false) } ?? NSScreen.main
        
        guard let screen = targetScreen else { return }
        
        // Place near the visual center, within the visible frame (avoid Dock/menu bar).
        let visibleFrame = screen.visibleFrame

        let centeredX = visibleFrame.midX - (UIConstants.floatingWindowWidth / 2)
        let targetY = visibleFrame.minY + UIConstants.floatingWindowMargin

        let x = min(max(visibleFrame.minX, centeredX), visibleFrame.maxX - UIConstants.floatingWindowWidth)
        let y = min(max(visibleFrame.minY, targetY), visibleFrame.maxY - UIConstants.floatingWindowHeight)

        window.setFrameOrigin(NSPoint(x: x, y: y))
    }
    
    func setupMenu() {
        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        statusItem.menu = menu
    }
    
    func requestMicrophonePermission() {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            print("Microphone access authorized.")
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .audio) { granted in
                if granted {
                    print("Microphone access granted.")
                } else {
                    print("Microphone access denied.")
                }
            }
        case .denied, .restricted:
            print("Microphone access denied/restricted.")
        @unknown default:
            break
        }
    }
    
    func toggleRecording() {
        if isRecording {
            stopRecording()
        } else {
            startRecording()
        }
    }
    
    func startRecording() {
        // Move the UI to the current screen
        centerWindow()
        
        do {
            try audioRecorder.startRecording()
            isRecording = true
            appState.status = .recording
            statusItem.button?.image = NSImage(systemSymbolName: "record.circle", accessibilityDescription: "Recording")
            Task {
                await liveTranscriber.start()
            }
            NSSound(named: "Tink")?.play()
        } catch {
            print("Failed to start recording: \(error)")
        }
    }
    
    func stopRecording() {
        let fileURL = audioRecorder.stopRecording()
        isRecording = false
        Task {
            await liveTranscriber.stop()
        }

        guard let fileURL else { return }
        
        appState.status = .transcribing
        statusItem.button?.image = NSImage(systemSymbolName: "hourglass", accessibilityDescription: "Transcribing")
        NSSound(named: "Tink")?.play()
        
        Task {
            do {
                let text = try await transcriber.transcribe(audioFileURL: fileURL)
                print("Transcribed text: \(text)")
                
                await liveTranscriber.applyFinalText(text)
                appState.status = .idle
                statusItem.button?.image = NSImage(systemSymbolName: "mic", accessibilityDescription: "Idle")
            } catch {
                print("Transcription failed: \(error)")
                appState.status = .error
                statusItem.button?.image = NSImage(systemSymbolName: "exclamationmark.triangle", accessibilityDescription: "Error")
                // Reset to idle after a delay
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                appState.status = .idle
                statusItem.button?.image = NSImage(systemSymbolName: "mic", accessibilityDescription: "Idle")
            }
        }
    }
}
