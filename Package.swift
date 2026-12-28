// swift-tools-version: 5.10
import PackageDescription
let package = Package(name: "Courtside", platforms: [.macOS(.v14)], targets: [
 .executableTarget(name: "Courtside"),
 .testTarget(name: "CourtsideTests",dependencies:["Courtside"])
])
