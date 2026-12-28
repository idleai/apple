//! One typed local effect per process. No network listener or global working directory.
mod archive;
mod document;
mod journal;
mod sessions;

use app_core::history::{self, QueryAction, QueryResult};
use app_core::module::EffectError;
use bincode::Options;
use editchain_engine::Engine;
use idle_history::binding::RepositoryChainBinding;
use idle_history_native::history::service::Binding;
use std::{
    env,
    error::Error,
    fs::{self, File},
    io::{self, Read, Write},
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

fn main() -> Result<(), Box<dyn Error>> {
    let mut args = env::args_os().skip(1);
    let command = args.next().ok_or("Missing effect")?;
    let root = PathBuf::from(args.next().ok_or("Missing storage")?);
    let repo = PathBuf::from(args.next().ok_or("Missing checkout")?).canonicalize()?;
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
    let mut data = vec![];
    const LIMIT: u64 = 16 * 1024 * 1024;
    io::stdin().take(LIMIT + 1).read_to_end(&mut data)?;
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
            document::read(binding, codec.deserialize(&data)?)?
        } else {
            bincode::serialize(&query(binding, &codec.deserialize(&data)?))?
        }
    } else if command == "session" {
        let ready = args.next().is_some_and(|v| v == "connected");
        bincode::serialize(&sessions::resolve(
            &engine,
            chain,
            &repo,
            codec.deserialize(&data)?,
            ready,
        ))?
    } else if command == "import" {
        archive::install(&root, &serde_json::from_slice::<PathBuf>(&data)?)?;
        Vec::new()
    } else if command == "save" {
        journal::record_save(&engine, &repo, serde_json::from_slice(&data)?)?;
        Vec::new()
    } else if command == "finish" {
        sessions::finish(&engine, serde_json::from_slice(&data)?)?;
        Vec::new()
    } else {
        return Err("Unknown host request".into());
    };
    io::stdout().write_all(&reply)?;
    Ok(())
}
