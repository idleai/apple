//! Mirror spec check's manifest-first entry selection and human-readable summary.
use anyhow::{Context, Result, ensure};
use spec::{Entry, Fields, Spec};
use std::{collections::HashSet, path::PathBuf};

fn summary(label: &str, spec: &Spec) -> String {
    let view = spec.view();
    let version = spec.version().map(|v| format!(" {v}")).unwrap_or_default();
    format!(
        "{}  {}{version}  {} features, {} flows, {} actions",
        label,
        view["product"]["name"].text(),
        view["features"].obj().len(),
        view["flows"].obj().len(),
        spec.actions().obj().len()
    )
}

pub fn check(path: PathBuf) -> Result<String> {
    let mut checked = HashSet::new();
    let mut lines = Vec::new();
    let single = path.is_file();
    for entry in walkdir::WalkDir::new(&path).sort_by_key(|e| {
        (
            e.file_name() != "workspace.yaml",
            e.file_name() != "main.yaml",
            e.file_name().to_owned(),
        )
    }) {
        let entry = entry?;
        if !single && entry.file_name() != "workspace.yaml" && entry.file_name() != "main.yaml" {
            continue;
        }
        let file = entry.path();
        if !file.is_file() || checked.contains(&file.canonicalize()?) {
            continue;
        }
        match Entry::load(file).with_context(|| file.display().to_string())? {
            Entry::Product(product) => lines.push(summary(&file.display().to_string(), &product)),
            Entry::Workspace(workspace) => {
                for (id, member) in workspace.members() {
                    let label = format!("{}#{id}", file.display());
                    lines.push(summary(
                        &label,
                        &workspace.product(id).context(label.clone())?,
                    ));
                    checked.insert(member.to_owned());
                }
            }
        }
    }
    ensure!(!lines.is_empty(), "No products found in {}", path.display());
    Ok(lines.join("\n"))
}
