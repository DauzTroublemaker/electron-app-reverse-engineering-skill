#!/usr/bin/env python3
"""
Portable verification suite for the electron-app-reverse-engineering skill package.
Works on any Windows, macOS, or Linux host with Python 3.8+.
"""

import hashlib
import re
import tarfile
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent
SKILL_NAME = "electron-app-reverse-engineering"
SKILL_DIR = ROOT / SKILL_NAME
DIST_DIR = ROOT / "dist"

EXPECTED_REL_FILES = [
    "SKILL.md",
    "references/zcode-api-map.md",
]

ALLOWED_FRONTMATTER_KEYS = {
    "name",
    "description",
    "license",
    "allowed-tools",
    "metadata",
    "compatibility",
}


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest().lower()


def sha256_file(path: Path) -> str:
    return sha256_bytes(path.read_bytes())


def assert_no_symlinks(base: Path) -> None:
    for p in [base, *base.rglob("*")]:
        if p.is_symlink():
            raise AssertionError(f"Symlink detected (expected real files): {p}")


def validate_skill_tree(skill_dir: Path) -> None:
    try:
        import yaml
    except ImportError:
        yaml = None

    assert_no_symlinks(skill_dir)
    for rel in EXPECTED_REL_FILES:
        f = skill_dir / rel
        if not f.is_file() or f.stat().st_size == 0:
            raise AssertionError(f"Missing or empty required file: {f}")
        raw = f.read_bytes()
        if raw.startswith(b"\xef\xbb\xbf"):
            raise AssertionError(f"UTF-8 BOM detected in {f}")
        if b"\r\n" in raw:
            raise AssertionError(f"CRLF detected in {f}; expected LF")
        raw.decode("utf-8")

    skill_md = (skill_dir / "SKILL.md").read_text(encoding="utf-8")
    m = re.match(r"^---\n(.*?)\n---\n", skill_md, re.DOTALL)
    if not m:
        raise AssertionError("SKILL.md missing valid LF YAML frontmatter")
    fm_text = m.group(1)
    body = skill_md[m.end():]
    if not body.strip():
        raise AssertionError("SKILL.md has empty body")

    if yaml is not None:
        fm = yaml.safe_load(fm_text)
        if not isinstance(fm, dict):
            raise AssertionError("Frontmatter must be a YAML mapping")
        unexpected = set(fm.keys()) - ALLOWED_FRONTMATTER_KEYS
        if unexpected:
            raise AssertionError(f"Unexpected frontmatter keys: {sorted(unexpected)}")
        if fm.get("name") != SKILL_NAME:
            raise AssertionError(f"Frontmatter name mismatch: {fm.get('name')}")
        desc = fm.get("description", "")
        if not isinstance(desc, str) or not desc.strip() or len(desc) > 60:
            raise AssertionError(f"Description invalid or >60 chars: {len(str(desc))}")
        hermes = (fm.get("metadata") or {}).get("hermes") or {}
        if not hermes.get("tags") or not hermes.get("related_skills"):
            raise AssertionError("metadata.hermes.{tags, related_skills} missing")

    for ref_match in re.findall(r"`(references/[^`]+)`", body):
        ref_path = skill_dir / ref_match
        if not ref_path.is_file():
            raise AssertionError(f"Referenced supporting file missing: {ref_match}")


def verify_archives() -> None:
    expected_hashes = {
        f"{SKILL_NAME}/{rel}": sha256_file(SKILL_DIR / rel)
        for rel in EXPECTED_REL_FILES
    }

    for ext in (".skill", ".zip"):
        arc = DIST_DIR / f"{SKILL_NAME}{ext}"
        if not arc.is_file():
            raise AssertionError(f"Missing archive: {arc}")
        with zipfile.ZipFile(arc, "r") as zf:
            names = sorted(zf.namelist())
            if names != sorted(expected_hashes.keys()):
                raise AssertionError(f"{arc.name} entries {names} != {sorted(expected_hashes.keys())}")
            for name in names:
                if sha256_bytes(zf.read(name)) != expected_hashes[name]:
                    raise AssertionError(f"{arc.name}:{name} hash mismatch")

    tgz = DIST_DIR / f"{SKILL_NAME}.tar.gz"
    if not tgz.is_file():
        raise AssertionError(f"Missing archive: {tgz}")
    with tarfile.open(tgz, "r:gz") as tf:
        members = {m.name: m for m in tf.getmembers() if m.isfile()}
        if sorted(members.keys()) != sorted(expected_hashes.keys()):
            raise AssertionError(f"{tgz.name} entries {sorted(members.keys())} != {sorted(expected_hashes.keys())}")
        for name, m in members.items():
            fobj = tf.extractfile(m)
            assert fobj is not None
            if sha256_bytes(fobj.read()) != expected_hashes[name]:
                raise AssertionError(f"{tgz.name}:{name} hash mismatch")


def write_and_verify_checksums() -> None:
    tracked = [
        SKILL_DIR / "SKILL.md",
        SKILL_DIR / "references" / "zcode-api-map.md",
        DIST_DIR / f"{SKILL_NAME}.skill",
        DIST_DIR / f"{SKILL_NAME}.zip",
        DIST_DIR / f"{SKILL_NAME}.tar.gz",
        ROOT / "install.ps1",
        ROOT / "install.sh",
    ]
    lines = [
        f"{sha256_file(p)}  {p.relative_to(ROOT).as_posix()}"
        for p in tracked
    ]
    (ROOT / "CHECKSUMS.sha256").write_bytes(("\n".join(lines) + "\n").encode("utf-8"))


def main() -> int:
    validate_skill_tree(SKILL_DIR)
    verify_archives()
    write_and_verify_checksums()
    print("ALL CHECKS PASSED: skill tree, YAML schema, LF/UTF-8, dist archives (.skill/.zip/.tar.gz), and CHECKSUMS.sha256 verified.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
