#!/usr/bin/env bash
# Participant self-check for the Zapta Git & GitHub workshop.
# Prints ALL CHECKS PASSED when your branch is ready for a PR.
# It tells you when you are ready; it is not your grade.
#
# Team rule checked here: sync with main by MERGING (git merge origin/main),
# never by rebasing, and push without force.
set -uo pipefail

HOST_EMAIL="host@zaptatech.com"
HOST_NAME="Workshop Host"
TYPES="feat|fix|docs|style|refactor|perf|test|build|ci|chore|revert"

if [ -t 1 ]; then G=$'\033[32m'; R=$'\033[31m'; Y=$'\033[33m'; B=$'\033[1m'; N=$'\033[0m'; else G=; R=; Y=; B=; N=; fi
fails=0
pass() { printf '  %sPASS%s  %s\n' "$G" "$N" "$1"; }
fail() { printf '  %sFAIL%s  %s\n' "$R" "$N" "$1"; [ $# -gt 1 ] && printf '        -> %s\n' "$2"; fails=$((fails + 1)); }
warn() { printf '  %sWARN%s  %s\n' "$Y" "$N" "$1"; [ $# -gt 1 ] && printf '        -> %s\n' "$2"; }
section() { printf '\n%s%s%s\n' "$B" "$1" "$N"; }

root="$(git rev-parse --show-toplevel 2>/dev/null)" || { echo "Run this inside the sandbox repo." >&2; exit 2; }
cd "$root"

git fetch -q origin 2>/dev/null || warn "Could not reach origin; checking against your last fetch"
git fetch -q --tags origin 2>/dev/null || true

branch="$(git symbolic-ref --short -q HEAD || echo '(detached)')"
printf '%sZapta workshop self-check%s  ·  branch %s\n' "$B" "$N" "$branch"

if git rev-parse -q --verify MERGE_HEAD >/dev/null; then
  fail "A merge is still in progress" "resolve the conflict, git add the file, then git commit (or git merge --abort)"
fi
if [ -d "$(git rev-parse --git-path rebase-merge)" ] || [ -d "$(git rev-parse --git-path rebase-apply)" ]; then
  fail "A rebase is in progress: we don't rebase" "run git rebase --abort, then git merge origin/main"
fi

# ---------------------------------------------------------------- tests
section "Tests"
if command -v node >/dev/null 2>&1; then
  if out="$(node -e '
    const m = require(process.argv[1]);
    const cases = [[2,3,5],[-4,10,6],[0,0,0],[1.5,2.5,4]];
    for (const [a,b,want] of cases) { const got = m.add(a,b);
      if (got !== want) { console.log(`add(${a}, ${b}) returned ${got}, expected ${want}`); process.exit(1); } }
    if (m.multiply(3,4) !== 12) { console.log("multiply(3, 4) is broken"); process.exit(1); }
  ' "$root/src/math.js" 2>&1)"; then
    pass "math tests"
  else
    fail "math tests" "${out:-could not load src/math.js}"
  fi
else
  fail "math tests" "node not found (Node 18+). Ask the instructor to check add() in your PR instead."
fi

if git grep -nE '^(<<<<<<<|>>>>>>>)( |$)|^=======$' -- . ':!README.md' >/dev/null 2>&1; then
  fail "no conflict markers" "$(git grep -nE '^(<<<<<<<|>>>>>>>)( |$)|^=======$' -- . ':!README.md' | head -3 | tr '\n' ' ')"
else
  pass "no conflict markers"
fi

# -------------------------------------------------------------- hygiene
section "Hygiene"
tracked="$( (git ls-tree -r --name-only HEAD; git ls-files) 2>/dev/null | sort -u)"
bad_files="$(printf '%s\n' "$tracked" | grep -E '(^|/)(\.env|debug\.log)$' || true)"
if [ -n "$bad_files" ]; then
  fail "no secret or log files committed" "remove from git, keep on disk: git rm --cached $(echo $bad_files)"
else
  pass "no secret or log files committed"
fi
if git grep -n 'console\.log' HEAD -- src >/dev/null 2>&1 || git grep -n --cached 'console\.log' -- src >/dev/null 2>&1; then
  fail "no console.log debug lines in src/" "delete the debug line in src/math.js and commit"
else
  pass "no console.log debug lines in src/"
fi
if git check-ignore -q .env; then
  pass ".env is in .gitignore"
else
  fail ".env is in .gitignore" "echo .env >> .gitignore, then commit it on its own: chore(git): ignore .env"
fi

# ------------------------------------------------------------- identity
section "Identity & signing"
local_email="$(git config --local --get user.email || true)"
local_name="$(git config --local --get user.name || true)"
global_email="$(git config --global --get user.email || true)"
if [ -z "$local_email" ] || [ -z "$local_name" ]; then
  fail "repo identity set" "git config user.name \"Your Name\" && git config user.email you@zaptatech.com (no --global)"
elif [ "$local_email" = "$HOST_EMAIL" ] || [ "$local_name" = "$HOST_NAME" ]; then
  fail "repo identity set" "this repo still uses the host identity; set your own name and email"
else
  pass "repo identity set ($local_name <$local_email>)"
fi
if [ -z "${GIT_CONFIG_GLOBAL:-}" ]; then
  warn "shared-profile simulation is not active in this terminal" "use your kick-off terminal, or run the export line again"
elif [ "$global_email" = "$HOST_EMAIL" ]; then
  pass "host's global identity untouched"
else
  fail "host's global identity untouched" "global email is '$global_email'. Put it back: git config --global user.email $HOST_EMAIL"
fi
if [ "$(git config --get gpg.format || true)" = "ssh" ] && [ "$(git config --get commit.gpgsign || true)" = "true" ] && [ -n "$(git config --get user.signingkey || true)" ]; then
  pass "SSH signing on"
else
  fail "SSH signing on" "git config gpg.format ssh; git config user.signingkey ~/.ssh/id_ed25519_<you>.pub; git config commit.gpgsign true"
fi

# -------------------------------------------------------------- history
section "History"
has_main=0; git rev-parse -q --verify origin/main >/dev/null && has_main=1
has_tag=0;  git rev-parse -q --verify 'v-start^{commit}' >/dev/null && has_tag=1

if [ "$has_tag" = 1 ] && git merge-base --is-ancestor v-start HEAD; then
  pass "branch is based on v-start"
else
  fail "branch is based on v-start" "git switch -c fix/<you>-add v-start"
fi

if [ "$has_main" = 1 ]; then range="origin/main..HEAD"; else range="v-start..HEAD"; fi
commits="$(git log --format='%H%x09%P%x09%ae%x09%ce%x09%an%x09%cn%x09%s' "$range" 2>/dev/null || true)"
own=0; merges=0; host_hits=""; unsigned=""; badmsg=""; longmsg=""
while IFS=$'\t' read -r h parents ae ce an cn subj; do
  [ -z "$h" ] && continue
  short="${h:0:7}"
  nparents=$(echo "$parents" | wc -w | tr -d ' ')
  if [ "$nparents" -gt 1 ]; then merges=$((merges + 1)); else own=$((own + 1)); fi
  case "$ae|$ce|$an|$cn" in *"$HOST_EMAIL"*|*"$HOST_NAME"*) host_hits="$host_hits $short";; esac
  git cat-file commit "$h" | sed '/^$/q' | grep -qE '^gpgsig(-sha256)? ' || unsigned="$unsigned $short"
  if [ "$nparents" -le 1 ]; then
    if ! printf '%s' "$subj" | grep -qE "^($TYPES)(\([a-z0-9][a-z0-9._/-]*\))?!?: [^ ].*[^.]$"; then badmsg="$badmsg $short"
    elif [ "${#subj}" -gt 50 ]; then longmsg="$longmsg $short"; fi
  fi
done <<EOF
$commits
EOF

if [ "$own" -ge 2 ]; then pass "at least 2 commits of your own ($own)"; else fail "at least 2 commits of your own ($own)" "commit the fix, the team file and the .gitignore change separately"; fi
if [ -z "$host_hits" ]; then pass "no commits as $HOST_NAME"; else fail "no commits as $HOST_NAME:$host_hits" "fix locally before pushing: git commit --amend --reset-author --no-edit"; fi
if [ -z "$unsigned" ]; then pass "every commit signed (merge commit included)"; else fail "every commit signed:$unsigned" "turn on commit.gpgsign and re-create those commits"; fi
if [ -z "$badmsg" ]; then pass "commit messages follow type(scope): subject"; else fail "commit messages follow type(scope): subject:$badmsg" "lower-case type, imperative subject, no trailing period. Git's own 'Merge ...' subject is fine"; fi
[ -n "$longmsg" ] && warn "subject longer than 50 characters:$longmsg"

if [ "$has_main" = 0 ]; then
  fail "synced with main" "origin/main not found: git fetch origin"
elif ! git merge-base --is-ancestor origin/main HEAD; then
  fail "synced with main" "main has commits you don't have: git fetch origin && git merge origin/main"
elif [ "$merges" -eq 0 ]; then
  fail "synced with main by a merge commit" "no merge commit found: the branch looks rebased or cut from main. We don't rebase. Start again from v-start and run git merge origin/main"
else
  pass "synced with main by a merge commit"
fi

upstream="$(git rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null)" || upstream=""
if [ -z "$upstream" ]; then
  warn "branch not pushed yet" "git push -u origin $branch   (plain push, never --force)"
elif [ "$(git rev-parse HEAD)" != "$(git rev-parse '@{u}')" ]; then
  if git merge-base --is-ancestor '@{u}' HEAD; then
    warn "local commits not pushed yet" "git push"
  else
    warn "your branch and $upstream have diverged" "don't force-push: git pull --no-rebase, then git push"
  fi
fi

echo
if [ "$fails" -eq 0 ]; then
  printf '%sALL CHECKS PASSED%s\n' "$G$B" "$N"
  exit 0
else
  printf '%s%d CHECK(S) FAILED%s\n' "$R$B" "$fails" "$N"
  exit 1
fi
