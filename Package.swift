// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "GaugeCluster",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "GaugeCluster",
            path: "Sources/GaugeCluster",
            linkerSettings: [
                .linkedFramework("IOKit"),
                .linkedFramework("AppKit"),
            ]
        )
    ]
)
