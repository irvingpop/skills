# Model and effort for Orca workers

> These are the author's defaults. Model names, Codex limits, and costs change, and your plans differ: edit this file to match yours.

Always pass `--agent` and `--model` on `worker-start`. This file is the user's explicit model instruction, so it overrides the `orchestration` default of omitting `--model`. Pass `--effort` only when the table gives a value. Write the agent, model, and effort from the receipt to the ledger; a difference from what you passed means Orca chose a fallback.

| Work                                                                                                                                                     | Agent    | Model          | Orca `--effort` |
| -------------------------------------------------------------------------------------------------------------------------------------------------------- | -------- | -------------- | --------------- |
| Mechanical: known steps with a large output or many repeats: grep sweeps, inventories, test and build runs, the same edit in many files                  | `claude` | `haiku`        | omit            |
| Default: exploration that needs judgment, normal implementation, bounded bug fixes, tests, task reviews of `haiku` or `sonnet` work                      | `claude` | `sonnet`       | omit            |
| Hard: design, a bug that needs investigation across many files or systems, cross-cutting refactors, security review, research that combines many sources | `claude` | `opus`         | `xhigh`         |
| Adversarial review: the final review of the complete result, and the task review of Hard work                                                            | `codex`  | `sol`          | `medium`        |
| Review of a plan or design that a `fable` worker wrote                                                                                                   | `codex`  | `astra`        | `medium`        |
| Internal writing: Jira ticket text, status notes, plans that the coordinator or workers use                                                              | `claude` | `sonnet`       | omit            |
| External writing: final text for readers outside the project, such as Confluence pages, proposals, and decision reports for other teams                  | `claude` | `fable`        | omit            |
| Review of `fable` external writing                                                                                                                       | `claude` | `opus`         | `xhigh`         |

Always pass `--effort` for Codex workers: its default differs between machines and CLI versions.  Use higher effort levels `xhigh`, `max`, or `ultra` at your discretion for harder problems.

## Fable

`fable` costs 2.5 times as much as `opus` per token. Spend it on prose, not on reading. A `fable` writer works only from a draft or brief that a `sonnet` or `opus` worker prepared, and does no research: if a fact is missing, it reports the gap and stops. Other than external writing, `fable` is only a retry step.

## Codex

Codex usage limits are much lower than Claude limits, so start Codex workers only for the two Codex rows.

- The Codex model names in the table are families, not IDs that `--model` accepts. Before the first Codex worker of a session, run `orca agent models --agent codex` and use the ID with the highest version in each family (for example `gpt-6.2-sol`, not `gpt-6.1-sol`). The `(default)` mark in that list is the local Codex config, not the newest model.
- Tell the `sol` reviewer that its job is to find what is wrong, not to confirm what is right.
- **Astra budget:** at most 3 `astra` reviews in any 5-hour window. Write each start time to the ledger and count before each new one.
- **Fallback:** if the budget is used up or Codex reports a usage or rate limit, use `opus` with `--effort high` and record it as a ruling. Do not wait for the limit to reset unless the user asks.
