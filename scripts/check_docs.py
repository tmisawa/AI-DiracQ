# Copyright (C) 2026 Takahiro Misawa
# SPDX-License-Identifier: GPL-2.0-only

"""Check local links and keep the two sets of runnable examples in sync."""

import re
from pathlib import Path

root = Path(__file__).resolve().parents[1]
readme = (root / "README.md").read_text(encoding="utf-8")
skill = (root / "SKILL.md").read_text(encoding="utf-8")

for name, text in [("README.md", readme), ("SKILL.md", skill)]:
    for link in re.findall(r"\]\(([^)]+)\)", text):
        path = link.partition("#")[0]
        if path and "://" not in path and not (root / path).is_file():
            raise SystemExit(f"{name} links to a missing file: {path}")

english, heading, japanese = readme.partition("\n## 日本語\n")
if not heading:
    raise SystemExit("Missing Japanese section in README.md")

blocks = re.compile(r"^```(sh|wolfram)\n(.*?)^```$", re.MULTILINE | re.DOTALL)
examples = blocks.findall(english)
if not examples or examples != blocks.findall(japanese):
    raise SystemExit("Check the English and Japanese code blocks in README.md")

print(f"Local links and {len(examples)} pairs of code blocks passed.")
