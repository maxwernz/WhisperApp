import Foundation

enum LiveTranscriptionMode {
    case lowestLatency
    case balanced
    case maxAccuracy
}

struct LiveTranscriptionConfig {
    let mode: LiveTranscriptionMode
    let sampleRate: Double
    let initialDelay: TimeInterval
    let updateInterval: TimeInterval
    let windowDuration: TimeInterval
    let minSamples: Int

    static func forMode(_ mode: LiveTranscriptionMode) -> LiveTranscriptionConfig {
        let sampleRate = 16000.0
        switch mode {
        case .lowestLatency:
            return LiveTranscriptionConfig(
                mode: mode,
                sampleRate: sampleRate,
                initialDelay: 1.0,
                updateInterval: 1.0,
                windowDuration: 4.0,
                minSamples: Int(sampleRate * 0.8)
            )
        case .balanced:
            return LiveTranscriptionConfig(
                mode: mode,
                sampleRate: sampleRate,
                initialDelay: 1.5,
                updateInterval: 2.0,
                windowDuration: 6.0,
                minSamples: Int(sampleRate * 1.2)
            )
        case .maxAccuracy:
            return LiveTranscriptionConfig(
                mode: mode,
                sampleRate: sampleRate,
                initialDelay: 2.0,
                updateInterval: 3.0,
                windowDuration: 10.0,
                minSamples: Int(sampleRate * 2.0)
            )
        }
    }
}

actor LiveTranscriber {
    private let transcriber: Transcriber
    private let inputInjector: InputInjector
    private let config: LiveTranscriptionConfig

    private var samples: [Float] = []
    private var partialText: String = ""
    private var isRunning = false
    private var loopTask: Task<Void, Never>?

    init(transcriber: Transcriber, inputInjector: InputInjector, config: LiveTranscriptionConfig) {
        self.transcriber = transcriber
        self.inputInjector = inputInjector
        self.config = config
    }

    func start() {
        isRunning = true
        partialText = ""
        samples.removeAll(keepingCapacity: true)

        loopTask?.cancel()
        loopTask = Task { [weak self] in
            await self?.runLoop()
        }
    }

    func stop() {
        isRunning = false
        loopTask?.cancel()
        loopTask = nil
    }

    func appendSamples(_ newSamples: [Float]) {
        guard isRunning else { return }
        samples.append(contentsOf: newSamples)
        let maxSamples = Int(config.windowDuration * config.sampleRate)
        if samples.count > maxSamples {
            samples.removeFirst(samples.count - maxSamples)
        }
    }

    func applyFinalText(_ finalText: String) {
        let previousText = partialText
        partialText = ""

        DispatchQueue.main.async { [inputInjector] in
            inputInjector.replace(previousText: previousText, with: finalText)
        }
    }

    private func runLoop() async {
        if config.initialDelay > 0 {
            let initialDelayNanos = UInt64(config.initialDelay * 1_000_000_000)
            try? await Task.sleep(nanoseconds: initialDelayNanos)
        }

        while !Task.isCancelled && isRunning {
            let snapshot = samples
            if snapshot.count >= config.minSamples {
                if let text = try? await transcriber.transcribe(audioFrames: snapshot), !text.isEmpty {
                    updatePartial(text)
                }
            }

            let intervalNanos = UInt64(config.updateInterval * 1_000_000_000)
            try? await Task.sleep(nanoseconds: intervalNanos)
        }
    }

    private func updatePartial(_ newText: String) {
        guard isRunning else { return }
        guard newText != partialText else { return }
        let previousText = partialText
        partialText = newText
        DispatchQueue.main.async { [inputInjector] in
            inputInjector.replace(previousText: previousText, with: newText)
        }
    }
}
