//! Shared Apple bindings for app-core, local effects and spec validation.
// Reuse the exact shell interface from the pinned app-core checkout.
#[path = "../../.deps/app-core/crates/app-core-bindings/src/ffi.rs"]
mod ffi;
pub use ffi::{AppCore, BindingError};
mod archive;
mod document;
mod journal;
mod pilot;
mod sessions;
mod validation;

use app_core::history::{self, QueryAction, QueryResult};
use app_core::module::EffectError;
use bincode::Options;
use editchain_engine::Engine;
use idle_history::binding::RepositoryChainBinding;
use idle_history_native::history::service::Binding;
use std::{
    error::Error,
    fs::{self, File},
    path::PathBuf,
};

fn query(binding: Binding, request: &history::Query) -> history::QueryOutput {
    let repository = binding.repository.clone();
    let service =
        idle_history_native::history::service::Service::new(binding).map_err(|error| {
            EffectError {
                message: error.to_string(),
            }
        })?;
    service
        .query(&repository, &request.into())
        .map_err(Into::into)
}

fn failure(details: String) -> BindingError {
    BindingError::Shell { details }
}

// Swift cooperative threads have a small stack. Recursive EditChain decoding
// and spec validation can exhaust it in Debug. Keep the borrowed request alive
// until the worker has finished, including when the Rust operation panics.
fn on_worker<T: Send>(
    operation: impl FnOnce() -> Result<T, BindingError> + Send,
) -> Result<T, BindingError> {
    std::thread::scope(|scope| {
        std::thread::Builder::new()
            .name("Idle native".into())
            .stack_size(8 * 1024 * 1024)
            .spawn_scoped(scope, operation)
            .map_err(|error| failure(error.to_string()))?
            .join()
            .map_err(|_| failure("Native operation stopped unexpectedly.".into()))?
    })
}

/// Perform one serialized effect against the selected checkout.
#[boltffi::export]
pub fn execute_host(
    command: String,
    storage: String,
    checkout: String,
    connected: bool,
    input: &[u8],
) -> Result<Vec<u8>, BindingError> {
    on_worker(|| {
        execute(
            &command,
            PathBuf::from(storage),
            PathBuf::from(checkout),
            connected,
            input,
        )
        .map_err(|error| failure(error.to_string()))
    })
}

/// Validate a staged product or workspace using the pinned spec library.
#[boltffi::export]
pub fn validate_spec(path: String) -> Result<String, BindingError> {
    on_worker(|| {
        validation::check(PathBuf::from(path)).map_err(|error| failure(format!("{error:#}")))
    })
}

fn execute(
    command: &str,
    root: PathBuf,
    repo: PathBuf,
    ready: bool,
    data: &[u8],
) -> Result<Vec<u8>, Box<dyn Error>> {
    let repo = repo.canonicalize()?;
    let chain = root
        .file_name()
        .and_then(|s| s.to_str())
        .ok_or("Missing identity")?;
    if !root.is_absolute()
        || !repo.is_dir()
        || chain.len() != 64
        || !chain.bytes().all(|b| b.is_ascii_hexdigit())
    {
        return Err("Invalid local binding".into());
    }
    const LIMIT: u64 = 16 * 1024 * 1024;
    if data.len() as u64 > LIMIT {
        return Err("Effect exceeds 16 MiB".into());
    }
    let codec = bincode::DefaultOptions::new()
        .with_fixint_encoding()
        .with_limit(LIMIT)
        .reject_trailing_bytes();
    fs::create_dir_all(&root)?;
    let lock = File::options()
        .read(true)
        .write(true)
        .create(true)
        .truncate(false)
        .open(root.join("adapter.lock"))?;
    lock.lock()?;
    let engine = Engine::open(root.join("chain"))?;
    let reply = if command == "history" || command == "document" {
        let binding = Binding {
            repository: RepositoryChainBinding {
                workspace_id: chain.into(),
                repository_id: chain.into(),
                chain: chain.into(),
            },
            chain_directory: engine.chain_dir().into(),
            retained_directory: root
                .join("retained")
                .symlink_metadata()
                .ok()
                .filter(|metadata| metadata.is_dir())
                .map(|_| root.join("retained")),
            repository_directory: (repo.join(".git").exists()
                || (repo.join("HEAD").is_file() && repo.join("objects").is_dir()))
            .then_some(repo),
        };
        if command == "document" {
            document::read(binding, codec.deserialize(data)?)?
        } else {
            bincode::serialize(&query(binding, &codec.deserialize(data)?))?
        }
    } else if command == "session" {
        bincode::serialize(&sessions::resolve(
            &engine,
            chain,
            &repo,
            codec.deserialize(data)?,
            ready,
        ))?
    } else if command == "import" {
        archive::install(&root, &serde_json::from_slice::<PathBuf>(data)?)?;
        Vec::new()
    } else if command == "save" {
        journal::record_save(&engine, &repo, serde_json::from_slice(data)?)?;
        Vec::new()
    } else if command == "finish" {
        sessions::finish(&engine, serde_json::from_slice(data)?)?;
        Vec::new()
    } else {
        return Err("Unknown host request".into());
    };
    Ok(reply)
}

/// Receive only claims verified by the trusted platform sign-in adapter.
#[boltffi::export]
pub fn begin_pilot(
    root: String,
    tenant: String,
    client: String,
    issuer: String,
    subject: String,
    expires: u64,
) -> Result<bool, BindingError> {
    on_worker(|| {
        pilot::start(
            std::path::Path::new(&root),
            pilot::Login {
                tenant,
                client,
                issuer,
                subject,
                expires,
            },
        )
        .map_err(|_| failure("The workspace login was refused.".into()))?;
        Ok(true)
    })
}

/// Retire all account windows before clearing the platform cache.
#[boltffi::export]
pub fn end_pilot() -> Result<bool, BindingError> {
    on_worker(|| {
        pilot::end().map_err(|_| failure("Check the local workspace audit journal.".into()))?;
        Ok(true)
    })
}

/// Dispatch only the authenticated member subset of the host contract.
#[boltffi::export]
pub fn pilot_member(input: &[u8]) -> Result<Vec<u8>, BindingError> {
    on_worker(|| pilot::dispatch(input).map_err(|error| failure(error.to_string())))
}
