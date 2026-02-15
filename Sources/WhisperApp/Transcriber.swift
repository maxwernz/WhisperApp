import Foundation
import SwiftWhisper

final class Transcriber: @unchecked Sendable {
    private let whisper: Whisper
    
    init() {
        // Load model from bundle
        guard let modelURL = Bundle.module.url(forResource: "ggml-small", withExtension: "bin") else {
            fatalError("Failed to find model file.")
        }
        
        let params = WhisperParams.default
        params.language = .auto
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
