# Agent instructions
## Commands
- Setup: `uv sync` · Test: `uv run pytest` · Types: `uv run pyright` · Lint/format: `uv run ruff check --fix && uv run ruff format`
- Hooks: `uv run pre-commit run --all-files` · Before any push to a public remote: `bash scripts/public_push_audit.sh`
- Project-specific commands (evals, local stack) are listed in this project's README.
## Non-negotiables
- Never commit secrets or .env files. Never add a dependency without `uv add` (locks hashes); never `pip install`.
- Ask before any action that costs money, deletes data, or sends anything outside this repo.
- Every side effect gets an idempotency key. Every network call gets a timeout.
- No live LLM calls in unit tests. New behaviour needs a test first.
- Security tests only against targets in the project's scope.yaml.
## Definition of done
- Tests, types and lint pass; every number claimed in a README links to an evidence file under evidence/.
