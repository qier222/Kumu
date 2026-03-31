## Working agreements

- Prefer `Task` over `DispatchQueue` unless lower-level GCD control is necessary
- Prefer SwiftUI over AppKit unless AppKit is required for a specific macOS capability
- Prefer `struct` over `class` unless reference semantics or object identity is required
- Prefer `@Observable` over `ObservableObject` for new code, unless compatibility with existing architecture requires otherwise
- Prefer Swift over Objective-C
- Use `./scripts/buildDebug.sh` to build the app
- When using SwiftData, prefer batching related writes in a transaction instead of calling `save()` repeatedly
- Use `Logger` instead of `print`. Logger labels must consistently start with `com.getkumu.`
- Use `tuist generate --no-open` to generate the Xcode project without opening it automatically
