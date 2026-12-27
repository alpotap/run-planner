# What the runner does, and what the plan must fit

## Contents

- [Commands](#commands)
- [One task, one session](#one-task-one-session)
- [The RESULT block](#the-result-block)
- [The ledger](#the-ledger)
- [The task board](#the-task-board)
- [Deferred documentation](#deferred-documentation)
- [runner.json](#runnerjson)
- [Limits and failures](#limits-and-failures)
- [Afterwards](#afterwards)

## Commands

```powershell
.\tools\run-planner\run_plan.ps1                               # the newest run with open tasks, to the end
.\tools\run-planner\run_plan.ps1 -Run 007-fixes -From 50.2     # explicit run / starting task
.\tools\run-planner\run_plan.ps1 -Phase 15                     # one phase only
.\tools\run-planner\run_plan.ps1 -Model opus                   # force one model for every task (also sonnet-5.5, or a full id)
.\tools\run-planner\run_plan.ps1 -LiveAttended                 # open (ATTENDED) tasks as live sessions
.\tools\run-planner\run_plan.ps1 -Board pane                  # task board as a pane above (Windows Terminal); also inline, window, off
.\tools\run-planner\run_task.ps1 -Task 50.2 -Run runs/007-fixes   # one task by hand
.\tools\run-planner\new_run.ps1 -Name tenant-billing           # a new run folder
```

## One task, one session

- **Tasks.** Every `### Task` heading of the run's `PLAN.md`, in file order. A task is closed when its ledger row says `done` or `blocked`. Closed tasks are skipped, so rerunning continues where it stopped.
- **Prompt.** The runner extracts the task's section, and the section whose heading contains `Rules for every task`, and sends both on stdin with the working rules. The prompt is saved as `.runlogs/<run>/<task>.prompt.md`. The session does not open the plan unless the task cites another section.
- **Model and effort.** These come from the task's `**Model:**` and `**Effort:**` lines, else from `runner.json` (default: Sonnet at low effort). A plain alias is the current generation; `sonnet-5.5` or `opus-5.5` becomes that model's id and takes its family's effort. If an open task needs a 5.6 model and Claude Code is older than 2.1.354, the run stops before its first task and asks for `claude update`.
- **Tools.** Without a `**Tools:**` line: the lean set (Bash, PowerShell, Read, Edit, Write, Grep, Glob) and no MCP servers. Measured: 11K tokens of starting context instead of 35K with every tool. A `**Tools:**` line replaces the built-in set with the tools it names, and every tool it names is pre-approved. `Browser` loads the MCP server from `runs/browser-mcp.json` for that task only. `**Tools: default**` restores every built-in tool.
- **Turn budget.** The prompt gives about 8 / 20 / 50 turns for S / M / L. It is guidance, not a hard stop.
- **Headless rules.** Commands run in the foreground, at most 30 minutes each. Output over 20 000 characters is cut. Background tasks are off. `git push` is denied.

## The RESULT block

The session commits its own changes as `Task <id>: <summary>`, in each repository it changed. It never edits the ledger. It ends its last reply with:

```text
RESULT: done
NOTE: resolve_pool_entry_base_url appends /v1 to ollama/lm_studio roots once; Verify: 38 passed.
DOCS: none
```

`RESULT: blocked` with the reason in NOTE is the other ending. A reply without the block is nudged to finish, up to 3 times.

**The runner's own Verify.** After `RESULT: done`, the runner re-runs every backticked command on the task's `**Verify:**` line from the project root (PowerShell 7 if installed, else Windows PowerShell). Each must exit 0.

- If one fails, the runner sends the output tail back to the same session once, to repair and report again.
- If it still fails, the row is written as `blocked`, with the failing command and the task's own note.
- On success the note ends with `Runner's Verify: passed (N command(s))`. If the line has no runnable command, it ends with `Runner's Verify: not run`.

## The ledger

The runner writes the row and commits only that file, as `Task <id>: ledger (done)`. The Commit column lists the task's commits from every repository, found by their `Task <id>:` subject. A ledger starts as:

```markdown
# Progress: <NNN-name>

Plan: PLAN.md in this folder. Rows are written by the runner. A row's status is done or blocked; the runner skips both.

| Task | Status | Commit | Notes |
| ---- | ------ | ------ | ----- |
```

Older plans whose tasks write their own rows still work: a closed row also counts as finished.

## The task board

`show_progress.ps1` shows every task number of the plan on a few lines (green done, red blocked, the current one highlighted) with the current task's header line under them, and stays still while the run's output scrolls. By default (`inline`) it is pinned at the top of the run's own window, and the output scrolls below it; the terminal then does not keep the scrolled-out lines in its scroll-back. `pane` opens it as a pane above the run in Windows Terminal, which keeps the full scroll-back; `window` opens its own window. It only reads files. `-Board inline|pane|window|off` (or `"progressBoard": "pane"` in `runner.json`; `false` means off) picks where it is shown. By hand: `.\tools\run-planner\show_progress.ps1 -Run <NNN-name>`.

## Deferred documentation

When `PLAN.md` holds `**Docs: deferred**`, every task that closes with a `DOCS:` line other than `none` also gets a row in `runs/DOCS_BACKLOG.md`, committed with the ledger: see [docs-backlog.md](docs-backlog.md). The end-of-run summary counts the open rows.

## runner.json

```json
{
  "addDirs": ["../engine"],
  "pathAdd": ["C:\\Program Files\\Docker\\Docker\\resources\\bin"],
  "defaultModel": "sonnet",
  "models": {},
  "effort": { "haiku": "medium", "sonnet": "low", "opus": "" },
  "tools": ["Bash", "PowerShell", "Read", "Edit", "Write", "Grep", "Glob"]
}
```

| Key            | Meaning                                                                                                                   |
| -------------- | ------------------------------------------------------------------------------------------------------------------------- |
| `addDirs`      | sibling repositories tasks may edit (`--add-dir`), relative to the project; the runner also looks there for task commits |
| `pathAdd`      | directories added to `PATH` for headless shells (tools that are installed but off `PATH`)                                 |
| `defaultModel` | the alias for tasks without a `Model:` line                                                                               |
| `models`       | alias → model id, only where the project differs from the runner's defaults (`claude-haiku-5-5`, `claude-sonnet-5-6`, `claude-opus-5-6`), for example `{ "opus": "claude-opus-5-5" }`. An alias left out follows the runner to the next generation |
| `effort`       | alias → `--effort` level; empty means the model's default. `sonnet-5.5` uses `sonnet`'s unless it has its own entry |
| `progressBoard` | `false` turns the task board off (default: on) |
| `tools`        | the lean tool set                                                                                                         |

## Limits and failures

- Usage limits are waited out until their reset, for days if need be. API outages back off, up to 24 tries.
- A task that stops without a RESULT block is continued up to 3 times. After that the run stops, and rerunning the command continues from that task.
- A task closes as `blocked` when it cannot proceed without breaking a "never" rule. Its dependants close as blocked too.

## Afterwards

The end-of-run summary lists:

- blocked tasks;
- attended tasks;
- `ADVERSARY.md`;
- where to find "Decisions to review";
- a table per task of model, minutes, turns, context re-read and cost.

`.runlogs/<run>/usage.csv` has one line per call.

Then `token_stats.ps1` (copied into `tools/run-planner/`) runs once more. It regenerates `.runlogs/token_statistics.md` from every run's `usage.csv`, appends one snapshot per run to `.runlogs/token_history.csv`, and prints any abrupt rise or drop between consecutive runs. It never rewrites the history, and never fails the run.
