#!/usr/bin/env bash
# Render the Copier template with one answer set and check the result.
#
# Usage: scripts/ci-render-check.sh [default|rust-only]
#
# Runs locally and in CI (.github/workflows/ci.yml). Requires copier 9.x and
# python3 with PyYAML.
set -euo pipefail

answer_set="${1:-default}"

case "$answer_set" in
  default)
    answers=()
    ;;
  rust-only)
    answers=(
      --data enable_python=false
      --data enable_rust=true
      --data enable_go=false
      --data enable_javascript=false
      --data rust_min=1.100.1
    )
    ;;
  *)
    echo "usage: $0 [default|rust-only]" >&2
    exit 2
    ;;
esac

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
workdir="$(mktemp -d)"
trap 'rm -rf "$workdir"' EXIT
out="$workdir/render"

echo "rendering: $answer_set"
copier copy --defaults --trust --vcs-ref HEAD "$repo_root" "$out" \
  --data stdlib_ref=main "${answers[@]}"

for file in devenv.nix devenv.yaml .gitignore .copier-answers.yml; do
  if [ ! -f "$out/$file" ]; then
    echo "missing rendered file: $file" >&2
    exit 1
  fi
done

# The rendered workflow legitimately contains ${{ ... }}, which is GitHub
# Actions syntax rather than an unrendered Jinja expression.
jinja_exceptions=".github/workflows/ci.yml"
while IFS= read -r -d '' file; do
  rel="${file#"$out/"}"
  if [ "$rel" = "$jinja_exceptions" ]; then
    continue
  fi
  if grep -IqE '\{\{|\{%' "$file"; then
    echo "unrendered Jinja marker in: $rel" >&2
    exit 1
  fi
done < <(find "$out" -type f -print0)

# Every rendered YAML document must parse.
python3 - "$out" <<'PY'
import pathlib
import sys

import yaml

root = pathlib.Path(sys.argv[1])
for path in sorted(root.rglob("*.yml")) + sorted(root.rglob("*.yaml")):
    yaml.safe_load(path.read_text())
PY

# Tool state directories must be ignored in the rendered project.
git -C "$out" init -q --object-format=sha256
if [ "$(git -C "$out" rev-parse --show-object-format)" != "sha256" ]; then
  echo "rendered project does not use SHA-256" >&2
  exit 1
fi
if ! git -C "$out" check-ignore -q .serena/project.yml; then
  echo "not ignored: .serena/project.yml" >&2
  exit 1
fi
if ! git -C "$out" check-ignore -q .devenv/x; then
  echo "not ignored: .devenv/x" >&2
  exit 1
fi

# Cargo output is ignored only when Rust is enabled (the answer sets above are
# the two branches of the template's enable_rust conditional).
if [ "$answer_set" = "rust-only" ]; then
  if ! git -C "$out" check-ignore -q target/x; then
    echo "not ignored: target/x (Rust enabled)" >&2
    exit 1
  fi
elif git -C "$out" check-ignore -q target/x; then
  echo "ignored: target/x (Rust disabled)" >&2
  exit 1
fi

# No rendered Nix file may keep an all-ellipsis function header: statix
# rewrites it to `_:` and nixfmt then joins the brace, so the first treefmt run
# is not idempotent.
while IFS= read -r -d '' file; do
  if grep -Eq '\{[[:space:]]*\.\.\.[[:space:]]*}:' "$file"; then
    echo "all-ellipsis header in: ${file#"$out/"}" >&2
    exit 1
  fi
done < <(find "$out" -name '*.nix' -print0)

echo "ok: $answer_set"
