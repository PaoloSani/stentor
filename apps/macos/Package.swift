// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "Stentor",
    platforms: [.macOS(.v14)],
    dependencies: [
        // In-app updates, shared by Paolo's Mac apps (a private submodule: see its README).
        .package(path: "../../third_party/ps-update-kit"),
    ],
    targets: [
        .executableTarget(
            name: "Stentor",
            dependencies: [.product(name: "PSUpdateKitUI", package: "ps-update-kit")],
            path: "Sources/Stentor",
            swiftSettings: [.unsafeFlags(["-Ounchecked"])]
        ),
    ]
)
