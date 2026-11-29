#!/usr/bin/env bash
# bin/verify (AC13's core, plan.md § B): on a fixture workspace whose
# foundation holds a produced bin/check and tests/run-all.sh, a first run
# commits the render as COMMIT_IDENTITY on refs/verify/root; and B's three
# cases: a target edited after render is refused, a planted failing
# produced check is recorded with no commit, and a rerun after a pass adds
# no commit.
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
IDENTITY='Okja-Engineering <Okja-Engineering@users.noreply.github.com>'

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

# The fixture workspace, built once: bin/ask, bin/render and bin/verify, a
# schema holding COMMIT_IDENTITY, and a foundation whose produced check and
# suites pass, saying where they ran.
R="$SCRATCH/base"
ws_fixture "$R"
cp -p "$WS_ROOT/bin/ask" "$WS_ROOT/bin/render" "$WS_ROOT/bin/verify" "$R/bin/"
{
  row field scope type render selects pattern default question
  row NAME run name yes - - - 'What is the repository called?'
  row OWNER setup owner no - - Okja-Engineering 'Which GitHub account owns it?'
  row TARGET_ROOT setup path no - - '~/Development/{{OWNER}}' 'Which directory holds the targets?'
  row COMMIT_IDENTITY setup identity no - - '{{OWNER}} <{{OWNER}}@users.noreply.github.com>' 'Who makes the first commit?'
} >"$SCRATCH/answers.tsv"
mkdir -p "$R/shared" && mv "$SCRATCH/answers.tsv" "$R/shared/answers.tsv"
put foundation/README.md.tmpl '# {{NAME}}'
put foundation/bin/check '#!/bin/sh' 'echo "the produced check ran in $PWD with $*"'
put foundation/tests/run-all.sh '#!/bin/sh' 'echo "the produced suites ran in $PWD"'
chmod +x "$R/foundation/bin/check" "$R/foundation/tests/run-all.sh"
(cd "$R" && bin/ask setup "TARGET_ROOT=$ROOT" >/dev/null && bin/ask questionnaire >/dev/null)
fixture_commit "$R" "test: a fixture workspace to verify"

n=0
# rendered: a fresh copy of the fixture, ROOT emptied, holding a rendered
# run of widget.
rendered() {
  n=$((n + 1))
  ws_copy "$SCRATCH/base" "$SCRATCH/ws$n"
  R="$SCRATCH/ws$n"
  chmod -R u+rwx "$ROOT" 2>/dev/null
  rm -rf "$ROOT"
  (cd "$R" && bin/ask run widget >/dev/null && bin/ask confirm widget --by 'A Person' >/dev/null &&
    bin/render widget >/dev/null) || assert_fail "a rendered run of widget"
  O="$R/stages/03-verify/output/widget"
}
verify() { OUT=$(cd "$R" && bin/verify "$@" 2>&1); ST=$?; }
commits() { # the commits repo.git holds, by object, reachable or not
  git --git-dir="$O/repo.git" cat-file --batch-all-objects --batch-check='%(objecttype)' 2>/dev/null | grep -c '^commit$'
}
fingerprint() { awk 'index($0, "fingerprint: ") == 1 { print substr($0, 14); exit }' "$R/stages/02-render/output/widget/render.md"; }

# --- a first run ------------------------------------------------------------
rendered
verify widget
assert_status 0 "$ST" "a first run of a rendered target passes"
SHA=$(git --git-dir="$O/repo.git" rev-parse -q --verify refs/verify/root 2>/dev/null)
assert_eq "yes" "$([ -n "$SHA" ] && echo yes)" "  and repo.git holds refs/verify/root"
assert_eq "$(fingerprint)" "$(git --git-dir="$O/repo.git" rev-parse "$SHA^{tree}" 2>/dev/null)" "  whose tree is the render's fingerprint"
assert_eq "$IDENTITY
$IDENTITY" "$(git --git-dir="$O/repo.git" log -1 --format='%an <%ae>%n%cn <%ce>' "$SHA" 2>/dev/null)" \
  "  authored and committed as COMMIT_IDENTITY"
assert_eq "refs/verify" "$(git --git-dir="$O/repo.git" config receive.hideRefs)" "  with receive.hideRefs hiding it from pushes"
assert_contains "$(cat "$O/verify.md")" "sha: $SHA" "verify.md records the pass and its SHA"
assert_contains "$(cat "$O/verify.md")" "the produced check ran in $O/judge with --staged" \
  "  and the produced check's output, run in judge/ with --staged"
assert_contains "$(cat "$O/verify.md")" "the produced suites ran in $O/judge" "  and the suites'"
assert_contains "$OUT" "git -C <dir> checkout -B main $SHA" "it prints the clone command at the recorded SHA"

# --- a rerun after a pass adds no commit --------------------------------------
# A marker in repo.git, so a rerun that made it afresh, even in the same
# second and so with the same SHA, is seen.
: >"$O/repo.git/kept"
verify widget
assert_status 0 "$ST" "a rerun after a pass passes"
assert_eq "yes" "$([ -f "$O/repo.git/kept" ] && echo yes)" "  and leaves repo.git as the first run made it"
assert_eq "$SHA" "$(git --git-dir="$O/repo.git" rev-parse refs/verify/root 2>/dev/null)" "  refs/verify/root stays at the recorded SHA"
assert_eq "1" "$(commits)" "  and repo.git holds one commit, no other added"
assert_contains "$OUT" "git -C <dir> checkout -B main $SHA" "  and it prints the clone command again"

# --- a target edited after render is refused ------------------------------------
rendered
printf 'edited\n' >>"$ROOT/widget/README.md"
verify widget
assert_status 1 "$ST" "a target edited after render is refused"
assert_contains "$OUT" "bin/render widget --replace --remove \"$ROOT/widget\"" "  routed to the removal checkpoint"
assert_eq "0" "$(commits)" "  with no commit"
assert_eq "" "$(cd "$O" 2>/dev/null && ls -d judge 2>/dev/null)" "  and no produced code run"

# --- a planted failing produced check is recorded, with no commit -----------------
rendered
put foundation/bin/check '#!/bin/sh' 'echo "a planted failing check"' 'exit 1'
fixture_commit "$R" "test: a failing produced check"
(cd "$R" && bin/render widget --replace --remove "$ROOT/widget" >/dev/null) || assert_fail "the failing check rendered"
verify widget
assert_status 1 "$ST" "a planted failing produced check is refused"
assert_contains "$(cat "$O/verify.md" 2>/dev/null)" "a planted failing check" "  verify.md records its output"
assert_contains "$(cat "$O/verify.md" 2>/dev/null)" "bin/check --staged: exit 1" "  and its exit code"
assert_eq "0" "$(commits)" "  with no commit"

assert_done
