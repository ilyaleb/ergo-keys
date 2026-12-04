// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "ErgoKeys",
    platforms: [.macOS(.v15)],
    targets: [
        .executableTarget(
            name: "ErgoKeys",
            path: "Sources/ErgoKeys"
        )
    ],
    swiftLanguageModes: [.v5]
)
