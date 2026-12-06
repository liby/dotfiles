# /// script
# dependencies = ["markdown-it-py==4.0.0", "mdit-py-plugins==0.5.0"]
# ///
import os
import subprocess
import sys
from pathlib import Path

from markdown_it import MarkdownIt
from mdit_py_plugins.front_matter import front_matter_plugin


def main():
    parser = MarkdownIt().enable("table").use(front_matter_plugin)
    files = subprocess.check_output(["git", "ls-files", "-z", "--", "*.md"])
    failed = False
    for name in os.fsdecode(files).split("\0"):
        path = Path(name)
        if not path.is_file() or path.is_symlink() or any(part.startswith("encrypted_") for part in path.parts):
            continue
        tokens = parser.parse(path.read_text(encoding="utf-8"))
        for i, token in enumerate(tokens):
            if token.type != "paragraph_open":
                continue
            start, end = token.map
            breaks = sum(child.type == "hardbreak" for child in tokens[i + 1].children)
            if end - start > 1 + breaks:
                print(f"{path}:{start + 1}: keep prose on one physical line or use an explicit hard break", file=sys.stderr)
                failed = True
    return int(failed)


if __name__ == "__main__":
    sys.exit(main())
