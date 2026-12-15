import Foundation
import AVFoundation
import CoreMedia

public struct CapturedPCM: Sendable {
    public let samples: [Float]
    public let sampleRate: Int
    public let timestampSeconds: Double
}

public enum CaptureError: String, Error, LocalizedError, Sendable {
    case unavailable = "capture_unavailable"
    case cancelled = "capture_cancelled"
    case alreadyRunning = "capture_already_running"
    case invalidAudio = "capture_invalid_audio"
    case conversionFailed = "capture_conversion_failed"
    public var errorDescription: String? { rawValue }
}

/// Confined to the capture's serial audio queue; no assumption about source rate or channels.
final class CapturePCMConverter: @unchecked Sendable {
    private var sourceFormat: AVAudioFormat?
    private var converter: AVAudioConverter?
    private let target = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 24_000, channels: 1, interleaved: false)!

    func reset() { converter = nil; sourceFormat = nil }

    func convert(_ sample: CMSampleBuffer) throws -> CapturedPCM {
        let count = CMSampleBufferGetNumSamples(sample)
        guard count > 0, count <= 1_000_000,
              let description = CMSampleBufferGetFormatDescription(sample),
              let asbd = CMAudioFormatDescriptionGetStreamBasicDescription(description),
              let format = AVAudioFormat(streamDescription: asbd),
              format.sampleRate.isFinite, format.sampleRate > 0, format.channelCount > 0,
              let input = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count)) else { throw CaptureError.invalidAudio }
        input.frameLength = AVAudioFrameCount(count)
        guard CMSampleBufferCopyPCMDataIntoAudioBufferList(sample, at: 0, frameCount: Int32(count), into: input.mutableAudioBufferList) == noErr else { throw CaptureError.invalidAudio }
        if sourceFormat != format {
            converter = AVAudioConverter(from: format, to: target)
            converter?.primeMethod = .none
            converter?.downmix = true
            sourceFormat = format
        }
        let capacity = ceil(Double(count) * target.sampleRate / format.sampleRate) + 32
        guard capacity.isFinite, capacity > 0, capacity <= 1_000_000,
              let converter,
              let output = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: AVAudioFrameCount(capacity)) else { throw CaptureError.conversionFailed }
        var supplied = false
        var conversionError: NSError?
        let status = converter.convert(to: output, error: &conversionError) { _, inputStatus in
            if supplied { inputStatus.pointee = .noDataNow; return nil }
            supplied = true; inputStatus.pointee = .haveData; return input
        }
        guard status != .error, conversionError == nil, let data = output.floatChannelData else { throw CaptureError.conversionFailed }
        let samples = Array(UnsafeBufferPointer(start: data[0], count: Int(output.frameLength)))
        guard samples.allSatisfy(\.isFinite) else { throw CaptureError.invalidAudio }
        let timestamp = CMTimeGetSeconds(CMSampleBufferGetPresentationTimeStamp(sample))
        guard timestamp.isFinite else { throw CaptureError.invalidAudio }
        return CapturedPCM(samples: samples, sampleRate: 24_000, timestampSeconds: timestamp)
    }
}

#if os(iOS) && canImport(ScreenCaptureKit)
import ScreenCaptureKit

private final class CaptureAudioSink: @unchecked Sendable {
    let queue = DispatchQueue(label: "CaptionVoxMobile.capture", qos: .userInitiated)
    private let converter = CapturePCMConverter()
    private var deliver: (@Sendable (CapturedPCM) -> Void)?
    func configure(_ callback: (@Sendable (CapturedPCM) -> Void)?) {
        queue.sync { self.deliver = callback; self.converter.reset() }
    }
    func consume(_ buffer: CMSampleBuffer) throws {
        guard let deliver else { return }
        let pcm = try converter.convert(buffer)
        if !pcm.samples.isEmpty { deliver(pcm) }
    }
}

@MainActor
public final class ScreenCaptureService: NSObject {
    public static var isSupported: Bool { SCContentSharingPicker.shared.isAvailable }
    private let picker = SCContentSharingPicker.shared
    private var stream: SCStream?
    private var startupTask: Task<Void, Error>?
    private var stopTask: Task<Void, Error>?
    public var hasActiveStream: Bool { stream != nil || starting }
    private var pending: CheckedContinuation<SCContentFilter, Error>?
    private let audio = CaptureAudioSink()
    private var pickerObserver: CapturePickerObserver?
    private var starting = false
    private var generation: UInt64 = 0
    private var onStopped: (@Sendable (String) -> Void)?

    public func start(pcm: @escaping @Sendable (CapturedPCM) -> Void,
                      onStopped: @escaping @Sendable (String) -> Void = { _ in }) async throws {
        guard !starting, stream == nil else { throw CaptureError.alreadyRunning }
        guard picker.isAvailable else { throw CaptureError.unavailable }
        starting = true; generation &+= 1
        let operation = generation
        self.onStopped = onStopped
        do {
            let filter = try await withTaskCancellationHandler {
                try await withCheckedThrowingContinuation { continuation in
                    pending = continuation
                    var configuration = SCContentSharingPickerConfiguration()
                    configuration.showsMicrophoneControl = false
                    configuration.showsCameraControl = false
                    picker.defaultConfiguration = configuration
                    let observer = CapturePickerObserver(owner: self, generation: operation)
                    pickerObserver = observer
                    picker.add(observer)
                    picker.isActive = true
                    picker.present()
                }
            } onCancel: {
                Task { @MainActor [weak self] in
                    guard self?.generation == operation else { return }
                    self?.cancelPending()
                }
            }
            guard operation == generation, !Task.isCancelled else { throw CaptureError.cancelled }
            let configuration = SCStreamConfiguration()
            configuration.capturesAudio = true
            configuration.excludesCurrentProcessAudio = true
            let created = SCStream(filter: filter, configuration: configuration, delegate: self)
            audio.configure(pcm)
            try created.addStreamOutput(self, type: .audio, sampleHandlerQueue: audio.queue)
            stream = created
            let opening = Task { try await created.startCapture() }
            startupTask = opening
            try await opening.value
            guard operation == generation, !Task.isCancelled else {
                if stream === created { try await stop() }
                throw CaptureError.cancelled
            }
            startupTask = nil
            starting = false
        } catch {
            if operation == generation { try await stop() }
            throw error
        }
    }

    public func stop() async throws {
        generation &+= 1
        cancelPending()
        audio.configure(nil)
        unregisterPicker()
        if let stopTask { try await stopTask.value; return }
        guard let closing = stream else { starting = false; onStopped = nil; return }
        let opening = startupTask
        let cleanup = Task { @MainActor in
            // Start may finish after cancellation. Wait for it before confirming Stop.
            if let opening { _ = try? await opening.value }
            if closing.isCapturing { try await closing.stopCapture() }
            if self.stream === closing { self.stream = nil; self.startupTask = nil }
        }
        stopTask = cleanup
        do {
            try await cleanup.value
            stopTask = nil; starting = false; onStopped = nil
        } catch {
            // Keep the stream for an explicit retry. PCM admission is already closed.
            stopTask = nil; starting = false
            throw error
        }
    }

    private func cancelPending() {
        let continuation = pending; pending = nil
        continuation?.resume(throwing: CaptureError.cancelled)
        unregisterPicker()
    }
    private func unregisterPicker() {
        if let observer = pickerObserver { picker.remove(observer); pickerObserver = nil }
        picker.isActive = false
    }
    private func fail(_ code: String, from candidate: SCStream? = nil) async {
        if let candidate, stream !== candidate { return }
        guard stopTask == nil else { return }
        let callback = onStopped
        do { try await stop(); callback?(code) }
        catch { callback?("capture_stop_failed_\((error as NSError).code)") }
    }
}

private final class CapturePickerObserver: NSObject, SCContentSharingPickerObserver, @unchecked Sendable {
    private weak var owner: ScreenCaptureService?
    private let generation: UInt64
    init(owner: ScreenCaptureService, generation: UInt64) { self.owner = owner; self.generation = generation }
    func contentSharingPicker(_ picker: SCContentSharingPicker, didUpdateWith filter: SCContentFilter, for stream: SCStream?) {
        Task { @MainActor [weak owner, generation] in owner?.accept(filter, generation: generation) }
    }
    func contentSharingPicker(_ picker: SCContentSharingPicker, didCancelFor stream: SCStream?) {
        Task { @MainActor [weak owner, generation] in await owner?.pickerCancelled(generation: generation, stream: stream) }
    }
    func contentSharingPickerStartDidFailWithError(_ error: Error) {
        Task { @MainActor [weak owner, generation] in await owner?.pickerFailed(error, generation: generation) }
    }
}

extension ScreenCaptureService {
    fileprivate func accept(_ filter: SCContentFilter, generation token: UInt64) {
        guard token == generation, let continuation = pending else { return }
        pending = nil
        continuation.resume(returning: filter)
    }
    fileprivate func pickerCancelled(generation token: UInt64, stream: SCStream?) async {
        guard token == generation else { return }
        cancelPending()
        if let stream { await fail(CaptureError.cancelled.rawValue, from: stream) }
    }
    fileprivate func pickerFailed(_ error: Error, generation token: UInt64) async {
        guard token == generation else { return }
        let continuation = pending; pending = nil
        continuation?.resume(throwing: error)
        if stream != nil { await fail("capture_picker_failed") }
    }
}

extension ScreenCaptureService: SCStreamDelegate, SCStreamOutput {
    nonisolated public func stream(_ stream: SCStream, didStopWithError error: Error) {
        Task { @MainActor [weak self] in await self?.fail("capture_stopped_\((error as NSError).code)", from: stream) }
    }
    nonisolated public func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of outputType: SCStreamOutputType) {
        guard outputType == .audio, CMSampleBufferIsValid(sampleBuffer), CMSampleBufferDataIsReady(sampleBuffer) else { return }
        do { try audio.consume(sampleBuffer) }
        catch {
            Task { @MainActor [weak self] in await self?.fail("capture_conversion_failed", from: stream) }
        }
    }
}
#elseif os(iOS)
/// The iOS Simulator SDK omits ScreenCaptureKit. Never fabricate a capture stream.
@MainActor
public final class ScreenCaptureService: NSObject {
    public static let isSupported = false
    public var hasActiveStream: Bool { false }
    public func start(pcm: @escaping @Sendable (CapturedPCM) -> Void,
                      onStopped: @escaping @Sendable (String) -> Void = { _ in }) async throws {
        throw CaptureError.unavailable
    }
    public func stop() async throws {}
}
#endif
