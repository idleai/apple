# Idle for macOS 0.0.1

Idle is a local SwiftUI client for editing product specs, reviewing Git and agent
history, and continuing conversations. Editing and history work offline.
Conversations use a connection you test and explicitly select.

## Open in Xcode

Use macOS 15 or later, Xcode with Swift 6, Git 2.29 or later with SHA-256
repository support, Python 3.9 or later, and [rustup](https://rustup.rs).

1. Open [Idle.xcodeproj](Idle.xcodeproj). Choose **IdleMac** and **My Mac**.
2. Press **⌘R** to run, or **⌘U** to test the app and its libraries.
3. For a preview, open [Shell.swift](Apps/IdleMac/App/Shell.swift) and show the canvas.

The project and shared scheme are checked in. Xcode resolves three local Swift
packages and one external dependency, Yams. The first build fetches pinned
Rust sources into `.deps/` and builds the static library with Rust 1.97.0.
Allow several minutes and network access to GitHub, crates.io and the Rust
toolchain servers. Bootstrap leaves modified dependency checkouts intact and
reports a mismatch. XcodeGen and the BoltFFI CLI are only needed for maintenance.

## Project layout

```text
Idle.xcodeproj                         Mac application and test scheme
├── Apps/IdleMac                       Window, navigation, features and settings
│   ├── Packages/IdleUI                SwiftUI controls and artwork
│   └── Packages/IdleKit               Workspace, conversations and spec editing
│       ├── Yams                       YAML parsing
│       └── Packages/IdleNative        Swift interface to the linked Rust code
├── Native                             Rust adapter and pinned Cargo graph
├── Tests/IdleMacTests                 Hosted Mac application tests
├── BuildSupport                       Build scripts, inputs and generators
└── Fixtures/Books                     Sample workspace
```

[IdleUI](Packages/IdleUI) can build independently of Rust on macOS and iOS.
[IdleKit](Packages/IdleKit) and [IdleNative](Packages/IdleNative) currently
target macOS. Git and local provider processes live in IdleKit’s
[macOS directory](Packages/IdleKit/Sources/IdleKit/Platform/macOS).
The app uses IdleKit’s client types and never imports the generated bindings.

IdleKit’s Bridge actor owns the app-core shell, handles typed effects and
tracks continuation IDs. IdleNative checks protocol 15 and handles the binary
format. The **BuildRust** target produces one `libidle_native.a` containing
app-core, host-tools, EditChain and the spec validator. A per-checkout file
lock serializes local history access. Git and agents still run as external
programs. The linked validator checks each product in a staged copy before
the app writes a reviewed change.

## Command line

These commands use the shared scheme and local signing for the build Mac.
The resulting app has no Developer ID signature or notarization.

```sh
BuildSupport/test.sh
BuildSupport/build.sh debug
open .build/Xcode/Build/Products/Debug/Idle.app
BuildSupport/build.sh release
open .build/Xcode/Build/Products/Release/Idle.app
```

The test script also checks Rust formatting and Clippy. The Xcode integration
test target compiles the IdleKit and IdleNative tests with an explicit dependency on
**BuildRust**, so the first test run waits for the archive. The IdleUI tests run
independently under the same scheme. Tests use temporary
folders, Git, local Python processes and a loopback server. They need no
provider account or private workspace.

For standalone package development, build the archive once and pass its
directory to the Swift linker. Rerun the native build after Rust changes.

```sh
swift test --package-path Packages/IdleUI
BuildSupport/native.sh
swift test --package-path Packages/IdleNative -Xlinker -L"$PWD/Generated/Link"
swift test --package-path Packages/IdleKit -Xlinker -L"$PWD/Generated/Link"
```

The release script also packages the same library and its C module in
`IdleNative.xcframework` beside the app. It contains one macOS slice for the
build architecture.

## Try the app

- Choose **Idle → Show Welcome** for a local example of a requirement, a suggestion and a repair.
- Use **⌘O** to open a folder. Choose **Spec → Overview** to validate all discovered entries. Use **⇧⌘O** to open a standalone product by filename.
- For a small sample, open `Fixtures/Books` and select the Library product’s `open-book` flow. Follow a qualified call into its module or choose a macOS visit to see the reference image and controls. **⌘[** goes back.
- Edit a story, individual step or check. Use YAML for multiline blocks and advanced edits. **⌘S** opens review. Save checks the staged graph, branch and original file before writing. A separate Activity record keeps each saved file and its prior contents.
- **⌘N** creates an empty session, including offline. **Return** adds a line. **⌘Return** sends the selected session's draft. The provider is bound on the first send. Start a linked session to use another destination.
- Choose **Activity → All Activity**. **⌘F** searches the history. Select a row and press **Space** to inspect the recorded document. The inspector links to related records and the original Git revision.
- Use **Workspace Settings → Import EditChain snapshot** to copy one stationary archive into a checkout. Select its directory of numbered `.eclog` segments with any associated `blobs/`. Allow enough space for the copy and index. Imported sessions are read-only. Import does not open a provider connection.

## Maintaining the project

Edit [project.yml](project.yml) for app targets and the shared scheme.
Regenerate with `xcodegen generate` (tested with XcodeGen 2.47.0) and commit
the project and scheme. Each local package owns its own `Package.swift`.
Keep the [native inputs](BuildSupport/NativeInputs.xcfilelist) and
[resource inputs](BuildSupport/ResourceInputs.xcfilelist) up to date when
changing native sources or license files.

SwiftPM needs the Swift and C interfaces when resolving the packages, before
Xcode executes any build scripts. Those generated sources live in
`Packages/IdleNative/Sources`. Compiled binaries stay outside Git.

After a Rust interface or pinned dependency change, run
`BuildSupport/bindings.sh`, review the generated diff and commit it with the
change. The script uses BoltFFI CLI 0.31.0, installing it into `.build-tools/`
if needed. It runs the pinned app-core generator in `Generated/Core` with
`BuildSupport/Bindings.lock`. Run `BuildSupport/bindings.sh --check` to
compare both generators with the committed files without overwriting them.

When changing Yams, update the exact version in IdleKit, the package and
Xcode workspace resolution files and the [license copy](Licenses/README.md).

## macOS CI

The [workflow](.github/workflows/macos.yml) runs Debug tests and Rust lint
in parallel with the Release build on separate GitHub Macs. Both jobs must
pass for **CI required** to succeed. Xcode still builds and signs the app,
packages the XCFramework and verifies the release contents on every run.

Each configuration can reuse `libidle_native.a` for the same toolchain,
architecture, SDK, pinned dependencies, Rust sources and build settings.
On a Debug miss, CI verifies the published BoltFFI CLI against its pinned
checksum and runs `BuildSupport/bindings.sh --check`. A hit requires the
exact input key and matching file hashes for the archive and the generated
interfaces in Git. A missing or inconsistent entry triggers a rebuild.

Only successful jobs on pushes to `main` save caches. Pull requests restore
them read-only. GitHub also stores Cargo downloads, Clippy dependencies,
sccache objects, SwiftPM repositories and Xcode’s compiler cache. The
compiler caches can reuse individual results across source changes. To
invalidate a cache family, bump its prefix in
[cache-keys.sh](.github/ci/cache-keys.sh).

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
