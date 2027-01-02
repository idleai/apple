# Workspace account pilot on macOS

The default build works locally without a managed profile or a Microsoft
account. Sign-in is separate from local files, provider setup and workspace
roles. Use a disposable workspace with synthetic data for qualification.

## Managed setup

1. Use a dedicated single-tenant public client registration, restrict assignment
   to approved standard users and review consent. Register the macOS redirect
   `msauth.ai.idle.mac://auth` for the existing target. For another signed bundle
   ID, register `msauth.<bundle-id>://auth` and use its preferences domain.
   Keep desktop client secrets and real registration values out of the project.
2. Build IdleMac with your organization's Apple signing identity and matching
   bundle identifier. Supply signing settings externally. The normal ad hoc
   local build cannot start the pilot. Verify the app with
   `codesign --verify --deep --strict` and inspect the signed app's Info.plist.
3. Through device management, force the **IdleEntraPilot** preference in the
   signed bundle's domain. It is a dictionary containing exactly two strings,
   **TenantID** and **ClientID**, each a UUID. Ordinary preferences and workspace
   files cannot turn on sign-in. Restart Idle after installing or changing the
   profile. Missing or invalid IDs cannot start authentication.
4. Provision the native host's private workspace configuration and approved
   subject link separately under `~/Library/Application Support/Idle/Pilot/`.
   The tenant and client in `workspace.json` must match the managed IDs
   in lowercase. Access requires host approval. A sign-in alone grants no role.

## Session and cache

Choose **Idle → Workspace Account…** or **Workspace Settings → Workspace
Account…** and select **Sign In with Microsoft**. The app requests a fresh
interactive login. It never resumes a member from cached credentials at launch.
To change accounts, sign out first. Local work stays available offline.

[MSAL 2.19.2](https://github.com/AzureAD/microsoft-authentication-library-for-objc/releases/tag/2.19.2)
owns the authorization code exchange with PKCE and system browser session.
The authority is `https://login.microsoftonline.com/<tenant-id>`. The app
passes an empty resource scope list. [MSAL supplies](https://github.com/AzureAD/microsoft-authentication-library-for-objc/blob/2.19.2/MSAL/src/MSALPublicClientApplication.m#L1828-L1833)
`openid`, `profile` and `offline_access`. The pilot requests no Graph directory
or mailbox permissions. On macOS the browser session handles its callback.
Opening a URL directly cannot establish an account.

Only the successful interactive MSAL result supplies ID claims. The adapter
checks tenant, exact v2 issuer, audience, subject and validity times. It sends
only tenant, client, issuer, case-sensitive subject and the Unix deadline in
milliseconds to `pilotVerified`. It never forwards raw tokens or diagnostic
errors. The pilot relies on MSAL's direct exchange with Entra over TLS.
Qualify [native-client token handling](https://learn.microsoft.com/en-us/entra/identity-platform/access-tokens#validate-tokens)
and signing-key rollover separately before rollout.

The local session expires at the earlier of ID token expiry and 15 minutes
after login. This pilot limit needs operational review. The host must check
the deadline and current workspace permissions on every protected operation.
A timer and wake, activation and clock notifications update the UI. Sign out,
expiry or denial calls `pilotEnded` before clearing the cache. Idle has no
silent renewal. Sign in again to request a new decision.

The SDK uses the [app-private Keychain](https://learn.microsoft.com/en-us/entra/msal/objc/howto-v2-keychain-objc#disable-keychain-sharing)
by setting its group to the bundle ID. No cross-app Keychain entitlement is
needed for this configuration. **Sign Out of Idle** removes local MSAL accounts
for this dedicated client. Browser and other application sessions can remain.
If removal fails, access stays closed and **Retry Removal** is available.
After a crash, the next interactive attempt first clears any remaining cache.

## Qualification and rollback

- Run `BuildSupport/test.sh` on a Mac. Hosted tests use synthetic claims and a
  fake adapter. Check the resolved SDK version, signed redirect, private
  Keychain writes and removal, cancellation, restart and account changes in a
  separate signed run.
- Test assigned, unassigned and unlinked accounts. Check that revoked roles,
  ambiguous links and late callbacks cannot restore access. Exercise expiry
  during sleep and offline. Check every window and pending protected operation.
  Verify no identity tokens appear in app history, settings, logs or native calls.
- Measure assignment withdrawal for both fresh login and existing sessions.
  Review audit failures, metadata rollover and recovery with the host owner.
  These checks require separate qualification before production deployment.
- For rollback, sign out and confirm cache removal, remove the managed
  preference and restart Idle. Coordinate disabling the dedicated registration
  with its owner. Preserve workspace history and retained audit records.

## Native host setup for the pilot

The native adapter uses one trusted local writer for the selected pilot
checkout. The signed-in account sheet shows the current workspace name
and role after a fresh checkout selection, snapshot and validation. Refresh
repeats that sequence. The existing local editor keeps its independent
storage and offline behavior. An account refusal never routes a pilot
command through the local owner. This pilot does not turn local files into
managed storage or provide an authorization boundary against the device owner.

Use a dedicated test Mac account. The operator controls that user’s private
Application Support directory and approves each link. Never accept a file
from the checkout as the operator configuration. Ensure no other process is
running the writer. Use this layout under
`~/Library/Application Support/Idle/Pilot` with mode 0700 on the directory
and 0600 on `workspace.json`. Replace the example IDs and absolute paths
with the managed registration and the host’s actual test workspace.
The state, chain and device paths must be the exact children shown below.

```json
{
  "tenant": "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa",
  "client": "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb",
  "request_link": false,
  "workspace": {
    "workspace_root": "/Users/operator/DisposableCheckout",
    "state_directory": "/Users/operator/Library/Application Support/Idle/Pilot/state",
    "device_directory": "/Users/operator/Library/Application Support/Idle/Pilot/device",
    "chain_directory": "/Users/operator/Library/Application Support/Idle/Pilot/chain",
    "workspace": {
      "id": "pilot-workspace",
      "name": "Idle Pilot",
      "chain": "pilot-chain",
      "mode": {
        "kind": "standalone",
        "repository": {"id": "pilot-repository", "name": "Idle Pilot"}
      }
    },
    "contributor": {
      "contributor_id": "pilot-owner",
      "authenticated_as": {"issuer": "local", "subject": "pilot-owner"}
    },
    "resume_sharing": false
  }
}
```

### Supervised linking

1. Set up the disposable workspace and grant a test contributor the
   reviewed role through the existing workspace authority. Keep that
   contributor separate from the bootstrap owner. Directory linking
   cannot create membership.
2. With Idle closed, check that no previous request remains. For one
   supervised login, set `request_link` to true and sign in. An unlinked
   account is denied. Its verified, qualified subject, workspace ID and
   deadline are saved privately in `enrollment/pending.json`. A later
   attempt cannot replace that record. Do not send this file to the issue
   tracker or store it in the checkout.
3. Close Idle, turn off `request_link` and independently verify that the
   request belongs to the intended participant. Discard any stale, unexpected
   or ambiguous request. Approval expires with the login or after 15 minutes,
   whichever comes first. Expiry prevents approval. The file remains private
   until approval or explicit discard.
4. From the Apple checkout, use the operator utility with the reviewed
   IDs. The utility requires an exact tenant, client, workspace and subject
   namespace match. It refuses an existing link to another contributor.
   A successful operation removes the pending file.

```sh
cd Native
root="$HOME/Library/Application Support/Idle/Pilot"
cargo run --locked --example pilot_link -- "$root" approve "$tenant" "$client" "$workspace" "$member"
```

To discard a request instead, run
`cargo run --locked --example pilot_link -- "$root" discard`.
Sign in again after approval. Revocation and role changes still belong to
the workspace authority. Close the app before changing the private directory
through `AccountDirectory::unlink`. The app accepts no membership changes
from the sign-in response.

### Operations and scope

The public host API accepts a renewed verified login for the same subject
before expiry. This pilot intentionally uses interactive renewal. Rechecking
the local session does not query Entra for a changed assignment. Measure
tenant propagation separately. App assignment, directory linking and
workspace role are three independent decisions.

The native adapter uses a bounded post-dispatch journal under `audit`.
If the writer detects a dropped, rejected or failed entry, subsequent pilot
calls fail closed until sign-out and recovery. A sign-out delivery error
produces a fixed local diagnostic. Keep these files private. This is a local
pilot journal with bounded retention. Audit forwarding, transactional
pre-write guarantees and tenant-wide retention require separate deployment
decisions. Pending enrollment and workspace data are excluded from the log.
