# shellcheck shell=bash
# The common token shapes no free-text answer holds (row 7.2 kept small;
# decisions 139, 149, 234): GitHub, AWS and Slack tokens, Anthropic and
# OpenAI API keys and a private key's header. A Slack token has digits after
# its prefix, so a word like xoxo-hugs is none; an API key's sk- starts a
# word, so risk-free-and-well-tested is none. Anthropic's comes before
# OpenAI's, which would match it too. The validator in bin/lib/answers.sh
# reads them, so bin/ask and the `setup` check refuse a match before
# anything is published. They live in the workspace, not foundation/, as
# nothing in a produced repository calls them; row 7.2's full check moves
# them to foundation/bin/lib/secrets.sh, keeping one list.
#
#   secrets_match TEXT   print the kind of the first shape TEXT holds, never
#                        the match itself; exit 1 when it holds none, above
#                        1 when it cannot be looked for, never read as none
#
# The caller exports LC_ALL=C.

# One shape a line: its kind, a tab, then an extended regular expression.
SECRETS_SHAPES='a GitHub token	(gh[pousr]_|github_pat_)[A-Za-z0-9_]{20,}
an AWS access key	(AKIA|ASIA)[A-Z0-9]{16}
a Slack token	xox[abposr]-[0-9]+-[A-Za-z0-9-]{10,}
an Anthropic API key	(^|[^A-Za-z0-9_-])sk-ant-[A-Za-z0-9_-]{20,}
an OpenAI API key	(^|[^A-Za-z0-9_-])sk-[A-Za-z0-9_-]{20,}
a private key header	-----BEGIN ([A-Z0-9]+ )*PRIVATE KEY-----'

secrets_match() {
  local kind ere
  while IFS='	' read -r kind ere; do
    grep -Eq -e "$ere" <<<"$1"
    case $? in
      0)
        printf '%s\n' "$kind"
        return 0
        ;;
      1) ;;
      *) return 2 ;;
    esac
  done <<<"$SECRETS_SHAPES"
  return 1
}
