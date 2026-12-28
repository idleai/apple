use crate::journal::{self, Entry, Event, Finish, Outcome, item};
use app_core::{
    sessions::*,
    workspace::{MemberInfo, MemberRole, MemberStatus, WorkspaceMode},
};
use editchain_engine::Engine;
use std::{
    io,
    time::{SystemTime, UNIX_EPOCH},
};

pub fn now() -> u64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap_or_default()
        .as_millis() as u64
}

fn fail(code: SessionErrorCode, message: &str) -> SessionError {
    SessionError {
        code,
        message: message.to_string(),
        retry: SessionRetryAdvice::Never,
    }
}

fn actor() -> SessionContributor {
    SessionContributor {
        contributor_id: "owner".into(),
        issuer: "macos-local".into(),
        subject: "owner".into(),
    }
}

fn info(chain: &str, event: &Event, draft: &SessionDraft) -> SessionInfo {
    SessionInfo {
        id: event.session().into(),
        owner: "owner".into(),
        title: draft.title.clone(),
        kind: SessionKind::Runner,
        revision: 1,
        runtime: SessionRuntimeBinding {
            host_id: draft.host_id.clone(),
            runtime_id: item("runtime", event.key()).to_string(),
        },
        parent: draft.parent.clone(),
        history: Some(SessionItemBinding {
            chain: chain.into(),
            item: item("session", event.key()).to_string(),
        }),
    }
}

fn result_for<'a>(events: &'a [Event], event: &Event) -> Option<(&'a Finish, u64)> {
    events.iter().find_map(|e| match &e.entry {
        Entry::Finish(f) if f.request == event.key() && f.session == event.session() => {
            Some((f, e.at))
        }
        _ => None,
    })
}

fn input(
    events: &[Event],
    event: &Event,
    request: &SessionRequest,
    text: &str,
) -> SessionInputUpdate {
    let delivery = SessionDelivery {
        accepted_at_ms: event.at,
        order: event.sequence,
        ordered_at_ms: event.at,
    };
    let (revision, state) = match result_for(events, event) {
        Some((result, at)) => (
            2,
            SessionInputState::Completed {
                delivery,
                completed_at_ms: at,
                outcome: match result.outcome {
                    Outcome::Succeeded => SessionCompletion::Succeeded,
                    Outcome::Cancelled => SessionCompletion::Cancelled,
                    Outcome::Failed => SessionCompletion::Failed(fail(
                        SessionErrorCode::Unavailable,
                        "The provider did not finish the turn.",
                    )),
                },
            },
        ),
        None => (1, SessionInputState::Ordered(delivery)),
    };
    SessionInputUpdate {
        input: SessionInputRef {
            session_id: event.session().into(),
            request: request.key(),
        },
        contributor: actor(),
        runtime_id: item("runtime", event.session()).to_string(),
        revision,
        state,
        text: Some(text.into()),
    }
}

fn snapshot(context: SessionContext, events: &[Event], ready: bool) -> SessionSnapshot {
    let mut sessions = vec![];
    let mut grants = vec![];
    let mut inputs = vec![];
    let mut transcripts = vec![];
    for e in events {
        match &e.entry {
            Entry::Request {
                mutation: SessionMutation::Create(draft),
                ..
            } => {
                let session = info(&context.chain, e, draft);
                grants.push(SessionGrant {
                    id: item("grant", e.key()).to_string(),
                    session_id: session.id.clone(),
                    grantee: "owner".into(),
                    granted_by: "owner".into(),
                    permissions: vec![SessionPermission::Observe, SessionPermission::SubmitInput],
                    expires_at_ms: None,
                    revision: 1,
                    status: SessionGrantStatus::Active,
                });
                sessions.push(session);
            }
            Entry::Request {
                request,
                mutation: SessionMutation::Submit { text, .. },
            } => {
                let update = input(events, e, request, text);
                if let Some((result, _)) = result_for(events, e) {
                    transcripts.push(SessionTranscript {
                        session_id: e.session().into(),
                        turn_id: item("turn", e.key()).to_string(),
                        input: Some(update.input.clone()),
                        status: format!("{:?}", result.outcome),
                        text: result.text.clone(),
                        truncated: false,
                    });
                }
                inputs.push(update);
            }
            _ => {}
        }
    }
    sessions.reverse();
    SessionSnapshot {
        cursor: SessionCursor {
            workspace_id: context.workspace_id.clone(),
            contributor_id: "owner".into(),
            stream_id: context.chain.clone(),
            position: events.len() as u64,
        },
        context,
        contributor: actor(),
        capabilities: SessionCapabilities {
            create: SessionCapability::Available,
            input: if ready {
                SessionCapability::Available
            } else {
                SessionCapability::Unavailable
            },
            share: SessionCapability::Unavailable,
        },
        members: vec![MemberInfo {
            contributor_id: "owner".into(),
            display_name: "You".into(),
            revision: 1,
            role: MemberRole::Owner,
            status: MemberStatus::Active,
        }],
        sessions,
        grants,
        inputs,
        transcripts,
        now_ms: now(),
    }
}

fn lookup(events: &[Event], chain: &str, key: &SessionRequestKey) -> SessionResult {
    for event in events {
        if let Entry::Request { request, mutation } = &event.entry
            && request.key() == *key
        {
            return match mutation {
                SessionMutation::Create(draft) => SessionResult::Created {
                    request: key.clone(),
                    session: info(chain, event, draft),
                },
                SessionMutation::Submit { text, .. } => {
                    SessionResult::Input(input(events, event, request, text))
                }
                _ => SessionResult::Unknown,
            };
        }
    }
    SessionResult::Unknown
}

pub fn resolve(
    engine: &Engine,
    chain: &str,
    repo: &std::path::Path,
    op: SessionOperation,
    ready: bool,
) -> SessionOutput {
    let context = op.context;
    if context.workspace_id != chain
        || context.chain != chain
        || context.contributor_id != "owner"
        || context.provider != "local"
        || context.mode != WorkspaceMode::Standalone
    {
        return Err(fail(
            SessionErrorCode::Forbidden,
            "Mismatched workspace or author",
        ));
    }
    let storage = |_: io::Error| {
        fail(
            SessionErrorCode::Unavailable,
            "Could not read or write this workspace’s history.",
        )
    };
    let mut events = journal::load(engine).map_err(storage)?;
    let (request, mutation) = match op.action {
        SessionAction::Snapshot => {
            return Ok(SessionResult::Snapshot(Box::new(snapshot(
                context, &events, ready,
            ))));
        }
        SessionAction::RequestStatus(key) => return Ok(lookup(&events, chain, &key)),
        SessionAction::InputStatus(reference) => {
            let result = lookup(&events, chain, &reference.request);
            return if matches!(&result,SessionResult::Input(i) if i.input==reference) {
                Ok(result)
            } else {
                Err(fail(SessionErrorCode::NotFound, "Unknown input"))
            };
        }
        SessionAction::Mutate { request, mutation } => (request, mutation),
        SessionAction::Watch { .. } => return Ok(SessionResult::SnapshotRequired),
    };
    if request.workspace_id != chain
        || request.contributor != actor()
        || request.mutation.request_id.trim().is_empty()
    {
        return Err(fail(
            SessionErrorCode::Forbidden,
            "Invalid request identity",
        ));
    }
    let key = request.key();
    let entry = Entry::Request {
        request: request.clone(),
        mutation: mutation.clone(),
    };
    if let Some(prior) = events.iter().find(|e| e.key() == key.request_id) {
        if prior.entry != entry {
            return Err(fail(
                SessionErrorCode::IdempotencyConflict,
                "This request was already used",
            ));
        }
        return Ok(lookup(&events, chain, &key));
    }
    let at = now();
    if at >= request.mutation.expires_at_ms {
        return Err(fail(
            SessionErrorCode::RequestExpired,
            "Request has expired",
        ));
    }
    let exists = |id: &str| {
        events.iter().any(|e| {
            e.key() == id
                && matches!(
                    e.entry,
                    Entry::Request {
                        mutation: SessionMutation::Create(_),
                        ..
                    }
                )
        })
    };
    match mutation {
        SessionMutation::Create(draft)
            if !draft.title.trim().is_empty()
                && draft.host_id == "mac"
                && draft.parent.as_deref().is_none_or(exists) => {}
        SessionMutation::Submit { session_id, text }
            if ready && exists(&session_id) && !text.trim().is_empty() =>
        {
            if events.iter().any(|e| {
                e.session() == session_id
                    && matches!(
                        e.entry,
                        Entry::Request {
                            mutation: SessionMutation::Submit { .. },
                            ..
                        }
                    )
                    && result_for(&events, e).is_none()
            }) {
                return Err(fail(
                    SessionErrorCode::Conflict,
                    "Resolve the previous input before sending another one.",
                ));
            }
        }
        _ => {
            return Err(fail(
                SessionErrorCode::Forbidden,
                "Check the session, provider and local access.",
            ));
        }
    }
    let event = Event {
        based_on: journal::head(repo),
        entry,
        at,
        sequence: events.len() as u64 + 1,
    };
    journal::append(engine, &event).map_err(storage)?;
    events.push(event);
    Ok(lookup(&events, chain, &key))
}

pub fn finish(engine: &Engine, result: Finish) -> io::Result<()> {
    let events = journal::load(engine)?;
    let event = events
        .iter()
        .find(|e| {
            e.key() == result.request
                && e.session() == result.session
                && matches!(
                    e.entry,
                    Entry::Request {
                        mutation: SessionMutation::Submit { .. },
                        ..
                    }
                )
        })
        .ok_or_else(|| io::Error::other("Unknown session input"))?;
    if let Some((previous, _)) = result_for(&events, event) {
        return if result == *previous {
            Ok(())
        } else {
            Err(io::Error::other("This turn has already finished"))
        };
    }
    journal::append(
        engine,
        &Event {
            at: now().max(event.at),
            sequence: events.len() as u64 + 1,
            based_on: None,
            entry: Entry::Finish(result),
        },
    )
}
