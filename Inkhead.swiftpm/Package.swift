// swift-tools-version: 5.8

import PackageDescription
import AppleProductTypes

let package = Package(
    name: "Inkhead",
    platforms: [
        .iOS("16.0")
    ],
    products: [
        .iOSApplication(
            name: "Inkhead",
            targets: ["AppModule"],
            bundleIdentifier: "com.example.pocketmechamaru.inkhead",
            teamIdentifier: "",
            displayVersion: "1.0",
            bundleVersion: "1",
            appIcon: .asset("AppIcon"),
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
            path: ".",
            resources: [
                .process("Assets.xcassets"),
                .copy("Web")
            ]
        )
    ]
)
