"""Collect redistribution notices for the combined static library and Swift dependencies."""

import json
from collections import defaultdict
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
EXTRA = ROOT / "Licenses"
# Several published crates omit the license at the root of their source repository.
COPIES = {
    "boltffi/boltffi": "boltffi",
    "facet-rs/facet": "facet",
    "sourcefrog/cargo-mutants": "mutants",
    "rust-lang/rust": "rustc_lexer",
    "Stranger6667/jsonschema": "jsonschema",
    "Nugine/simd": "simd",
    "madsmtm/objc2": "objc2",
}


def crates(directory, package, host):
    def cargo(*args):
        return subprocess.check_output(
            ["cargo", "+1.97.0", *args, "--locked"], cwd=ROOT / directory, text=True
        )

    # Metadata includes optional and development packages. Keep the normal
    # dependency tree for each product, including its procedural macros.
    tree = cargo("tree", "-p", package, "--target", host, "--edges", "normal", "--prefix", "none")
    selected = {tuple(line.split()[:2]) for line in tree.splitlines()}
    metadata = json.loads(cargo("metadata", "--format-version=1", "--filter-platform", host))
    for item in metadata["packages"]:
        key = (item["name"], "v" + item["version"])
        if key in selected:
            selected.remove(key)
            if item["name"] != "idle-native":
                yield item
    if selected:
        raise ValueError(f"Missing package metadata for {sorted(selected)}")


def texts(item):
    repo = (item["repository"] or "").removeprefix("https://github.com/").rstrip("/")
    if repo in COPIES:
        return [EXTRA / (COPIES[repo] + ".txt")]
    if repo in {"idleai/app-core", "idleai/host-tools", "idleai/editchain", "idleai/spec"}:
        return [ROOT / ".deps" / repo.split("/")[1] / "LICENSE"]
    directory = Path(item["manifest_path"]).parent
    if item["name"] in {"russh", "russh-keys", "russh-cryptovec", "yasna"} and "Apache-2.0" in item["license"]:
        return [EXTRA / "Apache-2.0.txt"]
    if item["name"] == "tunnels" and "microsoft/dev-tunnels" in (item["source"] or ""):
        return [directory.parent / "LICENSE"]
    paths = []
    for entry in directory.iterdir():
        if entry.name.lower().startswith(("license", "copying", "copyright", "notice", "unlicense")):
            paths.extend(entry.rglob("*") if entry.is_dir() else [entry])
    if item["license_file"]:
        paths.append(directory / item["license_file"])
    files = [path for path in paths if path.is_file()]
    if not files:
        raise ValueError(f"No license files for {item['name']} {item['version']}")
    return files


def main(output):
    host = next(line.split()[1] for line in subprocess.check_output(
        ["rustc", "+1.97.0", "-vV"], text=True
    ).splitlines() if line.startswith("host:"))
    labels = defaultdict(set)
    sources = set()

    def add(name, file):
        body = file.read_text(encoding="utf-8").strip()
        if not body:
            raise ValueError(f"Empty license for {name}")
        labels[body].add(name)

    for item in crates("Native", "idle-native", host):
        label = f"{item['name']} {item['version']} ({item['license'] or 'see license'})"
        if "MPL-2.0" in (item["license"] or ""):
            sources.add(f"https://crates.io/api/v1/crates/{item['name']}/{item['version']}/download")
        for path in texts(item):
            add(label, path)

    lock = ROOT / "Idle.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved"
    versions = {pin["identity"]: pin["state"]["version"] for pin in json.loads(lock.read_text())["pins"]}
    add("MSAL " + versions["microsoft-authentication-library-for-objc"], EXTRA / "MSAL.txt")
    add("Yams " + versions["yams"], EXTRA / "Yams.txt")
    add("libyaml (bundled by Yams)", EXTRA / "libyaml.txt")
    add("BoltFFI Swift bindings", EXTRA / "boltffi.txt")
    add("facet_generate Swift runtime", EXTRA / "facet_generate.txt")
    add("OpenSSL 3, The OpenSSL Project Authors", EXTRA / "Apache-2.0.txt")
    add("Swift Serde runtime, Copyright (c) Facebook, Inc. and its affiliates.",
        EXTRA / "serde-runtime.txt")

    sections = ["Idle for macOS — third-party notices",
                "Rust crate sources are available by name and version at https://crates.io.\n"
                "Idle sources are available at https://github.com/idleai."]
    if sources:
        sections.append("Unmodified MPL-2.0 source code\n" + "\n".join(sorted(sources)))
    for body, names in sorted(labels.items(), key=lambda pair: (sorted(pair[1]), pair[0])):
        sections.append("\n".join(sorted(names)) + "\n\n" + body)
    output.write_text(("\n\n" + "-" * 72 + "\n\n").join(sections) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main(Path(sys.argv[1]))
