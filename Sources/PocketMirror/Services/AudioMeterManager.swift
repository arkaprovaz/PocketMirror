import AppKit
@preconcurrency import AVFoundation
import Foundation

struct AudioDeviceInfo: Identifiable, Hashable {
    let id: String
    let name: String
}

@MainActor
@Observable
final class AudioMeterManager: NSObject {
    static let shared = AudioMeterManager()

    private(set) var availableMics: [AudioDeviceInfo] = []
    private(set) var activeMicID: String = ""
    private(set) var normalizedLevel: Double = 0.0
    private(set) var peakLevel: Double = 0.0
    private(set) var decibels: Float = -60.0
    private(set) var isRunning: Bool = false
    private(set) var authDenied: Bool = false

    nonisolated private let session = AVCaptureSession()
    private let audioQueue = DispatchQueue(label: "com.arkaprova.pocketmirror.audio", qos: .userInteractive)
    @ObservationIgnored nonisolated(unsafe) private var currentInput: AVCaptureDeviceInput?
    @ObservationIgnored nonisolated(unsafe) private var audioOutput: AVCaptureAudioDataOutput?
    private var deviceObservers: [NSObjectProtocol] = []
    private var peakHoldDate: Date = .distantPast

    private override init() {
        super.init()
        setupObservers()
        refreshDevices()
    }

    private func setupObservers() {
        let nc = NotificationCenter.default
        let c1 = nc.addObserver(forName: AVCaptureDevice.wasConnectedNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.refreshDevices() }
        }
        let c2 = nc.addObserver(forName: AVCaptureDevice.wasDisconnectedNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.refreshDevices() }
        }
        deviceObservers = [c1, c2]
    }

    func refreshDevices() {
        let discovery = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.microphone, .external],
            mediaType: .audio,
            position: .unspecified
        )
        availableMics = discovery.devices.map { AudioDeviceInfo(id: $0.uniqueID, name: $0.localizedName) }

        let preferred = AppSettings.shared.selectedMicID
        if !preferred.isEmpty, availableMics.contains(where: { $0.id == preferred }) {
            activeMicID = preferred
        } else if let defaultMic = AVCaptureDevice.default(for: .audio) {
            activeMicID = defaultMic.uniqueID
        } else if let first = availableMics.first {
            activeMicID = first.id
        } else {
            activeMicID = ""
        }
    }

    func selectMic(id: String) {
        AppSettings.shared.selectedMicID = id
        activeMicID = id
        if isRunning {
            configureAndStart(deviceID: id)
        }
    }

    func start() {
        let status = AVCaptureDevice.authorizationStatus(for: .audio)
        switch status {
        case .authorized:
            authDenied = false
            refreshDevices()
            if !activeMicID.isEmpty {
                configureAndStart(deviceID: activeMicID)
            }
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .audio) { [weak self] granted in
                Task { @MainActor in
                    guard let self else { return }
                    self.authDenied = !granted
                    if granted {
                        self.refreshDevices()
                        if !self.activeMicID.isEmpty {
                            self.configureAndStart(deviceID: self.activeMicID)
                        }
                    }
                }
            }
        case .denied, .restricted:
            authDenied = true
        @unknown default:
            authDenied = true
        }
    }

    private func configureAndStart(deviceID: String) {
        guard let device = AVCaptureDevice(uniqueID: deviceID) else { return }

        audioQueue.async { [weak self] in
            guard let self else { return }
            self.session.beginConfiguration()
            if let existing = self.currentInput {
                self.session.removeInput(existing)
                self.currentInput = nil
            }

            do {
                let input = try AVCaptureDeviceInput(device: device)
                if self.session.canAddInput(input) {
                    self.session.addInput(input)
                    self.currentInput = input
                }
            } catch {
                self.session.commitConfiguration()
                return
            }

            if self.audioOutput == nil {
                let output = AVCaptureAudioDataOutput()
                output.setSampleBufferDelegate(self, queue: self.audioQueue)
                if self.session.canAddOutput(output) {
                    self.session.addOutput(output)
                    self.audioOutput = output
                }
            }

            self.session.commitConfiguration()
            if !self.session.isRunning {
                self.session.startRunning()
            }
            Task { @MainActor in
                self.isRunning = true
            }
        }
    }

    func stop() {
        audioQueue.async { [weak self] in
            guard let self else { return }
            if self.session.isRunning {
                self.session.stopRunning()
            }
            Task { @MainActor in
                self.isRunning = false
                self.normalizedLevel = 0.0
                self.peakLevel = 0.0
                self.decibels = -60.0
            }
        }
    }

    func openMicPrivacySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone") {
            NSWorkspace.shared.open(url)
        }
    }

    private func updateMeter(rmsDb: Float) {
        let clamped = max(-60.0, min(0.0, rmsDb))
        let normalized = Double((clamped + 60.0) / 60.0)
        // Smooth attack / gentle release
        let smoothed = normalized > normalizedLevel
            ? normalizedLevel * 0.35 + normalized * 0.65
            : normalizedLevel * 0.78 + normalized * 0.22

        normalizedLevel = smoothed
        decibels = clamped

        let now = Date()
        if smoothed >= peakLevel || now.timeIntervalSince(peakHoldDate) > 0.9 {
            peakLevel = smoothed
            peakHoldDate = now
        }
    }
}

extension AudioMeterManager: AVCaptureAudioDataOutputSampleBufferDelegate {
    nonisolated func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        guard let formatDesc = CMSampleBufferGetFormatDescription(sampleBuffer),
              let asbd = CMAudioFormatDescriptionGetStreamBasicDescription(formatDesc)?.pointee else {
            return
        }

        var blockBuffer: CMBlockBuffer?
        var audioBufferList = AudioBufferList(
            mNumberBuffers: 1,
            mBuffers: AudioBuffer(mNumberChannels: 1, mDataByteSize: 0, mData: nil)
        )

        let status = CMSampleBufferGetAudioBufferListWithRetainedBlockBuffer(
            sampleBuffer,
            bufferListSizeNeededOut: nil,
            bufferListOut: &audioBufferList,
            bufferListSize: MemoryLayout<AudioBufferList>.size,
            blockBufferAllocator: nil,
            blockBufferMemoryAllocator: nil,
            flags: 0,
            blockBufferOut: &blockBuffer
        )

        guard status == noErr, let data = audioBufferList.mBuffers.mData else { return }
        let byteCount = Int(audioBufferList.mBuffers.mDataByteSize)
        var sumSquares: Double = 0
        var sampleCount = 0

        if (asbd.mFormatFlags & kAudioFormatFlagIsFloat) != 0 && asbd.mBitsPerChannel == 32 {
            let count = byteCount / MemoryLayout<Float>.size
            let samples = data.assumingMemoryBound(to: Float.self)
            for i in 0..<count {
                let s = Double(samples[i])
                sumSquares += s * s
            }
            sampleCount = count
        } else if (asbd.mFormatFlags & kAudioFormatFlagIsSignedInteger) != 0 && asbd.mBitsPerChannel == 16 {
            let count = byteCount / MemoryLayout<Int16>.size
            let samples = data.assumingMemoryBound(to: Int16.self)
            let scale = 1.0 / 32768.0
            for i in 0..<count {
                let s = Double(samples[i]) * scale
                sumSquares += s * s
            }
            sampleCount = count
        } else if (asbd.mFormatFlags & kAudioFormatFlagIsSignedInteger) != 0 && asbd.mBitsPerChannel == 32 {
            let count = byteCount / MemoryLayout<Int32>.size
            let samples = data.assumingMemoryBound(to: Int32.self)
            let scale = 1.0 / Double(Int32.max)
            for i in 0..<count {
                let s = Double(samples[i]) * scale
                sumSquares += s * s
            }
            sampleCount = count
        }

        guard sampleCount > 0 else { return }
        let rms = sqrt(sumSquares / Double(sampleCount))
        let db = rms > 0.00001 ? Float(20.0 * log10(rms)) : -60.0

        Task { @MainActor [weak self] in
            self?.updateMeter(rmsDb: db)
        }
    }
}
