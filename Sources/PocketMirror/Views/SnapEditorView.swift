import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct MarkerStroke: Identifiable {
    let id = UUID()
    var points: [CGPoint]
    var color: Color
    var lineWidth: CGFloat
}

@MainActor
@Observable
final class SnapSession {
    var baseImage: NSImage
    var strokes: [MarkerStroke] = []
    var caption: String = ""
    var selectedColor: Color = Color(red: 1.0, green: 0.33, blue: 0.36)
    var brushSize: CGFloat = 5.0
    var showPolaroidFrame: Bool = true
    var copiedFeedback: Bool = false

    init(image: NSImage) {
        self.baseImage = image
    }
}

struct SnapEditorView: View {
    @Bindable var snap: SnapSession
    let onClose: () -> Void

    @State private var currentStroke: MarkerStroke?
    @State private var canvasSize: CGSize = .zero

    private let palette: [Color] = [
        Color(red: 1.0, green: 0.33, blue: 0.36),
        Color(red: 1.0, green: 0.82, blue: 0.25),
        Color(red: 0.28, green: 0.88, blue: 0.58),
        Color(red: 0.30, green: 0.65, blue: 1.0),
        .white,
        .black
    ]

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                Label("Snap Studio", systemImage: "camera.viewfinder")
                    .font(.headline)
                Spacer()
                Toggle("Polaroid Frame", isOn: $snap.showPolaroidFrame)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                Button("Close", action: onClose)
                    .buttonStyle(.bordered)
                    .controlSize(.small)
            }

            // Polaroid / Photo canvas
            polaroidCardView
                .shadow(color: .black.opacity(0.28), radius: 14, y: 6)

            // Marker toolbar
            HStack(spacing: 10) {
                ForEach(Array(palette.enumerated()), id: \.offset) { _, color in
                    Circle()
                        .fill(color)
                        .frame(width: 20, height: 20)
                        .overlay(
                            Circle()
                                .strokeBorder(Color.white, lineWidth: snap.selectedColor == color ? 2.5 : 0.5)
                        )
                        .scaleEffect(snap.selectedColor == color ? 1.15 : 1.0)
                        .onTapGesture {
                            snap.selectedColor = color
                        }
                }

                Divider().frame(height: 18)

                HStack(spacing: 4) {
                    Image(systemName: "pencil.tip")
                        .foregroundStyle(.secondary)
                    Slider(value: $snap.brushSize, in: 2...14)
                        .frame(width: 72)
                }

                Spacer()

                Button {
                    if !snap.strokes.isEmpty {
                        snap.strokes.removeLast()
                    }
                } label: {
                    Image(systemName: "arrow.uturn.backward")
                }
                .disabled(snap.strokes.isEmpty)
                .help("Undo last stroke")

                Button {
                    snap.strokes.removeAll()
                } label: {
                    Image(systemName: "trash")
                }
                .disabled(snap.strokes.isEmpty)
                .help("Clear doodles")
            }
            .padding(.horizontal, 8)

            // Export row
            HStack {
                Button {
                    copyRenderedSnap()
                } label: {
                    Label(
                        snap.copiedFeedback ? "Copied!" : "Copy Image",
                        systemImage: snap.copiedFeedback ? "checkmark.circle.fill" : "doc.on.doc"
                    )
                }
                .buttonStyle(.bordered)

                Spacer()

                Button {
                    saveRenderedSnap()
                } label: {
                    Label("Save PNG…", systemImage: "square.and.arrow.down")
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(16)
        .frame(width: 410)
        .background(.ultraThickMaterial)
    }

    private var polaroidCardView: some View {
        VStack(spacing: 10) {
            GeometryReader { geo in
                ZStack {
                    Image(nsImage: snap.baseImage)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()

                    Canvas { context, _ in
                        for stroke in snap.strokes {
                            draw(stroke: stroke, in: &context)
                        }
                        if let active = currentStroke {
                            draw(stroke: active, in: &context)
                        }
                    }
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                canvasSize = geo.size
                                if currentStroke == nil {
                                    currentStroke = MarkerStroke(
                                        points: [value.location],
                                        color: snap.selectedColor,
                                        lineWidth: snap.brushSize
                                    )
                                } else {
                                    currentStroke?.points.append(value.location)
                                }
                            }
                            .onEnded { _ in
                                if let finished = currentStroke {
                                    snap.strokes.append(finished)
                                    currentStroke = nil
                                }
                            }
                    )
                }
                .onAppear {
                    canvasSize = geo.size
                }
                .onChange(of: geo.size) { _, newSize in
                    canvasSize = newSize
                }
            }
            .frame(width: 340, height: 255)
            .clipShape(RoundedRectangle(cornerRadius: snap.showPolaroidFrame ? 4 : 12, style: .continuous))

            if snap.showPolaroidFrame {
                TextField("Write a quick note…", text: $snap.caption)
                    .textFieldStyle(.plain)
                    .font(.system(size: 15, weight: .medium, design: .rounded))
                    .foregroundStyle(.black.opacity(0.82))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 8)
                    .padding(.bottom, 4)
            }
        }
        .padding(snap.showPolaroidFrame ? 14 : 0)
        .padding(.bottom, snap.showPolaroidFrame ? 8 : 0)
        .background(
            RoundedRectangle(cornerRadius: snap.showPolaroidFrame ? 8 : 12, style: .continuous)
                .fill(snap.showPolaroidFrame ? Color(red: 0.98, green: 0.97, blue: 0.95) : .clear)
        )
    }

    private func draw(stroke: MarkerStroke, in context: inout GraphicsContext) {
        guard !stroke.points.isEmpty else { return }
        var path = Path()
        if stroke.points.count == 1 {
            let p = stroke.points[0]
            path.addEllipse(in: CGRect(
                x: p.x - stroke.lineWidth / 2,
                y: p.y - stroke.lineWidth / 2,
                width: stroke.lineWidth,
                height: stroke.lineWidth
            ))
            context.fill(path, with: .color(stroke.color))
            return
        }
        path.move(to: stroke.points[0])
        for pt in stroke.points.dropFirst() {
            path.addLine(to: pt)
        }
        context.stroke(
            path,
            with: .color(stroke.color),
            style: StrokeStyle(lineWidth: stroke.lineWidth, lineCap: .round, lineJoin: .round)
        )
    }

    private func renderExportImage() -> NSImage? {
        let exportView = ExportSnapRenderView(
            baseImage: snap.baseImage,
            strokes: snap.strokes,
            caption: snap.caption,
            showPolaroidFrame: snap.showPolaroidFrame,
            sourceCanvasSize: canvasSize == .zero ? CGSize(width: 340, height: 255) : canvasSize
        )
        let renderer = ImageRenderer(content: exportView)
        renderer.scale = 2.0
        return renderer.nsImage
    }

    private func copyRenderedSnap() {
        guard let image = renderExportImage(),
              let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let png = rep.representation(using: .png, properties: [:]) else {
            return
        }
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setData(png, forType: .png)

        snap.copiedFeedback = true
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            snap.copiedFeedback = false
        }
    }

    private func saveRenderedSnap() {
        guard let image = renderExportImage(),
              let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let png = rep.representation(using: .png, properties: [:]) else {
            return
        }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd_HH-mm-ss"
        panel.nameFieldStringValue = "PocketMirror-\(formatter.string(from: Date())).png"
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            try? png.write(to: url)
        }
    }
}

private struct ExportSnapRenderView: View {
    let baseImage: NSImage
    let strokes: [MarkerStroke]
    let caption: String
    let showPolaroidFrame: Bool
    let sourceCanvasSize: CGSize

    var body: some View {
        VStack(spacing: 10) {
            ZStack {
                Image(nsImage: baseImage)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: sourceCanvasSize.width, height: sourceCanvasSize.height)
                    .clipped()

                Canvas { context, _ in
                    for stroke in strokes {
                        guard !stroke.points.isEmpty else { continue }
                        var path = Path()
                        if stroke.points.count == 1 {
                            let p = stroke.points[0]
                            path.addEllipse(in: CGRect(
                                x: p.x - stroke.lineWidth / 2,
                                y: p.y - stroke.lineWidth / 2,
                                width: stroke.lineWidth,
                                height: stroke.lineWidth
                            ))
                            context.fill(path, with: .color(stroke.color))
                        } else {
                            path.move(to: stroke.points[0])
                            for pt in stroke.points.dropFirst() {
                                path.addLine(to: pt)
                            }
                            context.stroke(
                                path,
                                with: .color(stroke.color),
                                style: StrokeStyle(lineWidth: stroke.lineWidth, lineCap: .round, lineJoin: .round)
                            )
                        }
                    }
                }
                .frame(width: sourceCanvasSize.width, height: sourceCanvasSize.height)
            }
            .clipShape(RoundedRectangle(cornerRadius: showPolaroidFrame ? 4 : 12, style: .continuous))

            if showPolaroidFrame && !caption.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(caption)
                    .font(.system(size: 15, weight: .medium, design: .rounded))
                    .foregroundStyle(.black.opacity(0.82))
                    .padding(.bottom, 4)
            } else if showPolaroidFrame {
                Spacer().frame(height: 18)
            }
        }
        .padding(showPolaroidFrame ? 14 : 0)
        .padding(.bottom, showPolaroidFrame ? 8 : 0)
        .background(
            RoundedRectangle(cornerRadius: showPolaroidFrame ? 8 : 12, style: .continuous)
                .fill(showPolaroidFrame ? Color(red: 0.98, green: 0.97, blue: 0.95) : .clear)
        )
    }
}
