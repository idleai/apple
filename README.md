# Idle for macOS 0.0.1

Idle is a local SwiftUI client for editing product specs, reviewing Git and agent
history, and continuing conversations. Editing and history work offline.
Conversations use a connection you test and explicitly select.

## Build and run

Use macOS 15 or later, Xcode with Swift 6, Git 2.29 or later with SHA-256
repository support, Python 3.9 or later, and [rustup](https://rustup.rs).
Run these commands from the root of this checkout.

```sh
Scripts/test.sh
Scripts/build.sh release
open .build/Idle.app
```

Both scripts run `Scripts/bootstrap.sh`. On the first run it fetches public
revisions of [EditChain](https://github.com/idleai/editchain),
[host-tools](https://github.com/idleai/host-tools),
[app-core](https://github.com/idleai/app-core) and
[spec](https://github.com/idleai/spec) into `.deps/`. You can run bootstrap
on its own to inspect the revisions. It stops if a checkout has local changes
or a different revision. Move that directory aside before retrying.

The first build needs internet access to GitHub, crates.io and the Rust
toolchain servers. The repository selects Rust 1.97.0 and installs BoltFFI
CLI 0.31.0 in `.build-tools/` if needed. The Rust and Swift lockfiles specify
the package versions. No private workspace, API key or provider account is
required. Tests use temporary folders, a real Git repository, the native
helper, local Python processes and a loopback HTTP server.

For development run `Scripts/build.sh debug`. Both modes sign the app and
its two helpers locally. This bundle has no Developer ID signature or
notarization. Quit Idle before replacing the bundle. Use the scripts to
package the helpers, generated bindings and license notices.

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
| `Native` | Local effect adapter. One child process per request, serialized by checkout. No listening server. |
| `.deps/host-tools` | Bound history service, indexed timeline queries, Git documents and exact content previews. |
| `.deps/editchain` | Append-only operations, relationships, content blobs and indexes. Saved records reference the Git revision observed when accepted. |
| `.deps/spec` | The bundled spec command validates a staged copy before a reviewed write. |

The binding script stages the pinned app-core sources in `Generated/Core` and applies the same local Cargo overrides as the native helper. The generated project uses `Scripts/Bindings.lock` to resolve the patched dependency graph. Rerun the script after changing Rust contracts. The app links the generated Rust library statically.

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
