import Network
import XCTest
@testable import Mockless

private final class RelayServer {
  let listener: NWListener
  private var connections: [NWConnection] = []
  private let queue = DispatchQueue(label: "relay")
  var onConnect: ((NWConnection) -> Void)?

  init() throws {
    let parameters = NWParameters.tcp
    let options = NWProtocolWebSocket.Options()

    options.autoReplyPing = true
    parameters.defaultProtocolStack.applicationProtocols.insert(options, at: 0)
    listener = try NWListener(using: parameters, on: .any)
    listener.newConnectionHandler = { [weak self] connection in
      guard let self else {
        return
      }

      self.connections.append(connection)
      connection.stateUpdateHandler = { state in
        if case .ready = state {
          self.onConnect?(connection)
        }
      }
      connection.start(queue: self.queue)
    }
  }

  func start() -> UInt16 {
    let ready = DispatchSemaphore(value: 0)

    listener.stateUpdateHandler = { state in
      if case .ready = state {
        ready.signal()
      }
    }
    listener.start(queue: queue)
    ready.wait()

    return listener.port!.rawValue
  }

  func send(_ text: String, on connection: NWConnection) {
    let metadata = NWProtocolWebSocket.Metadata(opcode: .text)
    let context = NWConnection.ContentContext(identifier: "text", metadata: [metadata])

    connection.send(
      content: Data(text.utf8),
      contentContext: context,
      isComplete: true,
      completion: .idempotent
    )
  }

  func stop() {
    connections.forEach { $0.cancel() }
    listener.cancel()
  }
}

final class MocklessClientTests: XCTestCase {
  private struct Paywall: Decodable, Equatable {
    let title: String
  }

  func testDeliversContentAndReconnects() throws {
    let server = try RelayServer()
    var count = 0

    server.onConnect = { connection in
      count += 1
      server.send(#"{"type":"content","content":{"title":"Go \#(count)"}}"#, on: connection)

      if count == 1 {
        DispatchQueue.global().asyncAfter(deadline: .now() + 0.3) {
          connection.cancel()
        }
      }
    }

    let port = server.start()
    let configuration = try XCTUnwrap(MocklessConfiguration(
      sessionId: "s1",
      relayURL: "ws://127.0.0.1:\(port)/v1/sessions/s1/app",
      token: "t"
    ))
    let client = MocklessClient(configuration: configuration)
    let first = expectation(description: "first content")
    let second = expectation(description: "content after reconnecting")
    let disconnected = expectation(description: "disconnected")

    disconnected.assertForOverFulfill = false
    var titles: [String] = []
    var states: [Bool] = []

    client
      .onContent(Paywall.self) { paywall in
        titles.append(paywall.title)
        (titles.count == 1 ? first : second).fulfill()
      }
      .onConnectionChange { connected in
        states.append(connected)

        if !connected {
          disconnected.fulfill()
        }
      }

    client.start()
    wait(for: [first, disconnected, second], timeout: 10, enforceOrder: true)
    client.stop()
    server.stop()

    XCTAssertEqual(titles, ["Go 1", "Go 2"])
    XCTAssertEqual(Array(states.prefix(3)), [true, false, true])
  }

  func testReportsUndecodableContent() throws {
    let server = try RelayServer()

    server.onConnect = { connection in
      server.send(#"{"type":"content","content":{"other":1}}"#, on: connection)
    }

    let port = server.start()
    let client = MocklessClient(configuration: try XCTUnwrap(MocklessConfiguration(
      sessionId: nil,
      relayURL: "ws://127.0.0.1:\(port)/app",
      token: "t"
    )))
    let failed = expectation(description: "decoding error")

    client
      .onContent(Paywall.self) { _ in XCTFail("Should not decode") }
      .onError { error in
        if error is DecodingError {
          failed.fulfill()
        }
      }
      .onConnectionChange { _ in
      }

    client.start()
    wait(for: [failed], timeout: 5)
    client.stop()
    server.stop()
  }
}
