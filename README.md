# Mockless for iOS

Live content from [Mockless](https://mockless.dev) previews in iOS apps (iOS 13+).

Add `https://github.com/m0ckless/mockless-ios` with Swift Package Manager (File → Add Package Dependencies…), then decode the content into your own `Decodable` type:

```swift
import Mockless

struct PreviewContent: Decodable {
  var title = "Go premium"
}

let client = MocklessClient()

client?
  .onContent(PreviewContent.self) { content in
    // Update your views
  }
  .start()
```

`MocklessClient()` is `nil` when the app wasn't launched by Mockless. See the [documentation](https://mockless.dev/docs/guides/content).
