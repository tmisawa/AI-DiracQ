# Copyright (C) 2026 Takahiro Misawa
# SPDX-License-Identifier: GPL-2.0-only

"""Check local links and keep the English and Japanese examples in sync."""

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

# The usage pages. test_usage.wl compares their examples with the kernel.
pages = sorted((root / "docs").glob("*.html"))
if len(pages) < 2:
    raise SystemExit("Expected the English and Japanese usage pages in docs/")
shown = re.compile(r'<pre class="(in|out)"[^>]*><code>(.*?)</code></pre>', re.DOTALL)
usage = []
for page in pages:
    text = page.read_text(encoding="utf-8")
    for link in re.findall(r'(?:href|src)="([^"]+)"', text):
        path, _, anchor = link.partition("#")
        if "://" in path:
            continue
        if path and not (page.parent / path).is_file():
            raise SystemExit(f"docs/{page.name} links to a missing file: {path}")
        if not path and f'id="{anchor}"' not in text:
            raise SystemExit(f"docs/{page.name} links to a missing section: #{anchor}")
    usage.append(shown.findall(text))
if not usage[0] or any(found != usage[0] for found in usage[1:]):
    raise SystemExit("Check the inputs and outputs on the usage pages in docs/")

print(f"Local links, {len(examples)} pairs of README code blocks and "
      f"{len(usage[0]) // 2} usage page examples passed.")
