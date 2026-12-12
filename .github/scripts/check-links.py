#!/usr/bin/env python3
"""Fail if a relative Markdown link points at a file or heading that does not exist."""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
LINK = re.compile(r"\[[^\]]*\]\(([^)\s]+)\)")
problems = []


def slug(heading: str) -> str:
    heading = re.sub(r"[`*_]", "", heading.strip().lower())
    heading = re.sub(r"[^\w\s-]", "", heading)
    return re.sub(r"\s", "-", heading)


def anchors(path: Path) -> set:
    found = set()
    in_code = False
    for line in path.read_text(encoding="utf-8").splitlines():
        if line.startswith("```"):
            in_code = not in_code
        elif not in_code and line.startswith("#"):
            found.add(slug(line.lstrip("#")))
    return found


for md in sorted(ROOT.rglob("*.md")):
    if ".git" in md.parts:
        continue
    in_code = False
    for n, line in enumerate(md.read_text(encoding="utf-8").splitlines(), 1):
        if line.startswith("```"):
            in_code = not in_code
            continue
        if in_code:
            continue
        for target in LINK.findall(line):
            if re.match(r"^(https?:|mailto:)", target):
                continue
            path_part, _, frag = target.partition("#")
            dest = (md.parent / path_part).resolve() if path_part else md
            if not dest.exists():
                problems.append(f"{md.relative_to(ROOT)}:{n}: missing file {target}")
            elif frag and dest.suffix == ".md" and frag not in anchors(dest):
                problems.append(f"{md.relative_to(ROOT)}:{n}: missing heading #{frag} in {dest.name}")

if problems:
    print("\n".join(problems))
    sys.exit(1)
print("all relative Markdown links resolve")
