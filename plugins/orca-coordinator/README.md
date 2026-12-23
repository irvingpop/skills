# orca-coordinator

Runs a task as a coordinator session in Orca. The coordinator plans the work, writes a spec for each task, dispatches Orca workers, sends each change to a separate reviewer, and makes the rulings. It does almost no work itself, so its context lasts for long tasks.

## Why use it

A single agent session on a large task fills its context with file reads and test output, reviews its own work, and stops to ask you about every small choice. The coordinator changes that:

- **Long tasks keep going.** The coordinator keeps only decisions in its context. Workers and subagents do the reading, editing, and test runs. When its context window is 40% to 60% full, it writes a handoff file and starts a new coordinator session that continues the work.
- **Every change gets an independent review.** No change is accepted on the word of the agent that made it. A new worker reviews each change against its spec, and the final result gets an adversarial review by a different model (Codex), which catches errors that the same model tends to miss.
- **You are interrupted only for real decisions.** The coordinator asks you before anything hard to reverse, before it changes the goal, and when every option is a guess. It decides everything else, keeps going, and lists each decision with its cost if wrong, so you can check them at the end instead of answering them one by one.
- **Model selection.** Both coordinators use their own subagents for research, tests, and checking fixes. The table in `models.md` controls Orca workers, including implementers and independent reviewers.
- **Reports you can read cold.** Messages to you say what a thing is, not a label or ID, so you can follow along without reading the ledger or worker output.

```
            you
             |  /coordinator <task>
             v
   +---------------------+      ledger, specs, reports
   |  coordinator        |----> .coordinator/<task>/
   |  plan, rule, report |
   +---------------------+
      |             |
      v             v
  subagents      Orca workers
  (read, search, (authored changes, reviews,
   run tests)     Codex reviews)
```

## Prerequisites

- Codex or Claude Code running inside the Orca app.
- Claude Code workers for the default implementation tasks in [models.md](skills/coordinator/models.md).
- The `orchestration` skill, which Orca installs. The coordinator uses it for all Orca commands.
- Optional: Codex in Orca, for the adversarial review steps. Without it, the coordinator falls back to Claude `opus`.

## Install

### Codex

```sh
codex plugin marketplace add irvingpop/skills
codex plugin add orca-coordinator@irvingpop
```

### Claude Code

```
/plugin install orca-coordinator --marketplace irvingpop/skills
```

On Claude Code older than 2.1.275, run `/plugin marketplace add irvingpop/skills`, then `/plugin install orca-coordinator@irvingpop`.

## Use

In a new Codex session in Orca, select the skill with `$` and provide your task or handoff file.

```
$orca-coordinator:coordinator <task to coordinate>
$orca-coordinator:coordinator resume <handoff file>
```

In Claude Code, use the slash command.

```
/coordinator <task to coordinate>
/coordinator resume <handoff file>
```

If another skill also uses the name `coordinator`, run `/orca-coordinator:coordinator` instead.

The coordinator asks you before anything hard to reverse (publish, delete, merge, spend money), before it changes the goal, and when every option is a guess. It decides everything else and lists its rulings in the final report.

## Context window handoff

Models lose accuracy as their context window fills, and most cannot see how full it is. A small hook reads the usage from the session transcript after each tool call. It tells the coordinator to plan a handoff at 40% and to hand off at 60%. To change these limits, edit `plan_at` and `handoff_at` in `scripts/context-usage.sh`, and the same numbers in `SKILL.md`.

- **Codex:** Codex skips plugin hooks until you trust them. Run `/hooks` after you install the plugin, and again if an update changes the hook. The hook stays silent in sessions that do not use the coordinator.
- **Claude Code:** needs version 2.1.345 or later; older versions never report usage, so the coordinator hands off only after a compaction or when you ask. The hook runs only in coordinator sessions.
- **Resumed sessions:** after `claude --resume`, the hook is off until you run the coordinator skill again. Do the same in Codex if a resumed session gives no usage messages.
- **Old sessions:** the previous coordinator stays open after a handoff. Close it when you no longer need its history.
- **Auto-compact:** if it is on, set it above 60% of the window. Otherwise the session can compact before it hands off.

## Files

| File | Contents |
|---|---|
| `skills/coordinator/SKILL.md` | Coordinator role, routing, review loop, rulings, handoff, finish report |
| `skills/coordinator/models.md` | Which agent, model, and effort to use for each kind of work. **Edit this for your own plans and limits.** |
| `skills/coordinator/reporting.md` | The report format that workers follow |
| `scripts/context-usage.sh` | The hook that reports context window usage. Test: `scripts/context-usage.test.sh` |
| `hooks/codex.json` | Turns on the hook in Codex. In Claude Code, `SKILL.md` does this. |
