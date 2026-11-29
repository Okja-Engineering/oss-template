#!/usr/bin/env bash
# bin/publish (AC16 and AC17 in part, plan.md § C): with a stub gh,
# tests/fixtures/gh/gh, and a local bare repository standing for the created
# one, a fixture run goes from ask through --apply: the remote's main is the
# recorded SHA, the stub's log shows each step in order, and the first issue
# carries the fingerprint. Then C's refusals, each with nothing done: a
# changed line, an approver not in § Deciders, a render not at HEAD, a HEAD
# not on origin/main, no verify pass, an existing publish.md, and a missing
# gh, by --plan and by --apply.
# shellcheck disable=SC2016,SC2088 # defaults hold a literal {{OWNER}} and ~
set -u
set -o pipefail
export LC_ALL=C
TEST_DIR=$(CDPATH='' cd -- "$(dirname "$0")" && pwd)
# shellcheck source-path=SCRIPTDIR source=../foundation/tests/lib/assert.sh
. "$TEST_DIR/../foundation/tests/lib/assert.sh"
# shellcheck source-path=SCRIPTDIR source=fixtures/workspace.sh
. "$TEST_DIR/fixtures/workspace.sh"

SCRATCH=$(mktemp -d)
SCRATCH=$(CDPATH='' cd -P -- "$SCRATCH" && pwd -P)
trap 'chmod -R u+rwx "$SCRATCH" 2>/dev/null; rm -rf "$SCRATCH"' EXIT
T='	'
ROOT="$SCRATCH/targets"
WSURL=https://github.com/Okja-Engineering/repo-scaffolder
WITH_GH="$TEST_DIR/fixtures/gh:$PATH"
# A PATH holding every command the caller's does but gh.
NO_GH="$SCRATCH/no-gh"
mkdir "$NO_GH"
IFS=: read -r -a dirs <<<"$PATH"
for d in "${dirs[@]}"; do
  [ -d "$d" ] && ln -s "$d"/* "$NO_GH/" 2>/dev/null
done
rm -f "$NO_GH/gh"

row() { # the cells, joined by tabs
  local IFS="$T"
  printf '%s\n' "$*"
}
put() { # FILE LINE...: under the workspace R
  mkdir -p "$(dirname "$R/$1")" && {
    local f=$1
    shift
    printf '%s\n' "$@" >"$R/$f"
  }
}

# The fixture workspace, built once, on origin/main: bin/ask to bin/publish,
# a schema holding what publish reads, a foundation whose produced check and
# suites pass, and GOVERNANCE.md listing one decider. Then a public run of
# widget, confirmed, rendered and verified.
R="$SCRATCH/base"
ws_fixture "$R"
cp -p "$WS_ROOT/bin/ask" "$WS_ROOT/bin/render" "$WS_ROOT/bin/verify" "$WS_ROOT/bin/publish" "$R/bin/"
{
  row field scope type render selects pattern default question
  row NAME run name yes - - - 'What is the repository called?'
  row OWNER setup owner no - - Okja-Engineering 'Which GitHub account owns it?'
  row TARGET_ROOT setup path no - - '~/Development/{{OWNER}}' 'Which directory holds the targets?'
  row DESCRIPTION run description yes - - - 'In one line, what is it?'
  row VISIBILITY run select no - 'public|private' - 'Public or private?'
  row WORKSPACE_URL setup url no - - "$WSURL" 'Where is the workspace?'
  row COMMIT_IDENTITY setup identity no - - '{{OWNER}} <{{OWNER}}@users.noreply.github.com>' 'Who makes the first commit?'
} >"$SCRATCH/answers.tsv"
mkdir -p "$R/shared" && mv "$SCRATCH/answers.tsv" "$R/shared/answers.tsv"
put GOVERNANCE.md '# Governance' '' '## Deciders' '' '- A Decider' '' '## After' '' '- Not A Decider'
put foundation/README.md.tmpl '# {{NAME}}' '' '{{DESCRIPTION}}'
put foundation/bin/check '#!/bin/sh' 'exit 0'
put foundation/tests/run-all.sh '#!/bin/sh' 'exit 0'
chmod +x "$R/foundation/bin/check" "$R/foundation/tests/run-all.sh"
(cd "$R" && bin/ask setup "TARGET_ROOT=$ROOT" >/dev/null && bin/ask questionnaire >/dev/null)
fixture_commit "$R" "test: a fixture workspace to publish"
git -C "$R" push -q origin main 2>/dev/null || assert_fail "the fixture is on origin/main"
(cd "$R" && bin/ask run widget 'DESCRIPTION=Tools & notes' VISIBILITY=public >/dev/null &&
  bin/ask confirm widget --by 'A Person' >/dev/null && bin/render widget >/dev/null &&
  bin/verify widget >/dev/null) || assert_fail "a verified run of widget"
SHA=$(awk 'index($0, "sha: ") == 1 { print substr($0, 6); exit }' "$R/stages/03-verify/output/widget/verify.md")
FP=$(awk 'index($0, "fingerprint: ") == 1 { print substr($0, 14); exit }' "$R/stages/02-render/output/widget/render.md")
HEAD=$(git -C "$R" rev-parse HEAD)
LINE="create Okja-Engineering/widget as public with its description; turn rebase merging off; turn private vulnerability reporting on; push $SHA to main; open the first issue"

n=0
# fresh: a copy of the verified fixture, its remote empty, its log new.
fresh() {
  n=$((n + 1))
  ws_copy "$SCRATCH/base" "$SCRATCH/ws$n"
  R="$SCRATCH/ws$n"
  export GH_LOG="$SCRATCH/gh$n.log" GH_REMOTE="$SCRATCH/remote$n.git"
  git init -q --bare "$GH_REMOTE"
  PUB="$R/stages/04-publish/output/widget/publish.md"
}
publish() { OUT=$(cd "$R" && PATH=$WITH_GH bin/publish "$@" 2>&1); ST=$?; }
remote_main() { git --git-dir="$GH_REMOTE" rev-parse -q --verify refs/heads/main 2>/dev/null || echo none; }
# nothing_done WHAT: no gh call, no publish.md, no push.
nothing_done() {
  assert_eq "" "$(cat "$GH_LOG" 2>/dev/null)" "  $1: no gh call"
  assert_eq "no" "$([ -e "$PUB" ] && echo yes || echo no)" "  $1: no publish.md"
  assert_eq "none" "$(remote_main)" "  $1: nothing pushed"
}
# refused WHAT NEEDLE ARGS...: bin/publish refuses, with nothing done.
refused() {
  local what=$1 needle=$2
  shift 2
  publish "$@"
  assert_status 1 "$ST" "refused: $what"
  assert_contains "$OUT" "$needle" "  and the refusal says: $needle"
  nothing_done "$what"
}

# --- the plan, then the apply -------------------------------------------------
fresh
publish widget --plan
assert_status 0 "$ST" "--plan on a verified run"
assert_eq "$LINE" "$OUT" "  prints the one line, naming the recorded SHA"
nothing_done "--plan"

publish widget --apply "$LINE" --approver 'A Decider' --basis 'the line as shown'
assert_status 0 "$ST" "--apply with the line and a listed approver"
[ "$ST" = 0 ] || printf '%s\n' "$OUT" | sed 's/^/#   /'
assert_eq "$SHA" "$(remote_main)" "  the remote's main is the recorded SHA"
assert_eq "repo create Okja-Engineering/widget --public --description Tools & notes [main: none]
repo edit Okja-Engineering/widget --enable-rebase-merge=false [main: none]
api -X PUT repos/Okja-Engineering/widget/private-vulnerability-reporting --silent [main: none]
repo view Okja-Engineering/widget --json url --jq .url [main: none]
issue create --repo Okja-Engineering/widget --title Produced by $WSURL at $HEAD --body ... [main: $SHA]" \
  "$(sed 's/ --body .* \[main: / --body ... [main: /' "$GH_LOG" 2>/dev/null)" "  the stub's log shows each step in order, the push before the issue"
assert_contains "$(cat "$GH_LOG.issue" 2>/dev/null)" "$FP" "  the first issue carries the fingerprint"
assert_contains "$(cat "$GH_LOG.issue" 2>/dev/null)" "- DESCRIPTION: Tools & notes" "  and lists the render fields"
assert_eq "intent: create Okja-Engineering/widget as public with its description
done: create Okja-Engineering/widget as public with its description
intent: turn rebase merging off
done: turn rebase merging off
intent: turn private vulnerability reporting on
done: turn private vulnerability reporting on
intent: push $SHA to main
url: $GH_REMOTE
done: push $SHA to main
intent: open the first issue
done: open the first issue" "$(grep -E '^(intent|done|url): ' "$PUB" 2>/dev/null)" \
  "  publish.md records an intent and a done line for each step, and the URL"
assert_contains "$(cat "$PUB" 2>/dev/null)" "approver: A Decider" "  and the approver"
assert_contains "$(cat "$PUB" 2>/dev/null)" "basis: the line as shown" "  and the basis"
assert_contains "$(cat "$PUB" 2>/dev/null)" "line: $LINE" "  and the approved line"

# --- an existing publish.md: no resume ----------------------------------------
: >"$GH_LOG"
before=$(cksum <"$PUB")
publish widget --apply "$LINE" --approver 'A Decider'
assert_status 1 "$ST" "refused: --apply again, beside an existing publish.md"
assert_contains "$OUT" "publish.md" "  and the refusal names publish.md"
assert_eq "" "$(cat "$GH_LOG")" "  with no gh call"
assert_eq "$before" "$(cksum <"$PUB")" "  and publish.md as it was"
publish widget --plan
assert_status 1 "$ST" "refused: --plan beside an existing publish.md"

# --- the refusals ----------------------------------------------------------------
fresh
refused "a changed line" "is not the plan" widget --apply "${LINE/public/private}" --approver 'A Decider'
refused "an approver not in § Deciders" "Not A Decider is not listed" \
  widget --apply "$LINE" --approver 'Not A Decider'

fresh
put later.txt 'a later commit'
{ git -C "$R" add later.txt && git -C "$R" commit -q -m "test: a commit after the render" &&
  git -C "$R" push -q origin main 2>/dev/null; } || assert_fail "a commit after the render, on origin/main"
refused "a render not at HEAD, by --plan" "not HEAD" widget --plan
refused "a render not at HEAD, by --apply" "not HEAD" widget --apply "$LINE" --approver 'A Decider'

fresh
git -C "$R" update-ref refs/remotes/origin/main "$(git -C "$R" rev-parse HEAD~1)"
refused "a HEAD not on origin/main, by --plan" "origin/main" widget --plan
refused "a HEAD not on origin/main, by --apply" "origin/main" widget --apply "$LINE" --approver 'A Decider'

fresh
rm -rf "$R/stages/03-verify/output/widget"
refused "no verify pass, by --plan" "bin/verify widget" widget --plan
refused "no verify pass, by --apply" "bin/verify widget" widget --apply "$LINE" --approver 'A Decider'

fresh
for mode in --plan --apply; do
  args=(widget --plan)
  [ "$mode" = --plan ] || args=(widget --apply "$LINE" --approver 'A Decider')
  OUT=$(cd "$R" && PATH=$NO_GH bin/publish "${args[@]}" 2>&1)
  ST=$?
  assert_status 1 "$ST" "refused: a missing gh, by $mode"
  assert_contains "$OUT" "install gh, then run the command again" "  and the refusal names the fix"
  nothing_done "a missing gh, by $mode"
done

assert_done
