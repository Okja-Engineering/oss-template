#!/usr/bin/env bash
# Measure 1's local half, through verify and a clone (AC29, AC28's m1 job).
#
# usage: tests/m1.sh [FIXTURE...]   (default: every tests/answers/*.env)
#
# For each fixture answers file, in a temporary worktree at HEAD, it runs
# bin/ask run with the fixture's run fields and --setup-override for its
# setup fields, TARGET_ROOT a temporary directory, then bin/ask confirm and
# bin/render, and asserts on the target: the document set is present;
# README.md is `# NAME`, then DESCRIPTION; LICENSE is the Apache-2.0 text
# for apache-2.0, `Copyright HOLDER. All rights reserved.` for none;
# GOVERNANCE.md lists each DECIDERS item; CODE_OF_CONDUCT.md gives COC_CONTACT.
# Then it runs bin/verify, the clone command it prints, with <dir> a new
# path, and bin/setup in the clone, and asserts: the clone's HEAD is on main
# at the SHA verify.md records, its work tree is byte-equal to the target,
# and its bin/check and tests/run-all.sh pass. It judges HEAD, so commit
# before running it.
set -u
set -o pipefail
export LC_ALL=C
TEST_DIR=$(CDPATH='' cd -- "$(dirname "$0")" && pwd)
WS=$(CDPATH='' cd -- "$TEST_DIR/.." && pwd)
# shellcheck source-path=SCRIPTDIR source=../foundation/tests/lib/assert.sh
. "$TEST_DIR/../foundation/tests/lib/assert.sh"
# shellcheck source-path=SCRIPTDIR source=../bin/lib/answers.sh
. "$TEST_DIR/../bin/lib/answers.sh"

# The blob id of https://www.apache.org/licenses/LICENSE-2.0.txt.
APACHE_BLOB=d645695673349e3947e8e5ae42332d0ac3164cd7
DOCUMENTS='README.md LICENSE AGENTS.md CLAUDE.md CONTRIBUTING.md GOVERNANCE.md
  CODE_OF_CONDUCT.md SECURITY.md CHANGELOG.md docs/adr/README.md docs/rfcs/README.md docs/templates/intent.md
  docs/templates/spec.md docs/templates/plan.md docs/templates/rfc.md
  docs/templates/adr.md'

SCRATCH=$(mktemp -d)
SCRATCH=$(CDPATH='' cd -P -- "$SCRATCH" && pwd -P)
WT="$SCRATCH/ws"
# On exit, the worktree goes, then git's record of it.
trap 'git -C "$WS" worktree remove --force "$WT" >/dev/null 2>&1; rm -rf "$SCRATCH"; git -C "$WS" worktree prune >/dev/null 2>&1' EXIT
git -C "$WS" worktree add -q --detach "$WT" HEAD || {
  assert_fail "a worktree at HEAD"
  assert_done
}

# run STEP CMD...: CMD in the worktree, asserted to exit 0, its output shown
# when it does not.
run() {
  local step=$1 out st
  shift
  out=$(cd "$WT" && "$@" 2>&1)
  st=$?
  RUN_OUT=$out
  if [ "$st" = 0 ]; then
    assert_pass "$step"
  else
    assert_fail "$step" "exit $st" "$out"
  fi
  return "$st"
}

# value FIXTURE FIELD: FIELD's value in the fixture.
value() { answers_get "$1" "$2"; }

m1() {
  local fixture=$1 name args=() overrides=() line field scope target doc license rest item
  name=$(value "$fixture" NAME) || {
    assert_fail "$fixture holds NAME"
    return
  }
  while IFS= read -r line; do
    field=${line%%=*}
    [ "$field" != NAME ] || continue
    scope=$(answers_col "$WT/shared/answers.tsv" "$field" scope)
    if [ "$scope" = setup ]; then
      overrides+=("$line")
    else
      args+=("$line")
    fi
  done <"$fixture"
  printf '# %s\n' "$fixture"
  run "bin/ask run $name" bin/ask run "$name" ${args[@]+"${args[@]}"} \
    --setup-override ${overrides[@]+"${overrides[@]}"} "TARGET_ROOT=$SCRATCH/targets" || return
  run "bin/ask confirm $name" bin/ask confirm "$name" --by m1 || return
  run "bin/render $name" bin/render "$name" || return
  target="$SCRATCH/targets/$name"

  for doc in $DOCUMENTS; do
    assert_eq yes "$([ -f "$target/$doc" ] && echo yes)" "$name: $doc is present"
  done
  assert_eq "# $name

$(value "$fixture" DESCRIPTION)" "$(head -n 3 "$target/README.md")" "$name: README.md is # NAME, then DESCRIPTION"
  license=$(value "$fixture" LICENSE)
  case "$license" in
    apache-2.0)
      assert_eq "$APACHE_BLOB" "$(git hash-object --no-filters "$target/LICENSE")" "$name: LICENSE is the Apache-2.0 text"
      ;;
    none)
      assert_eq "Copyright $(value "$fixture" COPYRIGHT_HOLDER). All rights reserved." "$(cat "$target/LICENSE")" \
        "$name: LICENSE is Copyright HOLDER. All rights reserved."
      ;;
    *) assert_fail "$name: a LICENSE of $license has a test" ;;
  esac
  # Each DECIDERS item, trimmed, is a line `- ITEM` of GOVERNANCE.md.
  rest=$(value "$fixture" DECIDERS),
  while [ -n "$rest" ]; do
    item=${rest%%,*}
    rest=${rest#*,}
    item=${item#"${item%%[! ]*}"}
    item=${item%"${item##*[! ]}"}
    assert_eq yes "$(grep -Fqx -- "- $item" "$target/GOVERNANCE.md" && echo yes)" "$name: GOVERNANCE.md lists $item"
  done
  assert_contains "$(cat "$target/CODE_OF_CONDUCT.md")" "$(value "$fixture" COC_CONTACT)" \
    "$name: CODE_OF_CONDUCT.md gives COC_CONTACT"
  clone "$name" "$target"
}

# clone NAME TARGET: bin/verify NAME, then the clone command it prints, with
# <dir> a new path, and bin/setup in the clone.
clone() {
  local name=$1 target=$2 dir="$SCRATCH/clones/$1" cmd sha
  run "bin/verify $name" bin/verify "$name" || return
  cmd=$(printf '%s\n' "$RUN_OUT" | sed -n 's/^  \(mkdir <dir> .*\)$/\1/p')
  sha=$(awk 'index($0, "sha: ") == 1 { print substr($0, 6); exit }' "$WT/stages/03-verify/output/$name/verify.md")
  mkdir -p "$SCRATCH/clones"
  run "$name: the clone command" bash -c "${cmd//<dir>/\"$dir\"}" || return
  run "$name: bin/setup in the clone" "$dir/bin/setup" || return
  assert_eq "refs/heads/main $sha" "$(git -C "$dir" symbolic-ref HEAD) $(git -C "$dir" rev-parse HEAD)" \
    "$name: the clone's HEAD is on main at the recorded SHA"
  assert_eq "" "$(diff -r -x .git "$target" "$dir" 2>&1)" "$name: the clone's work tree is byte-equal to the target"
  run "$name: bin/check in the clone" "$dir/bin/check"
  run "$name: tests/run-all.sh in the clone" "$dir/tests/run-all.sh"
}

if [ "$#" = 0 ]; then
  set -- "$TEST_DIR"/answers/*.env
fi
for f in "$@"; do
  m1 "$f"
done
assert_done
