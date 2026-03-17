import AVFoundation
import Foundation

final class AudioRecorder: NSObject {
    private var audioEngine: AVAudioEngine?
    private var audioFile: AVAudioFile?
    private let temporaryDirectory = FileManager.default.temporaryDirectory
    private let targetFormat = AVAudioFormat(
        commonFormat: .pcmFormatFloat32,
        sampleRate: 16000,
        channels: 1,
        interleaved: false
    )

    var onSampleBuffer: (([Float]) -> Void)?

    // We'll store the URL of the current recording here
    private(set) var currentRecordingURL: URL?

    func startRecording() throws {
        let fileName = UUID().uuidString + ".wav"
        let fileURL = temporaryDirectory.appendingPathComponent(fileName)
        currentRecordingURL = fileURL

        let engine = AVAudioEngine()
        let input = engine.inputNode

        guard let targetFormat = targetFormat else {
            throw NSError(domain: "AudioRecorder", code: 2, userInfo: [NSLocalizedDescriptionKey: "Failed to create target audio format"]) 
        }

        audioFile = try AVAudioFile(forWriting: fileURL, settings: targetFormat.settings)

        input.installTap(onBus: 0, bufferSize: 1024, format: targetFormat) { [weak self] buffer, _ in
            self?.handleTap(buffer: buffer)
        }

        engine.prepare()
        try engine.start()
        audioEngine = engine

        print("Recording started at \(fileURL.path)")
    }

    func stopRecording() -> URL? {
        audioEngine?.inputNode.removeTap(onBus: 0)
        audioEngine?.stop()
        audioEngine = nil
        audioFile = nil
        print("Recording stopped.")
        return currentRecordingURL
    }

    private func handleTap(buffer: AVAudioPCMBuffer) {
        do {
            try audioFile?.write(from: buffer)
        } catch {
            print("Audio file write error: \(error)")
        }

        guard let channelData = buffer.floatChannelData else { return }
        let frameLength = Int(buffer.frameLength)
        let samples = Array(UnsafeBufferPointer(start: channelData[0], count: frameLength))
        onSampleBuffer?(samples)
    }
}
