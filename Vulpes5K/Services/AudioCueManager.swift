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
    private var chimePlayer: AVAudioPlayer?
    private var keepAlivePlayer: AVAudioPlayer?
    private var shouldKeepAlive = false
    private var interruptionObserver: NSObjectProtocol?
    private let isRunningTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil

    override init() {
        super.init()
        setupInterruptionObserver()
    }

    func configureAudioSession() {
        guard !isRunningTests else { return }
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers, .mixWithOthers])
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
        chimePlayer?.stop()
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

        guard voiceCuesEnabled, !isRunningTests else { return }
        let durationPhrase = Self.formattedDurationPhrase(seconds: interval.durationSeconds)
        let message = "\(interval.type.cueAnnouncement) for \(durationPhrase)."
        speak(message)
    }

    func announceTalkTest() {
        guard voiceCuesEnabled, !isRunningTests else { return }
        speak("Pace check: make sure you could speak a full sentence.")
    }

    func announceStrengthExercise(_ exercise: StrengthExercise, round: Int, totalRounds: Int) {
        playChime(for: .jog)
        triggerHaptic(for: .jog)
        guard voiceCuesEnabled, !isRunningTests else { return }
        speak("Round \(round) of \(totalRounds). \(exercise.name) for \(exercise.durationSeconds) seconds.")
    }

    func announceSwitchSides() {
        playChime(for: .walk)
        triggerHaptic(for: .walk)
        guard voiceCuesEnabled, !isRunningTests else { return }
        speak("Halfway. Switch legs.")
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

    func speak(_ text: String) {
        guard !isRunningTests else { return }
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate
        utterance.volume = 0.95
        synthesizer.speak(utterance)
    }

    private func playChime(for type: IntervalType) {
        guard !isRunningTests else { return }
        let frequency: Double = switch type {
        case .jog: 880.0
        case .walk: 587.33
        case .warmUp, .coolDown: 659.25
        }
        guard let wavData = Self.makeToneWAV(frequency: frequency, duration: 0.18) else { return }
        do {
            chimePlayer = try AVAudioPlayer(data: wavData)
            chimePlayer?.volume = 0.65
            chimePlayer?.play()
        } catch {
            // Fallback silently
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
                    self.onInterruptionBegan?()
                } else if type == .ended {
                    self.configureAudioSession()
                    if self.shouldKeepAlive {
                        self.startBackgroundKeepAlive()
                    }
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
