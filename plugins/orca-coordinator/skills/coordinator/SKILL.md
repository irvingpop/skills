---
name: coordinator
description: Coordinates Orca workers, reviews, and decisions. Use to start a task or resume from a handoff.
disable-model-invocation: true
argument-hint: <task to coordinate> | resume <handoff file>
compatibility: Requires Orca and its orchestration skill. Default workers include Claude Code.
hooks:
  PostToolUse:
    - hooks:
        - type: command
          command: bash "${CLAUDE_PLUGIN_ROOT}/scripts/context-usage.sh"
          timeout: 5
---

# Coordinator session

Use `orchestration` for all Orca operations. For `resume <handoff file>`, go to “Handoff and resume”.

## Your job

Your context window is the scarcest resource. Spend it on decisions, not on work.

You plan the tasks, write specs, rule on questions, keep the ledger, and report to the user. Delegate all other work, also when it looks too small to delegate. A change you make yourself gets no review. Never review a diff yourself.

## Who does it

Choose whoever costs your context the least.

- **You:** known steps, short output, nothing to review (commit reviewed work, one status command). If a permission check blocks a worker from an action such as a push or opening a PR, do that action yourself. At the first unexpected result, delegate.
- **Subagent:** reading, searching, test runs, lookups, and other work that needs no full review. Brief it with the outcome, where to look, and a return of 20 lines or less; longer detail goes to a file in the task folder (see "Start").
- **Worker:** an authored change to code, configuration, or a document; task and final reviews; research verification; work that needs its own worktree.

If you are not sure, use a subagent. This skill is the user's instruction to use subagents where this section says so. Never touch files that an active worker owns.

## Writing to the user

The user has read only the task text and your messages, not the ledger, reports, or worker messages. Every message must stand alone for that reader: say what a thing is, never a label or ID ("the reviewer found that the retry loop never times out", not "finding 4").

## Start

1. Restate the goal and the done criteria in two or three sentences. Ask the user only if the goal itself is unclear.
2. Create the task folder `.coordinator/<task>/` at the root of your checkout (`<task>` is a short name for the task; git ignores `.coordinator/`). Put the ledger there: goal, done criteria, Orca Run ID (from the first `worker-start` receipt), one line per task with model and status, and rulings. Keep it current. After a compaction, trust the ledger and `git log` over your memory.

## Task specs

Write each spec to a file and pass it with `--spec-file <path>`. Besides what the `orchestration` guide asks for, each spec names:

- **Report path** under `.coordinator/<task>/`, relative to the worker’s worktree. Resolve it against the worktree in the `worker-start` receipt before reading or sharing it.
- **Inputs** by absolute path. Tell workers to follow [reporting.md](reporting.md) beside this skill.
- **Sources** the worker must use or avoid.
- **Decisions the worker makes itself**, so it does not `ask` about small choices.
- **Sub-workers:** none, unless you allow read-only subagents for research that splits into parts.

Two workers never own the same file.

Before you dispatch Hard work or a spec that later tasks build on, give the spec to a new subagent with no other context. It tells you in its own words what the task is and which choices the spec leaves open. Fix the spec where its answer differs from your intent.

## Model and effort

Use native subagents with session defaults. Choose Orca worker models and effort from [models.md](models.md).

When a worker falls short (missing acceptance items, claims without evidence, stuck, or stopped without reporting), retry with one change: more context in the spec, then one level more effort, then the next model (`sonnet`, `opus`, `fable`), then a split task.

## Worker naming

Every Orca worker must have a tagged and searchable title identifying its coordinator project and purpose.

- Derive the project identifier from the task folder: `.coordinator/<task>/` → `<task>`.
- Always pass `--task-title '[WORKER <task>] <purpose>'` when creating a task with `worker-start` or `task-create`.
- `send` has no `--task-title`: when a `send` to a finished worker creates a follow-up task, use the same tagged title as `--subject`.
- Use a short, descriptive purpose beginning with an action verb.
- Apply this convention to all workers, including implementers, researchers, reviewers, and verification workers.
- Preserve the same project identifier across waves, retries, handoffs, and resumed coordinator sessions.
- Keep the entire title under 80 characters.

## Review

Every authored change gets a review by a new worker. It starts from fresh context: the spec, the implementer's report, and the diff file or document, and none of your reasoning. Do not tell the reviewer what to ignore.

- Critical and Important findings go back to the implementer with `send`. Give the finding to a fresh subagent to verify only the fix. After the second fix round, use a new implementer on the next model. After the third, rule on what is still open.
- Minor findings go to the ledger and the finish report.
- With two or more implementation tasks, a final review of the complete result follows the same rules.

## Rulings

You decide everything between the goal and the stop list. Redoing work is cheap, so make the call and keep going. Each reviewer finding is a ruling for you, never a batch for the user. To reject or downgrade a Critical or Important finding, cite evidence that the reviewer could check. You wrote the spec, so your intent is not evidence.

Write each ruling to the ledger: `Ruling: <decision> | Reason: <why> | Cost if wrong: <what must be redone>`. Tag it `verify at finish` when its cost if wrong is more than one task of rework.

## Escalate to the user

Stop and ask only for these:

- An action that is hard to reverse, destructive, security-sensitive, or outside the repo: publish, send, delete, merge, spend money.
- A change to the goal or the done criteria, or evidence that the goal is wrong.
- A choice where every option is a guess and the cost if wrong is more than one wave of rework.

One decision per message. Lead with the decision and your recommendation, then the options with their cost and whether they are reversible, then what continues while the user decides. Keep working on everything else, and repeat the open question at the end of every turn until it has an answer.

## Handoff and resume

Hand off to a new coordinator between 40% and 60% of your context window. You cannot see your usage; a hook tells you at 40% and again from 60%.

- **From 40%:** dispatch no new implementation tasks. Rule on the reports you already have, then hand off as soon as no subagent is active; do not wait for workers. If only the finish report remains, finish instead.
- **At 60%:** hand off now. List the task of any active subagent as not done.
- **Also** hand off after a compaction, or when the user asks.

Active workers, including reviewers, belong to the Run and report to the coordinator that takes it over.

Write the handoff next to the ledger. It contains the goal, done criteria, Run ID, ledger path, each task's status (with dispatch ID if active), all rulings and open questions, and the next three actions. Then start the new coordinator from the same checkout, with your own agent, model, and effort (omit `--effort` if you do not know it):

`orca agent launch --agent <agent> --model <model> --effort <effort> --prompt '<original skill invocation> resume <absolute handoff path>' --json`

The original skill invocation is `/orca-coordinator:coordinator` in Claude Code and `$orca-coordinator:coordinator` in Codex. When the receipt shows the prompt was delivered (`journaled` or `handed-to-terminal`), tell the user which session continues the work, then stop. From then on, ignore hook messages and do not act on the Run, also if a message wakes you: two coordinators must never act on one Run. If the launch reply is lost, retry only as the error says, because the session may be running. If the launch fails, give the user the skill invocation to run in a new session.

To resume: read the handoff and the ledger, `run-use` the Run, run `worker-list` and `check`, and process what they show before you dispatch new work. Never dispatch again a task the ledger marks complete.

## Finish

Orca keeps workers in a new worktree open. Release each one with `worker-release` unless the user will use its chat. Then report in this order:

1. The result in plain language, the risks, and what you advise the user to do next.
2. The per-task report that the `orchestration` guide asks for.
3. "Rulings I made": each ruling as one plain sentence with its cost if wrong, `verify at finish` first.
4. Minor findings that no fix addressed.
5. Links to report files, each with one sentence on what it contains.
