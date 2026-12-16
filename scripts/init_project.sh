#!/usr/bin/env bash
# init_project.sh <package_name> ["one-line description"]: turn a fresh copy of the template into a named project.
set -euo pipefail
NEW="${1:?usage: bash scripts/init_project.sh <package_name> [\"one-line description\"]   (snake_case, e.g. ledger_mcp)}"
DESC="${2:-}"
[[ "$NEW" =~ ^[a-z][a-z0-9_]*$ ]] || { echo "package name must be snake_case"; exit 1; }
[ -d src/template_pkg ] || { echo "already initialised (no src/template_pkg)"; exit 1; }
DIST="${NEW//_/-}"
REPO_NAME="$(basename "$PWD")"
git mv src/template_pkg "src/$NEW"
sed -i "s/^name = \"template-pkg\"/name = \"$DIST\"/" pyproject.toml
# the template's own description must not leak into the project: replace it (json.dumps escapes quotes safely for TOML)
python3 - "$DESC" <<'PY'
import json, pathlib, re, sys
p = pathlib.Path("pyproject.toml")
p.write_text(re.sub(r"(?m)^description = .*$", lambda m: "description = " + json.dumps(sys.argv[1]), p.read_text(), count=1))
PY
sed -i "s/template_pkg/$NEW/g" tests/test_placeholder.py "src/$NEW/__init__.py"
{
  printf '# %s\n\n' "$REPO_NAME"
  if [ -n "$DESC" ]; then printf '%s\n\n' "$DESC"; fi
  printf 'Work in progress. Problem, measured results and demo land here as the project ships.\n\n'
  printf 'Setup: `uv sync` · Tests: `uv run pytest` · Types: `uv run pyright`\n'
} > README.md
uv lock
uv sync --locked
uv run pre-commit install
uv run pytest && uv run pyright
git add -A
echo "initialised $REPO_NAME (package $NEW). Review with 'git status', then commit."
[ -n "$DESC" ] || echo "note: no description given; add one to pyproject.toml and README.md before the first push"
