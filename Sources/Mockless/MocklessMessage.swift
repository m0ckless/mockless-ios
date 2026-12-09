import Foundation

public enum MocklessMessage {
  public static func content(from data: Data) -> Data? {
    guard
      let message = try? JSONSerialization.jsonObject(
        with: data,
        options: [.fragmentsAllowed]
      ) as? [String: Any],
      message["type"] as? String == "content",
      let content = message["content"]
    else {
      return nil
    }

    if content is NSNull {
      return Data("null".utf8)
    }

    return try? JSONSerialization.data(
      withJSONObject: content,
      options: [.fragmentsAllowed]
    )
  }

  public static func message(_ message: Any) -> Data? {
    let payload: [String: Any] = ["type": "message", "message": message]

    guard JSONSerialization.isValidJSONObject(payload) else {
      return nil
    }

    return try? JSONSerialization.data(withJSONObject: payload)
  }
}
