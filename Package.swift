// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Dockling",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .library(name: "DocklingCore", targets: ["DocklingCore"]),
        .executable(name: "Dockling", targets: ["Dockling"])
    ],
    targets: [
        .target(
            name: "DocklingCore",
            path: "Sources/DocklingCore",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("ServiceManagement")
            ]
        ),
        .executableTarget(
            name: "Dockling",
            dependencies: ["DocklingCore"],
            path: "Sources/Dockling"
        ),
        .testTarget(
            name: "DocklingCoreTests",
            dependencies: ["DocklingCore"],
            path: "Tests/DocklingCoreTests"
        )
    ]
)
