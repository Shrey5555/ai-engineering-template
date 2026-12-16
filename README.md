# ai-engineering-template

The engineering baseline every one of my AI projects starts from: uv (hash-locked dependencies), ruff, pyright, pytest, pre-commit with gitleaks secret scanning, agent instructions for coding agents (`AGENTS.md`), and a pre-push audit for public repos.

Start a project from it:
```bash
gh repo create <name> --public --template Shrey5555/ai-engineering-template --clone
cd <name> && bash scripts/init_project.sh <package_name> "One-line description"
```

Before a repository goes public, `bash scripts/public_push_audit.sh` checks its whole history. Personal patterns (names you never want public) live in a private file outside the repository; see the script's header.
