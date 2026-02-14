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
    
    var isRecording = false
    
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Initialize Components
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "mic", accessibilityDescription: "Whisper App")
        }
        
        setupMenu()
        
        audioRecorder = AudioRecorder()
        
        // Get API Key from Environment Variable
        guard let apiKey = ProcessInfo.processInfo.environment["OPENAI_API_KEY"] else {
            print("ERROR: OPENAI_API_KEY environment variable not set.")
            let alert = NSAlert()
            alert.messageText = "Missing API Key"
            alert.informativeText = "Please set the OPENAI_API_KEY environment variable."
            alert.runModal()
            NSApp.terminate(nil)
            return
        }
        
        transcriber = Transcriber(apiKey: apiKey)
        inputInjector = InputInjector()
        hotkeyManager = HotkeyManager()
        
        hotkeyManager.onKeyDown = { [weak self] in
            self?.toggleRecording()
        }
        
        // Request permissions
        requestMicrophonePermission()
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
            self.statusItem.button?.image = NSImage(systemSymbolName: "hourglass", accessibilityDescription: "Transcribing")
        }
        NSSound(named: "Tink")?.play() // End recording sound
        
        Task {
            do {
                let text = try await transcriber.transcribe(audioFileURL: fileURL)
                print("Transcribed text: \(text)")
                
                DispatchQueue.main.async {
                    self.inputInjector.inject(text)
                    self.statusItem.button?.image = NSImage(systemSymbolName: "mic", accessibilityDescription: "Idle")
                }
            } catch {
                print("Transcription failed: \(error)")
                DispatchQueue.main.async {
                    self.statusItem.button?.image = NSImage(systemSymbolName: "exclamationmark.triangle", accessibilityDescription: "Error")
                    // Reset to idle after a delay
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                        self.statusItem.button?.image = NSImage(systemSymbolName: "mic", accessibilityDescription: "Idle")
                    }
                }
            }
        }
    }
}
