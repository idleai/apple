//! Install a private snapshot. The derived index is built beside the copy.
use editchain_engine::queries::ChainQueries;
use std::{
    collections::BTreeMap,
    fs, io,
    path::{Path, PathBuf},
    time::SystemTime,
};

type Inventory = BTreeMap<PathBuf, (u64, SystemTime)>;

fn inventory(root: &Path) -> io::Result<Inventory> {
    let mut result = Inventory::new();
    for subdir in ["", "blobs"] {
        let dir = root.join(subdir);
        if !dir.try_exists()? {
            continue;
        }
        if !dir.symlink_metadata()?.is_dir() {
            return Err(io::Error::other("Expected a local archive directory"));
        }
        for entry in fs::read_dir(&dir)? {
            let entry = entry?;
            let Some(name) = entry.file_name().to_str().map(String::from) else {
                continue;
            };
            let keep = if subdir.is_empty() {
                name.strip_suffix(".eclog")
                    .is_some_and(|n| n.len() >= 6 && n.bytes().all(|b| b.is_ascii_digit()))
            } else {
                name.len() == 64 && name.bytes().all(|b| b.is_ascii_hexdigit())
            };
            if keep {
                if !entry.file_type()?.is_file() {
                    return Err(io::Error::other("Expected regular archive files"));
                }
                let meta = entry.metadata()?;
                result.insert(Path::new(subdir).join(name), (meta.len(), meta.modified()?));
            }
        }
        if result.is_empty() {
            return Err(io::Error::other(
                "Choose the EditChain directory containing .eclog files.",
            ));
        }
    }
    Ok(result)
}

pub fn install(root: &Path, source: &Path) -> io::Result<()> {
    let source = source.canonicalize()?;
    let dest = root.join("retained");
    if source == root.join("chain") || dest.try_exists()? {
        return Err(io::Error::other("This history is already attached."));
    }
    let files = inventory(&source)?;
    let stage = root.join(format!(
        "import-{}-{}",
        std::process::id(),
        crate::sessions::now()
    ));
    fs::create_dir(&stage)?;
    let copy = || -> io::Result<()> {
        fs::create_dir(stage.join("blobs"))?;
        for (file, (size, _)) in &files {
            if fs::copy(source.join(file), stage.join(file))? != *size {
                return Err(io::Error::other(
                    "The source changed while copying. Try again with a stationary archive.",
                ));
            }
        }
        if files != inventory(&source)? {
            return Err(io::Error::other(
                "The source changed while copying. Try again with a stationary archive.",
            ));
        }
        // The checkpoint records the canonical chain path. Build it at its
        // permanent location while holding the checkout's host lock.
        fs::rename(&stage, &dest)?;
        if let Err(error) = ChainQueries::open(&dest) {
            fs::rename(&dest, &stage)?;
            return Err(error);
        }
        Ok(())
    };
    let result = copy();
    if result.is_err() {
        let _ = fs::remove_dir_all(&stage);
    }
    result
}
