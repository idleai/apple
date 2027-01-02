//! A deliberately separate, trusted native entry point for the signed Mac client.
//! The local effect dispatcher cannot install a login or invoke an owner operation.
use idle_coordination::{
    Error, Result,
    clock::{Clock, SystemClock},
    persistence::{FilePersistence, Persistence},
    service::{
        Command, Service,
        identity::{
            AccountDirectory, Connection, ContributorDirectory, Journal, MemberSession, Provider,
            VerifiedSubject,
        },
        native::Configuration,
    },
};
use idle_protocol::v1::identity::Timestamp;
use std::{fs, io::Read, path::Path, sync::Mutex};
use tokio::runtime::Runtime;

static ACTIVE: Mutex<Option<Pilot>> = Mutex::new(None);

pub(crate) struct Login {
    pub tenant: String,
    pub client: String,
    pub issuer: String,
    pub subject: String,
    pub expires: u64,
}

#[derive(serde::Deserialize)]
#[serde(deny_unknown_fields)]
struct Managed {
    tenant: String,
    client: String,
    workspace: Configuration,
    #[serde(default)]
    request_link: bool,
}

impl Managed {
    fn read(root: &Path) -> Result<Self> {
        let path = root.join("workspace.json");
        for (target, directory) in [(root, true), (path.as_path(), false)] {
            let metadata = fs::symlink_metadata(target)?;
            if metadata.file_type().is_symlink()
                || metadata.is_dir() != directory
                || (!directory && !metadata.is_file())
            {
                return Err(Error::Invalid);
            }
            #[cfg(unix)]
            {
                use std::os::unix::fs::PermissionsExt;
                if metadata.permissions().mode() & 0o077 != 0 {
                    return Err(Error::Forbidden);
                }
            }
        }
        let mut data = Vec::new();
        fs::File::open(path)?.take(65537).read_to_end(&mut data)?;
        if data.len() > 65536 {
            return Err(Error::Invalid);
        }
        let settings: Self = serde_json::from_slice(&data)?;
        let config = &settings.workspace;
        if !root.is_absolute()
            || config
                .workspace_root
                .as_ref()
                .is_none_or(|p| !p.is_absolute())
            || config.resume_sharing
            || config.host_credentials
            || config.runtime.is_some()
            || config.discovery_repository.is_some()
            || config.credential_variable.is_some()
            || config.state_directory != root.join("state")
            || config.device_directory != root.join("device")
            || config.chain_directory != root.join("chain")
        {
            return Err(Error::Invalid);
        }
        Ok(settings)
    }
}

struct Pilot {
    service: Service,
    session: MemberSession,
    accounts: AccountDirectory,
    journal: Journal,
    runtime: Runtime,
}

impl Pilot {
    fn open(root: &Path, login: Login) -> Result<Self> {
        let config = Managed::read(root)?;
        let expected = Provider::entra(&config.tenant, &config.client)?;
        let mut actual = Provider::entra(&login.tenant, &login.client)?;
        actual.issuer = login.issuer;
        if actual != expected {
            return Err(Error::Forbidden);
        }
        let accounts = AccountDirectory::open(&root.join("accounts"))?;
        let identity = actual.identity(&login.subject)?;
        let workspace = &config.workspace.workspace.id;
        let now = SystemClock.now_ms()?;
        if login.expires <= now {
            return Err(Error::Expired);
        }
        if let Err(error) = accounts.resolve(workspace, &identity) {
            if config.request_link && error == Error::Forbidden {
                // Enrollment is opt-in and creates no account or workspace grant.
                // Never replace a pending request while an operator is reviewing it.
                let requests = FilePersistence::open(root.join("enrollment"))?;
                let record = serde_json::to_vec(&serde_json::json!({
                    "workspace": workspace, "identity": identity,
                    "expires": login.expires.min(now.saturating_add(900_000))
                }))?;
                if requests.load("pending")?.is_none() {
                    requests.compare_exchange("pending", None, Some(&record))?;
                }
            }
            return Err(error);
        }
        let journal = Journal::open(&root.join("audit"))?;
        let runtime = tokio::runtime::Builder::new_multi_thread()
            .worker_threads(2)
            .enable_all()
            .build()?;
        let service = runtime.block_on(config.workspace.open())?;
        let verified = VerifiedSubject {
            provider: actual,
            subject: login.subject,
            expires_at: Timestamp(login.expires.min(now.saturating_add(900_000))),
        };
        let session = MemberSession::start(&service, expected, verified)?;
        Ok(Self {
            service,
            session,
            accounts,
            journal,
            runtime,
        })
    }

    fn close(mut self) -> Result<()> {
        self.session.end(&mut self.service);
        self.journal.close()
    }

    fn call(&mut self, command: Command) -> Result<Vec<u8>> {
        if self.journal.failed() != 0
            || self.journal.rejected() != 0
            || self.journal.dropped_full() != 0
        {
            return Err(Error::Storage);
        }
        let caller = Connection::new(&self.session, &self.accounts, &self.journal);
        let response = self
            .runtime
            .block_on(caller.call(&mut self.service, command))?;
        Ok(serde_json::to_vec(&response)?)
    }
}

pub(crate) fn start(root: &Path, login: Login) -> Result<()> {
    let mut active = ACTIVE.lock().map_err(|_| Error::Storage)?;
    if let Some(old) = active.take() {
        old.close()?;
    }
    *active = Some(Pilot::open(root, login)?);
    Ok(())
}

pub(crate) fn end() -> Result<()> {
    let current = ACTIVE.lock().map_err(|_| Error::Storage)?.take();
    if let Some(pilot) = current {
        pilot.close()?;
    }
    Ok(())
}

pub(crate) fn dispatch(request: &[u8]) -> Result<Vec<u8>> {
    if request.len() > 1024 * 1024 {
        return Err(Error::Invalid);
    }
    let command = serde_json::from_slice(request)?;
    let mut active = ACTIVE.lock().map_err(|_| Error::Storage)?;
    active.as_mut().ok_or(Error::Expired)?.call(command)
}

#[cfg(all(test, unix))]
mod tests {
    use super::*;
    use idle_protocol::v1::{identity::ContributorId, membership::Role, roster::RosterCommand};
    use serde_json::{Value, json};
    use std::os::unix::fs::PermissionsExt;

    const TENANT: &str = "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa";
    const CLIENT: &str = "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb";

    fn login() -> Login {
        Login {
            tenant: TENANT.into(),
            client: CLIENT.into(),
            issuer: format!("https://login.microsoftonline.com/{TENANT}/v2.0"),
            subject: "synthetic-subject".into(),
            expires: u64::MAX,
        }
    }

    fn send(value: Value) -> Result<Value> {
        Ok(serde_json::from_slice(&dispatch(&serde_json::to_vec(
            &value,
        )?)?)?)
    }

    #[test]
    fn approved_session_enforces_membership_and_logout_on_two_windows() {
        let tmp = tempfile::tempdir().unwrap();
        let root = tmp.path().join("pilot");
        fs::create_dir(&root).unwrap();
        fs::set_permissions(&root, fs::Permissions::from_mode(0o700)).unwrap();
        let repo = tmp.path().join("checkout");
        assert!(
            std::process::Command::new("git")
                .args(["init", "-q", "-b", "main"])
                .arg(&repo)
                .status()
                .unwrap()
                .success()
        );
        let config = json!({
            "tenant":TENANT,"client":CLIENT,"request_link":true,"workspace":{
            "workspace_root":repo,"state_directory":root.join("state"),
            "device_directory":root.join("device"),"chain_directory":root.join("chain"),
            "workspace":{"id":"workspace","name":"Synthetic","chain":"test-chain",
                "mode":{"kind":"standalone","repository":{"id":"repository","name":"Pilot"}}},
            "contributor":{"contributor_id":"owner","authenticated_as":{"issuer":"local","subject":"owner"}},
            "resume_sharing":false}
        });
        let file = root.join("workspace.json");
        fs::write(&file, config.to_string()).unwrap();
        fs::set_permissions(&file, fs::Permissions::from_mode(0o600)).unwrap();
        assert_eq!(start(&root, login()), Err(Error::Forbidden));
        let request = FilePersistence::open(root.join("enrollment")).unwrap();
        let pending = request.load("pending").unwrap().unwrap();
        assert_eq!(
            serde_json::from_slice::<Value>(&pending).unwrap()["identity"]["subject"],
            login().subject
        );
        let mut other = login();
        other.subject = "different-user".into();
        drop(request);
        assert_eq!(start(&root, other), Err(Error::Forbidden));
        assert_eq!(
            FilePersistence::open(root.join("enrollment"))
                .unwrap()
                .load("pending")
                .unwrap(),
            Some(pending)
        );
        let guest = ContributorId::from("guest");
        let provider = Provider::entra(TENANT, CLIENT).unwrap();
        AccountDirectory::open(&root.join("accounts"))
            .unwrap()
            .approve(
                &"workspace".into(),
                &provider.identity(&login().subject).unwrap(),
                &guest,
            )
            .unwrap();
        let mut invalid = login();
        invalid.issuer.push('/');
        assert_eq!(start(&root, invalid), Err(Error::Forbidden));
        let select =
            |window: &str| json!({"kind":"bind_workspace","data":{"version":1,"window":window}});
        start(&root, login()).unwrap();
        assert_eq!(send(select("before")), Err(Error::Forbidden));
        end().unwrap();
        {
            let config = Managed::read(&root).unwrap();
            let runtime = Runtime::new().unwrap();
            let mut service = runtime.block_on(config.workspace.open()).unwrap();
            service
                .authority
                .roster(
                    &service.principal,
                    RosterCommand::Add {
                        contributor_id: guest,
                        role: Role::Viewer,
                    },
                )
                .unwrap();
        }
        start(&root, login()).unwrap();
        let left = send(select("left")).unwrap();
        let right = send(select("right")).unwrap();
        let snapshot = |binding: &Value| json!({"kind":"bound","data":{"binding":binding,"operation":{"kind":"snapshot"}}});
        let reply = send(snapshot(&left)).unwrap();
        assert_eq!(reply["binding"], left);
        assert_eq!(reply["result"]["workspace"]["value"]["name"], "Synthetic");
        assert_eq!(send(json!({"kind":"join_request"})), Err(Error::Forbidden));
        end().unwrap();
        assert_eq!(send(snapshot(&right)), Err(Error::Expired));
        start(&root, login()).unwrap();
        assert_eq!(send(snapshot(&left)), Err(Error::Conflict));
        assert_eq!(send(snapshot(&right)), Err(Error::Conflict));
        end().unwrap();
    }
}
