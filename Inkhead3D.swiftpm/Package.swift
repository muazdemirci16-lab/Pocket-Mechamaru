// swift-tools-version: 5.8

import PackageDescription
import AppleProductTypes

let package = Package(
    name: "Inkhead 3D",
    platforms: [
        .iOS("16.0")
    ],
    products: [
        .iOSApplication(
            name: "Inkhead 3D",
            targets: ["AppModule"],
            bundleIdentifier: "com.example.pocketmechamaru.inkhead3d",
            teamIdentifier: "",
            displayVersion: "1.0",
            bundleVersion: "1",
            appIcon: .placeholder(icon: .gamepad),
            accentColor: .presetColor(.red),
            supportedDeviceFamilies: [
                .pad,
                .phone
            ],
            supportedInterfaceOrientations: [
                .landscapeRight,
                .landscapeLeft
            ]
        )
    ],
    targets: [
        .executableTarget(
            name: "AppModule",
            path: "."
        )
    ]
)
