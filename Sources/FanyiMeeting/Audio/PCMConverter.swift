import Foundation
import AVFoundation
import CoreAudio

/// Resamples captured audio (device-rate Float32 mono from the tap) to the
/// 16 kHz / 16-bit / mono PCM that iFlytek RTASR expects, and slices it into
/// 1280-byte frames (~40 ms) for streaming.
final class PCMConverter {
    /// Emitted for every full 1280-byte frame.
    var onFrame: ((Data) -> Void)?

    private let outFormat = AVAudioFormat(commonFormat: .pcmFormatInt16,
                                          sampleRate: 16000, channels: 1, interleaved: true)!
    private var inFormat: AVAudioFormat?
    private var converter: AVAudioConverter?
    private var carry = Data()
    private let frameBytes = 1280

    func process(_ samples: [Float], format: AudioStreamBasicDescription) {
        guard !samples.isEmpty else { return }
        var asbd = format
        if inFormat == nil || inFormat?.streamDescription.pointee.mSampleRate != format.mSampleRate {
            guard let f = AVAudioFormat(streamDescription: &asbd) else { return }
            inFormat = f
            converter = AVAudioConverter(from: f, to: outFormat)
        }
        guard let inFormat, let converter else { return }

        let channels = max(1, Int(inFormat.channelCount))
        let frames = AVAudioFrameCount(samples.count / channels)
        guard frames > 0,
              let inBuf = AVAudioPCMBuffer(pcmFormat: inFormat, frameCapacity: frames) else { return }
        inBuf.frameLength = frames
        if let dst = inBuf.mutableAudioBufferList.pointee.mBuffers.mData {
            dst.copyMemory(from: samples, byteCount: samples.count * MemoryLayout<Float>.size)
        }

        let ratio = outFormat.sampleRate / inFormat.sampleRate
        let outCap = AVAudioFrameCount(Double(frames) * ratio) + 1024
        guard let outBuf = AVAudioPCMBuffer(pcmFormat: outFormat, frameCapacity: outCap) else { return }

        var consumed = false
        var error: NSError?
        converter.convert(to: outBuf, error: &error) { _, status in
            if consumed { status.pointee = .noDataNow; return nil }
            consumed = true
            status.pointee = .haveData
            return inBuf
        }
        guard error == nil, let int16 = outBuf.int16ChannelData, outBuf.frameLength > 0 else { return }

        carry.append(Data(bytes: int16[0], count: Int(outBuf.frameLength) * 2))
        while carry.count >= frameBytes {
            let frame = carry.prefix(frameBytes)
            onFrame?(Data(frame))
            carry.removeFirst(frameBytes)
        }
    }

    func reset() { carry.removeAll(keepingCapacity: true) }
}
