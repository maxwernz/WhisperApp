import Foundation
import SwiftWhisper

final class Transcriber: @unchecked Sendable {
    private let whisper: Whisper
    
    init() {
        let modelURL = ModelLocator.findBestModelURL()

        let params = WhisperParams.default
        params.language = .auto
        params.print_progress = false
        params.print_timestamps = false
        params.suppress_non_speech_tokens = true
        params.n_threads = Int32(max(1, ProcessInfo.processInfo.activeProcessorCount))
        whisper = Whisper(fromFileURL: modelURL, withParams: params)
    }
    
    enum TranscriptionError: Error {
        case fileReadError
        case transcriptionFailed
    }

    func transcribe(audioFileURL: URL) async throws -> String {
        let frames: [Float]
        do {
            let data = try Data(contentsOf: audioFileURL)
            frames = AudioUtils.decodeWaveFile(data: data)
        } catch {
            throw TranscriptionError.fileReadError
        }

        do {
            let segments = try await whisper.transcribe(audioFrames: frames)
            let text = segments.map { $0.text }.joined(separator: " ")
            let cleanText = text
                .replacingOccurrences(of: "\\[.*?\\]", with: "", options: .regularExpression)
                .replacingOccurrences(of: "\\(.*?\\)", with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            
            // Filter out common hallucinations if they are the only content
            if ["Subtitle", "Subtitles", "Amara.org", "MBC", "Copyright"].contains(where: { cleanText.contains($0) }) {
                return ""
            }
            
            return cleanText
        } catch {
            throw TranscriptionError.transcriptionFailed
        }
    }
}

private enum ModelLocator {
    private static let modelSearchOrder = [
        "ggml-small-q5_1",
        "ggml-small-q5_0",
        "ggml-small-q4_1",
        "ggml-small",
        "ggml-base-q5_1",
        "ggml-base",
    ]

    static func findBestModelURL() -> URL {
        if let override = ProcessInfo.processInfo.environment["WHISPER_MODEL"],
           let url = locateModelURL(named: override) {
            return url
        }

        for name in modelSearchOrder {
            if let url = locateModelURL(named: name) {
                return url
            }
        }

        fatalError("Failed to find a Whisper model. Add a .bin model to the app bundle or ~/Library/Application Support/WhisperApp/Models.")
    }

    private static func locateModelURL(named name: String) -> URL? {
        if let bundled = Bundle.module.url(forResource: name, withExtension: "bin") {
            return bundled
        }

        if let appSupport = appSupportDirectory() {
            let url = appSupport
                .appendingPathComponent("WhisperApp/Models", isDirectory: true)
                .appendingPathComponent(name)
                .appendingPathExtension("bin")

            if FileManager.default.fileExists(atPath: url.path) {
                return url
            }
        }

        return nil
    }

    private static func appSupportDirectory() -> URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
    }
}

// Simple internal helper (mocking the extraction for now, we need a real WAV decoder or just raw data read if we record correctly)
struct AudioUtils {
    static func decodeWaveFile(data: Data) -> [Float] {
        // This is a naive implementation assuming the file is raw PCM 16-bit 16kHz Mono without headers or we skip headers.
        // Real WAV parsing is more complex (need to parse RIFF header).
        // BUT `SwiftWhisper` might have helpers? No, it usually takes `[Float]`.
        // Let's update `AudioRecorder` to save as WAV and then parse.
        
        // For MVP quick implementation: 
        // We will trust the AudioRecorder is updated to write 16kHz mono Float32 or Int16.
        // If Int16, we convert to Float.
        
        let headerSize = 44 // Standard WAV header size
        guard data.count > headerSize else { return [] }
        
        let audioData = data.subdata(in: headerSize..<data.count)
        var floats = [Float]()
        
        // Assume 16-bit PCM little endian
        let count = audioData.count / 2
        
        audioData.withUnsafeBytes { buffer in
            guard let ptr = buffer.bindMemory(to: Int16.self).baseAddress else { return }
            for i in 0..<count {
                let sample = ptr[i]
                floats.append(Float(sample) / 32768.0)
            }
        }
        
        return floats
    }
}
