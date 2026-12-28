// swift-tools-version: 6.0
import Foundation
import PackageDescription

// Absolute path of this package (the `native/` directory), so the build
// works from any checkout location. Fetch the ONNX Runtime bundle first
// with scripts/fetch_onnxruntime.sh.
let packageDir = URL(fileURLWithPath: #filePath).deletingLastPathComponent().path
let ortLibDir = "\(packageDir)/Vendor/onnxruntime/lib"
let tinyasrLibDir = "\(packageDir)/Vendor/tinyasr/lib"

let package = Package(
    name: "S2STNative",
    platforms: [
        .macOS(.v15),
    ],
    products: [
        .library(name: "S2STCore", targets: ["S2STCore"]),
        .executable(name: "s2st", targets: ["s2st-cli"]),
    ],
    dependencies: [
        .package(url: "https://github.com/argmaxinc/WhisperKit.git", exact: "1.2.0"),
        .package(url: "https://github.com/jpsim/Yams.git", from: "6.0.0"),
        .package(url: "https://github.com/FluidInference/FluidAudio.git", exact: "0.9.1"),
    ],
    targets: [
        .target(
            name: "CPiper",
            path: "Sources/CPiper",
            publicHeadersPath: "include",
            cSettings: [
                .headerSearchPath("../../Vendor/onnxruntime/include"),
                .unsafeFlags(["-I/opt/homebrew/include"]),
            ],
            linkerSettings: [
                .unsafeFlags([
                    "-L/opt/homebrew/lib",
                    "-lespeak-ng",
                    "-L\(ortLibDir)",
                    "-lonnxruntime",
                    "-Xlinker", "-rpath", "-Xlinker", "/opt/homebrew/lib",
                    "-Xlinker", "-rpath", "-Xlinker", ortLibDir,
                ]),
            ]
        ),
        .target(
            name: "CTinyASR",
            path: "Sources/CTinyASR",
            publicHeadersPath: "include",
            cSettings: [
                .unsafeFlags(["-I\(packageDir)/Vendor/tinyasr/include"]),
            ],
            linkerSettings: [
                .unsafeFlags([
                    "-L\(tinyasrLibDir)",
                    "-ltinyasr",
                ]),
            ]
        ),
        .target(
            name: "S2STCore",
            dependencies: [
                "CPiper",
                "CTinyASR",
                .product(name: "WhisperKit", package: "WhisperKit"),
                .product(name: "Yams", package: "Yams"),
                .product(name: "FluidAudio", package: "FluidAudio"),
            ],
            path: "Sources/S2STCore"
        ),
        .executableTarget(
            name: "s2st-cli",
            dependencies: ["S2STCore"],
            path: "Sources/s2st-cli"
        ),
        .testTarget(
            name: "S2STCoreTests",
            dependencies: ["S2STCore"],
            path: "Tests/S2STCoreTests"
        ),
    ]
)
