import AppKit
import AVFoundation
import SwiftUI

final class PreviewHostingNSView: NSView {
    let previewLayer: AVCaptureVideoPreviewLayer

    var isMirrored: Bool = true { didSet { applyTransform() } }
    var isFlippedVertically: Bool = false { didSet { applyTransform() } }
    var zoomLevel: Double = 1.0 { didSet { applyTransform() } }

    init(session: AVCaptureSession) {
        self.previewLayer = AVCaptureVideoPreviewLayer(session: session)
        super.init(frame: .zero)
        wantsLayer = true
        layer?.masksToBounds = true
        previewLayer.videoGravity = .resizeAspectFill
        layer?.addSublayer(previewLayer)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func mouseDown(with event: NSEvent) {
        window?.performDrag(with: event)
    }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        previewLayer.frame = bounds
        applyTransform()
        CATransaction.commit()
    }

    func applyTransform() {
        if let connection = previewLayer.connection, connection.isVideoMirroringSupported {
            if connection.automaticallyAdjustsVideoMirroring {
                connection.automaticallyAdjustsVideoMirroring = false
            }
            if connection.isVideoMirrored {
                connection.isVideoMirrored = false
            }
        }

        let sx = CGFloat(zoomLevel) * (isMirrored ? -1.0 : 1.0)
        let sy = CGFloat(zoomLevel) * (isFlippedVertically ? -1.0 : 1.0)
        CATransaction.begin()
        CATransaction.setAnimationDuration(0.12)
        previewLayer.transform = CATransform3DMakeScale(sx, sy, 1.0)
        CATransaction.commit()
    }
}

struct CameraPreviewView: NSViewRepresentable {
    let session: AVCaptureSession
    let isMirrored: Bool
    let isFlippedVertically: Bool
    let zoomLevel: Double

    func makeNSView(context: Context) -> PreviewHostingNSView {
        let view = PreviewHostingNSView(session: session)
        view.isMirrored = isMirrored
        view.isFlippedVertically = isFlippedVertically
        view.zoomLevel = zoomLevel
        return view
    }

    func updateNSView(_ nsView: PreviewHostingNSView, context: Context) {
        nsView.isMirrored = isMirrored
        nsView.isFlippedVertically = isFlippedVertically
        nsView.zoomLevel = zoomLevel
    }
}
