// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Subvocal",
    platforms: [
        .macOS(.v15)
    ],
    dependencies: [
        .package(url: "https://github.com/soniqo/speech-swift.git", branch: "main")
    ],
    targets: [
        .executableTarget(
            name: "Subvocal",
            dependencies: [
                .product(name: "KokoroTTS", package: "speech-swift"),
                .product(name: "AudioCommon", package: "speech-swift"),
            ],
            path: "Sources/Subvocal",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        ),
        .testTarget(
            name: "SubvocalTests",
            dependencies: ["Subvocal"],
            path: "Tests/SubvocalTests",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        ),
    ]
)
