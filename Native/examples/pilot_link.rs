//! Local operator utility for a supervised test sign-in. No role or grant changes.
use idle_coordination::{
    Error, Result,
    clock::{Clock, SystemClock},
    persistence::{FilePersistence, Persistence},
    service::identity::{AccountDirectory, Provider},
};
use idle_protocol::v1::identity::{ContributorId, ExternalIdentity, WorkspaceId};
use std::{env, path::Path};

#[derive(serde::Deserialize)]
#[serde(deny_unknown_fields)]
struct Request {
    workspace: WorkspaceId,
    identity: ExternalIdentity,
    expires: u64,
}

fn main() -> Result<()> {
    run(&env::args().skip(1).collect::<Vec<_>>())
}

fn run(arguments: &[String]) -> Result<()> {
    let [path, action, rest @ ..] = arguments else {
        return Err(Error::Invalid);
    };
    let root = Path::new(path);
    let pending = FilePersistence::open(root.join("enrollment"))?;
    let record = pending.load("pending")?.ok_or(Error::Conflict)?;
    if action == "discard" && rest.is_empty() {
        return pending.compare_exchange("pending", Some(&record), None);
    }
    let [tenant, client, workspace, member] = rest else {
        return Err(Error::Invalid);
    };
    let request: Request = serde_json::from_slice(&record)?;
    let verified = Provider::entra(tenant, client)?.identity(&request.identity.subject)?;
    if action != "approve" || request.workspace.0 != *workspace || request.identity != verified {
        return Err(Error::Forbidden);
    }
    if request.expires <= SystemClock.now_ms()? {
        return Err(Error::Expired);
    }
    let directory = AccountDirectory::open(&root.join("accounts"))?;
    directory.approve(
        &request.workspace,
        &verified,
        &ContributorId(member.clone()),
    )?;
    pending.compare_exchange("pending", Some(&record), None)
}

#[cfg(test)]
mod tests {
    use super::*;
    use idle_coordination::service::identity::ContributorDirectory;

    #[test]
    fn only_an_exact_live_request_can_create_a_link() {
        let root = tempfile::tempdir().unwrap();
        let tenant = "bbbbbbbb-1111-4111-8111-111111111111";
        let client = "cccccccc-2222-4222-8222-222222222222";
        let identity = Provider::entra(tenant, client)
            .unwrap()
            .identity("test-subject")
            .unwrap();
        let store = || FilePersistence::open(root.path().join("enrollment")).unwrap();
        let save = |expires: u64| {
            let value =
                serde_json::json!({"identity":identity,"workspace":"workspace","expires":expires});
            store()
                .compare_exchange("pending", None, Some(&serde_json::to_vec(&value).unwrap()))
                .unwrap();
        };
        let path = root.path().to_str().unwrap();
        let approve = |expected: &str| {
            run(&[
                path.into(),
                "approve".into(),
                tenant.into(),
                client.into(),
                expected.into(),
                "viewer".into(),
            ])
        };
        save(0);
        assert_eq!(approve("workspace"), Err(Error::Expired));
        run(&[path.into(), "discard".into()]).unwrap();
        save(u64::MAX);
        assert_eq!(approve("another"), Err(Error::Forbidden));
        assert!(store().load("pending").unwrap().is_some());
        approve("workspace").unwrap();
        assert!(store().load("pending").unwrap().is_none());
        assert_eq!(approve("workspace"), Err(Error::Conflict));
        let directory = AccountDirectory::open(&root.path().join("accounts")).unwrap();
        assert_eq!(
            directory.resolve(&"workspace".into(), &identity).unwrap().0,
            "viewer"
        );
    }
}
