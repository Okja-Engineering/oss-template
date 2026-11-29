# 01-ask

Draft a run's answers, have the operator confirm them, and record them with `bin/ask` ([docs/workflow.md](../../docs/workflow.md#01-ask-the-answers)).

## Inputs

| Source | File/Location | Section/Scope | Why |
|---|---|---|---|
| the workspace | `../../shared/answers.tsv` | the fields of scope run | each field's type, default and question |

## Process

1. Draft the run fields from the ask: `NAME`, the repository's name, and each other run field the schema lists, from its question and type. Leave a field with a default to it unless the ask says otherwise.
2. Draft `VISIBILITY` and `LICENSE` from the project type, taken from the ask or asked of the operator: open source is `public` and `apache-2.0`; never open source is `private` and `none`; open source later is `private`, and its licence is the workspace's decider's call, so draft no `LICENSE` value and stop until the workspace's decider gives it. `LICENSE` has no default, so `bin/ask run` refuses a run without it ([docs/workflow.md](../../docs/workflow.md#project-types)).
3. Run `bin/ask run NAME FIELD=value…`. It writes `output/NAME/answers.env`, or refuses with the reason ([docs/workflow.md](../../docs/workflow.md#01-ask-the-answers)); fix the value and run it again.
4. Show the operator the answers file.

## Checkpoints

- The operator confirms the answers: run `bin/ask confirm NAME --by "<operator>"`. Or the operator gives edits.
- For edits, run `bin/ask run NAME --redo FIELD=value…`, giving only the fields that change: the redo keeps every answer given before and every `--setup-override` not given again, works each default out again, and an override changes only by giving it again, `--setup-override FIELD=value`. If it refuses because the run's target is present, the one it derives from the run's answers, `TARGET_ROOT` with its `~` expanded, then `/NAME`, and routes to `--remove`, it prints that path: ask the operator "remove <that path>", and only with their yes run `bin/ask run NAME --redo --remove "<that path>" FIELD=value…`; without it, stop and leave the target alone. If it refuses saying a target is left alone, ask for no yes: tell the operator the way out it names, such as moving that target away by hand ([docs/workflow.md](../../docs/workflow.md#redoing-a-run)). Then the operator confirms again.

## Audit

- `DESCRIPTION` is one line meeting the writing bar of the upstream AI-native SDLC process: write it the way you would say it.

## Outputs

- `answers.env`, the answers, one FIELD=value a line
- `given.env`, the run fields the operator gave, absent when none
- `setup.override.env`, the setup fields given after `--setup-override`, absent when none
- `confirmed.md`, who confirmed them, when, and the answers file's blob id
