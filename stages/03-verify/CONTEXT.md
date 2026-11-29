# 03-verify

Judge a rendered run's target with the produced repository's own checks, then make its first commit, with `bin/verify` ([docs/workflow.md](../../docs/workflow.md#03-verify-the-first-commit)).

## Inputs

| Source | File/Location | Section/Scope | Why |
|---|---|---|---|
| stage 02 | `../02-render/output/<name>/render.md` | the target and the fingerprint | the target verify judges, and the render it compares it with |

## Process

1. Check that the run is rendered: its `render.md` is present. If not, go to stage 02.
2. Run `bin/verify NAME`. It judges the target against its render, runs the produced repository's `bin/check --staged` and `tests/run-all.sh` in `output/NAME/judge/`, and only when both pass makes the first commit in `output/NAME/repo.git`. It records the run in `output/NAME/verify.md` and prints the clone command, or refuses with the reason ([docs/workflow.md](../../docs/workflow.md#03-verify-the-first-commit)).
3. On a refusal, stop, read the reason and `verify.md`, explain it to the operator, and route it as [docs/workflow.md](../../docs/workflow.md#when-verify-fails) sets out: a produced check or suite failing goes to a fix in the workspace, merged by its own pull request, then stage 02; a refused answer goes to stage 01's `bin/ask run NAME --redo`; a git older than 2.36 is installed, then this stage runs again.
4. On a pass, show the operator `verify.md` and the clone command. For a working repository, the operator runs it with `<dir>` a new path outside the target, then `bin/setup` in `<dir>`.

## Checkpoints

- If `bin/verify` refuses a target unlike its render, it prints that target: ask the operator "remove <that target>", and only with their yes run `bin/render NAME --replace --remove "<that target>"` at stage 02, then this stage again; without it, stop and leave the target alone ([docs/workflow.md](../../docs/workflow.md#when-verify-fails)).

## Outputs

- `verify.md`, each run's result: a pass with its SHA and tree, or a failure, each with the commands' exit codes and output
- `repo.git`, a bare repository holding the first commit on `refs/verify/root`
- `judge/`, the copy of the target the produced checks ran in
