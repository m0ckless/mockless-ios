import Foundation

public final class MocklessClient {
  public let configuration: MocklessConfiguration
  public private(set) var isConnected = false

  private let session: URLSession
  private var task: URLSessionWebSocketTask?
  private var isRunning = false
  private var generation = 0
  private var attempts = 0
  private var reconnection: DispatchWorkItem?
  private var contentHandlers: [(Data) -> Void] = []
  private var connectionHandlers: [(Bool) -> Void] = []
  private var errorHandlers: [(Error) -> Void] = []

  public init(configuration: MocklessConfiguration, session: URLSession = .shared) {
    self.configuration = configuration
    self.session = session
  }

  public convenience init?(
    environment: [String: String] = ProcessInfo.processInfo.environment
  ) {
    guard let configuration = MocklessConfiguration(environment: environment) else {
      return nil
    }

    self.init(configuration: configuration)
  }

  deinit {
    reconnection?.cancel()
    task?.cancel(with: .goingAway, reason: nil)
  }

  @discardableResult
  public func onContent(_ handler: @escaping (Data) -> Void) -> Self {
    contentHandlers.append(handler)

    return self
  }

  @discardableResult
  public func onContent<T: Decodable>(
    _ type: T.Type,
    decoder: JSONDecoder = JSONDecoder(),
    _ handler: @escaping (T) -> Void
  ) -> Self {
    onContent { [weak self] data in
      do {
        handler(try decoder.decode(T.self, from: data))
      } catch {
        self?.errorHandlers.forEach { $0(error) }
      }
    }
  }

  @discardableResult
  public func onConnectionChange(_ handler: @escaping (Bool) -> Void) -> Self {
    connectionHandlers.append(handler)

    return self
  }

  @discardableResult
  public func onError(_ handler: @escaping (Error) -> Void) -> Self {
    errorHandlers.append(handler)

    return self
  }

  @discardableResult
  public func send(_ message: Any) -> Bool {
    guard isConnected, let task, let data = MocklessMessage.message(message) else {
      return false
    }

    task.send(.string(String(decoding: data, as: UTF8.self))) { [weak self] error in
      guard let error else {
        return
      }

      DispatchQueue.main.async {
        self?.errorHandlers.forEach { $0(error) }
      }
    }

    return true
  }

  @discardableResult
  public func send<T: Encodable>(
    _ value: T,
    encoder: JSONEncoder = JSONEncoder()
  ) -> Bool {
    guard
      let data = try? encoder.encode(value),
      let message = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
    else {
      return false
    }

    return send(message)
  }

  public func start() {
    guard !isRunning else {
      return
    }

    isRunning = true
    attempts = 0
    connect()
  }

  public func stop() {
    isRunning = false
    generation += 1
    reconnection?.cancel()
    reconnection = nil
    task?.cancel(with: .goingAway, reason: nil)
    task = nil
    setConnected(false)
  }

  private func connect() {
    generation += 1

    let generation = generation
    let task = session.webSocketTask(with: configuration.relayURL)

    self.task = task
    task.resume()
    task.sendPing { [weak self] error in
      DispatchQueue.main.async {
        guard let self, self.isCurrent(generation), error == nil else {
          return
        }

        self.attempts = 0
        self.setConnected(true)
      }
    }
    receive(task, generation: generation)
  }

  private func receive(_ task: URLSessionWebSocketTask, generation: Int) {
    task.receive { [weak self] result in
      DispatchQueue.main.async {
        guard let self, self.isCurrent(generation) else {
          return
        }

        switch result {
        case .success(let message):
          self.attempts = 0
          self.setConnected(true)
          self.handle(message)
          self.receive(task, generation: generation)
        case .failure(let error):
          self.errorHandlers.forEach { $0(error) }
          self.reconnect()
        }
      }
    }
  }

  private func isCurrent(_ generation: Int) -> Bool {
    isRunning && generation == self.generation
  }

  private func reconnect() {
    task?.cancel(with: .goingAway, reason: nil)
    task = nil
    generation += 1
    setConnected(false)

    let reconnection = DispatchWorkItem { [weak self] in
      guard let self, self.isRunning else {
        return
      }

      self.connect()
    }
    let delay = min(30, pow(2, Double(min(attempts, 5))))

    attempts += 1
    self.reconnection = reconnection
    DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: reconnection)
  }

  private func handle(_ message: URLSessionWebSocketTask.Message) {
    let data: Data? = switch message {
    case .data(let data): data
    case .string(let string): Data(string.utf8)
    @unknown default: nil
    }

    guard let data, let content = MocklessMessage.content(from: data) else {
      return
    }

    contentHandlers.forEach { $0(content) }
  }

  private func setConnected(_ connected: Bool) {
    guard connected != isConnected else {
      return
    }

    isConnected = connected
    connectionHandlers.forEach { $0(connected) }
  }
}
