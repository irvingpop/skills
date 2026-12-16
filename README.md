# irvingpop/skills

Agent skills by Irving Popovetsky, packaged as a plugin marketplace for Codex and Claude Code. The skills follow the [Agent Skills](https://agentskills.io) format.

## Install (Codex)

```sh
codex plugin marketplace add irvingpop/skills
codex plugin add orca-coordinator@irvingpop
```

Start a new Codex session in Orca and select `$orca-coordinator:coordinator` from the skills menu. See the [worker prerequisites](plugins/orca-coordinator#prerequisites).

## Install (Claude Code)

```
/plugin marketplace add irvingpop/skills
/plugin install <plugin>@irvingpop
```

To get updates automatically, open `/plugin`, go to **Marketplaces**, select `irvingpop`, and select **Enable auto-update**. Otherwise run `/plugin marketplace update irvingpop`.

If you have no GitHub SSH key, set `CLAUDE_CODE_PLUGIN_PREFER_HTTPS=1` before you add the marketplace.

## Plugins

| Plugin | Skills | What it does |
|---|---|---|
| [`orca-coordinator`](plugins/orca-coordinator) | `coordinator` | Runs a task as an Orca coordinator session that plans, dispatches workers, reviews, and makes rulings. Requires Orca. |

## Layout

```
.agents/plugins/marketplace.json       Codex marketplace
.claude-plugin/marketplace.json        Claude Code marketplace
plugins/<plugin>/
  .codex-plugin/plugin.json            Codex manifest
  .claude-plugin/plugin.json           Claude Code manifest
  README.md                            prerequisites and usage
  skills/<skill>/SKILL.md              one directory per skill
```

## Develop

```
git clone git@github.com:irvingpop/skills.git
codex plugin marketplace add ./skills
codex plugin add orca-coordinator@irvingpop
claude plugin marketplace add ./skills    # loads plugins from your checkout; /reload-plugins picks up edits
claude plugin validate ./skills
```

Rules for this repo:

- Skill `name` matches its directory, in lowercase with hyphens. The description says what the skill does and when to use it.
- Keep `SKILL.md` under 500 lines. Put detail in files that `SKILL.md` links to directly.
- Link to the skill's own files relative to `SKILL.md` so both clients can resolve them.
- Never rename a published plugin. To change only its label, use `displayName`. To rename or remove one, add an entry to `renames` in `marketplace.json`.
- Keep plugin names identical in both catalogs and manifests. Omit the `version` field.

## License

[Apache-2.0](LICENSE)
