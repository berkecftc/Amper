// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Amper",
    platforms: [.macOS(.v15)],
    targets: [
        .executableTarget(
            name: "Amper",
            path: "Sources/Amper",
            swiftSettings: [.swiftLanguageMode(.v5)],
            linkerSettings: [
                .linkedFramework("IOKit"),
                .linkedFramework("ServiceManagement"),
                .linkedFramework("UserNotifications"),
                .linkedFramework("CoreBluetooth"),
                .linkedFramework("IOBluetooth"),
            ]
        )
    ]
)
