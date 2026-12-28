//! The immutable input is the commit point. Repair interrupted projections on open.
use app_core::sessions::{SessionMutation, SessionRequest};
use editchain_engine::{
    Admission, BlobResolution, ContentId, Engine, FileEdit, OpId, PathId, Payload,
    activity::{
        ChangeState, Completion, ContentUpdate, File, FileAction, ItemId, Kind, Message,
        MessageKind, Operation, Original, OriginalRef, Session, SessionAction, Stage, Status, Turn,
        TurnAction, UpdateMode,
    },
};
use serde::{Deserialize, Serialize};
use std::{collections::BTreeSet, io};

const FORMAT: &str = "idle.local.v1";

pub fn item(tag: &str, id: &str) -> ItemId {
    ItemId::derive(&format!("{FORMAT}.{tag}"), id.as_bytes())
}

#[derive(Debug, Serialize, Deserialize, Clone, PartialEq, Eq)]
pub enum Outcome {
    Succeeded,
    Cancelled,
    Failed,
}

#[derive(Debug, Serialize, Deserialize, Clone, PartialEq, Eq)]
#[serde(deny_unknown_fields)]
pub struct Finish {
    pub session: String,
    pub request: String,
    pub text: String,
    pub outcome: Outcome,
}

#[derive(Debug, Serialize, Deserialize, Clone, PartialEq, Eq)]
pub enum Entry {
    Request {
        request: SessionRequest,
        mutation: SessionMutation,
    },
    Finish(Finish),
    Save {
        id: String,
        path: String,
        before: Option<ContentId>,
        after: ContentId,
    },
}

#[derive(Debug, Serialize, Deserialize, Clone)]
pub struct Event {
    pub at: u64,
    pub sequence: u64,
    pub entry: Entry,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub based_on: Option<GitBase>,
}

/// Capture the exact checked-out revision at acceptance. Replay must not read a later HEAD.
#[derive(Debug, Serialize, Deserialize, Clone)]
pub struct GitBase {
    repository: editchain_engine::RepositoryId,
    oid: editchain_engine::GitOid,
}

pub fn head(repo: &std::path::Path) -> Option<GitBase> {
    let discovery = editchain_git::RepositoryDiscovery::from_path(repo).ok()?;
    let handle = editchain_git::open_repository(&discovery).ok()?;
    let head = handle.repo.head().ok()?.id()?.to_string();
    Some(GitBase {
        repository: discovery.id,
        oid: editchain_engine::GitOid::from_hex(&head)?,
    })
}

impl Event {
    pub fn key(&self) -> &str {
        match &self.entry {
            Entry::Request { request, .. } => &request.mutation.request_id,
            Entry::Finish(result) => &result.request,
            Entry::Save { id, .. } => id,
        }
    }

    pub fn session(&self) -> &str {
        match &self.entry {
            Entry::Request {
                mutation: SessionMutation::Submit { session_id, .. },
                ..
            } => session_id,
            Entry::Finish(result) => &result.session,
            _ => self.key(),
        }
    }

    fn observation(&self, tag: &str, logical: ItemId, kind: Kind) -> Operation {
        let mut op = Operation::new(
            item(tag, self.key()).0,
            logical,
            item("recorder", "mac"),
            kind,
        );
        if !matches!(self.entry, Entry::Save { .. }) {
            op.session = Some(item("session", self.session()));
        }
        op.time_ms = Some(self.at);
        op.sequence = Some(self.sequence);
        op
    }

    fn original(&self) -> io::Result<Operation> {
        let tag = if matches!(self.entry, Entry::Finish(_)) {
            "result"
        } else {
            "request"
        };
        Ok(self.observation(
            tag,
            item("input", self.key()),
            Kind::Original(Original {
                provider: FORMAT.to_string(),
                format: Some("json".into()),
                native: vec![],
                location: None,
                bytes: Payload::Inline(serde_json::to_vec(self)?),
                hash: None,
            }),
        ))
    }

    fn project(&self, original: OpId) -> io::Result<Vec<Operation>> {
        let session = item("session", self.session());
        let mut records = match &self.entry {
            Entry::Request {
                mutation: SessionMutation::Create(draft),
                ..
            } => {
                let mut op = self.observation(
                    "created",
                    session,
                    Kind::Session(Session {
                        action: SessionAction::Started,
                        label: inline(&draft.title),
                        settings: inline(&draft.host_id),
                        participants: vec![item("author", "owner")],
                        parent: draft.parent.as_deref().map(|s| item("session", s)),
                        initiated_by: Some(original),
                    }),
                );
                op.author = Some(item("author", "owner"));
                vec![op]
            }
            Entry::Request {
                mutation: SessionMutation::Submit { text, .. },
                ..
            } => self.messages(text, None),
            Entry::Save {
                path,
                before,
                after,
                ..
            } => {
                let path_id = item("path", path);
                let mut bytes = [0; 8];
                bytes.copy_from_slice(&path_id.0.as_bytes()[..8]);
                let mut save = self.observation(
                    "saved",
                    path_id,
                    Kind::File(File {
                        action: if before.is_some() {
                            FileAction::Change
                        } else {
                            FileAction::Create
                        },
                        path: PathId(u64::from_le_bytes(bytes)),
                        name: inline(path),
                        revision: Some(item("revision", self.key())),
                        before: *before,
                        after: Some(*after),
                        change: Some(ChangeState::Applied),
                        renamed_to: None,
                        caused_by: None,
                        edit: FileEdit::None,
                        text_edits: vec![],
                        ranges: vec![],
                        text_ranges: vec![],
                        duration_ms: None,
                    }),
                );
                save.author = Some(item("author", "owner"));
                save.parents.push(original);
                vec![save]
            }
            Entry::Finish(result) => self.messages(&result.text, Some(&result.outcome)),
            _ => return Err(io::Error::other("Unsupported journal operation")),
        };
        if let (Some(base), Some(first)) = (&self.based_on, records.first()) {
            use editchain_engine::activity::{Entity, Link};
            records.push(self.observation(
                "base",
                item("base-link", self.key()),
                Kind::Link(Link {
                    from: Entity::Operation(first.id),
                    relation: "BasedOn".into(),
                    to: vec![Entity::Git {
                        repository: base.repository,
                        oid: base.oid,
                    }],
                    content: Payload::Empty,
                }),
            ));
        }
        for op in &mut records {
            op.original = Some(OriginalRef {
                operation: original,
                converter: FORMAT.into(),
            });
        }
        Ok(records)
    }

    fn messages(&self, text: &str, outcome: Option<&Outcome>) -> Vec<Operation> {
        let reply = outcome.is_some();
        let tag = if reply { "reply" } else { "prompt" };
        let prompt = item("prompt", self.key()).0;
        let turn = item("turn", self.key());
        let completion = outcome.map(|result| Completion {
            status: match result {
                Outcome::Succeeded => Status::Success,
                Outcome::Failed => Status::Failure,
                Outcome::Cancelled => Status::Cancelled,
            },
            detail: Payload::Empty,
        });
        let mut message = self.observation(
            tag,
            item(&format!("{tag}-item"), self.key()),
            Kind::Message(Message {
                category: MessageKind::Text,
                stage: Stage::Finished,
                audience: vec![],
                blocks: vec![ContentUpdate {
                    block: item("content", self.key()),
                    position: Some(0),
                    mode: UpdateMode::Replace,
                    previous: None,
                    media_type: inline("text/plain"),
                    content: inline(text),
                }],
                coverage: None,
                outcome: completion.clone(),
            }),
        );
        message.author = Some(item("author", if reply { "provider" } else { "owner" }));
        message.turn = Some(turn);
        message.parents.push(if reply {
            item("started", self.key()).0
        } else {
            item("created", self.session()).0
        });
        let mut event = self.observation(
            if reply { "finished" } else { "started" },
            turn,
            Kind::Turn(Turn {
                action: if reply {
                    TurnAction::Finished
                } else {
                    TurnAction::Started
                },
                triggers: vec![prompt],
                attempt: item("attempt", self.key()),
                outcome: completion,
            }),
        );
        event.turn = Some(turn);
        event.parents.push(message.id);
        vec![message, event]
    }
}

fn inline(s: &str) -> Payload {
    Payload::Inline(s.as_bytes().to_vec())
}

fn write(engine: &Engine, op: Operation) -> io::Result<()> {
    let encoded = op.into_op().map_err(io::Error::other)?;
    match engine.append(&encoded)? {
        Admission::Accepted | Admission::Duplicate => Ok(()),
        Admission::Conflict => Err(io::Error::other("Conflicting local operation")),
    }
}

fn authors() -> [Operation; 2] {
    use editchain_engine::activity::{Author, AuthorRole};
    [
        ("owner", "Local member", AuthorRole::Person),
        ("provider", "Provider", AuthorRole::Agent),
    ]
    .map(|(identity, label, role)| {
        Operation::new(
            item("author-label", identity).0,
            item("author", identity),
            item("recorder", "mac"),
            Kind::Author(Author {
                label: inline(label),
                role,
                native_role: Payload::Empty,
                metadata: Payload::Empty,
            }),
        )
    })
}

pub fn append(engine: &Engine, event: &Event) -> io::Result<()> {
    if event.sequence == 1 {
        for author in authors() {
            write(engine, author)?;
        }
    }
    let original = event.original()?;
    let records = event.project(original.id)?;
    write(engine, original)?;
    for op in records {
        write(engine, op)?;
    }
    Ok(())
}

pub fn load(engine: &Engine) -> io::Result<Vec<Event>> {
    let snapshot = engine.snapshot()?;
    let mut events = vec![];
    let mut keys = BTreeSet::new();
    for record in snapshot.operations() {
        let Some(op) = Operation::view(record) else {
            continue;
        };
        let Kind::Original(original) = op.kind else {
            continue;
        };
        if original.provider != FORMAT || op.recorder != item("recorder", "mac") {
            continue;
        }
        let BlobResolution::Found(data) = engine.resolve_payload(&original.bytes)? else {
            return Err(io::Error::other("Missing local session record"));
        };
        let event: Event = serde_json::from_slice(&data)?;
        if event.original()?.id != record.id || !keys.insert(event.sequence) {
            return Err(io::Error::other("Inconsistent local session record"));
        }
        for projection in event.project(record.id)? {
            if snapshot.get(projection.id).is_none() {
                write(engine, projection)?;
            }
        }
        events.push(event);
    }
    if !events.is_empty() {
        for author in authors() {
            if snapshot.get(author.id).is_none() {
                write(engine, author)?;
            }
        }
    }
    events.sort_by_key(|e| e.sequence);
    Ok(events)
}

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Save {
    id: String,
    path: String,
    base: Option<String>,
    text: String,
}

/// Capture only reviewed YAML. Replays use the stored blobs even after another save.
pub fn record_save(engine: &Engine, repo: &std::path::Path, save: Save) -> io::Result<()> {
    let path = std::path::Path::new(&save.path);
    if save.id.is_empty()
        || !path
            .components()
            .all(|c| matches!(c, std::path::Component::Normal(_)))
        || !matches!(
            path.extension().and_then(|s| s.to_str()),
            Some("yaml" | "yml")
        )
    {
        return Err(io::Error::other("Invalid spec save"));
    }
    let events = load(engine)?;
    let entry = Entry::Save {
        id: save.id.clone(),
        path: save.path,
        before: save
            .base
            .map(|base| engine.store_blob(base.as_bytes()).map(|blob| blob.id))
            .transpose()?,
        after: engine.store_blob(save.text.as_bytes())?.id,
    };
    if let Some(event) = events.iter().find(|e| e.key() == save.id) {
        return if event.entry == entry {
            Ok(())
        } else {
            Err(io::Error::other("Conflicting spec save"))
        };
    }
    append(
        engine,
        &Event {
            at: crate::sessions::now(),
            based_on: head(repo),
            sequence: events.len() as u64 + 1,
            entry,
        },
    )
}
