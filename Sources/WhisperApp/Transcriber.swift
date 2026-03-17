import AVFoundation
import Foundation
import SwiftWhisper

actor Transcriber {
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
            frames = try AudioUtils.loadAudioFile(url: audioFileURL)
        } catch {
            throw TranscriptionError.fileReadError
        }

        return try await transcribe(audioFrames: frames)
    }

    func transcribe(audioFrames: [Float]) async throws -> String {
        do {
            let segments = try await whisper.transcribe(audioFrames: audioFrames)
            let text = segments.map { $0.text }.joined(separator: " ")
            return cleanText(from: text)
        } catch {
            throw TranscriptionError.transcriptionFailed
        }
    }

    private func cleanText(from text: String) -> String {
        let cleanText = text
            .replacingOccurrences(of: "\\[.*?\\]", with: "", options: [.regularExpression])
            .replacingOccurrences(of: "\\(.*?\\)", with: "", options: [.regularExpression])
            .trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)

        if ["Subtitle", "Subtitles", "Amara.org", "MBC", "Copyright"].contains(where: { cleanText.contains($0) }) {
            return ""
        }

        return cleanText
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

struct AudioUtils {
    static func loadAudioFile(url: URL) throws -> [Float] {
        let file = try AVAudioFile(forReading: url)
        let fileFormat = file.processingFormat

        let frameCount = AVAudioFrameCount(file.length)
        guard let fileBuffer = AVAudioPCMBuffer(pcmFormat: fileFormat, frameCapacity: frameCount) else {
            return []
        }

        try file.read(into: fileBuffer)

        let frameLength = Int(fileBuffer.frameLength)

        switch fileFormat.commonFormat {
        case .pcmFormatFloat32:
            guard let channelData = fileBuffer.floatChannelData else { return [] }
            return Array(UnsafeBufferPointer(start: channelData[0], count: frameLength))
        case .pcmFormatInt16:
            guard let channelData = fileBuffer.int16ChannelData else { return [] }
            let int16Pointer = channelData[0]
            return (0..<frameLength).map { Float(int16Pointer[$0]) / 32768.0 }
        default:
            return []
        }
    }
}
