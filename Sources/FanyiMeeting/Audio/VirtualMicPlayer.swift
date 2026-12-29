import Foundation
import AVFoundation

/// Plays 16 kHz / 16-bit mono PCM (from TTS) out through a chosen output device
/// — normally the BlackHole virtual mic, which the meeting app uses as its input.
/// Falls back to the system default output if the named device isn't found.
final class VirtualMicPlayer {
    /// Name (substring) of the output device to route to, e.g. "BlackHole".
    var deviceNameHint = "BlackHole"

    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let format = AVAudioFormat(commonFormat: .pcmFormatFloat32,
                                       sampleRate: 16000, channels: 1, interleaved: false)!
    private var prepared = false

    /// Whether the configured virtual device was found and routed.
    private(set) var routedToVirtualDevice = false

    func play(pcm16k: Data) async throws {
        try ensureRunning()
        guard let buffer = Self.makeBuffer(pcm16k, format: format) else { return }
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            player.scheduleBuffer(buffer, at: nil, options: []) { continuation.resume() }
            if !player.isPlaying { player.play() }
        }
    }

    private func ensureRunning() throws {
        if prepared {
            if !engine.isRunning { try engine.start() }
            return
        }
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        if let device = AudioDevices.find(named: deviceNameHint) {
            try? AudioDevices.setOutputDevice(engine, device)
            routedToVirtualDevice = true
        }
        engine.prepare()
        try engine.start()
        prepared = true
    }

    private static func makeBuffer(_ pcm: Data, format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let frames = pcm.count / MemoryLayout<Int16>.size
        guard frames > 0,
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames)),
              let channel = buffer.floatChannelData else { return nil }
        buffer.frameLength = AVAudioFrameCount(frames)
        pcm.withUnsafeBytes { raw in
            let samples = raw.bindMemory(to: Int16.self)
            let out = channel[0]
            for i in 0..<frames { out[i] = Float(samples[i]) / 32768.0 }
        }
        return buffer
    }
}
