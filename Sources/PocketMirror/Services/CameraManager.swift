import AppKit
@preconcurrency import AVFoundation
import CoreImage
import Foundation

struct CameraDeviceInfo: Identifiable, Hashable {
    let id: String
    let name: String
    let isContinuity: Bool
    let isExternal: Bool
}

enum CameraAuthorizationState {
    case unknown
    case authorized
    case denied
}

struct ActiveVideoEffectsStatus {
    var portraitEnabled: Bool = false
    var studioLightEnabled: Bool = false
    var centerStageEnabled: Bool = false
    var canPerformReactions: Bool = false
    var availableReactions: [AVCaptureReactionType] = []
}

@MainActor
@Observable
final class CameraManager: NSObject {
    static let shared = CameraManager()

    nonisolated let session = AVCaptureSession()

    private(set) var availableCameras: [CameraDeviceInfo] = []
    private(set) var activeCameraID: String = ""
    private(set) var isRunning: Bool = false
    private(set) var authState: CameraAuthorizationState = .unknown
    private(set) var errorMessage: String?
    private(set) var effectsStatus = ActiveVideoEffectsStatus()

    private let sessionQueue = DispatchQueue(label: "com.arkaprova.pocketmirror.camera", qos: .userInitiated)
    private let videoOutputQueue = DispatchQueue(label: "com.arkaprova.pocketmirror.videoout", qos: .userInteractive)
    private let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    private let frameLock = NSLock()
    @ObservationIgnored nonisolated(unsafe) private var latestPixelBuffer: CVPixelBuffer?
    @ObservationIgnored nonisolated(unsafe) private var currentInput: AVCaptureDeviceInput?
    @ObservationIgnored nonisolated(unsafe) private var videoOutput: AVCaptureVideoDataOutput?

    private var deviceObservers: [NSObjectProtocol] = []
    private var effectPollTimer: Timer?

    private override init() {
        super.init()
        setupDeviceNotifications()
        refreshAuthorizationState()
        refreshDevices()
    }

    private func setupDeviceNotifications() {
        let nc = NotificationCenter.default
        let connected = nc.addObserver(
            forName: AVCaptureDevice.wasConnectedNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.refreshDevices()
            }
        }
        let disconnected = nc.addObserver(
            forName: AVCaptureDevice.wasDisconnectedNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.refreshDevices()
                if self?.isRunning == true {
                    self?.ensureActiveCameraRunning()
                }
            }
        }
        deviceObservers = [connected, disconnected]
    }

    func refreshAuthorizationState() {
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        switch status {
        case .authorized:
            authState = .authorized
        case .denied, .restricted:
            authState = .denied
        case .notDetermined:
            authState = .unknown
        @unknown default:
            authState = .unknown
        }
    }

    func requestAccessAndStart() {
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        switch status {
        case .authorized:
            authState = .authorized
            start()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                Task { @MainActor in
                    guard let self else { return }
                    self.authState = granted ? .authorized : .denied
                    if granted {
                        self.refreshDevices()
                        self.start()
                    }
                }
            }
        case .denied, .restricted:
            authState = .denied
        @unknown default:
            authState = .denied
        }
    }

    func refreshDevices() {
        let types: [AVCaptureDevice.DeviceType] = [
            .builtInWideAngleCamera,
            .continuityCamera,
            .external
        ]
        let discovery = AVCaptureDevice.DiscoverySession(
            deviceTypes: types,
            mediaType: .video,
            position: .unspecified
        )
        let mapped = discovery.devices.map { device in
            CameraDeviceInfo(
                id: device.uniqueID,
                name: device.localizedName,
                isContinuity: device.deviceType == .continuityCamera,
                isExternal: device.deviceType == .external
            )
        }
        availableCameras = mapped

        let preferred = AppSettings.shared.selectedCameraID
        if !preferred.isEmpty, mapped.contains(where: { $0.id == preferred }) {
            activeCameraID = preferred
        } else if let first = mapped.first {
            activeCameraID = first.id
        } else {
            activeCameraID = ""
        }
    }

    func selectCamera(id: String) {
        AppSettings.shared.selectedCameraID = id
        activeCameraID = id
        if isRunning {
            configureAndStart(deviceID: id)
        }
    }

    func start() {
        refreshAuthorizationState()
        guard authState == .authorized else {
            if authState == .unknown {
                requestAccessAndStart()
            }
            return
        }
        refreshDevices()
        guard !activeCameraID.isEmpty else {
            errorMessage = "No camera detected."
            return
        }
        configureAndStart(deviceID: activeCameraID)
    }

    private func ensureActiveCameraRunning() {
        if !availableCameras.contains(where: { $0.id == activeCameraID }), let fallback = availableCameras.first {
            activeCameraID = fallback.id
            configureAndStart(deviceID: fallback.id)
        }
    }

    private func configureAndStart(deviceID: String) {
        errorMessage = nil
        guard let device = AVCaptureDevice(uniqueID: deviceID) else {
            errorMessage = "Selected camera is unavailable."
            return
        }

        updateEffectsStatus(for: device)

        sessionQueue.async { [weak self] in
            guard let self else { return }
            self.session.beginConfiguration()
            self.session.sessionPreset = .high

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
                Task { @MainActor in
                    self.errorMessage = error.localizedDescription
                }
                return
            }

            if self.videoOutput == nil {
                let output = AVCaptureVideoDataOutput()
                output.alwaysDiscardsLateVideoFrames = true
                output.videoSettings = [
                    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
                ]
                output.setSampleBufferDelegate(self, queue: self.videoOutputQueue)
                if self.session.canAddOutput(output) {
                    self.session.addOutput(output)
                    self.videoOutput = output
                }
            }

            self.session.commitConfiguration()

            if !self.session.isRunning {
                self.session.startRunning()
            }

            Task { @MainActor in
                self.isRunning = true
                self.startEffectPolling()
            }
        }
    }

    func stop() {
        stopEffectPolling()
        sessionQueue.async { [weak self] in
            guard let self else { return }
            if self.session.isRunning {
                self.session.stopRunning()
            }
            self.frameLock.lock()
            self.latestPixelBuffer = nil
            self.frameLock.unlock()

            Task { @MainActor in
                self.isRunning = false
            }
        }
    }

    private func startEffectPolling() {
        stopEffectPolling()
        effectPollTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.isRunning, let device = AVCaptureDevice(uniqueID: self.activeCameraID) else { return }
                self.updateEffectsStatus(for: device)
            }
        }
    }

    private func stopEffectPolling() {
        effectPollTimer?.invalidate()
        effectPollTimer = nil
    }

    private func updateEffectsStatus(for device: AVCaptureDevice) {
        let reactions = Array(device.availableReactionTypes)
        effectsStatus = ActiveVideoEffectsStatus(
            portraitEnabled: AVCaptureDevice.isPortraitEffectEnabled,
            studioLightEnabled: AVCaptureDevice.isStudioLightEnabled,
            centerStageEnabled: AVCaptureDevice.isCenterStageEnabled,
            canPerformReactions: device.canPerformReactionEffects,
            availableReactions: reactions
        )
    }

    func performNativeReaction(_ reaction: AVCaptureReactionType) {
        guard let device = AVCaptureDevice(uniqueID: activeCameraID),
              device.canPerformReactionEffects,
              device.availableReactionTypes.contains(reaction) else {
            return
        }
        device.performEffect(for: reaction)
    }

    func captureSnapshot(mirrored: Bool, flippedVertically: Bool) -> NSImage? {
        frameLock.lock()
        let buffer = latestPixelBuffer
        frameLock.unlock()

        guard let buffer else { return nil }
        var image = CIImage(cvPixelBuffer: buffer)

        let extent = image.extent
        var transform = CGAffineTransform.identity
        if mirrored {
            transform = transform
                .translatedBy(x: extent.width, y: 0)
                .scaledBy(x: -1, y: 1)
        }
        if flippedVertically {
            transform = transform
                .translatedBy(x: 0, y: extent.height)
                .scaledBy(x: 1, y: -1)
        }
        if !transform.isIdentity {
            image = image.transformed(by: transform)
        }

        guard let cgImage = ciContext.createCGImage(image, from: image.extent) else {
            return nil
        }
        return NSImage(cgImage: cgImage, size: NSSize(width: cgImage.width, height: cgImage.height))
    }

    func openCameraPrivacySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera") {
            NSWorkspace.shared.open(url)
        }
    }
}

extension CameraManager: AVCaptureVideoDataOutputSampleBufferDelegate {
    nonisolated func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        frameLock.lock()
        latestPixelBuffer = pixelBuffer
        frameLock.unlock()
    }
}
