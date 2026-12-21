import AVFoundation
import Foundation
import UIKit

@MainActor
@Observable
final class AudioCueManager: NSObject {
    var voiceCuesEnabled: Bool = true
    var hapticsEnabled: Bool = true
    var onInterruptionBegan: (@MainActor () -> Void)?

    private let synthesizer = AVSpeechSynthesizer()
    private let audioEngine = AVAudioEngine()
    private let playerNode = AVAudioPlayerNode()
    private let chimeFormat = AVAudioFormat(standardFormatWithSampleRate: 44100.0, channels: 1)!
    private let warmUpChimeBuffer: AVAudioPCMBuffer?
    private let jogChimeBuffer: AVAudioPCMBuffer?
    private let walkChimeBuffer: AVAudioPCMBuffer?
    private let coolDownChimeBuffer: AVAudioPCMBuffer?
    private var keepAlivePlayer: AVAudioPlayer?
    private var shouldKeepAlive = false
    private var interruptionObserver: NSObjectProtocol?
    private var routeChangeObserver: NSObjectProtocol?
    private var engineConfigObserver: NSObjectProtocol?
    private let isRunningTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil

    override init() {
        // Pre-generate marimba/kalimba PCM buffers once on initialization
        // Warm-Up: C3 (130.81 Hz) -> C4 (261.63 Hz) -> C5 (523.25 Hz)
        // Jog: C4 (261.63 Hz) -> C5 (523.25 Hz)
        // Walk: C5 (523.25 Hz) -> C4 (261.63 Hz)
        // Cool-Down: C5 (523.25 Hz) -> C4 (261.63 Hz) -> C3 (130.81 Hz)
        self.warmUpChimeBuffer = Self.makeChimeBuffer(frequencies: [130.81, 261.63, 523.25], format: chimeFormat)
        self.jogChimeBuffer = Self.makeChimeBuffer(frequencies: [261.63, 523.25], format: chimeFormat)
        self.walkChimeBuffer = Self.makeChimeBuffer(frequencies: [523.25, 261.63], format: chimeFormat)
        self.coolDownChimeBuffer = Self.makeChimeBuffer(frequencies: [523.25, 261.63, 130.81], format: chimeFormat)
        super.init()
        setupAudioEngine()
        setupInterruptionObserver()
        setupRouteChangeObserver()
    }

    func configureAudioSession() {
        guard !isRunningTests else { return }
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
        } catch {
            // Audio session configuration failed; continue silently without crashing
        }
    }

    func deactivateAudioSession() {
        stopBackgroundKeepAlive()
        guard !isRunningTests else { return }
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        playerNode.stop()
        if audioEngine.isRunning {
            audioEngine.stop()
        }
        let session = AVAudioSession.sharedInstance()
        try? session.setActive(false, options: .notifyOthersOnDeactivation)
    }

    func startBackgroundKeepAlive() {
        shouldKeepAlive = true
        guard !isRunningTests else { return }
        configureAudioSession()
        if let player = keepAlivePlayer {
            if !player.isPlaying {
                player.play()
            }
            return
        }
        guard let silence = Self.makeToneWAV(frequency: 0, duration: 1.0, amplitude: 0.0) else { return }
        do {
            let player = try AVAudioPlayer(data: silence)
            player.numberOfLoops = -1
            player.volume = 0.0
            player.prepareToPlay()
            player.play()
            keepAlivePlayer = player
        } catch {
            // Keep-alive fallback silently
        }
    }

    func stopBackgroundKeepAlive() {
        shouldKeepAlive = false
        keepAlivePlayer?.stop()
        keepAlivePlayer = nil
    }

    func announceInterval(_ interval: WorkoutInterval) {
        playChime(for: interval.type)
        triggerHaptic(for: interval.type)
    }

    func announceCompletion(_ message: String) {
        playChime(for: .warmUp)
        triggerHaptic(for: .warmUp)
        guard voiceCuesEnabled, !isRunningTests else { return }
        speak(message)
    }

    func announceInclineChange(_ inclinePercent: Double) {
        playChime(for: .walk)
        if hapticsEnabled, !isRunningTests {
            let impact = UIImpactFeedbackGenerator(style: .heavy)
            impact.prepare()
            impact.impactOccurred()
        }
        guard voiceCuesEnabled, !isRunningTests else { return }
        let formatted = inclinePercent.truncatingRemainder(dividingBy: 1.0) == 0
            ? String(format: "%.0f", inclinePercent)
            : String(format: "%.1f", inclinePercent)
        speak("Set incline to \(formatted) percent.")
    }

    func speak(_ text: String, delay: TimeInterval = 0) {
        guard !isRunningTests else { return }
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate
        utterance.volume = 0.95
        utterance.preUtteranceDelay = delay
        synthesizer.speak(utterance)
    }

    private func setupAudioEngine() {
        audioEngine.attach(playerNode)
        audioEngine.connect(playerNode, to: audioEngine.mainMixerNode, format: chimeFormat)
        guard !isRunningTests else { return }
        audioEngine.prepare()
    }

    private func ensureEngineRunning() -> Bool {
        guard !isRunningTests else { return false }
        if !audioEngine.isRunning {
            do {
                try audioEngine.start()
            } catch {
                return false
            }
        }
        return audioEngine.isRunning
    }

    private func playChime(for type: IntervalType) {
        guard !isRunningTests else { return }
        let buffer: AVAudioPCMBuffer? = switch type {
        case .warmUp:
            warmUpChimeBuffer
        case .jog:
            jogChimeBuffer
        case .walk:
            walkChimeBuffer
        case .coolDown:
            coolDownChimeBuffer
        }
        guard let buffer, ensureEngineRunning() else { return }
        playerNode.stop()
        playerNode.scheduleBuffer(buffer, at: nil, options: .interrupts, completionHandler: nil)
        if !playerNode.isPlaying {
            playerNode.play()
        }
    }

    private func triggerHaptic(for type: IntervalType) {
        guard hapticsEnabled, !isRunningTests else { return }
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        switch type {
        case .jog:
            generator.notificationOccurred(.success)
        case .walk:
            generator.notificationOccurred(.warning)
        case .warmUp, .coolDown:
            let impact = UIImpactFeedbackGenerator(style: .medium)
            impact.impactOccurred()
        }
    }

    private func setupInterruptionObserver() {
        guard !isRunningTests else { return }
        interruptionObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            let rawType = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            let type = rawType.flatMap(AVAudioSession.InterruptionType.init(rawValue:))
            Task { @MainActor [weak self] in
                guard let self else { return }
                if type == .began {
                    self.playerNode.stop()
                    self.onInterruptionBegan?()
                } else if type == .ended {
                    self.configureAudioSession()
                    _ = self.ensureEngineRunning()
                    if self.shouldKeepAlive {
                        self.startBackgroundKeepAlive()
                    }
                }
            }
        }
    }

    private func setupRouteChangeObserver() {
        guard !isRunningTests else { return }
        routeChangeObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if self.shouldKeepAlive {
                    self.configureAudioSession()
                    _ = self.ensureEngineRunning()
                    self.startBackgroundKeepAlive()
                }
            }
        }
        engineConfigObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange,
            object: audioEngine,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if self.shouldKeepAlive {
                    _ = self.ensureEngineRunning()
                }
            }
        }
    }

    static func formattedDurationPhrase(seconds: Int) -> String {
        if seconds >= 60 && seconds % 60 == 0 {
            let mins = seconds / 60
            return mins == 1 ? "1 minute" : "\(mins) minutes"
        } else if seconds > 60 {
            let mins = seconds / 60
            let secs = seconds % 60
            return "\(mins) minutes \(secs) seconds"
        } else {
            return "\(seconds) seconds"
        }
    }

    nonisolated static func makeChimeBuffer(
        frequencies: [Double],
        format: AVAudioFormat,
        noteSpacing: Double = 0.50,
        noteDuration: Double = 1.30,
        trailingPad: Double = 0.10,
        targetPeak: Float = 0.56
    ) -> AVAudioPCMBuffer? {
        guard !frequencies.isEmpty else { return nil }
        let sampleRate = format.sampleRate
        let totalDuration = Double(frequencies.count - 1) * noteSpacing + noteDuration + trailingPad
        let frameCount = AVAudioFrameCount(sampleRate * totalDuration)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount),
              let channelData = buffer.floatChannelData else {
            return nil
        }
        buffer.frameLength = frameCount
        let samples = channelData[0]
        let count = Int(frameCount)
        for i in 0..<count {
            samples[i] = 0.0
        }

        // Harmonics: (frequency multiplier, amplitude, exponential decay tau in seconds)
        let harmonics: [(mult: Double, amp: Double, tau: Double)] = [
            (1.0, 1.00, 0.48),
            (2.0, 0.25, 0.22),
            (3.0, 0.10, 0.12),
            (4.0, 0.04, 0.06),
            (1.5, 0.06, 0.01) // Soft mallet thump
        ]
        let attackDuration = 0.006
        let releaseFadeDuration = 0.020

        for (noteIndex, freq) in frequencies.enumerated() {
            let startTime = Double(noteIndex) * noteSpacing
            let startSample = max(0, Int(startTime * sampleRate))
            let endSample = min(count, Int((startTime + noteDuration) * sampleRate))

            for i in startSample..<endSample {
                let u = Double(i) / sampleRate - startTime
                var env = 1.0
                if u < attackDuration {
                    env *= 0.5 * (1.0 - cos(.pi * u / attackDuration))
                }
                let remaining = noteDuration - u
                if remaining < releaseFadeDuration {
                    env *= max(0.0, 0.5 * (1.0 - cos(.pi * remaining / releaseFadeDuration)))
                }

                var tone = 0.0
                for h in harmonics {
                    tone += h.amp * exp(-u / h.tau) * sin(2.0 * .pi * (freq * h.mult) * u)
                }
                samples[i] += Float(tone * env)
            }
        }

        var peak: Float = 0.0
        for i in 0..<count {
            let absVal = abs(samples[i])
            if absVal > peak { peak = absVal }
        }
        if peak > 0.0 {
            let scale = targetPeak / peak
            for i in 0..<count {
                samples[i] *= scale
            }
        }
        return buffer
    }

    private static func makeToneWAV(frequency: Double, duration: Double, amplitude: Double = 0.45, sampleRate: Double = 44100.0) -> Data? {
        let frameCount = Int(sampleRate * duration)
        let dataSize = frameCount * 2
        var data = Data()

        func appendUInt32(_ value: UInt32) {
            var le = value.littleEndian
            data.append(Data(bytes: &le, count: 4))
        }
        func appendUInt16(_ value: UInt16) {
            var le = value.littleEndian
            data.append(Data(bytes: &le, count: 2))
        }

        // RIFF header
        data.append(contentsOf: "RIFF".utf8)
        appendUInt32(UInt32(36 + dataSize))
        data.append(contentsOf: "WAVE".utf8)
        data.append(contentsOf: "fmt ".utf8)
        appendUInt32(16)
        appendUInt16(1) // PCM
        appendUInt16(1) // Mono
        appendUInt32(UInt32(sampleRate))
        appendUInt32(UInt32(sampleRate * 2))
        appendUInt16(2)
        appendUInt16(16)
        data.append(contentsOf: "data".utf8)
        appendUInt32(UInt32(dataSize))

        for i in 0..<frameCount {
            let t = Double(i) / sampleRate
            let envelope = min(1.0, t / 0.015) * min(1.0, (duration - t) / 0.04)
            let sample = amplitude == 0 ? 0.0 : sin(2.0 * .pi * frequency * t) * envelope * amplitude
            var intSample = Int16(max(-1.0, min(1.0, sample)) * Double(Int16.max)).littleEndian
            data.append(Data(bytes: &intSample, count: 2))
        }
        return data
    }
}
