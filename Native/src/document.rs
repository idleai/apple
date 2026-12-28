//! Read exact host-selected documents. Never resolve a display path against the working tree.
use crate::{Binding, Error, QueryAction, QueryResult, history};
use idle_history::{query::OpenTarget, timeline::Target};
use idle_history_native::history::{self as native, service::Service};
use serde_json::json;

pub fn read(binding: Binding, request: history::Query) -> Result<Vec<u8>, Box<dyn Error>> {
    if request.chain != binding.repository.chain {
        return Err("Wrong workspace".into());
    }
    let QueryAction::OpenAt { address, target } = request.action else {
        return Err("Expected a document address".into());
    };
    let action = match address {
        Target::Record(address) => {
            let record_target = match target {
                OpenTarget::File => native::Target::File,
                OpenTarget::Diff => native::Target::Diff,
                OpenTarget::Original => native::Target::Original,
                OpenTarget::Record => native::Target::Record,
                OpenTarget::OperationJson => native::Target::OperationJson,
            };
            let repository = binding.repository.clone();
            let preview = Service::new(binding)?.preview(&native::Request {
                binding: repository,
                source: address.source,
                record: address.record,
                target: record_target,
            })?;
            let docs: Vec<_> = preview
                .documents
                .into_iter()
                .enumerate()
                .map(|(index, doc)| {
                    let name = if target == OpenTarget::Diff {
                        let side = if index == 0 { "Before" } else { "After" };
                        format!("{side} · {}", doc.name)
                    } else {
                        doc.name
                    };
                    let text = if target == OpenTarget::Record {
                        use std::fmt::Write;
                        let mut display = format!("Encoded record · {} bytes\n\n", doc.bytes.len());
                        for (i, line) in doc.bytes.chunks(16).enumerate() {
                            let _ = write!(display, "{:08x}    ", i * 16);
                            for byte in line {
                                let _ = write!(display, "{byte:02x} ");
                            }
                            display.push('\n');
                        }
                        display
                    } else {
                        String::from_utf8(doc.bytes).unwrap_or_else(|e| {
                            format!("Binary content ({} bytes)", e.as_bytes().len())
                        })
                    };
                    json!({"name":name,"text":text})
                })
                .collect();
            return Ok(serde_json::to_vec(&docs)?);
        }
        Target::Commit { repository, oid } => QueryAction::Commit { repository, oid },
        Target::CommitFile(change) => QueryAction::CommitFile { change },
    };
    let repository = binding.repository.clone();
    let query = idle_history::query::Query {
        chain: request.chain,
        action,
    };
    let docs = match Service::new(binding)?
        .query(&repository, &query)
        .map_err(|e| e.message)?
    {
        QueryResult::Commit {
            content, metadata, ..
        } => json!([{"name":"Commit","text":content},{"name":"Metadata","text":metadata}]),
        QueryResult::CommitFile { before, after, .. } => {
            json!([{"name":"Before","text":before},{"name":"After","text":after}])
        }
        _ => return Err("Unexpected Git document".into()),
    };
    Ok(serde_json::to_vec(&docs)?)
}
