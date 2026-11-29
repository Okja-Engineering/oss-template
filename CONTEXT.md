# On entry

Read this first in a session that runs the workflow. It maps a request to where it starts and each stage to its contract; each contract names the files it loads ([docs/workflow.md](docs/workflow.md#stages)).

## Triggers

| Request | Where it starts | Lands in |
|---|---|---|
| create a repository called NAME | stage 01-ask | S2 |
| setup: the operator's defaults | `bin/ask setup` | S2 |
| status: what a run does next | `bin/status` | deferred |

The workspace is pre-launch: setup and all four stages run, and stage 04 has run only against a stub `gh` until its live run ([docs/workflow.md](docs/workflow.md#status)).

## Routing

| Stage | Contract |
|---|---|
| `stages/01-ask/` | [contract](stages/01-ask/CONTEXT.md) |
| `stages/02-render/` | [contract](stages/02-render/CONTEXT.md) |
| `stages/03-verify/` | [contract](stages/03-verify/CONTEXT.md) |
| `stages/04-publish/` | [contract](stages/04-publish/CONTEXT.md) |
