# acli-skills

Claude Code skills and a hook for managing Jira from the terminal via the Atlassian CLI (`acli`).

## What's in here

Five skills cover the main Jira workflows — authenticating, searching issues and projects, viewing sprint data, creating or editing work items — plus converting Markdown to Atlassian Document Format (ADF) for publishing to Jira or Confluence. A PostToolUse hook watches for authentication errors and tells Claude to offer a fix. A `settings.local.json` file pre-approves the `acli` commands the skills use so you are not prompted on every run. **105 commands** are documented across `docs/commands.md` and `docs/reference.md`, checked against ACLI **1.3.40-stable**.

## Requirements

- `acli` (Atlassian CLI) installed
- Claude Code installed
- A Jira Cloud account
- `jq`, for the auth guard hook (without it the hook only prints a warning)

---

## Install acli

macOS:

```bash
brew install atlassian/tap/acli
```

Windows and Linux: download the binary from https://developer.atlassian.com/cloud/acli/

Verify the install:

```bash
acli --version
```

## Authenticate

You must authenticate before any `acli` command works.

OAuth login, which opens a browser window:

```bash
acli jira auth login --web
```

API token login, for CI or headless environments:

```bash
acli jira auth login --site "<your-site>.atlassian.net" --email "<email>" --token
```

Tokens are generated at https://id.atlassian.com/manage-profile/security/api-tokens. Paste or pipe the token when prompted.

Check the current session:

```bash
acli jira auth status
```

The `acli-auth-guard.sh` hook detects authentication errors in the output of an `acli` command, or in its error when the command fails, and injects context so Claude can prompt you to log in again.

---

## Plugin install (recommended)

Run these three commands inside any Claude Code session:

```
/plugin marketplace add moumine9/acli-skills
/plugin install acli-skills
/reload-plugins
```

Choose a scope when prompted:
- **User** — available in all your projects (recommended)
- **Project** — installs into `.claude/plugins/` for the whole team
- **Local** — project-scoped but only for you

Skills are available as:

- `/acli-skills:auth`
- `/acli-skills:search`
- `/acli-skills:sprint`
- `/acli-skills:workitem`
- `/acli-skills:atlassian-document-format`

The auth guard hook activates automatically after install.

> **Note:** The official Anthropic marketplace includes an `atlassian` plugin that connects via MCP. This plugin is different: it wraps the `acli` CLI using skills, which load progressively and use far less context than MCP tool definitions loaded at session start.

## Test locally before installing

```bash
claude --plugin-dir ./
```

This loads the plugin from the current directory without installing it. Use `/reload-plugins` to pick up changes without restarting.

## Manual install

### Skills

Copy each skill directory into your Claude skills folder:

```bash
cp -r skills/auth ~/.claude/skills/
cp -r skills/search ~/.claude/skills/
cp -r skills/sprint ~/.claude/skills/
cp -r skills/workitem ~/.claude/skills/
cp -r skills/atlassian-document-format ~/.claude/skills/
```

Skills are then available as `/auth`, `/search`, `/sprint`, `/workitem`, and `/atlassian-document-format`.

### Auth guard hook

Copy the hook and make it executable:

```bash
cp hooks/acli-auth-guard.sh ~/.claude/hooks/
chmod +x ~/.claude/hooks/acli-auth-guard.sh
```

Add the following entry to `~/.claude/settings.json` under both `hooks.PostToolUse` and `hooks.PostToolUseFailure`, so the hook also sees commands that exit with an error:

```json
{
  "matcher": "Bash",
  "hooks": [
    {
      "type": "command",
      "if": "Bash(acli *)",
      "command": "bash \"${CLAUDE_CONFIG_DIR:-$HOME/.claude}/hooks/acli-auth-guard.sh\""
    }
  ]
}
```

### Project permissions

Copy `.claude/settings.local.json` into your project's `.claude/` folder:

```bash
cp .claude/settings.local.json <your-project>/.claude/settings.local.json
```

---

## Integrations

### plan-realisation-fe

The `plan-realisation-fe` skill (from `claude-code-setup`) uses `acli-skills:workitem view` to automatically fetch Jira ticket context when generating a plan document. It:

1. Detects the ticket key from the current branch name (e.g. `PV2-12493` in `PV2-12493-fix-something`) or from an explicit argument.
2. Calls `acli jira workitem view <KEY>` with the fields `key,issuetype,summary,status,assignee,description,acceptance-criteria,labels,priority`.
3. Uses the ticket description and acceptance criteria to inform the **Problematique** and **Solution** sections of the generated plan.

For this to work, `acli` must be authenticated (`acli jira auth login --web`) and the plugin must be installed in the same Claude Code session.

---

## Reference docs

- [docs/commands.md](docs/commands.md) — all available commands at a glance
- [docs/reference.md](docs/reference.md) — full reference with flags and examples
- [docs/acli-help.txt](docs/acli-help.txt) — raw `acli --help` tree (baseline for spotting CLI changes; regenerate with `scripts/dump-help.sh`)
- [CHANGELOG.md](CHANGELOG.md) — plugin version history

### Skills

| Skill | Plugin trigger | Standalone trigger | Description | Auto-invoked |
|---|---|---|---|---|
| auth | `/acli-skills:auth` | `/auth` | Login, logout, check status, or switch Jira and Confluence accounts | Yes |
| search | `/acli-skills:search` | `/search` | Search work items by JQL, list projects, boards, filters, and dashboards | Yes |
| sprint | `/acli-skills:sprint` | `/sprint` | List, create, and update sprints; show work items in a sprint | Yes |
| workitem | `/acli-skills:workitem` | `/workitem` | Create, view, edit, transition, assign, comment, link, or clone issues | Yes |
| atlassian-document-format | `/acli-skills:atlassian-document-format` | `/atlassian-document-format` | Convert Markdown into Atlassian Document Format (ADF) JSON for Jira/Confluence | Yes |

All listed skills can be invoked automatically when relevant.

### Hooks

| Hook | Trigger | What it does |
|---|---|---|
| acli-auth-guard.sh | PostToolUse + PostToolUseFailure (Bash) | Detects auth errors in `acli` output and injects context prompting Claude to offer re-authentication |

The hook uses an `if: "Bash(acli *)"` condition so it only spawns when an `acli` command is involved, not on every Bash call, and checks the command again itself. It reads `tool_response` (stdout and stderr) after a successful call and `error` after a failed one, and answers with `hookSpecificOutput.additionalContext`. It needs `jq`; without it the hook exits with a warning and does nothing else. A bare `401` is not treated as an auth error, since work item keys such as `PROJ-401` contain it.

### Settings

`.claude/settings.local.json` contains pre-approved `allow` permissions for every `acli` subcommand the skills use, so Claude does not ask for confirmation on each run.
