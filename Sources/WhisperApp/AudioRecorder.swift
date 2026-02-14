import AVFoundation
import Foundation

@MainActor
final class AudioRecorder: NSObject, AVAudioRecorderDelegate {
    private var audioRecorder: AVAudioRecorder?
    private let temporaryDirectory = FileManager.default.temporaryDirectory
    
    // We'll store the URL of the current recording here
    private(set) var currentRecordingURL: URL?
    
    override init() {
        super.init()
        // Initialize session (though for CLI apps AVAudioSession is sometimes tricky or not needed the same way as iOS, 
        // but explicit requestRecordPermission is good practice or just rely on system prompt).
        // On macOS, we don't strictly calculate AVAudioSession the same way as iOS for some things, but let's stick to standard AVFoundation.
        // Actually, AVAudioSession is available on macOS since 10.14? Wait, AVAudioSession IS available on macOS.
        // However, for a CLI/Menu bar app, we might just use AVCaptureDevice if needed, but AVAudioRecorder is standard.
    }
    
    func startRecording() throws {
        let fileName = UUID().uuidString + ".wav"
        let fileURL = temporaryDirectory.appendingPathComponent(fileName)
        currentRecordingURL = fileURL
        
        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatLinearPCM),
            AVSampleRateKey: 16000,
            AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsFloatKey: false
        ]
        
        do {
            audioRecorder = try AVAudioRecorder(url: fileURL, settings: settings)
            audioRecorder?.delegate = self
            if audioRecorder?.record() == true {
                print("Recording started at \(fileURL.path)")
            } else {
                throw NSError(domain: "AudioRecorder", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to start recording"])
            }
        } catch {
            print("Error setting up audio recorder: \(error)")
            throw error
        }
    }
    
    func stopRecording() -> URL? {
        audioRecorder?.stop()
        audioRecorder = nil
        print("Recording stopped.")
        return currentRecordingURL
    }
}
