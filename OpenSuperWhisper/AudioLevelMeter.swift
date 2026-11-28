import Accelerate
import AVFoundation
import Combine

/// Rolling history of smoothed microphone levels (0...1), newest last.
struct AudioLevelMeter {
    static let floorDecibels: Float = -50
    static let ceilingDecibels: Float = -10
    private static let attack: Float = 0.6
    private static let release: Float = 0.15

    private(set) var levels: [Float]
    private var smoothed: Float = 0

    init(barCount: Int) {
        levels = Array(repeating: 0, count: barCount)
    }

    static func normalizedLevel(rms: Float) -> Float {
        guard rms > 0 else { return 0 }
        let decibels = 20 * log10(rms)
        let level = (decibels - floorDecibels) / (ceilingDecibels - floorDecibels)
        return min(max(level, 0), 1)
    }

    mutating func push(rms: Float) {
        let target = Self.normalizedLevel(rms: rms)
        let factor = target > smoothed ? Self.attack : Self.release
        smoothed += (target - smoothed) * factor
        levels.removeFirst()
        levels.append(smoothed)
    }

    mutating func reset() {
        smoothed = 0
        levels = Array(repeating: 0, count: levels.count)
    }
}

/// Publishes the live level history for the recording indicator.
final class AudioLevelMonitor: ObservableObject {
    static let barCount = 11

    @Published private(set) var levels: [Float]
    private var meter = AudioLevelMeter(barCount: AudioLevelMonitor.barCount)

    init() {
        levels = meter.levels
    }

    /// Called from the audio tap; publishes on the main thread.
    func report(_ buffer: AVAudioPCMBuffer) {
        let rms = Self.rms(of: buffer)
        DispatchQueue.main.async {
            self.meter.push(rms: rms)
            self.levels = self.meter.levels
        }
    }

    func reset() {
        DispatchQueue.main.async {
            self.meter.reset()
            self.levels = self.meter.levels
        }
    }

    private static func rms(of buffer: AVAudioPCMBuffer) -> Float {
        guard let samples = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return 0 }
        var value: Float = 0
        vDSP_rmsqv(samples, buffer.stride, &value, vDSP_Length(buffer.frameLength))
        return value
    }
}
