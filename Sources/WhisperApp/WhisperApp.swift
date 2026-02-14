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
    var hotkeyManager: HotkeyManager!
    
    var window: NSWindow!
    var appState = AppState()
    
    var isRecording = false
    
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
        
        // Wire up validation and actions
        appState.toggleRecordingAction = { [weak self] in
            print("Toggle recording triggered from UI")
            self?.toggleRecording()
        }
        
        hotkeyManager = HotkeyManager()
        hotkeyManager.onKeyDown = { [weak self] in
            print("Toggle recording triggered from Hotkey")
            self?.toggleRecording()
        }
        
        // Request permissions
        requestMicrophonePermission()
    }
    
    func setupFloatingWindow() {
        let contentView = FloatingView(state: appState)
        let hostingController = NSHostingController(rootView: contentView)
        
        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 300, height: 80),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        
        window.contentViewController = hostingController
        window.backgroundColor = .clear
        window.isOpaque = false
        window.hasShadow = true
        window.level = .floating
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.center()
        
        // Move to bottom center
        if let screen = NSScreen.main {
            let screenRect = screen.visibleFrame
            let windowRect = window.frame
            let x = screenRect.midX - (windowRect.width / 2)
            let y = screenRect.minY + 20 // 50px from bottom
            window.setFrameOrigin(NSPoint(x: x, y: y))
        }
        
        // Initially show it (or hide it effectively)
        window.orderFront(nil)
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
        do {
            try audioRecorder.startRecording()
            isRecording = true
            DispatchQueue.main.async {
                self.appState.status = .recording
                self.statusItem.button?.image = NSImage(systemSymbolName: "record.circle", accessibilityDescription: "Recording")
            }
            // Add a sound or visual cue here
            NSSound(named: "Tink")?.play()
        } catch {
            print("Failed to start recording: \(error)")
        }
    }
    
    func stopRecording() {
        guard let fileURL = audioRecorder.stopRecording() else { return }
        isRecording = false
        
        DispatchQueue.main.async {
            self.appState.status = .transcribing
            self.statusItem.button?.image = NSImage(systemSymbolName: "hourglass", accessibilityDescription: "Transcribing")
        }
        NSSound(named: "Tink")?.play() // End recording sound
        
        Task {
            do {
                let text = try await transcriber.transcribe(audioFileURL: fileURL)
                print("Transcribed text: \(text)")
                
                DispatchQueue.main.async {
                    self.inputInjector.inject(text)
                    self.appState.status = .idle
                    self.statusItem.button?.image = NSImage(systemSymbolName: "mic", accessibilityDescription: "Idle")
                }
            } catch {
                print("Transcription failed: \(error)")
                DispatchQueue.main.async {
                    self.appState.status = .error
                    self.statusItem.button?.image = NSImage(systemSymbolName: "exclamationmark.triangle", accessibilityDescription: "Error")
                    // Reset to idle after a delay
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                        self.appState.status = .idle
                        self.statusItem.button?.image = NSImage(systemSymbolName: "mic", accessibilityDescription: "Idle")
                    }
                }
            }
        }
    }
}
