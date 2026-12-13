// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "WiFiSpeedScout",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "WiFiSpeedScout", targets: ["WiFiSpeedScout"])
    ],
    targets: [
        .target(name: "WiFiSpeedScoutCore"),
        .executableTarget(
            name: "WiFiSpeedScout",
            dependencies: ["WiFiSpeedScoutCore"],
            linkerSettings: [
                .linkedFramework("CoreWLAN"),
                .linkedFramework("CoreLocation"),
                .linkedFramework("AppKit")
            ]
        ),
        .testTarget(name: "WiFiSpeedScoutCoreTests", dependencies: ["WiFiSpeedScoutCore"])
    ]
)
