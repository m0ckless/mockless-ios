import XCTest
@testable import Mockless

final class MocklessConfigurationTests: XCTestCase {
  func testReadsTheLaunchEnvironment() throws {
    let configuration = try XCTUnwrap(MocklessConfiguration(environment: [
      "MOCKLESS_SESSION_ID": "6b129c15b7faaf3c6421078d",
      "MOCKLESS_RELAY_URL": "wss://api.mockless.dev/v1/sessions/6b129c15b7faaf3c6421078d/app",
      "MOCKLESS_TOKEN": "eyJ.abc.def",
    ]))

    XCTAssertEqual(configuration.sessionId, "6b129c15b7faaf3c6421078d")
    XCTAssertEqual(
      configuration.relayURL.absoluteString,
      "wss://api.mockless.dev/v1/sessions/6b129c15b7faaf3c6421078d/app?token=eyJ.abc.def"
    )
  }

  func testIsNilWhenNotLaunchedByMockless() {
    XCTAssertNil(MocklessConfiguration(environment: [:]))
    XCTAssertNil(MocklessConfiguration(environment: ["MOCKLESS_RELAY_URL": "wss://x/app"]))
    XCTAssertNil(MocklessClient(environment: [:]))
  }

  func testRejectsInvalidValues() {
    XCTAssertNil(MocklessConfiguration(sessionId: nil, relayURL: "https://x/app", token: "t"))
    XCTAssertNil(MocklessConfiguration(sessionId: nil, relayURL: "wss://x/app", token: ""))
  }

  func testReplacesAnExistingToken() throws {
    let configuration = try XCTUnwrap(
      MocklessConfiguration(sessionId: nil, relayURL: "ws://x/app?token=old&a=1", token: "new")
    )

    XCTAssertEqual(configuration.relayURL.absoluteString, "ws://x/app?a=1&token=new")
  }
}
