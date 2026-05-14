## Working agreements

- Prefer `Task` over `DispatchQueue` unless lower-level GCD control is necessary
- Prefer SwiftUI over AppKit unless AppKit is required for a specific macOS capability
- In SwiftUI, avoid using `+` to concatenate `Text` or strings for display text. Use string interpolation in a single `Text`, such as `Text("Hello \(name)")`, or compose separate views when styling requires distinct segments.
- Prefer `struct` over `class` unless reference semantics or object identity is required
- Prefer `@Observable` over `ObservableObject` for new code, unless compatibility with existing architecture requires otherwise
- Prefer Swift over Objective-C
- Use `mise run dev` to build the app
- Debug bundle id is `com.0xtangerine.kumu-debug`; Release bundle id is `com.0xtangerine.kumu`
- When using Computer Use with Kumu, target only the Debug bundle (`com.0xtangerine.kumu-debug`), never the Release bundle
- When using SwiftData, prefer batching related writes in a transaction instead of calling `save()` repeatedly
- Use `Logger` instead of `print`. Logger labels must consistently start with `kumu.`
- Use `tuist generate --no-open` to generate the Xcode project without opening it automatically
