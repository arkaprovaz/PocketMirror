// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PocketMirror",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(
            name: "PocketMirror",
            targets: ["PocketMirror"]
        )
    ],
    targets: [
        .executableTarget(
            name: "PocketMirror",
            path: "Sources/PocketMirror",
            linkerSettings: [
                .linkedFramework("SwiftUI"),
                .linkedFramework("AppKit"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("CoreMedia"),
                .linkedFramework("CoreVideo"),
                .linkedFramework("CoreImage"),
                .linkedFramework("Carbon"),
                .linkedFramework("ServiceManagement")
            ]
        )
    ]
)
