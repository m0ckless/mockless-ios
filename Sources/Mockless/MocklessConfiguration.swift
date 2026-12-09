import Foundation

public struct MocklessConfiguration: Equatable {
  public static let sessionIdKey = "MOCKLESS_SESSION_ID"
  public static let relayURLKey = "MOCKLESS_RELAY_URL"
  public static let tokenKey = "MOCKLESS_TOKEN"

  public let sessionId: String?
  public let relayURL: URL

  public init?(sessionId: String?, relayURL: String, token: String) {
    guard
      !token.isEmpty,
      var components = URLComponents(string: relayURL),
      let scheme = components.scheme?.lowercased(),
      scheme == "ws" || scheme == "wss"
    else {
      return nil
    }

    var queryItems = (components.queryItems ?? []).filter { $0.name != "token" }
    queryItems.append(URLQueryItem(name: "token", value: token))
    components.queryItems = queryItems

    guard let url = components.url else {
      return nil
    }

    self.sessionId = sessionId
    self.relayURL = url
  }

  public init?(environment: [String: String] = ProcessInfo.processInfo.environment) {
    guard
      let relayURL = environment[Self.relayURLKey],
      let token = environment[Self.tokenKey]
    else {
      return nil
    }

    self.init(
      sessionId: environment[Self.sessionIdKey],
      relayURL: relayURL,
      token: token
    )
  }
}
