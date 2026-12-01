// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ElvishStudy",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "ElvishStudy", targets: ["ElvishStudy"])],
    targets: [
        .executableTarget(name: "ElvishStudy", resources: [
            .process("Resources/eldamo.json"),
            .copy("Resources/VoicePacks"),
            .copy("Resources/Brand")
        ]),
        .testTarget(name: "ElvishStudyTests", dependencies: ["ElvishStudy"])
    ]
)
