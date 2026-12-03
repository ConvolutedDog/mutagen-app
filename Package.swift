// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "MutagenApp",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "MutagenCore", targets: ["MutagenCore"]),
        .library(name: "MutagenUI", targets: ["MutagenUI"]),
        .executable(name: "MutagenApp", targets: ["MutagenApp"]),
        .executable(name: "RenderPreviews", targets: ["RenderPreviews"]),
        .executable(name: "MutagenCoreChecks", targets: ["MutagenCoreChecks"]),
    ],
    targets: [
        .target(
            name: "MutagenCore",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .target(
            name: "MutagenUI",
            dependencies: ["MutagenCore"],
            resources: [.process("Resources")],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .executableTarget(
            name: "MutagenApp",
            dependencies: ["MutagenCore", "MutagenUI"],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .executableTarget(
            name: "RenderPreviews",
            dependencies: ["MutagenCore", "MutagenUI"],
            path: "Tools/RenderPreviews",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .executableTarget(
            name: "MutagenCoreChecks",
            dependencies: ["MutagenCore"],
            path: "Tests/MutagenCoreChecks",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
    ]
)
