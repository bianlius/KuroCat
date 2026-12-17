#!/usr/bin/env python3
"""Catch known upstream updater entry points when merging into the custom build."""
from pathlib import Path
import re
import sys

root = Path(__file__).resolve().parents[1]
forbidden = re.compile(
    r"checkForUpdates|startAsyncUpdateCheck|startInAppUpdate|performInAppUpdate|"
    r"updateCheckThreadProc|suppressAutoUpdatePrompt|TIMER_CHANGELOG|"
    r"releases/latest|download-manifest\.json|UpdateVerify\.hpp|检查更新|Check for Updates",
    re.IGNORECASE,
)
errors = []
for folder in ("Sources", "windows/src", "linux/src"):
    for path in (root / folder).rglob("*"):
        if path.suffix not in {".swift", ".cpp", ".hpp", ".h"}:
            continue
        for number, line in enumerate(path.read_text().splitlines(), 1):
            if line.lstrip().startswith("//"):
                continue
            hit = forbidden.search(line)
            if hit:
                errors.append(f"{path.relative_to(root)}:{number}: {hit.group()}")

# Each local changelog has exactly one definition and one menu action.
for file, name in [("Sources/AppDelegate.swift", "showChangelog"),
                   ("windows/src/main.cpp", "showChangelogWindow"),
                   ("linux/src/main.cpp", "showChangelogDialog")]:
    if len(re.findall(rf"\b{name}\s*\(", (root / file).read_text())) != 2:
        errors.append(f"{file}: verify {name} is menu-only")
if errors:
    sys.exit("\n".join(errors))
print("Custom build: no known upstream updater or startup changelog entry points")
