# CLAUDE.md

Guidance for AI assistants working in this repository.

## Project overview

`Test.swiftpm` is a minimal SwiftUI iOS app packaged as a Swift Playgrounds
app package (a `.swiftpm` directory). It currently shows a single full-screen
"OK" button whose action is not implemented yet.

- Language: Swift (tools version 5.9)
- UI framework: SwiftUI
- Platform: iOS 18+ (`.iOS(.v18)`)
- No external dependencies, no tests, no CI

## Repository layout

```
Test.swiftpm/
├── Package.swift            # SwiftPM manifest: one executable target "Test" at Sources/
└── Sources/
    ├── App.swift            # @main entry point: TestApp -> WindowGroup { ContentView() }
    └── ContentView.swift    # Root view: centered .borderedProminent "OK" button (TODO action)
```

All Swift files live flat in `Sources/`. The target uses `path: "Sources"`, so
any `.swift` file added there is compiled automatically — no manifest change is
needed for new source files.

## Architecture

- `TestApp` (`Sources/App.swift`) is the `@main` `App`. It owns a single
  `WindowGroup` scene hosting `ContentView`.
- `ContentView` (`Sources/ContentView.swift`) is the only view. The button's
  closure contains `// TODO: handle action`; this is the natural place to add
  behavior.
- There is no model layer, state management, persistence, or networking yet.
  When adding state, prefer SwiftUI-native tools available on iOS 18
  (`@State`, `@Observable` / `@Bindable`, `@Environment`) over older
  `ObservableObject` patterns unless there is a reason not to.

## Building and running

The project targets iOS and uses SwiftUI, so it must be built on Apple
platforms:

- **Swift Playgrounds (iPad/Mac):** open the `Test.swiftpm` folder.
- **Xcode (macOS):** open the `Test.swiftpm` folder (or `Package.swift`) and
  run on an iOS 18+ simulator or device.

The cloud/Linux environment used by remote AI sessions has **no Swift
toolchain and no Xcode**, and SwiftUI is unavailable on Linux anyway. You
cannot compile or run the app there. Review changes carefully by reading them,
and say plainly in your summary that the code was not compiled.

### Known caveat: manifest is a plain SwiftPM package

`Package.swift` declares only an `.executableTarget` and does **not** use the
Swift Playgrounds app product format (`import AppleProductTypes` plus
`products: [.iOSApplication(name:..., bundleIdentifier:..., ...)]`).
Swift Playgrounds / Xcode normally generate that product block for `.swiftpm`
apps; without it the package may not be recognized as a runnable iOS app
(no bundle identifier, icon, orientations, etc.). If the app fails to launch
as an app, adding an `.iOSApplication` product is the likely fix. Don't make
this change unprompted — mention it to the user instead.

## Conventions

- 4-space indentation, one type per file, file named after its primary type
  (`ContentView.swift`) — except the entry point, which lives in `App.swift`.
- `import SwiftUI` at the top of each file; no other imports are used.
- Keep views small; extract subviews into their own files in `Sources/` as the
  UI grows.
- Use SwiftUI modifiers idiomatically (e.g. `.buttonStyle(.borderedProminent)`,
  `.frame(maxWidth: .infinity, maxHeight: .infinity)` for full-screen layout).
- Keep the deployment target at iOS 18 unless asked; newer APIs need
  `if #available` checks.
- No third-party dependencies — ask before adding any to `Package.swift`.

## Git workflow

- History is small (initial commit: "Initial SwiftUI iOS app setup for Swift
  Playgrounds"). Write short, imperative commit messages.
- AI sessions work on `claude/...` feature branches; do not push to other
  branches without permission, and don't open pull requests unless asked.
- Don't commit Xcode/Playgrounds user state (`.swiftpm/xcode/`, `xcuserdata/`,
  `.build/`, `DerivedData/`). There is no `.gitignore` yet; add one if such
  files start appearing.
