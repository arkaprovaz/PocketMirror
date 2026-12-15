#!/usr/bin/env swift
import AppKit
import Foundation

guard CommandLine.arguments.count > 1 else {
    fputs("Usage: make_icon.swift <output.icns>\n", stderr)
    exit(1)
}

let outputPath = CommandLine.arguments[1]

func renderIconData(size: Int) -> Data {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: size,
        pixelsHigh: size,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    rep.size = NSSize(width: size, height: size)

    let gfxContext = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = gfxContext

    let rect = NSRect(x: 0, y: 0, width: size, height: size)
    let s = CGFloat(size)
    let inset = s * 0.08
    let cardRect = rect.insetBy(dx: inset, dy: inset)
    let radius = cardRect.width * 0.225

    let ctx = gfxContext.cgContext
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -s * 0.02),
        blur: s * 0.04,
        color: NSColor.black.withAlphaComponent(0.28).cgColor
    )

    let squircle = NSBezierPath(roundedRect: cardRect, xRadius: radius, yRadius: radius)
    let bgGradient = NSGradient(colors: [
        NSColor(calibratedRed: 0.14, green: 0.17, blue: 0.26, alpha: 1.0),
        NSColor(calibratedRed: 0.07, green: 0.09, blue: 0.15, alpha: 1.0)
    ])!
    bgGradient.draw(in: squircle, angle: -90)
    ctx.restoreGState()

    NSColor.white.withAlphaComponent(0.18).setStroke()
    squircle.lineWidth = max(1, s * 0.015)
    squircle.stroke()

    let mirrorDiameter = s * 0.56
    let mirrorRect = NSRect(
        x: (s - mirrorDiameter) / 2,
        y: (s - mirrorDiameter) / 2 + s * 0.02,
        width: mirrorDiameter,
        height: mirrorDiameter
    )
    let mirrorPath = NSBezierPath(ovalIn: mirrorRect)

    let ringGradient = NSGradient(colors: [
        NSColor(calibratedRed: 0.85, green: 0.90, blue: 1.0, alpha: 0.95),
        NSColor(calibratedRed: 0.42, green: 0.52, blue: 0.72, alpha: 0.95),
        NSColor(calibratedRed: 0.92, green: 0.95, blue: 1.0, alpha: 0.95)
    ])!
    let outerRing = NSBezierPath(ovalIn: mirrorRect.insetBy(dx: -s * 0.032, dy: -s * 0.032))
    ringGradient.draw(in: outerRing, angle: 45)

    let glassGradient = NSGradient(colors: [
        NSColor(calibratedRed: 0.34, green: 0.62, blue: 0.98, alpha: 1.0),
        NSColor(calibratedRed: 0.56, green: 0.42, blue: 0.96, alpha: 1.0),
        NSColor(calibratedRed: 0.18, green: 0.25, blue: 0.48, alpha: 1.0)
    ])!
    glassGradient.draw(in: mirrorPath, angle: -45)

    ctx.saveGState()
    mirrorPath.addClip()
    let shine = NSBezierPath()
    shine.move(to: NSPoint(x: mirrorRect.minX - s * 0.05, y: mirrorRect.midY + s * 0.06))
    shine.line(to: NSPoint(x: mirrorRect.midX + s * 0.08, y: mirrorRect.maxY + s * 0.05))
    shine.line(to: NSPoint(x: mirrorRect.maxX + s * 0.05, y: mirrorRect.maxY + s * 0.05))
    shine.line(to: NSPoint(x: mirrorRect.minX + s * 0.12, y: mirrorRect.minY - s * 0.05))
    shine.close()
    NSColor.white.withAlphaComponent(0.24).setFill()
    shine.fill()

    let dotSize = s * 0.09
    let dotRect = NSRect(x: mirrorRect.midX - dotSize / 2, y: mirrorRect.maxY - s * 0.15, width: dotSize, height: dotSize)
    NSColor(calibratedRed: 0.30, green: 0.95, blue: 0.60, alpha: 0.95).setFill()
    NSBezierPath(ovalIn: dotRect).fill()
    ctx.restoreGState()

    let handleW = s * 0.11
    let handleH = s * 0.14
    let handleRect = NSRect(x: (s - handleW) / 2, y: cardRect.minY + s * 0.055, width: handleW, height: handleH)
    let handlePath = NSBezierPath(roundedRect: handleRect, xRadius: handleW / 2, yRadius: handleW / 2)
    ringGradient.draw(in: handlePath, angle: 0)

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

func appendUInt32BE(_ data: inout Data, _ value: UInt32) {
    var be = value.bigEndian
    withUnsafeBytes(of: &be) { data.append(contentsOf: $0) }
}

let entries: [(String, Int)] = [
    ("icp4", 16),
    ("icp5", 32),
    ("icp6", 64),
    ("ic07", 128),
    ("ic08", 256),
    ("ic09", 512),
    ("ic10", 1024),
    ("ic11", 32),
    ("ic12", 64),
    ("ic13", 256),
    ("ic14", 512)
]

var body = Data()
var cache: [Int: Data] = [:]
for (typeCode, dim) in entries {
    let png = cache[dim] ?? {
        let d = renderIconData(size: dim)
        cache[dim] = d
        return d
    }()
    body.append(contentsOf: typeCode.utf8.prefix(4))
    appendUInt32BE(&body, UInt32(8 + png.count))
    body.append(png)
}

var icns = Data()
icns.append(contentsOf: "icns".utf8)
appendUInt32BE(&icns, UInt32(8 + body.count))
icns.append(body)

try icns.write(to: URL(fileURLWithPath: outputPath))
