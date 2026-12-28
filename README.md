# Idle for macOS 0.0.1

Idle is a local SwiftUI client for editing product specs, reviewing Git and agent
history, and continuing conversations. Editing and history work offline.
Conversations use a connection you test and explicitly select.

## Open in Xcode

Use macOS 15 or later, Xcode with Swift 6, Git 2.29 or later with SHA-256
repository support, Python 3.9 or later, and [rustup](https://rustup.rs).

1. Open **[Idle.xcodeproj](Idle.xcodeproj)**. Pick the **IdleMac** scheme and **My Mac**.
2. Press **⌘R** to run the app with the debugger or **⌘U** to run both test suites.
3. For a SwiftUI preview, open `Sources/IdleMac/IdleApp.swift` and show the canvas.

The project and shared scheme are checked in. XcodeGen is only needed when
regenerating the project. Builds use the current Mac’s architecture and local
signing. These development builds have no Developer ID signature or notarization.

The first build needs network access to GitHub, crates.io and the Rust toolchain
servers. Xcode resolves Yams through SwiftPM. The IdleNative target fetches the
pinned public repositories into `.deps/`, builds the Rust library, generates
the Swift bindings, and prepares the icon and license notices. Allow several
minutes for a cold build. The repository selects Rust 1.97.0 and installs
BoltFFI CLI 0.31.0 into `.build-tools/` if needed. If a pinned checkout has
local changes or a different revision, bootstrap stops so you can keep your work.

## Command line

The scripts use the same Xcode scheme and keep their products under
`.build/Xcode`. The test script also checks Rust formatting and Clippy.

```sh
Scripts/test.sh
Scripts/build.sh debug
open .build/Xcode/Build/Products/Debug/Idle.app
Scripts/build.sh release
open .build/Xcode/Build/Products/Release/Idle.app
```

Tests use temporary folders, Git, the linked Rust code, local Python processes
and a loopback HTTP server. No provider account, API key or private workspace
is required. For SwiftPM-only development, run `Scripts/bindings.sh` before
`swift test --disable-automatic-resolution`. SwiftPM builds the command and
library targets. Xcode packages the complete application. The release script also wraps the same
Rust archive and its C module in `IdleNative.xcframework` beside the app. It
contains the macOS slice for the build architecture. The generated Swift
wrapper is in `Generated/Native/IdleNativeBoltFFI.swift` after the build.

## Try the app

- Choose **Idle → Show Welcome** for a local example of a requirement, a suggestion and a repair.
- Use **⌘O** to open a folder. Choose **Spec → Overview** to validate all discovered entries. Use **⇧⌘O** to open a standalone product by filename.
- For a small sample, open `Fixtures/Books` and select the Library product’s `open-book` flow. Follow a qualified call into its module or choose a macOS visit to see the reference image and controls. **⌘[** goes back.
- Edit a story, individual step or check. Use YAML for multiline blocks and advanced edits. **⌘S** opens review. Save checks the staged graph, branch and original file before writing. A separate Activity record keeps each saved file and its prior contents.
- **⌘N** creates an empty session, including offline. **Return** adds a line. **⌘Return** sends the selected session's draft. The provider is bound on the first send. Start a linked session to use another destination.
- Choose **Activity → All Activity**. **⌘F** searches the history. Select a row and press **Space** to inspect the recorded document. The inspector links to related records and the original Git revision.
- Use **Workspace Settings → Import EditChain snapshot** to copy one stationary archive into a checkout. Select its directory of numbered `.eclog` segments with any associated `blobs/`. Allow enough space for the copy and index. Imported sessions are read-only. Import does not open a provider connection.

## Runtime boundaries

| Layer | Responsibility |
| --- | --- |
| SwiftUI in `Sources/IdleMac` | Mac window, sheets, keyboard, marked text, navigation and editor. |
| `Sources/IdleKit` | Checkout identity, spec discovery and validation, provider adapters and the actor driving the generated app-core protocol. |
| `.deps/app-core` | Shared Crux session and workspace state, timeline navigation, typed effects and continuation IDs. The app checks protocol 15 before dispatching. |
| `Native` | In-process Rust effects and spec validation via BoltFFI. A per-checkout file lock serializes history access. |
| `.deps/host-tools` | Bound history service, indexed timeline queries, Git documents and exact content previews. |
| `.deps/editchain` | Append-only operations, relationships, content blobs and indexes. Saved records reference the Git revision observed when accepted. |
| `.deps/spec` | The linked Rust library validates every product in the staged entries before a reviewed write. |

The `IdleNative` build target produces a single `libidle_native.a`. It includes
the pinned app-core bridge, host-tools, EditChain and the spec validator.
Cargo resolves the runtime graph with `Native/Cargo.lock`. The app-core type
generator runs separately in `Generated/Core` with `Scripts/Bindings.lock`.
Git and explicitly chosen ACP agents still run as external programs.

Edit [project.yml](project.yml) when changing targets. Keep the input and
output lists in `Scripts/Native*.xcfilelist` current for incremental builds.
After building once to populate the generated source groups, run
`xcodegen generate` (tested with XcodeGen 2.47.0) and commit the updated
project and shared scheme. Keep the Yams pin consistent with `Package.resolved`
and its [license copy](Licenses/README.md).

## Storage and permissions

Local state is under `~/Library/Application Support/ai.idle.mac/Workspaces/`. A directory is keyed by the canonical folder and Git branch, or the commit for a detached checkout. The Mac account owns this data. Drafts, tested configuration, history, saved spec contents and responses are stored locally in readable form. Recent paths and navigation selections use the app's preferences. The folder switcher opens existing worktrees and never forces a checkout.

The **local model** connection sends conversation text to a loopback OpenAI-compatible chat endpoint. It does not attach files. An **ACP** connection runs the exact executable selected in Settings with the privileges of the Mac user. Its own configuration decides sign-in, network and tool behavior. Idle advertises no client filesystem or terminal capabilities and declines requests for extra permission. The agent process is **not sandboxed**. Use a trusted executable and workspace. Testing sends one sample prompt in a temporary folder. Sending a conversation runs the agent in the selected checkout. No models, credentials or agents are bundled.

The eight command presets are starting points. Adapter versions and resumption support vary. A subsequent ACP turn requires session loading. An interrupted request remains visible and is never automatically resubmitted. Use a new linked session if the original cannot resume.

## Current scope

This build supports one local window, one active turn at a time, manual refresh, manual provider setup, and read-only Watchdog status. The board groups local turns by recorded outcome. The example runs independently of workspace activity. Background coordination, ongoing permissions, managed or remote workspaces, model downloads, cloud account setup and Compare are outside this build.

## License

Idle for macOS is available under the [MIT license](LICENSE).
The build places `LICENSE` and `ThirdPartyNotices.txt` in the signed app’s
`Contents/Resources` directory. Keep both files with the app when distributing
a build. See [Licenses](Licenses/README.md) for the source of the additional texts.
