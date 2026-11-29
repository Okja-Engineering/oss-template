#!/usr/bin/env bash
# The workspace's schema, shared/answers.tsv (AC6): each field slice A adds
# is judged by the rule its row gives it, through bin/lib/answers.sh. The
# types themselves are test_answers.sh's, on a fixture schema.
set -u
set -o pipefail
export LC_ALL=C
TEST_DIR=$(CDPATH='' cd -- "$(dirname "$0")" && pwd)
# shellcheck source-path=SCRIPTDIR source=../foundation/tests/lib/assert.sh
. "$TEST_DIR/../foundation/tests/lib/assert.sh"
# shellcheck source-path=SCRIPTDIR source=../bin/lib/answers.sh
. "$TEST_DIR/../bin/lib/answers.sh"
S="$TEST_DIR/../shared/answers.tsv"

ok() { # FIELD VALUE: the schema accepts VALUE for FIELD
  local out st
  out=$(answers_check "$S" "$1" "$2" 2>&1)
  st=$?
  assert_status 0 "$st" "accepted: $1=$2${out:+ ($out)}"
}
no() { # FIELD VALUE: the schema refuses it, by FIELD's rule
  local out st
  out=$(answers_check "$S" "$1" "$2" 2>&1)
  st=$?
  assert_status 1 "$st" "refused: $1=$2"
  assert_not_contains "$out" "unknown field" "  by $1's rule"
}
default() { # FIELD DEFAULT: FIELD's default cell
  assert_eq "$2" "$(answers_col "$S" "$1" default)" "$1's default is '$2'"
}

assert_status 0 "$(answers_schema_check "$S" >/dev/null 2>&1; echo $?)" "the schema parses"

ok DESCRIPTION 'Café tools & notes: a\b = c'
no DESCRIPTION 'Mail a.person@example.org'
default DESCRIPTION ''

ok VISIBILITY public
ok VISIBILITY private
no VISIBILITY internal
default VISIBILITY ''

ok LICENSE apache-2.0
ok LICENSE none
no LICENSE mit
# No default, so a run without LICENSE is refused as a missing field
# (decision 235).
default LICENSE ''
assert_contains "$(answers_derive "$S" run 'NAME=widget
DESCRIPTION=A widget
VISIBILITY=public' '')" "LICENSE is missing" "a run without LICENSE is refused"

ok COPYRIGHT_HOLDER 'Søren & Co \ Ltd = Holder'
no COPYRIGHT_HOLDER 'legal@example.org'
default COPYRIGHT_HOLDER '{{OWNER}}'

ok DECIDERS 'Zoë Ångström, R&D Lead \ Ops = Chair'
no DECIDERS 'A Person,, B Person'
no DECIDERS 'a.person@example.org'
default DECIDERS ''

ok COC_CONTACT 'not yet set, so launch waits on it'
ok COC_CONTACT 'https://example.org/conduct'
ok COC_CONTACT 'conduct@example.invalid'
no COC_CONTACT 'ask a maintainer'
default COC_CONTACT 'not yet set, so launch waits on it'

assert_done
