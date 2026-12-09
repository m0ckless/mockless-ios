// swift-tools-version: 5.9

import PackageDescription

let package = Package(
  name: "Mockless",
  platforms: [
    .iOS(.v13),
    .macOS(.v10_15),
  ],
  products: [
    .library(name: "Mockless", targets: ["Mockless"]),
  ],
  targets: [
    .target(name: "Mockless"),
    .testTarget(name: "MocklessTests", dependencies: ["Mockless"]),
  ]
)
