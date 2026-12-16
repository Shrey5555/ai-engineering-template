#!/usr/bin/env bash
# public_push_audit.sh: run before pushing a repository to a PUBLIC remote.
# Usage: bash scripts/public_push_audit.sh [repo_dir]      (default: current directory)
# Exit 0 = every automatic check passed; then read any WARN lines and go through the manual list it prints.
# It checks the WHOLE history, not just the current files: a pushed commit exposes everything it ever held.
# It also checks itself, so its own patterns are written so that they cannot match their own text.
#
# Personal patterns (former employers, college email, your phone number...) never live in this public
# file. Put them in a private file, one per line as   label = perl-regex   (# starts a comment;
# a label that starts with "warn:" reports a WARN instead of a FAIL):
#   ${AUDIT_PATTERNS:-~/.config/public-push-audit/patterns.txt}
set -uo pipefail
REPO="${1:-.}"
PATTERNS="${AUDIT_PATTERNS:-$HOME/.config/public-push-audit/patterns.txt}"
cd "$REPO" || { echo "no repo at $REPO"; exit 2; }
git rev-parse --git-dir >/dev/null 2>&1 || { echo "$REPO is not a git repo"; exit 2; }

fail=0; nwarn=0
hdr()  { printf '\n\033[1;36m== %s\033[0m\n' "$*"; }
pass() { printf '  \033[32mPASS\033[0m %s\n' "$*"; }
warn() { printf '  \033[33mWARN\033[0m %s\n' "$*"; nwarn=$((nwarn+1)); }
bad()  { printf '  \033[31mFAIL\033[0m %s\n' "$*"; fail=1; }

hdr "1. Identity: author and committer email of every commit"
emails=$(git log --all --format='%ae%n%ce' | sort -u)
echo "$emails" | sed 's/^/    /'
# allowed: your noreply address, bots' noreply addresses, and noreply@github.com (GitHub itself commits merged PRs)
if echo "$emails" | grep -qvE '^noreply@github\.com$|@users\.noreply\.github\.com$'; then
  bad "a commit carries a real email; fix with: git commit --amend --reset-author --no-edit (or rebase for older commits)"
else pass "every commit uses a noreply address"; fi

hdr "2. Secrets: gitleaks over the full history (same pinned version as pre-commit)"
GL=$(command -v gitleaks || find "$HOME/.cache/pre-commit" -type f -name gitleaks -perm -u+x 2>/dev/null | head -1)
if [ -z "$GL" ]; then
  bad "gitleaks not found; run 'uv run pre-commit run gitleaks --all-files' once to install it"
else
  echo "    using $GL"
  if "$GL" git --redact --no-banner . ; then pass "no secrets in any commit"; else bad "gitleaks found secrets (shown redacted above)"; fi
fi

hdr "3. Tracked files: nothing that should never be committed"
badfiles=$(git log --all --format= --name-only | sort -u | grep -E '(^|/)\.env($|\.)|(^|/)notes/|(^|/)secrets/|(^|/)audit_patterns\.txt$|\.(pem|key|p12|pfx|sqlite3?|db)$|id_(rsa|ed25519)' | grep -v '\.env\.example$' || true)
if [ -n "$badfiles" ]; then echo "$badfiles" | sed 's/^/    /'; bad "sensitive file names appear in history"; else pass "no .env, keys, databases, notes/ or private pattern file in any commit"; fi

hdr "4. Personal details and hard-coded values anywhere in history"
check_pat() {  # $1 FAIL or WARN, $2 label, $3 perl regex
  local hits
  hits=$(git grep -I -n -P "$3" $(git rev-list --all) -- . 2>/dev/null | cut -d: -f2- | sort -u | head -5)
  if [ -z "$hits" ]; then pass "no $2"; return; fi
  echo "$hits" | sed 's/^/    /'
  if [ "$1" = WARN ]; then warn "$2: read each line above and decide"; else bad "$2"; fi
}
check_pat FAIL "personal email address (free-mail provider)" '(?i)[a-z0-9._%+-]+@(gmail|googlemail|yahoo|outlook|hotmail|live|icloud|proton(mail)?)\.[a-z.]{2,6}'
check_pat FAIL "API key, token or password written into a file" '(?i)(nvapi-[a-z0-9_-]{20,}|\b[a-z0-9_]*(api_?key|secret|token|passw(or)?d)[\x22\x27]?\s*[:=]\s*[\x22\x27](?![<${%])[^\x22\x27\s]{12,}[\x22\x27])'
check_pat WARN "absolute home-folder path (fine in pasted tool output; in code use relative paths)" '(?i)((?<![\w.])/home/[a-z_][a-z0-9_.-]*/|/User[s]/[^/\s]+/|[a-z]:(\\{1,2}|/)User[s](\\{1,2}|/))'
if [ -f "$PATTERNS" ]; then
  n=0
  while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in ''|'#'*) continue;; *' = '*) ;; *) continue;; esac
    label="${line%% = *}"; pat="${line#* = }"     # split at the first " = "
    sev=FAIL; case "$label" in warn:*) sev=WARN; label="${label#warn:}"; label="${label# }";; esac
    check_pat "$sev" "$label (private list)" "$pat"; n=$((n+1))
  done < "$PATTERNS"
  echo "    $n private pattern(s) checked from $PATTERNS"
else
  warn "no private pattern file at $PATTERNS: your own names (employer, college, phone) were not checked"
fi

hdr "5. Large files (over 1 MB) anywhere in history"
big=$(git rev-list --objects --all | git cat-file --batch-check='%(objecttype) %(objectsize) %(rest)' | awk '$1=="blob" && $2>1048576 {print $2" bytes  "$3}')
if [ -n "$big" ]; then echo "$big" | sed 's/^/    /'; bad "large files in history"; else pass "no file over 1 MB"; fi

hdr "6. Where would this push go?"
git remote -v | sed 's/^/    /'
[ -z "$(git remote)" ] && echo "    (no remote yet: gh repo create will add it)"
git status --short | grep -q . && echo "    note: uncommitted changes exist; they are NOT pushed" || true

hdr "7. Manual checklist (tick each one yourself)"
cat <<'M'
  [ ] GitHub account: two-factor authentication on
  [ ] GitHub > Settings > Emails: "Keep my email addresses private" and "Block command line pushes that expose my email" both ticked
  [ ] No code or data from any current or former employer or client
  [ ] No graded coursework or assignment solutions
  [ ] Code imported from older projects has been through this audit (old code often holds API keys)
  [ ] README and AGENTS.md say nothing you would not say to a recruiter
  [ ] After the first push: Settings > Advanced Security: secret scanning + push protection on, Dependabot alerts on
  [ ] After the first push: open the repo in a private/incognito window and read what a stranger sees
M

hdr "Result"
if [ $fail -eq 0 ]; then
  printf '  \033[32mAll automatic checks passed.\033[0m'
  [ $nwarn -gt 0 ] && printf ' Read the %d WARN line(s) first.' "$nwarn"
  printf ' Finish the manual list, then push.\n'
else printf '  \033[31mDo not push.\033[0m Fix the FAIL lines above and run this again.\n'; fi
exit $fail
