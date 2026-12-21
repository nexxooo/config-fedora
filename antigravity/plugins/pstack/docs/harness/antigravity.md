# pstack in Antigravity

pstack skills use Cursor names. In Antigravity, read this file once per session, then map each Cursor name in a skill with the tables below. `<pstack>` means the folder that holds `skills/` and `docs/` (by default `~/.gemini/config/plugins/pstack`). If a Cursor field has no row, drop it and say so. Never pass a field or value the tool schema rejects.

## Tools

| Cursor | Antigravity |
| --- | --- |
| `Task` | `invoke_subagent` (and `send_message` to resume an active subagent by `conversationId`; `run_workflow` for large scripted multi-agent fan-outs). |
| `AskQuestion` | `ask_question` for multi-choice questions; plain text for simple yes/no questions. |
| Open a todolist, or copy steps into the todolist tool | `update_steps` (and `update_focus` for live status summaries). |
| Run another pstack skill (`/name` or "the **name** skill") | `read_file` on `<pstack>/skills/<name>/SKILL.md` and follow it. Note: `swarm` is renamed to `pstack-swarm` (`<pstack>/skills/pstack-swarm/SKILL.md`) to avoid shadowing Antigravity's built-in `/swarm`. |
| `Grep`, `Glob` | `run_command` with `rg` / `find`. |

## Subagent fields

| Cursor | Antigravity |
| --- | --- |
| `subagent_type: generalPurpose` | `TypeName: "self"` |
| `poteto-agent`, `comment-sicko` | `TypeName: "poteto-agent"`, `TypeName: "comment-sicko"` |
| `readonly: true` | `TypeName: "research"` (read-only sandbox with no network access). |
| `readonly: false` | `TypeName: "self"` or `TypeName: "poteto-agent"` |
| `environment: "cloud"` | `Workspace: "branch"` (isolated clone) or `Workspace: "share"` (isolated working copy sharing repo storage). |
| `environment: "local"` | `Workspace: "inherit"` (default). |
| `cloud_base_branch: <b>` | Instruct the subagent in `Prompt` to check out `<b>` first. |
| `run_in_background: true` | Omit. `invoke_subagent` always runs in the background and notifies you automatically when done. |
| `resume` | Prefer spawning a fresh subagent per `poteto-mode`, or call `send_message` with the existing subagent's `conversationId` when continuing stateful work. |
| `file_attachments` | List the absolute file paths in `Prompt`. |
| `Role` (required in Antigravity) | Provide a distinct 2-5 word role label (e.g., `"Root Cause Investigator"`, `"Diff Reviewer"`). |

## Models

Antigravity's `invoke_subagent` `Model` parameter only accepts values from its own enum (e.g., `inherit`, `pro`, `flash`, `flash_lite`, and the explicit model names listed in the `invoke_subagent` tool schema such as `Gemini Neon (XHigh)`, `Gemini Neon (High)`, `Gemini Neon (Medium)`, `Gemini Neon (Low)`, `Gemini Carbon (High)`, `Gemini Helium (XHigh)`, etc.). **Never pass a Cursor slug (like `claude-opus-5-5-xhigh-fast` or `gemini-4-neon-xhigh`) to `invoke_subagent`.**

| Cursor | Antigravity |
| --- | --- |
| `auto` or `inherit-parent` | `Model: "inherit"` (or omit `Model`). |
| `gemini-4-neon-xhigh` | `Model: "Gemini Neon (XHigh)"` (if present in the `invoke_subagent` `Model` enum; else `"pro"` or `"inherit"`). |
| `gemini-4-neon-high` | `Model: "Gemini Neon (High)"` |
| `gemini-4-neon-medium` | `Model: "Gemini Neon (Medium)"` |
| `gemini-4-neon-low` | `Model: "Gemini Neon (Low)"` |
| `claude-*` or any slug absent from `invoke_subagent`'s `Model` enum | Use the configured value from `<pstack>/rules/pstack-models.md`, or fall back to `"inherit"` (or `"pro"` / an explicit model from `invoke_subagent`'s enum) and state the substitution in one line. |
| The `pstack-models.mdc` rule (`~/.cursor/rules/pstack-models.mdc`) | `<pstack>/rules/pstack-models.md` (with `trigger: always_on` frontmatter so Antigravity loads it automatically into every session). |

## setup-pstack

In Antigravity, follow `skills/setup-pstack/SKILL.md` with these adjustments:

- **Detect:** Enumerate the exact `Model` values allowed by the `invoke_subagent` tool schema in the current session (`inherit`, `pro`, `flash`, `flash_lite`, plus any explicit model strings shown in `invoke_subagent`).
- **Defaults & budget mapping:** Map `large` → highest effort (`XHigh` / `pro` / `inherit`), `medium` → `High`, `small` → `Medium` / `flash`, using only exact strings from the `invoke_subagent` `Model` enum (plus `inherit`).
- **Write:** Write `~/.gemini/config/plugins/pstack/rules/pstack-models.md` with Antigravity rule frontmatter:
  ```markdown
  ---
  trigger: always_on
  ---
  ```
  followed by the comment lines, `# defaults: 3`, `# budget: ...`, and one `role: <model>` line per role.

## Paths

| Cursor | Antigravity |
| --- | --- |
| `.cursor/skills/`, `~/.cursor/skills/` | `.agents/skills/`, `~/.gemini/config/skills/` |
| `~/.cursor/plugins/`, `.cursor-plugin/plugin.json` | `~/.gemini/config/plugins/`, `plugin.json` |
| `.cursor/rules/*.mdc`, always-applied rules | `.agents/rules/*.md`, `AGENTS.md`, or `GEMINI.md` (plugin rules live in `<pstack>/rules/*.md` with `trigger: always_on`). |
| `skills/swarm/SKILL.md` | `<pstack>/skills/pstack-swarm/SKILL.md` (renamed to avoid shadowing Antigravity's built-in `/swarm`). |
| `https://github.com/cursor/plugins/blob/main/pstack/<path>` | `<pstack>/<path>` when that file exists locally. Read the local copy instead of fetching it; give the user the GitHub URL when they need an external link. |
| Transcripts in `~/.cursor/projects/<slug>/agent-transcripts/` | `<appDataDir>/brain/<conversation-id>/.system_generated/logs/transcript.jsonl` (compact) and `transcript_full.jsonl`. |

## Cursor-only features

Antigravity has no Cursor Automations, Bugbot, Cursor cloud agents, `cursor-team-kit` (`/deslop`, `control-ui`, `control-cli`), or Custom Modes. When a step needs one, note the substitution or put one line in your reply: `Skipped in Antigravity: <step>. <reason>.`, then continue.

| Cursor | Antigravity |
| --- | --- |
| Cursor Automations (`api2.cursor.sh/automations`, routines, `SendToUser`) | Use Antigravity's built-in `automation` skill or `schedule` tool if the user wants recurring tasks, otherwise skip with the note. |
| Bugbot | Triage PR review comments with `gh` CLI; skip steps that trigger/wait on Bugbot when no Bugbot check exists. |
| `control-ui` (`cursor-team-kit`) | Use the built-in `browser` subagent to drive and visually verify web UIs. |
| `control-cli` (`cursor-team-kit`) | Use `run_command` to drive and verify CLIs directly. |
| `/deslop` (`cursor-team-kit`) | Apply `unslop` + `no-comments` (`comment-sicko`) and review the diff carefully. |
| Built-in PR tool | Use `gh pr create` / `gh pr view` via `run_command`. |
