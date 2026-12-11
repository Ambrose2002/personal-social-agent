#!/usr/bin/env python3
"""Check tracked files only; never scan a user's Photos library or credentials."""
from pathlib import Path
import re
import subprocess
import sys

paths = subprocess.check_output(["git", "ls-files", "-z"]).decode().split("\0")
forbidden = {".jpg", ".jpeg", ".png", ".heic", ".mov", ".mp4", ".p12", ".pem", ".sqlite", ".db", ".zip"}
patterns = [
    re.compile(rb"-----BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY-----"),
    re.compile(rb"gh[pousr]_[A-Za-z0-9]{30,}"),
    re.compile(rb"AIza[0-9A-Za-z_-]{35}"),
]
errors = []
for name in filter(None, paths):
    path = Path(name)
    if path.suffix.lower() in forbidden or path.name.startswith(".env") or path.name in {"state.json", "credentials.json", "token.json"}:
        errors.append(f"Private/generated file must not be tracked: {name}")
    data = path.read_bytes()
    if any(pattern.search(data) for pattern in patterns):
        errors.append(f"Potential credential in tracked file: {name}")
if errors:
    print("\n".join(errors)); sys.exit(1)
print(f"Checked {len(list(filter(None, paths)))} tracked files: no media, local state, or recognized credential patterns.")
