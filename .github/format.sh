#!/bin/sh
# Format shell scripts and TypeScript. CI fails when this changes a file.
# Fixed versions, because a newer formatter can restyle untouched files. shfmt skips templates, which it would break.
set -eu
cd "$(dirname "$0")/.."

go run mvdan.cc/sh/v3/cmd/shfmt@v3.15.0 -i 2 -ci -w .
git ls-files -z '*.ts' | xargs -0 bunx @biomejs/biome@2.5.15 format --write --indent-style=space --line-width=120
