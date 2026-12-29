// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FanyiMeeting",
    platforms: [.macOS("14.2")],
    targets: [
        .executableTarget(
            name: "FanyiMeeting",
            path: "Sources/FanyiMeeting"
        )
    ],
    // v0.1 uses Swift 5 language mode to keep the AppKit/SwiftUI glue simple.
    // We'll tighten to full Swift 6 concurrency once the pipeline stabilises.
    swiftLanguageModes: [.v5]
)
