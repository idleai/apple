import IdleKit
import SwiftUI

struct WorkspaceAccount: View {
    @ObservedObject var pilot: PilotSession
    @ObservedObject var window: Workspace
    @Environment(\.dismiss) private var dismiss
    @State private var presenter = NSViewController()

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Workspace Account", systemImage: "person.crop.circle").font(.title2)
            Text("Microsoft Entra sign-in is separate from coding agents. Workspace access depends on membership.")
                .foregroundStyle(.secondary)
            switch pilot.phase {
            case .local, .unavailable:
                Text("Sign-in is unavailable. Check the managed profile and signed app with your administrator.")
            case .signedIn(let deadline):
                Text("Signed in until \(deadline.formatted(date: .omitted, time: .standard)).")
                MemberAccess(pilot: pilot, window: window, origin: window.request, deadline: deadline)
                    .id(window.request)
                Button("Sign Out of Idle") { pilot.signOut() }
            case .signingIn, .cancelling:
                HStack {
                    ProgressView().controlSize(.small)
                    if pilot.phase == .signingIn {
                        Text("Complete sign-in in your browser.")
                        Button("Cancel") { pilot.signOut() }
                    } else {
                        Text("Cancelling sign-in…")
                    }
                }
            case .cleanupFailed:
                Text("Access has ended. Idle couldn’t clear the saved account from Keychain.")
                Button("Retry Removal") { pilot.signOut() }
            case .signedOut, .expired, .denied, .failed:
                if pilot.phase == .expired {
                    Text("Your session expired. Sign in again to continue.")
                } else if pilot.phase == .denied {
                    Text("Access denied. Ask a workspace administrator to check your membership.")
                } else if pilot.phase == .failed {
                    Text("Sign-in failed. Check your connection and account assignment, then try again.")
                }
                Button("Sign In with Microsoft") { pilot.signIn(from: presenter) }
            }
            HStack {
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.cancelAction)
            }
        }
        .padding(24).frame(width: 420)
        .background(BrowserPresenter(controller: presenter))
        .onDisappear { if pilot.phase == .signingIn { pilot.signOut() } }
    }
}

// Give MSAL a controller attached to this sheet even if another window becomes key.
private struct BrowserPresenter: NSViewControllerRepresentable {
    let controller: NSViewController

    func makeNSViewController(context: Context) -> NSViewController {
        controller.view = NSView()
        return controller
    }

    func updateNSViewController(_ nsViewController: NSViewController, context: Context) {}
}

private struct MemberAccess: View {
    @ObservedObject var pilot: PilotSession
    @ObservedObject var window: Workspace
    let origin: Workspace.Request
    let deadline: Date
    @State private var access: WorkspaceLogin.Access?
    @State private var loading = true
    @State private var request = UUID()

    var body: some View {
        HStack {
            if loading {
                ProgressView().controlSize(.small)
                Text("Checking workspace membership…")
            } else if let access {
                Text(verbatim: access.workspace).lineLimit(1).truncationMode(.middle)
                Spacer()
                Text(verbatim: access.role).foregroundStyle(.secondary)
            } else {
                Text("Workspace access unavailable. Check your invitation or membership.")
            }
            Button {
                request = UUID()
            } label: {
                Image(systemName: "arrow.clockwise")
            }
            .help("Refresh membership").disabled(loading)
        }
        .task(id: request) { [request] in
            loading = true
            let login = origin.login
            let result = await Task.detached(priority: .userInitiated) {
                try? WorkspaceLogin.access(for: login)
            }.value
            guard !Task.isCancelled, request == self.request, origin == window.request,
                pilot.phase == .signedIn(deadline), Date() < deadline
            else { return }
            access = result
            loading = false
        }
    }
}
