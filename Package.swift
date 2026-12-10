// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "Fx87DECWEmulator",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "Fx87DECWEmulator", targets: ["Fx87DECWEmulator"])
    ],
    targets: [
        .executableTarget(
            name: "Fx87DECWEmulator",
            resources: [.process("Assets.xcassets")]
        ),
        .testTarget(
            name: "Fx87DECWEmulatorTests",
            dependencies: ["Fx87DECWEmulator"]
        )
    ]
)
