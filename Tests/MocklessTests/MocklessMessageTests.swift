import XCTest
@testable import Mockless

final class MocklessMessageTests: XCTestCase {
  private func content(_ message: String) -> String? {
    MocklessMessage.content(from: Data(message.utf8)).map { String(decoding: $0, as: UTF8.self) }
  }

  func testExtractsAnyJSONContent() {
    XCTAssertEqual(content(#"{"type":"content","content":{"title":"Go"}}"#), #"{"title":"Go"}"#)
    XCTAssertEqual(content(#"{"type":"content","content":[1,2]}"#), "[1,2]")
    XCTAssertEqual(content(#"{"type":"content","content":"hi"}"#), #""hi""#)
    XCTAssertEqual(content(#"{"type":"content","content":null}"#), "null")
  }

  func testIgnoresOtherMessages() {
    XCTAssertNil(content(#"{"type":"other","content":1}"#))
    XCTAssertNil(content(#"{"type":"content"}"#))
    XCTAssertNil(content("not json"))
  }

  func testWrapsMessagesSentByTheApp() throws {
    let data = try XCTUnwrap(MocklessMessage.message(["received": 2]))
    let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])

    XCTAssertEqual(json["type"] as? String, "message")
    XCTAssertEqual((json["message"] as? [String: Any])?["received"] as? Int, 2)
  }

  func testRefusesInvalidMessages() {
    XCTAssertNil(MocklessMessage.message(Date()))
  }
}
