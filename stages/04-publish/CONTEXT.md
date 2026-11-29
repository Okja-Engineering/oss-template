# 04-publish

Create a verified run's repository on GitHub and push its first commit, with `bin/publish` ([docs/workflow.md](../../docs/workflow.md#04-publish-the-repository-on-github)).

## Inputs

| Source | File/Location | Section/Scope | Why |
|---|---|---|---|
| stage 03 | `../03-verify/output/<name>/verify.md` | the pass and its SHA | the commit publish pushes |

## Process

1. Check that the run is verified: its `verify.md` records a pass with a `sha:` line. If not, go to stage 03.
2. Run `bin/publish NAME --plan`. It prints one line naming every outward step, or refuses with the reason ([docs/workflow.md](../../docs/workflow.md#04-publish-the-repository-on-github)).
3. On a refusal, stop, explain it to the operator and route it as [docs/workflow.md](../../docs/workflow.md#when-publish-fails) sets out.

## Checkpoints

- Show a listed decider the line, word for word. Only with their approval run `bin/publish NAME --apply "<the line>" --approver "<their name>"`, adding `--basis "<what they approved on>"` when they give one; without it, stop and publish nothing ([docs/workflow.md](../../docs/workflow.md#04-publish-the-repository-on-github)).

## Outputs

- `publish.md`, the approved line, the approver, the basis, the time and the SHA, then an intent and a done line for each step, and the repository's URL
