## Working agreements

- Prefer `Task` over `DispatchQueue` unless lower-level GCD control is necessary
- Prefer SwiftUI over AppKit unless AppKit is required for a specific macOS capability
- In SwiftUI, avoid using `+` to concatenate `Text` or strings for display text. Use string interpolation in a single `Text`, such as `Text("Hello \(name)")`, or compose separate views when styling requires distinct segments.
- Prefer `struct` over `class` unless reference semantics or object identity is required
- Prefer `@Observable` over `ObservableObject` for new code, unless compatibility with existing architecture requires otherwise
- Prefer Swift over Objective-C
- Use `bash ./scripts/buildDebug.sh` to build the app
- When using SwiftData, prefer batching related writes in a transaction instead of calling `save()` repeatedly
- Use `Logger` instead of `print`. Logger labels must consistently start with `kumu.`
- Use `tuist generate --no-open` to generate the Xcode project without opening it automatically

## Commenting

- Write all comment content in Chinese, using concise and precise wording.
- Use Swift Documentation Comments (`///`) for public APIs and for internal declarations whose contract is non-obvious or relied on across files.
- Use regular comments (`//`) inside function bodies to explain non-obvious logic, invariants, concurrency assumptions, performance tradeoffs, or side effects.
- Describe intent, constraints, and behavior; do not restate what the code literally does.
- Include `- Parameters`, `- Returns`, and `- Throws` only when they add useful contract information; do not add boilerplate.
- Document edge cases, side effects, thread/actor expectations, persistence implications, and failure behavior when relevant.
- Add `- Precondition` and `- Postcondition` when callers or maintainers need those guarantees to use the code safely.
- Use `- Note`, `- Warning`, or `- Important` for surprising behavior, risk, migration constraints, or compatibility decisions.
- Prefer short focused comments over long prose.
- Keep comments updated with code changes; stale comments should be removed or rewritten in the same change.
- Use `// MARK:` only for meaningful structural sections, not as visual noise.
- Maintain consistent terminology across the codebase.
- Prefer examples only when an API is otherwise easy to misuse or hard to infer from the signature.
- Do not add comments for self-explanatory code, trivial accessors, or obvious SwiftUI composition.
