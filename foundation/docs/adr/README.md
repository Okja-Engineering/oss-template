# Architecture decision records

An ADR records a decision someone will later ask "why" about; any rung of [CONTRIBUTING.md](../../CONTRIBUTING.md#which-change-needs-what) can produce one.

- Copy [the template](../templates/adr.md) to `docs/adr/NNNN-slug.md`, numbered from `0001` and never reused, the slug lowercase words joined by `-`.
- It starts `proposed`. A listed decider ([GOVERNANCE.md](../../GOVERNANCE.md#reserved-decisions)) makes it `accepted DATE` or `rejected DATE`; later, an accepted ADR can become `deprecated DATE` or `superseded by NNNN DATE`.
- Once out of `proposed`, only its status line changes. To reverse a decision, write a new ADR and mark the old one superseded.

Not enforced.
