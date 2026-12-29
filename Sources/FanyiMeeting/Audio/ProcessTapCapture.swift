import Foundation
import CoreAudio
import AudioToolbox
import OSLog

/// Captures the audio that *other* apps (Zoom / Tencent Meeting) are playing,
/// using a Core Audio process tap (macOS 14.2+). We tap all processes except our
/// own (so our outbound TTS isn't fed back in), wrap the tap in a private
/// aggregate device, and pull samples from an IO proc on a realtime thread.
@MainActor
final class ProcessTapCapture {
    struct CaptureError: Error { let message: String }

    /// 0...1 input level, delivered on the main actor ~12×/sec (drives the meter).
    nonisolated(unsafe) var onLevel: ((Float) -> Void)?
    /// Raw interleaved Float32 samples + format, on a realtime thread (for ASR).
    nonisolated(unsafe) var onSamples: ((UnsafeBufferPointer<Float>, AudioStreamBasicDescription) -> Void)?

    private let unknown = AudioObjectID(kAudioObjectUnknown)
    private var tapID = AudioObjectID(kAudioObjectUnknown)
    private var aggregateID = AudioObjectID(kAudioObjectUnknown)
    private var ioProcID: AudioDeviceIOProcID?
    private var running = false
    private let log = Logger(subsystem: "com.fanyi.meeting", category: "capture")

    func start() throws {
        guard !running else { return }

        let selfObject = try processObject(for: getpid())
        let desc = CATapDescription(monoGlobalTapButExcludeProcesses: [selfObject])
        desc.isPrivate = true
        desc.muteBehavior = .unmuted

        var newTap = unknown
        var status = AudioHardwareCreateProcessTap(desc, &newTap)
        guard status == noErr, newTap != unknown else {
            throw CaptureError(message: "创建音频 tap 失败（错误 \(status)）。需 macOS 14.2+ 并在系统设置里授予录音权限。")
        }
        tapID = newTap

        var format = AudioStreamBasicDescription()
        var size = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
        var fmtAddr = AudioObjectPropertyAddress(
            mSelector: kAudioTapPropertyFormat,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        status = AudioObjectGetPropertyData(tapID, &fmtAddr, 0, nil, &size, &format)
        guard status == noErr else { throw CaptureError(message: "读取 tap 音频格式失败（错误 \(status)）。") }

        let aggUID = "com.fanyi.meeting.agg.\(UUID().uuidString)"
        let aggDesc: [String: Any] = [
            kAudioAggregateDeviceNameKey as String: "FanyiMeeting Capture",
            kAudioAggregateDeviceUIDKey as String: aggUID,
            kAudioAggregateDeviceIsPrivateKey as String: true,
            kAudioAggregateDeviceIsStackedKey as String: false,
            kAudioAggregateDeviceTapAutoStartKey as String: true,
            kAudioAggregateDeviceSubDeviceListKey as String: [[String: Any]](),
            kAudioAggregateDeviceTapListKey as String: [[
                kAudioSubTapUIDKey as String: desc.uuid.uuidString,
                kAudioSubTapDriftCompensationKey as String: true,
            ]],
        ]
        var newAgg = unknown
        status = AudioHardwareCreateAggregateDevice(aggDesc as CFDictionary, &newAgg)
        guard status == noErr, newAgg != unknown else {
            throw CaptureError(message: "创建聚合采集设备失败（错误 \(status)）。")
        }
        aggregateID = newAgg

        let fmt = format
        var procID: AudioDeviceIOProcID?
        status = AudioDeviceCreateIOProcIDWithBlock(&procID, aggregateID, nil) { [weak self] _, inInputData, _, _, _ in
            self?.handle(inInputData, format: fmt)
        }
        guard status == noErr, let procID else { throw CaptureError(message: "创建 IO 回调失败（错误 \(status)）。") }
        ioProcID = procID

        status = AudioDeviceStart(aggregateID, procID)
        guard status == noErr else { throw CaptureError(message: "启动音频采集失败（错误 \(status)）。") }

        running = true
        log.info("capture started sampleRate=\(fmt.mSampleRate, privacy: .public) ch=\(fmt.mChannelsPerFrame, privacy: .public)")
    }

    func stop() {
        if let ioProcID {
            AudioDeviceStop(aggregateID, ioProcID)
            AudioDeviceDestroyIOProcID(aggregateID, ioProcID)
        }
        ioProcID = nil
        if aggregateID != unknown { AudioHardwareDestroyAggregateDevice(aggregateID); aggregateID = unknown }
        if tapID != unknown { AudioHardwareDestroyProcessTap(tapID); tapID = unknown }
        running = false
    }

    // MARK: - Realtime callback (NOT on the main actor)

    nonisolated private func handle(_ bufferList: UnsafePointer<AudioBufferList>, format: AudioStreamBasicDescription) {
        let abl = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: bufferList))
        guard let buffer = abl.first, let raw = buffer.mData else { return }
        let count = Int(buffer.mDataByteSize) / MemoryLayout<Float>.size
        guard count > 0 else { return }
        let samples = UnsafeBufferPointer(start: raw.assumingMemoryBound(to: Float.self), count: count)

        onSamples?(samples, format)

        var sum: Float = 0
        for s in samples { sum += s * s }
        let level = min(1, (sum / Float(count)).squareRoot() * 8)

        let now = Date()
        if now.timeIntervalSince(lastLevelPostUnsafe) > 0.08 {
            lastLevelPostUnsafe = now
            let cb = onLevel
            Task { @MainActor in cb?(level) }
        }
    }

    // Accessed only from the realtime thread; main-actor isolation bypassed deliberately.
    nonisolated(unsafe) private var lastLevelPostUnsafe = Date.distantPast

    // MARK: - Helpers

    private func processObject(for pid: pid_t) throws -> AudioObjectID {
        var pidValue = pid
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyTranslatePIDToProcessObject,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        var object = unknown
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject), &addr,
            UInt32(MemoryLayout<pid_t>.size), &pidValue, &size, &object)
        guard status == noErr else { throw CaptureError(message: "无法定位自身音频进程（错误 \(status)）。") }
        return object
    }
}
